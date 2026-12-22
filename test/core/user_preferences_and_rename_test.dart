import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/persistence/theme_bootstrap_cache.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/admin/admin_users_keys_views.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _aliceServer = ServerConfig(
  id: 'srv-1',
  name: 'Local Subsonic',
  baseUrl: 'http://localhost:4533',
  authMode: AuthMode.token,
  username: 'alice',
  credential: 'pass-a',
  isActive: true,
);

const _bobServer = ServerConfig(
  id: 'srv-2',
  name: 'Local Subsonic (Bob)',
  baseUrl: 'http://localhost:4533',
  authMode: AuthMode.token,
  username: 'bob',
  credential: 'pass-b',
  isActive: true,
);

const _onzokuAlice = ServerConfig(
  id: 'onz-1',
  name: 'Onzoku',
  baseUrl: 'http://localhost:4500',
  authMode: AuthMode.token,
  username: 'alice',
  credential: 'pass-a',
  serverType: 'onzoku',
  onzokuVersion: '0.9.0',
  isActive: true,
  isAdmin: true,
);

const _onzokuBob = ServerConfig(
  id: 'onz-2',
  name: 'Onzoku Bob',
  baseUrl: 'http://localhost:4500',
  authMode: AuthMode.token,
  username: 'bob',
  credential: 'pass-b',
  serverType: 'onzoku',
  onzokuVersion: '0.9.0',
  isActive: true,
);

class _TestActiveServerNotifier extends Notifier<ServerConfig?> {
  _TestActiveServerNotifier(this._initial);
  final ServerConfig? _initial;

  @override
  ServerConfig? build() => _initial;

  void setServer(ServerConfig? srv) => state = srv;
}

void main() {
  group('Per-user vs. device-local preference isolation', () {
    test(
      'isolates theme/display per user while keeping device-local settings shared',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(_aliceServer));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Wait for initial load for Alice.
        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 40));

        final settings = container.read(settingsProvider.notifier);
        await settings.setTheme(AppThemeMode.light);
        await settings.setAccent(AppAccent.pink);
        await settings.setVolume(0.42);
        await settings.setDesktopCustomTitleBar(true);

        expect(container.read(settingsProvider).themeMode, AppThemeMode.light);
        expect(container.read(settingsProvider).accent, AppAccent.pink);
        expect(container.read(settingsProvider).volume, closeTo(0.42, 0.001));
        expect(container.read(settingsProvider).desktopCustomTitleBar, isTrue);

        // Switch to Bob: per-user prefs reset to defaults, device-local stay shared.
        container.read(activeServerCtrl.notifier).setServer(_bobServer);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        final bobState = container.read(settingsProvider);
        expect(bobState.themeMode, AppThemeMode.dark);
        expect(bobState.accent, AppAccent.teal);
        expect(bobState.volume, closeTo(0.42, 0.001));
        expect(bobState.desktopCustomTitleBar, isTrue);

        // Bob sets his own theme/accent.
        await settings.setTheme(AppThemeMode.amoled);
        await settings.setAccent(AppAccent.orange);
        expect(container.read(settingsProvider).themeMode, AppThemeMode.amoled);
        expect(container.read(settingsProvider).accent, AppAccent.orange);

        // Switch back to Alice: her theme/accent are restored intact.
        container.read(activeServerCtrl.notifier).setServer(_aliceServer);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        final aliceRestored = container.read(settingsProvider);
        expect(aliceRestored.themeMode, AppThemeMode.light);
        expect(aliceRestored.accent, AppAccent.pink);
        expect(aliceRestored.volume, closeTo(0.42, 0.001));
        expect(aliceRestored.desktopCustomTitleBar, isTrue);
      },
    );

    test(
      'migrates legacy unscoped per-user keys to first user without leaking to second user',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.setSetting('appearance.theme', 'light');
        await db.setSetting('appearance.accent', 'purple');
        await db.setSetting('playback.volume', '0.65');

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(_aliceServer));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
          ],
        );
        addTearDown(container.dispose);

        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 40));

        // Alice inherits legacy unscoped keys.
        expect(container.read(settingsProvider).themeMode, AppThemeMode.light);
        expect(container.read(settingsProvider).accent, AppAccent.purple);
        expect(container.read(settingsProvider).volume, closeTo(0.65, 0.001));

        // Switching to Bob does NOT inherit Alice's migrated legacy settings.
        container.read(activeServerCtrl.notifier).setServer(_bobServer);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(container.read(settingsProvider).themeMode, AppThemeMode.dark);
        expect(container.read(settingsProvider).accent, AppAccent.teal);
        expect(container.read(settingsProvider).volume, closeTo(0.65, 0.001));
      },
    );

    test('isolates workspace layouts per user', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final activeServerCtrl = NotifierProvider<
        _TestActiveServerNotifier,
        ServerConfig?
      >(() => _TestActiveServerNotifier(_aliceServer));

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          activeServerProvider.overrideWith(
            (ref) => ref.watch(activeServerCtrl),
          ),
        ],
      );
      addTearDown(container.dispose);

      container.listen(workspaceLayoutProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 30));

      container
          .read(workspaceLayoutProvider.notifier)
          .selectPreset(
            WorkspaceAspectBucket.landscape,
            WorkspacePreset.minimal,
          );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(
        container
            .read(workspaceLayoutProvider)
            .layoutFor(WorkspaceAspectBucket.landscape)
            .preset,
        WorkspacePreset.minimal,
      );

      // Switch to Bob -> Bob gets default foobarStudio preset.
      container.read(activeServerCtrl.notifier).setServer(_bobServer);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(
        container
            .read(workspaceLayoutProvider)
            .layoutFor(WorkspaceAspectBucket.landscape)
            .preset,
        WorkspacePreset.foobarStudio,
      );

      // Switch back to Alice -> Alice's minimal preset is restored.
      container.read(activeServerCtrl.notifier).setServer(_aliceServer);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(
        container
            .read(workspaceLayoutProvider)
            .layoutFor(WorkspaceAspectBucket.landscape)
            .preset,
        WorkspacePreset.minimal,
      );
    });
  });

  group('Onzoku user preferences sync', () {
    setUp(() {
      SettingsNotifier.syncPushDebounce = const Duration(milliseconds: 40);
    });

    tearDown(() {
      SettingsNotifier.syncPushDebounce = const Duration(milliseconds: 600);
    });

    test(
      'pulls preferences on login/switch and pushes debounced updates on per-user change',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final requests = <({String method, String path, Map<String, dynamic>? body})>[];
        final remoteByUser = <String, Map<String, dynamic>>{
          'alice': {
            'appearance.theme': 'light',
            'appearance.accent': 'purple',
            'playback.gapless': 'false',
          },
          'bob': <String, dynamic>{}, // Empty on first login -> should seed!
        };

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(_onzokuAlice));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
            userPreferencesClientFactoryProvider.overrideWithValue((srv) {
              return SubsonicClient(
                srv,
                httpClient: MockClient((req) async {
                  final body = req.body.isNotEmpty
                      ? jsonDecode(req.body) as Map<String, dynamic>
                      : null;
                  requests.add((
                    method: req.method,
                    path: req.url.path,
                    body: body,
                  ));
                  if (req.method == 'GET' &&
                      req.url.path.endsWith('/rest/onzoku/user/preferences')) {
                    return http.Response(
                      jsonEncode({
                        'preferences': remoteByUser[srv.username] ?? {},
                        'updatedAt': 1700000000,
                      }),
                      200,
                    );
                  }
                  if (req.method == 'PUT' &&
                      req.url.path.endsWith('/rest/onzoku/user/preferences')) {
                    final prefs =
                        body?['preferences'] as Map<String, dynamic>? ?? {};
                    remoteByUser[srv.username] = Map<String, dynamic>.from(
                      prefs,
                    );
                    return http.Response(jsonEncode({'ok': true}), 200);
                  }
                  return http.Response('{}', 200);
                }),
              );
            }),
          ],
        );
        addTearDown(container.dispose);

        // Initial load for Alice pulls from Onzoku and applies to state & DB.
        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 60));

        final aliceState = container.read(settingsProvider);
        expect(aliceState.themeMode, AppThemeMode.light);
        expect(aliceState.accent, AppAccent.purple);
        expect(aliceState.gaplessEnabled, isFalse);
        expect(
          requests.where(
            (r) =>
                r.method == 'GET' &&
                r.path.endsWith('/rest/onzoku/user/preferences'),
          ),
          hasLength(1),
        );

        // Changing a device-local setting must NOT push to Onzoku.
        requests.clear();
        await container.read(settingsProvider.notifier).setVolume(0.35);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(
          requests.where((r) => r.method == 'PUT'),
          isEmpty,
        );

        // Changing a per-user setting schedules a debounced PUT push.
        await container
            .read(settingsProvider.notifier)
            .setTheme(AppThemeMode.amoled);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        final puts = requests
            .where(
              (r) =>
                  r.method == 'PUT' &&
                  r.path.endsWith('/rest/onzoku/user/preferences'),
            )
            .toList();
        expect(puts, hasLength(1));
        expect(puts.single.body?['merge'], isFalse);
        final pushedPrefs =
            puts.single.body?['preferences'] as Map<String, dynamic>;
        expect(pushedPrefs['appearance.theme'], 'amoled');
        expect(pushedPrefs['appearance.accent'], 'purple');
        expect(pushedPrefs.containsKey('playback.volume'), isFalse);

        // Switching to Bob (whose server prefs are empty) pulls GET then seeds PUT once.
        requests.clear();
        container.read(activeServerCtrl.notifier).setServer(_onzokuBob);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(
          requests.any(
            (r) =>
                r.method == 'GET' &&
                r.path.endsWith('/rest/onzoku/user/preferences'),
          ),
          isTrue,
        );
        expect(
          requests.any(
            (r) =>
                r.method == 'PUT' &&
                r.path.endsWith('/rest/onzoku/user/preferences'),
          ),
          isTrue,
        );
        expect(remoteByUser['bob']?['appearance.theme'], 'dark');
      },
    );

    test(
      'syncs appearance.locale across pull, push, system-default reset, and per-user isolation',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final remoteByUser = <String, Map<String, dynamic>>{
          'alice': {
            'appearance.theme': 'dark',
            'appearance.locale': 'zh',
          },
          'bob': {
            'appearance.theme': 'light',
            'appearance.locale': 'fr',
          },
        };

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(_onzokuAlice));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
            userPreferencesClientFactoryProvider.overrideWithValue((srv) {
              return SubsonicClient(
                srv,
                httpClient: MockClient((req) async {
                  final body = req.body.isNotEmpty
                      ? jsonDecode(req.body) as Map<String, dynamic>
                      : null;
                  if (req.method == 'GET' &&
                      req.url.path.endsWith('/rest/onzoku/user/preferences')) {
                    return http.Response(
                      jsonEncode({
                        'preferences': remoteByUser[srv.username] ?? {},
                        'updatedAt': 1700000000,
                      }),
                      200,
                    );
                  }
                  if (req.method == 'PUT' &&
                      req.url.path.endsWith('/rest/onzoku/user/preferences')) {
                    final prefs =
                        body?['preferences'] as Map<String, dynamic>? ?? {};
                    final merge = body?['merge'] == true;
                    if (merge) {
                      remoteByUser[srv.username] = {
                        ...?remoteByUser[srv.username],
                        ...prefs,
                      };
                    } else {
                      remoteByUser[srv.username] = Map<String, dynamic>.from(
                        prefs,
                      );
                    }
                    return http.Response(jsonEncode({'ok': true}), 200);
                  }
                  return http.Response('{}', 200);
                }),
              );
            }),
          ],
        );
        addTearDown(container.dispose);

        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 60));

        // Pulls Alice's synced locale and mirrors it to boot.locale.
        expect(container.read(settingsProvider).appLocale, 'zh');
        expect((await db.loadAllSettings())['boot.locale'], 'zh');

        // Updating Alice's locale pushes to Onzoku and updates boot.locale.
        await container.read(settingsProvider.notifier).setAppLocale('ja');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(container.read(settingsProvider).appLocale, 'ja');
        expect(remoteByUser['alice']?['appearance.locale'], 'ja');
        expect((await db.loadAllSettings())['boot.locale'], 'ja');

        // Switching to System default (null) pushes '' so other devices clear too.
        await container.read(settingsProvider.notifier).setAppLocale(null);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(container.read(settingsProvider).appLocale, isNull);
        expect(remoteByUser['alice']?['appearance.locale'], '');
        expect((await db.loadAllSettings())['boot.locale'], '');

        // Switching to Bob loads Bob's own synced locale without leaking Alice's.
        container.read(activeServerCtrl.notifier).setServer(_onzokuBob);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(container.read(settingsProvider).appLocale, 'fr');
        expect((await db.loadAllSettings())['boot.locale'], 'fr');

        // Logging out keeps the last boot locale on the login screen.
        container.read(activeServerCtrl.notifier).setServer(null);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(container.read(settingsProvider).appLocale, 'fr');
      },
    );

    test(
      'migrates pre-login/legacy locale to server when unset, while existing server locale wins',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.setSetting(kLegacyUserPrefsMigratedKey, 'true');

        final remoteByUser = <String, Map<String, dynamic>>{
          // Alice has older synced preferences without appearance.locale yet.
          'alice': {'appearance.theme': 'amoled'},
          // Bob already has a synced locale on Onzoku.
          'bob': {'appearance.theme': 'dark', 'appearance.locale': 'ko'},
        };

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(null));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
            userPreferencesClientFactoryProvider.overrideWithValue((srv) {
              return SubsonicClient(
                srv,
                httpClient: MockClient((req) async {
                  final body = req.body.isNotEmpty
                      ? jsonDecode(req.body) as Map<String, dynamic>
                      : null;
                  if (req.method == 'GET' &&
                      req.url.path.endsWith('/rest/onzoku/user/preferences')) {
                    return http.Response(
                      jsonEncode({
                        'preferences': remoteByUser[srv.username] ?? {},
                        'updatedAt': 1700000000,
                      }),
                      200,
                    );
                  }
                  if (req.method == 'PUT' &&
                      req.url.path.endsWith('/rest/onzoku/user/preferences')) {
                    final prefs =
                        body?['preferences'] as Map<String, dynamic>? ?? {};
                    remoteByUser[srv.username] = Map<String, dynamic>.from(
                      prefs,
                    );
                    return http.Response(jsonEncode({'ok': true}), 200);
                  }
                  return http.Response('{}', 200);
                }),
              );
            }),
          ],
        );
        addTearDown(container.dispose);

        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 40));

        // User picks zh_TW on the login screen before signing in as Alice.
        await container.read(settingsProvider.notifier).setAppLocale('zh_TW');
        expect(container.read(settingsProvider).appLocale, 'zh_TW');

        // Signing in as Alice preserves zh_TW and pushes it to Onzoku since
        // Alice's server preferences did not have appearance.locale yet.
        container.read(activeServerCtrl.notifier).setServer(_onzokuAlice);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(container.read(settingsProvider).themeMode, AppThemeMode.amoled);
        expect(container.read(settingsProvider).appLocale, 'zh_TW');
        expect(remoteByUser['alice']?['appearance.locale'], 'zh_TW');

        // Logging out, picking 'es' on the login screen, then signing in as Bob
        // lets Bob's existing Onzoku preference ('ko') win.
        container.read(activeServerCtrl.notifier).setServer(null);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await container.read(settingsProvider.notifier).setAppLocale('es');
        container.read(activeServerCtrl.notifier).setServer(_onzokuBob);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(container.read(settingsProvider).appLocale, 'ko');
        expect(remoteByUser['bob']?['appearance.locale'], 'ko');
      },
    );
  });

  group('Boot appearance cache & startup race prevention', () {
    test(
      'hydrates synchronously from initialBootAppearanceProvider and _load() with srv == null never clobbers boot theme',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        // Simulate migrated DB: scoped keys exist for Alice, no unscoped appearance.* keys.
        await db.setSetting(kLegacyUserPrefsMigratedKey, 'true');
        await db.setSetting(
          scopedUserSettingKey(
            _aliceServer.id,
            _aliceServer.username,
            'appearance.theme',
          ),
          'light',
        );
        await db.setSetting(
          scopedUserSettingKey(
            _aliceServer.id,
            _aliceServer.username,
            'appearance.accent',
          ),
          'pink',
        );
        await db.setSetting(
          scopedUserSettingKey(
            _aliceServer.id,
            _aliceServer.username,
            'appearance.ambience',
          ),
          'gradient',
        );
        await db.setSetting(
          scopedUserSettingKey(
            _aliceServer.id,
            _aliceServer.username,
            'player.expandedShowVisualizer',
          ),
          'true',
        );
        await db.setSetting(
          scopedUserSettingKey(
            _aliceServer.id,
            _aliceServer.username,
            'appearance.locale',
          ),
          'ja',
        );

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(null));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            initialBootAppearanceProvider.overrideWithValue(
              const BootAppearanceCache(
                themeId: 'light',
                accentId: 'pink',
                ambienceId: 'gradient',
                showVisualizer: true,
                localeCode: 'ja',
              ),
            ),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Frame 0 (synchronous, before _load() finishes): already hydrated!
        final sub = container.listen(settingsProvider, (_, _) {});
        addTearDown(sub.close);
        final initial = sub.read();
        expect(initial.themeMode, AppThemeMode.light);
        expect(initial.accent, AppAccent.pink);
        expect(initial.ambienceStyle, AmbienceStyle.gradient);
        expect(initial.expandedShowVisualizer, isTrue);
        expect(initial.appLocale, 'ja');

        // Let _load() complete while activeServerProvider is still null.
        await Future<void>.delayed(const Duration(milliseconds: 40));
        final afterNullLoad = container.read(settingsProvider);
        expect(afterNullLoad.loaded, isTrue);
        expect(afterNullLoad.themeMode, AppThemeMode.light);
        expect(afterNullLoad.accent, AppAccent.pink);
        expect(afterNullLoad.ambienceStyle, AmbienceStyle.gradient);
        expect(afterNullLoad.expandedShowVisualizer, isTrue);
        expect(afterNullLoad.appLocale, 'ja');

        // Once ServersNotifier resolves activeServerProvider -> Alice loads and mirrors boot.* keys.
        container.read(activeServerCtrl.notifier).setServer(_aliceServer);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        final afterAlice = container.read(settingsProvider);
        expect(afterAlice.themeMode, AppThemeMode.light);
        expect(afterAlice.accent, AppAccent.pink);
        expect(afterAlice.ambienceStyle, AmbienceStyle.gradient);
        expect(afterAlice.expandedShowVisualizer, isTrue);
        expect(afterAlice.appLocale, 'ja');

        final allSettings = await db.loadAllSettings();
        expect(allSettings['boot.theme'], 'light');
        expect(allSettings['boot.accent'], 'pink');
        expect(allSettings['boot.ambience'], 'gradient');
        expect(allSettings['boot.showVisualizer'], 'true');
        expect(allSettings['boot.locale'], 'ja');
      },
    );

    test(
      'falls back to boot.* mirror keys in DB during _load() when srv == null and sync boot cache is empty',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.setSetting(kLegacyUserPrefsMigratedKey, 'true');
        await db.setSetting('boot.theme', 'amoled');
        await db.setSetting('boot.accent', 'orange');
        await db.setSetting('boot.ambience', 'none');
        await db.setSetting('boot.showVisualizer', 'true');

        final activeServerCtrl = NotifierProvider<
          _TestActiveServerNotifier,
          ServerConfig?
        >(() => _TestActiveServerNotifier(null));

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            initialBootAppearanceProvider.overrideWithValue(
              const BootAppearanceCache(),
            ),
            activeServerProvider.overrideWith(
              (ref) => ref.watch(activeServerCtrl),
            ),
          ],
        );
        addTearDown(container.dispose);

        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 40));

        final loaded = container.read(settingsProvider);
        expect(loaded.loaded, isTrue);
        expect(loaded.themeMode, AppThemeMode.amoled);
        expect(loaded.accent, AppAccent.orange);
        expect(loaded.ambienceStyle, AmbienceStyle.none);
        expect(loaded.expandedShowVisualizer, isTrue);
      },
    );
  });

  group('Admin user rename', () {
    test('SubsonicClient.updateUser sends newUsername when provided', () async {
      final captured = <Uri>[];
      final client = SubsonicClient(
        _onzokuAlice,
        httpClient: MockClient((req) async {
          captured.add(req.url);
          return http.Response(
            jsonEncode({
              'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
            }),
            200,
          );
        }),
      );

      await client.updateUser(
        username: 'admin',
        newUsername: 'rain',
        email: 'rain@example.com',
      );
      expect(captured.last.path, '/rest/updateUser.view');
      expect(captured.last.queryParameters['username'], 'admin');
      expect(captured.last.queryParameters['newUsername'], 'rain');

      await client.updateUser(username: 'rain', email: 'rain2@example.com');
      expect(captured.last.queryParameters['username'], 'rain');
      expect(captured.last.queryParameters.containsKey('newUsername'), isFalse);
    });

    test(
      'ServersNotifier.updateActiveUsername updates ServerConfig.username and migrates per-user settings scope',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        const initialAdmin = ServerConfig(
          id: 'srv-admin',
          name: 'Onzoku',
          baseUrl: 'http://localhost:4500',
          authMode: AuthMode.token,
          username: 'admin',
          credential: 'secret',
          isActive: true,
          isAdmin: true,
          serverType: 'onzoku',
          onzokuVersion: '0.9.0',
        );
        await db.upsertServer(initialAdmin);
        await db.setActiveServer(initialAdmin.id);
        await db.setSetting(
          scopedUserSettingKey(initialAdmin.id, 'admin', 'appearance.theme'),
          'light',
        );
        await db.setSetting(
          scopedUserSettingKey(initialAdmin.id, 'admin', 'appearance.accent'),
          'pink',
        );

        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            userPreferencesClientFactoryProvider.overrideWithValue(
              (srv) => SubsonicClient(
                srv,
                httpClient: MockClient(
                  (_) async => http.Response(
                    jsonEncode({'preferences': <String, dynamic>{}, 'updatedAt': 0}),
                    200,
                  ),
                ),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(serversProvider.notifier).load(force: true);
        container.listen(settingsProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(container.read(activeServerProvider)?.username, 'admin');
        expect(container.read(settingsProvider).themeMode, AppThemeMode.light);

        await container
            .read(serversProvider.notifier)
            .updateActiveUsername('rain');
        await Future<void>.delayed(const Duration(milliseconds: 40));

        // Active server state & DB both reflect the new username.
        expect(container.read(activeServerProvider)?.username, 'rain');
        final persistedServers = await db.loadServers();
        expect(persistedServers.single.username, 'rain');

        // Per-user settings scope migrated seamlessly to `rain`.
        final allSettings = await db.loadAllSettings();
        expect(
          allSettings[scopedUserSettingKey(
            initialAdmin.id,
            'rain',
            'appearance.theme',
          )],
          'light',
        );
        expect(
          allSettings.containsKey(
            scopedUserSettingKey(initialAdmin.id, 'admin', 'appearance.theme'),
          ),
          isFalse,
        );
        expect(container.read(settingsProvider).themeMode, AppThemeMode.light);
        expect(container.read(settingsProvider).accent, AppAccent.pink);
      },
    );

    testWidgets(
      'AdminUsersTab enables username rename on Onzoku and triggers onCurrentUserRenamed for self',
      (tester) async {
        final captured = <Uri>[];
        final client = SubsonicClient(
          _onzokuAlice,
          httpClient: MockClient((req) async {
            captured.add(req.url);
            return http.Response(
              jsonEncode({
                'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
              }),
              200,
            );
          }),
        );

        String? renamedTo;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: AdminUsersTab(
                client: client,
                users: const [
                  SubsonicUser(username: 'alice', adminRole: true),
                ],
                libraries: const [],
                currentUsername: 'alice',
                onRefresh: () async {},
                onCurrentUserRenamed: (newUsername) async {
                  renamedTo = newUsername;
                },
              ),
            ),
          ),
        );

        await tester.tap(find.byTooltip('Edit user'));
        await tester.pumpAndSettle();

        final usernameField = find.widgetWithText(TextField, 'alice');
        expect(usernameField, findsOneWidget);
        expect(tester.widget<TextField>(usernameField).enabled, isTrue);

        await tester.enterText(usernameField, 'alice_renamed');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(captured, hasLength(1));
        expect(captured.single.queryParameters['username'], 'alice');
        expect(captured.single.queryParameters['newUsername'], 'alice_renamed');
        expect(renamedTo, 'alice_renamed');
      },
    );

    testWidgets(
      'AdminUsersTab keeps username disabled for non-Onzoku servers',
      (tester) async {
        final client = SubsonicClient(
          _aliceServer,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: AdminUsersTab(
                client: client,
                users: const [
                  SubsonicUser(username: 'alice', adminRole: true),
                ],
                libraries: const [],
                currentUsername: 'alice',
                onRefresh: () async {},
              ),
            ),
          ),
        );

        await tester.tap(find.byTooltip('Edit user'));
        await tester.pumpAndSettle();

        final usernameField = find.widgetWithText(TextField, 'alice');
        expect(usernameField, findsOneWidget);
        expect(tester.widget<TextField>(usernameField).enabled, isFalse);
      },
    );
  });
}
