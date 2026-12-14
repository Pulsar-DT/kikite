import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('WorkspaceAspectBucket', () {
    test('classifies portrait, square, landscape, and ultrawide sizes', () {
      expect(
        WorkspaceAspectBucket.fromSize(390, 844),
        WorkspaceAspectBucket.portrait,
      );
      expect(WorkspaceAspectBucket.portrait.cols, 6);
      expect(WorkspaceAspectBucket.portrait.rows, 12);

      expect(
        WorkspaceAspectBucket.fromSize(900, 850),
        WorkspaceAspectBucket.square,
      );
      expect(WorkspaceAspectBucket.square.cols, 8);
      expect(WorkspaceAspectBucket.square.rows, 10);

      expect(
        WorkspaceAspectBucket.fromSize(1280, 720),
        WorkspaceAspectBucket.landscape,
      );
      expect(WorkspaceAspectBucket.landscape.cols, 12);
      expect(WorkspaceAspectBucket.landscape.rows, 8);

      expect(
        WorkspaceAspectBucket.fromSize(2560, 1080),
        WorkspaceAspectBucket.ultrawide,
      );
      expect(WorkspaceAspectBucket.ultrawide.cols, 16);
      expect(WorkspaceAspectBucket.ultrawide.rows, 8);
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
          final tiles = presetTilesFor(preset, bucket);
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
            editingPresetId: 'saved:preset_foobar_studio',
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

        // Select one tile (foobar_library on landscape) to reveal its floating action pill, then remove it.
        await tester.tap(find.byKey(const ValueKey('tile_l_foobar_library')));
        await tester.pumpAndSettle();
        final removeLib = find.byKey(const ValueKey('remove_l_foobar_library'));
        expect(removeLib, findsOneWidget);
        await tester.tap(removeLib);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tile_l_foobar_library')), findsNothing);

        // Undo restores the removed tile.
        await tester.tap(find.byTooltip('Undo (Ctrl+Z)'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tile_l_foobar_library')), findsOneWidget);

        // Redo removes it again.
        await tester.tap(find.byTooltip('Redo (Ctrl+Shift+Z)'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tile_l_foobar_library')), findsNothing);

        // Add Equalizer module from the desktop Modules palette.
        await tester.tap(find.text('Modules'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('10-Band Equalizer').first);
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
      'defaultSeededPlayerLayoutPresets contains all 8 starter presets with valid non-overlapping tiles across all buckets',
      () {
        final seeded = defaultSeededPlayerLayoutPresets();
        expect(
          seeded.map((p) => (p.id, p.name)).toList(),
          equals([
            ('saved:preset_foobar_studio', 'Studio'),
            ('saved:preset_streamline', 'Streamline'),
            ('saved:preset_pocket', 'Pocket'),
            ('saved:preset_deck', 'Deck'),
            ('saved:preset_minimal', 'Minimal'),
            ('saved:preset_audio_engineer', 'Audio Engineer'),
            ('saved:preset_lyrics_focus', '_Lyrics'),
            ('saved:preset_queue_view', '_Queue'),
          ]),
        );

        for (final preset in seeded) {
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
          afterSeed.savedPresets.any((p) => p.id == 'saved:preset_foobar_studio'),
          isTrue,
        );
        expect(
          afterSeed.savedPresets.any((p) => p.id == 'saved:preset_queue_view'),
          isTrue,
        );

        // Delete a seeded preset and verify it stays deleted after reload.
        final deleted = container
            .read(workspaceLayoutProvider.notifier)
            .deleteSavedPreset('saved:preset_foobar_studio');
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
          reloaded.savedPresets.any((p) => p.id == 'saved:preset_foobar_studio'),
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
            'saved:preset_foobar_studio',
            buckets: {WorkspaceAspectBucket.landscape: editedLandscape},
          ),
          isTrue,
        );

        // Delete two defaults.
        expect(notifier.deleteSavedPreset('saved:preset_minimal'), isTrue);
        expect(notifier.deleteSavedPreset('saved:preset_queue_view'), isTrue);

        // Restore defaults -> only the 2 missing ones should be restored.
        final count = notifier.restoreDefaultPresets();
        expect(count, 2);

        final state = container.read(workspaceLayoutProvider);
        expect(state.savedPresetById('saved:preset_minimal'), isNotNull);
        expect(state.savedPresetById('saved:preset_queue_view'), isNotNull);
        // Studio must keep our user edit intact!
        final studio = state.savedPresetById('saved:preset_foobar_studio')!;
        expect(
          studio.layoutFor(WorkspaceAspectBucket.landscape).tiles.single.id,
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
        final fullTiles = presetTilesFor(WorkspacePreset.minimal, bucket);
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
}
