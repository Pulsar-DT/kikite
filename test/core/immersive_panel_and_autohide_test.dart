import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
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
  Track(
    id: 'tr-2',
    title: 'Glass Horizon',
    artist: 'Kikite Ensemble',
    album: 'Nocturne',
    albumId: 'alb-1',
    duration: 190,
    track: 2,
    suffix: 'flac',
  ),
];

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

void main() {
  group('WorkspaceTile config round-trip & v11->v12 migration', () {
    test(
      'round-trips autoHideInactivity, autoHideDelaySec, queueDensity, collapsiblePanel, and autoHideWhenNoLyrics',
      () {
        const defaults = WorkspaceTile(
          id: 't0',
          type: WorkspaceModuleType.queue,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        );
        expect(defaults.autoHideInactivity, 'off');
        expect(defaults.autoHideDelaySec, 4);
        expect(defaults.queueDensity, 'expanded');
        expect(defaults.collapsiblePanel, isFalse);
        expect(defaults.autoHideWhenNoLyrics, 'off');

        // Backward compatibility: compactRows == true falls back to minimal.
        const legacyCompact = WorkspaceTile(
          id: 't_legacy',
          type: WorkspaceModuleType.queue,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
          config: <String, dynamic>{'compactRows': true},
        );
        expect(legacyCompact.queueDensity, 'minimal');

        // Explicit config + clamping.
        const configured = WorkspaceTile(
          id: 't1',
          type: WorkspaceModuleType.lyrics,
          col: 5,
          row: 0,
          colSpan: 7,
          rowSpan: 8,
          config: <String, dynamic>{
            'autoHideInactivity': 'fullscreen',
            'autoHideDelaySec': 9,
            'queueDensity': 'compact',
            'collapsiblePanel': true,
            'autoHideWhenNoLyrics': 'always',
          },
        );
        final roundTripped = WorkspaceTile.fromJson(
          configured.toJson(),
          cols: 12,
          rows: 8,
        );
        expect(roundTripped, isNotNull);
        expect(roundTripped!.autoHideInactivity, 'fullscreen');
        expect(roundTripped.autoHideDelaySec, 9);
        expect(roundTripped.queueDensity, 'compact');
        expect(roundTripped.collapsiblePanel, isTrue);
        expect(roundTripped.autoHideWhenNoLyrics, 'always');

        // Clamping & invalid value fallbacks.
        const clamped = WorkspaceTile(
          id: 't2',
          type: WorkspaceModuleType.volumeSlider,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 1,
          config: <String, dynamic>{
            'autoHideInactivity': 'invalid_value',
            'autoHideDelaySec': 99,
            'queueDensity': 'unknown',
            'autoHideWhenNoLyrics': 'nope',
          },
        );
        expect(clamped.autoHideInactivity, 'off');
        expect(clamped.autoHideDelaySec, 30);
        expect(clamped.queueDensity, 'expanded');
        expect(clamped.autoHideWhenNoLyrics, 'off');
      },
    );

    test(
      'default saved:preset_immersive enables collapsiblePanel & fullscreen autoHideWhenNoLyrics and v11->v12 migration updates it without losing custom presets',
      () async {
        final defaults = defaultSeededPlayerLayoutPresets();
        final immersive = defaults.firstWhere(
          (p) => p.id == 'saved:preset_immersive',
        );
        final sidePanel = immersive
            .layoutFor(WorkspaceAspectBucket.landscape)
            .tiles
            .firstWhere((t) => t.id == 'l_side_panel');
        expect(sidePanel.collapsiblePanel, isTrue);
        expect(sidePanel.autoHideWhenNoLyrics, 'fullscreen');

        final db = await _seedDb();
        addTearDown(db.close);

        // Seed a v11 database with an outdated saved:preset_immersive and a custom user preset.
        final customPreset = SavedPlayerLayoutPreset(
          id: 'saved:user_custom_1',
          name: 'My Custom Studio',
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
        final oldImmersive = immersive.copyWith(
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            ...immersive.layoutsByBucket,
            WorkspaceAspectBucket.landscape: immersive
                .layoutFor(WorkspaceAspectBucket.landscape)
                .copyWith(
                  tiles: immersive
                      .layoutFor(WorkspaceAspectBucket.landscape)
                      .tiles
                      .map(
                        (t) => t.id == 'l_side_panel'
                            ? t.copyWith(
                                config: const <String, dynamic>{
                                  'bgStyle': 'panel',
                                  'showBorder': true,
                                  'radius': 16,
                                  'showQueueTab': true,
                                },
                              )
                            : t,
                      )
                      .toList(),
                ),
          },
        );
        final v11State = WorkspaceLayoutState.defaults().withSavedPresets(
          <SavedPlayerLayoutPreset>[oldImmersive, customPreset],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 11,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v11State),
        );

        final fake = FakePlayerService();
        addTearDown(fake.dispose);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(_testServer),
          ],
        );
        addTearDown(container.dispose);

        container.read(workspaceLayoutProvider);
        // Wait for async load & migration to finish.
        for (var i = 0; i < 30; i++) {
          if (container.read(workspaceLayoutProvider).loaded) break;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }

        final migrated = container.read(workspaceLayoutProvider);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);
        expect(migrated.savedPresetById('saved:user_custom_1')?.name, 'My Custom Studio');
        final migratedPanel = migrated
            .savedPresetById('saved:preset_immersive')!
            .layoutFor(WorkspaceAspectBucket.landscape)
            .tiles
            .firstWhere((t) => t.id == 'l_side_panel');
        expect(migratedPanel.collapsiblePanel, isTrue);
        expect(migratedPanel.autoHideWhenNoLyrics, 'fullscreen');
      },
    );
  });

  group('_QueueModule queueDensity', () {
    testWidgets(
      'renders QueuePanel(dense: false) for expanded and QueuePanel(dense: true) for compact & minimal',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(_testServer),
          ],
        );
        addTearDown(container.dispose);
        await container.read(playbackControllerProvider).playTracks(_testTracks);

        Widget wrap(Widget child) => UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: SizedBox(width: 400, height: 480, child: child),
            ),
          ),
        );

        // Expanded -> dense: false, compactRows: false.
        await tester.pumpWidget(
          wrap(buildWorkspaceQueueModuleForTest(queueDensity: 'expanded')),
        );
        await tester.pump();
        final expandedPanel = tester.widget<QueuePanel>(find.byType(QueuePanel));
        expect(expandedPanel.dense, isFalse);
        expect(expandedPanel.compactRows, isFalse);

        // Compact -> dense: true, compactRows: false.
        await tester.pumpWidget(
          wrap(buildWorkspaceQueueModuleForTest(queueDensity: 'compact')),
        );
        await tester.pump();
        final compactPanel = tester.widget<QueuePanel>(find.byType(QueuePanel));
        expect(compactPanel.dense, isTrue);
        expect(compactPanel.compactRows, isFalse);

        // Minimal -> dense: true, compactRows: true.
        await tester.pumpWidget(
          wrap(buildWorkspaceQueueModuleForTest(queueDensity: 'minimal')),
        );
        await tester.pump();
        final minimalPanel = tester.widget<QueuePanel>(find.byType(QueuePanel));
        expect(minimalPanel.dense, isTrue);
        expect(minimalPanel.compactRows, isTrue);
      },
    );
  });

  group('Per-tile auto-hide on pointer inactivity', () {
    testWidgets(
      'fades tile to opacity 0.0 after autoHideDelaySec and restores to 1.0 on pointer move',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final customPreset = SavedPlayerLayoutPreset(
          id: 'saved:test_autohide',
          name: 'AutoHide Test',
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 't_vol',
                  type: WorkspaceModuleType.volumeSlider,
                  col: 0,
                  row: 6,
                  colSpan: 4,
                  rowSpan: 2,
                  config: <String, dynamic>{
                    'autoHideInactivity': 'always',
                    'autoHideDelaySec': 3,
                  },
                ),
                WorkspaceTile(
                  id: 't_info',
                  type: WorkspaceModuleType.trackInfo,
                  col: 0,
                  row: 0,
                  colSpan: 4,
                  rowSpan: 2,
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
            customPreset,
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
                  width: 1000,
                  height: 600,
                  child: ModularWorkspaceScreen(
                    embeddedInPlayer: true,
                    layoutIdOverride: 'saved:test_autohide',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final autoHideFinder = find.byKey(const ValueKey('autohide_t_vol'));
        expect(autoHideFinder, findsOneWidget);
        expect(tester.widget<AnimatedOpacity>(autoHideFinder).opacity, 1.0);

        // Advance 3 seconds of pointer inactivity -> fades to 0.0.
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.widget<AnimatedOpacity>(autoHideFinder).opacity, 0.0);

        // Pointer hover/move over the canvas immediately restores opacity to 1.0.
        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: const Offset(200, 200));
        await tester.pump();
        await gesture.moveTo(const Offset(250, 220));
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.widget<AnimatedOpacity>(autoHideFinder).opacity, 1.0);

        await gesture.removePointer();
      },
    );
  });

  group('Collapsible side panel & centered hero mode', () {
    testWidgets(
      'hides collapsible panel when showSidePanel is false and horizontally centers remaining left-column tiles',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final customPreset = SavedPlayerLayoutPreset(
          id: 'saved:test_collapsible',
          name: 'Collapsible Test',
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'left_info',
                  type: WorkspaceModuleType.trackInfo,
                  col: 0,
                  row: 1,
                  colSpan: 4,
                  rowSpan: 2,
                  normX: 0.02,
                  normY: 0.1,
                  normW: 0.34,
                  normH: 0.3,
                ),
                WorkspaceTile(
                  id: 'left_seek',
                  type: WorkspaceModuleType.seekbar,
                  col: 0,
                  row: 4,
                  colSpan: 4,
                  rowSpan: 1,
                  normX: 0.02,
                  normY: 0.45,
                  normW: 0.34,
                  normH: 0.1,
                ),
                WorkspaceTile(
                  id: 'right_panel',
                  type: WorkspaceModuleType.lyrics,
                  col: 5,
                  row: 0,
                  colSpan: 7,
                  rowSpan: 8,
                  normX: 0.40,
                  normY: 0.02,
                  normW: 0.58,
                  normH: 0.96,
                  config: <String, dynamic>{
                    'showQueueTab': true,
                    'collapsiblePanel': true,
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
            customPreset,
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

        Widget buildScreen({required bool showSidePanel}) =>
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: Scaffold(
                  body: SizedBox(
                    width: 1000,
                    height: 600,
                    child: ModularWorkspaceScreen(
                      embeddedInPlayer: true,
                      showSidePanel: showSidePanel,
                      layoutIdOverride: 'saved:test_collapsible',
                    ),
                  ),
                ),
              ),
            );

        // With side panel visible: right panel opacity is 1.0, left column sits on the left.
        await tester.pumpWidget(buildScreen(showSidePanel: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final rightCollapseFinder = find.byKey(
          const ValueKey('collapse_right_panel'),
        );
        final leftInfoFinder = find.byKey(const ValueKey('tile_left_info'));
        expect(rightCollapseFinder, findsOneWidget);
        expect(tester.widget<AnimatedOpacity>(rightCollapseFinder).opacity, 1.0);
        final uncenteredLeftX = tester.getCenter(leftInfoFinder).dx;
        expect(uncenteredLeftX, lessThan(300));

        // Collapse side panel: right panel fades to 0.0 and left column centers around 500px!
        await tester.pumpWidget(buildScreen(showSidePanel: false));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(tester.widget<AnimatedOpacity>(rightCollapseFinder).opacity, 0.0);
        final canvasCenterX =
            tester.getCenter(find.byType(ModularWorkspaceScreen)).dx;
        final centeredLeftX = tester.getCenter(leftInfoFinder).dx;
        expect(centeredLeftX, closeTo(canvasCenterX, 2.0));

        // Cleanly unmount before teardown so any short-lived animation/debounce
        // timers from nested panels settle cleanly.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });
}
