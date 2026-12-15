import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/audio/scrobble_tracker.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/cast/cast_controller.dart';
import 'package:kikite/core/theme/ambience.dart';

import '../helpers/fake_player_service.dart';

Track _track(
  String id, {
  int duration = 200,
  String suffix = 'flac',
  int bitRate = 1024,
  String albumId = '',
}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  albumId: albumId,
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

class _FakeCastBridge implements CastBridge {
  final StreamController<List<CastDeviceInfo>> devicesCtrl =
      StreamController<List<CastDeviceInfo>>.broadcast();
  final StreamController<CastSessionSnapshot> sessionCtrl =
      StreamController<CastSessionSnapshot>.broadcast();
  final StreamController<CastMediaStatusSnapshot?> mediaCtrl =
      StreamController<CastMediaStatusSnapshot?>.broadcast();
  final StreamController<Duration> positionCtrl =
      StreamController<Duration>.broadcast();

  final List<String> ops = [];
  int loadedStartIndex = 0;

  @override
  bool get isSupported => true;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => devicesCtrl.stream;

  @override
  Stream<CastSessionSnapshot> get sessionStream => sessionCtrl.stream;

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream => mediaCtrl.stream;

  @override
  Stream<Duration> get positionStream => positionCtrl.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> connect(CastDeviceInfo device) async {
    ops.add('connect:${device.id}');
    sessionCtrl.add(
      CastSessionSnapshot(
        phase: CastConnectionPhase.connected,
        device: device,
      ),
    );
    return true;
  }

  @override
  Future<void> disconnect({bool stopCasting = true}) async {
    ops.add('disconnect:$stopCasting');
    sessionCtrl.add(
      const CastSessionSnapshot(phase: CastConnectionPhase.disconnected),
    );
  }

  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    loadedStartIndex = startIndex;
    ops.add('loadQueue:${items.length}:$startIndex');
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.playing,
        activeTrackIndex: startIndex,
      ),
    );
  }

  @override
  Future<void> play() async {
    ops.add('play');
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.playing,
        activeTrackIndex: loadedStartIndex,
      ),
    );
  }

  @override
  Future<void> pause() async {
    ops.add('pause');
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.paused,
        activeTrackIndex: loadedStartIndex,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    ops.add('seek:${position.inSeconds}');
    positionCtrl.add(position);
  }

  @override
  Future<void> next() async {
    ops.add('next');
  }

  @override
  Future<void> previous() async {
    ops.add('previous');
  }

  @override
  Future<void> jumpToItemAt(int index) async {
    loadedStartIndex = index;
    ops.add('jump:$index');
  }

  @override
  Future<void> setVolume(double volume01) async {
    ops.add('volume:$volume01');
  }

  @override
  Future<void> dispose() async {
    await devicesCtrl.close();
    await sessionCtrl.close();
    await mediaCtrl.close();
    await positionCtrl.close();
  }
}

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

  group('computeReplayGainScale', () {
    test('returns 1.0 when mode is off or metadata is missing', () {
      const info = ReplayGainInfo(
        trackGain: -6.0,
        albumGain: -8.0,
        trackPeak: 0.95,
      );
      expect(computeReplayGainScale(info, ReplayGainMode.off), 1.0);
      expect(computeReplayGainScale(null, ReplayGainMode.auto), 1.0);
      expect(
        computeReplayGainScale(const ReplayGainInfo(), ReplayGainMode.auto),
        1.0,
      );
    });

    test('computes linear scale from trackGain and falls back to albumGain', () {
      const trackInfo = ReplayGainInfo(trackGain: -6.0, albumGain: -12.0);
      expect(
        computeReplayGainScale(trackInfo, ReplayGainMode.auto),
        closeTo(0.5012, 0.001),
      );

      const albumOnly = ReplayGainInfo(albumGain: -6.0);
      expect(
        computeReplayGainScale(albumOnly, ReplayGainMode.auto),
        closeTo(0.5012, 0.001),
      );
    });

    test('prefers albumGain when preferAlbum is true and falls back to trackGain', () {
      const both = ReplayGainInfo(trackGain: -6.0, albumGain: -12.0);
      expect(
        computeReplayGainScale(both, ReplayGainMode.auto, preferAlbum: true),
        closeTo(0.2512, 0.001),
      );

      const trackOnly = ReplayGainInfo(trackGain: -6.0);
      expect(
        computeReplayGainScale(
          trackOnly,
          ReplayGainMode.auto,
          preferAlbum: true,
        ),
        closeTo(0.5012, 0.001),
      );
    });

    test('clamps against peak to avoid clipping and bounds to [0.0, 1.0]', () {
      const highPeak = ReplayGainInfo(trackGain: -1.0, trackPeak: 1.25);
      // 10^(-1/20) ~= 0.8913, but 1.0 / 1.25 = 0.8 prevents clipping.
      expect(
        computeReplayGainScale(highPeak, ReplayGainMode.auto),
        closeTo(0.8, 0.0001),
      );

      const positiveGain = ReplayGainInfo(trackGain: 6.0);
      expect(computeReplayGainScale(positiveGain, ReplayGainMode.auto), 1.0);

      const albumPeakClamp = ReplayGainInfo(albumGain: 0.0, albumPeak: 2.0);
      expect(
        computeReplayGainScale(
          albumPeakClamp,
          ReplayGainMode.auto,
          preferAlbum: true,
        ),
        closeTo(0.5, 0.0001),
      );
    });

    test('supports all 4 ReplayGainMode values (off, track, album, auto)', () {
      expect(ReplayGainMode.fromId('off'), ReplayGainMode.off);
      expect(ReplayGainMode.fromId('track'), ReplayGainMode.track);
      expect(ReplayGainMode.fromId('album'), ReplayGainMode.album);
      expect(ReplayGainMode.fromId('auto'), ReplayGainMode.auto);
      expect(ReplayGainMode.fromId('unknown'), ReplayGainMode.auto);

      const both = ReplayGainInfo(trackGain: -6.0, albumGain: -12.0);
      expect(computeReplayGainScale(both, ReplayGainMode.off), 1.0);
      expect(
        computeReplayGainScale(both, ReplayGainMode.track, preferAlbum: true),
        closeTo(0.5012, 0.001),
      );
      expect(
        computeReplayGainScale(both, ReplayGainMode.album, preferAlbum: false),
        closeTo(0.2512, 0.001),
      );
      expect(
        computeReplayGainScale(both, ReplayGainMode.auto, preferAlbum: false),
        closeTo(0.5012, 0.001),
      );
      expect(
        computeReplayGainScale(both, ReplayGainMode.auto, preferAlbum: true),
        closeTo(0.2512, 0.001),
      );

      // Fallbacks when explicit mode lacks its preferred tag
      const albumOnly = ReplayGainInfo(albumGain: -6.0);
      expect(
        computeReplayGainScale(albumOnly, ReplayGainMode.track),
        closeTo(0.5012, 0.001),
      );
      const trackOnly = ReplayGainInfo(trackGain: -6.0);
      expect(
        computeReplayGainScale(trackOnly, ReplayGainMode.album),
        closeTo(0.5012, 0.001),
      );
    });

    test('applies positive/negative preAmpDb, peak guard, and desktop maxScale boost', () {
      const info = ReplayGainInfo(trackGain: -6.0);
      // -6 dB + 6 dB pre-amp = 0 dB -> 1.0
      expect(
        computeReplayGainScale(info, ReplayGainMode.track, preAmpDb: 6.0),
        closeTo(1.0, 0.0001),
      );
      // -6 dB - 6 dB pre-amp = -12 dB -> ~0.2512
      expect(
        computeReplayGainScale(info, ReplayGainMode.track, preAmpDb: -6.0),
        closeTo(0.2512, 0.001),
      );

      // Desktop boost with maxScale: 2.0
      const quiet = ReplayGainInfo(trackGain: 3.0);
      // +3 dB + 3 dB = +6 dB -> ~1.9953 (under maxScale 2.0)
      expect(
        computeReplayGainScale(
          quiet,
          ReplayGainMode.track,
          preAmpDb: 3.0,
          maxScale: 2.0,
        ),
        closeTo(1.9953, 0.001),
      );
      // +3 dB + 6 dB = +9 dB -> ~2.818, clamped to maxScale 2.0
      expect(
        computeReplayGainScale(
          quiet,
          ReplayGainMode.track,
          preAmpDb: 6.0,
          maxScale: 2.0,
        ),
        2.0,
      );

      // Anti-clipping peak guard still wins over positive boost
      const quietWithPeak = ReplayGainInfo(trackGain: 6.0, trackPeak: 0.8);
      // 10^(6/20) ~= 1.995, but 1.0 / 0.8 = 1.25 prevents clipping
      expect(
        computeReplayGainScale(
          quietWithPeak,
          ReplayGainMode.track,
          maxScale: 2.0,
        ),
        closeTo(1.25, 0.0001),
      );
    });

    test('PlaybackController auto-selects preferAlbum for sequential album playback only', () async {
      final fake = FakePlayerService();
      var rgMode = ReplayGainMode.auto;
      var preAmpDb = 1.5;
      final ctrl = PlaybackController(
        player: fake,
        queueEngine: QueueEngine(random: Random(5)),
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => rgMode,
        getReplayGainPreAmpDb: () => preAmpDb,
        getGaplessEnabled: () => true,
      );

      // Sequential album queue -> preferAlbum == true
      await ctrl.playTracks([
        _track('a1', albumId: 'alb-1'),
        _track('a2', albumId: 'alb-1'),
        _track('a3', albumId: 'alb-1'),
      ]);
      expect(fake.replayGainMode, ReplayGainMode.auto);
      expect(fake.replayGainPreAmpDb, 1.5);
      expect(fake.preferAlbumReplayGain, isTrue);

      // Shuffling disables album ReplayGain preference
      await ctrl.toggleShuffle();
      expect(fake.preferAlbumReplayGain, isFalse);

      // Unshuffling restores album ReplayGain preference
      await ctrl.toggleShuffle();
      expect(fake.preferAlbumReplayGain, isTrue);

      // Mixed-album queue -> preferAlbum == false
      await ctrl.playTracks([
        _track('m1', albumId: 'alb-1'),
        _track('m2', albumId: 'alb-2'),
        _track('m3', albumId: 'alb-3'),
      ]);
      expect(fake.preferAlbumReplayGain, isFalse);

      // Transitioning from single track into sequential album segment
      await ctrl.playTracks([
        _track('x1', albumId: 'alb-solo'),
        _track('y1', albumId: 'alb-pair'),
        _track('y2', albumId: 'alb-pair'),
      ]);
      expect(fake.preferAlbumReplayGain, isFalse);
      await ctrl.next();
      expect(fake.preferAlbumReplayGain, isTrue);

      // Updating pre-amp and mode propagates via applyPlaybackPreferences
      rgMode = ReplayGainMode.album;
      preAmpDb = -2.5;
      await ctrl.applyPlaybackPreferences();
      expect(fake.replayGainMode, ReplayGainMode.album);
      expect(fake.replayGainPreAmpDb, -2.5);

      await ctrl.dispose();
      await fake.dispose();
    });
  });

  group('Sleep timer with Chromecast', () {
    test('timed sleep timer pauses active Cast playback', () async {
      final fakePlayer = FakePlayerService();
      final bridge = _FakeCastBridge();
      final cast = CastController(bridge: bridge);
      final ctrl = PlaybackController(
        player: fakePlayer,
        castController: cast,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );

      await ctrl.playTracks([_track('a'), _track('b')]);
      final connected = await ctrl.connectCastDevice(
        const CastDeviceInfo(id: 'cast-1', name: 'Living Room'),
      );
      expect(connected, isTrue);
      expect(cast.state.isConnected, isTrue);
      expect(ctrl.state.playing, isTrue);

      ctrl.setSleepTimer(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 1200));

      expect(bridge.ops, contains('pause'));
      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);
      expect(ctrl.state.sleepRemaining, isNull);

      await ctrl.dispose();
      await cast.dispose();
      await fakePlayer.dispose();
    });

    test('end-of-track sleep timer pauses active Cast playback on track switch', () async {
      final fakePlayer = FakePlayerService();
      final bridge = _FakeCastBridge();
      final cast = CastController(bridge: bridge);
      final ctrl = PlaybackController(
        player: fakePlayer,
        castController: cast,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );

      await ctrl.playTracks([_track('a'), _track('b')]);
      final connected = await ctrl.connectCastDevice(
        const CastDeviceInfo(id: 'cast-1', name: 'Living Room'),
      );
      expect(connected, isTrue);

      ctrl.setSleepEndOfTrack();
      bridge.mediaCtrl.add(
        const CastMediaStatusSnapshot(
          playerState: CastMediaPlayerPhase.playing,
          activeTrackIndex: 1,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(bridge.ops, contains('pause'));
      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);

      await ctrl.dispose();
      await cast.dispose();
      await fakePlayer.dispose();
    });
  });

  group('Transcode seek reanchoring & shuffle offset preservation', () {
    test('seek on live transcoded stream always reanchors via timeOffset even when isStreamSeekable is true', () async {
      final fake = FakePlayerService()..simulateSeekable = true;
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getTranscodeOffsetEnabled: () => true,
      );

      await ctrl.playTracks([_track('t1'), _track('t2')]);
      expect(fake.openPlaylistCount, 1);
      expect(fake.isStreamSeekable, isTrue);

      await ctrl.seek(const Duration(seconds: 65));

      expect(fake.openPlaylistCount, 2);
      expect(fake.seekCount, 0);
      expect(fake.sources[0].startOffset, const Duration(seconds: 65));
      expect(
        Uri.parse(fake.sources[0].uri).queryParameters['timeOffset'],
        '65',
      );
      expect(ctrl.state.position, const Duration(seconds: 65));

      await ctrl.dispose();
      await fake.dispose();
    });

    test('seek on downloaded local file uses direct seek instead of transcode reanchor', () async {
      final fake = FakePlayerService()..simulateSeekable = true;
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getTranscodeOffsetEnabled: () => true,
        getLocalAudioPath: (id) => id == 'dl1' ? '/tmp/dl1.flac' : null,
      );

      await ctrl.playTracks([_track('dl1')]);
      expect(fake.openPlaylistCount, 1);

      await ctrl.seek(const Duration(seconds: 40));

      expect(fake.openPlaylistCount, 1);
      expect(fake.seekCount, 1);
      expect(ctrl.state.position, const Duration(seconds: 40));

      await ctrl.dispose();
      await fake.dispose();
    });

    test('toggleShuffle preserves active startOffset on transcoded track', () async {
      final fake = FakePlayerService()..simulateSeekable = true;
      final ctrl = PlaybackController(
        player: fake,
        queueEngine: QueueEngine(random: Random(9)),
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getTranscodeOffsetEnabled: () => true,
      );

      await ctrl.playTracks([_track('a'), _track('b'), _track('c')], startIndex: 1);
      await ctrl.seek(const Duration(seconds: 75));
      expect(fake.sources[1].startOffset, const Duration(seconds: 75));

      await ctrl.toggleShuffle();

      final curIdx = ctrl.state.queue.currentIndex;
      expect(ctrl.state.currentTrack?.id, 'b');
      expect(fake.sources[curIdx].startOffset, const Duration(seconds: 75));
      expect(
        Uri.parse(fake.sources[curIdx].uri).queryParameters['timeOffset'],
        '75',
      );

      await ctrl.dispose();
      await fake.dispose();
    });
  });

  group('Buffering stall watchdog', () {
    test('reanchors transcoded stream when buffering stalls without position advance', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getTranscodeOffsetEnabled: () => true,
        stallWatchdogTimeout: const Duration(milliseconds: 50),
      );

      await ctrl.playTracks([_track('stall-1'), _track('next-2')]);
      fake.simulatePosition(const Duration(seconds: 42));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ctrl.state.position, const Duration(seconds: 42));
      final opensBefore = fake.openPlaylistCount;

      fake.simulateBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(fake.openPlaylistCount, opensBefore + 1);
      expect(fake.sources[0].startOffset, const Duration(seconds: 42));

      await ctrl.dispose();
      await fake.dispose();
    });

    test('triggers error recovery for raw stream when buffering stalls', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        retryBackoffs: const [Duration(milliseconds: 5)],
        stallWatchdogTimeout: const Duration(milliseconds: 50),
      );

      await ctrl.playTracks([_track('raw-stall')]);
      fake.simulatePosition(const Duration(seconds: 30));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final opensBefore = fake.openPlaylistCount;

      fake.simulateBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(fake.openPlaylistCount, opensBefore + 1);

      await ctrl.dispose();
      await fake.dispose();
    });

    test('cancels watchdog when buffering clears before timeout', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        stallWatchdogTimeout: const Duration(milliseconds: 80),
      );

      await ctrl.playTracks([_track('healthy')]);
      final opensBefore = fake.openPlaylistCount;

      fake.simulateBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      fake.simulateBuffering(false);
      await Future<void>.delayed(const Duration(milliseconds: 90));

      expect(fake.openPlaylistCount, opensBefore);

      await ctrl.dispose();
      await fake.dispose();
    });
  });

  group('Real audio visualizer', () {
    test('computeVisualizerBandsFromAstats returns all zeros on silence', () {
      final silentBands = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        'lavfi.astats.Overall.RMS_level': '-inf',
        'lavfi.astats.Overall.Peak_level': '-inf',
      });
      expect(silentBands.length, 24);
      expect(silentBands.every((v) => v == 0.0), isTrue);

      final quietFloor = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        'lavfi.astats.Overall.RMS_level': '-72.0',
        'lavfi.astats.Overall.Peak_level': '-65.0',
      });
      expect(quietFloor.every((v) => v == 0.0), isTrue);
    });

    test('computeVisualizerBandsFromAstats scales with loudness and stereo balance', () {
      final quiet = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        'lavfi.astats.Overall.RMS_level': '-36.0',
        'lavfi.astats.Overall.Peak_level': '-30.0',
        'lavfi.astats.1.RMS_level': '-36.0',
        'lavfi.astats.2.RMS_level': '-36.0',
        'lavfi.astats.1.Zero_crossings_rate': '0.03',
        'lavfi.astats.2.Zero_crossings_rate': '0.03',
      });
      final loudLeft = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        'lavfi.astats.Overall.RMS_level': '-12.0',
        'lavfi.astats.Overall.Peak_level': '-4.0',
        'lavfi.astats.1.RMS_level': '-8.0',
        'lavfi.astats.1.Peak_level': '-2.0',
        'lavfi.astats.2.RMS_level': '-30.0',
        'lavfi.astats.2.Peak_level': '-24.0',
        'lavfi.astats.1.Zero_crossings_rate': '0.12',
        'lavfi.astats.2.Zero_crossings_rate': '0.04',
        'lavfi.astats.Overall.Entropy': '0.82',
      });

      expect(quiet.length, 24);
      expect(loudLeft.length, 24);
      expect(loudLeft.every((v) => v >= 0.0 && v <= 1.0), isTrue);

      final quietAvg = quiet.reduce((a, b) => a + b) / quiet.length;
      final loudAvg = loudLeft.reduce((a, b) => a + b) / loudLeft.length;
      expect(loudAvg, greaterThan(quietAvg));

      // Left-weighted stereo signal produces higher levels on the left side.
      final leftAvg = loudLeft.sublist(0, 6).reduce((a, b) => a + b) / 6;
      final rightAvg = loudLeft.sublist(18, 24).reduce((a, b) => a + b) / 6;
      expect(leftAvg, greaterThan(rightAvg));

      // Fallback shaping is deterministic with no synthetic sine-wave drift.
      final tick0 = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        'lavfi.astats.Overall.RMS_level': '-14.0',
        'lavfi.astats.Overall.Peak_level': '-8.0',
        'lavfi.aspectralstats.1.centroid': '1200.0',
        'lavfi.aspectralstats.1.spread': '1000.0',
        'lavfi.aspectralstats.1.rolloff': '6000.0',
      }, tick: 0);
      final tick5 = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        'lavfi.astats.Overall.RMS_level': '-14.0',
        'lavfi.astats.Overall.Peak_level': '-8.0',
        'lavfi.aspectralstats.1.centroid': '1200.0',
        'lavfi.aspectralstats.1.spread': '1000.0',
        'lavfi.aspectralstats.1.rolloff': '6000.0',
      }, tick: 5);
      expect(tick0, equals(tick5));
    });

    test('computeVisualizerBandsFromAstats isolates real 8-band lavfi channels', () {
      // Bass-heavy signal: channels 3 & 4 (60Hz / 140Hz) hot, highs silent.
      final bassMeta = <String, dynamic>{
        'lavfi.astats.Overall.RMS_level': '-18.0',
        'lavfi.astats.Overall.Peak_level': '-12.0',
        'lavfi.astats.1.RMS_level': '-18.0',
        'lavfi.astats.2.RMS_level': '-18.0',
        'lavfi.astats.3.RMS_level': '-14.0',
        'lavfi.astats.3.Peak_level': '-9.0',
        'lavfi.astats.4.RMS_level': '-12.0',
        'lavfi.astats.4.Peak_level': '-7.0',
        'lavfi.astats.5.RMS_level': '-38.0',
        'lavfi.astats.6.RMS_level': '-48.0',
        'lavfi.astats.7.RMS_level': '-56.0',
        'lavfi.astats.8.RMS_level': '-62.0',
        'lavfi.astats.9.RMS_level': '-inf',
        'lavfi.astats.10.RMS_level': '-inf',
      };
      final bassBands = MediaKitPlayerService.computeVisualizerBandsFromAstats(
        bassMeta,
      );
      expect(bassBands.length, 24);
      expect(bassBands.every((v) => v >= 0.0 && v <= 1.0), isTrue);
      final lowAvg = bassBands.sublist(0, 6).reduce((a, b) => a + b) / 6;
      final highAvg = bassBands.sublist(18, 24).reduce((a, b) => a + b) / 6;
      expect(lowAvg, greaterThan(0.5));
      expect(lowAvg, greaterThan(highAvg * 4.0));

      // Treble-heavy signal: channels 8..10 (3.2kHz..12kHz) hot, bass silent.
      final trebleMeta = <String, dynamic>{
        'lavfi.astats.Overall.RMS_level': '-18.0',
        'lavfi.astats.Overall.Peak_level': '-12.0',
        'lavfi.astats.1.RMS_level': '-18.0',
        'lavfi.astats.2.RMS_level': '-18.0',
        'lavfi.astats.3.RMS_level': '-inf',
        'lavfi.astats.4.RMS_level': '-inf',
        'lavfi.astats.5.RMS_level': '-62.0',
        'lavfi.astats.6.RMS_level': '-52.0',
        'lavfi.astats.7.RMS_level': '-36.0',
        'lavfi.astats.8.RMS_level': '-16.0',
        'lavfi.astats.8.Peak_level': '-10.0',
        'lavfi.astats.9.RMS_level': '-14.0',
        'lavfi.astats.9.Peak_level': '-8.0',
        'lavfi.astats.10.RMS_level': '-16.0',
        'lavfi.astats.10.Peak_level': '-10.0',
      };
      final trebleBands = MediaKitPlayerService.computeVisualizerBandsFromAstats(
        trebleMeta,
      );
      final trebleLowAvg = trebleBands.sublist(0, 6).reduce((a, b) => a + b) / 6;
      final trebleHighAvg =
          trebleBands.sublist(18, 24).reduce((a, b) => a + b) / 6;
      expect(trebleHighAvg, greaterThan(0.5));
      expect(trebleHighAvg, greaterThan(trebleLowAvg * 4.0));

      // All 8 bands silent returns all zeros.
      final silentMulti = MediaKitPlayerService.computeVisualizerBandsFromAstats({
        for (var ch = 3; ch <= 10; ch++) 'lavfi.astats.$ch.RMS_level': '-inf',
      });
      expect(silentMulti.every((v) => v == 0.0), isTrue);
    });

    test(
      'computeVisualizerBandsFromAstats preserves wide spectral range on mastered music',
      () {
        final envelope = VisualizerEnvelopeState();
        final masteredMeta = <String, dynamic>{
          'lavfi.astats.Overall.RMS_level': '-12.0',
          'lavfi.astats.Overall.Peak_level': '-3.0',
          'lavfi.astats.1.RMS_level': '-12.0',
          'lavfi.astats.2.RMS_level': '-12.0',
          'lavfi.astats.3.RMS_level': '-13.0',
          'lavfi.astats.3.Peak_level': '-6.0',
          'lavfi.astats.4.RMS_level': '-11.0',
          'lavfi.astats.4.Peak_level': '-5.0',
          'lavfi.astats.5.RMS_level': '-16.0',
          'lavfi.astats.5.Peak_level': '-10.0',
          'lavfi.astats.6.RMS_level': '-18.0',
          'lavfi.astats.6.Peak_level': '-12.0',
          'lavfi.astats.7.RMS_level': '-14.0',
          'lavfi.astats.7.Peak_level': '-8.0',
          'lavfi.astats.8.RMS_level': '-20.0',
          'lavfi.astats.8.Peak_level': '-14.0',
          'lavfi.astats.9.RMS_level': '-24.0',
          'lavfi.astats.9.Peak_level': '-17.0',
          'lavfi.astats.10.RMS_level': '-29.0',
          'lavfi.astats.10.Peak_level': '-22.0',
        };

        late List<double> bands;
        for (var i = 0; i < 12; i++) {
          bands = MediaKitPlayerService.computeVisualizerBandsFromAstats(
            masteredMeta,
            bandCount: 24,
            envelope: envelope,
          );
        }

        final minBand = bands.reduce((a, b) => a < b ? a : b);
        final maxBand = bands.reduce((a, b) => a > b ? a : b);
        final avgBand = bands.reduce((a, b) => a + b) / bands.length;

        // Spectrum must show real dynamic separation rather than sitting pinned
        // in the top 25% of the bar height.
        expect(minBand, lessThan(0.25));
        expect(maxBand, greaterThan(0.60));
        expect(maxBand - minBand, greaterThan(0.45));
        expect(avgBand, lessThan(0.65));
      },
    );

    test('PlaybackController exposes real visualizer capability and stream', () async {
      final fake = FakePlayerService()..supportsRealVisualizerValue = true;
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );

      expect(ctrl.supportsRealVisualizer, isTrue);
      await ctrl.setVisualizerEnabled(true);
      expect(fake.visualizerEnabled, isTrue);

      final received = <List<double>>[];
      final sub = ctrl.visualizerBandsStream.listen(received.add);
      fake.simulateVisualizerBands(List<double>.filled(24, 0.75));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(received, hasLength(1));
      expect(received.first.first, 0.75);

      await ctrl.setVisualizerEnabled(false);
      expect(fake.visualizerEnabled, isFalse);

      await sub.cancel();
      await ctrl.dispose();
      await fake.dispose();
    });
  });

  group('Direct seek stale-position guard', () {
    test('ignores stale pre-seek position ticks while seek is in flight', () async {
      final fake = _StaleTickSeekFakePlayer();
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );

      final track = _track('t-seek-guard', duration: 180);
      await ctrl.playTracks([track], autoPlay: true);
      fake.simulateDuration(const Duration(seconds: 180));
      fake.simulatePosition(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ctrl.state.position, const Duration(seconds: 5));

      final observed = <Duration>[];
      final sub = ctrl.stream.listen((s) => observed.add(s.position));

      // Seek to 90s; the fake player emits a stale 5s tick during seek before
      // settling at 90s.
      fake.staleTickDuringSeek = const Duration(seconds: 5);
      await ctrl.seek(const Duration(seconds: 90));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(ctrl.state.position, const Duration(seconds: 90));
      expect(observed, isNot(contains(const Duration(seconds: 5))));

      await sub.cancel();
      await ctrl.dispose();
      await fake.dispose();
    });
  });
}

class _StaleTickSeekFakePlayer extends FakePlayerService {
  Duration? staleTickDuringSeek;

  @override
  Future<void> seek(Duration position) async {
    final stale = staleTickDuringSeek;
    if (stale != null) {
      staleTickDuringSeek = null;
      simulatePosition(stale);
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    await super.seek(position);
  }
}
