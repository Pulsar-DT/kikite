import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/scrobble_tracker.dart';
import 'package:kikite/core/desktop/desktop_coordinator.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('SharedSession remoteDeviceCount & totalListenerCount', () {
    Map<String, dynamic> baseSessionJson({
      bool isFederated = false,
      String remoteServer = '',
      int? remoteDeviceCount,
      int localDevices = 1,
    }) => {
      'id': 'sess-fed-1',
      'name': 'Listen-Along',
      'ownerUsername': 'alice',
      'joinCode': 'K7M9P2',
      'allowOthers': true,
      'revision': 3,
      'queue': ['fed:abc:1'],
      'currentIndex': 0,
      'playing': true,
      'positionMs': 5000,
      'positionUpdatedAtMs': 1000000,
      'shuffle': false,
      'repeatMode': 'off',
      'remoteServer': remoteServer,
      'isFederated': isFederated,
      'remoteDeviceCount': ?remoteDeviceCount,
      'devices': [
        for (var i = 0; i < localDevices; i++)
          {
            'deviceId': 'dev-$i',
            'name': 'Device $i',
            'platform': 'linux',
            'username': 'bob',
            'isOutputActive': i == 0,
            'volume': 1.0,
          },
      ],
    };

    test('parses remoteDeviceCount and computes totalListenerCount', () {
      final fed = SharedSession.fromJson(
        baseSessionJson(
          isFederated: true,
          remoteServer: 'https://music.friend.com:8443/sub',
          remoteDeviceCount: 3,
          localDevices: 2,
        ),
      );
      expect(fed.remoteDeviceCount, 3);
      expect(fed.totalListenerCount, 5);
      expect(fed.remoteServerHost, 'music.friend.com:8443');

      final roundTripped = SharedSession.fromJson(fed.toJson());
      expect(roundTripped, fed);
      expect(roundTripped.hashCode, fed.hashCode);

      final updated = fed.copyWith(remoteDeviceCount: 4);
      expect(updated.totalListenerCount, 6);
      expect(updated == fed, isFalse);
    });

    test('ignores remoteDeviceCount when not federated and defaults to 0', () {
      final local = SharedSession.fromJson(
        baseSessionJson(
          isFederated: false,
          remoteDeviceCount: 5,
          localDevices: 2,
        ),
      );
      expect(local.remoteDeviceCount, 5);
      expect(local.totalListenerCount, 2);
      expect(local.remoteServerHost, isNull);

      final missingCount = SharedSession.fromJson(
        baseSessionJson(isFederated: true, remoteServer: 'https://host.org'),
      );
      expect(missingCount.remoteDeviceCount, 0);
      expect(missingCount.totalListenerCount, 1);
      expect(missingCount.remoteServerHost, 'host.org');
    });
  });

  group('DiscordRpcService session payload', () {
    const track = Track(
      id: 't1',
      title: 'Starlight',
      artist: 'Muse',
      album: 'Black Holes',
      duration: 240,
    );
    const cfg = DiscordRpcConfig(
      enabled: true,
      showWhenPaused: true,
      showTimestamps: false,
    );

    test('includes party, buttons, and federated small_text for federated session', () {
      final rpc = DiscordRpcService();
      final payload = rpc.buildActivityPayload(
        config: cfg,
        track: track,
        playing: true,
        position: const Duration(seconds: 20),
        duration: const Duration(seconds: 240),
        session: const DiscordSessionInfo(
          sessionId: 'sess-fed-9',
          listenerCount: 4,
          isFederated: true,
          showInDiscordRpc: true,
          inviteUrl: 'https://music.friend.com/session/K7M9P2',
          remoteServerHost: 'music.friend.com',
        ),
      );

      expect(payload['party'], {
        'id': 'sess-fed-9',
        'size': [4, 4],
      });
      expect(payload['buttons'], [
        {
          'label': 'Join Listen-Along',
          'url': 'https://music.friend.com/session/K7M9P2',
        },
      ]);
      final assets = payload['assets'] as Map<String, dynamic>;
      expect(assets['small_text'], 'Federated Listen-Along');
    });

    test('includes party and Listening together small_text for local multi-device session', () {
      final rpc = DiscordRpcService();
      final payload = rpc.buildActivityPayload(
        config: cfg,
        track: track,
        playing: true,
        position: Duration.zero,
        duration: const Duration(seconds: 240),
        session: const DiscordSessionInfo(
          sessionId: 'sess-local-2',
          listenerCount: 2,
          isFederated: false,
          showInDiscordRpc: true,
          inviteUrl: 'http://insecure.local/session/ABCDEF',
        ),
      );

      expect(payload['party'], {
        'id': 'sess-local-2',
        'size': [2, 2],
      });
      // Non-HTTPS invite URLs must not be sent as Discord buttons.
      expect(payload.containsKey('buttons'), isFalse);
      final assets = payload['assets'] as Map<String, dynamic>;
      expect(assets['small_text'], 'Listening together');
    });

    test('omits party for solo non-federated session and keeps Paused small_text when paused', () {
      final rpc = DiscordRpcService();
      final soloPayload = rpc.buildActivityPayload(
        config: cfg,
        track: track,
        playing: true,
        position: Duration.zero,
        duration: const Duration(seconds: 240),
        session: const DiscordSessionInfo(
          sessionId: 'sess-solo',
          listenerCount: 1,
          isFederated: false,
        ),
      );
      expect(soloPayload.containsKey('party'), isFalse);
      expect(soloPayload.containsKey('buttons'), isFalse);

      final pausedFed = rpc.buildActivityPayload(
        config: cfg,
        track: track,
        playing: false,
        position: Duration.zero,
        duration: const Duration(seconds: 240),
        session: const DiscordSessionInfo(
          sessionId: 'sess-fed-paused',
          listenerCount: 1,
          isFederated: true,
          showInDiscordRpc: true,
        ),
      );
      expect(pausedFed['party'], {
        'id': 'sess-fed-paused',
        'size': [1, 2],
      });
      final assets = pausedFed['assets'] as Map<String, dynamic>;
      expect(assets['small_text'], 'Paused');
      expect(assets['small_image'], 'paused');
    });

    test('buildDiscordSessionInfo derives https invite URL when shareable', () {
      const server = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com/',
        authMode: AuthMode.apiKey,
        username: 'alice',
        credential: 'key',
        isActive: true,
      );
      const session = SharedSession(
        id: 'sess-1',
        name: 'Party',
        ownerUsername: 'alice',
        joinCode: 'K7M9P2',
        allowOthers: true,
        isFederated: true,
        remoteServer: 'https://friend.example.com/',
        remoteDeviceCount: 2,
        devices: [
          SessionDevice(deviceId: 'd1', name: 'Linux', isOutputActive: true),
        ],
      );
      final info = DesktopIntegrationCoordinator.buildDiscordSessionInfo(
        const SharedSessionState(supported: true, session: session),
        server,
      );
      expect(info, isNotNull);
      expect(info!.sessionId, 'sess-1');
      expect(info.listenerCount, 3);
      expect(info.isFederated, isTrue);
      expect(info.inviteUrl, 'https://friend.example.com/session/K7M9P2');
      expect(info.remoteServerHost, 'friend.example.com');
    });

    test(
      'buildDiscordSessionInfo prefers session.publicUrl over local LAN activeServer.baseUrl',
      () {
        const lanServer = ServerConfig(
          id: 'srv-lan',
          name: 'Onzoku LAN',
          baseUrl: 'http://192.168.1.50:4100',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        );
        const session = SharedSession(
          id: 'sess-lan',
          name: 'Living Room',
          ownerUsername: 'alice',
          joinCode: 'K7M9P2',
          allowOthers: true,
          showInDiscordRpc: true,
          publicUrl: 'https://music.example.com/',
          devices: [
            SessionDevice(deviceId: 'd1', name: 'Linux', isOutputActive: true),
            SessionDevice(deviceId: 'd2', name: 'Phone', isOutputActive: false),
          ],
        );
        final info = DesktopIntegrationCoordinator.buildDiscordSessionInfo(
          const SharedSessionState(supported: true, session: session),
          lanServer,
        );
        expect(info, isNotNull);
        expect(info!.listenerCount, 2);
        expect(info.isFederated, isFalse);
        expect(info.inviteUrl, 'https://music.example.com/session/K7M9P2');
      },
    );
  });

  group('Federated track scrobble guard', () {
    test('ScrobbleTracker suppresses play-now and submission for fed: tracks', () {
      final tracker = ScrobbleTracker();
      tracker.startTrack('fed:peer1:track42', const Duration(seconds: 60));

      final ev1 = tracker.onProgress(
        playing: true,
        position: const Duration(seconds: 1),
        wallDelta: const Duration(seconds: 1),
      );
      expect(ev1.sendPlayNow, isFalse);
      expect(ev1.sendSubmission, isFalse);

      final ev2 = tracker.onProgress(
        playing: true,
        position: const Duration(seconds: 40),
        wallDelta: const Duration(seconds: 4),
      );
      expect(ev2.sendPlayNow, isFalse);
      expect(ev2.sendSubmission, isFalse);
      expect(tracker.playNowSent, isFalse);
      expect(tracker.submissionSent, isFalse);
    });

    test('PlaybackController does not call scrobble or reportPlayback for fed: tracks', () async {
      final calledEndpoints = <String>[];
      final mockHttp = MockClient((req) async {
        calledEndpoints.add(req.url.path);
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
        );
      });
      const server = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        username: 'alice',
        credential: 'key',
        isActive: true,
        extensions: [
          OpenSubsonicExtension(name: 'playbackReport', versions: [1]),
        ],
      );
      final client = SubsonicClient(server, httpClient: mockHttp);
      final fakePlayer = FakePlayerService();
      final ctrl = PlaybackController(
        player: fakePlayer,
        getServer: () => server,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
      );

      try {
        await ctrl.playTracks(const [
          Track(
            id: 'fed:peer1:track99',
            title: 'Federated Song',
            artist: 'Friend',
            duration: 120,
          ),
        ]);
        await fakePlayer.play();
        fakePlayer.simulatePosition(const Duration(seconds: 1));
        fakePlayer.simulatePosition(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(
          calledEndpoints.where(
            (p) => p.contains('scrobble') || p.contains('reportPlayback'),
          ),
          isEmpty,
        );
      } finally {
        await ctrl.dispose();
        await fakePlayer.dispose();
        client.close();
      }
    });
  });
}
