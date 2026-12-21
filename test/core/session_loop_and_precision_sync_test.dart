import 'dart:async';
import 'dart:convert';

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

ServerConfig _onzokuServer({String username = 'alice'}) => ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
      baseUrl: 'https://music.example.com',
      authMode: AuthMode.apiKey,
      username: username,
      credential: 'api-key-123',
      isActive: true,
      serverType: 'onzoku',
      extensions: const [
        OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
        OpenSubsonicExtension(name: 'transcodeOffset', versions: [1]),
        OpenSubsonicExtension(
          name: 'onzoku',
          versions: [1],
          capabilities: ['sharedSessions'],
        ),
      ],
    );

Track _track(String id, {int duration = 200, ReplayGainInfo? replayGain}) =>
    Track(
      id: id,
      title: 'Track $id',
      artist: 'Artist',
      album: 'Album',
      albumId: 'alb-1',
      duration: duration,
      suffix: 'flac',
      bitRate: 1411,
      replayGain: replayGain ?? const ReplayGainInfo(),
    );

Map<String, dynamic> _deviceJson({
  required String deviceId,
  required String username,
  required bool isOutputActive,
  required int lastSeenMs,
  String name = 'Device',
  String platform = 'linux',
}) => {
  'deviceId': deviceId,
  'username': username,
  'name': name,
  'platform': platform,
  'audioOutputs': [
    {'id': 'auto', 'name': 'System Default', 'isDefault': true},
  ],
  'activeOutputId': 'auto',
  'isOutputActive': isOutputActive,
  'volume': 1.0,
  'rttMs': 0,
  'lastSeenMs': lastSeenMs,
};

Map<String, dynamic> _multiDeviceSessionJson({
  required String id,
  required int revision,
  required List<String> queue,
  int currentIndex = 0,
  bool playing = true,
  int positionMs = 0,
  required int positionUpdatedAtMs,
  int startAtMs = 0,
  int seekRevision = 0,
  String repeatMode = 'off',
  String ownerUsername = 'alice',
  String guestAccess = 'full_queue',
  String lastCommandDeviceId = '',
  required List<Map<String, dynamic>> devices,
}) => {
  'id': id,
  'name': 'Loop & Sync Session',
  'ownerUsername': ownerUsername,
  'joinCode': 'LOOP89',
  'allowOthers': true,
  'guestAccess': guestAccess,
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'repeatMode': repeatMode,
  'shuffle': false,
  'startAtMs': startAtMs,
  'seekRevision': seekRevision,
  'lastCommandDeviceId': lastCommandDeviceId,
  'devices': devices,
};

SharedSessionController _makeSessionController({
  required ServerConfig server,
  required SubsonicClient subsonic,
  required String deviceId,
  required String deviceName,
  required String platform,
  required Stream<SessionSseEvent> sseStream,
}) => SharedSessionController(
      getClient: () => subsonic,
      getServer: () => server,
      isOnline: () => true,
      getAudioOutputs: () => const [],
      getActiveOutputId: () => 'auto',
      deviceId: deviceId,
      deviceName: deviceName,
      platform: platform,
      openEvents: (_, _, _) => sseStream,
    );

PlaybackController _makePlaybackController({
  required FakePlayerService player,
  required ServerConfig server,
  required SubsonicClient subsonic,
  required SharedSessionController session,
  ReplayGainMode replayGainMode = ReplayGainMode.off,
}) {
  final pb = PlaybackController(
    player: player,
    getServer: () => server,
    getClient: () => subsonic,
    getQualityPreset: () => AudioQualityPreset.max,
    getReplayGainMode: () => replayGainMode,
    getGaplessEnabled: () => true,
  );
  pb.attachSharedSession(session);
  return pb;
}

void main() {
  group('Loop mode Listen-Along sync (RepeatMode.one & RepeatMode.all)', () {
    test(
      'RepeatMode.one leader reports seek(0) on wrap while secondary defers and cancels fallback on SSE',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final leaderCommands = <Map<String, dynamic>>[];
        final secondaryCommands = <Map<String, dynamic>>[];
        final leaderSse = StreamController<SessionSseEvent>.broadcast();
        final secondarySse = StreamController<SessionSseEvent>.broadcast();

        final devices = [
          _deviceJson(
            deviceId: 'dev-a',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
            name: 'Desktop',
          ),
          _deviceJson(
            deviceId: 'dev-b',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
            name: 'Phone',
            platform: 'android',
          ),
        ];

        final initialSnap = _multiDeviceSessionJson(
          id: 'sess-rep1',
          revision: 1,
          queue: ['t1', 't2'],
          currentIndex: 0,
          playing: true,
          positionMs: 198000,
          positionUpdatedAtMs: now,
          repeatMode: 'one',
          devices: devices,
        );

        MockClient makeClient(List<Map<String, dynamic>> sentLog) =>
            MockClient((req) async {
              if (req.url.path.endsWith('/rest/getSong.view')) {
                final id = req.url.queryParameters['id'] ?? 't1';
                return http.Response(
                  jsonEncode({
                    'subsonic-response': {
                      'status': 'ok',
                      'version': '1.16.1',
                      'song': {'id': id, 'title': 'Track $id', 'duration': 200},
                    },
                  }),
                  200,
                );
              }
              if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
                return http.Response(
                  jsonEncode({'session': initialSnap, 'serverNowMs': now}),
                  200,
                );
              }
              if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
                final body = jsonDecode(req.body) as Map<String, dynamic>;
                sentLog.add(body);
                return http.Response(
                  jsonEncode({
                    'session': _multiDeviceSessionJson(
                      id: 'sess-rep1',
                      revision: 2,
                      queue: ['t1', 't2'],
                      currentIndex: 0,
                      playing: true,
                      positionMs: (body['positionMs'] as num?)?.toInt() ?? 0,
                      positionUpdatedAtMs: now + 50,
                      seekRevision: 1,
                      repeatMode: 'one',
                      lastCommandDeviceId: body['deviceId'] as String? ?? '',
                      devices: devices,
                    ),
                    'serverNowMs': now + 50,
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode({'session': initialSnap, 'serverNowMs': now}),
                200,
              );
            });

        final server = _onzokuServer();
        final leaderPlayer = FakePlayerService();
        final secondaryPlayer = FakePlayerService();
        final leaderSubsonic = SubsonicClient(
          server,
          httpClient: makeClient(leaderCommands),
        );
        final secondarySubsonic = SubsonicClient(
          server,
          httpClient: makeClient(secondaryCommands),
        );

        final leaderSess = _makeSessionController(
          server: server,
          subsonic: leaderSubsonic,
          deviceId: 'dev-a',
          deviceName: 'Desktop',
          platform: 'linux',
          sseStream: leaderSse.stream,
        );
        final secondarySess = _makeSessionController(
          server: server,
          subsonic: secondarySubsonic,
          deviceId: 'dev-b',
          deviceName: 'Phone',
          platform: 'android',
          sseStream: secondarySse.stream,
        );

        final leaderPlayback = _makePlaybackController(
          player: leaderPlayer,
          server: server,
          subsonic: leaderSubsonic,
          session: leaderSess,
        );
        final secondaryPlayback = _makePlaybackController(
          player: secondaryPlayer,
          server: server,
          subsonic: secondarySubsonic,
          session: secondarySess,
        );

        leaderSess.cacheTracks([_track('t1'), _track('t2')]);
        secondarySess.cacheTracks([_track('t1'), _track('t2')]);

        expect(await leaderSess.joinSession(sessionId: 'sess-rep1'), isTrue);
        expect(await secondarySess.joinSession(sessionId: 'sess-rep1'), isTrue);

        // Both devices reach near EOF (~199s).
        leaderPlayer.simulatePosition(const Duration(seconds: 199));
        secondaryPlayer.simulatePosition(const Duration(seconds: 199));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Leader wraps back to 0:00 -> immediately reports seek(0).
        leaderPlayer.simulatePosition(const Duration(milliseconds: 200));
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(
          leaderCommands.where((c) => c['command'] == 'seek').length,
          1,
          reason: 'Leader should immediately report seek(0) on RepeatMode.one wrap',
        );
        expect(leaderCommands.first['positionMs'], 0);

        // Repeated wrap position jitter within debounce window should NOT re-send.
        leaderPlayer.simulatePosition(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(leaderCommands.where((c) => c['command'] == 'seek').length, 1);

        // Secondary wraps slightly later: defers to the leader (no immediate command).
        secondaryPlayer.simulatePosition(const Duration(milliseconds: 300));
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(secondaryCommands, isEmpty);

        // Leader's SSE arrives on secondary (rev 2, seekRevision 1, pos 0)
        // -> cancels fallback timer so secondary never sends a duplicate seek!
        final sseNow = DateTime.now().millisecondsSinceEpoch;
        secondarySse.add(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-rep1',
            serverNowMs: sseNow,
            session: SharedSession.fromJson(
              _multiDeviceSessionJson(
                id: 'sess-rep1',
                revision: 2,
                queue: ['t1', 't2'],
                currentIndex: 0,
                playing: true,
                positionMs: 0,
                positionUpdatedAtMs: sseNow,
                seekRevision: 1,
                repeatMode: 'one',
                lastCommandDeviceId: 'dev-a',
                devices: devices,
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 1350));
        expect(
          secondaryCommands.where((c) => c['command'] != 'heartbeat'),
          isEmpty,
          reason: 'Secondary must cancel fallback once leader SSE arrives',
        );
        expect(
          secondaryCommands.where((c) => c['command'] == 'heartbeat').length,
          2,
          reason: 'Quick clock calibration sends 2 warm-connection heartbeats on multi-device join',
        );

        await leaderPlayback.dispose();
        await secondaryPlayback.dispose();
        leaderSess.dispose();
        secondarySess.dispose();
        await leaderSse.close();
        await secondarySse.close();
      },
    );

    test(
      'lagging peer near EOF restarts to 0:00 even against older server without SeekRevision bump',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final sse = StreamController<SessionSseEvent>.broadcast();
        final devices = [
          _deviceJson(
            deviceId: 'dev-a',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
          _deviceJson(
            deviceId: 'dev-b',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
        ];
        final initialSnap = _multiDeviceSessionJson(
          id: 'sess-old-srv',
          revision: 1,
          queue: ['t1'],
          currentIndex: 0,
          playing: true,
          positionMs: 195000,
          positionUpdatedAtMs: now,
          seekRevision: 0,
          repeatMode: 'all',
          devices: devices,
        );
        final mockHttp = MockClient((req) async {
          return http.Response(
            jsonEncode({'session': initialSnap, 'serverNowMs': now}),
            200,
          );
        });
        final server = _onzokuServer();
        final player = FakePlayerService();
        final subsonic = SubsonicClient(server, httpClient: mockHttp);
        final sess = _makeSessionController(
          server: server,
          subsonic: subsonic,
          deviceId: 'dev-b',
          deviceName: 'Phone',
          platform: 'android',
          sseStream: sse.stream,
        );
        final playback = _makePlaybackController(
          player: player,
          server: server,
          subsonic: subsonic,
          session: sess,
        );
        sess.cacheTracks([_track('t1')]);

        expect(await sess.joinSession(sessionId: 'sess-old-srv'), isTrue);
        player.simulatePosition(const Duration(seconds: 196));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final seeksBefore = player.seekCount;

        // Remote device loops track back to 0:00, but older server did NOT increment seekRevision.
        final sseNow = DateTime.now().millisecondsSinceEpoch;
        sse.add(
          SessionSseEvent(
            type: SessionSseEventType.state,
            sessionId: 'sess-old-srv',
            serverNowMs: sseNow,
            session: SharedSession.fromJson(
              _multiDeviceSessionJson(
                id: 'sess-old-srv',
                revision: 2,
                queue: ['t1'],
                currentIndex: 0,
                playing: true,
                positionMs: 0,
                positionUpdatedAtMs: sseNow,
                seekRevision: 0, // unchanged!
                repeatMode: 'all',
                lastCommandDeviceId: 'dev-a',
                devices: devices,
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(
          player.seekCount,
          greaterThan(seeksBefore),
          reason:
              'Backward jump to <=2.5s from remote device must reposition lagging peer',
        );
        expect(player.position.inMilliseconds, lessThan(1500));

        await playback.dispose();
        sess.dispose();
        await sse.close();
      },
    );

    test(
      'RepeatMode.all 1-track queue reports seek(0) on completedStream',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final sentCommands = <Map<String, dynamic>>[];
        final sse = StreamController<SessionSseEvent>.broadcast();
        final devices = [
          _deviceJson(
            deviceId: 'dev-a',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
        ];
        final snap = _multiDeviceSessionJson(
          id: 'sess-solo-repall',
          revision: 1,
          queue: ['t1'],
          currentIndex: 0,
          playing: true,
          positionMs: 198000,
          positionUpdatedAtMs: now,
          repeatMode: 'all',
          devices: devices,
        );
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            sentCommands.add(body);
            return http.Response(
              jsonEncode({
                'session': _multiDeviceSessionJson(
                  id: 'sess-solo-repall',
                  revision: 2,
                  queue: ['t1'],
                  currentIndex: 0,
                  playing: true,
                  positionMs: 0,
                  positionUpdatedAtMs: now + 50,
                  seekRevision: 1,
                  repeatMode: 'all',
                  lastCommandDeviceId: 'dev-a',
                  devices: devices,
                ),
                'serverNowMs': now + 50,
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({'session': snap, 'serverNowMs': now}),
            200,
          );
        });
        final server = _onzokuServer();
        final player = FakePlayerService();
        final subsonic = SubsonicClient(server, httpClient: mockHttp);
        final sess = _makeSessionController(
          server: server,
          subsonic: subsonic,
          deviceId: 'dev-a',
          deviceName: 'Desktop',
          platform: 'linux',
          sseStream: sse.stream,
        );
        final playback = _makePlaybackController(
          player: player,
          server: server,
          subsonic: subsonic,
          session: sess,
        );
        sess.cacheTracks([_track('t1')]);

        expect(await sess.joinSession(sessionId: 'sess-solo-repall'), isTrue);
        player.simulatePosition(const Duration(seconds: 199));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // 1-track RepeatMode.all completes / loops in-place (index 0 -> 0).
        player.simulateCompleted(true);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(sentCommands.where((c) => c['command'] == 'seek').length, 1);
        expect(sentCommands.first['positionMs'], 0);

        await playback.dispose();
        sess.dispose();
        await sse.close();
      },
    );

    test(
      'RepeatMode.all multi-track wrap reports jump(0) from leader and listen_only guest sends zero commands',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final leaderCommands = <Map<String, dynamic>>[];
        final guestCommands = <Map<String, dynamic>>[];
        final leaderSse = StreamController<SessionSseEvent>.broadcast();
        final guestSse = StreamController<SessionSseEvent>.broadcast();
        final devices = [
          _deviceJson(
            deviceId: 'dev-owner',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
          _deviceJson(
            deviceId: 'dev-guest',
            username: 'bob',
            isOutputActive: true,
            lastSeenMs: now,
          ),
        ];
        final initialSnap = _multiDeviceSessionJson(
          id: 'sess-wrap-all',
          revision: 1,
          queue: ['t1', 't2'],
          currentIndex: 1, // last track!
          playing: true,
          positionMs: 198000,
          positionUpdatedAtMs: now,
          repeatMode: 'all',
          ownerUsername: 'alice',
          guestAccess: 'listen_only',
          devices: devices,
        );

        MockClient makeClient(List<Map<String, dynamic>> sentLog) =>
            MockClient((req) async {
              if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
                final body = jsonDecode(req.body) as Map<String, dynamic>;
                sentLog.add(body);
                return http.Response(
                  jsonEncode({
                    'session': _multiDeviceSessionJson(
                      id: 'sess-wrap-all',
                      revision: 2,
                      queue: ['t1', 't2'],
                      currentIndex: (body['index'] as num?)?.toInt() ?? 0,
                      playing: true,
                      positionMs: 0,
                      positionUpdatedAtMs: now + 50,
                      repeatMode: 'all',
                      ownerUsername: 'alice',
                      guestAccess: 'listen_only',
                      lastCommandDeviceId: body['deviceId'] as String? ?? '',
                      devices: devices,
                    ),
                    'serverNowMs': now + 50,
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode({'session': initialSnap, 'serverNowMs': now}),
                200,
              );
            });

        final ownerServer = _onzokuServer(username: 'alice');
        final guestServer = _onzokuServer(username: 'bob');
        final ownerPlayer = FakePlayerService();
        final guestPlayer = FakePlayerService();
        final ownerSub = SubsonicClient(
          ownerServer,
          httpClient: makeClient(leaderCommands),
        );
        final guestSub = SubsonicClient(
          guestServer,
          httpClient: makeClient(guestCommands),
        );

        final ownerSess = _makeSessionController(
          server: ownerServer,
          subsonic: ownerSub,
          deviceId: 'dev-owner',
          deviceName: 'Owner',
          platform: 'linux',
          sseStream: leaderSse.stream,
        );
        final guestSess = _makeSessionController(
          server: guestServer,
          subsonic: guestSub,
          deviceId: 'dev-guest',
          deviceName: 'Guest',
          platform: 'android',
          sseStream: guestSse.stream,
        );

        final ownerPlayback = _makePlaybackController(
          player: ownerPlayer,
          server: ownerServer,
          subsonic: ownerSub,
          session: ownerSess,
        );
        final guestPlayback = _makePlaybackController(
          player: guestPlayer,
          server: guestServer,
          subsonic: guestSub,
          session: guestSess,
        );

        ownerSess.cacheTracks([_track('t1'), _track('t2')]);
        guestSess.cacheTracks([_track('t1'), _track('t2')]);

        expect(await ownerSess.joinSession(sessionId: 'sess-wrap-all'), isTrue);
        expect(await guestSess.joinSession(sessionId: 'sess-wrap-all'), isTrue);

        // Both engines wrap from last track (1) -> first track (0).
        ownerPlayer.simulateAutoAdvance(0);
        guestPlayer.simulateAutoAdvance(0);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(leaderCommands.where((c) => c['command'] == 'jump').length, 1);
        expect(leaderCommands.first['index'], 0);
        expect(
          guestCommands,
          isEmpty,
          reason:
              'listen_only guest must never send jump commands (avoids 403)',
        );

        await ownerPlayback.dispose();
        await guestPlayback.dispose();
        ownerSess.dispose();
        guestSess.dispose();
        await leaderSse.close();
        await guestSse.close();
      },
    );
  });

  group('Fast "Listen on this device" & coordinated multi-device start', () {
    test(
      'enabling Listen on this device mid-song uses native initialPosition + fast-start with 0 redundant seeks',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final sse = StreamController<SessionSseEvent>.broadcast();
        final queueIds = List<String>.generate(10, (i) => 't${i + 1}');
        final fetchedSongs = <String>[];
        var localActive = false;

        Map<String, dynamic> buildSnap(int rev, int ts) =>
            _multiDeviceSessionJson(
              id: 'sess-fast-listen',
              revision: rev,
              queue: queueIds,
              currentIndex: 3,
              playing: true,
              positionMs: 75000,
              positionUpdatedAtMs: ts,
              repeatMode: 'off',
              devices: [
                _deviceJson(
                  deviceId: 'dev-local',
                  username: 'alice',
                  isOutputActive: localActive,
                  lastSeenMs: ts,
                ),
                _deviceJson(
                  deviceId: 'dev-remote',
                  username: 'alice',
                  isOutputActive: true,
                  lastSeenMs: ts,
                ),
              ],
            );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            fetchedSongs.add(id);
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {
                    'id': id,
                    'title': 'Track $id',
                    'duration': 200,
                    'replayGain': {'trackGain': -5.5},
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({'session': buildSnap(1, now), 'serverNowMs': now}),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['command'] == 'setOutput') {
              localActive = body['active'] == true;
            }
            final cmdNow = DateTime.now().millisecondsSinceEpoch;
            return http.Response(
              jsonEncode({
                'session': buildSnap(2, cmdNow),
                'serverNowMs': cmdNow,
              }),
              200,
            );
          }
          final hbNow = DateTime.now().millisecondsSinceEpoch;
          return http.Response(
            jsonEncode({'session': buildSnap(2, hbNow), 'serverNowMs': hbNow}),
            200,
          );
        });

        final server = _onzokuServer();
        final player = FakePlayerService();
        final subsonic = SubsonicClient(server, httpClient: mockHttp);
        final sess = _makeSessionController(
          server: server,
          subsonic: subsonic,
          deviceId: 'dev-local',
          deviceName: 'Desktop',
          platform: 'linux',
          sseStream: sse.stream,
        );
        final playback = _makePlaybackController(
          player: player,
          server: server,
          subsonic: subsonic,
          session: sess,
          replayGainMode: ReplayGainMode.track,
        );
        // Cache tracks without ReplayGain to verify remote-control pre-fetch.
        sess.cacheTracks([for (final id in queueIds) _track(id)]);

        // Join as remote controller first (localActive == false).
        expect(await sess.joinSession(sessionId: 'sess-fast-listen'), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(
          fetchedSongs,
          contains('t4'),
          reason:
              'Remote-control mode should pre-fetch ReplayGain for active track',
        );
        expect(player.openPlaylistCount, 0);

        // User clicks "Listen on this device"!
        await sess.toggleListenHere();
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(player.openPlaylistCount, 1);
        expect(
          player.opsLog.firstWhere((e) => e.startsWith('openPlaylist(')),
          'openPlaylist(1, idx=0)',
          reason: 'Long queue (>4) should fast-start with [activeSource] first',
        );
        expect(
          player.openInitialPositions.single.inMilliseconds,
          inInclusiveRange(74000, 77000),
          reason: 'openPlaylist should receive live initialPosition natively',
        );
        expect(
          player.seekCount,
          0,
          reason: 'Native initialPosition eliminates redundant post-open seek()',
        );
        expect(player.playing, isTrue);
        // Background hydration should have populated all 10 tracks into player.
        expect(player.sources.length, 10);
        expect(player.currentIndex, 3);

        await playback.dispose();
        sess.dispose();
        await sse.close();
      },
    );

    test(
      'togglePlayPause and next in multi-device session coordinate startAtMs pre-roll before playing locally',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final sse = StreamController<SessionSseEvent>.broadcast();
        final sentCommands = <Map<String, dynamic>>[];
        final devices = [
          _deviceJson(
            deviceId: 'dev-local',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
          _deviceJson(
            deviceId: 'dev-remote',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
        ];
        final initialSnap = _multiDeviceSessionJson(
          id: 'sess-coord',
          revision: 1,
          queue: ['t1', 't2'],
          currentIndex: 0,
          playing: false,
          positionMs: 12000,
          positionUpdatedAtMs: now,
          devices: devices,
        );
        var rev = 1;
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({'session': initialSnap, 'serverNowMs': now}),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            sentCommands.add(body);
            rev++;
            final cmdNow = DateTime.now().millisecondsSinceEpoch;
            final isNext = body['command'] == 'next';
            return http.Response(
              jsonEncode({
                'session': _multiDeviceSessionJson(
                  id: 'sess-coord',
                  revision: rev,
                  queue: ['t1', 't2'],
                  currentIndex: isNext ? 1 : 0,
                  playing: true,
                  positionMs: isNext ? 0 : 12000,
                  positionUpdatedAtMs: cmdNow,
                  startAtMs: cmdNow + 220, // coordinated future startAtMs!
                  lastCommandDeviceId: 'dev-local',
                  devices: devices,
                ),
                'serverNowMs': cmdNow,
              }),
              200,
            );
          }
          final hbNow = DateTime.now().millisecondsSinceEpoch;
          return http.Response(
            jsonEncode({'session': initialSnap, 'serverNowMs': hbNow}),
            200,
          );
        });

        final server = _onzokuServer();
        final player = FakePlayerService();
        final subsonic = SubsonicClient(server, httpClient: mockHttp);
        final sess = _makeSessionController(
          server: server,
          subsonic: subsonic,
          deviceId: 'dev-local',
          deviceName: 'Desktop',
          platform: 'linux',
          sseStream: sse.stream,
        );
        final playback = _makePlaybackController(
          player: player,
          server: server,
          subsonic: subsonic,
          session: sess,
        );
        sess.cacheTracks([_track('t1'), _track('t2')]);

        expect(await sess.joinSession(sessionId: 'sess-coord'), isTrue);
        expect(player.playing, isFalse);

        // User presses Play in a 2-device session: should wait for startAtMs (220ms),
        // NOT start playing immediately before peers!
        await playback.togglePlayPause();
        expect(sentCommands.last['command'], 'play');
        expect(
          player.playing,
          isFalse,
          reason: 'Initiator should wait for startAtMs pre-roll with peers',
        );

        await Future<void>.delayed(const Duration(milliseconds: 280));
        expect(
          player.playing,
          isTrue,
          reason: 'Initiator should begin playing right when startAtMs fires',
        );

        // User presses Next in a 2-device session: primes paused, waits for startAtMs.
        await playback.next();
        expect(sentCommands.last['command'], 'next');
        expect(playback.state.queue.currentIndex, 1);
        expect(
          player.playing,
          isFalse,
          reason: 'Next track in multi-device session waits for startAtMs pre-roll',
        );

        await Future<void>.delayed(const Duration(milliseconds: 280));
        expect(player.playing, isTrue);

        await playback.dispose();
        sess.dispose();
        await sse.close();
      },
    );
  });

  group('Smooth interruption-free PLL micro-sync', () {
    test('computePllPlaybackRate hysteresis, deadband, sign-flip, and clamp', () {
      // Within 35ms engage deadband when not trimming -> stay 1.0.
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: 30,
          currentRate: 1.0,
        ),
        1.0,
      );
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: -35,
          currentRate: 1.0,
        ),
        1.0,
      );

      // Above 35ms behind -> speeds up slightly (min +1%, quantized to 0.005).
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: 60,
          currentRate: 1.0,
        ),
        1.01,
      );
      // 240ms behind -> 240/8000 = 0.03 -> 1.03.
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: 240,
          currentRate: 1.0,
        ),
        1.03,
      );
      // 2000ms behind -> clamped to +5% (1.05).
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: 2000,
          currentRate: 1.0,
        ),
        1.05,
      );
      // 2000ms ahead -> clamped to -5% (0.95).
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: -2000,
          currentRate: 1.0,
        ),
        0.95,
      );

      // Hysteresis: while already trimming at 1.015, 20ms still trims, <=15ms releases to 1.0.
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: 20,
          currentRate: 1.015,
        ),
        1.01,
      );
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: 15,
          currentRate: 1.015,
        ),
        1.0,
      );

      // Sign flip while trimming -> snaps cleanly to 1.0 (no overshoot).
      expect(
        PlaybackController.computePllPlaybackRate(
          smoothedDriftMs: -40,
          currentRate: 1.02,
        ),
        1.0,
      );
    });

    test(
      'live position drift smoothly trims engine playbackSpeed without hard seeks or UI speed flicker',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final sse = StreamController<SessionSseEvent>.broadcast();
        final devices = [
          _deviceJson(
            deviceId: 'dev-local',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
          _deviceJson(
            deviceId: 'dev-remote',
            username: 'alice',
            isOutputActive: true,
            lastSeenMs: now,
          ),
        ];
        final snap = _multiDeviceSessionJson(
          id: 'sess-pll',
          revision: 1,
          queue: ['t1'],
          currentIndex: 0,
          playing: true,
          positionMs: 40000,
          positionUpdatedAtMs: now,
          devices: devices,
        );
        final mockHttp = MockClient((req) async {
          final ts = DateTime.now().millisecondsSinceEpoch;
          return http.Response(
            jsonEncode({'session': snap, 'serverNowMs': ts}),
            200,
          );
        });
        final server = _onzokuServer();
        final player = FakePlayerService();
        final subsonic = SubsonicClient(server, httpClient: mockHttp);
        final sess = _makeSessionController(
          server: server,
          subsonic: subsonic,
          deviceId: 'dev-local',
          deviceName: 'Desktop',
          platform: 'linux',
          sseStream: sse.stream,
        );
        final playback = _makePlaybackController(
          player: player,
          server: server,
          subsonic: subsonic,
          session: sess,
        );
        sess.cacheTracks([_track('t1')]);

        expect(await sess.joinSession(sessionId: 'sess-pll'), isTrue);
        final seeksBefore = player.seekCount;

        // Wait past the 800ms post-join PLL warmup, then emit live position 300ms BEHIND session clock.
        await Future<void>.delayed(const Duration(milliseconds: 850));
        final expectedNowMs =
            sess.state.session!.livePositionMs(sess.currentEstimatedServerNowMs());
        player.simulatePosition(Duration(milliseconds: expectedNowMs - 300));

        // Wait for the next 500ms PLL tick (fires at ~1000ms).
        await Future<void>.delayed(const Duration(milliseconds: 350));

        expect(
          player.playbackSpeed,
          greaterThan(1.0),
          reason: 'PLL should smoothly speed up local player to catch up',
        );
        expect(player.playbackSpeed, lessThanOrEqualTo(1.05));
        expect(
          playback.state.playbackSpeed,
          1.0,
          reason: 'UI playbackSpeed stays locked at 1.0 during PLL trim',
        );
        expect(
          player.seekCount,
          seeksBefore,
          reason: 'PLL micro-sync must NOT hard-seek (zero audio interruption)',
        );

        // Simulate local player now tracking the live session clock in real time (~0ms drift).
        final syncTicker = Timer.periodic(const Duration(milliseconds: 10), (_) {
          final liveMs = sess.state.session!.livePositionMs(
            sess.currentEstimatedServerNowMs(),
          );
          player.simulatePosition(Duration(milliseconds: liveMs + 5));
        });
        await Future<void>.delayed(const Duration(milliseconds: 2800));
        syncTicker.cancel();

        expect(player.playbackSpeed, 1.0);

        await playback.dispose();
        sess.dispose();
        await sse.close();
      },
    );
  });
}
