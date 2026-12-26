import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

const _server = ServerConfig(
  id: 'srv-1',
  name: 'Test Server',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

const _track1 = Track(
  id: 'tr-1',
  title: 'First Light',
  artist: 'Synth Wave',
  album: 'Horizon',
  duration: 180,
);

const _track2 = Track(
  id: 'tr-2',
  title: 'Midnight Drive',
  artist: 'Synth Wave',
  album: 'Horizon',
  duration: 240,
);

const _otherTrack = Track(
  id: 'tr-99',
  title: 'Other Song',
  artist: 'Other Artist',
  album: 'Other Album',
  duration: 200,
);

Future<({
  ProviderContainer container,
  AppDatabase db,
  FakePlayerService fake,
  PlaybackController ctrl,
})> _seedController(
  WidgetTester tester, {
  Duration position = const Duration(seconds: 45),
  Duration? abLoopStart,
  Duration? abLoopEnd,
  List<Bookmark> bookmarks = const [],
  String layout = 'docked_specs',
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  final fake = FakePlayerService();
  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      playerServiceProvider.overrideWithValue(fake),
      activeServerProvider.overrideWithValue(_server),
      subsonicClientProvider.overrideWithValue(null),
      playerBookmarksProvider.overrideWith((_) async => bookmarks),
    ],
  );
  final ctrl = container.read(playbackControllerProvider);
  await tester.runAsync(() async {
    await ctrl.playTracks(const [_track1, _track2]);
    if (position > Duration.zero) {
      await ctrl.seek(position);
    }
    if (abLoopStart != null) {
      ctrl.setAbLoop(abLoopStart, abLoopEnd);
    }
    await container
        .read(settingsProvider.notifier)
        .setExpandedPlayerLayout(layout);
  });
  return (container: container, db: db, fake: fake, ctrl: ctrl);
}

Future<void> _disposeSeed(
  WidgetTester tester,
  ({
    ProviderContainer container,
    AppDatabase db,
    FakePlayerService fake,
    PlaybackController ctrl,
  }) seed,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  seed.container.dispose();
  await tester.runAsync(seed.fake.dispose);
  await tester.runAsync(seed.db.close);
}

void main() {
  group('#K-17 Expanded Player Artwork Touch Gestures', () {
    testWidgets(
      'horizontal swipe left skips to next track, swipe right goes previous',
      (tester) async {
        final seed = await _seedController(
          tester,
          position: const Duration(seconds: 1),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: seed.container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 300,
                    height: 300,
                    child: ExpandedArtworkGestures(
                      child: Container(color: Colors.blueGrey),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final artwork = find.byKey(const Key('expanded-artwork-gestures'));
        expect(artwork, findsOneWidget);
        expect(seed.container.read(playbackProvider).queue.currentIndex, 0);

        // Swipe left -> next track (index 0 -> 1).
        await tester.fling(artwork, const Offset(-140, 0), 600);
        await tester.pumpAndSettle();
        expect(seed.container.read(playbackProvider).queue.currentIndex, 1);

        // Ensure position is near 0 so previous() steps back to index 0.
        await tester.runAsync(() => seed.ctrl.seek(Duration.zero));
        await tester.pump();

        // Swipe right -> previous track (index 1 -> 0).
        await tester.fling(artwork, const Offset(140, 0), 600);
        await tester.pumpAndSettle();
        expect(seed.container.read(playbackProvider).queue.currentIndex, 0);

        await _disposeSeed(tester, seed);
      },
    );

    testWidgets(
      'double-tap left/right thirds seek -10s/+10s with feedback badge; middle third is no-op',
      (tester) async {
        final seed = await _seedController(
          tester,
          position: const Duration(seconds: 45),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: seed.container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 300,
                    height: 300,
                    child: ExpandedArtworkGestures(
                      child: Container(color: Colors.blueGrey),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final artwork = find.byKey(const Key('expanded-artwork-gestures'));
        final rect = tester.getRect(artwork);

        // Double-tap left third -> -10s (45s -> 35s).
        final leftTap = Offset(rect.left + 40, rect.center.dy);
        await tester.tapAt(leftTap);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(leftTap);
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.byKey(const Key('artwork-seek-feedback-backward')),
          findsOneWidget,
        );
        expect(find.text('-10s'), findsOneWidget);
        expect(seed.fake.position, const Duration(seconds: 35));

        // Feedback auto-dismisses after timeout.
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('artwork-seek-feedback-backward')),
          findsNothing,
        );

        // Double-tap right third -> +10s (35s -> 45s).
        final rightTap = Offset(rect.right - 40, rect.center.dy);
        await tester.tapAt(rightTap);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(rightTap);
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.byKey(const Key('artwork-seek-feedback-forward')),
          findsOneWidget,
        );
        expect(find.text('+10s'), findsOneWidget);
        expect(seed.fake.position, const Duration(seconds: 45));

        await tester.pump(const Duration(milliseconds: 800));
        await tester.pumpAndSettle();

        // Double-tap middle third -> no seek, no feedback badge.
        final centerTap = rect.center;
        await tester.tapAt(centerTap);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(centerTap);
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.byKey(const Key('artwork-seek-feedback-backward')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('artwork-seek-feedback-forward')),
          findsNothing,
        );
        expect(seed.fake.position, const Duration(seconds: 45));

        await _disposeSeed(tester, seed);
      },
    );

    testWidgets(
      'vertical swipe-to-dismiss on parent GestureDetector does not conflict with horizontal swipe-to-skip',
      (tester) async {
        final seed = await _seedController(tester);
        var verticalDragDelta = 0.0;
        var dismissed = false;

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: seed.container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragUpdate: (d) =>
                        verticalDragDelta += d.delta.dy,
                    onVerticalDragEnd: (d) {
                      if (verticalDragDelta > 80 ||
                          (d.primaryVelocity ?? 0) > 400) {
                        dismissed = true;
                      }
                      verticalDragDelta = 0;
                    },
                    child: SizedBox(
                      width: 300,
                      height: 300,
                      child: ExpandedArtworkGestures(
                        child: Container(color: Colors.blueGrey),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final artwork = find.byKey(const Key('expanded-artwork-gestures'));
        expect(artwork, findsOneWidget);

        // Horizontal swipe on artwork skips track without triggering vertical dismiss.
        await tester.fling(artwork, const Offset(-140, 0), 600);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(seed.container.read(playbackProvider).queue.currentIndex, 1);
        expect(dismissed, isFalse);

        // Vertical swipe down on artwork triggers parent dismiss without skipping track.
        await tester.fling(artwork, const Offset(0, 220), 900);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(dismissed, isTrue);
        expect(seed.container.read(playbackProvider).queue.currentIndex, 1);

        await _disposeSeed(tester, seed);
      },
    );
  });

  group('#K-20 Seekbar Hover Scrub Preview, Bookmark Ticks & A-B Loop Brackets', () {
    testWidgets(
      'hovering pointer over PlayerSeekBar shows MM:SS tooltip tracking cursor and hides on exit',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: 40,
                  child: PlayerSeekBar(
                    valueSeconds: 30,
                    durationSeconds: 180,
                    accentColor: Colors.teal,
                    sliderTheme: const SliderThemeData(trackHeight: 4),
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final seekBar = find.byType(PlayerSeekBar);
        final rect = tester.getRect(seekBar);

        expect(find.byKey(const Key('seekbar-hover-tooltip')), findsNothing);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await tester.pump();

        // Hover at 50% of 180s -> 01:30.
        await mouse.moveTo(Offset(rect.left + rect.width * 0.5, rect.center.dy));
        await tester.pump();
        expect(find.byKey(const Key('seekbar-hover-tooltip')), findsOneWidget);
        expect(find.text('01:30'), findsOneWidget);

        // Move to 25% of 180s -> 00:45.
        await mouse.moveTo(
          Offset(rect.left + rect.width * 0.25, rect.center.dy),
        );
        await tester.pump();
        expect(find.text('00:45'), findsOneWidget);

        // Move outside seekbar -> tooltip hides.
        await mouse.moveTo(Offset(rect.left, rect.bottom + 80));
        await tester.pump();
        expect(find.byKey(const Key('seekbar-hover-tooltip')), findsNothing);
      },
    );

    testWidgets(
      'renders bookmark ticks for active track, seeks on tick tap, and renders A-B loop brackets',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seed = await _seedController(
          tester,
          position: const Duration(seconds: 40),
          abLoopStart: const Duration(seconds: 30),
          abLoopEnd: const Duration(seconds: 120),
          bookmarks: const [
            Bookmark(position: 60000, comment: 'Guitar solo', entry: _track1),
            Bookmark(position: 150000, comment: 'Outro', entry: _track1),
            Bookmark(position: 90000, comment: 'Wrong track', entry: _otherTrack),
          ],
          layout: 'docked_specs',
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: seed.container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const ExpandedPlayerOverlay(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // A-B loop range and both brackets are visible.
        expect(find.byKey(const Key('seekbar-ab-loop-range')), findsOneWidget);
        expect(find.byKey(const Key('seekbar-ab-loop-a')), findsOneWidget);
        expect(find.byKey(const Key('seekbar-ab-loop-b')), findsOneWidget);

        // Only bookmarks belonging to _track1 are rendered.
        final tick60 = find.byKey(const Key('seekbar-bookmark-tick-60000'));
        final tick150 = find.byKey(const Key('seekbar-bookmark-tick-150000'));
        final tickOther = find.byKey(const Key('seekbar-bookmark-tick-90000'));
        expect(tick60, findsOneWidget);
        expect(tick150, findsOneWidget);
        expect(tickOther, findsNothing);

        // Tapping a bookmark tick seeks to that bookmark's position.
        await tester.tap(tick60);
        await tester.pumpAndSettle();
        expect(seed.fake.position, const Duration(milliseconds: 60000));

        // Point A only -> only A bracket rendered.
        await tester.runAsync(() async {
          seed.ctrl.setAbLoop(const Duration(seconds: 30), null);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pump();
        expect(find.byKey(const Key('seekbar-ab-loop-a')), findsOneWidget);
        expect(find.byKey(const Key('seekbar-ab-loop-b')), findsNothing);
        expect(find.byKey(const Key('seekbar-ab-loop-range')), findsNothing);

        // Clear A-B loop -> no brackets rendered.
        await tester.runAsync(() async {
          seed.ctrl.clearAbLoop();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pump();
        expect(find.byKey(const Key('seekbar-ab-loop-a')), findsNothing);
        expect(find.byKey(const Key('seekbar-ab-loop-b')), findsNothing);
        expect(find.byKey(const Key('seekbar-ab-loop-range')), findsNothing);

        await _disposeSeed(tester, seed);
      },
    );
  });
}
