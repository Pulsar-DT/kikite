import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('subsonic auth and URL building', () {
    test('normalizeServerUrl adds https and strips trailing slash or /rest', () {
      expect(normalizeServerUrl('music.example.com/'), 'https://music.example.com');
      expect(normalizeServerUrl('http://127.0.0.1:4500/rest/'), 'http://127.0.0.1:4500');
      expect(normalizeServerUrl('  '), '');
    });

    test('buildAuthParams supports apiKey, salted MD5 token, and legacy u/p', () {
      const apiKeySrv = ServerConfig(
        id: '1',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'secret-key',
      );
      final pApi = buildAuthParams(apiKeySrv, clientName: 'Kikite Test');
      expect(pApi['apiKey'], 'secret-key');
      expect(pApi['u'], isNull);
      expect(pApi['c'], 'Kikite Test');
      expect(pApi['f'], 'json');

      const tokSrv = ServerConfig(
        id: '2',
        name: 'Tok',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.token,
        username: 'alice',
        credential: 'hunter2',
      );
      final pTok = buildAuthParams(tokSrv, saltOverride: 'abc123');
      expect(pTok['u'], 'alice');
      expect(pTok['s'], 'abc123');
      expect(pTok['t'], 'c402b3eac5900b52527b1f83f2fc94b3');

      const legSrv = ServerConfig(
        id: '3',
        name: 'Leg',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.legacy,
        username: 'bob',
        credential: 'pw',
      );
      final pLeg = buildAuthParams(legSrv);
      expect(pLeg['u'], 'bob');
      expect(pLeg['p'], 'pw');
    });

    test('buildCoverArtUri keeps publicCover URLs intact and signs IDs', () {
      const srv = ServerConfig(
        id: '1',
        name: 'Onzoku',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
      );
      final pub = buildCoverArtUri(
        srv,
        'http://127.0.0.1:4500/rest/publicCover.view?id=al-1&token=tok',
        size: 120,
      );
      expect(pub.toString(), 'http://127.0.0.1:4500/rest/publicCover.view?id=al-1&token=tok&size=120');

      final signed = buildCoverArtUri(srv, 'al-1', size: 220);
      expect(signed!.path, '/rest/getCoverArt.view');
      expect(signed.queryParameters['id'], 'al-1');
      expect(signed.queryParameters['apiKey'], 'k1');
      expect(signed.queryParameters['size'], '220');
    });
  });

  group('SubsonicClient envelope and capability probing', () {
    test('probeServer detects onzoku/v1 extension and adminRole', () async {
      final mock = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/ping.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'type': 'Onzoku',
                'serverVersion': '1.50.0',
                'openSubsonic': true,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/getOpenSubsonicExtensions.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'openSubsonicExtensions': [
                  {'name': 'songLyrics', 'versions': [1, 2]},
                  {'name': 'onzoku/v1', 'versions': [1]},
                ],
              },
            }),
            200,
          );
        }
        if (path.endsWith('/tokenInfo.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'tokenInfo': {'username': 'admin'},
              },
            }),
            200,
          );
        }
        if (path.endsWith('/getUser.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'user': {'username': 'admin', 'adminRole': true},
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      const srv = ServerConfig(
        id: 'onzoku1',
        name: 'My Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'api-key',
      );
      final client = SubsonicClient(srv, httpClient: mock);
      final probe = await client.probeServer();
      expect(probe.serverType, 'Onzoku');
      expect(probe.isAdmin, isTrue);
      expect(probe.resolvedUsername, 'admin');
      expect(probe.onzokuVersion, '1');

      final updated = srv.copyWith(
        serverType: probe.serverType,
        onzokuVersion: probe.onzokuVersion,
        isAdmin: probe.isAdmin,
        extensions: probe.extensions,
      );
      expect(updated.isOnzoku, isTrue);
      expect(updated.canOpenAdmin, isTrue);
      expect(updated.supportsExtension('songLyrics', minVersion: 2), isTrue);
    });

    test('maps failed subsonic-response status into SubsonicException', () async {
      final mock = MockClient((_) async => http.Response(
        jsonEncode({
          'subsonic-response': {
            'status': 'failed',
            'error': {'code': 40, 'message': 'Wrong username or password'},
          },
        }),
        200,
      ));
      const srv = ServerConfig(
        id: 's1',
        name: 'Test',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.legacy,
        username: 'bad',
        credential: 'wrong',
      );
      final client = SubsonicClient(srv, httpClient: mock);
      await expectLater(
        client.ping(),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 40)
              .having((e) => e.isAuthError, 'isAuthError', true),
        ),
      );
    });

    test('parses Album releaseTypes (Single/EP split) and ItemDate precision', () {
      final ep = Album.fromJson({
        'id': 'a1',
        'name': 'Summer EP',
        'artist': 'Artist',
        'year': 2024,
        'releaseDate': {'year': 2024, 'month': 6, 'day': 15},
        'releaseTypes': ['EP'],
      });
      expect(ep.isSingleOrEp, isTrue);
      expect(ep.displayReleaseDate, '2024-06-15');

      final lp = Album.fromJson({
        'id': 'a2',
        'name': 'Full LP',
        'artist': 'Artist',
        'releaseDate': {'year': 2025},
        'releaseTypes': ['Album'],
      });
      expect(lp.isSingleOrEp, isFalse);
      expect(lp.displayReleaseDate, '2025');
    });

    test('parses multi-artist lists & displayArtist on Track and Album', () {
      final track = Track.fromJson({
        'id': 't1',
        'title': 'Came to the Party',
        'artist': 'Future',
        'artistId': 'ar-1',
        'displayArtist': 'Future & Metro Boomin',
        'artists': [
          {'id': 'ar-1', 'name': 'Future'},
          {'id': 'ar-2', 'name': 'Metro Boomin'},
        ],
      });
      expect(track.formattedArtist, 'Future & Metro Boomin');
      expect(track.navigableArtists.map((a) => a.id), ['ar-1', 'ar-2']);

      final fallbackAlbum = Album.fromJson({
        'id': 'al1',
        'name': 'Collab Tape',
        'artist': 'Artist A',
        'artists': [
          {'id': 'a1', 'name': 'Artist A'},
          {'id': 'a2', 'name': 'Artist B'},
          {'id': 'a3', 'name': 'Artist C'},
        ],
      });
      expect(fallbackAlbum.formattedArtist, 'Artist A, Artist B & Artist C');
      expect(fallbackAlbum.navigableArtists.length, 3);
    });

    test('AmbienceExtractor extracts two distinct colors from RGBA bytes', () {
      final rgba = Uint8List.fromList([
        45, 212, 191, 255,
        45, 212, 191, 255,
        248, 113, 113, 255,
        248, 113, 113, 255,
      ]);
      final palette = AmbienceExtractor.extractPaletteFromRgba(rgba);
      expect(palette.primary, isNot(equals(palette.secondary)));
    });

    test('OpenSubsonic formPost, legacy getLyrics, reportPlayback, and indexBasedQueue', () async {
      final methods = <String>[];
      final bodies = <String>[];
      final mock = MockClient((req) async {
        methods.add('${req.method} ${req.url.path}');
        if (req.method == 'POST') {
          bodies.add(req.body);
        }
        final path = req.url.path;
        if (path.endsWith('/getLyrics.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'lyrics': {
                  'artist': 'Artist',
                  'title': 'Track',
                  'value': 'Line one\nLine two',
                },
              },
            }),
            200,
          );
        }
        if (path.endsWith('/getPlayQueueByIndex.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'playQueueByIndex': {
                  'currentIndex': 1,
                  'current': 't2',
                  'position': 15000,
                  'entry': [
                    {'id': 't1', 'title': 'First', 'artist': 'Artist', 'duration': 120},
                    {'id': 't2', 'title': 'Second', 'artist': 'Artist', 'duration': 150},
                  ],
                },
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'subsonic-response': {'status': 'ok'}}),
          200,
        );
      });

      const srv = ServerConfig(
        id: 'onzoku-post',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'k',
        extensions: [
          OpenSubsonicExtension(name: 'formPost', versions: [1]),
          OpenSubsonicExtension(name: 'indexBasedQueue', versions: [1]),
          OpenSubsonicExtension(name: 'playbackReport', versions: [1]),
        ],
      );
      final client = SubsonicClient(srv, httpClient: mock, preferFormPost: true);
      final lyrics = await client.getLyrics(artist: 'Artist', title: 'Track');
      expect(lyrics.length, 1);
      expect(lyrics.first.lines.map((l) => l.value), ['Line one', 'Line two']);

      final pq = await client.getPlayQueueByIndex();
      expect(pq?.currentIndex, 1);
      expect(pq?.entries.length, 2);

      await client.savePlayQueueByIndex(
        trackIds: ['t1', 't2'],
        currentIndex: 1,
        positionMs: 12000,
      );
      await client.reportPlayback(
        mediaId: 't2',
        state: 'playing',
        positionMs: 12000,
      );

      expect(methods, [
        'POST /rest/getLyrics.view',
        'POST /rest/getPlayQueueByIndex.view',
        'POST /rest/savePlayQueueByIndex.view',
        'POST /rest/reportPlayback.view',
      ]);
      expect(bodies[2], contains('currentIndex=1'));
      expect(bodies[3], contains('mediaId=t2'));
    });
  });
}
