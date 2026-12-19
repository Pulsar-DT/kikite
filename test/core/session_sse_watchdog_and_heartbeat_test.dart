import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/sessions/session_sse_client_io.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

ServerConfig _testServer() => const ServerConfig(
  id: 'srv-1',
  name: 'Test Onzoku',
  baseUrl: 'http://onzoku.test',
  username: 'alice',
  credential: 'secret',
  authMode: AuthMode.apiKey,
  serverType: 'onzoku',
  extensions: [
    OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
  ],
);

Map<String, dynamic> _deviceJson({
  required String id,
  required String name,
  bool active = true,
  double volume = 1.0,
}) => {
  'deviceId': id,
  'name': name,
  'platform': 'linux',
  'username': 'alice',
  'isOutputActive': active,
  'volume': volume,
};

Map<String, dynamic> _sessionJson({
  required String id,
  required int revision,
  required bool playing,
  int positionMs = 10000,
  int seekRevision = 0,
  String lastCommandDeviceId = '',
  List<Map<String, dynamic>>? devices,
}) => {
  'id': id,
  'joinCode': 'ABC123',
  'ownerUsername': 'alice',
  'queue': ['t1'],
  'currentIndex': 0,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': 1700000000000,
  'seekRevision': seekRevision,
  'lastCommandDeviceId': lastCommandDeviceId,
  'shuffle': false,
  'repeatMode': 'off',
  'devices':
      devices ??
      [
        _deviceJson(id: 'dev-a', name: 'Desktop', active: true),
        _deviceJson(id: 'dev-b', name: 'Android', active: false),
      ],
  'revision': revision,
};

void main() {
  group('SSE watchdog & heartbeat sync regressions', () {
    test(
      'openSessionSseStream sends Accept-Encoding: identity and times out on silent HTTP 200',
      () async {
        String? observedAcceptEncoding;
        final holdOpen = Completer<void>();
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() async {
          if (!holdOpen.isCompleted) holdOpen.complete();
          await server.close(force: true);
        });

        server.listen((req) async {
          observedAcceptEncoding = req.headers.value('accept-encoding');
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.set('content-type', 'text/event-stream');
          await req.response.flush();
          await holdOpen.future;
          await req.response.close();
        });

        final uri = Uri.parse(
          'http://${server.address.address}:${server.port}/rest/onzoku/sessions/events',
        );
        final errors = <Object>[];
        final done = Completer<void>();
        final sub = openSessionSseStream(
          uri,
          inactivityTimeout: const Duration(milliseconds: 200),
        ).listen(
          (_) {},
          onError: errors.add,
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );
        addTearDown(() => sub.cancel());

        await done.future.timeout(const Duration(seconds: 3));
        expect(observedAcceptEncoding, 'identity');
        expect(errors, isNotEmpty);
        expect(errors.first, isA<TimeoutException>());
      },
    );

    test(
      'heartbeat response applies remote playback updates when SSE is silent',
      () async {
        var currentSession = _sessionJson(
          id: 'sess-1',
          revision: 1,
          playing: true,
          lastCommandDeviceId: 'dev-a',
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': currentSession,
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/onzoku/sessions/command')) {
            return http.Response(
              jsonEncode({
                'session': currentSession,
                'serverNowMs': 1700000001000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/getSong.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {'id': 't1', 'title': 'Track 1', 'duration': 180},
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final server = _testServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final silentSse = StreamController<SessionSseEvent>.broadcast();
        addTearDown(silentSse.close);

        final applied = <SharedSession>[];
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-b',
          deviceName: 'Android',
          openEvents: (_, _, _) => silentSse.stream,
          heartbeatInterval: const Duration(hours: 1),
        );
        addTearDown(ctrl.dispose);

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
            applied.add(session);
          },
          onSessionLeft: () {},
        );

        final joined = await ctrl.joinSession(sessionId: 'sess-1');
        expect(joined, isTrue);
        expect(applied, hasLength(1));
        expect(applied.last.playing, isTrue);

        // Remote device pauses, but SSE delivers nothing.
        currentSession = _sessionJson(
          id: 'sess-1',
          revision: 2,
          playing: false,
          lastCommandDeviceId: 'dev-a',
        );

        await ctrl.sendHeartbeat();
        expect(applied, hasLength(2));
        expect(applied.last.revision, 2);
        expect(applied.last.playing, isFalse);
      },
    );

    test(
      'remote setDeviceVolume update is not skipped by playback fingerprint',
      () async {
        final initialSession = _sessionJson(
          id: 'sess-vol',
          revision: 1,
          playing: true,
          lastCommandDeviceId: 'dev-a',
          devices: [
            _deviceJson(id: 'dev-a', name: 'Desktop', active: true, volume: 0.8),
            _deviceJson(id: 'dev-b', name: 'Android', active: false, volume: 1.0),
          ],
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': initialSession,
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/getSong.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {'id': 't1', 'title': 'Track 1', 'duration': 180},
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final server = _testServer();
        final client = SubsonicClient(server, httpClient: mockHttp);
        final sse = StreamController<SessionSseEvent>.broadcast();
        addTearDown(sse.close);

        final appliedVolumes = <double?>[];
        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-a',
          deviceName: 'Desktop',
          openEvents: (_, _, _) => sse.stream,
          heartbeatInterval: const Duration(hours: 1),
        );
        addTearDown(ctrl.dispose);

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
            appliedVolumes.add(myDevice?.volume);
          },
          onSessionLeft: () {},
        );

        await ctrl.joinSession(sessionId: 'sess-vol');
        expect(appliedVolumes, [0.8]);

        // Remote device adjusts dev-a's volume to 0.45 without changing track/position.
        final volUpdate = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-vol',
            revision: 2,
            playing: true,
            lastCommandDeviceId: 'dev-b',
            devices: [
              _deviceJson(id: 'dev-a', name: 'Desktop', active: true, volume: 0.45),
              _deviceJson(id: 'dev-b', name: 'Android', active: false, volume: 1.0),
            ],
          ),
        );
        await ctrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.state,
            serverNowMs: 1700000002000,
            session: volUpdate,
          ),
        );

        expect(appliedVolumes, [0.8, 0.45]);
      },
    );
  });
}
