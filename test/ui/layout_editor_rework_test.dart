import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/player_layouts_settings_screen.dart';
import 'package:kikite/features/workspace/layout_wireframe_preview.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
);

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

Widget _buildTestApp({
  required AppDatabase db,
  required GoRouter router,
}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      playerServiceProvider.overrideWithValue(FakePlayerService()),
    ],
    child: MaterialApp.router(
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
      routerConfig: router,
    ),
  );
}

void main() {
  testWidgets(
    'PlayerLayoutsSettingsScreen renders restored default layouts as compact rows, aspect switcher, separates sub-layouts, and omits Custom',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = await _seedDb();
      addTearDown(db.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const PlayerLayoutsSettingsScreen(),
          ),
          GoRoute(
            path: '/player-layout',
            builder: (_, state) => Scaffold(
              body: Text(
                'Editor:${state.uri.queryParameters['id'] ?? ''}:${state.uri.queryParameters['bucket'] ?? ''}',
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(_buildTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      // Zero legacy dropdown or "Custom" pseudo-layout.
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.text('Custom'), findsNothing);

      // Aspect ratio switcher pills are present for Portrait (9:16) and Landscape (16:9) only.
      for (final ratio in const ['9:16', '16:9']) {
        expect(find.text(ratio), findsOneWidget);
      }
      expect(find.text('3:4'), findsNothing);
      expect(find.text('21:9'), findsNothing);

      // Visual wireframe previews rendered for every seeded preset (9 primary + 2 sub = 11).
      expect(find.byType(LayoutWireframePreview), findsNWidgets(11));

      // Primary layouts appear above the Sub-layouts (_) section header.
      final subHeaderY = tester.getTopLeft(find.text('Sub-layouts (_)')).dy;
      for (final name in const [
        'Immersive',
        'Docked + Specs',
        'Studio',
        'Streamline',
        'Pocket',
        'Deck',
        'Lyrics Focus',
        'Minimal',
        'Audio Engineer',
      ]) {
        expect(find.text(name), findsOneWidget);
        expect(tester.getTopLeft(find.text(name)).dy, lessThan(subHeaderY));
      }

      // _Lyrics and _Queue appear below the Sub-layouts (_) section header.
      expect(
        find.text('Triggered by Layout Buttons inside other layouts'),
        findsOneWidget,
      );
      for (final subName in const ['_Lyrics', '_Queue']) {
        expect(find.text(subName), findsOneWidget);
        expect(tester.getTopLeft(find.text(subName)).dy, greaterThan(subHeaderY));
      }

      // Switching aspect bucket updates the edit route bucket parameter.
      await tester.tap(find.byKey(const Key('layout-aspect-pill-portrait')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit layout').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Editor:saved:preset_immersive:portrait'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PlayerLayoutsSettingsScreen preserves Player Display Options',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = await _seedDb();
      addTearDown(db.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const PlayerLayoutsSettingsScreen(),
          ),
        ],
      );

      await tester.pumpWidget(_buildTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      expect(find.text('PLAYER DISPLAY OPTIONS'), findsOneWidget);
      expect(find.text('Show ambient visualizer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PlayerLayoutsSettingsScreen supports creating a new layout and opening it in the editor',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = await _seedDb();
      addTearDown(db.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const PlayerLayoutsSettingsScreen(),
          ),
          GoRoute(
            path: '/player-layout',
            builder: (_, state) => Scaffold(
              body: Text('Editor:${state.uri.queryParameters['id'] ?? ''}'),
            ),
          ),
        ],
      );

      await tester.pumpWidget(_buildTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Vinyl Desk');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      // Immediately navigated to /player-layout?id=saved:vinyl_desk&bucket=...
      expect(find.text('Editor:saved:vinyl_desk'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PlayerLayoutsSettingsScreen deletes a pre-installed layout and restores defaults',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = await _seedDb();
      addTearDown(db.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const PlayerLayoutsSettingsScreen(),
          ),
          GoRoute(
            path: '/player-layout',
            builder: (_, _) => const Scaffold(body: Text('Editor')),
          ),
        ],
      );

      await tester.pumpWidget(_buildTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      expect(find.text('Immersive'), findsOneWidget);

      // Open overflow menu on the first row (Immersive) and delete it.
      await tester.tap(find.byTooltip('Layout options').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Immersive'), findsNothing);
      expect(find.text('Undo'), findsOneWidget);

      // Restore defaults brings Immersive back and shows SnackBar feedback.
      await tester.tap(find.text('Restore defaults'));
      await tester.pumpAndSettle();

      expect(find.text('Immersive'), findsOneWidget);
      expect(find.text('Restored 1 default layout'), findsOneWidget);

      // Calling Restore defaults again reports all defaults are present.
      await tester.tap(find.text('Restore defaults'));
      await tester.pumpAndSettle();

      expect(
        find.text('All default layouts are already present'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LayoutWireframePreview paints cleanly for both portrait and landscape buckets',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  for (final bucket in WorkspaceAspectBucket.values)
                    SizedBox(
                      width: 240,
                      child: LayoutWireframePreview(
                        layout: WorkspaceBucketLayout.preset(
                          WorkspacePreset.foobarStudio,
                          bucket,
                        ),
                        bucket: bucket,
                        isActive: bucket == WorkspaceAspectBucket.landscape,
                      ),
                    ),
                  const SizedBox(
                    width: 240,
                    child: LayoutWireframePreview(
                      layout: WorkspaceBucketLayout(
                        preset: WorkspacePreset.custom,
                        tiles: <WorkspaceTile>[],
                      ),
                      bucket: WorkspaceAspectBucket.landscape,
                      aspectRatio: 16 / 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(LayoutWireframePreview),
        findsNWidgets(WorkspaceAspectBucket.values.length + 1),
      );
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
