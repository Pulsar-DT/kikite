import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  testWidgets(
    'renders all 13 atomic modules + per-tile color overrides with zero overflows',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      const tracks = <Track>[
        Track(
          id: 'trk-1',
          title: 'Midnight Echoes',
          artist: 'Aoi Sato',
          artistId: 'art-1',
          album: 'Neon Drift',
          albumId: 'alb-1',
          duration: 245,
          track: 1,
          year: 2024,
          bitRate: 1055,
          suffix: 'flac',
          size: 33344716,
        ),
        Track(
          id: 'trk-2',
          title: 'Velvet Horizon',
          artist: 'Aoi Sato',
          artistId: 'art-1',
          album: 'Neon Drift',
          albumId: 'alb-1',
          duration: 210,
          track: 2,
          year: 2024,
          bitRate: 1020,
          suffix: 'flac',
          size: 28100000,
        ),
      ];

      // Landscape 12x8 grid containing all 13 new atomic modules + custom per-tile colors.
      const landscapeTiles = <WorkspaceTile>[
        WorkspaceTile(
          id: 'm_spacer',
          type: WorkspaceModuleType.spacer,
          col: 0,
          row: 0,
          colSpan: 12,
          rowSpan: 8,
          zIndex: -1,
          config: <String, dynamic>{
            'spacerStyle': 'glass_card',
            'bgStyle': 'transparent',
            'showBorder': false,
            'borderColor': '#38BDF8',
          },
        ),
        WorkspaceTile(
          id: 'm_info',
          type: WorkspaceModuleType.trackInfo,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 2,
          config: <String, dynamic>{
            'infoAlign': 'left',
            'combineArtistAlbum': true,
            'accentArtist': true,
            'showInlineSpecs': true,
            'showTrailingActions': true,
            'headerSubtitle': 'now_playing',
            'fgColor': '#F8FAFC',
            'accentColor': '#F472B6',
            'iconColor': '#38BDF8',
            'borderColor': '#334155',
          },
        ),
        WorkspaceTile(
          id: 'm_seek',
          type: WorkspaceModuleType.seekbar,
          col: 0,
          row: 2,
          colSpan: 6,
          rowSpan: 1,
          config: <String, dynamic>{
            'seekbarStyle': 'waveform',
            'timestampPosition': 'below',
            'showRemainingTime': true,
            'accentColor': '#2DD4BF',
          },
        ),
        WorkspaceTile(
          id: 'm_btns',
          type: WorkspaceModuleType.playbackButtons,
          col: 0,
          row: 3,
          colSpan: 6,
          rowSpan: 1,
          config: <String, dynamic>{
            'buttonSet': 'full_5',
            'playButtonStyle': 'white_circle',
            'buttonSpacing': 'spread',
            'iconColor': '#E2E8F0',
          },
        ),
        WorkspaceTile(
          id: 'm_vol',
          type: WorkspaceModuleType.volumeSlider,
          col: 0,
          row: 4,
          colSpan: 4,
          rowSpan: 1,
          config: <String, dynamic>{
            'volumeOrientation': 'horizontal',
            'volumeStyle': 'thick_pill',
            'showVolumeIcons': true,
          },
        ),
        WorkspaceTile(
          id: 'm_btn_single',
          type: WorkspaceModuleType.actionButton,
          col: 4,
          row: 4,
          colSpan: 2,
          rowSpan: 1,
          config: <String, dynamic>{
            'actionId': 'favorite',
            'actionButtonStyle': 'pill',
            'buttonLabel': 'Love',
            'accentColor': '#FB7185',
          },
        ),
        WorkspaceTile(
          id: 'm_bar',
          type: WorkspaceModuleType.actionBar,
          col: 0,
          row: 5,
          colSpan: 6,
          rowSpan: 1,
          config: <String, dynamic>{
            'actionItems': <String>['queue', 'lyrics', 'devices', 'cast', 'speed'],
            'actionBarStyle': 'icon_with_label',
            'actionBarAxis': 'horizontal',
          },
        ),
        WorkspaceTile(
          id: 'm_upnext',
          type: WorkspaceModuleType.upNextPreview,
          col: 0,
          row: 6,
          colSpan: 6,
          rowSpan: 1,
        ),
        WorkspaceTile(
          id: 'm_chips',
          type: WorkspaceModuleType.quickChips,
          col: 0,
          row: 7,
          colSpan: 6,
          rowSpan: 1,
        ),
        WorkspaceTile(
          id: 'm_sig',
          type: WorkspaceModuleType.signalPath,
          col: 6,
          row: 0,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'm_rate',
          type: WorkspaceModuleType.rating,
          col: 6,
          row: 2,
          colSpan: 3,
          rowSpan: 1,
        ),
        WorkspaceTile(
          id: 'm_clock',
          type: WorkspaceModuleType.clock,
          col: 9,
          row: 2,
          colSpan: 3,
          rowSpan: 1,
          config: <String, dynamic>{
            'clock24h': true,
            'clockShowDate': true,
          },
        ),
        WorkspaceTile(
          id: 'm_album',
          type: WorkspaceModuleType.albumTracklist,
          col: 6,
          row: 3,
          colSpan: 6,
          rowSpan: 5,
        ),
      ];

      final buckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
        WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: landscapeTiles,
          allowOverlap: true,
        ),
        WorkspaceAspectBucket.portrait: WorkspaceBucketLayout.preset(
          WorkspacePreset.minimal,
          WorkspaceAspectBucket.portrait,
        ),
      };

      const srv = ServerConfig(
        id: 'srv-atomic',
        name: 'Test Server',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'test-key',
        isActive: true,
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          activeServerProvider.overrideWithValue(srv),
        ],
      );
      addTearDown(container.dispose);

      // Seed current track & queue so trackInfo, upNextPreview, signalPath, and
      // albumTracklist all render live track data.
      await tester.runAsync(() async {
        await container
            .read(playbackControllerProvider)
            .playTracks(tracks, startIndex: 0, autoPlay: false);
        container.read(workspaceLayoutProvider);
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      final created = container
          .read(workspaceLayoutProvider.notifier)
          .createLayoutPreset(name: 'Atomic All', buckets: buckets);

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: ModularWorkspaceScreen(
                embeddedInPlayer: true,
                layoutIdOverride: created.id,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Verify key content from atomic modules is rendered.
      expect(find.text('Midnight Echoes'), findsWidgets);
      expect(find.text('NOW PLAYING'), findsOneWidget);
      expect(find.text('UP NEXT'), findsOneWidget);
      expect(find.text('Love'), findsOneWidget);
      expect(find.textContaining('Velvet Horizon'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActionBar supports multiple independent layoutSwitch targets & legacy queue/lyrics normalization',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final switchedTargets = <String>[];

      const actionBarTile = WorkspaceTile(
        id: 'bar_multi_switch',
        type: WorkspaceModuleType.actionBar,
        col: 0,
        row: 0,
        colSpan: 12,
        rowSpan: 2,
        config: <String, dynamic>{
          'actionBarStyle': 'pills',
          'actionItems': <Object>[
            <String, dynamic>{
              'actionId': 'layoutSwitch',
              'targetLayout': 'saved:custom_a',
              'label': 'Deck A',
              'icon': 'layers',
            },
            <String, dynamic>{
              'actionId': 'layoutSwitch',
              'targetLayout': 'saved:custom_b',
              'label': 'Deck B',
              'icon': 'sparkles',
            },
            'queue',
          ],
        },
      );

      // Verify legacy 'queue' normalizes to generic layoutSwitch targeting _Queue.
      final resolved = actionBarTile.resolvedActionItems;
      expect(resolved.length, 3);
      expect(resolved[0].targetLayoutId, 'saved:custom_a');
      expect(resolved[1].targetLayoutId, 'saved:custom_b');
      expect(resolved[2].actionId, 'layoutSwitch');
      expect(resolved[2].targetLayoutId, kQueueSubLayoutId);
      expect(resolved[2].label, 'Queue');

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
      );
      addTearDown(container.dispose);

      await tester.runAsync(() async {
        container.read(workspaceLayoutProvider);
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      final created = container
          .read(workspaceLayoutProvider.notifier)
          .createLayoutPreset(
            name: 'Multi Switch Bar',
            buckets: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
              WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: <WorkspaceTile>[actionBarTile],
              ),
              WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: <WorkspaceTile>[actionBarTile],
              ),
            },
          );

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: ModularWorkspaceScreen(
                embeddedInPlayer: true,
                layoutIdOverride: created.id,
                onSwitchLayout: (targetId, {backSteps = 1}) {
                  switchedTargets.add(targetId);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Deck A'), findsOneWidget);
      expect(find.text('Deck B'), findsOneWidget);
      expect(find.text('Queue'), findsOneWidget);

      await tester.tap(find.text('Deck A'));
      await tester.pump();
      await tester.tap(find.text('Deck B'));
      await tester.pump();
      await tester.tap(find.text('Queue'));
      await tester.pump();

      expect(switchedTargets, <String>[
        'saved:custom_a',
        'saved:custom_b',
        kQueueSubLayoutId,
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Layout editor renders player ambience backdrop for WorkspaceBgMode.theme',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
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

      await tester.runAsync(() async {
        container.read(workspaceLayoutProvider);
        await container
            .read(settingsProvider.notifier)
            .setAmbienceStyle(AmbienceStyle.gradient);
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      final created = container
          .read(workspaceLayoutProvider.notifier)
          .createLayoutPreset(
            name: 'Theme BG Test',
            style: const WorkspaceStyleConfig(bgMode: WorkspaceBgMode.theme),
            buckets: <WorkspaceAspectBucket, WorkspaceBucketLayout>{
              WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: <WorkspaceTile>[
                  WorkspaceTile(
                    id: 'art_1',
                    type: WorkspaceModuleType.artwork,
                    col: 0,
                    row: 0,
                    colSpan: 6,
                    rowSpan: 6,
                  ),
                ],
              ),
              WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: <WorkspaceTile>[
                  WorkspaceTile(
                    id: 'art_2',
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

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: ModularWorkspaceScreen(
                embeddedInPlayer: false,
                editingPresetId: created.id,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      final backdropFinder = find.byType(AmbienceBackdrop);
      expect(backdropFinder, findsOneWidget);
      final backdrop = tester.widget<AmbienceBackdrop>(backdropFinder);
      expect(backdrop.style, AmbienceStyle.gradient);
      expect(tester.takeException(), isNull);
    },
  );
}
