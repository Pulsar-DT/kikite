import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/crossfade_engine.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';

import '../helpers/fake_player_service.dart';

Track _track(
  String id, {
  String albumId = '',
  int track = 0,
  int discNumber = 1,
  int durationSec = 180,
  ReplayGainInfo replayGain = const ReplayGainInfo(),
}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: albumId.isEmpty ? 'Album' : 'Album $albumId',
  albumId: albumId,
  track: track,
  discNumber: discNumber,
  duration: durationSec,
  replayGain: replayGain,
);

ServerConfig _server() => const ServerConfig(
  id: 'srv-1',
  name: 'Local',
  baseUrl: 'http://localhost:4533',
  username: 'alice',
  credential: 'secret',
  authMode: AuthMode.token,
);

class _DualDeckFakePlayerService extends FakePlayerService {
  int prepareCalls = 0;
  int startOverlapCalls = 0;
  int cancelCalls = 0;
  int preparedIndex = -1;

  @override
  bool get supportsDualDeckCrossfade => true;

  @override
  Future<bool> prepareCrossfadeDeck(
    List<PlaybackTrackSource> sources, {
    required int nextIndex,
  }) async {
    prepareCalls++;
    preparedIndex = nextIndex;
    return true;
  }

  @override
  Future<bool> startCrossfadeOverlap({
    double outgoingMultiplier = 1.0,
    double incomingMultiplier = 0.0,
  }) async {
    startOverlapCalls++;
    return true;
  }

  @override
  Future<void> cancelCrossfadeDeck({double crossfadeMultiplier = 1.0}) async {
    cancelCalls++;
    crossfadeMultiplier = crossfadeMultiplier;
  }
}

void main() {
  group('#K-1 Fallback ReplayGain Pre-Amp for Untagged Tracks', () {
    test('computeReplayGainDb applies fallbackPreAmpDb only to untagged tracks when enabled', () {
      // Off mode always returns 0.0 even with fallback configured.
      expect(
        computeReplayGainDb(
          null,
          ReplayGainMode.off,
          fallbackPreAmpDb: kReplayGainDefaultFallbackPreAmpDb,
        ),
        0.0,
      );
      expect(
        computeReplayGainDb(
          const ReplayGainInfo(),
          ReplayGainMode.off,
          fallbackPreAmpDb: -6.0,
        ),
        0.0,
      );

      // Untagged tracks receive fallbackPreAmpDb in track, album, and auto modes.
      for (final mode in const [
        ReplayGainMode.track,
        ReplayGainMode.album,
        ReplayGainMode.auto,
      ]) {
        expect(
          computeReplayGainDb(null, mode, fallbackPreAmpDb: -4.0),
          closeTo(-4.0, 1e-6),
        );
        expect(
          computeReplayGainDb(
            const ReplayGainInfo(),
            mode,
            preAmpDb: 3.0,
            fallbackPreAmpDb: -4.0,
          ),
          closeTo(-4.0, 1e-6),
        );
      }

      // Tagged tracks ignore fallbackPreAmpDb and use tag + preAmpDb.
      const tagged = ReplayGainInfo(trackGain: -7.5, albumGain: -8.0);
      expect(
        computeReplayGainDb(
          tagged,
          ReplayGainMode.track,
          preAmpDb: 1.5,
          fallbackPreAmpDb: -6.0,
        ),
        closeTo(-6.0, 1e-6),
      );
      expect(
        computeReplayGainDb(
          tagged,
          ReplayGainMode.album,
          preAmpDb: 0.0,
          fallbackPreAmpDb: -4.0,
        ),
        closeTo(-8.0, 1e-6),
      );

      // Out-of-range and non-finite fallback values are safely clamped/ignored.
      expect(
        computeReplayGainDb(null, ReplayGainMode.track, fallbackPreAmpDb: -99.0),
        kReplayGainMinFallbackPreAmpDb,
      );
      expect(
        computeReplayGainDb(null, ReplayGainMode.track, fallbackPreAmpDb: 99.0),
        kReplayGainMaxFallbackPreAmpDb,
      );
      expect(
        computeReplayGainDb(
          null,
          ReplayGainMode.track,
          fallbackPreAmpDb: double.nan,
        ),
        0.0,
      );
    });

    test('computeReplayGainScale applies fallbackPreAmpDb only to untagged tracks', () {
      // Default fallbackPreAmpDb is 0.0 -> 1.0 (backwards-compatible).
      expect(computeReplayGainScale(null, ReplayGainMode.auto), 1.0);
      expect(
        computeReplayGainScale(const ReplayGainInfo(), ReplayGainMode.auto),
        1.0,
      );

      // -6.0 dB fallback -> ~0.5012 linear scale.
      expect(
        computeReplayGainScale(
          null,
          ReplayGainMode.auto,
          fallbackPreAmpDb: -6.0,
        ),
        closeTo(0.5012, 0.001),
      );

      // -4.0 dB default fallback -> ~0.6310 linear scale.
      expect(
        computeReplayGainScale(
          const ReplayGainInfo(),
          ReplayGainMode.track,
          fallbackPreAmpDb: kReplayGainDefaultFallbackPreAmpDb,
        ),
        closeTo(math.pow(10.0, -4.0 / 20.0).toDouble(), 0.001),
      );

      // Off mode ignores fallbackPreAmpDb.
      expect(
        computeReplayGainScale(
          null,
          ReplayGainMode.off,
          fallbackPreAmpDb: -6.0,
        ),
        1.0,
      );

      // Tagged track ignores fallbackPreAmpDb.
      const tagged = ReplayGainInfo(trackGain: -3.0);
      expect(
        computeReplayGainScale(
          tagged,
          ReplayGainMode.track,
          fallbackPreAmpDb: -10.0,
        ),
        closeTo(math.pow(10.0, -3.0 / 20.0).toDouble(), 0.001),
      );
    });

    test('PlaybackController forwards fallbackPreAmpDb (default -4.0 dB) to PlayerService', () async {
      final fake = FakePlayerService();
      var fallbackDb = -5.5;
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.auto,
        getReplayGainPreAmpDb: () => 1.0,
        getReplayGainFallbackPreAmpDb: () => fallbackDb,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1')]);
      expect(fake.replayGainMode, ReplayGainMode.auto);
      expect(fake.replayGainPreAmpDb, 1.0);
      expect(fake.replayGainFallbackPreAmpDb, -5.5);

      fallbackDb = -2.0;
      await ctrl.applyPlaybackPreferences();
      expect(fake.replayGainFallbackPreAmpDb, -2.0);
    });

    test('PlaybackController defaults fallbackPreAmpDb to kReplayGainDefaultFallbackPreAmpDb (-4.0 dB)', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.track,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1')]);
      expect(fake.replayGainFallbackPreAmpDb, kReplayGainDefaultFallbackPreAmpDb);
    });
  });

  group('#K-6 Queue Replacement Undo Ring Buffer', () {
    test('QueueUndoBuffer is bounded FIFO ring buffer with LIFO pop and ignores empty queues', () {
      final buf = QueueUndoBuffer(maxEntries: 5);
      expect(buf.canUndo, isFalse);
      expect(buf.pop(), isNull);

      // Empty queue snapshots are ignored.
      buf.push(
        QueueSnapshot(
          queue: const QueueState(),
          position: Duration.zero,
          wasPlaying: false,
          reason: 'replaceQueue',
          timestamp: DateTime(2026),
        ),
      );
      expect(buf.canUndo, isFalse);

      // Push 7 snapshots -> oldest 2 evicted, newest 5 kept.
      for (var i = 1; i <= 7; i++) {
        buf.push(
          QueueSnapshot(
            queue: QueueState(
              items: [QueueItem(uid: 'u$i', track: _track('t$i'))],
              originalItems: [QueueItem(uid: 'u$i', track: _track('t$i'))],
              currentIndex: 0,
            ),
            position: Duration(seconds: i * 10),
            wasPlaying: true,
            reason: 'replaceQueue',
            timestamp: DateTime(2026, 1, 1, 0, 0, i),
          ),
        );
      }
      expect(buf.length, 5);
      expect(
        buf.entries.map((s) => s.currentTrack?.id).toList(),
        ['t3', 't4', 't5', 't6', 't7'],
      );

      // Pop returns newest-to-oldest.
      expect(buf.pop()?.currentTrack?.id, 't7');
      expect(buf.pop()?.currentTrack?.id, 't6');
      expect(buf.length, 3);

      buf.clear();
      expect(buf.canUndo, isFalse);
      expect(buf.length, 0);
    });

    test('PlaybackController snapshots queue on replace, clearQueue, and clearUpNext and restores on undoQueueChange', () async {
      final fake = FakePlayerService();
      final streamEvents = <QueueUndoEvent>[];
      final callbackEvents = <QueueUndoEvent>[];
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        onQueueUndoAvailable: callbackEvents.add,
      );
      final sub = ctrl.queueUndoStream.listen(streamEvents.add);
      addTearDown(() async {
        await sub.cancel();
        await ctrl.dispose();
        await fake.dispose();
      });

      // Initial play on empty queue does NOT push an undo snapshot.
      await ctrl.playTracks(
        [_track('a1'), _track('a2'), _track('a3')],
        startIndex: 1,
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.canUndoQueueChange, isFalse);
      expect(streamEvents, isEmpty);

      // Advance position on track a2.
      fake.simulatePosition(const Duration(seconds: 42));
      await Future<void>.delayed(Duration.zero);

      // Destructive replacement -> records snapshot & fires QueueUndoEvent.
      await ctrl.playTracks([_track('b1')]);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.canUndoQueueChange, isTrue);
      expect(ctrl.queueUndoDepth, 1);
      expect(streamEvents.length, 1);
      expect(callbackEvents.length, 1);
      expect(streamEvents.last.reason, 'replaceQueue');
      expect(streamEvents.last.replacedTrackCount, 3);
      expect(streamEvents.last.shouldPromptUser, isTrue);
      expect(ctrl.state.currentTrack?.id, 'b1');

      // Undo restores tracks, currentIndex, and position without pushing a new undo entry.
      final undone = await ctrl.undoQueueChange();
      await Future<void>.delayed(Duration.zero);
      expect(undone, isTrue);
      expect(ctrl.canUndoQueueChange, isFalse);
      expect(
        ctrl.state.queue.items.map((i) => i.track.id).toList(),
        ['a1', 'a2', 'a3'],
      );
      expect(ctrl.state.queue.currentIndex, 1);
      expect(ctrl.state.position, const Duration(seconds: 42));
      expect(fake.position, const Duration(seconds: 42));

      // clearUpNext is also undoable.
      await ctrl.clearUpNext();
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.queue.items.map((i) => i.track.id).toList(), ['a1', 'a2']);
      expect(streamEvents.last.reason, 'clearUpNext');
      expect(streamEvents.last.replacedTrackCount, 1);

      expect(await ctrl.undoQueueChange(), isTrue);
      expect(
        ctrl.state.queue.items.map((i) => i.track.id).toList(),
        ['a1', 'a2', 'a3'],
      );

      // stopAndClearQueue is undoable.
      await ctrl.stopAndClearQueue();
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.queue.isEmpty, isTrue);
      expect(streamEvents.last.reason, 'clearQueue');
      expect(streamEvents.last.shouldPromptUser, isTrue);

      expect(await ctrl.undoQueueChange(), isTrue);
      expect(
        ctrl.state.queue.items.map((i) => i.track.id).toList(),
        ['a1', 'a2', 'a3'],
      );
      expect(ctrl.state.queue.currentIndex, 1);
    });

    test('PlaybackController ring buffer caps history at 5 and clears on server switch', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      // Play 8 queues sequentially -> 7 replacements -> ring buffer holds last 5.
      for (var i = 1; i <= 8; i++) {
        await ctrl.playTracks([_track('q$i')]);
      }
      expect(ctrl.queueUndoDepth, 5);
      expect(
        ctrl.queueUndoHistory.map((s) => s.currentTrack?.id).toList(),
        ['q3', 'q4', 'q5', 'q6', 'q7'],
      );

      // Server switch clears undo buffer.
      await ctrl.onServerSwitched();
      expect(ctrl.canUndoQueueChange, isFalse);
      expect(await ctrl.undoQueueChange(), isFalse);
    });
  });

  group('#K-7 Album-Aware Smart Crossfade', () {
    test('CrossfadeEngine.isConsecutiveAlbumTransition matches sequential same-album transitions only', () {
      // Consecutive tracks on same album & disc -> true.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-1',
          currentDiscNumber: 1,
          nextDiscNumber: 1,
          currentTrackNumber: 2,
          nextTrackNumber: 3,
          shuffled: false,
        ),
        isTrue,
      );

      // Multi-disc transition: end of Disc 1 -> Track 1 of Disc 2 -> true.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-1',
          currentDiscNumber: 1,
          nextDiscNumber: 2,
          currentTrackNumber: 12,
          nextTrackNumber: 1,
          shuffled: false,
        ),
        isTrue,
      );

      // Shuffled -> false.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-1',
          currentDiscNumber: 1,
          nextDiscNumber: 1,
          currentTrackNumber: 2,
          nextTrackNumber: 3,
          shuffled: true,
        ),
        isFalse,
      );

      // Different albums -> false.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-2',
          currentDiscNumber: 1,
          nextDiscNumber: 1,
          currentTrackNumber: 2,
          nextTrackNumber: 3,
          shuffled: false,
        ),
        isFalse,
      );

      // Empty albumId -> false.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: '',
          nextAlbumId: '',
          currentDiscNumber: 1,
          nextDiscNumber: 1,
          currentTrackNumber: 1,
          nextTrackNumber: 2,
          shuffled: false,
        ),
        isFalse,
      );

      // Non-consecutive track numbers (playlist or wrap-around) -> false.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-1',
          currentDiscNumber: 1,
          nextDiscNumber: 1,
          currentTrackNumber: 1,
          nextTrackNumber: 3,
          shuffled: false,
        ),
        isFalse,
      );
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-1',
          currentDiscNumber: 1,
          nextDiscNumber: 1,
          currentTrackNumber: 10,
          nextTrackNumber: 1,
          shuffled: false,
        ),
        isFalse,
      );

      // Missing track numbers -> false.
      expect(
        CrossfadeEngine.isConsecutiveAlbumTransition(
          currentAlbumId: 'alb-1',
          nextAlbumId: 'alb-1',
          currentDiscNumber: 0,
          nextDiscNumber: 0,
          currentTrackNumber: 0,
          nextTrackNumber: 1,
          shuffled: false,
        ),
        isFalse,
      );
    });

    test('skips single-deck crossfade for consecutive album tracks, crossfades across albums or when disabled', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      expect(ctrl.smartAlbumCrossfadeEnabled, isTrue);
      await ctrl.setCrossfadeSeconds(6);

      // Queue: Album A Track 1 -> Album A Track 2 -> Album B Track 1.
      await ctrl.playTracks([
        _track('a1', albumId: 'alb-A', track: 1, durationSec: 100),
        _track('a2', albumId: 'alb-A', track: 2, durationSec: 100),
        _track('b1', albumId: 'alb-B', track: 1, durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);

      // Near end of Album A Track 1 (97s): smart crossfade bypasses fade-out -> stays 1.0!
      fake.simulatePosition(const Duration(seconds: 97));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, 1.0);

      // Auto-advance to Album A Track 2: bypasses fade-in -> stays 1.0!
      fake.simulateAutoAdvance(1);
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, 1.0);

      // Track 2 plays through its middle (clears auto-advance stale-position guard).
      fake.simulatePosition(const Duration(seconds: 50));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, 1.0);

      // Near end of Album A Track 2 -> next is Album B Track 1 -> crossfades!
      fake.simulatePosition(const Duration(seconds: 97));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(math.sqrt1_2, 0.01));

      // Auto-advance to Album B Track 1 -> starts fade-in from 0.0!
      fake.simulateAutoAdvance(2);
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(0.0, 0.01));

      // Disabling smartAlbumCrossfade re-enables crossfade on consecutive album tracks.
      await ctrl.setSmartAlbumCrossfadeEnabled(false);
      await ctrl.playTracks([
        _track('a1', albumId: 'alb-A', track: 1, durationSec: 100),
        _track('a2', albumId: 'alb-A', track: 2, durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);

      fake.simulatePosition(const Duration(seconds: 97));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(math.sqrt1_2, 0.01));
    });

    test('skips dual-deck crossfade preparation for consecutive album tracks when smartAlbumCrossfade is enabled', () async {
      final fake = _DualDeckFakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.setCrossfadeSeconds(6);
      await ctrl.playTracks([
        _track('a1', albumId: 'alb-A', track: 1, durationSec: 100),
        _track('a2', albumId: 'alb-A', track: 2, durationSec: 100),
        _track('b1', albumId: 'alb-B', track: 1, durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);

      // Within pre-open & fade window on Album A Track 1 -> no dual-deck prepare!
      fake.simulatePosition(const Duration(seconds: 91));
      await Future<void>.delayed(Duration.zero);
      fake.simulatePosition(const Duration(seconds: 97));
      await Future<void>.delayed(Duration.zero);
      expect(fake.prepareCalls, 0);
      expect(fake.startOverlapCalls, 0);

      // Auto-advance to Album A Track 2 -> next is Album B Track 1 -> dual-deck engages!
      fake.simulateAutoAdvance(1);
      await Future<void>.delayed(Duration.zero);
      fake.simulatePosition(const Duration(seconds: 91));
      await Future<void>.delayed(Duration.zero);
      expect(fake.prepareCalls, 1);
      expect(fake.preparedIndex, 2);
    });
  });
}
