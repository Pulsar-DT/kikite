import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/platform/tv_mode.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/sections/appearance_settings_section.dart';
import 'package:kikite/features/settings/sections/server_settings_section.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const platformModeChannel = MethodChannel('com.pulsar.kikite/platform_mode');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TvPlatformDetector.resetCacheForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformModeChannel, null);
  });

  group('TvPlatformDetector', () {
    test('returns false on non-Android platforms without calling channel', () async {
      var called = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platformModeChannel, (call) async {
            called = true;
            return true;
          });

      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(await TvPlatformDetector.isAndroidTv(), isFalse);
      expect(called, isFalse);
    });

    test('queries platform_mode channel on Android and caches result', () async {
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platformModeChannel, (call) async {
            if (call.method == 'isTelevision') {
              calls++;
              return true;
            }
            return null;
          });

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await TvPlatformDetector.isAndroidTv(), isTrue);
      expect(await TvPlatformDetector.isAndroidTv(), isTrue);
      expect(calls, 1);
    });

    test('returns false safely on MissingPluginException', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await TvPlatformDetector.isAndroidTv(), isFalse);
    });
  });

  group('TV mode settings & providers', () {
    test('persists TV settings and resolves isTvModeProvider', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          isAndroidTvProvider.overrideWith((ref) async => true),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final notifier = container.read(settingsProvider.notifier);
      for (var i = 0; i < 20; i++) {
        if (container.read(settingsProvider).loaded) break;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      // Defaults
      final initial = container.read(settingsProvider);
      expect(initial.tvModePreference, TvModePreference.auto);
      expect(initial.tvScreensaverSeconds, 20);
      expect(initial.tvOledBurnInShift, isTrue);
      expect(initial.tvAutoAdvertiseSession, isTrue);

      // Wait for isAndroidTvProvider to resolve -> auto resolves to true.
      await container.read(isAndroidTvProvider.future);
      expect(container.read(isTvModeProvider), isTrue);

      // Explicit off overrides Android TV detection.
      await notifier.setTvModePreference(TvModePreference.off);
      expect(container.read(isTvModeProvider), isFalse);

      // Explicit on enables TV mode.
      await notifier.setTvModePreference(TvModePreference.on);
      expect(container.read(isTvModeProvider), isTrue);

      await notifier.setTvScreensaverSeconds(45);
      await notifier.setTvOledBurnInShift(false);
      await notifier.setTvAutoAdvertiseSession(false);

      final updated = container.read(settingsProvider);
      expect(updated.tvScreensaverSeconds, 45);
      expect(updated.tvOledBurnInShift, isFalse);
      expect(updated.tvAutoAdvertiseSession, isFalse);

      final persisted = await db.loadAllSettings();
      expect(persisted['ui.tvMode'], 'on');
      expect(persisted['tv.screensaverSeconds'], '45');
      expect(persisted['tv.oledShift'], 'false');
      expect(persisted['tv.autoAdvertiseSession'], 'false');
    });
  });

  group('Onzoku device pairing client methods', () {
    test('startDevicePair, pollDevicePair, and approveDevicePair', () async {
      final requests = <({String method, String path, String query, String body})>[];
      final mockClient = MockClient((req) async {
        requests.add((
          method: req.method,
          path: req.url.path,
          query: req.url.query,
          body: req.body,
        ));
        if (req.url.path.endsWith('/rest/onzoku/devicePair/start')) {
          return http.Response(
            jsonEncode({
              'code': 'K7M9P2',
              'pollToken': 'poll-tok-1',
              'expiresAt': '2026-12-19T02:00:00Z',
              'approveUrl': 'https://music.example.com/pair/K7M9P2',
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/devicePair/poll')) {
          return http.Response(
            jsonEncode({
              'status': 'approved',
              'username': 'rain',
              'apiKey': 'onz_secret_key',
              'label': 'Living Room TV',
              'serverName': 'Onzoku Home',
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/devicePair/approve')) {
          return http.Response(
            jsonEncode({'ok': true, 'label': 'Living Room TV'}),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final startRes = await SubsonicClient.startDevicePair(
        'https://music.example.com',
        deviceName: 'Living Room TV',
        httpClient: mockClient,
      );
      expect(startRes.code, 'K7M9P2');
      expect(startRes.pollToken, 'poll-tok-1');
      expect(startRes.expiresAt, '2026-12-19T02:00:00Z');
      expect(startRes.approveUrl, 'https://music.example.com/pair/K7M9P2');

      final pollRes = await SubsonicClient.pollDevicePair(
        'https://music.example.com',
        'poll-tok-1',
        httpClient: mockClient,
      );
      expect(pollRes.status, 'approved');
      expect(pollRes.isApproved, isTrue);
      expect(pollRes.isTerminal, isTrue);
      expect(pollRes.username, 'rain');
      expect(pollRes.apiKey, 'onz_secret_key');
      expect(pollRes.label, 'Living Room TV');
      expect(pollRes.serverName, 'Onzoku Home');

      const srv = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        username: 'rain',
        credential: 'onz_admin_key',
        isActive: true,
        serverType: 'Onzoku',
      );
      final client = SubsonicClient(srv, httpClient: mockClient);
      final approveRes = await client.approveDevicePair(
        'K7M9P2',
        deviceName: 'Living Room TV',
      );
      expect(approveRes['ok'], isTrue);

      expect(requests, hasLength(3));
      expect(requests[0].method, 'POST');
      expect(jsonDecode(requests[0].body), {'deviceName': 'Living Room TV'});
      expect(requests[1].method, 'GET');
      expect(requests[1].query, contains('pollToken=poll-tok-1'));
      expect(requests[2].method, 'POST');
      expect(jsonDecode(requests[2].body), {
        'code': 'K7M9P2',
        'deviceName': 'Living Room TV',
      });
    });
  });

  group('Settings UI controls', () {
    testWidgets('AppearanceSettingsSection toggles TV / 10-Foot Mode', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(FakePlayerService()),
            isAndroidTvProvider.overrideWith((ref) async => false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: AppearanceSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TV / 10-Foot Mode'), findsOneWidget);
      await tester.ensureVisible(find.text('On'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('On'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AppearanceSettingsSection)),
      );
      expect(
        container.read(settingsProvider).tvModePreference,
        TvModePreference.on,
      );
      expect(container.read(isTvModeProvider), isTrue);
    });

    testWidgets('ServerSettingsSection opens Pair a TV / Device dialog and submits code', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      const srv = ServerConfig(
        id: 'srv-onz',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        username: 'rain',
        credential: 'onz_key',
        isActive: true,
        serverType: 'Onzoku',
      );
      await db.upsertServer(srv);
      addTearDown(db.close);

      String? submittedCode;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/rest/onzoku/devicePair/approve')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          submittedCode = body['code'] as String?;
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
        );
      });
      final fakeClient = SubsonicClient(srv, httpClient: mockHttp);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(FakePlayerService()),
            subsonicClientProvider.overrideWithValue(fakeClient),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: ServerSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pairRow = find.byKey(const Key('settings-server-pair-device'));
      expect(pairRow, findsOneWidget);
      await tester.tap(pairRow);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('pair-device-code-input')),
        'ab12cd',
      );
      await tester.tap(find.byKey(const Key('pair-device-submit')));
      await tester.pumpAndSettle();

      expect(submittedCode, 'AB12CD');
      expect(find.text('Device paired successfully.'), findsOneWidget);
    });
  });
}
