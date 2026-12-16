import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('WorkspaceAspectBucket', () {
    test('classifies portrait and landscape sizes without switching across windowed/maximized desktop', () {
      expect(
        WorkspaceAspectBucket.values,
        equals([WorkspaceAspectBucket.portrait, WorkspaceAspectBucket.landscape]),
      );

      // Portrait (height > width)
      expect(
        WorkspaceAspectBucket.fromSize(390, 844),
        WorkspaceAspectBucket.portrait,
      );
      expect(
        WorkspaceAspectBucket.fromSize(768, 1024),
        WorkspaceAspectBucket.portrait,
      );
      expect(WorkspaceAspectBucket.portrait.cols, 6);
      expect(WorkspaceAspectBucket.portrait.rows, 12);

      // Landscape (width >= height): square-ish windowed, standard, and ultrawide all stay landscape
      expect(
        WorkspaceAspectBucket.fromSize(900, 850),
        WorkspaceAspectBucket.landscape,
      );
      expect(
        WorkspaceAspectBucket.fromSize(1000, 1000),
        WorkspaceAspectBucket.landscape,
      );
      expect(
        WorkspaceAspectBucket.fromSize(1280, 720),
        WorkspaceAspectBucket.landscape,
      );
      expect(
        WorkspaceAspectBucket.fromSize(2560, 1080),
        WorkspaceAspectBucket.landscape,
      );
      expect(WorkspaceAspectBucket.landscape.cols, 12);
      expect(WorkspaceAspectBucket.landscape.rows, 8);

      // Legacy bucket IDs map cleanly without returning null.
      expect(
        WorkspaceAspectBucket.fromId('square'),
        WorkspaceAspectBucket.landscape,
      );
      expect(
        WorkspaceAspectBucket.fromId('ultrawide'),
        WorkspaceAspectBucket.landscape,
      );
      expect(WorkspaceAspectBucket.fromId('unknown'), isNull);
    });
  });

  group('WorkspaceTile clamping & snapping', () {
    test('clamps out-of-bounds coordinates and spans', () {
      const raw = WorkspaceTile(
        id: 't1',
        type: WorkspaceModuleType.artwork,
        col: -3,
        row: 20,
        colSpan: 1,
        rowSpan: 99,
      );
      final clamped = raw.clamped(cols: 12, rows: 8);
      expect(clamped.col, 0);
      expect(clamped.colSpan, 2);
      expect(clamped.row, 0);
      expect(clamped.rowSpan, 8);
      expect(clamped.isWithinBounds(cols: 12, rows: 8), isTrue);
    });

    test('snapTilePosition avoids overlapping sibling tiles', () {
      const blocker = WorkspaceTile(
        id: 'blocker',
        type: WorkspaceModuleType.library,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 8,
      );
      const mover = WorkspaceTile(
        id: 'mover',
        type: WorkspaceModuleType.artwork,
        col: 4,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
      );

      final snapped = snapTilePosition(
        mover,
        const [blocker, mover],
        targetCol: 1,
        targetRow: 0,
        cols: 12,
        rows: 8,
      );
      expect(snapped.overlaps(blocker), isFalse);
      expect(snapped.isWithinBounds(cols: 12, rows: 8), isTrue);
    });

    test('snapTileResize prevents overlap and stays in bounds', () {
      const left = WorkspaceTile(
        id: 'left',
        type: WorkspaceModuleType.artwork,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
      );
      const right = WorkspaceTile(
        id: 'right',
        type: WorkspaceModuleType.queue,
        col: 4,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
      );

      final resized = snapTileResize(
        left,
        const [left, right],
        targetColSpan: 6,
        targetRowSpan: 6,
        cols: 12,
        rows: 8,
      );
      expect(resized.overlaps(right), isFalse);
      expect(resized.colSpan, 4);
      expect(resized.rowSpan, 6);
    });
  });

  group('Built-in presets validity', () {
    test('all presets across all 4 aspect buckets are in bounds & non-overlapping', () {
      for (final bucket in WorkspaceAspectBucket.values) {
        for (final preset in WorkspacePreset.builtInPresets) {
          final layout = WorkspaceBucketLayout.preset(preset, bucket);
          final tiles = layout.tiles;
          expect(
            tiles,
            isNotEmpty,
            reason: '${bucket.id}/${preset.id} must not be empty',
          );
          for (var i = 0; i < tiles.length; i++) {
            final a = tiles[i];
            expect(
              a.isWithinBounds(cols: bucket.cols, rows: bucket.rows),
              isTrue,
              reason: '${bucket.id}/${preset.id} tile ${a.id} out of bounds',
            );
            if (!layout.allowOverlap) {
              for (var j = i + 1; j < tiles.length; j++) {
                final b = tiles[j];
                expect(
                  a.overlaps(b),
                  isFalse,
                  reason:
                      '${bucket.id}/${preset.id} tiles ${a.id} and ${b.id} overlap',
                );
              }
            }
          }
        }
      }
    });
  });

  group('JSON export/import & per-bucket persistence isolation', () {
    test('single-bucket JSON export/import round-trip preserves layout', () {
      const bucket = WorkspaceAspectBucket.landscape;
      final original = WorkspaceBucketLayout.preset(
        WorkspacePreset.audioEngineer,
        bucket,
      );
      final raw = encodeLayoutJson(original, bucket);
      final decoded = decodeLayoutJson(raw, bucket: bucket);

      expect(decoded, isNotNull);
      expect(decoded!.preset, WorkspacePreset.audioEngineer);
      expect(decoded.tiles, original.tiles);
    });

    test('rejects invalid JSON gracefully', () {
      expect(
        decodeLayoutJson('not-json', bucket: WorkspaceAspectBucket.landscape),
        isNull,
      );
      expect(
        decodeLayoutJson(
          '{"tiles": []}',
          bucket: WorkspaceAspectBucket.landscape,
        ),
        isNull,
      );
    });

    test('editing portrait bucket does not affect landscape or ultrawide', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      // Allow initial DB load to settle.
      container.read(workspaceLayoutProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final notifier = container.read(workspaceLayoutProvider.notifier);
      final initialLandscape = container
          .read(workspaceLayoutProvider)
          .layoutFor(WorkspaceAspectBucket.landscape);

      notifier.selectPreset(
        WorkspaceAspectBucket.portrait,
        WorkspacePreset.minimal,
      );
      notifier.addModule(
        WorkspaceAspectBucket.portrait,
        WorkspaceModuleType.equalizer,
      );

      final afterState = container.read(workspaceLayoutProvider);
      expect(
        afterState.layoutFor(WorkspaceAspectBucket.portrait).preset,
        WorkspacePreset.custom,
      );
      expect(
        afterState.layoutFor(WorkspaceAspectBucket.landscape).preset,
        initialLandscape.preset,
      );
      expect(
        afterState.layoutFor(WorkspaceAspectBucket.landscape).tiles,
        initialLandscape.tiles,
      );

      // Verify persistence round-trip in a fresh container reading same DB.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final container2 = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container2.dispose);
      container2.read(workspaceLayoutProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final reloaded = container2.read(workspaceLayoutProvider);
      expect(
        reloaded.layoutFor(WorkspaceAspectBucket.portrait).preset,
        WorkspacePreset.custom,
      );
      expect(
        reloaded.layoutFor(WorkspaceAspectBucket.portrait).tiles.length,
        afterState.layoutFor(WorkspaceAspectBucket.portrait).tiles.length,
      );
      expect(
        reloaded.layoutFor(WorkspaceAspectBucket.landscape).preset,
        WorkspacePreset.foobarStudio,
      );
    });
  });

  group('ModularWorkspaceScreen widget tests', () {
    Widget buildHarness({
      required AppDatabase db,
      required FakePlayerService fakePlayer,
      String? editingPresetId,
    }) {
      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: Scaffold(
            body: ModularWorkspaceScreen(editingPresetId: editingPresetId),
          ),
        ),
      );
    }

    testWidgets(
      'renders, enters Edit mode, adds/removes a module, and switches presets',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1440, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildHarness(
            db: db,
            fakePlayer: fakePlayer,
            editingPresetId: 'saved:preset_console',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ModularWorkspaceScreen), findsOneWidget);
        expect(find.text('Edit layout'), findsOneWidget);

        // Enter Edit mode.
        await tester.tap(find.byKey(const ValueKey('workspace_edit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Preview'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);

        // Select one tile (fb_l_queue on landscape) to reveal its floating action pill, then remove it.
        await tester.tap(find.byKey(const ValueKey('tile_fb_l_queue')));
        await tester.pumpAndSettle();
        final removeQueue = find.byKey(const ValueKey('remove_fb_l_queue'));
        expect(removeQueue, findsOneWidget);
        await tester.tap(removeQueue);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tile_fb_l_queue')), findsNothing);

        // Undo restores the removed tile.
        await tester.tap(find.byTooltip('Undo (Ctrl+Z)'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tile_fb_l_queue')), findsOneWidget);

        // Redo removes it again.
        await tester.tap(find.byTooltip('Redo (Ctrl+Shift+Z)'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tile_fb_l_queue')), findsNothing);

        // Add Equalizer module from the desktop Add palette (scroll down to Panels category).
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();
        final eqTile = find.text('10-Band Equalizer');
        await tester.scrollUntilVisible(
          eqTile,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(eqTile.first);
        await tester.pumpAndSettle();

        // Toggle live Preview mode.
        await tester.tap(find.text('Preview'));
        await tester.pumpAndSettle();
        expect(find.text('Exit Preview'), findsOneWidget);
        await tester.tap(find.text('Exit Preview'));
        await tester.pumpAndSettle();
        expect(find.text('Save'), findsOneWidget);
      },
    );

    testWidgets(
      'renders with zero RenderFlex overflow across all 4 aspect ratios & compact 2x2 tiles',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        // Pre-seed a compact 2x2 stress layout containing all 9 module types
        // in the landscape bucket (12x8) to verify every module adapts cleanly.
        const stressTiles = <WorkspaceTile>[
          WorkspaceTile(
            id: 's_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_tr',
            type: WorkspaceModuleType.transport,
            col: 2,
            row: 0,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_q',
            type: WorkspaceModuleType.queue,
            col: 4,
            row: 0,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_lyr',
            type: WorkspaceModuleType.lyrics,
            col: 6,
            row: 0,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_vis',
            type: WorkspaceModuleType.visualizer,
            col: 8,
            row: 0,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_eq',
            type: WorkspaceModuleType.equalizer,
            col: 10,
            row: 0,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_spec',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 2,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_sess',
            type: WorkspaceModuleType.sessions,
            col: 2,
            row: 2,
            colSpan: 2,
            rowSpan: 2,
          ),
          WorkspaceTile(
            id: 's_lib',
            type: WorkspaceModuleType.library,
            col: 4,
            row: 2,
            colSpan: 2,
            rowSpan: 2,
          ),
        ];

        final stressState = WorkspaceLayoutState.defaults(loaded: true)
            .withBucketLayout(
              WorkspaceAspectBucket.landscape,
              const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: stressTiles,
              ),
            );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(stressState),
        );

        final sizes = <Size>[
          const Size(390, 844), // portrait
          const Size(900, 850), // square
          const Size(1280, 720), // landscape (all 9 modules at 2x2)
          const Size(2100, 720), // ultrawide
        ];

        addTearDown(tester.view.resetPhysicalSize);
        tester.view.devicePixelRatio = 1.0;

        for (final size in sizes) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(buildHarness(db: db, fakePlayer: fakePlayer));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or exception at $size',
          );
        }
      },
    );

    testWidgets(
      'renders _Lyrics and _Queue sub-layouts with zero RenderFlex overflow in portrait (390x844) and landscape (1280x800)',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        addTearDown(tester.view.resetPhysicalSize);
        tester.view.devicePixelRatio = 1.0;

        for (final layoutId in const [
          'saved:preset_sub_lyrics',
          'saved:preset_sub_queue',
        ]) {
          for (final size in const [Size(390, 844), Size(1280, 800)]) {
            tester.view.physicalSize = size;
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  appDatabaseProvider.overrideWithValue(db),
                  playerServiceProvider.overrideWithValue(fakePlayer),
                ],
                child: MaterialApp(
                  theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                  home: Scaffold(
                    body: ModularWorkspaceScreen(
                      embeddedInPlayer: true,
                      layoutIdOverride: layoutId,
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or exception rendering $layoutId at $size',
            );
          }
        }
      },
    );
  });

  group('Saved presets, base64 export/import, and per-tile config', () {
    test('WorkspaceTile preserves per-tile config through JSON round-trip', () {
      const tile = WorkspaceTile(
        id: 'art_1',
        type: WorkspaceModuleType.artwork,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
        config: <String, dynamic>{
          'bgStyle': 'custom',
          'bgColor': '#1E2230',
          'showBorder': false,
          'titleStyle': 'overlay',
        },
      );
      final roundTrip = WorkspaceTile.fromJson(tile.toJson(), cols: 12, rows: 8);
      expect(roundTrip, equals(tile));
      expect(roundTrip!.backgroundStyle, 'custom');
      expect(roundTrip.customBgHex, '#1E2230');
      expect(roundTrip.showBorder, isFalse);
      expect(roundTrip.titleStyle, 'overlay');
    });

    test('Base64 preset export/import round-trips all buckets and tile config', () {
      final customLayout = WorkspaceBucketLayout(
        preset: WorkspacePreset.custom,
        tiles: const <WorkspaceTile>[
          WorkspaceTile(
            id: 'lyr_only',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 0,
            colSpan: 12,
            rowSpan: 8,
            config: <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'lyricsOnly': true,
            },
          ),
        ],
      );
      final state = WorkspaceLayoutState.defaults(
        loaded: true,
      ).withBucketLayout(WorkspaceAspectBucket.landscape, customLayout);

      final b64 = encodePlayerLayoutPresetBase64(
        name: 'Pure Lyrics',
        layoutsByBucket: state.layoutsByBucket,
      );
      expect(b64.startsWith(kPlayerLayoutBase64Prefix), isTrue);

      final decoded = decodePlayerLayoutPresetBase64(b64);
      expect(decoded, isNotNull);
      expect(decoded!.name, 'Pure Lyrics');
      final land = decoded.layoutFor(WorkspaceAspectBucket.landscape);
      expect(land.tiles.length, 1);
      expect(land.tiles.first.lyricsOnly, isTrue);
      expect(land.tiles.first.backgroundStyle, 'transparent');
      expect(land.tiles.first.showBorder, isFalse);

      // Also works without the kikite-layout:v1: prefix.
      final rawB64 = b64.substring(kPlayerLayoutBase64Prefix.length);
      expect(decodePlayerLayoutPresetBase64(rawB64)?.name, 'Pure Lyrics');

      // Rejects garbage gracefully.
      expect(decodePlayerLayoutPresetBase64('not-valid!!!'), isNull);
    });

    test('Saved presets persist in encodeLayoutsByAspectJson and normalize', () {
      final preset = SavedPlayerLayoutPreset(
        id: SavedPlayerLayoutPreset.makeSavedPresetId('My Desk'),
        name: 'My Desk',
        layoutsByBucket: WorkspaceLayoutState.defaults(loaded: true).layoutsByBucket,
      );
      final state = WorkspaceLayoutState.defaults(
        loaded: true,
      ).withSavedPresets([preset]);
      final encoded = encodeLayoutsByAspectJson(state);
      final restored = decodeLayoutsByAspectJson(encoded);
      expect(restored, isNotNull);
      expect(restored!.savedPresets.length, 1);
      expect(restored.savedPresets.first.id, 'saved:my_desk');
      expect(restored.savedPresets.first.name, 'My Desk');
      expect(normalizeExpandedPlayerLayout('saved:my_desk'), 'saved:my_desk');
      expect(isModularPlayerLayout('saved:my_desk'), isTrue);
      expect(
        playerLayoutLabel('saved:my_desk', savedPresets: restored.savedPresets),
        'My Desk',
      );
    });

    test('Cyclic layoutSwitch presets export/import safely without looping and deduplicate by hash', () {
      final baseBuckets = WorkspaceLayoutState.defaults(
        loaded: true,
      ).layoutsByBucket;

      final presetA = SavedPlayerLayoutPreset(
        id: 'saved:view_a',
        name: 'View A',
        layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
          ...baseBuckets,
          WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: <WorkspaceTile>[
              WorkspaceTile(
                id: 'btn_to_b',
                type: WorkspaceModuleType.layoutSwitch,
                col: 0,
                row: 0,
                colSpan: 2,
                rowSpan: 1,
                config: <String, dynamic>{
                  'targetLayout': 'saved:view_b',
                  'buttonIcon': 'mic',
                },
              ),
            ],
          ),
        },
      );
      final presetB = SavedPlayerLayoutPreset(
        id: 'saved:view_b',
        name: 'View B',
        layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
          ...baseBuckets,
          WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: <WorkspaceTile>[
              WorkspaceTile(
                id: 'btn_to_a',
                type: WorkspaceModuleType.layoutSwitch,
                col: 0,
                row: 0,
                colSpan: 2,
                rowSpan: 1,
                config: <String, dynamic>{'targetLayout': 'saved:view_a'},
              ),
              WorkspaceTile(
                id: 'btn_back_2',
                type: WorkspaceModuleType.layoutSwitch,
                col: 2,
                row: 0,
                colSpan: 2,
                rowSpan: 1,
                config: <String, dynamic>{
                  'targetLayout': kLayoutSwitchBackTarget,
                  'backSteps': 2,
                },
              ),
            ],
          ),
        },
      );

      final b64 = encodePlayerLayoutPresetBase64(
        name: presetA.name,
        layoutsByBucket: presetA.layoutsByBucket,
        rootPresetId: presetA.id,
        allSavedPresets: [presetA, presetB],
      );
      final bundle = decodePlayerLayoutPresetBundleBase64(b64);
      expect(bundle, isNotNull);
      expect(bundle!.primary.name, 'View A');
      expect(bundle.dependencies.length, 1);
      expect(bundle.dependencies.first.name, 'View B');
      final backTile = bundle.dependencies.first
          .layoutFor(WorkspaceAspectBucket.landscape)
          .tiles
          .last;
      expect(backTile.targetLayoutId, kLayoutSwitchBackTarget);
      expect(backTile.backSteps, 2);
    });

    test('_-prefixed sub-layouts sort to the bottom and CRUD preserves IDs on rename', () {
      final base = WorkspaceLayoutState.defaults(loaded: true).layoutsByBucket;
      final list = <SavedPlayerLayoutPreset>[
        SavedPlayerLayoutPreset(
          id: 'saved:_lyrics',
          name: '_Lyrics',
          layoutsByBucket: base,
        ),
        SavedPlayerLayoutPreset(
          id: 'saved:main',
          name: 'Main',
          layoutsByBucket: base,
        ),
        SavedPlayerLayoutPreset(
          id: 'saved:_eq',
          name: '_EQ',
          layoutsByBucket: base,
        ),
        SavedPlayerLayoutPreset(
          id: 'saved:desk',
          name: 'Desk',
          layoutsByBucket: base,
        ),
      ];
      final sorted = sortSavedPlayerLayoutPresets(list);
      expect(
        sorted.map((p) => p.name).toList(),
        equals(['Main', 'Desk', '_Lyrics', '_EQ']),
      );
      expect(isSubLayoutName('_Lyrics'), isTrue);
      expect(isSubLayoutName('Main'), isFalse);
    });
  });

  group('Unified seeded defaults, CRUD, and smart grid helpers', () {
    test(
      'defaultSeededPlayerLayoutPresets contains all 12 v8 presets with valid tiles, shared sub-layouts, and non-trademarked names',
      () {
        final seeded = defaultSeededPlayerLayoutPresets();
        expect(
          seeded.map((p) => (p.id, p.name)).toList(),
          equals([
            ('saved:preset_immersive', 'Immersive'),
            ('saved:preset_lumina', 'Lumina'),
            ('saved:preset_pulse', 'Pulse'),
            ('saved:preset_horizon', 'Horizon'),
            ('saved:preset_wave', 'Wave'),
            ('saved:preset_hires', 'Hi-Res'),
            ('saved:preset_prism', 'Prism'),
            ('saved:preset_aura', 'Aura'),
            ('saved:preset_console', 'Console'),
            ('saved:preset_turntable', 'Turntable'),
            ('saved:preset_sub_lyrics', '_Lyrics'),
            ('saved:preset_sub_queue', '_Queue'),
          ]),
        );

        const forbiddenTerms = <String>[
          'apple',
          'spotify',
          'tidal',
          'feishin',
          'plexamp',
          'youtube',
          'foobar',
          'finamp',
          'symfonium',
        ];
        final allowedSwitchTargets = <String>{
          for (final p in seeded)
            if (isSubLayoutName(p.name)) p.id,
          kLayoutSwitchBackTarget,
        };

        final byId = {for (final p in seeded) p.id: p};
        final immersive = byId['saved:preset_immersive']!;
        expect(immersive.style.bgMode, WorkspaceBgMode.theme);
        expect(immersive.style.surfaceMode, WorkspaceSurfaceMode.transparent);
        expect(immersive.style.accentMode, WorkspaceAccentMode.coverDominant);
        expect(immersive.style.headerStyle, WorkspaceHeaderStyle.standard);
        expect(immersive.style.bottomDrawerMode, WorkspaceBottomDrawerMode.never);
        for (final bucket in WorkspaceAspectBucket.values) {
          final tiles = immersive.layoutFor(bucket).tiles;
          final artTile = tiles.firstWhere((t) => t.type == WorkspaceModuleType.artwork);
          expect(artTile.elevatedShadow, isFalse);
        }
        expect(byId['saved:preset_lumina']!.style.bgMode, WorkspaceBgMode.ambientBlur);
        expect(byId['saved:preset_pulse']!.style.bgMode, WorkspaceBgMode.ambientGradient);
        expect(byId['saved:preset_horizon']!.style.bgMode, WorkspaceBgMode.ambientGradient);
        expect(byId['saved:preset_wave']!.style.bgMode, WorkspaceBgMode.ambientGradient);
        expect(byId['saved:preset_hires']!.style.bgMode, WorkspaceBgMode.ambientGradient);
        expect(byId['saved:preset_prism']!.style.bgMode, WorkspaceBgMode.ambientGradient);
        expect(byId['saved:preset_aura']!.style.bgMode, WorkspaceBgMode.ambientBlur);
        expect(byId['saved:preset_console']!.style.bgMode, WorkspaceBgMode.staticColor);
        expect(byId['saved:preset_turntable']!.style.bgMode, WorkspaceBgMode.ambientBlur);

        // Verify shared _Lyrics and _Queue sub-layouts use minimal header + no bottom drawer
        // and restore the immersive 2-column landscape split, full lyrics toolbar, QueuePanel
        // header, and 1-tap Player/Lyrics/Queue navigation.
        for (final subId in const ['saved:preset_sub_lyrics', 'saved:preset_sub_queue']) {
          final sub = byId[subId]!;
          expect(sub.style.headerStyle, WorkspaceHeaderStyle.minimal);
          expect(sub.style.bottomDrawerMode, WorkspaceBottomDrawerMode.never);
        }

        final subLyrics = byId['saved:preset_sub_lyrics']!;
        final subLyricsLand = subLyrics.layoutFor(WorkspaceAspectBucket.landscape).tiles;
        expect(
          subLyricsLand.map((t) => t.type).toSet(),
          containsAll(<WorkspaceModuleType>[
            WorkspaceModuleType.artwork,
            WorkspaceModuleType.trackInfo,
            WorkspaceModuleType.seekbar,
            WorkspaceModuleType.playbackButtons,
            WorkspaceModuleType.lyrics,
            WorkspaceModuleType.actionBar,
          ]),
        );
        final subLyricsLandLyrics = subLyricsLand.firstWhere(
          (t) => t.type == WorkspaceModuleType.lyrics,
        );
        expect(subLyricsLandLyrics.config['lyricsOnly'], isFalse);
        final subLyricsLandActions = subLyricsLand.firstWhere(
          (t) => t.type == WorkspaceModuleType.actionBar,
        );
        expect(subLyricsLandActions.config['actionItems'], [
          'layoutBack',
          kQueueLayoutSwitchActionItem,
        ]);
        expect(subLyricsLandActions.config['actionBarStyle'], 'pills');

        final subLyricsPort = subLyrics.layoutFor(WorkspaceAspectBucket.portrait).tiles;
        final subLyricsPortLyrics = subLyricsPort.firstWhere(
          (t) => t.type == WorkspaceModuleType.lyrics,
        );
        expect(subLyricsPortLyrics.config['lyricsOnly'], isFalse);
        final subLyricsPortActions = subLyricsPort.firstWhere(
          (t) => t.type == WorkspaceModuleType.actionBar,
        );
        expect(subLyricsPortActions.config['actionItems'], [
          'layoutBack',
          kQueueLayoutSwitchActionItem,
        ]);
        expect(subLyricsPortActions.config['actionBarStyle'], 'pills');

        final subQueue = byId['saved:preset_sub_queue']!;
        for (final bucket in WorkspaceAspectBucket.values) {
          final tiles = subQueue.layoutFor(bucket).tiles;
          final queueTile = tiles.firstWhere(
            (t) => t.type == WorkspaceModuleType.queue,
          );
          expect(queueTile.config['showHeader'], isTrue);
          final actionsTile = tiles.firstWhere(
            (t) => t.type == WorkspaceModuleType.actionBar,
          );
          expect(actionsTile.config['actionItems'], [
            'layoutBack',
            kLyricsLayoutSwitchActionItem,
          ]);
          expect(actionsTile.config['actionBarStyle'], 'pills');
        }

        for (final preset in seeded) {
          final lowerName = preset.name.toLowerCase();
          for (final term in forbiddenTerms) {
            expect(
              lowerName.contains(term),
              isFalse,
              reason: '${preset.id} name "${preset.name}" must not contain "$term"',
            );
          }
          for (final bucket in WorkspaceAspectBucket.values) {
            final layout = preset.layoutsByBucket[bucket];
            expect(
              layout,
              isNotNull,
              reason: '${preset.id} missing ${bucket.id}',
            );
            final tiles = layout!.tiles;
            expect(tiles, isNotEmpty);
            for (var i = 0; i < tiles.length; i++) {
              final a = tiles[i];
              expect(
                a.isWithinBounds(cols: bucket.cols, rows: bucket.rows),
                isTrue,
                reason: '${preset.id}/${bucket.id} tile ${a.id} out of bounds',
              );
              if (a.type == WorkspaceModuleType.lyrics &&
                  a.lyricsStyle == 'scrolling') {
                expect(
                  a.lyricsEdgeFade,
                  isTrue,
                  reason:
                      '${preset.id}/${bucket.id} scrolling lyrics tile ${a.id} should enable lyricsEdgeFade',
                );
              }
              if (a.type == WorkspaceModuleType.layoutSwitch) {
                expect(
                  allowedSwitchTargets.contains(a.targetLayoutId),
                  isTrue,
                  reason:
                      '${preset.id}/${bucket.id} tile ${a.id} has unexpected targetLayout ${a.targetLayoutId}',
                );
              }
              if (!layout.allowOverlap) {
                for (var j = i + 1; j < tiles.length; j++) {
                  expect(
                    a.overlaps(tiles[j]),
                    isFalse,
                    reason:
                        '${preset.id}/${bucket.id} tiles ${a.id} and ${tiles[j].id} overlap',
                  );
                }
              }
            }
          }
        }
      },
    );

    test(
      'seeds defaults once on legacy unseeded state and never re-adds deleted defaults',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        // Simulate legacy stored JSON without seededDefaults flag and with 1 custom preset.
        final customPreset = SavedPlayerLayoutPreset(
          id: 'saved:my_custom',
          name: 'My Custom',
          layoutsByBucket: WorkspaceLayoutState.defaults(
            loaded: true,
          ).layoutsByBucket,
        );
        final legacyState = WorkspaceLayoutState(
          layoutsByBucket: WorkspaceLayoutState.defaults(
            loaded: true,
          ).layoutsByBucket,
          savedPresets: [customPreset],
          loaded: true,
          seededDefaults: false,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(legacyState),
        );

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final afterSeed = container.read(workspaceLayoutProvider);
        expect(afterSeed.seededDefaults, isTrue);
        expect(afterSeed.savedPresets.any((p) => p.id == 'saved:my_custom'), isTrue);
        expect(
          afterSeed.savedPresets.any((p) => p.id == 'saved:preset_console'),
          isTrue,
        );
        expect(
          afterSeed.savedPresets.any((p) => p.id == 'saved:preset_sub_queue'),
          isTrue,
        );

        // Delete a seeded preset and verify it stays deleted after reload.
        final deleted = container
            .read(workspaceLayoutProvider.notifier)
            .deleteSavedPreset('saved:preset_console');
        expect(deleted, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final container2 = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container2.dispose);
        container2.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final reloaded = container2.read(workspaceLayoutProvider);
        expect(reloaded.seededDefaults, isTrue);
        expect(
          reloaded.savedPresets.any((p) => p.id == 'saved:preset_console'),
          isFalse,
        );
      },
    );

    test(
      'restoreDefaultPresets restores only missing defaults without overwriting edited ones',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final notifier = container.read(workspaceLayoutProvider.notifier);

        // Edit Studio in place with custom single-tile landscape layout.
        final editedLandscape = const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[
            WorkspaceTile(
              id: 'custom_art_only',
              type: WorkspaceModuleType.artwork,
              col: 0,
              row: 0,
              colSpan: 12,
              rowSpan: 8,
            ),
          ],
        );
        expect(
          notifier.updateSavedPreset(
            'saved:preset_console',
            buckets: {WorkspaceAspectBucket.landscape: editedLandscape},
          ),
          isTrue,
        );

        // Delete two defaults.
        expect(notifier.deleteSavedPreset('saved:preset_wave'), isTrue);
        expect(notifier.deleteSavedPreset('saved:preset_sub_queue'), isTrue);

        // Restore defaults -> only the 2 missing ones should be restored.
        final count = notifier.restoreDefaultPresets();
        expect(count, 2);

        final state = container.read(workspaceLayoutProvider);
        expect(state.savedPresetById('saved:preset_wave'), isNotNull);
        expect(state.savedPresetById('saved:preset_sub_queue'), isNotNull);
        // Console must keep our user edit intact!
        final console = state.savedPresetById('saved:preset_console')!;
        expect(
          console.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.id,
          'custom_art_only',
        );
      },
    );

    test(
      'createLayoutPreset (regular & _ sub-layout) and updateSavedPreset persist cleanly',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final notifier = container.read(workspaceLayoutProvider.notifier);

        // Regular blank starter layout.
        final regular = notifier.createLayoutPreset(name: 'Night Desk');
        expect(regular.name, 'Night Desk');
        expect(isSubLayoutName(regular.name), isFalse);
        for (final bucket in WorkspaceAspectBucket.values) {
          final tiles = regular.layoutFor(bucket).tiles;
          expect(tiles.length, 2);
          expect(
            tiles.map((t) => t.type).toSet(),
            equals({WorkspaceModuleType.artwork, WorkspaceModuleType.transport}),
          );
        }

        // Sub-layout automatically gets _ prefix when omitted.
        final sub = notifier.createLayoutPreset(
          name: 'Mini Queue',
          isSubLayout: true,
        );
        expect(sub.name, '_Mini Queue');
        expect(isSubLayoutName(sub.name), isTrue);

        // Update in-place name and landscape bucket.
        const updatedLandscape = WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[
            WorkspaceTile(
              id: 'updated_queue',
              type: WorkspaceModuleType.queue,
              col: 0,
              row: 0,
              colSpan: 12,
              rowSpan: 8,
            ),
          ],
        );
        expect(
          notifier.updateSavedPreset(
            sub.id,
            name: '_Big Queue',
            buckets: {WorkspaceAspectBucket.landscape: updatedLandscape},
          ),
          isTrue,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        // Verify persistence in a fresh container.
        final container2 = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container2.dispose);
        container2.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final reloadedSub = container2
            .read(workspaceLayoutProvider)
            .savedPresetById(sub.id);
        expect(reloadedSub, isNotNull);
        expect(reloadedSub!.name, '_Big Queue');
        expect(
          reloadedSub.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.id,
          'updated_queue',
        );
      },
    );

    test('swapOrMoveTile swaps two tiles cleanly and avoids overlaps', () {
      const bucket = WorkspaceAspectBucket.landscape; // 12x8
      const left = WorkspaceTile(
        id: 'left',
        type: WorkspaceModuleType.artwork,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
      );
      const right = WorkspaceTile(
        id: 'right',
        type: WorkspaceModuleType.queue,
        col: 4,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
      );

      // Same-size swap.
      final swapped = swapOrMoveTile(
        const [left, right],
        'left',
        4,
        0,
        bucket,
      );
      final newLeft = swapped.firstWhere((t) => t.id == 'left');
      final newRight = swapped.firstWhere((t) => t.id == 'right');
      expect(newLeft.col, 4);
      expect(newLeft.row, 0);
      expect(newRight.col, 0);
      expect(newRight.row, 0);
      expect(newLeft.overlaps(newRight), isFalse);

      // Different-size rectangle swap on a full 12x8 grid.
      const narrow = WorkspaceTile(
        id: 'narrow',
        type: WorkspaceModuleType.artwork,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 8,
      );
      const wide = WorkspaceTile(
        id: 'wide',
        type: WorkspaceModuleType.lyrics,
        col: 4,
        row: 0,
        colSpan: 8,
        rowSpan: 8,
      );
      final rectSwapped = swapOrMoveTile(
        const [narrow, wide],
        'narrow',
        6,
        0,
        bucket,
      );
      final newNarrow = rectSwapped.firstWhere((t) => t.id == 'narrow');
      final newWide = rectSwapped.firstWhere((t) => t.id == 'wide');
      expect(newNarrow.overlaps(newWide), isFalse);
      expect(newNarrow.col, 4);
      expect(newNarrow.colSpan, 8);
      expect(newWide.col, 0);
      expect(newWide.colSpan, 4);
    });

    test(
      'addModuleMakingRoom splits largest non-layoutSwitch tile on a full grid and supports replaceTileId',
      () {
        const bucket = WorkspaceAspectBucket.landscape; // 12x8
        const fullTiles = <WorkspaceTile>[
          WorkspaceTile(
            id: 'l_min_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 7,
            rowSpan: 5,
          ),
          WorkspaceTile(
            id: 'l_min_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 7,
            rowSpan: 3,
          ),
          WorkspaceTile(
            id: 'l_min_queue',
            type: WorkspaceModuleType.queue,
            col: 7,
            row: 0,
            colSpan: 5,
            rowSpan: 8,
          ),
        ];
        // Minimal landscape is 100% full: artwork 7x5, transport 7x3, queue 5x8 (area 40).
        final afterSplit = addModuleMakingRoom(
          fullTiles,
          WorkspaceModuleType.visualizer,
          bucket,
        );
        expect(afterSplit, isNotNull);
        expect(afterSplit!.length, fullTiles.length + 1);
        expect(
          afterSplit.any((t) => t.type == WorkspaceModuleType.visualizer),
          isTrue,
        );
        // Every tile must be in-bounds and non-overlapping.
        for (var i = 0; i < afterSplit.length; i++) {
          final a = afterSplit[i];
          expect(a.isWithinBounds(cols: bucket.cols, rows: bucket.rows), isTrue);
          for (var j = i + 1; j < afterSplit.length; j++) {
            expect(a.overlaps(afterSplit[j]), isFalse);
          }
        }

        // Replacing a specific tile on a full grid.
        final afterReplace = addModuleMakingRoom(
          fullTiles,
          WorkspaceModuleType.equalizer,
          bucket,
          replaceTileId: 'l_min_queue',
        );
        expect(afterReplace, isNotNull);
        expect(afterReplace!.length, fullTiles.length);
        expect(afterReplace.any((t) => t.id == 'l_min_queue'), isFalse);
        expect(
          afterReplace.any((t) => t.type == WorkspaceModuleType.equalizer),
          isTrue,
        );
      },
    );
  });

  group('WorkspaceStyleConfig, resolveWorkspaceTheme, and v1->v2 migration', () {
    test('parseWorkspaceHexColor parses #RGB, #RRGGBB, #AARRGGBB and rejects invalid', () {
      expect(parseWorkspaceHexColor('#abc'), const Color(0xFFAABBCC));
      expect(parseWorkspaceHexColor('#12131A'), const Color(0xFF12131A));
      expect(parseWorkspaceHexColor('0x80123456'), const Color(0x80123456));
      expect(parseWorkspaceHexColor(''), isNull);
      expect(parseWorkspaceHexColor('#12345'), isNull);
      expect(parseWorkspaceHexColor('#GGGGGG'), isNull);
      expect(parseWorkspaceHexColor(null), isNull);
    });

    test('WorkspaceStyleConfig JSON round-trip omits defaults and preserves custom fields', () {
      const def = WorkspaceStyleConfig();
      expect(def.isDefault, isTrue);
      expect(def.toJson(), isEmpty);
      expect(def.summaryLabel, 'Theme');
      expect(WorkspaceStyleConfig.fromJson(const <String, dynamic>{}), equals(def));

      const custom = WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.staticColor,
        bgHex: '#12131A',
        bgScrim: 0.65,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
        accentMode: WorkspaceAccentMode.staticColor,
        accentHex: '#FF4081',
        foregroundMode: WorkspaceForegroundMode.theme,
      );
      expect(custom.isDefault, isFalse);
      expect(custom.summaryLabel, 'Custom Color');

      final json = custom.toJson();
      expect(json.containsKey('surfaceHex'), isFalse);
      expect(json.containsKey('foregroundHex'), isFalse);
      expect(json['bgMode'], 'static_color');
      expect(json['bgHex'], '#12131A');
      expect(json['bgScrim'], 0.65);

      final roundTrip = WorkspaceStyleConfig.fromJson(json);
      expect(roundTrip, equals(custom));
    });

    test('SavedPlayerLayoutPreset omits default style in JSON and preserves custom style in base64 export/import', () {
      final baseBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
        for (final entry
            in WorkspaceLayoutState.defaults(loaded: true).layoutsByBucket.entries)
          entry.key: entry.value.copyWith(preset: WorkspacePreset.custom),
      };

      final defaultPreset = SavedPlayerLayoutPreset(
        id: 'saved:default_styled',
        name: 'Default Styled',
        layoutsByBucket: baseBuckets,
      );
      expect(defaultPreset.toJson().containsKey('style'), isFalse);

      const customStyle = WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        bgScrim: 0.3,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
      );
      final styledPreset = defaultPreset.copyWith(style: customStyle);
      expect(styledPreset.toJson().containsKey('style'), isTrue);
      expect(styledPreset.contentHash, isNot(defaultPreset.contentHash));

      final fromJson = SavedPlayerLayoutPreset.fromJson(styledPreset.toJson());
      expect(fromJson, equals(styledPreset));
      expect(fromJson!.style, equals(customStyle));

      final b64 = encodePlayerLayoutPresetBase64(
        name: styledPreset.name,
        layoutsByBucket: styledPreset.layoutsByBucket,
        style: styledPreset.style,
        rootPresetId: styledPreset.id,
      );
      final decoded = decodePlayerLayoutPresetBase64(b64);
      expect(decoded, isNotNull);
      expect(decoded!.style, equals(customStyle));
    });

    test('resolveWorkspaceTheme resolves theme, ambientBlur, coverDominant, staticColor, and auto-contrast', () {
      final baseDark = AppColors.from(AppThemeMode.dark, AppAccent.teal);
      const palette = AmbiencePalette(
        Color(0xFF1E3A8A),
        Color(0xFFF59E0B),
      );

      // 1. Default theme mode returns base untouched.
      final resDefault = resolveWorkspaceTheme(
        base: baseDark,
        style: const WorkspaceStyleConfig(),
        palette: palette,
      );
      expect(resDefault.colors.bg, baseDark.bg);
      expect(resDefault.colors.accent, baseDark.accent);
      expect(resDefault.ambienceStyle, isNull);
      expect(resDefault.solidBackgroundColor, baseDark.bg);
      expect(resDefault.previewSwatchColor, isNull);

      // 2. Ambient blur with coverDominant accent and transparent surfaces.
      final resBlur = resolveWorkspaceTheme(
        base: baseDark,
        style: const WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.ambientBlur,
          bgScrim: 0.5,
          surfaceMode: WorkspaceSurfaceMode.transparent,
          accentMode: WorkspaceAccentMode.coverDominant,
        ),
        palette: palette,
      );
      expect(resBlur.ambienceStyle, AmbienceStyle.blur);
      expect(resBlur.solidBackgroundColor, isNull);
      expect(resBlur.scrimOpacity, 0.5);
      expect(resBlur.colors.card, Colors.transparent);
      expect(resBlur.colors.isLight, isFalse);
      expect(resBlur.colors.accent, isNot(baseDark.accent));
      expect(resBlur.colors.onAccent, AppAccent.onAccentFor(resBlur.colors.accent));

      // 3. Cover dominant solid background.
      final resDominant = resolveWorkspaceTheme(
        base: baseDark,
        style: const WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.coverDominant,
          bgScrim: 0.0,
          accentMode: WorkspaceAccentMode.coverSecondary,
        ),
        palette: palette,
      );
      expect(resDominant.ambienceStyle, isNull);
      expect(resDominant.solidBackgroundColor, palette.primary);
      expect(resDominant.colors.bg, palette.primary);

      // 4. Bright static color triggers dark auto-contrast foreground.
      final resBright = resolveWorkspaceTheme(
        base: baseDark,
        style: const WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.staticColor,
          bgHex: '#F4F6FA',
          accentMode: WorkspaceAccentMode.staticColor,
          accentHex: '#FFEE58',
          foregroundMode: WorkspaceForegroundMode.auto,
        ),
        palette: palette,
      );
      expect(resBright.solidBackgroundColor, const Color(0xFFF4F6FA));
      expect(resBright.previewSwatchColor, const Color(0xFFF4F6FA));
      expect(resBright.colors.isLight, isTrue);
      expect(resBright.colors.text.computeLuminance(), lessThan(0.1));
      // Yellow accent must pair with dark onAccent text.
      expect(resBright.colors.onAccent.computeLuminance(), lessThan(0.1));

      // 5. Dark static color triggers light auto-contrast foreground.
      final resDarkStatic = resolveWorkspaceTheme(
        base: AppColors.from(AppThemeMode.light, AppAccent.teal),
        style: const WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.staticColor,
          bgHex: '#0D1017',
          foregroundMode: WorkspaceForegroundMode.auto,
        ),
        palette: palette,
      );
      expect(resDarkStatic.colors.isLight, isFalse);
      expect(resDarkStatic.colors.text.computeLuminance(), greaterThan(0.8));
    });

    test('activePresetFor matches legacy built-in IDs and updateSavedPresetStyle persists', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      container.listen(workspaceLayoutProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(workspaceLayoutProvider);
      expect(state.activePresetFor('immersive')?.id, 'saved:preset_immersive');
      expect(state.activePresetFor('console')?.id, 'saved:preset_console');
      expect(state.activePresetFor('saved:preset_immersive')?.id, 'saved:preset_immersive');

      const newStyle = WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.staticColor,
        bgHex: '#181A24',
        accentMode: WorkspaceAccentMode.staticColor,
        accentHex: '#38BDF8',
      );
      final ok = container
          .read(workspaceLayoutProvider.notifier)
          .updateSavedPresetStyle('saved:preset_immersive', newStyle);
      expect(ok, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final container2 = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container2.dispose);
      container2.listen(workspaceLayoutProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final reloaded = container2.read(workspaceLayoutProvider);
      expect(reloaded.activeStyleFor('immersive'), equals(newStyle));
    });

    test(
      'seededDefaultsVersion v1->v8 migration upgrades legacy seeded presets to all 12 v8 presets cleanly',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final baseBuckets = WorkspaceLayoutState.defaults(
          loaded: true,
        ).layoutsByBucket;
        final v1Presets = <SavedPlayerLayoutPreset>[
          SavedPlayerLayoutPreset(
            id: 'saved:preset_pocket',
            name: 'Pocket',
            layoutsByBucket: baseBuckets,
          ),
          SavedPlayerLayoutPreset(
            id: 'saved:preset_lyrics_focus',
            name: '_Lyrics',
            layoutsByBucket: baseBuckets,
          ),
          SavedPlayerLayoutPreset(
            id: 'saved:preset_queue_view',
            name: '_Queue',
            layoutsByBucket: baseBuckets,
          ),
        ];
        final v1State = WorkspaceLayoutState(
          layoutsByBucket: baseBuckets,
          savedPresets: v1Presets,
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 1,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v1State),
        );

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final migrated = container.read(workspaceLayoutProvider);
        expect(migrated.seededDefaults, isTrue);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);

        // All 12 v8 seeded presets are installed and legacy seeded IDs removed.
        expect(migrated.savedPresetById('saved:preset_immersive')?.name, 'Immersive');
        expect(migrated.savedPresetById('saved:preset_lumina')?.name, 'Lumina');
        expect(migrated.savedPresetById('saved:preset_turntable')?.name, 'Turntable');
        expect(migrated.savedPresetById('saved:preset_sub_lyrics')?.name, '_Lyrics');
        expect(migrated.savedPresetById('saved:preset_sub_queue')?.name, '_Queue');
        expect(migrated.savedPresetById('saved:preset_pocket'), isNull);
        expect(migrated.savedPresetById('saved:preset_lyrics_focus'), isNull);
        expect(migrated.savedPresetById('saved:preset_queue_view'), isNull);
      },
    );

    test(
      'v7 -> v8 migration replaces seeded presets, drops obsolete saved:preset_* IDs, and preserves custom user presets untouched',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final opaqueBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
          WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: <WorkspaceTile>[
              WorkspaceTile(
                id: 'p_tile',
                type: WorkspaceModuleType.artwork,
                col: 0,
                row: 0,
                colSpan: 6,
                rowSpan: 6,
                config: <String, dynamic>{'bgStyle': 'translucent'},
              ),
            ],
          ),
          WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: <WorkspaceTile>[
              WorkspaceTile(
                id: 'l_tile',
                type: WorkspaceModuleType.artwork,
                col: 0,
                row: 0,
                colSpan: 6,
                rowSpan: 6,
                config: <String, dynamic>{'bgStyle': 'solid'},
              ),
            ],
          ),
        };

        final v7State = WorkspaceLayoutState(
          layoutsByBucket: opaqueBuckets,
          savedPresets: <SavedPlayerLayoutPreset>[
            SavedPlayerLayoutPreset(
              id: 'saved:preset_immersive',
              name: 'Lumina',
              layoutsByBucket: opaqueBuckets,
            ),
            SavedPlayerLayoutPreset(
              id: 'saved:preset_docked_specs',
              name: 'Hi-Res',
              layoutsByBucket: opaqueBuckets,
              style: const WorkspaceStyleConfig(
                bgMode: WorkspaceBgMode.ambientGradient,
                surfaceMode: WorkspaceSurfaceMode.coverTinted,
              ),
            ),
            SavedPlayerLayoutPreset(
              id: 'saved:preset_obsolete_legacy',
              name: 'Legacy Removed Preset',
              layoutsByBucket: opaqueBuckets,
            ),
            SavedPlayerLayoutPreset(
              id: 'saved:my_custom_layout',
              name: 'My Custom Layout',
              layoutsByBucket: opaqueBuckets,
              style: const WorkspaceStyleConfig(
                surfaceMode: WorkspaceSurfaceMode.theme,
              ),
            ),
          ],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 7,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v7State),
        );

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final migrated = container.read(workspaceLayoutProvider);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);

        // Fresh v8 seeded presets replace old versions in place.
        final immersive = migrated.savedPresetById('saved:preset_immersive')!;
        expect(immersive.name, 'Immersive');
        expect(immersive.style.bgMode, WorkspaceBgMode.theme);

        final hires = migrated.savedPresetById('saved:preset_hires')!;
        expect(hires.name, 'Hi-Res');
        expect(hires.style.bgMode, WorkspaceBgMode.ambientGradient);
        expect(hires.style.surfaceMode, WorkspaceSurfaceMode.transparent);
        expect(
          hires.layoutFor(WorkspaceAspectBucket.landscape).tiles.length,
          greaterThan(1),
        );

        // Obsolete saved:preset_* IDs removed cleanly; activePresetFor falls back to Immersive.
        expect(migrated.savedPresetById('saved:preset_docked_specs'), isNull);
        expect(migrated.savedPresetById('saved:preset_obsolete_legacy'), isNull);
        expect(
          migrated.activePresetFor('saved:preset_obsolete_legacy')?.id,
          'saved:preset_immersive',
        );

        // Shared _Lyrics and _Queue sub-layouts are installed on v8 migration.
        expect(migrated.savedPresetById('saved:preset_sub_lyrics'), isNotNull);
        expect(migrated.savedPresetById('saved:preset_sub_queue'), isNotNull);

        // User-created custom preset must remain completely untouched.
        final custom = migrated.savedPresetById('saved:my_custom_layout')!;
        expect(custom.name, 'My Custom Layout');
        expect(custom.style.surfaceMode, WorkspaceSurfaceMode.theme);
        expect(
          custom.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.showBorder,
          isTrue,
        );
        expect(
          custom.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.backgroundStyle,
          'solid',
        );
      },
    );

    test(
      'v8 -> v9 migration updates _Lyrics and _Queue sub-layouts without losing custom presets',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final customBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
          WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: <WorkspaceTile>[
              WorkspaceTile(
                id: 'custom_p',
                type: WorkspaceModuleType.artwork,
                col: 0,
                row: 0,
                colSpan: 6,
                rowSpan: 6,
                config: <String, dynamic>{'bgStyle': 'solid'},
              ),
            ],
          ),
          WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: <WorkspaceTile>[
              WorkspaceTile(
                id: 'custom_l',
                type: WorkspaceModuleType.artwork,
                col: 0,
                row: 0,
                colSpan: 6,
                rowSpan: 6,
                config: <String, dynamic>{'bgStyle': 'solid'},
              ),
            ],
          ),
        };

        final legacyV8SubLyrics = SavedPlayerLayoutPreset(
          id: 'saved:preset_sub_lyrics',
          name: '_Lyrics',
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'old_sub_lyrics_p',
                  type: WorkspaceModuleType.lyrics,
                  col: 0,
                  row: 0,
                  colSpan: 6,
                  rowSpan: 9,
                  config: <String, dynamic>{'lyricsOnly': true},
                ),
              ],
            ),
            WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'old_sub_lyrics_l',
                  type: WorkspaceModuleType.lyrics,
                  col: 2,
                  row: 0,
                  colSpan: 8,
                  rowSpan: 6,
                  config: <String, dynamic>{'lyricsOnly': true},
                ),
              ],
            ),
          },
        );

        final legacyV8SubQueue = SavedPlayerLayoutPreset(
          id: 'saved:preset_sub_queue',
          name: '_Queue',
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'old_sub_queue_p',
                  type: WorkspaceModuleType.queue,
                  col: 0,
                  row: 0,
                  colSpan: 6,
                  rowSpan: 9,
                  config: <String, dynamic>{'showHeader': false},
                ),
              ],
            ),
            WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'old_sub_queue_l',
                  type: WorkspaceModuleType.queue,
                  col: 5,
                  row: 0,
                  colSpan: 7,
                  rowSpan: 7,
                  config: <String, dynamic>{'showHeader': true},
                ),
              ],
            ),
          },
        );

        final v8State = WorkspaceLayoutState(
          layoutsByBucket: customBuckets,
          savedPresets: <SavedPlayerLayoutPreset>[
            legacyV8SubLyrics,
            legacyV8SubQueue,
            SavedPlayerLayoutPreset(
              id: 'saved:my_v8_custom',
              name: 'My V8 Custom',
              layoutsByBucket: customBuckets,
              style: const WorkspaceStyleConfig(
                surfaceMode: WorkspaceSurfaceMode.theme,
              ),
            ),
          ],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 8,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v8State),
        );

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final migrated = container.read(workspaceLayoutProvider);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);

        final subLyrics = migrated.savedPresetById('saved:preset_sub_lyrics')!;
        final subLyricsLand =
            subLyrics.layoutFor(WorkspaceAspectBucket.landscape).tiles;
        expect(
          subLyricsLand.any((t) => t.type == WorkspaceModuleType.artwork),
          isTrue,
        );
        expect(
          subLyricsLand
              .firstWhere((t) => t.type == WorkspaceModuleType.lyrics)
              .config['lyricsOnly'],
          isFalse,
        );
        expect(
          subLyricsLand
              .firstWhere((t) => t.type == WorkspaceModuleType.actionBar)
              .config['actionItems'],
          ['layoutBack', kQueueLayoutSwitchActionItem],
        );
        expect(
          subLyrics
              .layoutFor(WorkspaceAspectBucket.portrait)
              .tiles
              .firstWhere((t) => t.type == WorkspaceModuleType.lyrics)
              .config['lyricsOnly'],
          isFalse,
        );

        final subQueue = migrated.savedPresetById('saved:preset_sub_queue')!;
        for (final bucket in WorkspaceAspectBucket.values) {
          final tiles = subQueue.layoutFor(bucket).tiles;
          expect(
            tiles
                .firstWhere((t) => t.type == WorkspaceModuleType.queue)
                .config['showHeader'],
            isTrue,
          );
          expect(
            tiles
                .firstWhere((t) => t.type == WorkspaceModuleType.actionBar)
                .config['actionItems'],
            ['layoutBack', kLyricsLayoutSwitchActionItem],
          );
        }

        // Custom user preset must remain completely untouched.
        final custom = migrated.savedPresetById('saved:my_v8_custom')!;
        expect(custom.name, 'My V8 Custom');
        expect(custom.style.surfaceMode, WorkspaceSurfaceMode.theme);
        expect(
          custom.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.id,
          'custom_l',
        );
      },
    );

    test(
      'v9 -> v10 migration refreshes saved:preset_immersive without losing custom presets',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final customPreset = SavedPlayerLayoutPreset(
          id: 'saved:my_v9_custom',
          name: 'My V9 Custom',
          style: const WorkspaceStyleConfig(
            bgMode: WorkspaceBgMode.staticColor,
            bgHex: '#101420',
          ),
          layoutsByBucket: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'v9_custom_l',
                  type: WorkspaceModuleType.artwork,
                  col: 0,
                  row: 0,
                  colSpan: 6,
                  rowSpan: 8,
                ),
              ],
            ),
            WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
              preset: WorkspacePreset.custom,
              tiles: <WorkspaceTile>[
                WorkspaceTile(
                  id: 'v9_custom_p',
                  type: WorkspaceModuleType.artwork,
                  col: 0,
                  row: 0,
                  colSpan: 6,
                  rowSpan: 6,
                ),
              ],
            ),
          },
        );
        final staleImmersive = defaultSeededPlayerLayoutPresets()
            .firstWhere((p) => p.id == 'saved:preset_immersive')
            .copyWith(
              style: const WorkspaceStyleConfig(
                bgMode: WorkspaceBgMode.ambientGradient,
                headerStyle: WorkspaceHeaderStyle.minimal,
              ),
            );
        final v9State = WorkspaceLayoutState(
          layoutsByBucket: staleImmersive.layoutsByBucket,
          savedPresets: <SavedPlayerLayoutPreset>[
            staleImmersive,
            ...defaultSeededPlayerLayoutPresets().where(
              (p) => p.id != 'saved:preset_immersive',
            ),
            customPreset,
          ],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 9,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v9State),
        );

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final migrated = container.read(workspaceLayoutProvider);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);

        final refreshed = migrated.savedPresetById('saved:preset_immersive')!;
        expect(refreshed.style.bgMode, WorkspaceBgMode.theme);
        expect(refreshed.style.accentMode, WorkspaceAccentMode.coverDominant);
        expect(refreshed.style.headerStyle, WorkspaceHeaderStyle.standard);
        expect(
          refreshed
              .layoutFor(WorkspaceAspectBucket.landscape)
              .tiles
              .any((t) => t.type == WorkspaceModuleType.lyrics && t.showQueueTab),
          isTrue,
        );
        expect(
          refreshed.layoutFor(WorkspaceAspectBucket.landscape).hasQueueAccess,
          isTrue,
        );

        final custom = migrated.savedPresetById('saved:my_v9_custom')!;
        expect(custom.name, 'My V9 Custom');
        expect(custom.style.bgHex, '#101420');
        expect(
          custom.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.id,
          'v9_custom_l',
        );
      },
    );

    test('decodeLayoutsByAspectJson gracefully reads legacy 4-bucket JSON', () {
      const legacyJson = '''
{
  "portrait": {"preset": "custom", "tiles": [{"id": "p1", "type": "artwork", "col": 0, "row": 0, "colSpan": 6, "rowSpan": 6}]},
  "square": {"preset": "custom", "tiles": [{"id": "sq1", "type": "artwork", "col": 0, "row": 0, "colSpan": 8, "rowSpan": 6}]},
  "ultrawide": {"preset": "custom", "tiles": [{"id": "uw1", "type": "artwork", "col": 0, "row": 0, "colSpan": 16, "rowSpan": 8}]},
  "seededDefaults": true,
  "seededDefaultsVersion": 2
}
''';
      final decoded = decodeLayoutsByAspectJson(legacyJson);
      expect(decoded, isNotNull);
      expect(
        decoded!.layoutFor(WorkspaceAspectBucket.portrait).tiles.single.id,
        'p1',
      );
      // Missing landscape fell back cleanly to legacy ultrawide, clamped to 12x8.
      final landTile =
          decoded.layoutFor(WorkspaceAspectBucket.landscape).tiles.single;
      expect(landTile.id, 'uw1');
      expect(landTile.colSpan, lessThanOrEqualTo(12));
    });

    test(
      'editing a seeded preset sets userModified, round-trips JSON, and survives v10 -> v13 migrations untouched',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        // 1. Default seeded preset starts with userModified == false and omits it from JSON.
        final initialImmersive = container
            .read(workspaceLayoutProvider)
            .savedPresetById('saved:preset_immersive')!;
        expect(initialImmersive.userModified, isFalse);
        expect(initialImmersive.toJson().containsKey('userModified'), isFalse);

        // 2. Editing a seeded preset marks userModified == true.
        final notifier = container.read(workspaceLayoutProvider.notifier);
        const customLandscape = WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[
            WorkspaceTile(
              id: 'user_custom_art',
              type: WorkspaceModuleType.artwork,
              col: 0,
              row: 0,
              colSpan: 6,
              rowSpan: 8,
            ),
          ],
        );
        const customStyle = WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.staticColor,
          bgHex: '#112233',
        );
        final ok = notifier.updateSavedPreset(
          'saved:preset_immersive',
          buckets: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            WorkspaceAspectBucket.landscape: customLandscape,
            WorkspaceAspectBucket.portrait: initialImmersive.layoutFor(
              WorkspaceAspectBucket.portrait,
            ),
          },
          style: customStyle,
        );
        expect(ok, isTrue);

        final editedImmersive = container
            .read(workspaceLayoutProvider)
            .savedPresetById('saved:preset_immersive')!;
        expect(editedImmersive.userModified, isTrue);
        expect(editedImmersive.toJson()['userModified'], isTrue);
        expect(editedImmersive, isNot(equals(editedImmersive.copyWith(userModified: false))));

        // Round-trip through JSON preserves userModified == true.
        final roundTripped = SavedPlayerLayoutPreset.fromJson(
          editedImmersive.toJson(),
        );
        expect(roundTripped, equals(editedImmersive));
        expect(roundTripped!.userModified, isTrue);

        // 3. Simulate app upgrade from v10 -> v13 with both a user-modified
        //    `saved:preset_immersive` and an unmodified stale `saved:preset_lumina`.
        final staleLumina = defaultSeededPlayerLayoutPresets()
            .firstWhere((p) => p.id == 'saved:preset_lumina')
            .copyWith(
              style: const WorkspaceStyleConfig(
                bgMode: WorkspaceBgMode.staticColor,
                bgHex: '#999999',
              ),
            );
        final v10State = WorkspaceLayoutState(
          layoutsByBucket: editedImmersive.layoutsByBucket,
          savedPresets: <SavedPlayerLayoutPreset>[
            editedImmersive,
            staleLumina,
            ...defaultSeededPlayerLayoutPresets().where(
              (p) =>
                  p.id != 'saved:preset_immersive' &&
                  p.id != 'saved:preset_lumina',
            ),
          ],
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: 10,
        );
        await db.setSetting(
          kWorkspaceLayoutsByAspectKey,
          encodeLayoutsByAspectJson(v10State),
        );

        final container2 = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container2.dispose);

        container2.listen(workspaceLayoutProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final migrated = container2.read(workspaceLayoutProvider);
        expect(migrated.seededDefaultsVersion, kCurrentSeededDefaultsVersion);

        // User-modified `saved:preset_immersive` must survive v10 -> v13 untouched!
        final preserved = migrated.savedPresetById('saved:preset_immersive')!;
        expect(preserved.userModified, isTrue);
        expect(preserved.style, customStyle);
        expect(
          preserved.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.id,
          'user_custom_art',
        );

        // Unmodified `saved:preset_lumina` was refreshed by v11 migration.
        final refreshedLumina = migrated.savedPresetById('saved:preset_lumina')!;
        expect(refreshedLumina.userModified, isFalse);
        expect(refreshedLumina.style.bgMode, WorkspaceBgMode.ambientBlur);
      },
    );
  });
}
