import 'package:drift/native.dart';
import 'package:flutter/services.dart';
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
import 'package:kikite/features/workspace/workspace_tile_clipboard.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-clip',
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

Future<void> _sendCtrlKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

Future<void> _sendCtrlShiftKey(
  WidgetTester tester,
  LogicalKeyboardKey key,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    WorkspaceTileClipboard.instance.clear();
  });

  group('WorkspaceTileClipboard & pasteWorkspaceTileIntoLayout', () {
    test(
      'deep-copies nested config and round-trips tagged JSON through system clipboard fallback',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        String? mockSystemClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<Object?, Object?>;
                mockSystemClipboard = args['text'] as String?;
                return null;
              }
              if (call.method == 'Clipboard.getData') {
                return mockSystemClipboard == null
                    ? null
                    : <String, dynamic>{'text': mockSystemClipboard};
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final nestedItems = <Map<String, dynamic>>[
          <String, dynamic>{'actionId': 'favorite', 'label': 'Like'},
        ];
        final sourceConfig = <String, dynamic>{
          'bgStyle': 'custom',
          'bgColor': '#112233',
          'radius': 14.0,
          'actionItems': nestedItems,
        };
        final sourceTile = WorkspaceTile(
          id: 'bar_1',
          type: WorkspaceModuleType.actionBar,
          col: 2,
          row: 1,
          colSpan: 4,
          rowSpan: 2,
          zIndex: 3,
          normX: 0.16667,
          normY: 0.125,
          normW: 0.33333,
          normH: 0.25,
          config: sourceConfig,
        );

        final entry = WorkspaceTileClipboard.instance.copy(
          sourceTile,
          sourceBucket: WorkspaceAspectBucket.landscape,
          sourcePresetId: 'saved:preset_a',
          sourceGridScale: 2,
        );
        // Pump microtasks so best-effort Clipboard.setData runs.
        await Future<void>.delayed(Duration.zero);

        // Mutating original nested map must NOT mutate clipboard snapshot.
        nestedItems[0]['label'] = 'Mutated';
        final storedItems = entry.tile.config['actionItems'] as List<dynamic>;
        expect((storedItems.first as Map<String, dynamic>)['label'], 'Like');

        // Tagged JSON round-trip.
        final tagged = entry.toTaggedJsonString();
        expect(tagged, contains('"$kWorkspaceTileClipboardTag"'));
        final parsed = WorkspaceTileClipboardEntry.tryFromTaggedJsonString(
          tagged,
        );
        expect(parsed, isNotNull);
        expect(parsed!.sourceBucket, WorkspaceAspectBucket.landscape);
        expect(parsed.sourcePresetId, 'saved:preset_a');
        expect(parsed.sourceGridScale, 2);
        expect(parsed.tile.type, WorkspaceModuleType.actionBar);
        expect(parsed.tile.config['bgColor'], '#112233');
        expect(parsed.tile.normX, closeTo(0.16667, 0.001));

        // Unrelated text returns null cleanly.
        expect(
          WorkspaceTileClipboardEntry.tryFromTaggedJsonString('hello world'),
          isNull,
        );
        expect(
          WorkspaceTileClipboardEntry.tryFromTaggedJsonString('{"other": 1}'),
          isNull,
        );

        // Clear in-app clipboard and verify system clipboard fallback works.
        WorkspaceTileClipboard.instance.clear();
        expect(WorkspaceTileClipboard.instance.hasEntry, isFalse);
        final fallback = await WorkspaceTileClipboard.instance
            .resolveForPaste();
        expect(fallback, isNotNull);
        expect(fallback!.tile.type, WorkspaceModuleType.actionBar);
        expect(fallback.tile.config['bgColor'], '#112233');
        expect(fallback.sourcePresetId, 'saved:preset_a');
      },
    );

    test(
      'cross-layout and cross-bucket paste preserves config, clamps bounds, and generates unique IDs',
      () {
        final entry = WorkspaceTileClipboardEntry(
          tile: const WorkspaceTile(
            id: 'art_orig',
            type: WorkspaceModuleType.artwork,
            col: 8,
            row: 2,
            colSpan: 4,
            rowSpan: 4,
            config: <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#223344',
              'artShape': 'vinyl',
            },
          ),
          sourceBucket: WorkspaceAspectBucket.landscape,
          sourcePresetId: 'saved:preset_a',
        );

        // Paste into portrait (6x10) of a different layout: col=8, colSpan=4 clamps to col=2, colSpan=4.
        final portraitTarget = const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[],
        );
        final pasted = pasteWorkspaceTileIntoLayout(
          entry: entry,
          targetLayout: portraitTarget,
          targetBucket: WorkspaceAspectBucket.portrait,
          targetPresetId: 'saved:preset_b',
        );
        expect(pasted, isNotNull);
        expect(pasted!.tiles.length, 1);
        final tile = pasted.tiles.single;
        expect(tile.id, equals(pasted.pastedTileId));
        expect(tile.id, isNot('art_orig'));
        expect(
          tile.isWithinBounds(
            cols: WorkspaceAspectBucket.portrait.cols,
            rows: WorkspaceAspectBucket.portrait.rows,
          ),
          isTrue,
        );
        expect(tile.col, 2);
        expect(tile.colSpan, 4);
        expect(tile.row, 2);
        expect(tile.rowSpan, 4);
        expect(tile.config['bgColor'], '#223344');
        expect(tile.config['artShape'], 'vinyl');
      },
    );

    test(
      'same-layout overlap paste shifts +1 cell so copy is visible and wraps inside bounds',
      () {
        const orig = WorkspaceTile(
          id: 'tile_a',
          type: WorkspaceModuleType.artwork,
          col: 2,
          row: 1,
          colSpan: 3,
          rowSpan: 3,
          zIndex: 1,
          config: <String, dynamic>{'artShape': 'circle'},
        );
        final entry = WorkspaceTileClipboardEntry(
          tile: orig,
          sourceBucket: WorkspaceAspectBucket.landscape,
          sourcePresetId: 'saved:overlap_test',
        );
        final layout = const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          allowOverlap: true,
          tiles: <WorkspaceTile>[orig],
        );

        final pasted = pasteWorkspaceTileIntoLayout(
          entry: entry,
          targetLayout: layout,
          targetBucket: WorkspaceAspectBucket.landscape,
          targetPresetId: 'saved:overlap_test',
        );
        expect(pasted, isNotNull);
        final copy = pasted!.tiles.firstWhere(
          (t) => t.id == pasted.pastedTileId,
        );
        expect(copy.col, 3);
        expect(copy.row, 2);
        expect(copy.colSpan, 3);
        expect(copy.rowSpan, 3);
        expect(copy.zIndex, 2);
        expect(copy.config['artShape'], 'circle');

        // Pasting into a DIFFERENT preset with allowOverlap preserves exact (2, 1).
        final crossPreset = pasteWorkspaceTileIntoLayout(
          entry: entry,
          targetLayout: layout,
          targetBucket: WorkspaceAspectBucket.landscape,
          targetPresetId: 'saved:other_preset',
        );
        expect(crossPreset, isNotNull);
        final crossCopy = crossPreset!.tiles.firstWhere(
          (t) => t.id == crossPreset.pastedTileId,
        );
        expect(crossCopy.col, 2);
        expect(crossCopy.row, 1);
      },
    );

    test(
      'non-overlap paste finds nearest open slot or splits donor preserving exact config',
      () {
        const copied = WorkspaceTile(
          id: 'src_tile',
          type: WorkspaceModuleType.trackInfo,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 2,
          config: <String, dynamic>{
            'fgColor': '#FFE082',
            'infoAlign': 'center',
          },
        );
        final entry = WorkspaceTileClipboardEntry(
          tile: copied,
          sourceBucket: WorkspaceAspectBucket.landscape,
          sourcePresetId: 'saved:p1',
        );

        // Blocker sits at (0,0,4x2) — nearest open slot of 4x2 should be (0,2) or (4,0) with zero overlap.
        final partialLayout = const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          allowOverlap: false,
          tiles: <WorkspaceTile>[
            WorkspaceTile(
              id: 'blocker',
              type: WorkspaceModuleType.artwork,
              col: 0,
              row: 0,
              colSpan: 4,
              rowSpan: 2,
            ),
          ],
        );
        final placed = pasteWorkspaceTileIntoLayout(
          entry: entry,
          targetLayout: partialLayout,
          targetBucket: WorkspaceAspectBucket.landscape,
          targetPresetId: 'saved:p2',
        );
        expect(placed, isNotNull);
        final newTile = placed!.tiles.firstWhere(
          (t) => t.id == placed.pastedTileId,
        );
        expect(newTile.overlaps(partialLayout.tiles.single), isFalse);
        expect(newTile.colSpan, 4);
        expect(newTile.rowSpan, 2);
        expect(newTile.config['fgColor'], '#FFE082');
        expect(newTile.config['infoAlign'], 'center');

        // Full 12x8 grid with one large splittable tile -> falls back to addModuleMakingRoom preserving config!
        final fullSplittableLayout = const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          allowOverlap: false,
          tiles: <WorkspaceTile>[
            WorkspaceTile(
              id: 'full_art',
              type: WorkspaceModuleType.artwork,
              col: 0,
              row: 0,
              colSpan: 12,
              rowSpan: 8,
            ),
          ],
        );
        final splitPlaced = pasteWorkspaceTileIntoLayout(
          entry: entry,
          targetLayout: fullSplittableLayout,
          targetBucket: WorkspaceAspectBucket.landscape,
          targetPresetId: 'saved:p3',
        );
        expect(splitPlaced, isNotNull);
        expect(splitPlaced!.tiles.length, 2);
        final splitTile = splitPlaced.tiles.firstWhere(
          (t) => t.id == splitPlaced.pastedTileId,
        );
        expect(splitTile.config['fgColor'], '#FFE082');
        expect(splitTile.config['infoAlign'], 'center');
      },
    );
  });

  group('mergePastedStyleConfig', () {
    test(
      'copies type-specific and shared style keys on same type while preserving identity keys',
      () {
        const source = WorkspaceTile(
          id: 'btn_src',
          type: WorkspaceModuleType.actionButton,
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 2,
          config: <String, dynamic>{
            'actionId': 'favorite',
            'buttonLabel': 'Like',
            'bgStyle': 'custom',
            'bgColor': '#221144',
            'fgColor': '#FFFFFF',
            'radius': 16.0,
            'shadow': true,
            'actionButtonStyle': 'pill',
          },
        );
        const target = WorkspaceTile(
          id: 'btn_dst',
          type: WorkspaceModuleType.actionButton,
          col: 2,
          row: 0,
          colSpan: 2,
          rowSpan: 2,
          config: <String, dynamic>{
            'actionId': 'cast',
            'buttonLabel': 'Cast',
            'stackGroup': 'a',
            'bgStyle': 'panel',
            'actionButtonStyle': 'icon_only',
          },
        );

        final merged = mergePastedStyleConfig(target, source);
        // Identity & structural keys preserved from target.
        expect(merged['actionId'], 'cast');
        expect(merged['buttonLabel'], 'Cast');
        expect(merged['stackGroup'], 'a');
        // Style & presentation keys copied from source.
        expect(merged['bgStyle'], 'custom');
        expect(merged['bgColor'], '#221144');
        expect(merged['fgColor'], '#FFFFFF');
        expect(merged['radius'], 16.0);
        expect(merged['shadow'], isTrue);
        expect(merged['actionButtonStyle'], 'pill');
      },
    );

    test(
      'copies only shared visual keys across different tile types without leaking type-specific keys',
      () {
        const source = WorkspaceTile(
          id: 'art_src',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
          config: <String, dynamic>{
            'bgStyle': 'custom',
            'bgColor': '#0F172A',
            'fgColor': '#F8FAFC',
            'accentColor': '#38BDF8',
            'radius': 20.0,
            'opacity': 0.85,
            'artShape': 'vinyl',
          },
        );
        const target = WorkspaceTile(
          id: 'lyr_dst',
          type: WorkspaceModuleType.lyrics,
          col: 4,
          row: 0,
          colSpan: 6,
          rowSpan: 6,
          config: <String, dynamic>{
            'lyricsStyle': 'spotlight',
            'lyricsAlign': 'center',
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        );

        final merged = mergePastedStyleConfig(target, source);
        expect(merged['bgStyle'], 'custom');
        expect(merged['bgColor'], '#0F172A');
        expect(merged['fgColor'], '#F8FAFC');
        expect(merged['accentColor'], '#38BDF8');
        expect(merged['radius'], 20.0);
        expect(merged['opacity'], 0.85);
        // Stale shared key not present on source is reset.
        expect(merged.containsKey('showBorder'), isFalse);
        // Target's type-specific keys preserved; source's artShape not leaked.
        expect(merged['lyricsStyle'], 'spotlight');
        expect(merged['lyricsAlign'], 'center');
        expect(merged.containsKey('artShape'), isFalse);
      },
    );
  });

  group('Layout Editor shortcuts, cross-layout clipboard & Canvas tab UI', () {
    testWidgets(
      'Ctrl+C -> switch preset -> Ctrl+V pastes across layouts, Ctrl+Shift+V pastes style, and Canvas tab replaces Colors',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(workspaceLayoutProvider.notifier);
        final presetA = notifier.createLayoutPreset(
          name: 'Preset Alpha',
          buckets: {
            for (final b in WorkspaceAspectBucket.values)
              b: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: <WorkspaceTile>[
                  WorkspaceTile(
                    id: 'alpha_art',
                    type: WorkspaceModuleType.artwork,
                    col: 1,
                    row: 1,
                    colSpan: 3,
                    rowSpan: 3,
                    config: <String, dynamic>{
                      'bgStyle': 'custom',
                      'bgColor': '#123456',
                      'fgColor': '#FFE082',
                      'radius': 18.0,
                      'artShape': 'vinyl',
                    },
                  ),
                ],
              ),
          },
        );
        final presetB = notifier.createLayoutPreset(
          name: 'Preset Beta',
          buckets: {
            for (final b in WorkspaceAspectBucket.values)
              b: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: <WorkspaceTile>[
                  WorkspaceTile(
                    id: 'beta_info',
                    type: WorkspaceModuleType.trackInfo,
                    col: 5,
                    row: 1,
                    colSpan: 4,
                    rowSpan: 2,
                    config: <String, dynamic>{'infoAlign': 'center'},
                  ),
                ],
              ),
          },
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: ModularWorkspaceScreen(
                  editingPresetId: presetA.id,
                  initialEditMode: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Renamed "Canvas" tab replaces top-level "Colors" tab.
        expect(find.text('Canvas'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(LayoutEditorSidePanel),
            matching: find.text('Colors'),
          ),
          findsNothing,
        );
        await tester.tap(find.text('Canvas'));
        await tester.pumpAndSettle();
        expect(find.text('Canvas & Theme'), findsOneWidget);
        expect(find.text('CANVAS & GRID'), findsOneWidget);

        // 2. Select tile in Preset Alpha and press Ctrl+C.
        await tester.tap(find.byKey(const ValueKey('tile_alpha_art')));
        await tester.pumpAndSettle();
        await _sendCtrlKey(tester, LogicalKeyboardKey.keyC);
        expect(find.text('Copied "Album Artwork"'), findsOneWidget);
        expect(WorkspaceTileClipboard.instance.hasEntry, isTrue);
        expect(
          find.byKey(const Key('editor-toolbar-paste-button')),
          findsOneWidget,
        );

        // 3. Switch to Preset Beta via preset switcher dropdown.
        await tester.tap(find.text('Preset Alpha'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Preset Beta').last);
        await tester.pumpAndSettle();

        // 4. Press Ctrl+V in Preset Beta (with nothing selected!) -> pastes tile cleanly.
        await _sendCtrlKey(tester, LogicalKeyboardKey.keyV);
        expect(find.text('Pasted "Album Artwork"'), findsOneWidget);

        // Save Preset Beta and verify pasted tile persisted with full config and unique ID.
        await _sendCtrlKey(tester, LogicalKeyboardKey.keyS);
        final savedBetaLandscape = container
            .read(workspaceLayoutProvider)
            .savedPresetById(presetB.id)!
            .layoutFor(WorkspaceAspectBucket.landscape);
        expect(savedBetaLandscape.tiles.length, 2);
        final pastedArt = savedBetaLandscape.tiles.firstWhere(
          (t) => t.type == WorkspaceModuleType.artwork,
        );
        expect(pastedArt.id, isNot('alpha_art'));
        expect(pastedArt.config['bgColor'], '#123456');
        expect(pastedArt.config['artShape'], 'vinyl');

        // 5. Select beta_info and press Ctrl+Shift+V (Paste Style).
        await tester.tap(find.byKey(const ValueKey('tile_beta_info')));
        await tester.pumpAndSettle();
        await _sendCtrlShiftKey(tester, LogicalKeyboardKey.keyV);
        expect(find.text('Pasted style onto "Track Info"'), findsOneWidget);

        await _sendCtrlKey(tester, LogicalKeyboardKey.keyS);
        final afterPasteStyle = container
            .read(workspaceLayoutProvider)
            .savedPresetById(presetB.id)!
            .layoutFor(WorkspaceAspectBucket.landscape);
        final styledInfo = afterPasteStyle.tiles.firstWhere(
          (t) => t.id == 'beta_info',
        );
        expect(styledInfo.config['bgStyle'], 'custom');
        expect(styledInfo.config['bgColor'], '#123456');
        expect(styledInfo.config['fgColor'], '#FFE082');
        expect(styledInfo.config['radius'], 18.0);
        // TrackInfo-specific config preserved and Artwork-specific key not leaked.
        expect(styledInfo.config['infoAlign'], 'center');
        expect(styledInfo.config.containsKey('artShape'), isFalse);

        // 6. Switch to Portrait bucket and paste across buckets.
        await tester.tap(find.text('Portrait'));
        await tester.pumpAndSettle();
        await _sendCtrlKey(tester, LogicalKeyboardKey.keyV);
        await _sendCtrlKey(tester, LogicalKeyboardKey.keyS);
        final savedBetaPortrait = container
            .read(workspaceLayoutProvider)
            .savedPresetById(presetB.id)!
            .layoutFor(WorkspaceAspectBucket.portrait);
        expect(savedBetaPortrait.tiles.length, 2);
        final portraitArt = savedBetaPortrait.tiles.firstWhere(
          (t) => t.type == WorkspaceModuleType.artwork,
        );
        expect(
          portraitArt.isWithinBounds(
            cols: WorkspaceAspectBucket.portrait.cols,
            rows: WorkspaceAspectBucket.portrait.rows,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'Ctrl+X cut + Ctrl+Z undo, ]/[ layer reorder, Tab selection cycle, P live preview toggle, and Shortcuts dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
        );
        addTearDown(container.dispose);

        final preset = container
            .read(workspaceLayoutProvider.notifier)
            .createLayoutPreset(
              name: 'Shortcuts Lab',
              buckets: {
                for (final b in WorkspaceAspectBucket.values)
                  b: const WorkspaceBucketLayout(
                    preset: WorkspacePreset.custom,
                    allowOverlap: true,
                    tiles: <WorkspaceTile>[
                      WorkspaceTile(
                        id: 'tile_one',
                        type: WorkspaceModuleType.artwork,
                        col: 0,
                        row: 0,
                        colSpan: 3,
                        rowSpan: 3,
                        zIndex: 1,
                      ),
                      WorkspaceTile(
                        id: 'tile_two',
                        type: WorkspaceModuleType.trackInfo,
                        col: 4,
                        row: 0,
                        colSpan: 4,
                        rowSpan: 2,
                        zIndex: 4,
                      ),
                    ],
                  ),
              },
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: ModularWorkspaceScreen(
                  editingPresetId: preset.id,
                  initialEditMode: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tab / Shift+Tab selection cycling.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('remove_tile_one')), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('remove_tile_two')), findsOneWidget);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('remove_tile_one')), findsOneWidget);

        // 2. Layer ordering: ] (+1), [ (-1), Ctrl+] (front), Ctrl+[ (back).
        await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
        await tester.pumpAndSettle();
        expect(find.text('z: 2'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
        await tester.pumpAndSettle();
        expect(find.text('z: 1'), findsOneWidget);

        await _sendCtrlKey(tester, LogicalKeyboardKey.bracketRight);
        expect(find.text('z: 5'), findsOneWidget);

        await _sendCtrlKey(tester, LogicalKeyboardKey.bracketLeft);
        expect(find.text('z: 3'), findsOneWidget);

        // 3. Ctrl+X cuts tile_one in 1 undoable step; Ctrl+Z restores it.
        await _sendCtrlKey(tester, LogicalKeyboardKey.keyX);
        expect(find.text('Cut "Album Artwork"'), findsOneWidget);
        expect(find.byKey(const ValueKey('tile_tile_one')), findsNothing);
        expect(
          WorkspaceTileClipboard.instance.entry?.tile.id,
          equals('tile_one'),
        );

        await _sendCtrlKey(tester, LogicalKeyboardKey.keyZ);
        expect(find.byKey(const ValueKey('tile_tile_one')), findsOneWidget);

        // 4. KeyP toggles Live Preview on and off.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pumpAndSettle();
        expect(find.text('Exit Preview'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pumpAndSettle();
        expect(find.text('Exit Preview'), findsNothing);

        // 5. Keyboard Shortcuts cheat-sheet dialog opens and closes cleanly.
        await tester.tap(
          find.byKey(const Key('editor-toolbar-shortcuts-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Layout Editor Shortcuts'), findsOneWidget);
        expect(find.text('Ctrl/Cmd + Shift + V'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Layout Editor Shortcuts'), findsNothing);

        // After closing dialog, editor focus is reclaimed so P still toggles preview!
        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pumpAndSettle();
        expect(find.text('Exit Preview'), findsOneWidget);
      },
    );
  });
}
