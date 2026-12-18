import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';

import '../helpers/fake_player_service.dart';

class _MediaControlFakePlayer extends FakePlayerService {
  Future<void> Function()? boundOnPlay;

  @override
  void bindMediaControls({
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
    Future<void> Function(Duration position)? onSeek,
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(int index)? onSkipToQueueItem,
    Future<void> Function(RepeatMode mode)? onSetRepeatMode,
    Future<void> Function(bool enabled)? onSetShuffleMode,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {
    boundOnPlay = onPlay;
    super.bindMediaControls(
      onNext: onNext,
      onPrevious: onPrevious,
      onSeekBeforeOffset: onSeekBeforeOffset,
    );
  }
}

void main() {
  ServerConfig makeServer() => const ServerConfig(
    id: 'srv-1',
    name: 'Test Server',
    baseUrl: 'https://music.example.test',
    username: 'rain',
    authMode: AuthMode.token,
    credential: 'secret',
  );

  Track makeTrack(String id, String title) => Track(
    id: id,
    title: title,
    artist: 'Artist $id',
    album: 'Album $id',
    duration: 210,
  );

  group('Android Auto queue persistence & auto-resume', () {
    test('saveLocalQueueSnapshot + restoreLocalQueueOnLaunch restores queue offline', () async {
      String? storedJson;
      final player1 = _MediaControlFakePlayer();
      final ctrl1 = PlaybackController(
        player: player1,
        getServer: makeServer,
        getClient: () => null, // Offline!
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        loadLocalQueueJson: () async => storedJson,
        saveLocalQueueJson: (json) async => storedJson = json,
        clearLocalQueueJson: () async => storedJson = null,
      );

      final tracks = [makeTrack('t1', 'Track 1'), makeTrack('t2', 'Track 2')];
      await ctrl1.playTracks(tracks, startIndex: 1, autoPlay: true);
      await ctrl1.setRepeatMode(RepeatMode.all);
      player1.simulatePosition(const Duration(seconds: 42));
      await Future<void>.delayed(Duration.zero);
      await ctrl1.syncQueueToServer(force: true);

      expect(storedJson, isNotNull);
      await ctrl1.dispose();

      // Cold start: new controller with empty queue, still offline.
      final player2 = _MediaControlFakePlayer();
      final ctrl2 = PlaybackController(
        player: player2,
        getServer: makeServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        loadLocalQueueJson: () async => storedJson,
        saveLocalQueueJson: (json) async => storedJson = json,
        clearLocalQueueJson: () async => storedJson = null,
      );

      final restored = await ctrl2.restoreLocalQueueOnLaunch();
      expect(restored, isTrue);
      expect(ctrl2.state.queue.items.length, 2);
      expect(ctrl2.state.queue.currentIndex, 1);
      expect(ctrl2.state.currentTrack?.id, 't2');
      expect(ctrl2.state.position, const Duration(seconds: 42));
      expect(ctrl2.state.queue.repeatMode, RepeatMode.all);
      expect(player2.openPlaylistCount, 1);

      await ctrl2.dispose();
    });

    test('external media play restores local queue and starts playback immediately', () async {
      String? storedJson;
      final player1 = _MediaControlFakePlayer();
      final ctrl1 = PlaybackController(
        player: player1,
        getServer: makeServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        loadLocalQueueJson: () async => storedJson,
        saveLocalQueueJson: (json) async => storedJson = json,
      );
      await ctrl1.playTracks([makeTrack('t1', 'Road Trip')], autoPlay: true);
      player1.simulatePosition(const Duration(seconds: 15));
      await Future<void>.delayed(Duration.zero);
      await ctrl1.saveLocalQueueSnapshot();
      await ctrl1.dispose();

      // Simulate Android Auto cold-starting and sending PLAY before queue loaded.
      final player2 = _MediaControlFakePlayer();
      final ctrl2 = PlaybackController(
        player: player2,
        getServer: makeServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        loadLocalQueueJson: () async => storedJson,
        saveLocalQueueJson: (json) async => storedJson = json,
      );

      expect(ctrl2.state.hasTrack, isFalse);
      await ctrl2.handleExternalMediaPlay();
      await Future<void>.delayed(Duration.zero);

      expect(ctrl2.state.hasTrack, isTrue);
      expect(ctrl2.state.currentTrack?.id, 't1');
      expect(player2.playing, isTrue);
      expect(player2.position, const Duration(seconds: 15));

      await ctrl2.dispose();
    });
  });
}
