import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

ServerConfig _server() => const ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  username: 'alice',
  credential: 'api-key-123',
  isActive: true,
  serverType: 'onzoku',
  extensions: [
    OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
    OpenSubsonicExtension(
      name: 'onzoku',
      versions: [1],
      capabilities: ['sharedSessions'],
    ),
  ],
);

Track _track(String id, {int duration = 240}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  duration: duration,
  suffix: 'flac',
);

class _FakePlayerService
    with NoOpDualDeckCrossfadeMixin
    implements PlayerService {
  final playingCtrl = StreamController<bool>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration>.broadcast();
  final bufferCtrl = StreamController<Duration>.broadcast();
  final bufferingCtrl = StreamController<bool>.broadcast();
  final indexCtrl = StreamController<EngineIndexEvent>.broadcast();
  final completedCtrl = StreamController<bool>.broadcast();
  final errorCtrl = StreamController<String>.broadcast();
  final bitrateCtrl = StreamController<double?>.broadcast();
  final visualizerCtrl = StreamController<List<double>>.broadcast();
  final devicesCtrl = StreamController<List<AudioOutputDevice>>.broadcast();

  final List<PlaybackTrackSource> sources = [];
  final List<Duration> seekHistory = [];
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(seconds: 240);
  int _currentIndex = -1;
  double _volume = 1.0;

  @override
  Stream<bool> get playingStream => playingCtrl.stream;
  @override
  Stream<Duration> get positionStream => positionCtrl.stream;
  @override
  Stream<Duration> get durationStream => durationCtrl.stream;
  @override
  Stream<Duration> get bufferStream => bufferCtrl.stream;
  @override
  Stream<bool> get bufferingStream => bufferingCtrl.stream;
  @override
  Stream<EngineIndexEvent> get indexStream => indexCtrl.stream;
  @override
  Stream<bool> get completedStream => completedCtrl.stream;
  @override
  Stream<String> get errorStream => errorCtrl.stream;
  @override
  Stream<double?> get audioBitrateStream => bitrateCtrl.stream;
  @override
  Stream<List<double>> get visualizerBandsStream => visualizerCtrl.stream;
  @override
  List<AudioOutputDevice> get audioDevices => const [AudioOutputDevice.auto];
  @override
  Stream<List<AudioOutputDevice>> get audioDevicesStream => devicesCtrl.stream;
  @override
  String get selectedAudioDeviceId => AudioOutputDevice.auto.id;
  @override
  bool get supportsRealVisualizer => false;
  @override
  bool get playing => _playing;
  @override
  Duration get position => _position;
  @override
  Duration get duration => _duration;
  @override
  Duration get buffer => Duration.zero;
  @override
  bool get buffering => false;
  @override
  int get currentIndex => _currentIndex;
  @override
  double get volume => _volume;
  @override
  bool get isStreamSeekable => true;

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> nextSources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    sources
      ..clear()
      ..addAll(nextSources);
    _currentIndex = nextSources.isEmpty ? -1 : initialIndex;
    _position = initialPosition.isNegative ? Duration.zero : initialPosition;
    if (_currentIndex >= 0 && _currentIndex < sources.length) {
      _duration = Duration(seconds: sources[_currentIndex].track.duration);
    }
    _playing = play;
    playingCtrl.add(_playing);
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) async {
    sources.add(source);
  }

  @override
  Future<void> appendSources(List<PlaybackTrackSource> next) async {
    sources.addAll(next);
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) async {
    sources.insert(index.clamp(0, sources.length), source);
  }

  @override
  Future<void> insertSources(int index, List<PlaybackTrackSource> next) async {
    sources.insertAll(index.clamp(0, sources.length), next);
  }

  @override
  Future<void> removeSourceAt(int index) async {
    if (index >= 0 && index < sources.length) sources.removeAt(index);
  }

  @override
  Future<void> moveSource(int oldIndex, int targetIndex) async {
    final moved = sources.removeAt(oldIndex);
    sources.insert(targetIndex, moved);
  }

  @override
  Future<void> clearAfter(int index) async {
    if (index + 1 < sources.length) {
      sources.removeRange(index + 1, sources.length);
    }
  }

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) async {
    if (index >= 0 && index < sources.length) sources[index] = source;
  }

  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) async {
    sources
      ..clear()
      ..addAll(nextSources);
    _currentIndex = nextCurrentIndex;
  }

  @override
  Future<bool> handoffActivePlaylist(
    List<PlaybackTrackSource> nextSources, {
    required int initialIndex,
    required Duration streamPosition,
    Duration? handoffAt,
    bool play = true,
    bool Function()? isCancelled,
  }) async => false;

  @override
  Future<void> jumpToIndex(int index, {bool? play}) async {
    _currentIndex = index;
    _position = Duration.zero;
    if (play != null) {
      _playing = play;
      playingCtrl.add(_playing);
    }
  }

  @override
  Future<void> play() async {
    _playing = true;
    playingCtrl.add(true);
  }

  @override
  Future<void> pause() async {
    _playing = false;
    playingCtrl.add(false);
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _currentIndex = -1;
    _position = Duration.zero;
  }

  @override
  Future<void> seek(Duration pos) async {
    _position = pos;
    seekHistory.add(pos);
  }

  @override
  Future<void> setVolume(double volume01) async {
    _volume = volume01;
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {}
  @override
  Future<void> setReplayGain(
    ReplayGainMode mode, {
    double preAmpDb = 0.0,
    double fallbackPreAmpDb = 0.0,
    bool preferAlbum = false,
    bool deferApply = false,
  }) async {}
  @override
  Future<void> setGapless(bool enabled) async {}
  @override
  Future<void> setAudioDevice(String deviceId) async {}
  @override
  Future<void> setEqualizer(EqualizerConfig config) async {}

  @override
  Future<void> setDspConfig(AudioDspConfig config) async {}
  @override
  Future<void> setCrossfadeMultiplier(double multiplier) async {}
  @override
  Future<void> setPlaybackSpeed(double speed) async {}
  @override
  Future<void> setVisualizerEnabled(bool enabled) async {}
  @override
  void setCurrentTrackStarred(bool starred) {}
  @override
  void setShuffleModeEnabled(bool enabled) {}
  @override
  void bindMediaControls({
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {}

  @override
  Future<void> dispose() async {
    await playingCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await bufferCtrl.close();
    await bufferingCtrl.close();
    await indexCtrl.close();
    await completedCtrl.close();
    await errorCtrl.close();
    await bitrateCtrl.close();
    await visualizerCtrl.close();
    await devicesCtrl.close();
  }
}

void main() {
  test('jumpToIndex ignores stale EngineIndexEvent for previous track right after jump', () async {
    final player = _FakePlayerService();
    final srv = _server();
    final client = SubsonicClient(
      srv,
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );
    final controller = PlaybackController(
      player: player,
      getServer: () => srv,
      getClient: () => client,
      getQualityPreset: () => AudioQualityPreset.max,
      getReplayGainMode: () => ReplayGainMode.off,
      getGaplessEnabled: () => true,
    );
    addTearDown(() async {
      await controller.dispose();
      await player.dispose();
    });

    await controller.playTracks([_track('t1'), _track('t2'), _track('t3')]);
    expect(controller.state.queue.currentIndex, 0);
    final prevUid = controller.state.queue.items[0].uid;
    final targetUid = controller.state.queue.items[1].uid;

    await controller.jumpToQueueIndex(1);
    expect(controller.state.queue.currentIndex, 1);

    // Stale async event for index 0 arriving right after suppression ends must NOT revert!
    player.indexCtrl.add(EngineIndexEvent(index: 0, uid: prevUid));
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.queue.currentIndex, 1);
    expect(controller.state.queue.currentItem?.uid, targetUid);

    // Once the target index event arrives, the guard clears cleanly.
    player.indexCtrl.add(EngineIndexEvent(index: 1, uid: targetUid));
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.queue.currentIndex, 1);
  });

  test('remote seek in shared session replicates immediately to sole active output and on back-to-back seeks', () async {
    const baseNowMs = 1000000;
    final t1 = _track('t1', duration: 240);
    final t2 = _track('t2', duration: 240);
    final player = _FakePlayerService();
    final srv = _server();
    final sseController = StreamController<SessionSseEvent>.broadcast();

    Map<String, dynamic> sessionJson({
      required int revision,
      required int positionMs,
      String lastCommandDeviceId = '',
    }) => {
      'id': 'sess-1',
      'name': 'Living Room',
      'ownerUsername': 'alice',
      'joinCode': 'ABC123',
      'allowOthers': true,
      'revision': revision,
      'queue': ['t1', 't2'],
      'currentIndex': 0,
      'playing': true,
      'positionMs': positionMs,
      'positionUpdatedAtMs': baseNowMs,
      'shuffle': false,
      'repeatMode': 'off',
      'lastCommandDeviceId': lastCommandDeviceId,
      'devices': [
        {
          'deviceId': 'dev-local',
          'name': 'Linux Desktop',
          'platform': 'linux',
          'username': 'alice',
          'audioOutputs': const <Map<String, dynamic>>[],
          'activeOutputId': 'auto',
          'isOutputActive': true,
          'volume': 1.0,
          'lastSeenMs': baseNowMs,
        },
        {
          'deviceId': 'dev-remote',
          'name': 'Phone Remote',
          'platform': 'android',
          'username': 'alice',
          'audioOutputs': const <Map<String, dynamic>>[],
          'activeOutputId': 'auto',
          'isOutputActive': false,
          'volume': 1.0,
          'lastSeenMs': baseNowMs,
        },
      ],
      'createdAtMs': baseNowMs - 1000,
      'updatedAtMs': baseNowMs,
    };

    final client = SubsonicClient(
      srv,
      httpClient: MockClient((req) async {
        if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
          return http.Response(
            jsonEncode({
              'session': sessionJson(
                revision: 1,
                positionMs: 5000,
                lastCommandDeviceId: 'dev-local',
              ),
              'serverNowMs': baseNowMs,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
        );
      }),
    );

    final playback = PlaybackController(
      player: player,
      getServer: () => srv,
      getClient: () => client,
      getQualityPreset: () => AudioQualityPreset.max,
      getReplayGainMode: () => ReplayGainMode.off,
      getGaplessEnabled: () => true,
    );

    final sharedSession = SharedSessionController(
      getServer: () => srv,
      getClient: () => client,
      isOnline: () => true,
      getAudioOutputs: () => const [],
      getActiveOutputId: () => AudioOutputDevice.auto.id,
      deviceId: 'dev-local',
      deviceName: 'Linux Desktop',
      platform: 'linux',
      nowMs: () => baseNowMs,
      openEvents: (_, _, _) => sseController.stream,
    );
    sharedSession.cacheTracks([t1, t2]);
    playback.attachSharedSession(sharedSession);

    addTearDown(() async {
      playback.attachSharedSession(null);
      sharedSession.dispose();
      await playback.dispose();
      await player.dispose();
      await sseController.close();
    });

    // 1) Join session where dev-local is the sole active output (activeOutputDevices.length == 1).
    final joined = await sharedSession.joinByCode('ABC123');
    expect(joined, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(player.playing, isTrue);
    player.seekHistory.clear();

    // 2) Remote controller (dev-remote, isOutputActive: false) seeks to 60s.
    // Even though multiDeviceSync is false (only 1 active output), the remote
    // seek MUST replicate immediately and update PlaybackState.position.
    sseController.add(
      SessionSseEvent(
        type: SessionSseEventType.state,
        serverNowMs: baseNowMs,
        session: SharedSession.fromJson(
          sessionJson(
            revision: 2,
            positionMs: 60000,
            lastCommandDeviceId: 'dev-remote',
          ),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(player.seekHistory.length, 1);
    expect(player.seekHistory.last.inMilliseconds, closeTo(60000, 200));
    expect(playback.state.position.inMilliseconds, closeTo(60000, 200));

    // 3) Immediate back-to-back remote seek to 120s (< 2.5s later) MUST also
    // replicate immediately, bypassing the drift-seek cooldown.
    sseController.add(
      SessionSseEvent(
        type: SessionSseEventType.state,
        serverNowMs: baseNowMs,
        session: SharedSession.fromJson(
          sessionJson(
            revision: 3,
            positionMs: 120000,
            lastCommandDeviceId: 'dev-remote',
          ),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(player.seekHistory.length, 2);
    expect(player.seekHistory.last.inMilliseconds, closeTo(120000, 200));
    expect(playback.state.position.inMilliseconds, closeTo(120000, 200));
  });
}
