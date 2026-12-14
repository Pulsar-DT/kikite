import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

const _trackUnstarred = Track(
  id: 'tr-1',
  title: 'Static Bloom',
  artist: 'Cassette Summer',
  album: 'Night Roads',
  albumId: 'alb-1',
  duration: 191,
  track: 1,
  suffix: 'flac',
);

const _trackStarred = Track(
  id: 'tr-2',
  title: 'Neon Highway',
  artist: 'Cassette Summer',
  album: 'Night Roads',
  albumId: 'alb-1',
  duration: 215,
  track: 2,
  suffix: 'flac',
  starred: '2026-01-01T00:00:00Z',
);

class _FakeStarClient extends SubsonicClient {
  _FakeStarClient() : super(_testServer);

  final List<String> starredIds = [];
  final List<String> unstarredIds = [];
  bool failNext = false;

  @override
  Future<void> star({String? id, String? albumId, String? artistId}) async {
    if (failNext) {
      failNext = false;
      throw Exception('Network error');
    }
    if (id != null) starredIds.add(id);
  }

  @override
  Future<void> unstar({String? id, String? albumId, String? artistId}) async {
    if (failNext) {
      failNext = false;
      throw Exception('Network error');
    }
    if (id != null) unstarredIds.add(id);
  }
}

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

void main() {
  testWidgets(
    'MiniPlayerBar and ExpandedPlayerOverlay toggle filled/unfilled heart and sync PlaybackController',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);
      final fakeClient = _FakeStarClient();
      addTearDown(fakeClient.close);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWithValue(_testServer),
            subsonicClientProvider.overrideWithValue(fakeClient),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const Scaffold(
                  body: Column(
                    children: [
                      Expanded(child: ExpandedPlayerOverlay()),
                      MiniPlayerBar(),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();

      final ctrl = container.read(playbackControllerProvider);
      await ctrl.playTracks(const [_trackUnstarred, _trackStarred]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Both MiniPlayerBar and ExpandedPlayerOverlay start with unfilled heart.
      expect(
        find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.byIcon(Icons.favorite_border_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.byIcon(Icons.favorite_rounded),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byIcon(Icons.favorite_border_rounded),
        ),
        findsOneWidget,
      );
      expect(ctrl.state.currentTrack?.starred, isEmpty);
      expect(fakePlayer.currentTrackStarred, isFalse);

      // Tap heart in MiniPlayerBar -> both surfaces flip to filled heart immediately.
      await tester.tap(
        find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.byIcon(Icons.favorite_border_rounded),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakeClient.starredIds, ['tr-1']);
      expect(ctrl.state.currentTrack?.starred, isNotEmpty);
      expect(fakePlayer.currentTrackStarred, isTrue);
      expect(
        find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.byIcon(Icons.favorite_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byIcon(Icons.favorite_rounded),
        ),
        findsOneWidget,
      );

      // Tap heart in ExpandedPlayerOverlay -> both surfaces flip back to unfilled.
      await tester.tap(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byIcon(Icons.favorite_rounded),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakeClient.unstarredIds, ['tr-1']);
      expect(ctrl.state.currentTrack?.starred, isEmpty);
      expect(fakePlayer.currentTrackStarred, isFalse);
      expect(
        find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.byIcon(Icons.favorite_border_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byIcon(Icons.favorite_border_rounded),
        ),
        findsOneWidget,
      );
    },
  );

  test(
    'PlaybackController syncs setCurrentTrackStarred and setShuffleModeEnabled to PlayerService',
    () async {
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks(const [_trackUnstarred, _trackStarred]);
      expect(fake.currentTrackStarred, isFalse);
      expect(fake.shuffleModeEnabled, isFalse);

      // updateTrackStarred on current track notifies player service.
      ctrl.updateTrackStarred('tr-1', true);
      expect(ctrl.state.currentTrack?.starred, isNotEmpty);
      expect(fake.currentTrackStarred, isTrue);

      ctrl.updateTrackStarred('tr-1', false);
      expect(ctrl.state.currentTrack?.starred, isEmpty);
      expect(fake.currentTrackStarred, isFalse);

      // Advancing to a starred track syncs setCurrentTrackStarred(true).
      await ctrl.next();
      expect(ctrl.state.currentTrack?.id, 'tr-2');
      expect(fake.currentTrackStarred, isTrue);

      // toggleShuffle syncs setShuffleModeEnabled.
      await ctrl.toggleShuffle();
      expect(ctrl.state.queue.shuffled, isTrue);
      expect(fake.shuffleModeEnabled, isTrue);

      await ctrl.toggleShuffle();
      expect(ctrl.state.queue.shuffled, isFalse);
      expect(fake.shuffleModeEnabled, isFalse);
    },
  );

  test('ic_media_favorite_border.xml exists and is valid Android vector XML', () {
    final file = File(
      'android/app/src/main/res/drawable/ic_media_favorite_border.xml',
    );
    expect(file.existsSync(), isTrue);
    final raw = file.readAsStringSync().trim();
    expect(raw.startsWith('<vector '), isTrue);
    expect(raw.endsWith('</vector>'), isTrue);
    expect(
      raw,
      contains('xmlns:android="http://schemas.android.com/apk/res/android"'),
    );
    expect(raw, contains('android:width="24dp"'));
    expect(raw, contains('android:height="24dp"'));
    expect(raw, contains('android:viewportWidth="24"'));
    expect(raw, contains('android:viewportHeight="24"'));
    expect(raw, contains('<path'));
    expect(raw, contains('android:fillColor="#FFFFFFFF"'));
    expect(raw, contains('android:pathData="'));
  });
}
