import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';

export 'swr_reconnect_bus.dart' show SwrReconnectBus;

/// Base [AsyncNotifier] implementing local-first Stale-While-Revalidate (SWR):
///
/// 1. Checks L1 in-memory [ServerCache].
/// 2. Checks L2 persistent Drift `ui_cache_entries` table.
///    - On L2 hit: immediately returns cached `T` (`AsyncData` on startup,
///      working both online and offline) and kicks off silent background
///      revalidation (skipped when [isDeviceOfflineProvider] is true).
///    - Background revalidation only emits `state = AsyncData(fresh)` when the
///      encoded JSON payload actually changed, and keeps stale `AsyncData` on
///      network error.
/// 3. On L2 miss: fetches from remote, populates L1 + L2, and returns fresh `T`.
abstract class StaleWhileRevalidateNotifier<T> extends AsyncNotifier<T> {
  StaleWhileRevalidateNotifier({
    this.minRevalidateInterval = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Minimum age of an L2 cached entry before a background revalidation is
  /// triggered on `build()` or reconnect. Explicit [refresh] always
  /// revalidates.
  final Duration minRevalidateInterval;
  final DateTime Function() _clock;

  int _epoch = 0;
  String? _lastJson;
  bool _needsRevalidation = false;
  String? _needsRevalidationServerId;
  DateTime? _lastFreshAt;
  String? _lastFreshServerId;
  bool _revalidating = false;
  bool _isForceRefreshing = false;

  /// True while [fetchRemote] is executing as part of an explicit [refresh]
  /// call, allowing subclasses to bypass server-side caches or rotate picks.
  @protected
  bool get isForceRefreshing => _isForceRefreshing;

  /// Unique cache key for this resource (e.g. `'homeFeed'`, `'playlists'`).
  String get cacheKey;

  /// Empty fallback returned when no server/client is active.
  T get emptyValue;

  /// Decodes a JSON-decoded payload back into `T`.
  T decodePayload(Object? decoded);

  /// Encodes `T` into a JSON-encodable structure (`Map`, `List`, primitive).
  Object? encodePayload(T value);

  /// Fetches fresh data from the active server.
  Future<T> fetchRemote(ServerConfig srv, SubsonicClient client);

  /// Whether [value] should be persisted to L2 Drift cache.
  bool shouldPersist(T value) => true;

  /// Optional hook invoked after a fresh remote fetch succeeds.
  void onFreshData(ServerConfig srv, T value) {}

  /// Optional hook called in [build] to watch additional providers (such as
  /// global library folder filters) that should invalidate and reload this
  /// resource when changed.
  void watchDependencies() {}

  String _scopeKeyFor(ServerConfig srv) {
    final user = srv.username.trim();
    return user.isNotEmpty ? '${srv.id}::$user' : srv.id;
  }

  @override
  Future<T> build() async {
    final reconnectBus = ref.watch(swrReconnectBusProvider);
    final unsubscribeReconnect = reconnectBus.register(() {
      if (!ref.mounted) return;
      unawaited(revalidateIfStale());
    });
    ref.onDispose(unsubscribeReconnect);

    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    watchDependencies();
    final epoch = ++_epoch;
    _revalidating = false;
    _isForceRefreshing = false;
    _lastJson = null;

    if (srv == null || client == null) {
      _needsRevalidation = false;
      _needsRevalidationServerId = null;
      _lastFreshAt = null;
      _lastFreshServerId = null;
      return emptyValue;
    }

    final cache = ref.read(serverCacheProvider);
    final l1 = cache.get<T>(srv.id, cacheKey);
    if (l1 != null) {
      if (_needsRevalidation && _needsRevalidationServerId == srv.id) {
        unawaited(_revalidate(srv, client, epoch));
      }
      return l1;
    }

    final scopeKey = _scopeKeyFor(srv);
    try {
      final entry = await ref
          .read(appDatabaseProvider)
          .readUiCache(scopeKey, cacheKey);
      if (!ref.mounted) return emptyValue;
      if (epoch != _epoch) {
        return state.asData?.value ??
            cache.get<T>(srv.id, cacheKey) ??
            emptyValue;
      }
      if (entry != null && entry.payloadJson.isNotEmpty) {
        final decoded = decodePayload(jsonDecode(entry.payloadJson));
        cache.set(srv.id, cacheKey, decoded);
        _lastJson = entry.payloadJson;
        _lastFreshAt = entry.updatedAt;
        _lastFreshServerId = srv.id;
        final age = _clock().difference(entry.updatedAt);
        final isFreshEnough =
            minRevalidateInterval > Duration.zero &&
            age >= Duration.zero &&
            age < minRevalidateInterval;
        if (isFreshEnough) {
          _needsRevalidation = false;
          _needsRevalidationServerId = null;
        } else {
          _needsRevalidation = true;
          _needsRevalidationServerId = srv.id;
          unawaited(_revalidate(srv, client, epoch));
        }
        return decoded;
      }
    } catch (_) {
      // Ignore corrupt cache rows or closed DB during teardown.
    }

    final fresh = await fetchRemote(srv, client);
    if (!ref.mounted) return emptyValue;
    if (epoch != _epoch) {
      return state.asData?.value ??
          cache.get<T>(srv.id, cacheKey) ??
          emptyValue;
    }
    _needsRevalidation = false;
    _needsRevalidationServerId = null;
    _lastFreshAt = _clock();
    _lastFreshServerId = srv.id;
    cache.set(srv.id, cacheKey, fresh);
    _persistAsync(scopeKey, fresh);
    onFreshData(srv, fresh);
    return fresh;
  }

  void _persistAsync(String scopeKey, T value) {
    if (!shouldPersist(value)) return;
    try {
      final encoded = jsonEncode(encodePayload(value));
      _lastJson = encoded;
      unawaited(
        ref
            .read(appDatabaseProvider)
            .writeUiCache(scopeKey, cacheKey, encoded)
            .catchError((_) {}),
      );
    } catch (_) {
      // Best-effort L2 persistence.
    }
  }

  Future<void> _revalidate(
    ServerConfig srv,
    SubsonicClient client,
    int epoch, {
    bool force = false,
  }) async {
    if (!ref.mounted || epoch != _epoch) return;
    if (!force && ref.read(isDeviceOfflineProvider)) return;

    _revalidating = true;
    _isForceRefreshing = force;
    final scopeKey = _scopeKeyFor(srv);
    try {
      final fresh = await fetchRemote(srv, client);
      if (!ref.mounted || epoch != _epoch) return;
      _needsRevalidation = false;
      _needsRevalidationServerId = null;
      _lastFreshAt = _clock();
      _lastFreshServerId = srv.id;

      final cache = ref.read(serverCacheProvider);
      cache.set(srv.id, cacheKey, fresh);

      String? freshJson;
      if (shouldPersist(fresh)) {
        try {
          freshJson = jsonEncode(encodePayload(fresh));
          unawaited(
            ref
                .read(appDatabaseProvider)
                .writeUiCache(scopeKey, cacheKey, freshJson)
                .catchError((_) {}),
          );
        } catch (_) {}
      }

      final changed =
          freshJson == null ||
          freshJson != _lastJson ||
          state.hasError ||
          !state.hasValue;
      if (freshJson != null) {
        _lastJson = freshJson;
      }
      if (changed) {
        state = AsyncData(fresh);
      }
      onFreshData(srv, fresh);
    } catch (e, st) {
      if (!ref.mounted || epoch != _epoch) return;
      _needsRevalidation = true;
      _needsRevalidationServerId = srv.id;
      // Preserve stale AsyncData on network/transient errors so cached UI stays usable.
      if (!state.hasValue) {
        state = AsyncError(e, st);
      }
    } finally {
      if (epoch == _epoch) {
        _revalidating = false;
        _isForceRefreshing = false;
      }
    }
  }

  bool _isStaleFor(ServerConfig srv) {
    if (state.hasError) return true;
    if (_needsRevalidation && _needsRevalidationServerId == srv.id) return true;
    if (!state.hasValue) return false;
    if (_lastFreshServerId != srv.id || _lastFreshAt == null) return true;
    if (minRevalidateInterval <= Duration.zero) return true;
    final age = _clock().difference(_lastFreshAt!);
    return age < Duration.zero || age >= minRevalidateInterval;
  }

  /// Silently revalidates in the background when this notifier's cached data is
  /// stale, previously failed to revalidate, or is in an error state.
  ///
  /// Fresh data (fetched within [minRevalidateInterval]) is skipped to avoid
  /// redundant network requests on reconnect. Currently displayed cached data
  /// is never wiped while revalidating.
  Future<void> revalidateIfStale() async {
    if (!ref.mounted || _revalidating) return;
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null || client == null) return;
    if (ref.read(isDeviceOfflineProvider)) return;
    if (!_isStaleFor(srv)) return;

    final epoch = ++_epoch;
    await _revalidate(srv, client, epoch, force: false);
  }

  /// Explicit pull-to-refresh (or retry from error) without flashing a loading
  /// skeleton when cached data is already displayed.
  Future<void> refresh() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null || client == null) return;
    ref.read(serverCacheProvider).invalidate(srv.id, cacheKey);
    final epoch = ++_epoch;
    if (!state.hasValue) {
      state = const AsyncLoading();
    }
    await _revalidate(srv, client, epoch, force: true);
  }

  /// Silent background revalidation after a local mutation (e.g. star/playlist edit).
  Future<void> revalidate() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null || client == null) return;
    ref.read(serverCacheProvider).invalidate(srv.id, cacheKey);
    final epoch = ++_epoch;
    await _revalidate(srv, client, epoch, force: false);
  }

  /// Updates L1, L2, and in-memory state when another provider fetched fresher
  /// data for the same resource (e.g. `libraryOverview` refreshing `starred`).
  void syncFromExternal(ServerConfig srv, T value) {
    if (!ref.mounted) return;
    final active = ref.read(activeServerProvider);
    if (active == null || active.id != srv.id) return;
    _epoch++;
    _revalidating = false;
    if (_needsRevalidationServerId == srv.id) {
      _needsRevalidation = false;
      _needsRevalidationServerId = null;
    }
    _lastFreshAt = _clock();
    _lastFreshServerId = srv.id;
    final scopeKey = _scopeKeyFor(srv);
    ref.read(serverCacheProvider).set(srv.id, cacheKey, value);
    String? freshJson;
    if (shouldPersist(value)) {
      try {
        freshJson = jsonEncode(encodePayload(value));
        unawaited(
          ref
              .read(appDatabaseProvider)
              .writeUiCache(scopeKey, cacheKey, freshJson)
              .catchError((_) {}),
        );
      } catch (_) {}
    }
    final changed =
        freshJson == null || freshJson != _lastJson || !state.hasValue;
    if (freshJson != null) {
      _lastJson = freshJson;
    }
    if (changed) {
      state = AsyncData(value);
    }
  }
}
