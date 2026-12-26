import 'dart:async';
import 'dart:convert';
import 'dart:math';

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

ServerConfig _onzokuServer() => const ServerConfig(
  id: 'srv-torture',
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

SharedSession _makeSession({
  required int revision,
  required List<String> queue,
  required int currentIndex,
  required bool playing,
  required int positionMs,
  required int positionUpdatedAtMs,
  int startAtMs = 0,
  int seekRevision = 0,
  required bool shuffle,
  required String repeatMode,
  bool isOutputActive = true,
  bool multiDevice = false,
  String lastCommandDeviceId = '',
}) => SharedSession(
  id: 'sess-torture',
  name: 'Linux Desktop',
  ownerUsername: 'alice',
  joinCode: 'TRT123',
  allowOthers: true,
  revision: revision,
  queue: queue,
  currentIndex: currentIndex,
  playing: playing,
  positionMs: positionMs,
  positionUpdatedAtMs: positionUpdatedAtMs,
  startAtMs: startAtMs,
  seekRevision: seekRevision,
  shuffle: shuffle,
  repeatMode: repeatMode,
  lastCommandDeviceId: lastCommandDeviceId,
  devices: [
    SessionDevice(
      deviceId: 'dev-local',
      name: 'Linux Desktop',
      platform: 'linux',
      username: 'alice',
      activeOutputId: 'auto',
      isOutputActive: isOutputActive,
      volume: 1.0,
      lastSeenMs: positionUpdatedAtMs,
    ),
    if (multiDevice)
      SessionDevice(
        deviceId: 'dev-peer',
        name: 'Phone',
        platform: 'android',
        username: 'bob',
        activeOutputId: 'auto',
        isOutputActive: true,
        volume: 1.0,
        lastSeenMs: positionUpdatedAtMs,
      ),
  ],
  createdAtMs: 900000,
  updatedAtMs: positionUpdatedAtMs,
);

Map<String, dynamic> _sessionToJson(SharedSession s) => {
  'id': s.id,
  'name': s.name,
  'ownerUsername': s.ownerUsername,
  'joinCode': s.joinCode,
  'allowOthers': s.allowOthers,
  'revision': s.revision,
  'queue': s.queue,
  'currentIndex': s.currentIndex,
  'playing': s.playing,
  'positionMs': s.positionMs,
  'positionUpdatedAtMs': s.positionUpdatedAtMs,
  'startAtMs': s.startAtMs,
  'seekRevision': s.seekRevision,
  'shuffle': s.shuffle,
  'repeatMode': s.repeatMode,
  'devices': [
    for (final d in s.devices)
      {
        'deviceId': d.deviceId,
        'name': d.name,
        'platform': d.platform,
        'username': d.username,
        'audioOutputs': <Map<String, dynamic>>[],
        'activeOutputId': d.activeOutputId,
        'isOutputActive': d.isOutputActive,
        'volume': d.volume,
        'lastSeenMs': d.lastSeenMs,
      },
  ],
  'createdAtMs': s.createdAtMs,
  'updatedAtMs': s.updatedAtMs,
};

class _FakePlayerService
    with NoOpDualDeckCrossfadeMixin
    implements PlayerService {
  final _playingCtrl = StreamController<bool>.broadcast();
  final _positionCtrl = StreamController<Duration>.broadcast();
  final _durationCtrl = StreamController<Duration>.broadcast();
  final _bufferCtrl = StreamController<Duration>.broadcast();
  final _bufferingCtrl = StreamController<bool>.broadcast();
  final _indexCtrl = StreamController<EngineIndexEvent>.broadcast();
  final _completedCtrl = StreamController<bool>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _bitrateCtrl = StreamController<double?>.broadcast();
  final _vizCtrl = StreamController<List<double>>.broadcast();
  final _devicesCtrl = StreamController<List<AudioOutputDevice>>.broadcast();

  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(seconds: 240);
  int _index = 0;
  double _volume = 1.0;
  double playbackSpeed = 1.0;
  final List<double> speedHistory = [];
  RepeatMode _repeatMode = RepeatMode.off;
  final List<Duration> seekHistory = [];
  int pauseCount = 0;

  @override
  Stream<bool> get playingStream => _playingCtrl.stream;
  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;
  @override
  Stream<Duration> get durationStream => _durationCtrl.stream;
  @override
  Stream<Duration> get bufferStream => _bufferCtrl.stream;
  @override
  Stream<bool> get bufferingStream => _bufferingCtrl.stream;
  @override
  Stream<EngineIndexEvent> get indexStream => _indexCtrl.stream;
  @override
  Stream<bool> get completedStream => _completedCtrl.stream;
  @override
  Stream<String> get errorStream => _errorCtrl.stream;
  @override
  Stream<double?> get audioBitrateStream => _bitrateCtrl.stream;
  @override
  Stream<List<double>> get visualizerBandsStream => _vizCtrl.stream;
  @override
  List<AudioOutputDevice> get audioDevices => const [AudioOutputDevice.auto];
  @override
  Stream<List<AudioOutputDevice>> get audioDevicesStream => _devicesCtrl.stream;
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
  Duration get buffer => _duration;
  @override
  bool get buffering => false;
  @override
  int get currentIndex => _index;
  @override
  double get volume => _volume;
  @override
  bool get isStreamSeekable => true;

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    _index = initialIndex;
    _position = initialPosition.isNegative ? Duration.zero : initialPosition;
    _duration = const Duration(seconds: 240);
    _playing = play;
    _playingCtrl.add(_playing);
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) async {}
  @override
  Future<void> appendSources(List<PlaybackTrackSource> sources) async {}
  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) async {}
  @override
  Future<void> insertSources(
    int index,
    List<PlaybackTrackSource> sources,
  ) async {}
  @override
  Future<void> removeSourceAt(int index) async {}
  @override
  Future<void> moveSource(int oldIndex, int targetIndex) async {}
  @override
  Future<void> clearAfter(int index) async {}
  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) async {}
  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) async {
    _index = nextCurrentIndex;
  }

  @override
  Future<bool> handoffActivePlaylist(
    List<PlaybackTrackSource> sources, {
    required int initialIndex,
    required Duration streamPosition,
    Duration? handoffAt,
    bool play = true,
    bool Function()? isCancelled,
  }) async => false;

  @override
  Future<void> jumpToIndex(int index, {bool? play}) async {
    await Future<void>.delayed(const Duration(milliseconds: 3));
    _index = index;
    _position = Duration.zero;
    if (play != null) {
      _playing = play;
      _playingCtrl.add(play);
    }
  }

  @override
  Future<void> play() async {
    _playing = true;
    _playingCtrl.add(true);
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    _playing = false;
    _playingCtrl.add(false);
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _position = Duration.zero;
    _playingCtrl.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    _position = position;
    seekHistory.add(position);
    _positionCtrl.add(position);
  }

  @override
  Future<void> setVolume(double volume01) async {
    _volume = volume01;
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    _repeatMode = mode;
  }

  @override
  void setCurrentTrackStarred(bool starred) {}

  @override
  void setShuffleModeEnabled(bool enabled) {}

  RepeatMode get repeatMode => _repeatMode;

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
  Future<void> setPlaybackSpeed(double speed) async {
    playbackSpeed = speed;
    speedHistory.add(speed);
  }
  @override
  Future<void> setVisualizerEnabled(bool enabled) async {}
  @override
  void bindMediaControls({
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {}

  @override
  Future<void> dispose() async {
    await _playingCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _bufferCtrl.close();
    await _bufferingCtrl.close();
    await _indexCtrl.close();
    await _completedCtrl.close();
    await _errorCtrl.close();
    await _bitrateCtrl.close();
    await _vizCtrl.close();
    await _devicesCtrl.close();
  }
}

void main() {
  group('Session Sync Torture Tests', () {
    test(
      '50+ rapid burst & out-of-order SSE events serialize cleanly with max concurrency == 1 and 100% convergence',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        final initialSession = _makeSession(
          revision: 1,
          queue: const ['t1', 't2', 't3'],
          currentIndex: 0,
          playing: true,
          positionMs: 1000,
          positionUpdatedAtMs: 1000000,
          shuffle: false,
          repeatMode: 'off',
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );

        // Pre-seed track cache so track resolution does not depend on network.
        ctrl.cacheTracks([
          for (var i = 1; i <= 10; i++)
            Track(id: 't$i', title: 'Track $i', duration: 240),
        ]);

        var activeApplies = 0;
        var maxConcurrentApplies = 0;
        SharedSession? lastAppliedSession;
        List<String> lastAppliedQueue = const [];

        ctrl.bindPlaybackBridge(
          onApplyRemoteSession: (
            session,
            resolvedTracks, {
            required estimatedServerNowMs,
            required isOutputActive,
            myDevice,
            primaryRemoteOutput,
            isExplicitSeek = false,
            isInitialJoin = false,
          }) async {
            activeApplies++;
            maxConcurrentApplies = max(maxConcurrentApplies, activeApplies);
            // Simulated async player delay (e.g. openPlaylist / seek latency).
            await Future<void>.delayed(const Duration(milliseconds: 6));
            lastAppliedSession = session;
            lastAppliedQueue = [for (final t in resolvedTracks) t.id];
            activeApplies--;
          },
          onSessionLeft: () {},
        );

        final joined = await ctrl.joinSession(joinCode: 'TRT123');
        expect(joined, isTrue);

        // Build 60 rapid mutations: play, pause, seek, jump, setQueue,
        // setShuffle, setRepeat, ending in a deterministic paused seek state.
        final events = <SharedSession>[];
        var queue = ['t1', 't2', 't3'];
        var idx = 0;
        var playing = true;
        var posMs = 1000;
        var shuffle = false;
        var repeatMode = 'off';

        for (var rev = 2; rev <= 60; rev++) {
          switch (rev % 7) {
            case 0:
              playing = !playing;
            case 1:
              posMs = (rev * 1337) % 180000;
            case 2:
              idx = rev % queue.length;
              posMs = 0;
            case 3:
              queue = ['t${(rev % 5) + 1}', 't${((rev + 1) % 5) + 1}', 't8', 't9'];
              idx = idx.clamp(0, queue.length - 1);
            case 4:
              shuffle = !shuffle;
            case 5:
              repeatMode = const ['off', 'one', 'all'][rev % 3];
            case 6:
              // Paused seek
              playing = false;
              posMs = 42000 + rev * 50;
          }
          events.add(
            _makeSession(
              revision: rev,
              queue: List<String>.from(queue),
              currentIndex: idx,
              playing: playing,
              positionMs: posMs,
              positionUpdatedAtMs: 1000000 + rev * 10,
              shuffle: shuffle,
              repeatMode: repeatMode,
            ),
          );
        }

        // Final authoritative revision 61: paused seek to 98,500ms on track index 2.
        final finalSession = _makeSession(
          revision: 61,
          queue: const ['t4', 't5', 't6', 't7'],
          currentIndex: 2,
          playing: false,
          positionMs: 98500,
          positionUpdatedAtMs: 1005000,
          shuffle: true,
          repeatMode: 'all',
        );

        // Introduce deliberate out-of-order swaps in the middle of the burst.
        final burst = <SharedSession>[...events];
        for (var i = 5; i < burst.length - 3; i += 6) {
          final tmp = burst[i];
          burst[i] = burst[i + 2];
          burst[i + 2] = tmp;
        }
        // Append final revision, plus a stale out-of-order revision 58 AFTER it!
        burst.add(finalSession);
        burst.add(events[56]); // stale rev 58 arriving late

        // Fire all 61 events rapidly without awaiting between them.
        final futures = <Future<void>>[
          for (final s in burst)
            ctrl.handleSseEvent(
              SessionSseEvent(
                type: SessionSseEventType.state,
                session: s,
                serverNowMs: s.positionUpdatedAtMs,
              ),
            ),
        ];
        await Future.wait(futures);
        // Allow any trailing microtasks / loop iterations to settle.
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(maxConcurrentApplies, 1);
        expect(activeApplies, 0);
        expect(lastAppliedSession, isNotNull);
        expect(lastAppliedSession!.revision, 61);
        expect(lastAppliedQueue, const ['t4', 't5', 't6', 't7']);
        expect(lastAppliedSession!.currentIndex, 2);
        expect(lastAppliedSession!.playing, isFalse);
        expect(lastAppliedSession!.shuffle, isTrue);
        expect(lastAppliedSession!.repeatMode, 'all');
        expect(lastAppliedSession!.positionMs, 98500);

        ctrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'NTP-style min-RTT clock offset ignores 900ms lag spike in favor of 20ms RTT sample',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();

        // Simulate local clock being 250ms BEHIND true server clock (true offset = +250ms).
        var fakeLocalNowMs = 1000000;
        var callCount = 0;

        final mockHttp = MockClient((req) async {
          callCount++;
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            // Fast 20ms RTT: start=1000000, server processes at midpoint (1000010 + 250 = 1000260), end=1000020.
            // sampleOffset = 1000260 - (1000000 + 10) = +250ms, rtt = 20ms.
            final serverNow = fakeLocalNowMs + 10 + 250;
            fakeLocalNowMs += 20;
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(
                  _makeSession(
                    revision: 1,
                    queue: const ['t1'],
                    currentIndex: 0,
                    playing: true,
                    positionMs: 0,
                    positionUpdatedAtMs: serverNow,
                    shuffle: false,
                    repeatMode: 'off',
                  ),
                ),
                'serverNowMs': serverNow,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            // Huge asymmetric 900ms lag spike: request takes 850ms to reach server, 50ms back.
            // Server timestamp is near the end: start + 850 + 250, end = start + 900.
            // Naive offset = (start + 1100) - (start + 450) = +650ms (400ms wrong!), rtt = 900ms.
            final serverNow = fakeLocalNowMs + 850 + 250;
            fakeLocalNowMs += 900;
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(
                  _makeSession(
                    revision: callCount,
                    queue: const ['t1'],
                    currentIndex: 0,
                    playing: true,
                    positionMs: 5000,
                    positionUpdatedAtMs: serverNow,
                    shuffle: false,
                    repeatMode: 'off',
                  ),
                ),
                'serverNowMs': serverNow,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => fakeLocalNowMs,
          openEvents: (_, _, _) => sseController.stream,
        );

        await ctrl.ensureAutoSessionStarted(
          queue: const [Track(id: 't1', title: 'Track 1', duration: 240)],
          currentIndex: 0,
          playing: true,
          position: Duration.zero,
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );
        expect(ctrl.state.serverClockOffsetMs, 250);

        // Send command experiencing a 900ms lag spike -> min-RTT (20ms) must win!
        await ctrl.sendCommand('seek', positionMs: 5000);
        expect(ctrl.state.serverClockOffsetMs, 250);

        // SSE ping with noisy clock should not override HTTP min-RTT sample.
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.ping,
            serverNowMs: fakeLocalNowMs + 1200,
          ),
        );
        expect(ctrl.state.serverClockOffsetMs, 250);

        ctrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'PlaybackController reconciles paused seek position accurately when both local and session are paused',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        final player = _FakePlayerService();

        final initialSession = _makeSession(
          revision: 1,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 10000,
          positionUpdatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          shuffle: false,
          repeatMode: 'off',
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': DateTime.now().toUtc().millisecondsSinceEpoch,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          openEvents: (_, _, _) => sseController.stream,
        );
        sessionCtrl.cacheTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 240),
          Track(id: 't2', title: 'Track 2', duration: 240),
        ]);

        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        playback.attachSharedSession(sessionCtrl);

        await sessionCtrl.joinSession(joinCode: 'TRT123');
        expect(player.playing, isFalse);
        expect(player.position, const Duration(seconds: 10));

        // Remote paused seek to 65 seconds.
        final pausedSeekSession = _makeSession(
          revision: 2,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 65000,
          positionUpdatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          shuffle: false,
          repeatMode: 'off',
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: pausedSeekSession,
            serverNowMs: pausedSeekSession.positionUpdatedAtMs,
          ),
        );

        expect(player.playing, isFalse);
        expect(player.position, const Duration(seconds: 65));
        expect(playback.state.position, const Duration(seconds: 65));

        await playback.dispose();
        await player.dispose();
        sessionCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Heartbeat receiving SubsonicException 70 closes dead session cleanly',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        var leftCalled = false;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(
                  _makeSession(
                    revision: 1,
                    queue: const ['t1'],
                    currentIndex: 0,
                    playing: true,
                    positionMs: 0,
                    positionUpdatedAtMs: 1000000,
                    shuffle: false,
                    repeatMode: 'off',
                  ),
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'failed',
                  'error': {'code': 70, 'message': 'Session not found'},
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        ctrl.bindPlaybackBridge(
          onApplyRemoteSession: (
            session,
            resolvedTracks, {
            required estimatedServerNowMs,
            required isOutputActive,
            myDevice,
            primaryRemoteOutput,
            isExplicitSeek = false,
            isInitialJoin = false,
          }) async {},
          onSessionLeft: () => leftCalled = true,
        );

        await ctrl.ensureAutoSessionStarted(
          queue: const [Track(id: 't1', title: 'Track 1', duration: 240)],
          currentIndex: 0,
          playing: true,
          position: Duration.zero,
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );
        expect(ctrl.state.isInSession, isTrue);

        await ctrl.sendHeartbeat();
        expect(ctrl.state.isInSession, isFalse);
        expect(leftCalled, isTrue);

        ctrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'SharedSession.projectedPositionMs holds positionMs during startAtMs pre-roll and advances once startAtMs is reached',
      () {
        final json = _sessionToJson(
          _makeSession(
            revision: 3,
            queue: const ['t1'],
            currentIndex: 0,
            playing: true,
            positionMs: 12000,
            positionUpdatedAtMs: 1000000,
            startAtMs: 1000500,
            shuffle: false,
            repeatMode: 'off',
          ),
        );
        final parsed = SharedSession.fromJson(json);
        expect(parsed.startAtMs, 1000500);

        // Before startAtMs (pre-roll window): holds positionMs steady.
        expect(parsed.projectedPositionMs(nowMs: 1000100), 12000);
        expect(parsed.projectedPositionMs(nowMs: 1000499), 12000);

        // At and after startAtMs: advances from startAtMs anchor.
        expect(parsed.projectedPositionMs(nowMs: 1000500), 12000);
        expect(parsed.projectedPositionMs(nowMs: 1000850), 12350);

        // Paused session ignores startAtMs elapsed time.
        final paused = parsed.copyWith(playing: false);
        expect(paused.projectedPositionMs(nowMs: 1005000), 12000);

        // Fallback to positionUpdatedAtMs when startAtMs == 0.
        final legacy = parsed.copyWith(startAtMs: 0);
        expect(legacy.projectedPositionMs(nowMs: 1000400), 12400);
      },
    );

    test(
      'Scheduled start primes paused at positionMs and only plays once startAtMs is reached',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        final player = _FakePlayerService();
        final sentCommands = <String>[];

        final now0 = DateTime.now().toUtc().millisecondsSinceEpoch;
        final initialSession = _makeSession(
          revision: 1,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 5000,
          positionUpdatedAtMs: now0,
          shuffle: false,
          repeatMode: 'off',
          multiDevice: true,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': DateTime.now().toUtc().millisecondsSinceEpoch,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            sentCommands.add(body['command']?.toString() ?? '');
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': DateTime.now().toUtc().millisecondsSinceEpoch,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          openEvents: (_, _, _) => sseController.stream,
        );
        sessionCtrl.cacheTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 240),
          Track(id: 't2', title: 'Track 2', duration: 240),
        ]);

        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        playback.attachSharedSession(sessionCtrl);

        await sessionCtrl.joinSession(joinCode: 'TRT123');
        expect(player.playing, isFalse);

        // Snapshot arrives with playing: true and startAtMs = now + 200ms.
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        final scheduled = _makeSession(
          revision: 2,
          queue: const ['t1', 't2'],
          currentIndex: 1,
          playing: true,
          positionMs: 30000,
          positionUpdatedAtMs: now,
          startAtMs: now + 200,
          shuffle: false,
          repeatMode: 'off',
          multiDevice: true,
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: scheduled,
            serverNowMs: now,
          ),
        );

        // Immediately after apply: primed paused at track 1, 30s!
        expect(player.playing, isFalse);
        expect(player.currentIndex, 1);
        expect(player.position, const Duration(seconds: 30));

        // Wait past startAtMs -> player should now be playing without echoing commands.
        await Future<void>.delayed(const Duration(milliseconds: 260));
        expect(player.playing, isTrue);
        expect(sentCommands, isEmpty);

        await playback.dispose();
        await player.dispose();
        sessionCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Superseded scheduled start cancels pending timer and does NOT fire play',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        final player = _FakePlayerService();

        final now0 = DateTime.now().toUtc().millisecondsSinceEpoch;
        final initialSession = _makeSession(
          revision: 1,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 0,
          positionUpdatedAtMs: now0,
          shuffle: false,
          repeatMode: 'off',
          multiDevice: true,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': DateTime.now().toUtc().millisecondsSinceEpoch,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          openEvents: (_, _, _) => sseController.stream,
        );
        sessionCtrl.cacheTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 240),
          Track(id: 't2', title: 'Track 2', duration: 240),
        ]);

        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        playback.attachSharedSession(sessionCtrl);

        await sessionCtrl.joinSession(joinCode: 'TRT123');

        // Rev 2: scheduled play 250ms in the future.
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        final scheduled = _makeSession(
          revision: 2,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: true,
          positionMs: 15000,
          positionUpdatedAtMs: now,
          startAtMs: now + 250,
          shuffle: false,
          repeatMode: 'off',
          multiDevice: true,
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: scheduled,
            serverNowMs: now,
          ),
        );
        expect(player.playing, isFalse);

        // Rev 3 arrives 50ms later with playing: false (pause) -> must cancel Rev 2 timer.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final pausedRev = _makeSession(
          revision: 3,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 15000,
          positionUpdatedAtMs: now + 50,
          startAtMs: 0,
          shuffle: false,
          repeatMode: 'off',
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: pausedRev,
            serverNowMs: now + 50,
          ),
        );

        // Wait well past Rev 2's original startAtMs -> player must STILL be paused.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(player.playing, isFalse);

        await playback.dispose();
        await player.dispose();
        sessionCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Late arrival fallback starts immediately at projected position when startAtMs is in the past',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        final player = _FakePlayerService();

        final now0 = DateTime.now().toUtc().millisecondsSinceEpoch;
        final initialSession = _makeSession(
          revision: 1,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 0,
          positionUpdatedAtMs: now0,
          shuffle: false,
          repeatMode: 'off',
          multiDevice: true,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': DateTime.now().toUtc().millisecondsSinceEpoch,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          openEvents: (_, _, _) => sseController.stream,
        );
        sessionCtrl.cacheTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 240),
          Track(id: 't2', title: 'Track 2', duration: 240),
        ]);

        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        playback.attachSharedSession(sessionCtrl);

        await sessionCtrl.joinSession(joinCode: 'TRT123');
        expect(player.playing, isFalse);

        // Rev 2 arrives late: startAtMs was 1500ms ago.
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        final lateSession = _makeSession(
          revision: 2,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: true,
          positionMs: 20000,
          positionUpdatedAtMs: now - 1800,
          startAtMs: now - 1500,
          shuffle: false,
          repeatMode: 'off',
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: lateSession,
            serverNowMs: now,
          ),
        );

        // Should start immediately and seek to ~21500ms (20000 + 1500).
        expect(player.playing, isTrue);
        expect(
          player.position.inMilliseconds,
          closeTo(21500, 150),
        );

        await playback.dispose();
        await player.dispose();
        sessionCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Heartbeat reports measured min-RTT (rttMs) to server for adaptive pre-roll',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        var fakeLocalNowMs = 2000000;
        Map<String, dynamic>? lastHeartbeatBody;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            final serverNow = fakeLocalNowMs + 22;
            fakeLocalNowMs += 44; // 44ms RTT
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(
                  _makeSession(
                    revision: 1,
                    queue: const ['t1'],
                    currentIndex: 0,
                    playing: true,
                    positionMs: 0,
                    positionUpdatedAtMs: serverNow,
                    shuffle: false,
                    repeatMode: 'off',
                  ),
                ),
                'serverNowMs': serverNow,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['command'] == 'heartbeat') {
              lastHeartbeatBody = body;
            }
            final serverNow = fakeLocalNowMs + 20;
            fakeLocalNowMs += 40;
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(
                  _makeSession(
                    revision: 1,
                    queue: const ['t1'],
                    currentIndex: 0,
                    playing: true,
                    positionMs: 0,
                    positionUpdatedAtMs: serverNow,
                    shuffle: false,
                    repeatMode: 'off',
                  ),
                ),
                'serverNowMs': serverNow,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => fakeLocalNowMs,
          openEvents: (_, _, _) => sseController.stream,
        );

        await ctrl.ensureAutoSessionStarted(
          queue: const [Track(id: 't1', title: 'Track 1', duration: 240)],
          currentIndex: 0,
          playing: true,
          position: Duration.zero,
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );
        expect(ctrl.lastMeasuredRttMs, 44);

        await ctrl.sendHeartbeat();
        expect(lastHeartbeatBody, isNotNull);
        expect(lastHeartbeatBody!['rttMs'], 44);
        // After heartbeat with 40ms RTT, min-RTT updates to 40ms.
        expect(ctrl.lastMeasuredRttMs, 40);

        ctrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'locks playback speed to 1.0x when multi-device session has totalListenerCount > 1 and restores user speed on drop/leave',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final server = _onzokuServer();
        final player = _FakePlayerService();

        SharedSession buildSession({
          required int revision,
          required List<SessionDevice> devices,
        }) => SharedSession(
          id: 'sess-speed-lock',
          name: 'Living Room',
          ownerUsername: 'alice',
          joinCode: 'SPD123',
          allowOthers: true,
          revision: revision,
          queue: const ['t1', 't2'],
          currentIndex: 0,
          playing: true,
          positionMs: 1000,
          positionUpdatedAtMs: 1000000,
          shuffle: false,
          repeatMode: 'off',
          devices: devices,
          createdAtMs: 900000,
          updatedAtMs: 1000000,
        );

        const localDev = SessionDevice(
          deviceId: 'dev-local',
          name: 'Linux Desktop',
          platform: 'linux',
          username: 'alice',
          activeOutputId: 'auto',
          isOutputActive: true,
          volume: 1.0,
          lastSeenMs: 1000000,
        );
        const peerDev = SessionDevice(
          deviceId: 'dev-phone',
          name: 'Phone',
          platform: 'android',
          username: 'bob',
          activeOutputId: 'auto',
          isOutputActive: true,
          volume: 1.0,
          lastSeenMs: 1000000,
        );

        final soloSession = buildSession(revision: 1, devices: const [localDev]);
        final multiSession = buildSession(
          revision: 2,
          devices: const [localDev, peerDev],
        );
        final backToSoloSession = buildSession(
          revision: 3,
          devices: const [localDev],
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(soloSession),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/leave')) {
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response('{}', 404);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        sessionCtrl.cacheTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 240),
          Track(id: 't2', title: 'Track 2', duration: 240),
        ]);

        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        playback.attachSharedSession(sessionCtrl);

        // User chooses 1.5x speed before joining.
        await playback.setPlaybackSpeed(1.5);
        expect(playback.playbackSpeed, closeTo(1.5, 0.001));
        expect(playback.isPlaybackSpeedLockedBySession, isFalse);
        expect(player.playbackSpeed, closeTo(1.5, 0.001));

        // Join solo session (totalListenerCount == 1): speed remains 1.5x.
        final joined = await sessionCtrl.joinSession(joinCode: 'SPD123');
        expect(joined, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(playback.isPlaybackSpeedLockedBySession, isFalse);
        expect(playback.playbackSpeed, closeTo(1.5, 0.001));
        expect(player.playbackSpeed, closeTo(1.5, 0.001));

        // Second device joins (totalListenerCount == 2): locked to 1.0x!
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: multiSession,
            serverNowMs: 1000050,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(playback.isPlaybackSpeedLockedBySession, isTrue);
        expect(playback.playbackSpeed, closeTo(1.0, 0.001));
        expect(player.playbackSpeed, closeTo(1.0, 0.001));

        // Attempting to change speed while locked is ignored and does not clobber saved user speed.
        await playback.setPlaybackSpeed(2.0);
        expect(playback.isPlaybackSpeedLockedBySession, isTrue);
        expect(playback.playbackSpeed, closeTo(1.0, 0.001));
        expect(player.playbackSpeed, closeTo(1.0, 0.001));

        // Peer leaves (totalListenerCount drops back to 1): restores saved 1.5x speed!
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: backToSoloSession,
            serverNowMs: 1000100,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(playback.isPlaybackSpeedLockedBySession, isFalse);
        expect(playback.playbackSpeed, closeTo(1.5, 0.001));
        expect(player.playbackSpeed, closeTo(1.5, 0.001));

        // Peer re-joins (locked to 1.0x), then local device leaves session -> restores 1.5x!
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: buildSession(
              revision: 4,
              devices: const [localDev, peerDev],
            ),
            serverNowMs: 1000150,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(playback.isPlaybackSpeedLockedBySession, isTrue);
        expect(player.playbackSpeed, closeTo(1.0, 0.001));

        await sessionCtrl.leaveSession();
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(playback.isPlaybackSpeedLockedBySession, isFalse);
        expect(playback.playbackSpeed, closeTo(1.5, 0.001));
        expect(player.playbackSpeed, closeTo(1.5, 0.001));

        await playback.dispose();
        sessionCtrl.dispose();
        await player.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Mid-song drift/heartbeat/queue snapshots on same playing track do NOT seek or pause; explicit seek DOES reposition; track change resyncs cleanly at song start',
      () async {
        final server = _onzokuServer();
        final sseController = StreamController<SessionSseEvent>.broadcast();
        const baseNow = 2000000;
        var currentNow = baseNow;

        final initialSession = _makeSession(
          revision: 1,
          queue: const ['t1', 't2', 't3'],
          currentIndex: 0,
          playing: true,
          positionMs: 30000,
          positionUpdatedAtMs: baseNow,
          seekRevision: 0,
          shuffle: false,
          repeatMode: 'off',
          isOutputActive: true,
          multiDevice: true,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionToJson(initialSession),
                'serverNowMs': currentNow,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {'id': id, 'title': 'Track $id', 'duration': 240},
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = _FakePlayerService();
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => currentNow,
          openEvents: (_, _, _) => sseController.stream,
        );
        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        playback.attachSharedSession(sessionCtrl);

        // 1. Initial join syncs to session position (30s) and starts playing.
        final joined = await sessionCtrl.joinSession(joinCode: 'TRT123');
        expect(joined, isTrue);
        expect(player.playing, isTrue);
        expect(player.position, const Duration(milliseconds: 30000));
        final seeksAfterJoin = player.seekHistory.length;
        final pausesAfterJoin = player.pauseCount;

        // 2. Routine mid-song drift snapshot (e.g. peer heartbeat/join/refresh)
        // on the SAME track with 5s local player drift and unchanged seekRevision
        // must NOT seek or pause local playback!
        currentNow = baseNow + 5000;
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _makeSession(
              revision: 2,
              queue: const ['t1', 't2', 't3'],
              currentIndex: 0,
              playing: true,
              positionMs: 35000, // 5s ahead of local player's 30s position
              positionUpdatedAtMs: currentNow,
              seekRevision: 0,
              shuffle: false,
              repeatMode: 'off',
              isOutputActive: true,
              multiDevice: true,
              lastCommandDeviceId: 'dev-peer',
            ),
            serverNowMs: currentNow,
          ),
        );
        expect(player.playing, isTrue);
        expect(player.pauseCount, pausesAfterJoin);
        expect(player.seekHistory.length, seeksAfterJoin);

        // Routine queue addition around the currently playing track also must NOT seek or pause.
        currentNow = baseNow + 7000;
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _makeSession(
              revision: 3,
              queue: const ['t1', 't2', 't3', 't4'],
              currentIndex: 0,
              playing: true,
              positionMs: 37000,
              positionUpdatedAtMs: currentNow,
              seekRevision: 0,
              shuffle: false,
              repeatMode: 'off',
              isOutputActive: true,
              multiDevice: true,
              lastCommandDeviceId: 'dev-peer',
            ),
            serverNowMs: currentNow,
          ),
        );
        expect(player.playing, isTrue);
        expect(player.pauseCount, pausesAfterJoin);
        expect(player.seekHistory.length, seeksAfterJoin);

        // 3. Explicit user seek (seekRevision increments 0 -> 1) DOES reposition
        // active playback immediately without pausing!
        currentNow = baseNow + 9000;
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _makeSession(
              revision: 4,
              queue: const ['t1', 't2', 't3', 't4'],
              currentIndex: 0,
              playing: true,
              positionMs: 95000,
              positionUpdatedAtMs: currentNow,
              seekRevision: 1,
              shuffle: false,
              repeatMode: 'off',
              isOutputActive: true,
              multiDevice: true,
              lastCommandDeviceId: 'dev-peer',
            ),
            serverNowMs: currentNow,
          ),
        );
        expect(player.playing, isTrue);
        expect(player.pauseCount, pausesAfterJoin);
        expect(player.seekHistory.length, seeksAfterJoin + 1);
        expect(player.position, const Duration(milliseconds: 95000));

        // Follow-up routine snapshot with same seekRevision == 1 must NOT re-seek.
        currentNow = baseNow + 12000;
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _makeSession(
              revision: 5,
              queue: const ['t1', 't2', 't3', 't4'],
              currentIndex: 0,
              playing: true,
              positionMs: 101000,
              positionUpdatedAtMs: currentNow,
              seekRevision: 1,
              shuffle: false,
              repeatMode: 'all',
              isOutputActive: true,
              multiDevice: true,
              lastCommandDeviceId: 'dev-peer',
            ),
            serverNowMs: currentNow,
          ),
        );
        expect(player.playing, isTrue);
        expect(player.pauseCount, pausesAfterJoin);
        expect(player.seekHistory.length, seeksAfterJoin + 1);

        // 4. Track transition (next -> index 1) resyncs cleanly at song start (0ms)
        // with scheduled startAtMs pre-roll so everyone starts the new track in lockstep.
        currentNow = baseNow + 15000;
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _makeSession(
              revision: 6,
              queue: const ['t1', 't2', 't3', 't4'],
              currentIndex: 1,
              playing: true,
              positionMs: 0,
              positionUpdatedAtMs: currentNow,
              startAtMs: currentNow + 120,
              seekRevision: 1,
              shuffle: false,
              repeatMode: 'all',
              isOutputActive: true,
              multiDevice: true,
              lastCommandDeviceId: 'dev-peer',
            ),
            serverNowMs: currentNow,
          ),
        );
        expect(player.currentIndex, 1);
        expect(player.position, Duration.zero);
        expect(player.playing, isFalse);

        // Once startAtMs elapses, playback begins cleanly from 0:00.
        currentNow = baseNow + 15150;
        await Future<void>.delayed(const Duration(milliseconds: 160));
        expect(player.playing, isTrue);
        expect(player.currentIndex, 1);
        expect(player.position, Duration.zero);

        // 5. Explicit pause and resume are still honored immediately.
        currentNow = baseNow + 20000;
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _makeSession(
              revision: 7,
              queue: const ['t1', 't2', 't3', 't4'],
              currentIndex: 1,
              playing: false,
              positionMs: 4800,
              positionUpdatedAtMs: currentNow,
              seekRevision: 1,
              shuffle: false,
              repeatMode: 'all',
              isOutputActive: true,
              multiDevice: true,
              lastCommandDeviceId: 'dev-peer',
            ),
            serverNowMs: currentNow,
          ),
        );
        expect(player.playing, isFalse);
        expect(player.position, const Duration(milliseconds: 4800));

        await playback.dispose();
        sessionCtrl.dispose();
        await player.dispose();
        await sseController.close();
        client.close();
      },
    );
  });
}
