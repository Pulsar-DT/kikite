import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/onzoku/onzoku_manager_screen.dart';
import 'package:kikite/features/settings/sections/sonic_settings_section.dart';
import 'package:kikite/features/settings/sections/tagging_settings_section.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _onzokuServer = ServerConfig(
  id: 'srv-onzoku',
  name: 'Onzoku Studio',
  baseUrl: 'https://onzoku.example.com',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
  serverType: 'onzoku',
  onzokuVersion: '1.2.0',
);

const _subsonicServer = ServerConfig(
  id: 'srv-subsonic',
  name: 'Vanilla Subsonic',
  baseUrl: 'https://subsonic.example.com',
  authMode: AuthMode.token,
  username: 'alice',
  credential: 'secret',
  isActive: true,
  serverType: 'subsonic',
  onzokuVersion: '',
);

class _StubOnzokuClient extends SubsonicClient {
  _StubOnzokuClient(super.server)
    : super(
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

  @override
  Future<TaggerStatus> getTaggerStatus() async => const TaggerStatus(
    installed: true,
    pythonAvailable: true,
    fpcalcAvailable: true,
  );

  @override
  Future<List<TaggerQueueItem>> getTaggerQueue() async => const [];

  @override
  Future<OnzokuSonicStatus> getSonicStatus({int? libraryId}) async =>
      const OnzokuSonicStatus(
        installed: true,
        pythonAvailable: true,
        ffmpegAvailable: true,
        enabled: true,
        autoAnalyze: true,
        running: false,
        analyzed: 25,
        total: 50,
        workers: 2,
        maxWorkers: 8,
      );

  @override
  Future<List<OnzokuLibraryItem>> getOnzokuLibraries() async => const [];

  @override
  Future<OnzokuDiscordPresenceConfig> getOnzokuDiscordPresence() async =>
      const OnzokuDiscordPresenceConfig();
}

Future<AppDatabase> _seedDb(ServerConfig? server) async {
  final db = AppDatabase(NativeDatabase.memory());
  if (server != null) {
    await db.upsertServer(server);
  }
  return db;
}

void main() {
  group('OnzokuManagerScreen', () {
    testWidgets(
      'renders all 7 manager areas on desktop and switches areas from rail',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final stubClient = _StubOnzokuClient(_onzokuServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(stubClient),
              uploadSupportedProvider.overrideWith((_) async => true),
              onzokuUploadLibraryProvider.overrideWith((_) async => null),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const OnzokuManagerScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('onzoku-manager-desktop-rail')), findsOneWidget);
        expect(find.byKey(const Key('onzoku-manager-desktop-content')), findsOneWidget);

        for (final area in OnzokuManagerArea.values) {
          expect(find.byKey(Key('onzoku-rail-${area.id}')), findsOneWidget);
          expect(find.text(area.label), findsWidgets);
        }
        expect(OnzokuManagerArea.values.length, 7);

        // Switch through areas via rail items.
        await tester.tap(find.byKey(const Key('onzoku-rail-upload')));
        await tester.pumpAndSettle();
        expect(find.text('Upload music files or archives'), findsOneWidget);

        await tester.tap(find.byKey(const Key('onzoku-rail-keys')));
        await tester.pumpAndSettle();
        expect(find.text('Manage personal API keys'), findsOneWidget);

        await tester.tap(find.byKey(const Key('onzoku-rail-sonic')));
        await tester.pumpAndSettle();
        expect(find.byType(SonicSettingsSection), findsOneWidget);
      },
    );

    testWidgets(
      'supports ?tab=tagging and ?tab=sonic route query parameters via GoRouter',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final stubClient = _StubOnzokuClient(_onzokuServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final router = GoRouter(
          initialLocation: '/onzoku?tab=tagging',
          routes: [
            GoRoute(
              path: '/onzoku',
              builder: (_, state) => OnzokuManagerScreen(
                initialTab: state.uri.queryParameters['tab'],
              ),
            ),
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: Text('Home')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(stubClient),
            ],
            child: MaterialApp.router(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TaggingSettingsSection), findsOneWidget);
        expect(find.byType(SonicSettingsSection), findsNothing);

        router.go('/');
        await tester.pumpAndSettle();
        router.go('/onzoku?tab=sonic');
        await tester.pumpAndSettle();
        expect(find.byType(SonicSettingsSection), findsOneWidget);
        expect(find.byType(TaggingSettingsSection), findsNothing);
      },
    );

    testWidgets(
      'renders all 7 areas in mobile hub and opens sub-page on tap',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final stubClient = _StubOnzokuClient(_onzokuServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(stubClient),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const OnzokuManagerScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('onzoku-manager-mobile-hub')), findsOneWidget);
        for (final area in OnzokuManagerArea.values) {
          expect(find.byKey(Key('onzoku-hub-area-${area.id}')), findsOneWidget);
        }

        await tester.tap(find.byKey(const Key('onzoku-hub-area-sonic')));
        await tester.pumpAndSettle();
        expect(find.byType(SonicSettingsSection), findsOneWidget);
      },
    );

    testWidgets(
      'shows non-Onzoku guard when connected to a standard Subsonic server and returns home',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb(_subsonicServer);
        final fakePlayer = FakePlayerService();
        final stubClient = _StubOnzokuClient(_subsonicServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final router = GoRouter(
          initialLocation: '/onzoku',
          routes: [
            GoRoute(
              path: '/onzoku',
              builder: (_, _) => const OnzokuManagerScreen(),
            ),
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: Text('Home Route')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(stubClient),
            ],
            child: MaterialApp.router(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Not connected to an Onzoku server'), findsOneWidget);
        expect(find.byKey(const Key('onzoku-manager-desktop-rail')), findsNothing);

        await tester.tap(find.text('Return to Kikite'));
        await tester.pumpAndSettle();
        expect(find.text('Home Route'), findsOneWidget);
      },
    );
  });
}
