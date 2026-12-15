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

ServerConfig _onzokuServer({bool supportsSharedSessions = true}) =>
    ServerConfig(
      id: 'srv-android',
      name: 'Onzoku',
      baseUrl: 'https://music.example.com',
      authMode: AuthMode.apiKey,
      username: 'alice',
      credential: 'api-key-123',
      isActive: true,
      serverType: 'onzoku',
      extensions: supportsSharedSessions
          ? const [
              OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
              OpenSubsonicExtension(
                name: 'onzoku',
                versions: [1],
                capabilities: ['sharedSessions'],
              ),
            ]
          : const [],
    );

SessionDevice _device({
  required String deviceId,
  required String name,
  String platform = 'android',
  String username = 'alice',
  bool isOutputActive = true,
}) => SessionDevice(
  deviceId: deviceId,
  name: name,
  platform: platform,
  username: username,
  activeOutputId: 'auto',
  isOutputActive: isOutputActive,
  volume: 1.0,
  lastSeenMs: 1000000,
);

SharedSession _session({
  String id = 'sess-1',
  int revision = 1,
  List<String> queue = const ['t1', 't2'],
  int currentIndex = 0,
  bool playing = true,
  List<SessionDevice> devices = const [],
}) => SharedSession(
  id: id,
  name: 'Android Session',
  ownerUsername: 'alice',
  joinCode: 'AND123',
  revision: revision,
  queue: queue,
  currentIndex: currentIndex,
  playing: playing,
  positionMs: 12000,
  positionUpdatedAtMs: 1000000,
  devices: devices,
  createdAtMs: 900000,
  updatedAtMs: 1000000,
);

void main() {
  group('Android Listening Session recovery', () {
    test(
      'SSE snapshot omitting self-device after Doze reaping triggers guarded re-join and restores myDevice',
      () async {
        var nowMs = 1000000;
        var joinCalls = 0;
        final server = _onzokuServer();
        final desktopDev = _device(
          deviceId: 'dev-desktop',
          name: 'Linux Desktop',
          platform: 'linux',
          isOutputActive: true,
        );
        final androidDev = _device(
          deviceId: 'dev-android',
          name: 'Pixel 8',
          platform: 'android',
          isOutputActive: false,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/join')) {
            joinCalls++;
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['sessionId'], 'sess-1');
            expect(body['deviceId'], 'dev-android');
            final rejoined = _session(
              id: 'sess-1',
              revision: 4,
              devices: [desktopDev, androidDev],
            );
            return http.Response(
              jsonEncode({'session': rejoined.toJson(), 'serverNowMs': nowMs}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(jsonEncode({'error': 'unexpected'}), 500);
        });
        final client = SubsonicClient(server, httpClient: mockHttp);
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-android',
          deviceName: 'Pixel 8',
          platform: 'android',
          openEvents: (_, _, _) => sseCtrl.stream,
          nowMs: () => nowMs,
          heartbeatInterval: const Duration(hours: 1),
        );
        addTearDown(() async {
          ctrl.dispose();
          await sseCtrl.close();
          client.close();
        });

        // Initial session with both devices.
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            session: _session(
              id: 'sess-1',
              revision: 1,
              devices: [desktopDev, androidDev],
            ),
            serverNowMs: nowMs,
          ),
        );
        expect(ctrl.state.myDevice?.deviceId, 'dev-android');
        expect(joinCalls, 0);

        // Simulate Android waking from Doze: SSE reconnects and Onzoku returns
        // a snapshot that only contains the peer desktop device.
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            session: _session(
              id: 'sess-1',
              revision: 2,
              devices: [desktopDev],
            ),
            serverNowMs: nowMs,
          ),
        );

        // Wait for the background re-join to complete.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(joinCalls, 1);
        expect(ctrl.state.isInSession, isTrue);
        expect(ctrl.state.myDevice?.deviceId, 'dev-android');
        expect(ctrl.state.session?.devices.length, 2);

        // A second pruned event within the cooldown window must NOT loop.
        nowMs += 1000;
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: _session(
              id: 'sess-1',
              revision: 5,
              devices: [desktopDev],
            ),
            serverNowMs: nowMs,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(joinCalls, 1);
      },
    );

    test(
      'heartbeat 404 after Doze reaping re-joins existing session instead of dropping it',
      () async {
        const nowMs = 1000000;
        var heartbeatCalls = 0;
        var joinCalls = 0;
        final server = _onzokuServer();
        final desktopDev = _device(
          deviceId: 'dev-desktop',
          name: 'Linux Desktop',
          platform: 'linux',
        );
        final androidDev = _device(
          deviceId: 'dev-android',
          name: 'Pixel 8',
          platform: 'android',
          isOutputActive: false,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['command'] == 'heartbeat') {
              heartbeatCalls++;
              return http.Response(
                jsonEncode({'error': 'device not found in session'}),
                404,
                headers: {'content-type': 'application/json'},
              );
            }
          }
          if (req.url.path.endsWith('/onzoku/sessions/join')) {
            joinCalls++;
            final rejoined = _session(
              id: 'sess-1',
              revision: 3,
              devices: [desktopDev, androidDev],
            );
            return http.Response(
              jsonEncode({'session': rejoined.toJson(), 'serverNowMs': nowMs}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(jsonEncode({'error': 'unexpected'}), 500);
        });
        final client = SubsonicClient(server, httpClient: mockHttp);
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-android',
          deviceName: 'Pixel 8',
          platform: 'android',
          openEvents: (_, _, _) => sseCtrl.stream,
          nowMs: () => nowMs,
          heartbeatInterval: const Duration(hours: 1),
        );
        addTearDown(() async {
          ctrl.dispose();
          await sseCtrl.close();
          client.close();
        });

        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            session: _session(
              id: 'sess-1',
              revision: 1,
              devices: [desktopDev, androidDev],
            ),
            serverNowMs: nowMs,
          ),
        );

        await ctrl.sendHeartbeat();

        expect(heartbeatCalls, 1);
        expect(joinCalls, 1);
        expect(ctrl.state.isInSession, isTrue);
        expect(ctrl.state.session?.id, 'sess-1');
        expect(ctrl.state.myDevice?.deviceId, 'dev-android');
      },
    );

    test(
      'heartbeat 404 when solo session was deleted during Doze re-creates auto-session while playing locally',
      () async {
        const nowMs = 1000000;
        var createCalls = 0;
        var joinCalls = 0;
        final server = _onzokuServer();
        final androidDev = _device(
          deviceId: 'dev-android',
          name: 'Pixel 8',
          platform: 'android',
          isOutputActive: true,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/create')) {
            createCalls++;
            final created = _session(
              id: 'sess-solo-$createCalls',
              revision: 1,
              queue: const ['t1'],
              devices: [androidDev],
            );
            return http.Response(
              jsonEncode({'session': created.toJson(), 'serverNowMs': nowMs}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/onzoku/sessions/command')) {
            return http.Response(
              jsonEncode({'error': 'session not found'}),
              404,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/onzoku/sessions/join')) {
            joinCalls++;
            return http.Response(
              jsonEncode({'error': 'session not found'}),
              404,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(jsonEncode({'error': 'unexpected'}), 500);
        });
        final client = SubsonicClient(server, httpClient: mockHttp);
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final player = FakePlayerService();
        final playback = PlaybackController(
          player: player,
          getServer: () => server,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-android',
          deviceName: 'Pixel 8',
          platform: 'android',
          openEvents: (_, _, _) => sseCtrl.stream,
          nowMs: () => nowMs,
          heartbeatInterval: const Duration(hours: 1),
        );
        playback.attachSharedSession(sessionCtrl);
        addTearDown(() async {
          sessionCtrl.dispose();
          await playback.dispose();
          await player.dispose();
          await sseCtrl.close();
          client.close();
        });

        await playback.playTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 200),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(createCalls, 1);
        expect(sessionCtrl.state.session?.id, 'sess-solo-1');
        expect(playback.state.playing, isTrue);

        // Solo session was reaped and deleted on Onzoku during Android Doze.
        await sessionCtrl.sendHeartbeat();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(joinCalls, 1);
        expect(createCalls, 2);
        expect(sessionCtrl.state.isInSession, isTrue);
        expect(sessionCtrl.state.session?.id, 'sess-solo-2');
        expect(sessionCtrl.state.myDevice?.deviceId, 'dev-android');
      },
    );

    test(
      'updateDeviceIdentity with new deviceId while in active session preserves myDevice and applies persisted ID after session ends',
      () async {
        const nowMs = 1000000;
        final heartbeatPayloads = <Map<String, dynamic>>[];
        final server = _onzokuServer();
        final ephemeralDev = _device(
          deviceId: 'dev-ephemeral',
          name: 'Android',
          platform: 'android',
          isOutputActive: true,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/command')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            heartbeatPayloads.add(body);
            final updated = _session(
              id: 'sess-race',
              revision: 2,
              devices: [
                ephemeralDev.copyWith(
                  name: body['deviceName'] as String? ?? ephemeralDev.name,
                ),
              ],
            );
            return http.Response(
              jsonEncode({'session': updated.toJson(), 'serverNowMs': nowMs}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/onzoku/sessions/leave')) {
            return http.Response(
              jsonEncode({'deleted': true}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(jsonEncode({'error': 'unexpected'}), 500);
        });
        final client = SubsonicClient(server, httpClient: mockHttp);
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-ephemeral',
          deviceName: 'Android',
          platform: 'android',
          openEvents: (_, _, _) => sseCtrl.stream,
          nowMs: () => nowMs,
          heartbeatInterval: const Duration(hours: 1),
        );
        addTearDown(() async {
          ctrl.dispose();
          await sseCtrl.close();
          client.close();
        });

        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            session: _session(
              id: 'sess-race',
              revision: 1,
              devices: [ephemeralDev],
            ),
            serverNowMs: nowMs,
          ),
        );
        expect(ctrl.state.myDevice?.deviceId, 'dev-ephemeral');

        // Persisted settings finish loading mid-session with a different deviceId.
        ctrl.updateDeviceIdentity(
          deviceId: 'dev-persisted',
          deviceName: 'Pixel 8',
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Active session must NOT be orphaned: myDevice remains non-null and
        // heartbeat uses the active session's registered deviceId.
        expect(ctrl.state.deviceId, 'dev-ephemeral');
        expect(ctrl.state.deviceName, 'Pixel 8');
        expect(ctrl.state.myDevice, isNotNull);
        expect(ctrl.state.myDevice?.deviceId, 'dev-ephemeral');
        expect(heartbeatPayloads.length, 1);
        expect(heartbeatPayloads.first['deviceId'], 'dev-ephemeral');
        expect(heartbeatPayloads.first['deviceName'], 'Pixel 8');

        // Once the session ends, the persisted deviceId is automatically applied.
        await ctrl.leaveSession();
        expect(ctrl.state.isInSession, isFalse);
        expect(ctrl.state.deviceId, 'dev-persisted');
      },
    );

    test(
      'auto-session recovers when server capabilities finish probing and on jumpToQueueIndex',
      () async {
        const nowMs = 1000000;
        var createCalls = 0;
        var currentServer = _onzokuServer(supportsSharedSessions: false);
        final androidDev = _device(
          deviceId: 'dev-android',
          name: 'Pixel 8',
          platform: 'android',
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/create')) {
            createCalls++;
            final created = _session(
              id: 'sess-auto-$createCalls',
              revision: 1,
              queue: const ['t1', 't2'],
              devices: [androidDev],
            );
            return http.Response(
              jsonEncode({'session': created.toJson(), 'serverNowMs': nowMs}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/onzoku/sessions/leave')) {
            return http.Response(
              jsonEncode({'deleted': true}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(jsonEncode({'error': 'unexpected'}), 500);
        });
        final client = SubsonicClient(currentServer, httpClient: mockHttp);
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final player = FakePlayerService();
        final playback = PlaybackController(
          player: player,
          getServer: () => currentServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        final sessionCtrl = SharedSessionController(
          getServer: () => currentServer,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-android',
          deviceName: 'Pixel 8',
          platform: 'android',
          openEvents: (_, _, _) => sseCtrl.stream,
          nowMs: () => nowMs,
          heartbeatInterval: const Duration(hours: 1),
        );
        playback.attachSharedSession(sessionCtrl);
        sessionCtrl.syncServer(currentServer);
        addTearDown(() async {
          sessionCtrl.dispose();
          await playback.dispose();
          await player.dispose();
          await sseCtrl.close();
          client.close();
        });

        // Start playback before server capabilities have been probed.
        await playback.playTracks(const [
          Track(id: 't1', title: 'Track 1', duration: 200),
          Track(id: 't2', title: 'Track 2', duration: 200),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(createCalls, 0);
        expect(sessionCtrl.state.isInSession, isFalse);

        // Server finishes probing and advertises sharedSessions support.
        currentServer = _onzokuServer(supportsSharedSessions: true);
        sessionCtrl.syncServer(currentServer);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(createCalls, 1);
        expect(sessionCtrl.state.session?.id, 'sess-auto-1');

        // Leave session, then jump to another track in the queue -> starts auto-session.
        await sessionCtrl.leaveSession();
        expect(sessionCtrl.state.isInSession, isFalse);

        await playback.jumpToQueueIndex(1);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(createCalls, 2);
        expect(sessionCtrl.state.session?.id, 'sess-auto-2');
      },
    );
  });
}
