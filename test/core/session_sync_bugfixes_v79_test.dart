import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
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
  String lastCommandDeviceId = '',
  bool localOutputActive = false,
  bool remoteOutputActive = true,
  double localVolume = 0.35,
  double remoteVolume = 1.0,
}) => {
  'id': id,
  'name': 'Test Session',
  'ownerUsername': 'alice',
  'joinCode': 'SYNC79',
  'allowOthers': true,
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
      'name': 'Desktop',
      'platform': 'linux',
      'audioOutputs': [
        {'id': 'auto', 'name': 'System Default', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': localOutputActive,
      'volume': localVolume,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
    {
      'deviceId': 'dev-remote',
      'username': 'alice',
      'name': 'Android',
      'platform': 'android',
      'audioOutputs': [
        {'id': 'auto', 'name': 'Phone Speaker', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': remoteOutputActive,
      'volume': remoteVolume,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
  ],
};

void main() {
  group('v0.0.79 Listen-Along sync, volume, and handoff regressions', () {
    test(
      'mobile_audio_player_service never awaits just_audio _player.play() (which blocks until pause/stop)',
      () {
        final source = File(
          'lib/core/audio/mobile_audio_player_service.dart',
        ).readAsStringSync();
        expect(
          RegExp(r'await\s+_player\.play\s*\(').hasMatch(source),
          isFalse,
          reason:
              'just_audio AudioPlayer.play() does not complete until playback '
              'pauses/stops/finishes; awaiting it deadlocks session sync.',
        );
      },
    );

    test(
      'restoreLocalQueueOnLaunch marks local player loaded and togglePlayPause starts auto-session without redundant reload',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final createdBodies = <Map<String, dynamic>>[];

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
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            createdBodies.add(body);
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-restored',
                  revision: 1,
                  queue: ['t1', 't2'],
                  currentIndex: 0,
                  playing: body['playing'] == true,
                  positionMs: (body['positionMs'] as num?)?.toInt() ?? 0,
                  lastCommandDeviceId: 'dev-local',
                  localOutputActive: true,
                  remoteOutputActive: false,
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
                  id: 'sess-restored',
                  revision: 2,
                  queue: ['t1', 't2'],
                  currentIndex: 0,
                  playing: true,
                  positionMs: 12000,
                  lastCommandDeviceId: 'dev-local',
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
        final player = FakePlayerService();
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Phone',
          platform: 'android',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        final savedQueueJson = jsonEncode({
          'serverId': server.id,
          'tracks': [_track('t1').toJson(), _track('t2').toJson()],
          'currentIndex': 0,
          'positionMs': 12000,
          'repeatMode': 'off',
        });
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          loadLocalQueueJson: () async => savedQueueJson,
        );
        pb.attachSharedSession(sessCtrl);

        final restored = await pb.restoreLocalQueueOnLaunch();
        expect(restored, isTrue);
        final opensAfterRestore = player.openPlaylistCount;
        expect(opensAfterRestore, 1);

        // Press play on the restored queue -> should immediately create a
        // playing auto-session and NOT reload the playlist when a peer joins.
        await pb.togglePlayPause();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(createdBodies, hasLength(1));
        expect(createdBodies.single['playing'], isTrue);
        expect(sessCtrl.state.isInSession, isTrue);

        // Simulate peer joining the session (same queue, revision bumped).
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-restored',
            session: SharedSession.fromJson(
              _sessionJson(
                id: 'sess-restored',
                revision: 3,
                queue: ['t1', 't2'],
                currentIndex: 0,
                playing: true,
                positionMs: 12500,
                lastCommandDeviceId: 'dev-remote',
                localOutputActive: true,
                remoteOutputActive: false,
              ),
            ),
            serverNowMs: 1000500,
          ),
        );

        expect(player.openPlaylistCount, opensAfterRestore);

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'joining remote session sends local volume, preserves it across remote control & Listen Here, applies explicit remote setDeviceVolume, and restores on leave',
      () async {
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final joinBodies = <Map<String, dynamic>>[];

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
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            joinBodies.add(body);
            // Intentionally return server localVolume=1.0 (e.g. older server)
            // to verify client-side protection against unrelated commands too.
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-vol',
                  revision: 1,
                  queue: ['t1', 't2'],
                  currentIndex: 0,
                  playing: true,
                  positionMs: 15000,
                  lastCommandDeviceId: 'dev-remote',
                  localOutputActive: false,
                  remoteOutputActive: true,
                  localVolume: 1.0,
                  remoteVolume: 1.0,
                ),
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

        final server = _onzokuServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = FakePlayerService();
        late PlaybackController pb;
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          getVolume: () => pb.localVolume,
          deviceId: 'dev-local',
          deviceName: 'Desktop',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        pb.attachSharedSession(sessCtrl);

        // Set Desktop's local volume to 0.35 before joining Android's session.
        await pb.setVolume(0.35);
        expect(player.volume, closeTo(0.35, 0.001));
        expect(pb.localVolume, closeTo(0.35, 0.001));

        // Join Android's session (remote control mode).
        final joined = await sessCtrl.joinSession(sessionId: 'sess-vol');
        expect(joined, isTrue);
        expect(joinBodies, hasLength(1));
        expect((joinBodies.single['volume'] as num).toDouble(), closeTo(0.35, 0.001));

        // Remote-control UI shows Android's volume (1.0), but local player
        // volume and saved localVolume remain 0.35.
        expect(pb.state.volume, closeTo(1.0, 0.001));
        expect(pb.localVolume, closeTo(0.35, 0.001));
        expect(player.volume, closeTo(0.35, 0.001));

        // Enable local output ("Listen Here") while an unrelated remote play
        // command arrives with server localVolume still 1.0 -> must restore
        // local 0.35 and NOT blast volume to 1.0!
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-vol',
            session: SharedSession.fromJson(
              _sessionJson(
                id: 'sess-vol',
                revision: 2,
                queue: ['t1', 't2'],
                currentIndex: 0,
                playing: true,
                positionMs: 16000,
                lastCommandDeviceId: 'dev-remote',
                localOutputActive: true,
                remoteOutputActive: true,
                localVolume: 1.0,
                remoteVolume: 1.0,
              ),
            ),
            serverNowMs: 1001000,
          ),
        );
        expect(player.volume, closeTo(0.35, 0.001));
        expect(pb.state.volume, closeTo(0.35, 0.001));

        // Explicit remote setDeviceVolume changing localVolume from 1.0 -> 0.60
        // MUST apply to the local player.
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-vol',
            session: SharedSession.fromJson(
              _sessionJson(
                id: 'sess-vol',
                revision: 3,
                queue: ['t1', 't2'],
                currentIndex: 0,
                playing: true,
                positionMs: 17000,
                lastCommandDeviceId: 'dev-remote',
                localOutputActive: true,
                remoteOutputActive: true,
                localVolume: 0.60,
                remoteVolume: 1.0,
              ),
            ),
            serverNowMs: 1002000,
          ),
        );
        expect(player.volume, closeTo(0.60, 0.001));
        expect(pb.state.volume, closeTo(0.60, 0.001));

        // Return to remote-control mode (Android vol 1.0), then leave session:
        // leaving must restore Desktop's 0.60 volume.
        await sessCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-vol',
            session: SharedSession.fromJson(
              _sessionJson(
                id: 'sess-vol',
                revision: 4,
                queue: ['t1', 't2'],
                currentIndex: 0,
                playing: true,
                positionMs: 18000,
                lastCommandDeviceId: 'dev-remote',
                localOutputActive: false,
                remoteOutputActive: true,
                localVolume: 0.60,
                remoteVolume: 1.0,
              ),
            ),
            serverNowMs: 1003000,
          ),
        );
        expect(pb.state.volume, closeTo(1.0, 0.001));

        await sessCtrl.leaveSession();
        expect(pb.state.volume, closeTo(0.60, 0.001));
        expect(player.volume, closeTo(0.60, 0.001));

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );

    test(
      'leaving a remote-controlled same-account session and pressing play loads the session queue instead of stale local audio',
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
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-handoff',
                  revision: 1,
                  queue: ['s1', 's2'],
                  currentIndex: 1,
                  playing: true,
                  positionMs: 21000,
                  lastCommandDeviceId: 'dev-remote',
                  localOutputActive: false,
                  remoteOutputActive: true,
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/leave')) {
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-new-local',
                  revision: 1,
                  queue: ['s1', 's2'],
                  currentIndex: 1,
                  playing: true,
                  positionMs: 21000,
                  lastCommandDeviceId: 'dev-local',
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
        final player = FakePlayerService();
        final sessCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Desktop',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );
        final savedLocalQueueJson = jsonEncode({
          'serverId': server.id,
          'tracks': [_track('old1').toJson()],
          'currentIndex': 0,
          'positionMs': 5000,
          'repeatMode': 'off',
        });
        final pb = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          loadLocalQueueJson: () async => savedLocalQueueJson,
        );
        pb.attachSharedSession(sessCtrl);

        // Local player previously had stale track 'old1'.
        final restored = await pb.restoreLocalQueueOnLaunch();
        expect(restored, isTrue);
        expect(player.sources.map((s) => s.track.id).toList(), ['old1']);

        // Join Android's session ['s1', 's2'] at index 1, pos 21s (remote control).
        final joined = await sessCtrl.joinSession(sessionId: 'sess-handoff');
        expect(joined, isTrue);
        // Local player was paused without reloading the queue yet.
        expect(player.sources.map((s) => s.track.id).toList(), ['old1']);

        // Leave session (same-account handoff keeps ['s1', 's2'] in UI state).
        await sessCtrl.leaveSession();
        expect(
          pb.state.queue.items.map((item) => item.track.id).toList(),
          ['s1', 's2'],
        );
        expect(pb.state.queue.currentIndex, 1);

        // Press Play -> must load ['s1', 's2'] at index 1 & seek to ~21s!
        await pb.togglePlayPause();
        expect(player.sources.map((s) => s.track.id).toList(), ['s1', 's2']);
        expect(player.currentIndex, 1);
        expect(player.playing, isTrue);
        expect(player.position.inSeconds, closeTo(21, 1));

        await pb.dispose();
        sessCtrl.dispose();
        await sseController.close();
        client.close();
      },
    );
  });
}
