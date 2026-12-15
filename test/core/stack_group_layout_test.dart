import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/workspace/layout_editor_inspector.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Test Server',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

const _testTracks = <Track>[
  Track(
    id: 'tr-1',
    title: 'Midnight Drift',
    artist: 'Kikite Ensemble',
    album: 'Nocturne',
    albumId: 'alb-1',
    duration: 205,
    track: 1,
    suffix: 'flac',
  ),
];

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

void main() {
  group('WorkspaceTile stack group config & v12->v13 migration', () {
    test(
      'round-trips and clamps stackGroup, stackDirection, stackGap, and expandWhenPanelHidden',
      () {
        const defaults = WorkspaceTile(
          id: 't0',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        );
        expect(defaults.stackGroup, isNull);
        expect(defaults.stackDirection, 'vertical');
        expect(defaults.stackGap, 12.0);
        expect(defaults.expandWhenPanelHidden, isFalse);

        const configured = WorkspaceTile(
          id: 't1',
          type: WorkspaceModuleType.trackInfo,
          col: 0,
          row: 4,
          colSpan: 4,
          rowSpan: 1,
          config: <String, dynamic>{
            'stackGroup': '  B  ',
            'stackDirection': 'horizontal',
            'stackGap': 18,
            'expandWhenPanelHidden': true,
          },
        );
        final roundTripped = WorkspaceTile.fromJson(
          configured.toJson(),
          cols: 12,
          rows: 8,
        );
        expect(roundTripped, isNotNull);
        expect(roundTripped!.stackGroup, 'b');
        expect(roundTripped.stackDirection, 'horizontal');
        expect(roundTripped.stackGap, 18.0);
        expect(roundTripped.expandWhenPanelHidden, isTrue);

        // Edge cases, clamping, and 'none' normalization.
        const edgeCases = WorkspaceTile(
          id: 't2',
          type: WorkspaceModuleType.seekbar,
          col: 0,
          row: 5,
          colSpan: 4,
          rowSpan: 1,
          config: <String, dynamic>{
            'stackGroup': 'NONE',
            'stackDirection': 'diagonal',
            'stackGap': 99.0,
            'expandWhenPanelHidden': 'yes',
          },
        );
        expect(edgeCases.stackGroup, isNull);
        expect(edgeCases.stackDirection, 'vertical');
        expect(edgeCases.stackGap, 32.0);
        expect(edgeCases.expandWhenPanelHidden, isFalse);

        const negativeGap = WorkspaceTile(
          id: 't3',
          type: WorkspaceModuleType.volumeSlider,
          col: 0,
          row: 7,
          colSpan: 4,
          rowSpan: 1,
          config: <String, dynamic>{
            'stackGroup': '',
            'stackGap': -5.0,
          },
        );
        expect(negativeGap.stackGroup, isNull);
        expect(negativeGap.stackGap, 0.0);
      },
    );

    test(
      'default saved:preset_immersive uses public stack group primitives and v12->v13 migration preserves custom presets',
      () async {
        final defaults = defaultSeededPlayerLayoutPresets();
        final immersive = defaults.firstWhere(
          (p) => p.id == 'saved:preset_immersive',
        );
        expect(immersive.style.canvasPadding, 24);
        expect(immersive.style.tileRadius, 20);
        expect(immersive.style.tileGap, 0);
        expect(immersive.style.bgMode, WorkspaceBgMode.theme);
        expect(immersive.style.surfaceMode, WorkspaceSurfaceMode.transparent);
        expect(immersive.style.accentMode, WorkspaceAccentMode.coverDominant);
        expect(immersive.style.foregroundMode, WorkspaceForegroundMode.theme);
        expect(immersive.style.headerStyle, WorkspaceHeaderStyle.standard);
        expect(
          immersive.style.bottomDrawerMode,
          WorkspaceBottomDrawerMode.never,
        );

        final landscapeTiles = immersive
            .layoutFor(WorkspaceAspectBucket.landscape)
            .tiles;
        final leftIds = <String>{
          'l_artwork',
          'l_track_info',
          'l_seekbar',
          'l_playback_buttons',
          'l_volume_slider',
        };
        for (final id in leftIds) {
          final tile = landscapeTiles.firstWhere((t) => t.id == id);
          expect(tile.stackGroup, 'a', reason: '$id should be in stackGroup a');
          expect(tile.stackDirection, 'vertical');
          expect(tile.stackGap, 12.0);
          expect(tile.expandWhenPanelHidden, isTrue);
        }

        final controlsTile = landscapeTiles.firstWhere(
          (t) => t.id == 'l_playback_buttons',
        );
        final volumeTile = landscapeTiles.firstWhere(
          (t) => t.id == 'l_volume_slider',
        );
        expect(controlsTile.autoHideInactivity, 'fullscreen');
        expect(controlsTile.autoHideDelaySec, 4);
        expect(volumeTile.autoHideInactivity, 'fullscreen');
        expect(volumeTile.autoHideDelaySec, 4);

        final sidePanel = landscapeTiles.firstWhere(
          (t) => t.id == 'l_side_panel',
        );
        expect(sidePanel.stackGroup, isNull);
        expect(sidePanel.collapsiblePanel, isTrue);
        expect(sidePanel.autoHideWhenNoLyrics, 'fullscreen');
        expect(sidePanel.hideBgInFullscreen, isTrue);
        expect(sidePanel.backgroundStyle, 'panel');
        expect(sidePanel.showQueueTab, isTrue);
        expect(sidePanel.tileRadiusOverride, 20);
        expect(sidePanel.showBorder, isTrue);

        // Seed a v12 database with an outdated saved:preset_immersive + custom user preset.
        final db = await _seedDb();
        addTearDown(db.close);

        final customPreset = SavedPlayerLayoutPreset(
          id: 'saved:user_custom_v12',
          name: 'My Custom Layout',
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.landscape: WorkspaceBucketLayout.preset(
              WorkspacePreset.foobarStudio,
              WorkspaceAspectBucket.landscape,
            ),
            WorkspaceAspectBucket.portrait: WorkspaceBucketLayout.preset(
              WorkspacePreset.foobarStudio,
              WorkspaceAspectBucket.portrait,
            ),
          },
        );
        final outdatedImmersive = immersive.copyWith(
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            ...immersive.layoutsByBucket,
            WorkspaceAspectBucket.landscape: immersive
                .layoutFor(WorkspaceAspectBucket.landscape)
                .copyWith(
                  tiles: landscapeTiles
                      .map((t) {
                        final stripped = Map<String, dynamic>.of(t.config)
                          ..remove('stackGroup')
                          ..remove('expandWhenPanelHidden');
                        return t.copyWith(config: stripped);
                      })
                      .toList(growable: false),
                ),
          },
        );

        final v12State = WorkspaceLayoutState.defaults().withSavedPresets(
          <SavedPlayerLayoutPreset>[
            outdatedImmersive,
            ...defaults.where((p) => p.id != 'saved:preset_immersive'),
            customPreset,
          ],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 12,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v12State),
        );

        final fake = FakePlayerService();
        addTearDown(fake.dispose);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
          ],
        );
        addTearDown(container.dispose);

        container.read(workspaceLayoutProvider);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        final migrated = container.read(workspaceLayoutProvider);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);
        expect(migrated.savedPresetById('saved:user_custom_v12'), isNotNull);

        final migratedArtwork = migrated
            .savedPresetById('saved:preset_immersive')!
            .layoutFor(WorkspaceAspectBucket.landscape)
            .tiles
            .firstWhere((t) => t.id == 'l_artwork');
        expect(migratedArtwork.stackGroup, 'a');
        expect(migratedArtwork.expandWhenPanelHidden, isTrue);
      },
    );
  });

  group('Bidirectional stack group rendering', () {
    testWidgets(
      'vertical stack group renders centered Column in live mode, expands when side panel hides, and stays individually selectable in edit mode',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final layoutState = WorkspaceLayoutState.defaults().withSavedPresets(
          defaultSeededPlayerLayoutPresets(),
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: kCurrentSeededDefaultsVersion,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(layoutState),
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(_testServer),
          ],
        );
        addTearDown(container.dispose);
        await container.read(playbackControllerProvider).playTracks(_testTracks);

        Widget buildLive({required bool showSidePanel}) =>
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: Scaffold(
                  body: SizedBox(
                    width: 1280,
                    height: 720,
                    child: ModularWorkspaceScreen(
                      embeddedInPlayer: true,
                      layoutIdOverride: 'saved:preset_immersive',
                      showSidePanel: showSidePanel,
                    ),
                  ),
                ),
              ),
            );

        // 1. Live mode with side panel visible: vertical stack group renders a Column on the left.
        await tester.pumpWidget(buildLive(showSidePanel: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(find.byKey(const ValueKey('stack_group_a')), findsOneWidget);
        expect(find.byKey(const ValueKey('stack_group_col_a')), findsOneWidget);
        expect(find.byKey(const ValueKey('stack_tile_l_artwork')), findsOneWidget);
        expect(find.byKey(const ValueKey('stack_tile_l_track_info')), findsOneWidget);

        final splitRect = tester.getRect(
          find.byKey(const ValueKey('stack_group_a')),
        );
        expect(splitRect.width, lessThan(600));
        expect(splitRect.center.dx, lessThan(500));

        // 2. Hide collapsible side panel: stack group expands and centers across canvas.
        await tester.pumpWidget(buildLive(showSidePanel: false));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final expandedRect = tester.getRect(
          find.byKey(const ValueKey('stack_group_a')),
        );
        expect(expandedRect.width, greaterThan(splitRect.width + 300));
        expect(expandedRect.center.dx, closeTo(640.0, 2.0));

        // 3. Edit mode: tiles are individually positioned, selectable, and show stack group pill badges.
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SizedBox(
                  width: 1280,
                  height: 720,
                  child: ModularWorkspaceScreen(
                    embeddedInPlayer: false,
                    initialEditMode: true,
                    editingPresetId: 'saved:preset_immersive',
                    initialBucket: WorkspaceAspectBucket.landscape,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(find.byKey(const ValueKey('stack_group_a')), findsNothing);
        expect(find.byKey(const ValueKey('drag_l_artwork')), findsOneWidget);
        expect(find.byKey(const ValueKey('drag_l_track_info')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('stack_badge_l_artwork')),
          findsOneWidget,
        );
        expect(find.text('A · Col'), findsWidgets);

        await tester.tap(find.byKey(const ValueKey('drag_l_artwork')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(find.byKey(const ValueKey('config_l_artwork')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'horizontal stack group renders a tight centered Row in live mode without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final rowPreset = SavedPlayerLayoutPreset(
          id: 'saved:test_horizontal_stack',
          name: 'Horizontal Stack Test',
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'h_art',
                  type: WorkspaceModuleType.artwork,
                  col: 0,
                  row: 5,
                  colSpan: 2,
                  rowSpan: 2,
                  config: <String, dynamic>{
                    'stackGroup': 'b',
                    'stackDirection': 'horizontal',
                    'stackGap': 16,
                    'titleStyle': 'hidden',
                  },
                ),
                WorkspaceTile(
                  id: 'h_info',
                  type: WorkspaceModuleType.trackInfo,
                  col: 2,
                  row: 5,
                  colSpan: 5,
                  rowSpan: 2,
                  config: <String, dynamic>{
                    'stackGroup': 'b',
                    'stackDirection': 'horizontal',
                    'stackGap': 16,
                  },
                ),
                WorkspaceTile(
                  id: 'h_controls',
                  type: WorkspaceModuleType.playbackButtons,
                  col: 7,
                  row: 5,
                  colSpan: 5,
                  rowSpan: 2,
                  config: <String, dynamic>{
                    'stackGroup': 'b',
                    'stackDirection': 'horizontal',
                    'stackGap': 16,
                  },
                ),
              ],
            ),
            WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[],
            ),
          },
        );

        final layoutState = WorkspaceLayoutState.defaults().withSavedPresets(
          <SavedPlayerLayoutPreset>[
            ...defaultSeededPlayerLayoutPresets(),
            rowPreset,
          ],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: kCurrentSeededDefaultsVersion,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(layoutState),
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(_testServer),
          ],
        );
        addTearDown(container.dispose);
        await container.read(playbackControllerProvider).playTracks(_testTracks);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SizedBox(
                  width: 1100,
                  height: 600,
                  child: ModularWorkspaceScreen(
                    embeddedInPlayer: true,
                    layoutIdOverride: 'saved:test_horizontal_stack',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(find.byKey(const ValueKey('stack_group_b')), findsOneWidget);
        expect(find.byKey(const ValueKey('stack_group_row_b')), findsOneWidget);
        final artRect = tester.getRect(find.byKey(const ValueKey('stack_tile_h_art')));
        final infoRect = tester.getRect(find.byKey(const ValueKey('stack_tile_h_info')));
        final ctrlRect = tester.getRect(find.byKey(const ValueKey('stack_tile_h_controls')));
        expect(artRect.left, lessThan(infoRect.left));
        expect(infoRect.left, lessThan(ctrlRect.left));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });

  group('LayoutTileInspectorContent stack group controls', () {
    testWidgets(
      'updates stackGroup, stackDirection, stackGap, and expandWhenPanelHidden',
      (tester) async {
        var currentTile = const WorkspaceTile(
          id: 't_insp',
          type: WorkspaceModuleType.trackInfo,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 2,
        );
        final bucketLayout = WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[currentTile],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return SizedBox(
                    width: 320,
                    height: 800,
                    child: LayoutTileInspectorContent(
                      bucket: WorkspaceAspectBucket.landscape,
                      currentBucketLayout: bucketLayout,
                      tile: currentTile,
                      savedPresets: const [],
                      onUpdateGeometry: ({col, row, colSpan, rowSpan}) {},
                      onUpdateConfig: (next) {
                        setState(() {
                          currentTile = currentTile.copyWith(config: next);
                        });
                      },
                      onDuplicateTile: () {},
                      onDeleteTile: () {},
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final groupFinder = find.byKey(const Key('tile-stack-group-segmented'));
        await tester.scrollUntilVisible(
          groupFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Initially no direction/gap controls when stackGroup is null.
        expect(
          find.byKey(const Key('tile-stack-direction-segmented')),
          findsNothing,
        );

        // Select Group A.
        await tester.tap(find.text('Group A'));
        await tester.pumpAndSettle();
        expect(currentTile.stackGroup, 'a');

        // Direction and Stack gap controls now appear.
        final dirFinder = find.byKey(
          const Key('tile-stack-direction-segmented'),
        );
        await tester.scrollUntilVisible(
          dirFinder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(dirFinder, findsOneWidget);

        await tester.tap(find.text('Horizontal'));
        await tester.pumpAndSettle();
        expect(currentTile.stackDirection, 'horizontal');

        // Drag Stack gap slider.
        final sliderFinder = find.byKey(const Key('tile-stack-gap-slider'));
        await tester.scrollUntilVisible(
          sliderFinder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.drag(sliderFinder, const Offset(80, 0));
        await tester.pumpAndSettle();
        expect(currentTile.stackGap, greaterThan(12.0));

        // Toggle Expand when side panel hides switch.
        final expandFinder = find.byKey(
          const Key('tile-expand-when-panel-hidden-switch'),
        );
        await tester.scrollUntilVisible(
          expandFinder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: expandFinder, matching: find.byType(Switch)),
        );
        await tester.pumpAndSettle();
        expect(currentTile.expandWhenPanelHidden, isTrue);
      },
    );
  });
}
