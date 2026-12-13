import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/audio/scrobble_tracker.dart';
import 'package:kikite/core/theme/ambience.dart';

import '../helpers/fake_player_service.dart';

Track _track(
  String id, {
  int duration = 200,
  String suffix = 'flac',
  int bitRate = 1024,
}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  duration: duration,
  suffix: suffix,
  bitRate: bitRate,
);

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku Dev',
  baseUrl: 'http://127.0.0.1:4533',
  username: 'alice',
  authMode: AuthMode.apiKey,
  credential: 'secret-key',
);

void main() {
  group('QueueEngine', () {
    test('seeded shuffle keeps current track first and has no duplicates', () {
      final engine1 = QueueEngine(random: Random(42));
      final engine2 = QueueEngine(random: Random(42));
      final tracks = [for (var i = 0; i < 10; i++) _track('t$i')];

      final q1 = engine1.replaceQueue(tracks, startIndex: 3, shuffle: true);
      final q2 = engine2.replaceQueue(tracks, startIndex: 3, shuffle: true);

      expect(q1.currentIndex, 0);
      expect(q1.currentTrack?.id, 't3');
      expect(q1.items.map((e) => e.track.id).toSet().length, 10);
      expect(
        q1.items.map((e) => e.track.id).toList(),
        q2.items.map((e) => e.track.id).toList(),
      );
      expect(
        q1.items.map((e) => e.track.id).toList(),
        isNot(equals(tracks.map((e) => e.id).toList())),
      );
    });

    test('unshuffle restores original order anchored at current track', () {
      final engine = QueueEngine(random: Random(7));
      final tracks = [_track('a'), _track('b'), _track('c'), _track('d')];

      var state = engine.replaceQueue(tracks, startIndex: 2);
      expect(state.currentTrack?.id, 'c');

      final shuffled = engine.toggleShuffle(state);
      expect(shuffled.trackChanged, isFalse);
      expect(shuffled.state.currentIndex, 0);
      expect(shuffled.state.currentTrack?.id, 'c');

      final restored = engine.toggleShuffle(shuffled.state);
      expect(restored.trackChanged, isFalse);
      expect(
        restored.state.items.map((e) => e.track.id).toList(),
        ['a', 'b', 'c', 'd'],
      );
      expect(restored.state.currentIndex, 2);
      expect(restored.state.currentTrack?.id, 'c');
    });

    test('previous restarts track when > 3s elapsed, otherwise goes back', () {
      final engine = QueueEngine();
      final tracks = [_track('a'), _track('b'), _track('c')];
      final state = engine.replaceQueue(tracks, startIndex: 1);

      final seekBack = engine.previous(state, const Duration(seconds: 4));
      expect(seekBack.shouldSeekZero, isTrue);
      expect(seekBack.trackChanged, isFalse);
      expect(seekBack.state.currentIndex, 1);

      final prevTrack = engine.previous(state, const Duration(seconds: 3));
      expect(prevTrack.trackChanged, isTrue);
      expect(prevTrack.shouldSeekZero, isFalse);
      expect(prevTrack.state.currentIndex, 0);

      final firstAtZero = engine.previous(
        prevTrack.state,
        const Duration(seconds: 1),
      );
      expect(firstAtZero.shouldSeekZero, isTrue);
      expect(firstAtZero.state.currentIndex, 0);

      final wrapped = engine.previous(
        prevTrack.state.copyWith(repeatMode: RepeatMode.all),
        const Duration(seconds: 1),
      );
      expect(wrapped.trackChanged, isTrue);
      expect(wrapped.state.currentIndex, 2);
    });

    test('repeat off / all / one progression semantics', () {
      final engine = QueueEngine();
      final tracks = [_track('a'), _track('b')];
      final atLast = engine.replaceQueue(tracks, startIndex: 1);

      final ended = engine.next(atLast, autoAdvance: true);
      expect(ended.ended, isTrue);

      final loopAll = engine.next(
        atLast.copyWith(repeatMode: RepeatMode.all),
        autoAdvance: true,
      );
      expect(loopAll.trackChanged, isTrue);
      expect(loopAll.state.currentIndex, 0);

      final loopOneAuto = engine.next(
        atLast.copyWith(repeatMode: RepeatMode.one),
        autoAdvance: true,
      );
      expect(loopOneAuto.shouldSeekZero, isTrue);
      expect(loopOneAuto.trackChanged, isFalse);
      expect(loopOneAuto.state.currentIndex, 1);

      final loopOneManualSkip = engine.next(
        engine.replaceQueue(tracks, startIndex: 0).copyWith(
          repeatMode: RepeatMode.one,
        ),
        autoAdvance: false,
      );
      expect(loopOneManualSkip.trackChanged, isTrue);
      expect(loopOneManualSkip.state.currentIndex, 1);
    });

    test('non-interrupting queue edits preserve active track', () {
      final engine = QueueEngine();
      var state = engine.replaceQueue(
        [_track('a'), _track('b'), _track('c')],
        startIndex: 1,
      );

      final afterNext = engine.playNext(state, [_track('x')]);
      expect(afterNext.trackChanged, isFalse);
      expect(
        afterNext.state.items.map((e) => e.track.id).toList(),
        ['a', 'b', 'x', 'c'],
      );
      expect(afterNext.state.currentIndex, 1);

      final afterAdd = engine.addToQueue(afterNext.state, [_track('y')]);
      expect(afterAdd.trackChanged, isFalse);
      expect(
        afterAdd.state.items.map((e) => e.track.id).toList(),
        ['a', 'b', 'x', 'c', 'y'],
      );
      expect(afterAdd.state.currentIndex, 1);

      final reordered = engine.reorder(afterAdd.state, 3, 0);
      expect(reordered.trackChanged, isFalse);
      expect(reordered.state.currentTrack?.id, 'b');
      expect(reordered.state.currentIndex, 2);

      final removedBefore = engine.removeAt(reordered.state, 0);
      expect(removedBefore.trackChanged, isFalse);
      expect(removedBefore.state.currentTrack?.id, 'b');
      expect(removedBefore.state.currentIndex, 1);

      final cleared = engine.clearUpNext(removedBefore.state);
      expect(cleared.trackChanged, isFalse);
      expect(cleared.state.items.map((e) => e.track.id).toList(), ['a', 'b']);
      expect(cleared.state.currentIndex, 1);
    });
  });

  group('ScrobbleTracker', () {
    test('submits at min(duration / 2, 240s) and never double-submits', () {
      final tracker = ScrobbleTracker()
        ..startTrack('tr-short', const Duration(seconds: 200));
      expect(
        ScrobbleTracker.thresholdFor(const Duration(seconds: 200)),
        const Duration(seconds: 100),
      );
      expect(
        ScrobbleTracker.thresholdFor(const Duration(seconds: 800)),
        const Duration(seconds: 240),
      );

      final startEvt = tracker.onProgress(
        playing: true,
        position: const Duration(seconds: 1),
        wallDelta: const Duration(seconds: 1),
      );
      expect(startEvt.sendPlayNow, isTrue);
      expect(startEvt.sendSubmission, isFalse);

      var submittedCount = 0;
      for (var s = 2; s <= 105; s++) {
        final evt = tracker.onProgress(
          playing: true,
          position: Duration(seconds: s),
          wallDelta: const Duration(seconds: 1),
        );
        expect(evt.sendPlayNow, isFalse);
        if (evt.sendSubmission) submittedCount += 1;
      }
      expect(submittedCount, 1);
      expect(tracker.submissionSent, isTrue);
    });

    test('seek-forward then skip does NOT falsely scrobble', () {
      final tracker = ScrobbleTracker()
        ..startTrack('tr-1', const Duration(seconds: 200));
      tracker.onProgress(
        playing: true,
        position: const Duration(seconds: 2),
      );
      tracker.onSeek(const Duration(seconds: 195));
      final afterSeek = tracker.onProgress(
        playing: true,
        position: const Duration(seconds: 196),
      );
      expect(afterSeek.sendSubmission, isFalse);
      expect(tracker.accumulatedPlayTime, const Duration(seconds: 3));
    });
  });

  group('Quality chip & stream URI', () {
    test('formatQualityChip derives labels from single pure function', () {
      expect(
        formatQualityChip(
          source: PlaybackSource.download,
          effectiveFormat: 'mp3',
          effectiveBitrate: 320,
        ),
        'DOWNLOADED',
      );
      expect(
        formatQualityChip(
          source: PlaybackSource.stream,
          effectiveFormat: 'raw',
          effectiveBitrate: 0,
        ),
        'MAX',
      );
      expect(
        formatQualityChip(
          source: PlaybackSource.stream,
          effectiveFormat: 'flac',
          effectiveBitrate: 950,
        ),
        'MAX',
      );
      expect(
        formatQualityChip(
          source: PlaybackSource.stream,
          effectiveFormat: 'mp3',
          effectiveBitrate: 320,
        ),
        '320 MP3',
      );
      expect(
        formatQualityChip(
          source: PlaybackSource.stream,
          effectiveFormat: 'opus',
          effectiveBitrate: 192,
        ),
        '192 OPUS',
      );
      expect(
        formatQualityChip(
          source: PlaybackSource.stream,
          effectiveFormat: 'opus',
          effectiveBitrate: 0,
        ),
        'OPUS',
      );
    });

    test('buildStreamUri sets raw or capped transcode query params', () {
      final rawUri = buildStreamUri(_testServer, 'tr-1', saltOverride: 'abc');
      expect(rawUri?.path, '/rest/stream.view');
      expect(rawUri?.queryParameters['id'], 'tr-1');
      expect(rawUri?.queryParameters.containsKey('maxBitRate'), isFalse);

      final mp3Uri = buildStreamUri(
        _testServer,
        'tr-1',
        maxBitRate: 320,
        format: 'mp3',
        saltOverride: 'abc',
      );
      expect(mp3Uri?.queryParameters['maxBitRate'], '320');
      expect(mp3Uri?.queryParameters['format'], 'mp3');
    });

    test('Track.fromJson parses optional ReplayGain metadata', () {
      final track = Track.fromJson({
        'id': 'tr-rg',
        'title': 'Normalized',
        'replayGain': {
          'trackGain': -6.4,
          'albumGain': -5.8,
          'trackPeak': 0.98,
        },
      });
      expect(track.replayGain.trackGain, -6.4);
      expect(track.replayGain.albumGain, -5.8);
      expect(track.replayGain.trackPeak, 0.98);
    });
  });

  group('PlaybackController non-interrupting ops & 3-retry policy', () {
    test('queue mutations never re-open active stream', () async {
      final fake = FakePlayerService();
      var preset = AudioQualityPreset.max;
      final ctrl = PlaybackController(
        player: fake,
        queueEngine: QueueEngine(random: Random(11)),
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => preset,
        getReplayGainMode: () => ReplayGainMode.auto,
        getGaplessEnabled: () => true,
        retryBackoffs: const [
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
        ],
      );

      await ctrl.playTracks([_track('a'), _track('b'), _track('c')]);
      expect(fake.openPlaylistCount, 1);
      expect(ctrl.state.qualityChipLabel, 'MAX');

      await ctrl.addToQueue([_track('d')]);
      await ctrl.playNext([_track('x')]);
      await ctrl.reorderQueue(3, 1);
      await ctrl.removeQueueItem(4);
      await ctrl.toggleShuffle();
      await ctrl.toggleShuffle();
      preset = AudioQualityPreset.mp3_320;
      await ctrl.applyPlaybackPreferences(qualityChanged: true);
      await ctrl.clearUpNext();

      expect(fake.openPlaylistCount, 1);
      expect(ctrl.state.currentTrack?.id, 'a');
      expect(ctrl.state.playing, isTrue);

      await ctrl.dispose();
      await fake.dispose();
    });

    test('retries 3 times on playback failure before showing error and skipping',
        () async {
      final fake = FakePlayerService()..failOpenRemaining = 4;
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        retryBackoffs: const [
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
        ],
      );

      await ctrl.playTracks([_track('bad'), _track('good')]);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(fake.openPlaylistCount, 4);
      expect(ctrl.state.lastError, contains('after 3 retries'));
      expect(ctrl.state.currentTrack?.id, 'good');
      expect(ctrl.state.playing, isTrue);

      await ctrl.dispose();
      await fake.dispose();
    });

    test('recovers cleanly when retry succeeds on attempt 2', () async {
      final fake = FakePlayerService()..failOpenRemaining = 2;
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        retryBackoffs: const [
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
        ],
      );

      await ctrl.playTracks([_track('flaky'), _track('next')]);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(ctrl.state.currentTrack?.id, 'flaky');
      expect(ctrl.state.playing, isTrue);
      expect(ctrl.state.lastError, isNull);
      expect(ctrl.state.qualityChipLabel, '192 OPUS');

      await ctrl.dispose();
      await fake.dispose();
    });

    test('AmbienceExtractor box blur softens hard edges across 32x32 grid', () {
      final hardSplit = Uint8List(32 * 32 * 4);
      for (var y = 0; y < 32; y++) {
        for (var x = 0; x < 32; x++) {
          final i = (y * 32 + x) * 4;
          hardSplit[i] = x < 16 ? 240 : 20;
          hardSplit[i + 1] = 40;
          hardSplit[i + 2] = x < 16 ? 40 : 240;
          hardSplit[i + 3] = 255;
        }
      }
      final blurred = AmbienceExtractor.buildBlurredBackdropBytes(
        hardSplit,
        32,
        32,
      );
      expect(blurred.length, hardSplit.length);
      final leftSeamR = blurred[(16 * 32 + 15) * 4];
      final rightSeamR = blurred[(16 * 32 + 16) * 4];
      expect((leftSeamR - rightSeamR).abs(), lessThan(40));
    });

    test(
      'AmbienceExtractor.extractPaletteFromRgba extracts vivid cover hues instead of dark browns',
      () {
        final pixels = Uint8List(32 * 32 * 4);
        for (var y = 0; y < 32; y++) {
          for (var x = 0; x < 32; x++) {
            final i = (y * 32 + x) * 4;
            if (x < 10) {
              pixels[i] = 225;
              pixels[i + 1] = 28;
              pixels[i + 2] = 36;
            } else if (x >= 10 && x < 16) {
              pixels[i] = 25;
              pixels[i + 1] = 175;
              pixels[i + 2] = 95;
            } else {
              pixels[i] = 24;
              pixels[i + 1] = 20;
              pixels[i + 2] = 18;
            }
            pixels[i + 3] = 255;
          }
        }
        final palette = AmbienceExtractor.extractPaletteFromRgba(pixels);
        expect(palette.primary, isNot(equals(palette.secondary)));
        final hslPrimary = HSLColor.fromColor(palette.primary);
        final hslSecondary = HSLColor.fromColor(palette.secondary);
        expect(hslPrimary.saturation, greaterThan(0.25));
        expect(hslSecondary.saturation, greaterThan(0.2));
      },
    );

    test('AudioQualityPreset omits AAC and migrates legacy aac_256 to mp3_320', () {
      expect(
        AudioQualityPreset.values.where((p) => p.format == 'aac'),
        isEmpty,
      );
      expect(
        AudioQualityPreset.fromId('aac_256'),
        AudioQualityPreset.mp3_320,
      );
    });
  });
}
