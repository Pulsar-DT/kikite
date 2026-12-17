import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  Future<void> pumpSettingsScreen(
    WidgetTester tester, {
    required Size size,
    ServerConfig? server,
  }) async {
    final db = AppDatabase(NativeDatabase.memory());
    if (server != null) {
      await db.upsertServer(server);
    }
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Mobile Category Hub (< 840px)', () {
    testWidgets(
      'shows top Onzoku Manager switch for Onzoku servers, keeps base Settings clean, and pushes sub-pages',
      (tester) async {
        const adminSrv = ServerConfig(
          id: 'srv-admin',
          name: 'Onzoku',
          baseUrl: 'http://localhost:4500',
          authMode: AuthMode.token,
          username: 'admin',
          credential: 'pw',
          isActive: true,
          isAdmin: true,
          serverType: 'Onzoku',
          serverVersion: '1.0',
        );

        await pumpSettingsScreen(
          tester,
          size: const Size(390, 844),
          server: adminSrv,
        );

        // Top Onzoku Manager switch + Server admin row are visible on the base page.
        expect(
          find.byKey(const Key('settings-hub-onzoku-manager')),
          findsOneWidget,
        );
        expect(find.text('Onzoku Manager'), findsOneWidget);
        expect(
          find.byKey(const Key('settings-hub-server-admin')),
          findsOneWidget,
        );
        expect(find.text('Server admin'), findsOneWidget);

        // Onzoku-only categories are NOT cluttering base Settings.
        expect(find.text('Tagging'), findsNothing);
        expect(find.text('Sonic'), findsNothing);
        expect(find.text('Lyrics'), findsNothing);
        expect(find.text('Integrations'), findsNothing);

        // Pure OpenSubsonic/client category hub rows are visible.
        expect(find.text('Server & Account'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(
          find.byKey(const Key('settings-hub-cat-playerLayouts')),
          findsOneWidget,
        );
        expect(find.text('Player Layouts'), findsOneWidget);
        expect(find.text('Playback & Audio'), findsOneWidget);
        expect(find.text('Advanced'), findsOneWidget);
        expect(find.text('About & Updates'), findsOneWidget);

        // Tapping Onzoku Manager switches to the dedicated non-OpenSubsonic view (no Server admin inside).
        await tester.tap(find.byKey(const Key('settings-hub-onzoku-manager')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('onzoku-manager-mobile-hub')), findsOneWidget);
        expect(find.text('Server admin'), findsNothing);
        expect(find.text('Tagging & Beets'), findsOneWidget);
        expect(find.text('Sonic Analysis'), findsOneWidget);
        expect(find.text('Uploads & Ingest'), findsOneWidget);

        // Back button returns cleanly to Settings.
        await tester.tap(find.byTooltip('Back to Kikite'));
        await tester.pumpAndSettle();
        expect(find.text('Server & Account'), findsOneWidget);

        // Tapping Appearance pushes its dedicated sub-page without Player layouts.
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();
        expect(find.text('Theme'), findsOneWidget);
        expect(find.text('Accent color'), findsOneWidget);
        expect(find.text('Background ambience'), findsOneWidget);
        expect(find.text('Player layouts & presets'), findsNothing);

        // Back button pops cleanly back to the Category Hub.
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Server & Account'), findsOneWidget);

        // Tapping Player Layouts pushes its dedicated top-level sub-page.
        await tester.tap(
          find.byKey(const Key('settings-hub-cat-playerLayouts')),
        );
        await tester.pumpAndSettle();
        expect(find.text('9:16'), findsOneWidget);
        expect(find.text('16:9'), findsOneWidget);
        expect(find.text('Layouts'), findsOneWidget);

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Server & Account'), findsOneWidget);
      },
    );

    testWidgets('hides Onzoku Manager for non-Onzoku OpenSubsonic servers', (
      tester,
    ) async {
      const navidromeSrv = ServerConfig(
        id: 'srv-navi',
        name: 'Navidrome',
        baseUrl: 'http://localhost:4533',
        authMode: AuthMode.token,
        username: 'listener',
        credential: 'pw',
        isActive: true,
        isAdmin: true,
        serverType: 'Navidrome',
        serverVersion: '0.54',
      );

      await pumpSettingsScreen(
        tester,
        size: const Size(390, 844),
        server: navidromeSrv,
      );

      expect(
        find.byKey(const Key('settings-hub-onzoku-manager')),
        findsNothing,
      );
      expect(find.text('Onzoku Manager'), findsNothing);
      expect(find.text('Server & Account'), findsOneWidget);
    });

    testWidgets(
      'hides Server admin in Settings for non-admin Onzoku users while keeping Onzoku Manager',
      (tester) async {
        const userSrv = ServerConfig(
          id: 'srv-user',
          name: 'Onzoku',
          baseUrl: 'http://localhost:4500',
          authMode: AuthMode.token,
          username: 'listener',
          credential: 'pw',
          isActive: true,
          isAdmin: false,
          serverType: 'Onzoku',
          serverVersion: '1.0',
        );

        await pumpSettingsScreen(
          tester,
          size: const Size(390, 844),
          server: userSrv,
        );

        expect(
          find.byKey(const Key('settings-hub-onzoku-manager')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('settings-hub-server-admin')), findsNothing);
        expect(find.text('Server admin'), findsNothing);
      },
    );
  });

  group('Row-level search', () {
    testWidgets(
      'matches shizuku, crossfade, and github directly and opens category sub-page on tap',
      (tester) async {
        await pumpSettingsScreen(tester, size: const Size(390, 844));

        // Search "shizuku" -> finds App updates.
        await tester.enterText(find.byType(TextField), 'shizuku');
        await tester.pumpAndSettle();
        expect(find.text('App updates'), findsOneWidget);

        // Search "crossfade" -> finds Crossfade, tapping opens Playback & Audio.
        await tester.enterText(find.byType(TextField), 'crossfade');
        await tester.pumpAndSettle();
        expect(find.text('Crossfade'), findsOneWidget);
        await tester.tap(find.text('Crossfade'));
        await tester.pumpAndSettle();
        expect(find.text('Streaming quality'), findsOneWidget);
        expect(find.text('Gapless playback'), findsOneWidget);

        // Return to hub and search "github" -> shows direct GitHub links.
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'github');
        await tester.pumpAndSettle();
        expect(find.text('GitHub Repository'), findsOneWidget);
        expect(find.text('Releases'), findsOneWidget);
        expect(find.text('Report an Issue'), findsOneWidget);
      },
    );
  });

  group('Desktop Two-Pane Rail (>= 840px)', () {
    testWidgets(
      'switches categories in right pane, shows top Onzoku Manager button in rail, and searches rows',
      (tester) async {
        const adminSrv = ServerConfig(
          id: 'srv-admin',
          name: 'Onzoku',
          baseUrl: 'http://localhost:4500',
          authMode: AuthMode.token,
          username: 'admin',
          credential: 'pw',
          isActive: true,
          isAdmin: true,
          serverType: 'Onzoku',
          serverVersion: '1.0',
        );

        await pumpSettingsScreen(
          tester,
          size: const Size(1280, 900),
          server: adminSrv,
        );

        expect(find.byKey(const Key('settings-desktop-rail')), findsOneWidget);
        expect(
          find.byKey(const Key('settings-desktop-content')),
          findsOneWidget,
        );

        // Onzoku Manager switch and Server admin are shown in the left rail.
        expect(
          find.descendant(
            of: find.byKey(const Key('settings-desktop-rail')),
            matching: find.byKey(const Key('settings-rail-onzoku-manager')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('settings-desktop-rail')),
            matching: find.text('Server admin'),
          ),
          findsOneWidget,
        );

        // Switch categories via rail.
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('settings-desktop-rail')),
            matching: find.text('Appearance'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Theme'), findsOneWidget);
        expect(find.text('Player layouts & presets'), findsNothing);

        // Player Layouts is a top-level category in the desktop rail.
        final railPlayerLayouts = find.descendant(
          of: find.byKey(const Key('settings-desktop-rail')),
          matching: find.text('Player Layouts'),
        );
        expect(railPlayerLayouts, findsOneWidget);
        await tester.tap(railPlayerLayouts);
        await tester.pumpAndSettle();
        expect(find.text('16:9'), findsOneWidget);
        expect(find.text('Layouts'), findsOneWidget);
        expect(find.text('Sub-layouts (_)'), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('settings-desktop-rail')),
            matching: find.text('About & Updates'),
          ),
        );
        await tester.pumpAndSettle();
        // Unified single App updates tile (no duplicate updater).
        expect(find.text('App updates'), findsOneWidget);
        expect(find.text('GitHub Repository'), findsOneWidget);

        // Row-level search on desktop selects the matching category and clears search.
        await tester.enterText(find.byType(TextField), 'crossfade');
        await tester.pumpAndSettle();
        expect(find.text('Search results'), findsOneWidget);
        expect(find.text('Crossfade'), findsOneWidget);
        await tester.tap(find.text('Crossfade'));
        await tester.pumpAndSettle();
        expect(find.text('Streaming quality'), findsOneWidget);
      },
    );
  });
}
