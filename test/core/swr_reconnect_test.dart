import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/cache/swr_notifier.dart';
import 'package:kikite/core/persistence/app_database.dart';

class _OfflineFlagNotifier extends Notifier<bool> {
  _OfflineFlagNotifier(this._initial);
  final bool _initial;

  @override
  bool build() => _initial;

  void setOffline(bool value) => state = value;
}

class _FakeServersNotifier extends ServersNotifier {
  _FakeServersNotifier(this._initial);
  final ServersState _initial;

  @override
  ServersState build() => _initial;

  void setReachable(bool value) {
    state = state.copyWith(reachable: value);
  }
}

class _ConfigurableSwrNotifier
    extends StaleWhileRevalidateNotifier<List<String>> {
  _ConfigurableSwrNotifier({
    required this.keyName,
    required this.remoteFetcher,
    super.minRevalidateInterval = const Duration(seconds: 60),
    super.clock,
  });

  final String keyName;
  final Future<List<String>> Function(ServerConfig srv, SubsonicClient client)
  remoteFetcher;

  @override
  String get cacheKey => keyName;

  @override
  List<String> get emptyValue => const [];

  @override
  List<String> decodePayload(Object? decoded) =>
      decoded is List ? decoded.map((e) => e.toString()).toList() : const [];

  @override
  Object? encodePayload(List<String> value) => value;

  @override
  Future<List<String>> fetchRemote(ServerConfig srv, SubsonicClient client) =>
      remoteFetcher(srv, client);
}

class _ForceTrackingSwrNotifier
    extends StaleWhileRevalidateNotifier<List<String>> {
  _ForceTrackingSwrNotifier(this.onFetch);

  final Future<List<String>> Function(bool isForce) onFetch;

  @override
  String get cacheKey => 'forceTrackingTest';

  @override
  List<String> get emptyValue => const [];

  @override
  List<String> decodePayload(Object? decoded) =>
      decoded is List ? decoded.map((e) => e.toString()).toList() : const [];

  @override
  Object? encodePayload(List<String> value) => value;

  @override
  Future<List<String>> fetchRemote(ServerConfig srv, SubsonicClient client) =>
      onFetch(isForceRefreshing);
}

void main() {
  const baseServer = ServerConfig(
    id: 'srv-swr-1',
    name: 'Test Server',
    baseUrl: 'https://music.example.com',
    authMode: AuthMode.apiKey,
    username: 'alice',
    credential: 'secret-key',
    isActive: true,
  );

  SubsonicClient makeClient() => SubsonicClient(
    baseServer,
    httpClient: MockClient((_) async => http.Response('{}', 200)),
  );

  group('SwrReconnectBus', () {
    test('debounces rapid offline/online flapping into a single notification',
        () async {
      final bus = SwrReconnectBus(
        debounceDuration: const Duration(milliseconds: 80),
        initialOffline: true,
      );
      addTearDown(bus.dispose);

      var notifications = 0;
      bus.register(() => notifications++);

      // Rapid flapping within the debounce window
      bus.updateConnectivity(isOffline: false);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      bus.updateConnectivity(isOffline: true);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      bus.updateConnectivity(isOffline: false);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      bus.updateConnectivity(isOffline: true);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      bus.updateConnectivity(isOffline: false);

      // Still inside debounce window — must not have fired yet
      expect(notifications, 0);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(notifications, 1);

      // Redundant online updates must not re-fire
      bus.updateConnectivity(isOffline: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(notifications, 1);
    });

    test('cancels pending notification if device drops back offline', () async {
      final bus = SwrReconnectBus(
        debounceDuration: const Duration(milliseconds: 60),
        initialOffline: true,
      );
      addTearDown(bus.dispose);

      var notifications = 0;
      bus.register(() => notifications++);

      bus.updateConnectivity(isOffline: false);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      bus.updateConnectivity(isOffline: true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(notifications, 0);
    });

    test('unsubscribe and dispose prevent further calls and release listeners',
        () async {
      final bus = SwrReconnectBus(
        debounceDuration: const Duration(milliseconds: 30),
        initialOffline: true,
      );

      var aCalls = 0;
      var bCalls = 0;
      final unsubA = bus.register(() => aCalls++);
      final unsubB = bus.register(() => bCalls++);
      expect(bus.listenerCount, 2);

      unsubA();
      unsubA(); // idempotent
      expect(bus.listenerCount, 1);

      bus.updateConnectivity(isOffline: false);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(aCalls, 0);
      expect(bCalls, 1);

      unsubB();
      expect(bus.listenerCount, 0);

      // Pending timer cancelled cleanly on dispose
      bus.register(() => bCalls++);
      bus.updateConnectivity(isOffline: true);
      bus.updateConnectivity(isOffline: false);
      bus.dispose();
      expect(bus.listenerCount, 0);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(bCalls, 1);
    });
  });

  group('StaleWhileRevalidateNotifier reconnect auto-revalidation', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'offline -> online triggers background revalidation on stale cached notifier without wiping displayed data',
      () async {
        // Seed stale L2 cache row (updated 5 minutes ago)
        final staleAt = DateTime.now().subtract(const Duration(minutes: 5));
        await db.into(db.uiCacheEntries).insert(
          UiCacheEntriesCompanion.insert(
            scopeKey: '${baseServer.id}::${baseServer.username}',
            cacheKey: 'homeFeedTest',
            payloadJson: jsonEncode(const ['cached-stale']),
            updatedAt: Value(staleAt),
          ),
        );

        final offlineFlag = NotifierProvider<_OfflineFlagNotifier, bool>(
          () => _OfflineFlagNotifier(true),
        );
        final fetchGate = Completer<void>();
        var fetchCount = 0;
        final provider =
            AsyncNotifierProvider<_ConfigurableSwrNotifier, List<String>>(
              () => _ConfigurableSwrNotifier(
                keyName: 'homeFeedTest',
                minRevalidateInterval: const Duration(seconds: 60),
                remoteFetcher: (srv, client) async {
                  fetchCount++;
                  await fetchGate.future;
                  return const ['fresh-online'];
                },
              ),
            );

        final bus = SwrReconnectBus(
          debounceDuration: const Duration(milliseconds: 40),
          initialOffline: true,
        );
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(baseServer),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWith(
              (ref) => ref.watch(offlineFlag),
            ),
            swrReconnectBusProvider.overrideWith((ref) {
              ref.listen<bool>(isDeviceOfflineProvider, (_, next) {
                bus.updateConnectivity(isOffline: next);
              });
              ref.onDispose(bus.dispose);
              return bus;
            }),
          ],
        );
        addTearDown(container.dispose);

        // Cold-boot while offline: returns stale L2 immediately, skips remote fetch
        final states = <AsyncValue<List<String>>>[];
        final sub = container.listen(
          provider,
          (_, next) => states.add(next),
          fireImmediately: true,
        );
        addTearDown(sub.close);

        final initial = await container.read(provider.future);
        expect(initial, ['cached-stale']);
        expect(fetchCount, 0);

        // Transition offline -> online
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        // Fetch started in background while cached data remains displayed (no AsyncLoading wipe!)
        expect(fetchCount, 1);
        expect(container.read(provider).hasValue, isTrue);
        expect(container.read(provider).asData?.value, ['cached-stale']);
        expect(
          states.skip(1).any((s) => s.isLoading && !s.hasValue),
          isFalse,
        );

        // Complete background fetch
        fetchGate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(container.read(provider).asData?.value, ['fresh-online']);
      },
    );

    test(
      'offline -> online recovers SWR notifier that errored while offline',
      () async {
        final offlineFlag = NotifierProvider<_OfflineFlagNotifier, bool>(
          () => _OfflineFlagNotifier(true),
        );
        var fetchCount = 0;
        final provider =
            AsyncNotifierProvider<_ConfigurableSwrNotifier, List<String>>(
              () => _ConfigurableSwrNotifier(
                keyName: 'erroredFeedTest',
                minRevalidateInterval: const Duration(seconds: 60),
                remoteFetcher: (srv, client) async {
                  fetchCount++;
                  if (fetchCount == 1) {
                    throw const SocketException('Network unreachable');
                  }
                  return const ['recovered-online'];
                },
              ),
            );

        final bus = SwrReconnectBus(
          debounceDuration: const Duration(milliseconds: 30),
          initialOffline: true,
        );
        final container = ProviderContainer(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(baseServer),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWith(
              (ref) => ref.watch(offlineFlag),
            ),
            swrReconnectBusProvider.overrideWith((ref) {
              ref.listen<bool>(isDeviceOfflineProvider, (_, next) {
                bus.updateConnectivity(isOffline: next);
              });
              ref.onDispose(bus.dispose);
              return bus;
            }),
          ],
        );
        addTearDown(container.dispose);

        // Keep provider actively listened (like a mounted screen)
        final sub = container.listen(provider, (_, _) {});
        addTearDown(sub.close);

        // Cold-boot with no cache while offline -> AsyncError
        await expectLater(
          container.read(provider.future),
          throwsA(isA<SocketException>()),
        );
        expect(container.read(provider).hasError, isTrue);
        expect(fetchCount, 1);

        // Transition offline -> online -> automatically recovers to AsyncData
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(fetchCount, 2);
        expect(container.read(provider).hasError, isFalse);
        expect(container.read(provider).asData?.value, ['recovered-online']);
      },
    );

    test(
      'fresh notifiers are not redundantly refetched on reconnect, while aged ones are',
      () async {
        var now = DateTime(2026, 12, 26, 12, 0, 0);
        final offlineFlag = NotifierProvider<_OfflineFlagNotifier, bool>(
          () => _OfflineFlagNotifier(false),
        );
        var fetchCount = 0;
        final provider =
            AsyncNotifierProvider<_ConfigurableSwrNotifier, List<String>>(
              () => _ConfigurableSwrNotifier(
                keyName: 'freshnessTest',
                minRevalidateInterval: const Duration(seconds: 60),
                clock: () => now,
                remoteFetcher: (srv, client) async {
                  fetchCount++;
                  return ['fetch-$fetchCount'];
                },
              ),
            );

        final bus = SwrReconnectBus(
          debounceDuration: const Duration(milliseconds: 30),
          initialOffline: false,
        );
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(baseServer),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWith(
              (ref) => ref.watch(offlineFlag),
            ),
            swrReconnectBusProvider.overrideWith((ref) {
              ref.listen<bool>(isDeviceOfflineProvider, (_, next) {
                bus.updateConnectivity(isOffline: next);
              });
              ref.onDispose(bus.dispose);
              return bus;
            }),
          ],
        );
        addTearDown(container.dispose);

        // Initial online fetch at t=0 (keep actively listened like a mounted screen)
        final sub = container.listen(provider, (_, _) {});
        addTearDown(sub.close);
        expect(await container.read(provider.future), ['fetch-1']);
        expect(fetchCount, 1);

        // Offline at t=10s, online at t=20s (still fresh: 20s < 60s)
        now = now.add(const Duration(seconds: 10));
        container.read(offlineFlag.notifier).setOffline(true);
        await Future<void>.delayed(Duration.zero);
        now = now.add(const Duration(seconds: 10));
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(fetchCount, 1);
        expect(container.read(provider).asData?.value, ['fetch-1']);

        // Now advance past minRevalidateInterval (t=90s >= 60s) and flap offline -> online
        now = now.add(const Duration(seconds: 70));
        container.read(offlineFlag.notifier).setOffline(true);
        await Future<void>.delayed(Duration.zero);
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(fetchCount, 2);
        expect(container.read(provider).asData?.value, ['fetch-2']);
      },
    );

    test(
      'disposed autoDispose SWR notifier cleanly unsubscribes with zero post-dispose calls',
      () async {
        var now = DateTime(2026, 12, 26, 12, 0, 0);
        final offlineFlag = NotifierProvider<_OfflineFlagNotifier, bool>(
          () => _OfflineFlagNotifier(false),
        );
        var fetchCount = 0;
        final provider = AsyncNotifierProvider.autoDispose<
          _ConfigurableSwrNotifier,
          List<String>
        >(
          () => _ConfigurableSwrNotifier(
            keyName: 'autoDisposeTest',
            minRevalidateInterval: Duration.zero,
            clock: () => now,
            remoteFetcher: (srv, client) async {
              fetchCount++;
              return ['v$fetchCount'];
            },
          ),
        );

        final bus = SwrReconnectBus(
          debounceDuration: const Duration(milliseconds: 30),
          initialOffline: false,
        );
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(baseServer),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWith(
              (ref) => ref.watch(offlineFlag),
            ),
            swrReconnectBusProvider.overrideWith((ref) {
              ref.listen<bool>(isDeviceOfflineProvider, (_, next) {
                bus.updateConnectivity(isOffline: next);
              });
              ref.onDispose(bus.dispose);
              return bus;
            }),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(provider, (_, _) {});
        expect(await container.read(provider.future), ['v1']);
        expect(fetchCount, 1);
        expect(bus.listenerCount, 1);

        // Close subscription -> autoDispose provider disposes and unsubscribes
        sub.close();
        await Future<void>.delayed(Duration.zero);
        expect(bus.listenerCount, 0);

        // Reconnect transition after disposal must not invoke fetchRemote
        container.read(offlineFlag.notifier).setOffline(true);
        await Future<void>.delayed(Duration.zero);
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(fetchCount, 1);
        expect(bus.listenerCount, 0);
      },
    );

    test(
      'rapid connectivity flapping triggers only one revalidation on stale notifier',
      () async {
        final offlineFlag = NotifierProvider<_OfflineFlagNotifier, bool>(
          () => _OfflineFlagNotifier(true),
        );
        await db.into(db.uiCacheEntries).insert(
          UiCacheEntriesCompanion.insert(
            scopeKey: '${baseServer.id}::${baseServer.username}',
            cacheKey: 'flappingTest',
            payloadJson: jsonEncode(const ['stale']),
            updatedAt: Value(
              DateTime.now().subtract(const Duration(minutes: 10)),
            ),
          ),
        );

        var fetchCount = 0;
        final provider =
            AsyncNotifierProvider<_ConfigurableSwrNotifier, List<String>>(
              () => _ConfigurableSwrNotifier(
                keyName: 'flappingTest',
                minRevalidateInterval: Duration.zero,
                remoteFetcher: (srv, client) async {
                  fetchCount++;
                  return ['fresh-$fetchCount'];
                },
              ),
            );

        final bus = SwrReconnectBus(
          debounceDuration: const Duration(milliseconds: 80),
          initialOffline: true,
        );
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(baseServer),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWith(
              (ref) => ref.watch(offlineFlag),
            ),
            swrReconnectBusProvider.overrideWith((ref) {
              ref.listen<bool>(isDeviceOfflineProvider, (_, next) {
                bus.updateConnectivity(isOffline: next);
              });
              ref.onDispose(bus.dispose);
              return bus;
            }),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(provider, (_, _) {});
        addTearDown(sub.close);
        expect(await container.read(provider.future), ['stale']);
        expect(fetchCount, 0);

        // Rapid flapping: online -> offline -> online -> offline -> online
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        container.read(offlineFlag.notifier).setOffline(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        container.read(offlineFlag.notifier).setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        container.read(offlineFlag.notifier).setOffline(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        container.read(offlineFlag.notifier).setOffline(false);

        expect(fetchCount, 0);

        await Future<void>.delayed(const Duration(milliseconds: 130));
        expect(fetchCount, 1);
        expect(container.read(provider).asData?.value, ['fresh-1']);
      },
    );

    test(
      'default swrReconnectBusProvider reacts to serversProvider.reachable false -> true',
      () async {
        await db.into(db.uiCacheEntries).insert(
          UiCacheEntriesCompanion.insert(
            scopeKey: '${baseServer.id}::${baseServer.username}',
            cacheKey: 'reachableRecoveryTest',
            payloadJson: jsonEncode(const ['stale']),
            updatedAt: Value(
              DateTime.now().subtract(const Duration(minutes: 10)),
            ),
          ),
        );

        var fetchCount = 0;
        final provider =
            AsyncNotifierProvider<_ConfigurableSwrNotifier, List<String>>(
              () => _ConfigurableSwrNotifier(
                keyName: 'reachableRecoveryTest',
                minRevalidateInterval: const Duration(seconds: 60),
                remoteFetcher: (srv, client) async {
                  fetchCount++;
                  if (fetchCount == 1) {
                    throw const SocketException('Server unreachable');
                  }
                  return const ['fresh-after-reachable'];
                },
              ),
            );

        final fakeServers = _FakeServersNotifier(
          const ServersState(
            servers: [baseServer],
            activeServer: baseServer,
            reachable: false,
            loaded: true,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            serversProvider.overrideWith(() => fakeServers),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        // Initial build loads stale L2 and fails background revalidation (preserving stale data)
        final sub = container.listen(provider, (_, _) {});
        addTearDown(sub.close);
        expect(await container.read(provider.future), ['stale']);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(fetchCount, 1);
        expect(container.read(provider).asData?.value, ['stale']);

        // Server transitions unreachable -> reachable; default bus debounce is 750ms
        fakeServers.setReachable(true);
        await Future<void>.delayed(const Duration(milliseconds: 900));

        expect(fetchCount, 2);
        expect(container.read(provider).asData?.value, [
          'fresh-after-reachable',
        ]);
      },
    );

    test(
      'isForceRefreshing is true only during explicit refresh() and resets afterwards',
      () async {
        final observedForceFlags = <bool>[];
        final provider =
            AsyncNotifierProvider<_ForceTrackingSwrNotifier, List<String>>(
              () => _ForceTrackingSwrNotifier((isForce) async {
                observedForceFlags.add(isForce);
                return ['call-${observedForceFlags.length}-force-$isForce'];
              }),
            );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(baseServer),
            subsonicClientProvider.overrideWithValue(makeClient()),
            isDeviceOfflineProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(provider, (_, _) {});
        addTearDown(sub.close);

        // Initial build -> not force refreshing.
        expect(await container.read(provider.future), ['call-1-force-false']);

        // Background revalidate -> not force refreshing.
        await container.read(provider.notifier).revalidate();
        expect(container.read(provider).asData?.value, ['call-2-force-false']);

        // Explicit refresh -> force refreshing is true.
        await container.read(provider.notifier).refresh();
        expect(container.read(provider).asData?.value, ['call-3-force-true']);

        // Subsequent revalidate -> back to false.
        await container.read(provider.notifier).revalidate();
        expect(container.read(provider).asData?.value, ['call-4-force-false']);

        expect(observedForceFlags, equals([false, false, true, false]));
      },
    );
  });
}
