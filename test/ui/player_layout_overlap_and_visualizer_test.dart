import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/workspace/layout_editor_inspector.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
    home: Scaffold(body: SizedBox(width: 320, height: 800, child: child)),
  );
}

void main() {
  group('PlayerLayout schema upgrades & JSON round-trip', () {
    test(
      'WorkspaceTile serializes zIndex, bleed, opacity, radius, normRect, and VisualizerConfig',
      () {
        const tile = WorkspaceTile(
          id: 'vis_bg',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 5,
          colSpan: 12,
          rowSpan: 3,
          zIndex: -2,
          normX: 0.0,
          normY: 0.625,
          normW: 1.0,
          normH: 0.375,
          config: <String, dynamic>{
            'bleed': true,
            'opacity': 0.55,
            'radius': 12.0,
            'shadow': true,
            'style': kVisualizerStyleArea,
            'colorMode': kVisualizerColorModeHeat,
            'barCount': 64,
            'sensitivity': 1.5,
            'smoothing': 0.7,
            'barGap': 2.0,
            'peakHold': true,
            'reflection': false,
          },
        );

        expect(tile.bleed, isTrue);
        expect(tile.tileOpacity, closeTo(0.55, 0.0001));
        expect(tile.tileRadiusOverride, closeTo(12.0, 0.0001));
        expect(tile.elevatedShadow, isTrue);
        expect(tile.visualizerConfig.style, kVisualizerStyleArea);
        expect(tile.visualizerConfig.colorMode, kVisualizerColorModeHeat);
        expect(tile.visualizerConfig.barCount, 64);
        expect(tile.visualizerConfig.sensitivity, closeTo(1.5, 0.0001));
        expect(tile.visualizerConfig.smoothing, closeTo(0.7, 0.0001));
        expect(tile.visualizerConfig.peakHold, isTrue);
        expect(tile.visualizerConfig.reflection, isFalse);

        final json = tile.toJson();
        expect(json['zIndex'], -2);
        expect(json['normY'], 0.625);

        final decoded = WorkspaceTile.fromJson(
          json,
          cols: WorkspaceAspectBucket.landscape.cols,
          rows: WorkspaceAspectBucket.landscape.rows,
        );
        expect(decoded, isNotNull);
        expect(decoded, equals(tile));
        expect(decoded!.zIndex, -2);
        expect(decoded.bleed, isTrue);
        expect(decoded.visualizerConfig, equals(tile.visualizerConfig));
      },
    );

    test(
      'Legacy JSON without zIndex, allowOverlap, gridScale, or spacing decodes backward-compatibly',
      () {
        const legacyTile = WorkspaceTile(
          id: 'art_1',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        );
        final tileJson = legacyTile.toJson();
        expect(tileJson.containsKey('zIndex'), isFalse);
        expect(tileJson.containsKey('normX'), isFalse);

        const legacyLayout = WorkspaceBucketLayout(
          preset: WorkspacePreset.foobarStudio,
          tiles: <WorkspaceTile>[legacyTile],
        );
        final layoutJson = legacyLayout.toJson(WorkspaceAspectBucket.landscape);
        expect(layoutJson.containsKey('allowOverlap'), isFalse);
        expect(layoutJson.containsKey('gridScale'), isFalse);

        final decodedLayout = WorkspaceBucketLayout.fromJsonMap(
          layoutJson,
          bucket: WorkspaceAspectBucket.landscape,
        )!;
        expect(decodedLayout.allowOverlap, isFalse);
        expect(decodedLayout.gridScale, 1);

        const defaultStyle = WorkspaceStyleConfig();
        expect(defaultStyle.toJson().containsKey('canvasPadding'), isFalse);
        expect(defaultStyle.toJson().containsKey('tileGap'), isFalse);
        expect(defaultStyle.toJson().containsKey('tileRadius'), isFalse);

        const customStyle = WorkspaceStyleConfig(
          canvasPadding: 20,
          tileGap: 14,
          tileRadius: 16,
        );
        final roundTripStyle = WorkspaceStyleConfig.fromJson(
          customStyle.toJson(),
        );
        expect(roundTripStyle, equals(customStyle));
        expect(roundTripStyle.canvasPadding, 20);
        expect(roundTripStyle.tileGap, 14);
        expect(roundTripStyle.tileRadius, 16);
      },
    );

    test(
      'Switching gridScale preserves exact normalized tile positions without shifting',
      () {
        const bucket = WorkspaceAspectBucket.landscape;
        const baseTile = WorkspaceTile(
          id: 't1',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        );
        // Place at a 4x fine sub-grid position (3/48 = 0.0625).
        final fineTile = baseTile.withSnappedNormRect(
          x: 3 / 48,
          y: 5 / 32,
          w: 17 / 48,
          h: 11 / 32,
          bucket: bucket,
          gridScale: 4,
        );
        final layout4x = WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[fineTile],
          allowOverlap: true,
          gridScale: 4,
        );
        // Switching back to 1x snap grid must NOT alter the tile's norm coordinates!
        final layout1x = layout4x.withGridScale(1);
        expect(layout1x.gridScale, 1);
        expect(layout1x.tiles.single.normX, closeTo(3 / 48, 0.0001));
        expect(layout1x.tiles.single.normY, closeTo(5 / 32, 0.0001));
        expect(layout1x.tiles.single.normW, closeTo(17 / 48, 0.0001));
        expect(layout1x.tiles.single.normH, closeTo(11 / 32, 0.0001));
      },
    );
  });

  group('Overlap-aware grid helpers & Z-order layering', () {
    const bucket = WorkspaceAspectBucket.landscape; // 12x8
    const tileA = WorkspaceTile(
      id: 'a',
      type: WorkspaceModuleType.artwork,
      col: 0,
      row: 0,
      colSpan: 6,
      rowSpan: 8,
    );
    const tileB = WorkspaceTile(
      id: 'b',
      type: WorkspaceModuleType.transport,
      col: 6,
      row: 0,
      colSpan: 6,
      rowSpan: 8,
    );
    const tiles = <WorkspaceTile>[tileA, tileB];

    test(
      'allowOverlap: true permits overlapping move/resize while allowOverlap: false prevents it',
      () {
        // Move tileB onto (2, 0) overlapping tileA
        final nonOverlapMoved = swapOrMoveTile(
          tiles,
          'b',
          2,
          0,
          bucket,
          allowOverlap: false,
        );
        final movedBNoOverlap = nonOverlapMoved.firstWhere((t) => t.id == 'b');
        final movedANoOverlap = nonOverlapMoved.firstWhere((t) => t.id == 'a');
        expect(movedBNoOverlap.overlaps(movedANoOverlap), isFalse);

        final overlapMoved = swapOrMoveTile(
          tiles,
          'b',
          2,
          0,
          bucket,
          allowOverlap: true,
        );
        final movedBOverlap = overlapMoved.firstWhere((t) => t.id == 'b');
        final movedAOverlap = overlapMoved.firstWhere((t) => t.id == 'a');
        expect(movedBOverlap.col, 2);
        expect(movedAOverlap.col, 0);
        expect(movedBOverlap.overlaps(movedAOverlap), isTrue);

        // Resize tileA to colSpan 10 overlapping tileB
        final nonOverlapResized = snapTileResize(
          tileA,
          tiles,
          targetColSpan: 10,
          targetRowSpan: 8,
          cols: bucket.cols,
          rows: bucket.rows,
          allowOverlap: false,
        );
        expect(nonOverlapResized.colSpan, 6);

        final overlapResized = snapTileResize(
          tileA,
          tiles,
          targetColSpan: 10,
          targetRowSpan: 8,
          cols: bucket.cols,
          rows: bucket.rows,
          allowOverlap: true,
        );
        expect(overlapResized.colSpan, 10);
        expect(overlapResized.overlaps(tileB), isTrue);
      },
    );

    test(
      'addModuleMakingRoom with allowOverlap: true layers new tile on top with zIndex = maxZ + 1 when grid is full',
      () {
        final fullTiles = <WorkspaceTile>[
          tileA.copyWith(zIndex: 0),
          tileB.copyWith(zIndex: 3),
        ];
        final next = addModuleMakingRoom(
          fullTiles,
          WorkspaceModuleType.visualizer,
          bucket,
          allowOverlap: true,
        );
        expect(next, isNotNull);
        expect(next!.length, 3);
        // Existing tiles are NOT split or shrunk when allowOverlap is true!
        expect(next[0].colSpan, 6);
        expect(next[1].colSpan, 6);
        expect(next[2].type, WorkspaceModuleType.visualizer);
        expect(next[2].zIndex, 4);
      },
    );

    test('bringTileToFront, sendTileToBack, and moveTileLayer update zIndex', () {
      final initial = <WorkspaceTile>[
        tileA.copyWith(zIndex: 0),
        tileB.copyWith(zIndex: 2),
        const WorkspaceTile(
          id: 'c',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 2,
          zIndex: -1,
        ),
      ];

      final fronted = bringTileToFront(initial, 'c');
      expect(fronted.firstWhere((t) => t.id == 'c').zIndex, 3);

      final backed = sendTileToBack(fronted, 'b');
      expect(backed.firstWhere((t) => t.id == 'b').zIndex, -1);

      final nudgedUp = moveTileLayer(backed, 'a', 1);
      expect(nudgedUp.firstWhere((t) => t.id == 'a').zIndex, 1);

      final nudgedDown = moveTileLayer(nudgedUp, 'a', -2);
      expect(nudgedDown.firstWhere((t) => t.id == 'a').zIndex, -1);
    });

    test('Redesigned seeded presets include layered overlap, bleed, and per-tile visualizer config', () {
      final presets = defaultSeededPlayerLayoutPresets();
      final byId = <String, SavedPlayerLayoutPreset>{
        for (final p in presets) p.id: p,
      };

      final lumina = byId['saved:preset_immersive']!;
      expect(lumina.name, 'Lumina');
      expect(lumina.style.canvasPadding, 24);
      expect(lumina.style.tileGap, 16);
      expect(lumina.style.tileRadius, 18);
      expect(
        lumina.layoutFor(WorkspaceAspectBucket.landscape).allowOverlap,
        isTrue,
      );

      final wave = byId['saved:preset_minimal']!;
      expect(wave.name, 'Wave');
      final waveLandscape = wave.layoutFor(WorkspaceAspectBucket.landscape);
      expect(waveLandscape.allowOverlap, isTrue);
      final waveVis = waveLandscape.tiles.firstWhere(
        (t) => t.type == WorkspaceModuleType.visualizer,
      );
      expect(waveVis.zIndex, 0);
      expect(waveVis.bleed, isTrue);
      expect(waveVis.visualizerConfig.style, kVisualizerStyleArea);
      expect(waveVis.visualizerConfig.reflection, isFalse);

      final console = byId['saved:preset_audio_engineer']!;
      expect(console.name, 'Console');
      final consoleVis = console
          .layoutFor(WorkspaceAspectBucket.landscape)
          .tiles
          .firstWhere((t) => t.type == WorkspaceModuleType.visualizer);
      expect(consoleVis.visualizerConfig.style, kVisualizerStyleLed);
      expect(consoleVis.visualizerConfig.barCount, 48);
      expect(consoleVis.visualizerConfig.colorMode, kVisualizerColorModeHeat);
      expect(consoleVis.visualizerConfig.peakHold, isTrue);
    });
  });

  group('Inspector live controls', () {
    testWidgets(
      'Per-tile Visualizer & Layer/Framing inspector controls update tile.config and layer callbacks live',
      (tester) async {
        var tile = const WorkspaceTile(
          id: 'vis_1',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 6,
          colSpan: 12,
          rowSpan: 2,
          zIndex: 0,
        );
        var layerCalls = <(bool, bool, int)>[];

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return _wrapWithTheme(
                LayoutTileInspectorContent(
                  bucket: WorkspaceAspectBucket.landscape,
                  currentBucketLayout: WorkspaceBucketLayout(
                    preset: WorkspacePreset.custom,
                    tiles: <WorkspaceTile>[tile],
                    allowOverlap: true,
                  ),
                  tile: tile,
                  savedPresets: const <SavedPlayerLayoutPreset>[],
                  onUpdateGeometry: ({col, row, colSpan, rowSpan}) {},
                  onUpdateLayer: ({
                    toFront = false,
                    toBack = false,
                    delta = 0,
                  }) {
                    layerCalls.add((toFront, toBack, delta));
                    setState(() {
                      if (toFront) {
                        tile = tile.copyWith(zIndex: tile.zIndex + 1);
                      } else if (toBack) {
                        tile = tile.copyWith(zIndex: tile.zIndex - 1);
                      } else {
                        tile = tile.copyWith(zIndex: tile.zIndex + delta);
                      }
                    });
                  },
                  onUpdateConfig: (cfg) {
                    setState(() {
                      tile = tile.copyWith(
                        config: Map<String, dynamic>.unmodifiable(cfg),
                      );
                    });
                  },
                  onDuplicateTile: () {},
                  onDeleteTile: () {},
                ),
              );
            },
          ),
        );

        // Layer buttons
        expect(find.text('z: 0'), findsOneWidget);
        await tester.tap(find.byKey(const Key('tile-layer-up')));
        await tester.pumpAndSettle();
        expect(layerCalls.last, (false, false, 1));
        expect(find.text('z: 1'), findsOneWidget);

        await tester.tap(find.byKey(const Key('tile-layer-back')));
        await tester.pumpAndSettle();
        expect(layerCalls.last, (false, true, 0));

        // Full bleed toggle
        await tester.tap(find.byKey(const Key('tile-bleed-switch')));
        await tester.pumpAndSettle();
        expect(tile.bleed, isTrue);

        // Scroll down to Visualizer section
        await tester.scrollUntilVisible(
          find.byKey(const Key('tile-vis-style-area')),
          200,
          scrollable: find.byType(Scrollable).first,
        );

        // Initially style is 'bars', so bar gap slider is visible
        expect(find.byKey(const Key('tile-vis-gap-slider')), findsOneWidget);

        // Switch style to Area -> config['style'] updates & bar gap slider hides
        await tester.tap(find.byKey(const Key('tile-vis-style-area')));
        await tester.pumpAndSettle();
        expect(tile.config['style'], kVisualizerStyleArea);
        expect(tile.visualizerConfig.style, kVisualizerStyleArea);
        expect(find.byKey(const Key('tile-vis-gap-slider')), findsNothing);

        // Switch color mode to Heat
        await tester.tap(find.byKey(const Key('tile-vis-color-heat')));
        await tester.pumpAndSettle();
        expect(tile.config['colorMode'], kVisualizerColorModeHeat);

        // Toggle Peak Hold and Reflection
        await tester.scrollUntilVisible(
          find.byKey(const Key('tile-vis-reflection-switch')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('tile-vis-peak-hold-switch')));
        await tester.pumpAndSettle();
        expect(tile.visualizerConfig.peakHold, isTrue);

        await tester.tap(find.byKey(const Key('tile-vis-reflection-switch')));
        await tester.pumpAndSettle();
        expect(tile.visualizerConfig.reflection, isFalse);
      },
    );

    testWidgets(
      'LayoutStyleInspectorContent updates allowOverlap, gridScale, and spacing/radius',
      (tester) async {
        var style = const WorkspaceStyleConfig();
        var bucketLayout = const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: <WorkspaceTile>[],
          allowOverlap: false,
          gridScale: 1,
        );

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return _wrapWithTheme(
                LayoutStyleInspectorContent(
                  bucket: WorkspaceAspectBucket.landscape,
                  bucketLayout: bucketLayout,
                  style: style,
                  onUpdateStyle: (next) => setState(() => style = next),
                  onUpdateBucketAspectRatio: (_, _) {},
                  onUpdateAllowOverlap: (allow) => setState(
                    () => bucketLayout = bucketLayout.copyWith(
                      allowOverlap: allow,
                    ),
                  ),
                  onUpdateGridScale: (scale) => setState(
                    () => bucketLayout = bucketLayout.withGridScale(scale),
                  ),
                ),
              );
            },
          ),
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('layout-allow-overlap-switch')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('layout-allow-overlap-switch')));
        await tester.pumpAndSettle();
        expect(bucketLayout.allowOverlap, isTrue);

        await tester.scrollUntilVisible(
          find.byKey(const Key('layout-grid-scale-segmented')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('3×'));
        await tester.pumpAndSettle();
        expect(bucketLayout.gridScale, 3);
      },
    );
  });
}
