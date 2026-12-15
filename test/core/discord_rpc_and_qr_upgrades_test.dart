import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/desktop/desktop_coordinator.dart';
import 'package:kikite/core/desktop/discord_cover_resolver.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

void main() {
  group('DiscordCoverResolver.isPublicUrl & priority none', () {
    test('allows token query param on /publicCover.view and /publicCover', () {
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.com/rest/publicCover.view?id=al-42&token=abc123def',
        ),
        isTrue,
      );
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.com/rest/publicCover?id=al-42&token=abc123def',
        ),
        isTrue,
      );
    });

    test('still rejects token query param on non-publicCover URLs', () {
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.com/rest/getCoverArt.view?id=al-42&token=secret',
        ),
        isFalse,
      );
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.com/api/art?token=secret',
        ),
        isFalse,
      );
    });

    test('still rejects sensitive auth params even on /publicCover.view', () {
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.com/rest/publicCover.view?id=al-42&token=pub&p=secret',
        ),
        isFalse,
      );
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.com/rest/publicCover.view?id=al-42&apikey=secret',
        ),
        isFalse,
      );
      expect(
        DiscordCoverResolver.isPublicUrl(
          'http://192.168.1.20:4533/rest/publicCover.view?id=al-42&token=pub',
        ),
        isFalse,
      );
    });

    test('DiscordImagePriority.none returns null without network calls', () async {
      var httpCalls = 0;
      final mockHttp = MockClient((req) async {
        httpCalls++;
        return http.Response('{}', 200);
      });
      final resolver = DiscordCoverResolver(httpClient: mockHttp);
      const server = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        username: 'alice',
        credential: 'key',
        isActive: true,
      );
      final client = SubsonicClient(server, httpClient: mockHttp);
      try {
        final url = await resolver.resolveCoverUrl(
          track: const Track(
            id: 't1',
            title: 'Song',
            artist: 'Artist',
            album: 'Album',
            albumId: 'al-1',
          ),
          priority: DiscordImagePriority.none,
          server: server,
          client: client,
        );
        expect(url, isNull);
        expect(httpCalls, 0);
      } finally {
        resolver.dispose();
        client.close();
      }
    });

    test('deduplicates concurrent in-flight lookups and retries after transient errors', () async {
      var mbzCalls = 0;
      var shouldFail = true;
      final gate = Completer<void>();

      final mockHttp = MockClient((req) async {
        if (req.url.host == 'musicbrainz.org') {
          mbzCalls++;
          if (shouldFail) {
            await gate.future;
            return http.Response('rate limited', 503);
          }
          return http.Response(
            jsonEncode({
              'release-groups': [
                {'id': '11111111-2222-3333-4444-555555555555'},
              ],
            }),
            200,
          );
        }
        if (req.url.host == 'coverartarchive.org') {
          return http.Response(
            jsonEncode({
              'images': [
                {
                  'front': true,
                  'thumbnails': {
                    'large': 'https://archive.org/download/mbid/front-500.jpg',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final resolver = DiscordCoverResolver(httpClient: mockHttp);
      const track = Track(
        id: 't1',
        title: 'Starlight',
        artist: 'Muse',
        album: 'Black Holes',
      );
      try {
        // Fire two concurrent lookups for the same track while first is in flight.
        final f1 = resolver.resolveCoverUrl(
          track: track,
          priority: DiscordImagePriority.musicbrainz,
          server: null,
        );
        final f2 = resolver.resolveCoverUrl(
          track: track,
          priority: DiscordImagePriority.musicbrainz,
          server: null,
        );
        gate.complete();
        final results = await Future.wait([f1, f2]);
        expect(results, [null, null]);
        // Only a single MusicBrainz request was issued due to _inFlight dedup.
        expect(mbzCalls, 1);

        // Transient 503 must NOT be permanently cached: next lookup succeeds.
        shouldFail = false;
        final recovered = await resolver.resolveCoverUrl(
          track: track,
          priority: DiscordImagePriority.musicbrainz,
          server: null,
        );
        expect(recovered, 'https://archive.org/download/mbid/front-500.jpg');
        expect(mbzCalls, 2);
      } finally {
        resolver.dispose();
      }
    });

    test(
      'R3-K4: _normalizeServerImageUrl clears stale internal port when server.baseUrl uses default port',
      () async {
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getAlbumInfo2.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'albumInfo': {
                    'largeImageUrl':
                        'http://music.example.com:4533/share/img/cover.jpg',
                  },
                },
              }),
              200,
            );
          }
          return http.Response('not found', 404);
        });

        const track = Track(
          id: 't-r3-k4',
          title: 'Song',
          artist: 'Artist',
          album: 'Album',
          albumId: 'al-r3-k4',
        );

        // Default HTTPS port (no explicit port in baseUrl): stale :4533 must be stripped.
        const httpsDefaultServer = ServerConfig(
          id: 'srv-https-default',
          name: 'Onzoku',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        );
        final httpsClient = SubsonicClient(
          httpsDefaultServer,
          httpClient: mockHttp,
        );
        final resolver = DiscordCoverResolver(httpClient: mockHttp);

        // Default HTTP port (no explicit port in baseUrl): stale :4533 must be stripped.
        const httpDefaultServer = ServerConfig(
          id: 'srv-http-default',
          name: 'Onzoku HTTP',
          baseUrl: 'http://music.example.com',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        );
        final httpClient = SubsonicClient(
          httpDefaultServer,
          httpClient: mockHttp,
        );

        // Explicit custom port in baseUrl: port must be rewritten to 8443.
        const httpsCustomPortServer = ServerConfig(
          id: 'srv-https-custom',
          name: 'Onzoku Custom',
          baseUrl: 'https://music.example.com:8443',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        );
        final customClient = SubsonicClient(
          httpsCustomPortServer,
          httpClient: mockHttp,
        );

        try {
          final httpsUrl = await resolver.resolveCoverUrl(
            track: track,
            priority: DiscordImagePriority.server,
            server: httpsDefaultServer,
            client: httpsClient,
          );
          expect(httpsUrl, 'https://music.example.com/share/img/cover.jpg');

          final httpUrl = await resolver.resolveCoverUrl(
            track: track,
            priority: DiscordImagePriority.server,
            server: httpDefaultServer,
            client: httpClient,
          );
          expect(httpUrl, 'http://music.example.com/share/img/cover.jpg');

          final customUrl = await resolver.resolveCoverUrl(
            track: track,
            priority: DiscordImagePriority.server,
            server: httpsCustomPortServer,
            client: customClient,
          );
          expect(
            customUrl,
            'https://music.example.com:8443/share/img/cover.jpg',
          );
        } finally {
          resolver.dispose();
          httpsClient.close();
          httpClient.close();
          customClient.close();
        }
      },
    );
  });

  group('Per-session showInDiscordRpc toggle', () {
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

    test('buildActivityPayload omits party and buttons when showInDiscordRpc is false', () {
      final rpc = DiscordRpcService();
      final payload = rpc.buildActivityPayload(
        config: cfg,
        track: track,
        playing: true,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 240),
        session: const DiscordSessionInfo(
          sessionId: 'sess-hidden',
          listenerCount: 4,
          isFederated: true,
          showInDiscordRpc: false,
          inviteUrl: 'https://music.example.com/session/ABCDEF',
        ),
      );
      expect(payload.containsKey('party'), isFalse);
      expect(payload.containsKey('buttons'), isFalse);
    });

    test('buildActivityPayload includes party and buttons only when showInDiscordRpc is true', () {
      final rpc = DiscordRpcService();
      final payload = rpc.buildActivityPayload(
        config: cfg,
        track: track,
        playing: true,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 240),
        session: const DiscordSessionInfo(
          sessionId: 'sess-visible',
          listenerCount: 3,
          isFederated: false,
          showInDiscordRpc: true,
          inviteUrl: 'https://music.example.com/session/ABCDEF',
        ),
      );
      expect(payload['party'], {
        'id': 'sess-visible',
        'size': [3, 3],
      });
      expect(payload['buttons'], [
        {
          'label': 'Join Listen-Along',
          'url': 'https://music.example.com/session/ABCDEF',
        },
      ]);
    });

    test('SharedSession parses showInDiscordRpc (default false) and forwards to DiscordSessionInfo', () {
      final defaultSess = SharedSession.fromJson(const {
        'id': 's1',
        'name': 'Party',
        'ownerUsername': 'alice',
        'joinCode': 'K7M9P2',
        'allowOthers': true,
      });
      expect(defaultSess.showInDiscordRpc, isFalse);

      final enabledSess = SharedSession.fromJson(const {
        'id': 's1',
        'name': 'Party',
        'ownerUsername': 'alice',
        'joinCode': 'K7M9P2',
        'allowOthers': true,
        'showInDiscordRpc': true,
        'devices': [
          {'deviceId': 'd1', 'name': 'A', 'isOutputActive': true},
          {'deviceId': 'd2', 'name': 'B', 'isOutputActive': true},
        ],
      });
      expect(enabledSess.showInDiscordRpc, isTrue);
      expect(SharedSession.fromJson(enabledSess.toJson()), enabledSess);

      final info = DesktopIntegrationCoordinator.buildDiscordSessionInfo(
        SharedSessionState(supported: true, session: enabledSess),
        const ServerConfig(
          id: 'srv-1',
          name: 'Onzoku',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        ),
      );
      expect(info, isNotNull);
      expect(info!.showInDiscordRpc, isTrue);
    });

    test(
      'solo host with allowOthers + showInDiscordRpc + https emits party and Join Listen-Along button',
      () {
        const httpsServer = ServerConfig(
          id: 'srv-1',
          name: 'Onzoku',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        );
        const soloShareable = SharedSession(
          id: 'sess-solo-share',
          name: 'Solo Host Room',
          ownerUsername: 'alice',
          joinCode: 'K7M9P2',
          allowOthers: true,
          showInDiscordRpc: true,
          devices: [
            SessionDevice(
              deviceId: 'd1',
              name: 'Linux',
              isOutputActive: true,
            ),
          ],
        );

        final info = DesktopIntegrationCoordinator.buildDiscordSessionInfo(
          const SharedSessionState(supported: true, session: soloShareable),
          httpsServer,
        );
        expect(info, isNotNull);
        expect(info!.listenerCount, 1);
        expect(info.showInDiscordRpc, isTrue);
        expect(info.inviteUrl, 'https://music.example.com/session/K7M9P2');

        final rpc = DiscordRpcService();
        final payload = rpc.buildActivityPayload(
          config: cfg,
          track: track,
          playing: true,
          position: const Duration(seconds: 10),
          duration: const Duration(seconds: 240),
          session: info,
        );
        expect(payload['party'], {
          'id': 'sess-solo-share',
          'size': [1, 2],
        });
        expect(payload['buttons'], [
          {
            'label': 'Join Listen-Along',
            'url': 'https://music.example.com/session/K7M9P2',
          },
        ]);

        // Solo host with non-HTTPS URL omits party and buttons.
        const lanServer = ServerConfig(
          id: 'srv-lan',
          name: 'Onzoku LAN',
          baseUrl: 'http://192.168.1.50:4533',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        );
        final lanInfo = DesktopIntegrationCoordinator.buildDiscordSessionInfo(
          const SharedSessionState(supported: true, session: soloShareable),
          lanServer,
        );
        expect(lanInfo, isNotNull);
        expect(lanInfo!.inviteUrl, isNull);
        final lanPayload = rpc.buildActivityPayload(
          config: cfg,
          track: track,
          playing: true,
          position: const Duration(seconds: 10),
          duration: const Duration(seconds: 240),
          session: lanInfo,
        );
        expect(lanPayload.containsKey('party'), isFalse);
        expect(lanPayload.containsKey('buttons'), isFalse);

        // Solo host with showInDiscordRpc=false returns null from buildDiscordSessionInfo.
        const hiddenSolo = SharedSession(
          id: 'sess-solo-hidden',
          name: 'Solo Hidden',
          ownerUsername: 'alice',
          joinCode: 'K7M9P2',
          allowOthers: true,
          showInDiscordRpc: false,
          devices: [
            SessionDevice(
              deviceId: 'd1',
              name: 'Linux',
              isOutputActive: true,
            ),
          ],
        );
        expect(
          DesktopIntegrationCoordinator.buildDiscordSessionInfo(
            const SharedSessionState(supported: true, session: hiddenSolo),
            httpsServer,
          ),
          isNull,
        );
      },
    );

    test('setOnzokuSessionDiscordRpc calls /rest/onzoku/sessions/command with setDiscordRpc', () async {
      Map<String, dynamic>? capturedBody;
      String? capturedPath;
      final mockHttp = MockClient((req) async {
        capturedPath = req.url.path;
        capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'version': '1.16.1',
              'serverNowMs': 1700000000000,
              'session': {
                'id': 'sess-9',
                'name': 'Party',
                'ownerUsername': 'alice',
                'joinCode': 'XYZ123',
                'allowOthers': true,
                'showInDiscordRpc': true,
              },
            },
          }),
          200,
        );
      });
      final client = SubsonicClient(
        const ServerConfig(
          id: 'srv-1',
          name: 'Onzoku',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        ),
        httpClient: mockHttp,
      );
      try {
        final updated = await client.setOnzokuSessionDiscordRpc(
          'sess-9',
          enabled: true,
          deviceId: 'dev-1',
        );
        expect(capturedPath, '/rest/onzoku/sessions/command');
        expect(capturedBody?['sessionId'], 'sess-9');
        expect(capturedBody?['command'], 'setDiscordRpc');
        expect(capturedBody?['showInDiscordRpc'], isTrue);
        expect(capturedBody?['deviceId'], 'dev-1');
        expect(updated.showInDiscordRpc, isTrue);
      } finally {
        client.close();
      }
    });
  });

  group('OnzokuDiscordPresenceConfig & OnzokuDiscordQrSession parsing', () {
    test('OnzokuDiscordPresenceConfig parses full option parity and defaults', () {
      final defaults = OnzokuDiscordPresenceConfig.fromJson(const {
        'discordPresence': {'enabled': true, 'hasToken': true},
      });
      expect(defaults.enabled, isTrue);
      expect(defaults.hasToken, isTrue);
      expect(defaults.showWhenPaused, isTrue);
      expect(defaults.displayType, 0);
      expect(defaults.activityType, 2);
      expect(defaults.showTimestamps, isTrue);
      expect(defaults.imagePriority, 'server');
      expect(defaults.clientId, DiscordRpcConfig.defaultClientId);

      final custom = OnzokuDiscordPresenceConfig.fromJson(const {
        'discordPresence': {
          'enabled': true,
          'hasToken': true,
          'showWhenPaused': false,
          'displayType': 2,
          'activityType': 0,
          'showTimestamps': false,
          'imagePriority': 'none',
          'clientId': '123456789012345678',
          'status': 'connected',
          'connectedSince': 1700000000,
        },
      });
      expect(custom.showWhenPaused, isFalse);
      expect(custom.displayType, 2);
      expect(custom.activityType, 0);
      expect(custom.showTimestamps, isFalse);
      expect(custom.imagePriority, 'none');
      expect(custom.effectiveImagePriority, DiscordImagePriority.none);
      expect(custom.clientId, '123456789012345678');
      expect(custom.status, 'connected');
      expect(custom.connectedSince, 1700000000);
    });

    test('OnzokuDiscordQrSession parses wrapped and unwrapped JSON', () {
      final pending = OnzokuDiscordQrSession.fromJson(const {
        'discordQr': {
          'sessionId': 'qr-1',
          'qrUrl': 'https://discord.com/ra/fingerprint123',
          'status': 'pending',
          'expiresAt': '2026-12-14T07:00:00Z',
        },
      });
      expect(pending.sessionId, 'qr-1');
      expect(pending.qrUrl, 'https://discord.com/ra/fingerprint123');
      expect(pending.status, 'pending');
      expect(pending.expiresAt, '2026-12-14T07:00:00Z');
      expect(pending.isTerminal, isFalse);
      expect(pending.isCompleted, isFalse);

      final completed = OnzokuDiscordQrSession.fromJson(const {
        'sessionId': 'qr-1',
        'status': 'completed',
        'username': 'rain#0001',
      });
      expect(completed.username, 'rain#0001');
      expect(completed.isCompleted, isTrue);
      expect(completed.isTerminal, isTrue);

      final failed = OnzokuDiscordQrSession.fromJson(const {
        'discordQr': {
          'sessionId': 'qr-2',
          'status': 'expired',
          'error': 'QR login timed out',
        },
      });
      expect(failed.error, 'QR login timed out');
      expect(failed.isCompleted, isFalse);
      expect(failed.isTerminal, isTrue);
    });

    test('QR login API endpoints hit start, status, and cancel', () async {
      final calls = <String>[];
      final mockHttp = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.url.path.endsWith('/qr/start')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'discordQr': {
                  'sessionId': 'qr-42',
                  'qrUrl': 'https://discord.com/ra/abc',
                  'status': 'pending',
                },
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/qr/status')) {
          expect(req.url.queryParameters['sessionId'], 'qr-42');
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'discordQr': {
                  'sessionId': 'qr-42',
                  'status': 'scanned',
                  'username': 'alice',
                },
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/qr/cancel')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['sessionId'], 'qr-42');
          return http.Response(
            jsonEncode({
              'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final client = SubsonicClient(
        const ServerConfig(
          id: 'srv-1',
          name: 'Onzoku',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          username: 'alice',
          credential: 'key',
          isActive: true,
        ),
        httpClient: mockHttp,
      );
      try {
        final started = await client.startOnzokuDiscordQrLogin();
        expect(started.sessionId, 'qr-42');
        expect(started.qrUrl, 'https://discord.com/ra/abc');

        final status = await client.getOnzokuDiscordQrStatus('qr-42');
        expect(status.status, 'scanned');
        expect(status.username, 'alice');

        await client.cancelOnzokuDiscordQrLogin('qr-42');
        expect(calls, [
          'POST /rest/onzoku/discordPresence/qr/start',
          'GET /rest/onzoku/discordPresence/qr/status',
          'POST /rest/onzoku/discordPresence/qr/cancel',
        ]);
      } finally {
        client.close();
      }
    });
  });
}
