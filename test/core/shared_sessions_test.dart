import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

ServerConfig _onzokuServer({List<OpenSubsonicExtension>? extensions}) =>
    ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
      baseUrl: 'https://music.example.com',
      authMode: AuthMode.apiKey,
      username: 'alice',
      credential: 'api-key-123',
      isActive: true,
      serverType: 'onzoku',
      extensions:
          extensions ??
          const [
            OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
            OpenSubsonicExtension(
              name: 'onzoku',
              versions: [1],
              capabilities: ['sharedSessions'],
            ),
          ],
    );

Map<String, dynamic> _sampleSessionJson({
  String id = 'sess-1',
  String name = 'Linux Desktop',
  String owner = 'alice',
  String joinCode = 'K7M9P2',
  bool allowOthers = false,
  int revision = 1,
  List<String> queue = const ['t1', 't2'],
  int currentIndex = 0,
  bool playing = true,
  int positionMs = 15000,
  int positionUpdatedAtMs = 1000000,
  bool shuffle = false,
  String repeatMode = 'off',
  List<Map<String, dynamic>>? devices,
  String? remoteServer,
  bool? isFederated,
}) => {
  'id': id,
  'name': name,
  'ownerUsername': owner,
  'joinCode': joinCode,
  'allowOthers': allowOthers,
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'shuffle': shuffle,
  'repeatMode': repeatMode,
  'remoteServer': ?remoteServer,
  'isFederated': ?isFederated,
  'devices':
      devices ??
      [
        {
          'deviceId': 'dev-desktop',
          'name': 'Linux Desktop',
          'platform': 'linux',
          'username': 'alice',
          'audioOutputs': [
            {'id': 'auto', 'name': 'System Default', 'isDefault': true},
            {'id': 'alsa/hw:1', 'name': 'USB DAC', 'isDefault': false},
          ],
          'activeOutputId': 'auto',
          'isOutputActive': true,
          'volume': 0.85,
          'lastSeenMs': 1000000,
        },
      ],
  'createdAtMs': 999000,
  'updatedAtMs': 1000000,
};

void main() {
  group('ServerCapabilities.sharedSessions', () {
    test('detects sharedSessions from standalone OpenSubsonic extension', () {
      final caps = ServerCapabilities.fromExtensions(const [
        OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
      ]);
      expect(caps.sharedSessions, isTrue);
    });

    test('detects sharedSessions from onzoku capabilities list', () {
      final ext = OpenSubsonicExtension.fromJson(const {
        'name': 'onzoku',
        'versions': [1],
        'capabilities': ['scan', 'sharedSessions', 'server'],
      });
      final caps = ServerCapabilities.fromExtensions([ext]);
      expect(caps.sharedSessions, isTrue);
    });

    test('returns false when neither extension nor capability is present', () {
      final caps = ServerCapabilities.fromExtensions(const [
        OpenSubsonicExtension(name: 'formPost', versions: [1]),
        OpenSubsonicExtension(
          name: 'onzoku',
          versions: [1],
          capabilities: ['scan', 'server'],
        ),
      ]);
      expect(caps.sharedSessions, isFalse);
      expect(caps.federatedSessions, isFalse);
    });
  });

  group('ServerCapabilities.federatedSessions', () {
    test('detects federatedSessions from standalone OpenSubsonic extension', () {
      final caps = ServerCapabilities.fromExtensions(const [
        OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
        OpenSubsonicExtension(name: 'federatedSessions', versions: [1]),
      ]);
      expect(caps.sharedSessions, isTrue);
      expect(caps.federatedSessions, isTrue);
    });

    test('detects federatedSessions from onzoku capabilities list', () {
      final ext = OpenSubsonicExtension.fromJson(const {
        'name': 'onzoku',
        'versions': [1],
        'capabilities': ['sharedSessions', 'federatedSessions'],
      });
      final srv = _onzokuServer(extensions: [ext]);
      expect(srv.supportsSharedSessions, isTrue);
      expect(srv.supportsFederatedSessions, isTrue);
    });

    test('ServerConfig.supportsFederatedSessions is false when absent', () {
      final srv = _onzokuServer();
      expect(srv.supportsSharedSessions, isTrue);
      expect(srv.supportsFederatedSessions, isFalse);
    });
  });

  group('parseJoinCodeInput', () {
    test('parses plain join code', () {
      final res = parseJoinCodeInput('  k7m9p2  ');
      expect(res.code, 'K7M9P2');
      expect(res.remoteServer, isNull);
    });

    test('parses federated join code with full https URL', () {
      final res = parseJoinCodeInput('k7m9p2@https://music.friend.com/');
      expect(res.code, 'K7M9P2');
      expect(res.remoteServer, 'https://music.friend.com');
    });

    test('parses federated join code with bare hostname and adds https://', () {
      final res = parseJoinCodeInput('K7M9P2@music.friend.com');
      expect(res.code, 'K7M9P2');
      expect(res.remoteServer, 'https://music.friend.com');
    });

    test('preserves explicit http scheme and port', () {
      final res = parseJoinCodeInput('K7M9P2@http://192.168.1.5:4533/');
      expect(res.code, 'K7M9P2');
      expect(res.remoteServer, 'http://192.168.1.5:4533');
    });

    test('handles empty input and trailing @ cleanly', () {
      expect(parseJoinCodeInput('   '), (code: '', remoteServer: null));
      expect(parseJoinCodeInput('K7M9P2@'), (code: 'K7M9P2', remoteServer: null));
    });
  });

  group('SharedSession models & livePositionMs', () {
    test('parses SessionListResponse, SharedSession, devices, and audioOutputs', () {
      final resp = SessionListResponse.fromJson({
        'sessions': [_sampleSessionJson()],
        'serverNowMs': 1005000,
      });
      expect(resp.serverNowMs, 1005000);
      expect(resp.sessions, hasLength(1));
      final s = resp.sessions.first;
      expect(s.id, 'sess-1');
      expect(s.joinCode, 'K7M9P2');
      expect(s.queue, ['t1', 't2']);
      expect(s.currentTrackId, 't1');
      expect(s.devices, hasLength(1));
      expect(s.devices.first.audioOutputs, hasLength(2));
      expect(s.devices.first.audioOutputs[1].id, 'alsa/hw:1');
      expect(s.devices.first.volume, closeTo(0.85, 0.001));
      expect(s.publicUrl, '');
    });

    test('SharedSession.fromJson parses publicUrl and round-trips via toJson/copyWith', () {
      final json = _sampleSessionJson()
        ..['publicUrl'] = 'https://music.example.com';
      final parsed = SharedSession.fromJson(json);
      expect(parsed.publicUrl, 'https://music.example.com');
      expect(SharedSession.fromJson(parsed.toJson()), parsed);

      final updated = parsed.copyWith(publicUrl: 'https://alt.example.org');
      expect(updated.publicUrl, 'https://alt.example.org');
      expect(updated, isNot(parsed));
    });

    test('livePositionMs advances when playing and holds steady when paused', () {
      final playingSession = SharedSession.fromJson(
        _sampleSessionJson(
          playing: true,
          positionMs: 12000,
          positionUpdatedAtMs: 50000,
        ),
      );
      expect(playingSession.livePositionMs(53500), 15500);
      // Clamps negative elapsed to 0
      expect(playingSession.livePositionMs(49000), 12000);

      final pausedSession = playingSession.copyWith(playing: false);
      expect(pausedSession.livePositionMs(90000), 12000);
    });

    test('parses federated session fields remoteServer and isFederated', () {
      final local = SharedSession.fromJson(_sampleSessionJson());
      expect(local.isFederated, isFalse);
      expect(local.remoteServer, '');
      expect(local.remoteHost, '');

      final federated = SharedSession.fromJson(
        _sampleSessionJson(
          remoteServer: 'https://music.friend.com:8443',
          isFederated: true,
        ),
      );
      expect(federated.isFederated, isTrue);
      expect(federated.remoteServer, 'https://music.friend.com:8443');
      expect(federated.remoteHost, 'music.friend.com:8443');

      final standardPort = federated.copyWith(
        remoteServer: 'https://music.friend.com',
      );
      expect(standardPort.remoteHost, 'music.friend.com');
      expect(standardPort == federated, isFalse);
    });
  });

  group('SSE parsing', () {
    test('parses snapshot, state, ping, and closed frames from line stream', () async {
      final lines = Stream<String>.fromIterable([
        ': keepalive comment',
        'event: snapshot',
        'data: ${jsonEncode({'session': _sampleSessionJson(revision: 1), 'serverNowMs': 1001000})}',
        '',
        'event: state',
        'data: ${jsonEncode({'session': _sampleSessionJson(revision: 2, playing: false), 'serverNowMs': 1002000})}',
        '',
        'event: ping',
        'data: ${jsonEncode({'serverNowMs': 1003000})}',
        '',
        'event: closed',
        'data: ${jsonEncode({'sessionId': 'sess-1', 'serverNowMs': 1004000})}',
        '',
      ]);

      final events = await parseSessionSseLineStream(lines).toList();
      expect(events, hasLength(4));
      expect(events[0].type, SessionSseEventType.snapshot);
      expect(events[0].session?.revision, 1);
      expect(events[1].type, SessionSseEventType.state);
      expect(events[1].session?.playing, isFalse);
      expect(events[2].type, SessionSseEventType.ping);
      expect(events[2].serverNowMs, 1003000);
      expect(events[3].type, SessionSseEventType.closed);
      expect(events[3].sessionId, 'sess-1');
    });
  });

  group('SharedSessionController transitions', () {
    test('auto-start session creates session, syncs clock, and connects SSE', () async {
      final sseController = StreamController<SessionSseEvent>.broadcast();
      final recordedPaths = <String>[];

      final mockHttp = MockClient((req) async {
        recordedPaths.add(req.url.path);
        if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
          return http.Response(
            jsonEncode({
              'session': _sampleSessionJson(revision: 1),
              'serverNowMs': 1000500,
            }),
            200,
            headers: {'content-type': 'application/json'},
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
        getAudioOutputs: () => const [
          SessionAudioOutput(id: 'auto', name: 'System Default', isDefault: true),
        ],
        getActiveOutputId: () => 'auto',
        deviceId: 'dev-desktop',
        deviceName: 'Linux Desktop',
        platform: 'linux',
        nowMs: () => 1000000,
        openEvents: (_, _, _) => sseController.stream,
      );

      await ctrl.ensureAutoSessionStarted(
        queue: const [Track(id: 't1', title: 'Track 1')],
        currentIndex: 0,
        playing: true,
        position: const Duration(seconds: 5),
        shuffle: false,
        repeatMode: 'off',
        volume: 0.85,
      );

      expect(recordedPaths, contains('/rest/onzoku/sessions/create'));
      expect(ctrl.state.isInSession, isTrue);
      expect(ctrl.state.isOutputActive, isTrue);
      expect(ctrl.state.isRemoteControlling, isFalse);
      expect(ctrl.state.shouldShowStatusStrip, isFalse);
      expect(ctrl.state.serverClockOffsetMs, 500);

      ctrl.dispose();
      await sseController.close();
      client.close();
    });

    test('join -> remote-control mode -> Listen-Along -> exclusive handoff -> leave', () async {
      final sseController = StreamController<SessionSseEvent>.broadcast();
      final sentCommands = <Map<String, dynamic>>[];
      var leftCalled = false;
      var applyCount = 0;
      bool? lastAppliedOutputActive;

      final phoneDevice = {
        'deviceId': 'dev-phone',
        'name': 'Android',
        'platform': 'android',
        'username': 'alice',
        'audioOutputs': <Map<String, dynamic>>[],
        'activeOutputId': '',
        'isOutputActive': false,
        'volume': 1.0,
        'lastSeenMs': 1000000,
      };
      final desktopDevice = {
        'deviceId': 'dev-desktop',
        'name': 'Linux Desktop',
        'platform': 'linux',
        'username': 'alice',
        'audioOutputs': [
          {'id': 'auto', 'name': 'System Default', 'isDefault': true},
          {'id': 'alsa/hw:1', 'name': 'USB DAC', 'isDefault': false},
        ],
        'activeOutputId': 'auto',
        'isOutputActive': true,
        'volume': 0.8,
        'lastSeenMs': 1000000,
      };

      var rev = 2;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/rest/getSong.view')) {
          final id = req.url.queryParameters['id'] ?? 't1';
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'song': {'id': id, 'title': 'Song $id', 'duration': 180},
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
          return http.Response(
            jsonEncode({
              'session': _sampleSessionJson(
                revision: rev,
                devices: [desktopDevice, phoneDevice],
              ),
              'serverNowMs': 1000000,
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          sentCommands.add(body);
          rev++;
          if (body['command'] == 'setOutput') {
            final target = body['targetDeviceId'] as String;
            final exclusive = body['exclusive'] == true;
            final active = body['active'] == true;
            if (exclusive) {
              desktopDevice['isOutputActive'] = target == 'dev-desktop';
              phoneDevice['isOutputActive'] = target == 'dev-phone';
            } else if (target == 'dev-phone') {
              phoneDevice['isOutputActive'] = active;
            }
            if (body['audioOutputId'] != null && target == 'dev-desktop') {
              desktopDevice['activeOutputId'] = body['audioOutputId'];
            }
          }
          return http.Response(
            jsonEncode({
              'session': _sampleSessionJson(
                revision: rev,
                devices: [desktopDevice, phoneDevice],
              ),
              'serverNowMs': 1000000,
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/sessions/leave')) {
          return http.Response(
            jsonEncode({
              'ok': true,
              'deleted': false,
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
        deviceId: 'dev-phone',
        deviceName: 'Android',
        platform: 'android',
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
          lastAppliedOutputActive = isOutputActive;
        },
        onSessionLeft: () => leftCalled = true,
      );

      // 1. Join session -> remote-control mode
      final joined = await ctrl.joinSession(joinCode: 'K7M9P2');
      expect(joined, isTrue);
      expect(ctrl.state.isRemoteControlling, isTrue);
      expect(ctrl.state.isMultiDevice, isTrue);
      expect(ctrl.state.shouldShowStatusStrip, isTrue);
      expect(applyCount, 1);
      expect(lastAppliedOutputActive, isFalse);

      // 2. Toggle Listen-Along on this device (exclusive: false, active: true)
      await ctrl.toggleListenHere();
      expect(sentCommands.last['command'], 'setOutput');
      expect(sentCommands.last['exclusive'], isFalse);
      expect(sentCommands.last['active'], isTrue);
      expect(ctrl.state.isOutputActive, isTrue);
      expect(ctrl.state.isRemoteControlling, isFalse);
      expect(lastAppliedOutputActive, isTrue);

      // 3. Exclusive handoff to desktop USB DAC
      await ctrl.selectOutputDevice('dev-desktop', audioOutputId: 'alsa/hw:1');
      expect(sentCommands.last['command'], 'setOutput');
      expect(sentCommands.last['exclusive'], isTrue);
      expect(sentCommands.last['audioOutputId'], 'alsa/hw:1');
      expect(ctrl.state.isRemoteControlling, isTrue);
      expect(ctrl.state.primaryRemoteOutputDevice?.activeOutputId, 'alsa/hw:1');

      // 4. Leave session cleanly
      await ctrl.leaveSession();
      expect(ctrl.state.isInSession, isFalse);
      expect(leftCalled, isTrue);

      ctrl.dispose();
      await sseController.close();
      client.close();
    });

    test('SSE closed event clears session state', () async {
      final sseController = StreamController<SessionSseEvent>.broadcast();
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
          return http.Response(
            jsonEncode({
              'session': _sampleSessionJson(revision: 1),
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
        deviceId: 'dev-desktop',
        deviceName: 'Linux Desktop',
        platform: 'linux',
        nowMs: () => 1000000,
        openEvents: (_, _, _) => sseController.stream,
      );

      await ctrl.ensureAutoSessionStarted(
        queue: const [Track(id: 't1', title: 'Track 1')],
        currentIndex: 0,
        playing: true,
        position: Duration.zero,
        shuffle: false,
        repeatMode: 'off',
        volume: 1.0,
      );
      expect(ctrl.state.isInSession, isTrue);

      await ctrl.handleSseEvent(
        const SessionSseEvent(
          type: SessionSseEventType.closed,
          sessionId: 'sess-1',
          serverNowMs: 1005000,
        ),
      );
      expect(ctrl.state.isInSession, isFalse);

      ctrl.dispose();
      await sseController.close();
      client.close();
    });

    test('joinByCode forwards remoteServer for federated joins and omits when null', () async {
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
                'song': {'id': id, 'title': 'Song $id', 'duration': 180},
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          joinBodies.add(body);
          final remote = body['remoteServer'] as String?;
          return http.Response(
            jsonEncode({
              'session': _sampleSessionJson(
                id: remote != null ? 'sess-fed-1' : 'sess-local-1',
                revision: 1,
                remoteServer: remote,
                isFederated: remote != null,
              ),
              'serverNowMs': 1000000,
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/sessions/leave')) {
          return http.Response(
            jsonEncode({'ok': true, 'deleted': false, 'serverNowMs': 1000000}),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final server = _onzokuServer(
        extensions: const [
          OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
          OpenSubsonicExtension(name: 'federatedSessions', versions: [1]),
        ],
      );
      final client = SubsonicClient(server, httpClient: mockHttp);
      final ctrl = SharedSessionController(
        getServer: () => server,
        getClient: () => client,
        isOnline: () => true,
        getAudioOutputs: () => const [],
        getActiveOutputId: () => '',
        deviceId: 'dev-desktop',
        deviceName: 'Linux Desktop',
        platform: 'linux',
        nowMs: () => 1000000,
        openEvents: (_, _, _) => sseController.stream,
      );

      final fedOk = await ctrl.joinByCode(
        'k7m9p2',
        remoteServer: 'https://music.friend.com',
      );
      expect(fedOk, isTrue);
      expect(joinBodies, hasLength(1));
      expect(joinBodies.last['joinCode'], 'K7M9P2');
      expect(joinBodies.last['remoteServer'], 'https://music.friend.com');
      expect(ctrl.state.session?.isFederated, isTrue);
      expect(ctrl.state.session?.remoteServer, 'https://music.friend.com');

      final localOk = await ctrl.joinByCode('ABC123');
      expect(localOk, isTrue);
      expect(joinBodies, hasLength(2));
      expect(joinBodies.last['joinCode'], 'ABC123');
      expect(joinBodies.last.containsKey('remoteServer'), isFalse);
      expect(ctrl.state.session?.isFederated, isFalse);

      ctrl.dispose();
      await sseController.close();
      client.close();
    });

    test('defaultSessionDeviceName prefers sanitized hostname and falls back cleanly', () {
      expect(sanitizeDeviceHostname('rain-desktop'), 'rain-desktop');
      expect(sanitizeDeviceHostname('MacBook-Pro.local'), 'MacBook-Pro');
      expect(sanitizeDeviceHostname('localhost'), isNull);
      expect(sanitizeDeviceHostname('localhost.localdomain'), isNull);
      expect(sanitizeDeviceHostname('  '), isNull);

      expect(
        defaultSessionDeviceName(
          hostnameOverride: 'studio-workstation',
          isLinuxOverride: true,
        ),
        'studio-workstation',
      );
      expect(
        defaultSessionDeviceName(
          hostnameOverride: 'Rain-MBP.local',
          isMacOsOverride: true,
        ),
        'Rain-MBP',
      );
      expect(
        defaultSessionDeviceName(
          hostnameOverride: 'localhost',
          isAndroidOverride: true,
        ),
        'Android',
      );
      expect(
        defaultSessionDeviceName(isWebOverride: true),
        'Web',
      );
    });

    test(
      'retries track metadata hydration on subsequent SSE update after transient Unknown Track fallback',
      () async {
        const peerTrackId = 'fed:sess-1:peer-abc123';
        var getSongAttempts = 0;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': {
                  'id': 'sess-1',
                  'name': 'Listen Along',
                  'ownerUsername': 'host',
                  'joinCode': 'ABC123',
                  'allowOthers': true,
                  'guestAccess': 'queue',
                  'revision': 1,
                  'queue': [peerTrackId],
                  'currentIndex': 0,
                  'playing': true,
                  'positionMs': 0,
                  'positionUpdatedAtMs': 1000000,
                  'shuffle': false,
                  'repeatMode': 'off',
                  'devices': [
                    {
                      'deviceId': 'dev-guest',
                      'name': 'Guest Device',
                      'platform': 'linux',
                      'username': 'alice',
                      'isGuest': false,
                      'isOutputActive': true,
                      'volume': 1.0,
                      'lastSeenMs': 1000000,
                    },
                  ],
                  'isFederated': true,
                  'remoteServer': 'https://host.example.com',
                  'createdAtMs': 999000,
                  'updatedAtMs': 1000000,
                },
                'serverNowMs': 1000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/rest/getSong.view')) {
            getSongAttempts++;
            if (getSongAttempts == 1) {
              // Simulate transient failure on first hydration attempt.
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'failed',
                    'version': '1.16.1',
                    'error': {'code': 70, 'message': 'Track not found'},
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {
                    'id': peerTrackId,
                    'title': 'Guest Routed Track',
                    'artist': 'Peer Artist',
                    'album': 'Peer Album',
                    'duration': 210,
                    'coverArt': peerTrackId,
                  },
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final server = _onzokuServer(
          extensions: const [
            OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
            OpenSubsonicExtension(name: 'federatedSessions', versions: [1]),
          ],
        );
        final client = SubsonicClient(server, httpClient: mockHttp);
        final sseController = StreamController<SessionSseEvent>.broadcast();
        final appliedBatches = <List<Track>>[];

        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-guest',
          deviceName: 'Guest Device',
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
          }) async {
            appliedBatches.add(resolvedTracks);
          },
          onSessionLeft: () {},
        );

        final ok = await ctrl.joinByCode(
          'ABC123',
          remoteServer: 'https://host.example.com',
        );
        expect(ok, isTrue);
        // Wait for initial apply (which gets Unknown Track due to transient 1st failure).
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(appliedBatches, hasLength(1));
        expect(appliedBatches.first.single.title, 'Unknown Track');

        // Emit a subsequent SSE state with the same queue & playback fingerprint (rev 2).
        sseController.add(
          SessionSseEvent(
            type: SessionSseEventType.state,
            session: SharedSession.fromJson({
              'id': 'sess-1',
              'name': 'Listen Along',
              'ownerUsername': 'host',
              'joinCode': 'ABC123',
              'allowOthers': true,
              'guestAccess': 'queue',
              'revision': 2,
              'queue': [peerTrackId],
              'currentIndex': 0,
              'playing': true,
              'positionMs': 0,
              'positionUpdatedAtMs': 1000000,
              'shuffle': false,
              'repeatMode': 'off',
              'devices': [
                {
                  'deviceId': 'dev-guest',
                  'name': 'Guest Device',
                  'platform': 'linux',
                  'username': 'alice',
                  'isGuest': false,
                  'isOutputActive': true,
                  'volume': 1.0,
                  'lastSeenMs': 1001000,
                },
              ],
              'isFederated': true,
              'remoteServer': 'https://host.example.com',
              'createdAtMs': 999000,
              'updatedAtMs': 1001000,
            }),
            serverNowMs: 1001000,
          ),
        );

        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(getSongAttempts, 2);
        expect(appliedBatches, hasLength(2));
        expect(appliedBatches.last.single.title, 'Guest Routed Track');
        expect(appliedBatches.last.single.artist, 'Peer Artist');

        ctrl.dispose();
        await sseController.close();
        client.close();
      },
    );
  });
}
