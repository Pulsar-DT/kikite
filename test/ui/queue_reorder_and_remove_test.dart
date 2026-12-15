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
import 'package:kikite/features/player/shared_queue_list.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

const _tracks = <Track>[
  Track(
    id: 'tr-1',
    title: 'First Light',
    artist: 'Solaris',
    album: 'Daybreak',
    albumId: 'alb-1',
    duration: 185,
    track: 1,
    suffix: 'flac',
  ),
  Track(
    id: 'tr-2',
    title: 'Second Wave',
    artist: 'Solaris',
    album: 'Daybreak',
    albumId: 'alb-1',
    duration: 210,
    track: 2,
    suffix: 'flac',
  ),
  Track(
    id: 'tr-3',
    title: 'Third Horizon',
    artist: 'Solaris',
    album: 'Daybreak',
    albumId: 'alb-1',
    duration: 240,
    track: 3,
    suffix: 'flac',
  ),
];

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Test Server',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<ProviderContainer> _pumpTestWidget(
  WidgetTester tester, {
  required Widget child,
  required AppDatabase db,
  required FakePlayerService fake,
  double width = 360,
  double height = 520,
}) async {
  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      playerServiceProvider.overrideWithValue(fake),
      activeServerProvider.overrideWithValue(_testServer),
    ],
  );
  addTearDown(container.dispose);

  await container.read(playbackControllerProvider).playTracks(_tracks);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
        home: Scaffold(
          body: SizedBox(width: width, height: height, child: child),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  return container;
}

void main() {
  group('_QueueModule', () {
    testWidgets(
      'renders ReorderableListView with drag handles, reorders, removes via 1-tap x, opens context menu, and supports Clear + Undo',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final container = await _pumpTestWidget(
          tester,
          db: db,
          fake: fake,
          width: 340,
          height: 520,
          child: buildWorkspaceQueueModuleForTest(),
        );

        expect(find.byType(QueuePanel), findsOneWidget);
        expect(find.byType(SharedQueueList), findsOneWidget);
        expect(find.byType(ReorderableListView), findsOneWidget);
        expect(find.byType(ReorderableDragStartListener), findsNWidgets(3));
        expect(find.byIcon(LucideIcons.gripVertical), findsNWidgets(3));
        expect(find.byTooltip('Remove from queue'), findsNWidgets(3));
        // Full QueuePanel buttons are exposed inside _QueueModule.
        expect(find.byTooltip('Filter queue'), findsOneWidget);
        expect(find.byTooltip('Downloaded only'), findsOneWidget);
        expect(find.byIcon(LucideIcons.sparkles), findsOneWidget);
        expect(find.byTooltip('Queue actions'), findsOneWidget);

        // Drag first item down past the second item via its drag handle.
        final firstHandle = find.byIcon(LucideIcons.gripVertical).first;
        final thirdHandle = find.byIcon(LucideIcons.gripVertical).last;
        final start = tester.getCenter(firstHandle);
        final end = tester.getCenter(thirdHandle) + const Offset(0, 60);
        final drag = await tester.startGesture(start);
        await tester.pump(const Duration(milliseconds: 50));
        await drag.moveTo(end);
        await tester.pump(const Duration(milliseconds: 100));
        await drag.up();
        await _pumpFrames(tester);

        final reorderedIds = container
            .read(playbackProvider)
            .queue
            .items
            .map((e) => e.track.id)
            .toList();
        expect(reorderedIds, ['tr-2', 'tr-3', 'tr-1']);

        // Secondary tap opens queue item context menu.
        final secondRowCenter = tester.getCenter(find.text('Second Wave'));
        await tester.tapAt(secondRowCenter, buttons: kSecondaryButton);
        await tester.pumpAndSettle();
        expect(find.text('Play now'), findsOneWidget);
        expect(find.text('Remove from queue'), findsOneWidget);

        // Dismiss menu before continuing.
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        // 1-tap × button removes track.
        await tester.tap(find.byTooltip('Remove from queue').first);
        await tester.pumpAndSettle();
        expect(
          container
              .read(playbackProvider)
              .queue
              .items
              .map((e) => e.track.id)
              .toList(),
          ['tr-3', 'tr-1'],
        );

        // Re-seed full queue so currentIndex=0 has up-next tracks, then Clear + Undo
        // via QueuePanel's compact Queue actions menu (width=340 < 420).
        await container.read(playbackControllerProvider).playTracks(_tracks);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Queue actions'));
        await tester.pumpAndSettle();
        expect(find.text('Save queue as playlist'), findsOneWidget);
        expect(find.text('Save queue to server'), findsOneWidget);
        expect(find.text('Get queue from server'), findsOneWidget);
        expect(find.text('Clear up next'), findsOneWidget);

        await tester.tap(find.text('Clear up next'));
        await tester.pumpAndSettle();
        expect(container.read(playbackProvider).queue.items.length, 1);
        expect(find.text('Undo'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(
          container
              .read(playbackProvider)
              .queue
              .items
              .map((e) => e.track.id)
              .toList(),
          ['tr-1', 'tr-2', 'tr-3'],
        );
      },
    );

    testWidgets(
      'wide _QueueModule exposes all direct QueuePanel buttons without overflow',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        await _pumpTestWidget(
          tester,
          db: db,
          fake: fake,
          width: 560,
          height: 520,
          child: buildWorkspaceQueueModuleForTest(),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(QueuePanel), findsOneWidget);
        expect(find.byTooltip('Filter queue'), findsOneWidget);
        expect(find.byTooltip('Downloaded only'), findsOneWidget);
        expect(find.byIcon(LucideIcons.sparkles), findsOneWidget);
        expect(find.byTooltip('Save queue as playlist'), findsOneWidget);
        expect(find.byTooltip('Save queue to server'), findsOneWidget);
        expect(find.byTooltip('Get queue from server'), findsOneWidget);
        expect(find.text('Clear up next'), findsOneWidget);
      },
    );

    testWidgets(
      'compactRows: true at narrow width (210px) shows 1-tap remove and drag handles without overflow',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final container = await _pumpTestWidget(
          tester,
          db: db,
          fake: fake,
          width: 210,
          height: 400,
          child: buildWorkspaceQueueModuleForTest(compactRows: true),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(QueuePanel), findsOneWidget);
        expect(find.byType(SharedQueueList), findsOneWidget);
        expect(find.byType(ReorderableListView), findsOneWidget);
        expect(find.byIcon(LucideIcons.gripVertical), findsNWidgets(3));
        expect(find.byTooltip('Remove from queue'), findsNWidgets(3));
        // At 210px (< 240px), search/download/auto-extend collapse into Queue actions menu.
        expect(find.byTooltip('Queue actions'), findsOneWidget);

        // 1-tap × removes item even in compactRows mode.
        await tester.tap(find.byTooltip('Remove from queue').at(1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          container
              .read(playbackProvider)
              .queue
              .items
              .map((e) => e.track.id)
              .toList(),
          ['tr-1', 'tr-3'],
        );

        // Swipe left (endToStart) dismisses item.
        await tester.drag(
          find.text('Third Horizon'),
          const Offset(-200, 0),
        );
        await tester.pumpAndSettle();
        expect(
          container
              .read(playbackProvider)
              .queue
              .items
              .map((e) => e.track.id)
              .toList(),
          ['tr-1'],
        );
      },
    );
  });

  group('QueuePanel', () {
    testWidgets(
      'supports drag handles, 1-tap x removal, and swipe-to-dismiss without overflow',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        final container = await _pumpTestWidget(
          tester,
          db: db,
          fake: fake,
          width: 340,
          height: 520,
          child: const QueuePanel(),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(QueuePanel), findsOneWidget);
        expect(find.byType(SharedQueueList), findsOneWidget);
        expect(find.byType(ReorderableListView), findsOneWidget);
        expect(find.byType(ReorderableDragStartListener), findsNWidgets(3));
        expect(find.byIcon(LucideIcons.gripVertical), findsNWidgets(3));
        expect(find.byTooltip('Remove from queue'), findsNWidgets(3));
        expect(find.byTooltip('Filter queue'), findsOneWidget);
        expect(find.byTooltip('Downloaded only'), findsOneWidget);
        expect(find.byIcon(LucideIcons.sparkles), findsOneWidget);
        expect(find.byTooltip('Queue actions'), findsAtLeastNWidgets(1));
        expect(find.byType(Dismissible), findsNWidgets(3));

        // 1-tap × removes the middle track.
        await tester.tap(find.byTooltip('Remove from queue').at(1));
        await _pumpFrames(tester);
        expect(
          container
              .read(playbackProvider)
              .queue
              .items
              .map((e) => e.track.id)
              .toList(),
          ['tr-1', 'tr-3'],
        );

        // Swipe-to-dismiss removes the last track.
        await tester.drag(
          find.text('Third Horizon'),
          const Offset(-280, 0),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
        expect(
          container
              .read(playbackProvider)
              .queue
              .items
              .map((e) => e.track.id)
              .toList(),
          ['tr-1'],
        );
      },
    );
  });

  group('ExpandedPlayerScreen _ModularBottomDrawerBar visibility', () {
    testWidgets(
      'hides _ModularBottomDrawerBar when active modular layout has a queue tile, shows it when absent',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(_testServer),
          ],
        );
        addTearDown(container.dispose);

        await container.read(playbackControllerProvider).playTracks(_tracks);

        // 1. Preset with a queue tile in landscape (foobarStudio).
        await container
            .read(settingsProvider.notifier)
            .setExpandedPlayerLayout(WorkspacePreset.foobarStudio.id);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const ExpandedPlayerOverlay(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.textContaining('Up Next'), findsNothing);

        // 2. Switch to custom modular layout with NO queue tile in landscape.
        final wsNotifier = container.read(workspaceLayoutProvider.notifier);
        wsNotifier.selectPreset(
          WorkspaceAspectBucket.landscape,
          WorkspacePreset.foobarStudio,
        );
        final landscapeTiles = container
            .read(workspaceLayoutProvider)
            .layoutFor(WorkspaceAspectBucket.landscape)
            .tiles;
        for (final t in landscapeTiles) {
          if (t.type == WorkspaceModuleType.queue) {
            wsNotifier.removeTile(WorkspaceAspectBucket.landscape, t.id);
          }
        }
        await container
            .read(settingsProvider.notifier)
            .setExpandedPlayerLayout(WorkspacePreset.custom.id);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.textContaining('Up Next'), findsOneWidget);

        // Flush any background retry timers spawned by modular tiles.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      },
    );
  });
}
