import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/sessions/guest_session_client.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';
import 'package:kikite/features/sessions/guest_join_dialog.dart';

import '../helpers/fake_player_service.dart';

ServerConfig _onzokuServer({
  required String id,
  required String baseUrl,
  bool federated = false,
}) => ServerConfig(
  id: id,
  name: 'Onzoku $id',
  baseUrl: baseUrl,
  username: 'alice',
  credential: 'tok',
  authMode: AuthMode.apiKey,
  serverType: 'onzoku',
  extensions: [
    const OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
    if (federated)
      const OpenSubsonicExtension(name: 'federatedSessions', versions: [1]),
    OpenSubsonicExtension(
      name: 'onzoku',
      versions: const [1],
      capabilities: [
        'sharedSessions',
        if (federated) 'federatedSessions',
      ],
    ),
  ],
);

ServerConfig _navidromeServer({
  required String id,
  required String baseUrl,
}) => ServerConfig(
  id: id,
  name: 'Navidrome',
  baseUrl: baseUrl,
  username: 'bob',
  credential: 'pw',
  authMode: AuthMode.token,
  serverType: 'navidrome',
);

Map<String, dynamic> _guestSessionJson({
  String id = 'sess-guest-1',
  String joinCode = 'K7M9P2',
  int revision = 1,
  List<String> queue = const ['tr-1'],
  int currentIndex = 0,
  bool playing = true,
  int positionMs = 12000,
  String guestAccess = 'control',
  bool guestOutputActive = false,
  String guestDeviceId = 'dev-guest',
  String guestName = 'Taylor',
}) => {
  'id': id,
  'name': 'Friday Night Mix',
  'ownerUsername': 'hostuser',
  'joinCode': joinCode,
  'allowOthers': true,
  'guestAccess': guestAccess,
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': 1700000000000,
  'startAtMs': 0,
  'seekRevision': 0,
  'shuffle': false,
  'repeatMode': 'off',
  'devices': [
    {
      'deviceId': 'dev-host',
      'name': 'Host Desktop',
      'platform': 'linux',
      'username': 'hostuser',
      'isGuest': false,
      'isOutputActive': true,
      'volume': 1.0,
      'lastSeenMs': 1700000000000,
    },
    {
      'deviceId': guestDeviceId,
      'name': guestName,
      'platform': 'linux',
      'username': 'guest:$guestName',
      'isGuest': true,
      'isOutputActive': guestOutputActive,
      'volume': 1.0,
      'lastSeenMs': 1700000000000,
    },
  ],
};

void main() {
  group('resolveSessionJoinStrategy fallback decision tree', () {
    test('matches saved Onzoku server for authenticated direct join', () {
      final local = _onzokuServer(
        id: 'srv-1',
        baseUrl: 'https://music.friend.com/',
      );
      final other = _onzokuServer(
        id: 'srv-2',
        baseUrl: 'https://my.onzoku.local',
        federated: true,
      );
      final res = resolveSessionJoinStrategy(
        savedServers: [other, local],
        activeServer: other,
        serverUrl: 'https://music.friend.com',
      );
      expect(res.mode, SessionJoinMode.authenticatedDirect);
      expect(res.matchedServerId, 'srv-1');
    });

    test('uses federated join when active Onzoku server has federation enabled', () {
      final mine = _onzokuServer(
        id: 'srv-mine',
        baseUrl: 'https://my.onzoku.local',
        federated: true,
      );
      final res = resolveSessionJoinStrategy(
        savedServers: [mine],
        activeServer: mine,
        serverUrl: 'https://remote.onzoku.example',
      );
      expect(res.mode, SessionJoinMode.federated);
      expect(res.remoteServerUrl, 'https://remote.onzoku.example');
    });

    test('falls back to temporary guest when zero servers are configured', () {
      final res = resolveSessionJoinStrategy(
        savedServers: const [],
        activeServer: null,
        serverUrl: 'https://remote.onzoku.example',
      );
      expect(res.mode, SessionJoinMode.temporaryGuest);
      expect(res.remoteServerUrl, 'https://remote.onzoku.example');
    });

    test('falls back to temporary guest when active server is non-Onzoku (Navidrome)', () {
      final navi = _navidromeServer(
        id: 'srv-navi',
        baseUrl: 'https://navi.example.com',
      );
      final res = resolveSessionJoinStrategy(
        savedServers: [navi],
        activeServer: navi,
        serverUrl: 'https://remote.onzoku.example',
      );
      expect(res.mode, SessionJoinMode.temporaryGuest);
      expect(res.remoteServerUrl, 'https://remote.onzoku.example');
    });

    test('falls back to temporary guest when active Onzoku server lacks federation', () {
      final noFed = _onzokuServer(
        id: 'srv-nofed',
        baseUrl: 'https://my.onzoku.local',
        federated: false,
      );
      final res = resolveSessionJoinStrategy(
        savedServers: [noFed],
        activeServer: noFed,
        serverUrl: 'https://remote.onzoku.example',
      );
      expect(res.mode, SessionJoinMode.temporaryGuest);
      expect(res.remoteServerUrl, 'https://remote.onzoku.example');
    });
  });

  group('Temporary Guest Listen-Along Mode', () {
    test(
      'joins with zero configured servers, resolves guest track/stream/cover/lyrics with guestToken, handles SSE updates & commands, and tears down cleanly without writing to AppDatabase',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final requests = <({String method, Uri uri, Map<String, String> headers, Map<String, dynamic>? body})>[];
        var currentRev = 1;
        var currentOutputActive = false;

        final mockHttp = MockClient((req) async {
          Map<String, dynamic>? body;
          if (req.body.isNotEmpty) {
            body = jsonDecode(req.body) as Map<String, dynamic>;
          }
          requests.add((
            method: req.method,
            uri: req.url,
            headers: Map<String, String>.from(req.headers),
            body: body,
          ));

          final path = req.url.path;
          if (path.endsWith('/rest/onzoku/sessions/guest/join')) {
            return http.Response(
              jsonEncode({
                'session': _guestSessionJson(
                  revision: currentRev,
                  guestOutputActive: false,
                ),
                'guestToken': 'gtok-secret-123',
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/rest/onzoku/sessions/guest/track')) {
            final id = req.url.queryParameters['id'] ?? '';
            return http.Response(
              jsonEncode({
                'track': {
                  'id': id,
                  'title': id == 'tr-1' ? 'Starlight' : 'Midnight City',
                  'artist': 'Guest Artist',
                  'album': 'Guest Album',
                  'duration': 240,
                  'coverArt': 'cov-$id',
                },
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/rest/onzoku/sessions/guest/lyrics')) {
            return http.Response(
              jsonEncode({
                'structuredLyrics': [
                  {
                    'displayArtist': 'Guest Artist',
                    'displayTitle': 'Starlight',
                    'lang': 'en',
                    'synced': true,
                    'line': [
                      {'start': 1000, 'value': 'First line'},
                    ],
                  },
                ],
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/rest/onzoku/sessions/guest/command')) {
            final cmd = body?['command'] as String? ?? '';
            currentRev++;
            if (cmd == 'setOutput') {
              currentOutputActive = body?['active'] == true;
            }
            return http.Response(
              jsonEncode({
                'session': _guestSessionJson(
                  revision: currentRev,
                  playing: cmd == 'pause' ? false : true,
                  guestOutputActive: currentOutputActive,
                ),
                'serverNowMs': 1700000001000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/rest/onzoku/sessions/guest/leave')) {
            return http.Response(
              jsonEncode({
                'ok': true,
                'deleted': false,
                'serverNowMs': 1700000002000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        });

        final guestSseCtrl = StreamController<SessionSseEvent>.broadcast();
        addTearDown(guestSseCtrl.close);
        GuestSessionCredentials? openedSseCreds;

        final guestClient = GuestSessionClient(httpClient: mockHttp);
        final player = FakePlayerService();
        final playback = PlaybackController(
          player: player,
          getServer: () => null,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getMobileQualityPreset: () => AudioQualityPreset.max,
          getAdaptiveQuality: () => false,
          getNetworkCondition: () => NetworkCondition.wifi,
          getGaplessEnabled: () => true,
          getReplayGainMode: () => ReplayGainMode.off,
        );
        addTearDown(playback.dispose);

        final sessionCtrl = SharedSessionController(
          getServer: () => null,
          getClient: () => null,
          isOnline: () => false, // Even when no server is reachable!
          isDeviceOffline: () => false,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-guest',
          deviceName: 'My Laptop',
          platform: 'linux',
          guestClient: guestClient,
          openGuestEvents: (_, creds, _) {
            openedSseCreds = creds;
            return guestSseCtrl.stream;
          },
          nowMs: () => 1700000000000,
        );
        addTearDown(sessionCtrl.dispose);
        playback.attachSharedSession(sessionCtrl);

        // 1. Join as temporary guest with zero servers configured.
        final ok = await sessionCtrl.joinGuestSession(
          serverUrl: 'https://host.onzoku.example',
          joinCode: 'k7m9p2',
          displayName: 'Taylor',
        );
        expect(ok, isTrue);
        expect(sessionCtrl.state.isGuestSession, isTrue);
        expect(sessionCtrl.state.isInSession, isTrue);
        expect(sessionCtrl.state.guestCredentials?.guestToken, 'gtok-secret-123');
        expect(sessionCtrl.state.guestCredentials?.serverUrl, 'https://host.onzoku.example');
        expect(sessionCtrl.state.guestServerHost, 'host.onzoku.example');
        expect(openedSseCreds?.guestToken, 'gtok-secret-123');

        // Verify join request payload matched Onzoku's GuestJoinRequest schema.
        final joinReq = requests.firstWhere(
          (r) => r.uri.path.endsWith('/rest/onzoku/sessions/guest/join'),
        );
        expect(joinReq.method, 'POST');
        expect(joinReq.body?['code'], 'K7M9P2');
        expect(joinReq.body?['deviceId'], 'dev-guest');
        expect(joinReq.body?['deviceName'], 'Taylor');

        // Verify track metadata was fetched via /guest/track with guestToken,
        // and coverArt was rewritten to /guest/coverArt with guestToken.
        final trackReq = requests.firstWhere(
          (r) => r.uri.path.endsWith('/rest/onzoku/sessions/guest/track'),
        );
        expect(trackReq.uri.queryParameters['sessionId'], 'sess-guest-1');
        expect(trackReq.uri.queryParameters['code'], 'K7M9P2');
        expect(trackReq.uri.queryParameters['id'], 'tr-1');
        expect(trackReq.uri.queryParameters['guestToken'], 'gtok-secret-123');
        expect(trackReq.headers['X-Onzoku-Session-Token'], 'gtok-secret-123');

        final cachedTrack = sessionCtrl.cachedTrack('tr-1');
        expect(cachedTrack, isNotNull);
        expect(cachedTrack!.title, 'Starlight');
        final coverUri = buildCoverArtUri(null, cachedTrack.coverArt, size: 256);
        expect(coverUri, isNotNull);
        expect(coverUri!.path, endsWith('/rest/onzoku/sessions/guest/coverArt'));
        expect(coverUri.queryParameters['guestToken'], 'gtok-secret-123');
        expect(coverUri.queryParameters['id'], 'tr-1');
        expect(coverUri.queryParameters['size'], '256');

        // Verify PlaybackController opened a stream using /guest/stream + guestToken.
        expect(player.sources, isNotEmpty);
        final streamUri = Uri.parse(player.sources.first.uri);
        expect(streamUri.path, endsWith('/rest/onzoku/sessions/guest/stream'));
        expect(streamUri.queryParameters['sessionId'], 'sess-guest-1');
        expect(streamUri.queryParameters['code'], 'K7M9P2');
        expect(streamUri.queryParameters['id'], 'tr-1');
        expect(streamUri.queryParameters['guestToken'], 'gtok-secret-123');

        // Verify guest lyrics endpoint uses guestToken.
        final lyrics = await sessionCtrl.fetchGuestLyrics('tr-1', enhanced: true);
        expect(lyrics, hasLength(1));
        expect(lyrics.first.lines.first.value, 'First line');
        final lyricsReq = requests.firstWhere(
          (r) => r.uri.path.endsWith('/rest/onzoku/sessions/guest/lyrics'),
        );
        expect(lyricsReq.uri.queryParameters['guestToken'], 'gtok-secret-123');
        expect(lyricsReq.headers['X-Onzoku-Session-Token'], 'gtok-secret-123');

        // Verify SSE state update resolves a new track via /guest/track and updates playback.
        guestSseCtrl.add(
          SessionSseEvent(
            type: SessionSseEventType.state,
            serverNowMs: 1700000001500,
            session: SharedSession.fromJson(
              _guestSessionJson(
                revision: 5,
                queue: const ['tr-1', 'tr-2'],
                currentIndex: 1,
                playing: true,
                guestOutputActive: true,
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(sessionCtrl.state.sseConnected, isTrue);
        expect(sessionCtrl.cachedTrack('tr-2')?.title, 'Midnight City');
        expect(playback.state.currentTrack?.id, 'tr-2');

        // Verify playback command routes via /guest/command with guestToken.
        await sessionCtrl.sendCommand('pause');
        final pauseReq = requests.lastWhere(
          (r) => r.uri.path.endsWith('/rest/onzoku/sessions/guest/command'),
        );
        expect(pauseReq.body?['command'], 'pause');
        expect(pauseReq.body?['guestToken'], 'gtok-secret-123');
        expect(pauseReq.headers['X-Onzoku-Session-Token'], 'gtok-secret-123');

        // Verify NO permanent server row was written to AppDatabase.
        expect(await db.loadServers(), isEmpty);

        // Verify clean teardown on leaveSession().
        await sessionCtrl.leaveSession();
        final leaveReq = requests.firstWhere(
          (r) => r.uri.path.endsWith('/rest/onzoku/sessions/guest/leave'),
        );
        expect(leaveReq.body?['sessionId'], 'sess-guest-1');
        expect(leaveReq.body?['deviceId'], 'dev-guest');
        expect(leaveReq.body?['guestToken'], 'gtok-secret-123');
        expect(leaveReq.headers['X-Onzoku-Session-Token'], 'gtok-secret-123');

        expect(sessionCtrl.state.isInSession, isFalse);
        expect(sessionCtrl.state.isGuestSession, isFalse);
        expect(sessionCtrl.state.guestCredentials, isNull);
        expect(sessionCtrl.state.sseConnected, isFalse);
        expect(sessionCtrl.cachedTrack('tr-1'), isNull);
        expect(playback.state.playing, isFalse);
        expect(playback.state.queue.isEmpty, isTrue);
        expect(await db.loadServers(), isEmpty);
      },
    );

    test(
      'joins as temporary guest alongside a non-federated server and cleans up when host ends session (SSE closed)',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final nonFedServer = _onzokuServer(
          id: 'srv-local-nofed',
          baseUrl: 'https://local.onzoku.test',
          federated: false,
        );
        await db.upsertServer(nonFedServer);
        final serversBefore = await db.loadServers();
        expect(serversBefore, hasLength(1));

        var localServerCalled = false;
        final localClient = SubsonicClient(
          nonFedServer,
          httpClient: MockClient((_) async {
            localServerCalled = true;
            return http.Response('should not be called', 500);
          }),
        );

        final guestHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/sessions/guest/join')) {
            return http.Response(
              jsonEncode({
                'session': _guestSessionJson(guestOutputActive: true),
                'guestToken': 'gtok-nofed-999',
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/guest/track')) {
            return http.Response(
              jsonEncode({
                'track': {
                  'id': 'tr-1',
                  'title': 'Remote Song',
                  'artist': 'Remote Artist',
                  'duration': 200,
                },
                'serverNowMs': 1700000000000,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        });

        final guestSseCtrl = StreamController<SessionSseEvent>.broadcast();
        addTearDown(guestSseCtrl.close);

        final player = FakePlayerService();
        final playback = PlaybackController(
          player: player,
          getServer: () => nonFedServer,
          getClient: () => localClient,
          getQualityPreset: () => AudioQualityPreset.max,
          getMobileQualityPreset: () => AudioQualityPreset.max,
          getAdaptiveQuality: () => false,
          getNetworkCondition: () => NetworkCondition.wifi,
          getGaplessEnabled: () => true,
          getReplayGainMode: () => ReplayGainMode.off,
        );
        addTearDown(playback.dispose);

        final sessionCtrl = SharedSessionController(
          getServer: () => nonFedServer,
          getClient: () => localClient,
          isOnline: () => true,
          isDeviceOffline: () => false,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-guest',
          deviceName: 'My Laptop',
          platform: 'linux',
          guestClient: GuestSessionClient(httpClient: guestHttp),
          openGuestEvents: (_, _, _) => guestSseCtrl.stream,
          nowMs: () => 1700000000000,
        );
        addTearDown(sessionCtrl.dispose);
        playback.attachSharedSession(sessionCtrl);

        final ok = await sessionCtrl.joinGuestSession(
          serverUrl: 'https://friend.onzoku.example',
          joinCode: 'K7M9P2',
          displayName: 'Alice',
        );
        expect(ok, isTrue);
        expect(localServerCalled, isFalse);
        expect(sessionCtrl.state.isGuestSession, isTrue);
        expect(playback.state.currentTrack?.title, 'Remote Song');

        // Host ends the session -> SSE emits `closed`.
        guestSseCtrl.add(
          const SessionSseEvent(
            type: SessionSseEventType.closed,
            serverNowMs: 1700000005000,
            sessionId: 'sess-guest-1',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(sessionCtrl.state.isInSession, isFalse);
        expect(sessionCtrl.state.isGuestSession, isFalse);
        expect(sessionCtrl.state.guestCredentials, isNull);
        expect(playback.state.playing, isFalse);
        expect(playback.state.queue.isEmpty, isTrue);

        // Database still contains ONLY the original saved server.
        final serversAfter = await db.loadServers();
        expect(serversAfter, hasLength(1));
        expect(serversAfter.single.id, nonFedServer.id);
      },
    );
  });
}
