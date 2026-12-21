import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

import '../helpers/fake_player_service.dart';

ServerConfig _onzokuServer() => const ServerConfig(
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
        OpenSubsonicExtension(name: 'transcodeOffset', versions: [1]),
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
      albumId: 'alb-1',
      duration: duration,
      suffix: 'flac',
      bitRate: 1411,
    );

Map<String, dynamic> _sessionJson({
  required String id,
  required int revision,
  required List<String> queue,
  int currentIndex = 0,
  bool playing = false,
  int positionMs = 0,
  int positionUpdatedAtMs = 1000000,
  bool shuffle = false,
  bool localOutputActive = true,
  bool remoteOutputActive = false,
}) => {
  'id': id,
  'name': 'Test Session',
  'ownerUsername': 'alice',
  'joinCode': 'ABC123',
  'allowOthers': true,
  'guestAccess': 'full_queue',
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'repeatMode': 'off',
  'shuffle': shuffle,
  'startAtMs': 0,
  'devices': [
    {
      'deviceId': 'dev-local',
      'username': 'alice',
      'name': 'Local Device',
      'platform': 'linux',
      'audioOutputs': [
        {'id': 'auto', 'name': 'System Default', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': localOutputActive,
      'volume': 1.0,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
    {
      'deviceId': 'dev-remote',
      'username': 'alice',
      'name': 'Remote Device',
      'platform': 'android',
      'audioOutputs': [
        {'id': 'auto', 'name': 'Phone Speaker', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': remoteOutputActive,
      'volume': 1.0,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
  ],
};

class _DelayedPlayingFakePlayer extends FakePlayerService {
  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> newSources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    // Keep playing=false during openPlaylist to simulate async engine state
    // emission (e.g. media_kit / just_audio stream latency).
    await super.openPlaylist(
      newSources,
      initialIndex: initialIndex,
      initialPosition: initialPosition,
      play: false,
    );
  }
}

class _RecordingVisualizerFakePlayer extends FakePlayerService {
  final List<bool> visualizerCalls = [];

  @override
  Future<void> setVisualizerEnabled(bool enabled) async {
    visualizerCalls.add(enabled);
    await super.setVisualizerEnabled(enabled);
  }
}

Map<String, dynamic> _soloSessionJson({
  required String id,
  required int revision,
  required List<String> queue,
  int currentIndex = 0,
  bool playing = false,
  int positionMs = 0,
  int positionUpdatedAtMs = 1000000,
  String lastCommandDeviceId = '',
}) => {
  'id': id,
  'name': 'Solo Session',
  'ownerUsername': 'alice',
  'joinCode': 'SOLO01',
  'allowOthers': false,
  'guestAccess': 'full_queue',
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'repeatMode': 'off',
  'shuffle': false,
  'startAtMs': 0,
  'lastCommandDeviceId': lastCommandDeviceId,
  'devices': [
    {
      'deviceId': 'dev-local',
      'username': 'alice',
      'name': 'Local Device',
      'platform': 'android',
      'audioOutputs': [
        {'id': 'auto', 'name': 'Phone Speaker', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': true,
      'volume': 1.0,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
  ],
};

void main() {
  group('Audio & shared session bugfix regressions', () {
    test(
      'Fix 10: SharedSessionController snapshot after ensureConnected(forceReconnect: true) forces reconcile even on same revision',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        var applyCount = 0;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {'id': id, 'title': 'Song $id', 'duration': 200},
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-reconcile',
                  revision: 5,
                  queue: ['t1'],
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-reconcile',
                  revision: 5,
                  queue: ['t1'],
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final server = _onzokuServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        ctrl.bindPlaybackBridge(
          onApplyRemoteSession: (
            session,
            tracks, {
            required estimatedServerNowMs,
            required isOutputActive,
            myDevice,
            primaryRemoteOutput,
            isExplicitSeek = false,
            isInitialJoin = false,
          }) async {
            applyCount++;
          },
          onSessionLeft: () {},
        );

        await ctrl.ensureAutoSessionStarted(
          queue: [_track('t1')],
          currentIndex: 0,
          playing: false,
          position: Duration.zero,
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );
        final snap5 = SharedSession.fromJson(
          _sessionJson(id: 'sess-reconcile', revision: 5, queue: ['t1']),
        );
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-reconcile',
            session: snap5,
            serverNowMs: 1000000,
          ),
        );
        final countBeforeReconnect = applyCount;
        expect(countBeforeReconnect, 0);

        // Simulate forced reconnect (sets _needsForceReconcile = true).
        ctrl.ensureConnected(forceReconnect: true);

        // Snapshot arrives with the SAME revision 5: must STILL force reconcile!
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-reconcile',
            session: snap5,
            serverNowMs: 1001000,
          ),
        );
        expect(applyCount, 1);

        ctrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Fix 4, 11, 12: playTracks sends playing=autoPlay, clearUpNext omits playing/positionMs, remote toggleShuffle sends trackIds & currentIndex',
      () async {
        final commands = <Map<String, dynamic>>[];
        final sseController = StreamController<SessionSseEvent>.broadcast();

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {'id': id, 'title': 'Song $id', 'duration': 200},
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-cmd',
                  revision: 1,
                  queue: ['t1', 't2', 't3'],
                  localOutputActive: true,
                  remoteOutputActive: false,
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            commands.add(body);
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-cmd',
                  revision: commands.length + 2,
                  queue:
                      (body['trackIds'] as List?)?.cast<String>() ??
                      ['t1', 't2', 't3'],
                  currentIndex: (body['currentIndex'] as int?) ?? 0,
                  localOutputActive: true,
                  remoteOutputActive: false,
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final server = _onzokuServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = _DelayedPlayingFakePlayer();
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        pb.attachSharedSession(sessCtrl);

        await sessCtrl.ensureAutoSessionStarted(
          queue: [_track('t1'), _track('t2'), _track('t3')],
          currentIndex: 0,
          playing: false,
          position: Duration.zero,
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );
        commands.clear();

        // Fix 4: playTracks with autoPlay: true sends playing: true even when
        // player.playing is still false asynchronously.
        await pb.playTracks(
          [_track('t1'), _track('t2'), _track('t3')],
          autoPlay: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final playCmd = commands.lastWhere((c) => c['command'] == 'setQueue');
        expect(playCmd['playing'], isTrue);

        // Fix 12 (local active session): clearUpNext omits playing & positionMs.
        commands.clear();
        await pb.clearUpNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final clearLocalCmd = commands.lastWhere(
          (c) => c['command'] == 'setQueue',
        );
        expect(clearLocalCmd.containsKey('playing'), isFalse);
        expect(clearLocalCmd.containsKey('positionMs'), isFalse);
        expect(clearLocalCmd['trackIds'], ['t1']);

        // Switch session to remote output so this device is remote-controlling.
        final remoteSess = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-cmd',
            revision: 50,
            queue: ['t1', 't2', 't3'],
            currentIndex: 0,
            localOutputActive: false,
            remoteOutputActive: true,
          ),
        );
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-cmd',
            session: remoteSess,
            serverNowMs: 1000000,
          ),
        );

        // Fix 11: remote-control toggleShuffle sends trackIds & currentIndex.
        commands.clear();
        await pb.toggleShuffle();
        final shuffleCmd = commands.lastWhere(
          (c) => c['command'] == 'setShuffle',
        );
        expect(shuffleCmd['shuffle'], isTrue);
        expect(shuffleCmd['trackIds'], isA<List<dynamic>>());
        expect((shuffleCmd['trackIds'] as List).length, 3);
        expect(shuffleCmd['currentIndex'], 0);

        // Fix 12 (remote-control): clearUpNext omits playing & positionMs.
        commands.clear();
        await pb.clearUpNext();
        final clearRemoteCmd = commands.lastWhere(
          (c) => c['command'] == 'setQueue',
        );
        expect(clearRemoteCmd.containsKey('playing'), isFalse);
        expect(clearRemoteCmd.containsKey('positionMs'), isFalse);

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Fix 5, 6 & 13: Transcoded shared session loads with timeOffset up front without double-load or sub-second drift seek loop, and trackChanged while paused passes play: false',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {
                    'id': id,
                    'title': 'Song $id',
                    'duration': 240,
                    'suffix': 'flac',
                    'bitRate': 1411,
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/scrobble.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-tc',
                  revision: 1,
                  queue: ['t1', 't2'],
                  playing: true,
                  positionMs: 42500,
                  localOutputActive: true,
                  remoteOutputActive: true,
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final server = _onzokuServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = FakePlayerService();
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          // Use transcoded preset (192kbps opus) with transcodeOffset enabled.
          getQualityPreset: () => AudioQualityPreset.opus192,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => true,
        );
        pb.attachSharedSession(sessCtrl);

        await sessCtrl.ensureAutoSessionStarted(
          queue: [_track('t1'), _track('t2')],
          currentIndex: 0,
          playing: true,
          position: const Duration(milliseconds: 42500),
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );

        // Apply initial snapshot at 42.5s.
        final snap = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-tc',
            revision: 2,
            queue: ['t1', 't2'],
            playing: true,
            positionMs: 42500,
            positionUpdatedAtMs: 1000000,
            localOutputActive: true,
            remoteOutputActive: true,
          ),
        );
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-tc',
            session: snap,
            serverNowMs: 1000000,
          ),
        );

        // Must openPlaylist ONCE with startOffset == 42s (timeOffset=42 in URI),
        // and NOT call player.seek() afterwards.
        expect(player.openPlaylistCount, 1);
        expect(player.seekCount, 0);
        expect(player.sources.first.startOffset, const Duration(seconds: 42));
        expect(player.sources.first.uri, contains('timeOffset=42'));

        // Simulate a 600ms sub-second drift state update in multi-device sync:
        // must NOT seek or re-openPlaylist for transcoded streams!
        final driftUpdate = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-tc',
            revision: 3,
            queue: ['t1', 't2'],
            playing: true,
            positionMs: 42600,
            positionUpdatedAtMs: 1000000,
            localOutputActive: true,
            remoteOutputActive: true,
          ),
        );
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-tc',
            session: driftUpdate,
            serverNowMs: 1000000,
          ),
        );
        expect(player.openPlaylistCount, 1);
        expect(player.seekCount, 0);

        // Fix 6 & 13: trackChanged while paused passes play: false to jumpToIndex.
        final trackChangedPaused = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-tc',
            revision: 4,
            queue: ['t1', 't2'],
            currentIndex: 1,
            playing: false,
            positionMs: 0,
            positionUpdatedAtMs: 1000000,
            localOutputActive: true,
            remoteOutputActive: false,
          ),
        );
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-tc',
            session: trackChangedPaused,
            serverNowMs: 1000000,
          ),
        );
        expect(player.lastJumpPlay, isFalse);
        expect(player.playing, isFalse);

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'Fix 6: removeQueueItem on current track while paused passes play: false and stays paused',
      () async {
        final server = _onzokuServer();
        final player = FakePlayerService();
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );

        await pb.playTracks(
          [_track('t1'), _track('t2')],
          autoPlay: false,
        );
        expect(pb.state.playing, isFalse);

        await pb.removeQueueItem(0);
        expect(player.lastJumpPlay, isFalse);
        expect(player.playing, isFalse);
        expect(pb.state.currentTrack?.id, 't2');

        await pb.dispose();
      },
    );

    test(
      'playTracks(autoPlay: true) before player emits playing=true does NOT send pause to newly started shared session',
      () async {
        final commands = <Map<String, dynamic>>[];
        final sseController = StreamController<SessionSseEvent>.broadcast();

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _soloSessionJson(
                  id: 'sess-start-race',
                  revision: 1,
                  queue: ['t1', 't2'],
                  playing: true,
                  positionMs: 0,
                  lastCommandDeviceId: 'dev-local',
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            commands.add(body);
            return http.Response(
              jsonEncode({
                'session': _soloSessionJson(
                  id: 'sess-start-race',
                  revision: commands.length + 1,
                  queue: ['t1', 't2'],
                  playing: body['command'] != 'pause',
                  positionMs: 0,
                  lastCommandDeviceId: 'dev-local',
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final server = _onzokuServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = _DelayedPlayingFakePlayer();
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local',
          platform: 'android',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        pb.attachSharedSession(sessCtrl);

        // Start playback when no session exists yet; _DelayedPlayingFakePlayer
        // keeps playing=false while ensureAutoSessionStarted completes.
        await pb.playTracks(
          [_track('t1'), _track('t2')],
          autoPlay: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(sessCtrl.state.isInSession, isTrue);
        expect(
          commands.where((c) => c['command'] == 'pause'),
          isEmpty,
        );

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'forceReconnect SSE snapshot with playing=false & positionMs=0 on solo session does NOT pause or reset active local playback',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {'id': id, 'title': 'Song $id', 'duration': 240},
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _soloSessionJson(
                  id: 'sess-solo-reconnect',
                  revision: 1,
                  queue: ['t1'],
                  playing: true,
                  positionMs: 0,
                  lastCommandDeviceId: 'dev-local',
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            return http.Response(
              jsonEncode({
                'session': _soloSessionJson(
                  id: 'sess-solo-reconnect',
                  revision: 1,
                  queue: ['t1'],
                  playing: true,
                  positionMs: 45000,
                  lastCommandDeviceId: 'dev-local',
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final server = _onzokuServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = FakePlayerService();
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local',
          platform: 'android',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        pb.attachSharedSession(sessCtrl);

        await pb.playTracks([_track('t1')], autoPlay: true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(sessCtrl.state.isInSession, isTrue);

        // Simulate active playback at 0:45.
        player.simulatePosition(const Duration(seconds: 45));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(pb.state.playing, isTrue);
        expect(pb.state.position, const Duration(seconds: 45));
        final seeksBefore = player.seekCount;

        // Simulate mobile app resume / network switch forcing SSE reconnect.
        sessCtrl.ensureConnected(forceReconnect: true);

        // Stale solo snapshot arrives with playing=false, positionMs=0 (same rev).
        final staleSnap1 = SharedSession.fromJson(
          _soloSessionJson(
            id: 'sess-solo-reconnect',
            revision: 1,
            queue: ['t1'],
            playing: false,
            positionMs: 0,
            lastCommandDeviceId: 'dev-local',
          ),
        );
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-solo-reconnect',
            session: staleSnap1,
            serverNowMs: 1045000,
          ),
        );

        expect(player.playing, isTrue);
        expect(pb.state.playing, isTrue);
        expect(player.seekCount, seeksBefore);
        expect(pb.state.position, const Duration(seconds: 45));

        // Even with a higher revision from the same device on reconnect,
        // solo session must not clobber active local playback.
        sessCtrl.ensureConnected(forceReconnect: true);
        final staleSnap2 = SharedSession.fromJson(
          _soloSessionJson(
            id: 'sess-solo-reconnect',
            revision: 2,
            queue: ['t1'],
            playing: false,
            positionMs: 0,
            lastCommandDeviceId: 'dev-local',
          ),
        );
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-solo-reconnect',
            session: staleSnap2,
            serverNowMs: 1046000,
          ),
        );

        expect(player.playing, isTrue);
        expect(pb.state.playing, isTrue);
        expect(player.seekCount, seeksBefore);
        expect(pb.state.position, const Duration(seconds: 45));

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'releaseVisualizer followed by acquireVisualizer within 250ms does NOT disable visualizer',
      () async {
        final server = _onzokuServer();
        final player = _RecordingVisualizerFakePlayer();
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );

        await pb.acquireVisualizer();
        expect(player.visualizerCalls, [true]);

        await pb.releaseVisualizer();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await pb.acquireVisualizer();
        await Future<void>.delayed(const Duration(milliseconds: 300));

        // Must never have called setVisualizerEnabled(false) or re-enabled.
        expect(player.visualizerCalls, [true]);

        // Releasing without re-acquiring disables after the 250ms debounce.
        await pb.releaseVisualizer();
        expect(player.visualizerCalls, [true]);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(player.visualizerCalls, [true, false]);

        await pb.dispose();
      },
    );
  });
}
