import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/logging/app_logger.dart';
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

    test('buildCoverArtUri preserves external URLs without mutating query params', () {
      const srv = ServerConfig(
        id: '1',
        name: 'Onzoku',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
      );
      const externalSigned =
          'https://lastfm.freetls.fastly.net/i/u/300x300/abc.png?sig=deadbeef';
      expect(
        buildCoverArtUri(srv, externalSigned, size: 256).toString(),
        externalSigned,
      );

      const externalCdn = 'https://coverartarchive.org/release/123/front.jpg';
      expect(
        buildCoverArtUri(null, externalCdn, size: 128).toString(),
        externalCdn,
      );

      const guestPublicCover =
          'https://music.example.com/rest/publicCover.view?share=s1&id=al-9';
      expect(
        buildCoverArtUri(null, guestPublicCover, size: 128).toString(),
        'https://music.example.com/rest/publicCover.view?share=s1&id=al-9&size=128',
      );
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

    test('close() only closes internally owned http.Client instances', () {
      const srv = ServerConfig(
        id: 'close-test',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );
      final injected = _TrackingHttpClient(
        (_) async => http.StreamedResponse(const Stream.empty(), 200),
      );
      final borrowed = SubsonicClient(srv, httpClient: injected);
      borrowed.close();
      expect(injected.closed, isFalse);
      injected.close();
      expect(injected.closed, isTrue);

      final owned = SubsonicClient(srv);
      expect(() {
        owned.close();
        owned.close();
      }, returnsNormally);
    });

    test('uploadFile surfaces non-JSON reverse-proxy errors and HTTP status codes cleanly', () async {
      const srv = ServerConfig(
        id: 'upload-test',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );

      SubsonicClient clientFor(int statusCode, String body) => SubsonicClient(
        srv,
        httpClient: _TrackingHttpClient(
          (_) async => http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode(body)),
            statusCode,
          ),
        ),
      );

      await expectLater(
        clientFor(502, '<html><body>502 Bad Gateway</body></html>').uploadFile(
          filename: 'track.flac',
          bytes: const [1, 2, 3],
        ),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.isNetworkError, 'isNetworkError', true)
              .having((e) => e.message, 'message', contains('502')),
        ),
      );

      await expectLater(
        clientFor(413, '<html>413 Request Entity Too Large</html>').uploadFile(
          filename: 'track.flac',
          bytes: const [1, 2, 3],
        ),
        throwsA(
          isA<SubsonicException>().having(
            (e) => e.message,
            'message',
            contains('413'),
          ),
        ),
      );

      await expectLater(
        clientFor(401, 'Unauthorized').uploadFile(
          filename: 'track.flac',
          bytes: const [1, 2, 3],
        ),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 40)
              .having((e) => e.isAuthError, 'isAuthError', true),
        ),
      );

      await expectLater(
        clientFor(403, 'Forbidden').uploadFile(
          filename: 'track.flac',
          bytes: const [1, 2, 3],
        ),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 50)
              .having((e) => e.isPermissionError, 'isPermissionError', true),
        ),
      );

      await expectLater(
        clientFor(200, '<html>Unexpected proxy page</html>').uploadFile(
          filename: 'track.flac',
          bytes: const [1, 2, 3],
        ),
        throwsA(
          isA<SubsonicException>().having(
            (e) => e.message,
            'message',
            contains('Invalid upload response'),
          ),
        ),
      );

      final ok = await clientFor(
        200,
        jsonEncode({
          'subsonic-response': {
            'status': 'ok',
            'upload': [
              {'id': 't-99', 'title': 'Uploaded', 'suffix': 'flac'},
            ],
          },
        }),
      ).uploadFile(filename: 'track.flac', bytes: const [1, 2, 3]);
      expect(ok.uploads.length, 1);
      expect(ok.uploads.first.id, 't-99');
    });

    test('downloadOnzokuLogsText wraps network errors and HTTP failures in SubsonicException', () async {
      const srv = ServerConfig(
        id: 'logs-test',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );

      final timeoutClient = SubsonicClient(
        srv,
        httpClient: _TrackingHttpClient(
          (_) async => throw TimeoutException('timed out'),
        ),
      );
      await expectLater(
        timeoutClient.downloadOnzokuLogsText(),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.isNetworkError, 'isNetworkError', true)
              .having((e) => e.message, 'message', contains('timed out')),
        ),
      );

      final socketClient = SubsonicClient(
        srv,
        httpClient: _TrackingHttpClient(
          (_) async => throw const SocketException('Connection refused'),
        ),
      );
      await expectLater(
        socketClient.downloadOnzokuLogsText(),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.isNetworkError, 'isNetworkError', true)
              .having((e) => e.message, 'message', contains('Connection refused')),
        ),
      );

      final clientErrClient = SubsonicClient(
        srv,
        httpClient: _TrackingHttpClient(
          (_) async => throw http.ClientException('TLS handshake failed'),
        ),
      );
      await expectLater(
        clientErrClient.downloadOnzokuLogsText(),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.isNetworkError, 'isNetworkError', true)
              .having(
                (e) => e.message,
                'message',
                contains('TLS handshake failed'),
              ),
        ),
      );

      final forbiddenClient = SubsonicClient(
        srv,
        httpClient: MockClient((_) async => http.Response('Forbidden', 403)),
      );
      await expectLater(
        forbiddenClient.downloadOnzokuLogsText(),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 50)
              .having((e) => e.isPermissionError, 'isPermissionError', true),
        ),
      );

      final okClient = SubsonicClient(
        srv,
        httpClient: MockClient((_) async => http.Response('line1\nline2', 200)),
      );
      expect(await okClient.downloadOnzokuLogsText(), 'line1\nline2');
    });

    test('supportsUpload suppresses expected API error 10 probe warning in AppLogger', () async {
      final logger = _RecordingApiLogger();
      const srv = ServerConfig(
        id: 'onzoku-upload',
        name: 'Onzoku',
        baseUrl: 'http://192.168.1.5:4500',
        authMode: AuthMode.apiKey,
        credential: 'secret',
        extensions: [OpenSubsonicExtension(name: 'formPost', versions: [1])],
      );
      final mock = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'failed',
              'error': {'code': 10, 'message': 'Missing parameter'},
            },
          }),
          200,
        );
      });

      final client = SubsonicClient(
        srv,
        httpClient: mock,
        preferFormPost: true,
        logger: logger,
      );

      expect(await client.supportsUpload(), isTrue);
      expect(logger.warnMessages, isEmpty);
      expect(logger.errorMessages, isEmpty);

      // Normal API calls still log API error 10 as a warning.
      await expectLater(
        client.call('getAlbum'),
        throwsA(isA<SubsonicException>().having((e) => e.code, 'code', 10)),
      );
      expect(
        logger.warnMessages.any((m) => m.contains('API error (10)') && m.contains('/rest/getAlbum.view')),
        isTrue,
      );
    });

    test('Onzoku tag management & enqueueLibraryForTagger endpoints', () async {
      const srv = ServerConfig(
        id: 'onzoku-tags',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        credential: 'admin-key',
        isAdmin: true,
        onzokuVersion: '1.0.0',
      );
      final requests = <({String method, Uri uri, Map<String, dynamic>? body})>[];

      final client = SubsonicClient(
        srv,
        httpClient: MockClient((req) async {
          Map<String, dynamic>? decoded;
          if (req.body.isNotEmpty) {
            decoded = jsonDecode(req.body) as Map<String, dynamic>;
          }
          requests.add((method: req.method, uri: req.url, body: decoded));

          switch ('${req.method} ${req.url.path}') {
            case 'GET /rest/onzoku/tags/song':
              return http.Response(
                jsonEncode({
                  'song': {
                    'id': req.url.queryParameters['id'],
                    'path': '/music/Artist/Album/01.flac',
                    'title': 'Midnight Run',
                    'artist': 'Artist A; Artist B',
                    'artists': ['Artist A', 'Artist B'],
                    'album': 'Night Drive',
                    'albumArtist': 'Artist A',
                    'albumArtists': ['Artist A'],
                    'genre': 'Synthwave',
                    'year': 2023,
                    'track': 1,
                    'trackTotal': 10,
                    'disc': 1,
                    'discTotal': 2,
                    'comment': 'Remaster',
                    'label': 'Neon Records',
                    'mbRecordingId': 'rec-1',
                    'mbReleaseId': 'rel-1',
                  },
                }),
                200,
              );
            case 'POST /rest/onzoku/tags/song':
              return http.Response(
                jsonEncode({
                  'updated': 1,
                  'song': {
                    'id': decoded?['id'],
                    'title': decoded?['title'] ?? 'Midnight Run',
                    'genre': decoded?['genre'] ?? 'Electronic',
                  },
                }),
                200,
              );
            case 'GET /rest/onzoku/tags/album':
              return http.Response(
                jsonEncode({
                  'album': {
                    'id': req.url.queryParameters['id'],
                    'name': 'Night Drive',
                    'albumArtist': 'Artist A',
                    'albumArtists': ['Artist A'],
                    'genre': 'Synthwave',
                    'year': 2023,
                    'label': 'Neon Records',
                    'trackCount': 2,
                    'tracks': [
                      {
                        'id': 's-1',
                        'title': 'Midnight Run',
                        'artist': 'Artist A',
                        'track': 1,
                        'disc': 1,
                      },
                      {
                        'id': 's-2',
                        'title': 'Daybreak',
                        'artist': 'Artist A; Artist B',
                        'track': 2,
                        'disc': 1,
                      },
                    ],
                  },
                }),
                200,
              );
            case 'POST /rest/onzoku/tags/album':
              return http.Response(
                jsonEncode({'updated': 2, 'failed': 0, 'errors': []}),
                200,
              );
            case 'GET /rest/onzoku/tags/artist':
              return http.Response(
                jsonEncode({
                  'artist': {
                    'id': req.url.queryParameters['id'],
                    'name': 'Artist A',
                    'albumCount': 2,
                    'songCount': 18,
                    'albums': [
                      {
                        'id': 'al-1',
                        'name': 'Night Drive',
                        'year': 2023,
                        'songCount': 10,
                      },
                    ],
                  },
                }),
                200,
              );
            case 'POST /rest/onzoku/tags/artist':
              return http.Response(
                jsonEncode({'updated': 18, 'failed': 0, 'errors': []}),
                200,
              );
            case 'POST /rest/onzoku/tagger/enqueue-library':
              return http.Response(
                jsonEncode({
                  'queued': ['q-1', 'q-2'],
                  'count': 2,
                }),
                200,
              );
            default:
              return http.Response('Not found', 404);
          }
        }),
      );

      final songTags = await client.getSongTags('s-1');
      expect(songTags.id, 's-1');
      expect(songTags.title, 'Midnight Run');
      expect(songTags.artists, ['Artist A', 'Artist B']);
      expect(songTags.year, 2023);
      expect(songTags.trackTotal, 10);
      expect(songTags.label, 'Neon Records');
      expect(requests.last.uri.queryParameters['id'], 's-1');

      final songRes = await client.updateSongTags(
        's-1',
        title: 'Midnight Run (Edit)',
        genre: 'Electronic',
        year: 2024,
      );
      expect(songRes.updated, 1);
      expect(songRes.song?.title, 'Midnight Run (Edit)');
      expect(requests.last.body, {
        'id': 's-1',
        'title': 'Midnight Run (Edit)',
        'genre': 'Electronic',
        'year': 2024,
      });

      final albumTags = await client.getAlbumTags('al-1');
      expect(albumTags.id, 'al-1');
      expect(albumTags.name, 'Night Drive');
      expect(albumTags.trackCount, 2);
      expect(albumTags.tracks.length, 2);
      expect(albumTags.tracks.first.title, 'Midnight Run');

      final albumRes = await client.updateAlbumTags(
        'al-1',
        genre: 'Retrowave',
        year: 2024,
      );
      expect(albumRes.updated, 2);
      expect(albumRes.failed, 0);
      expect(requests.last.body, {
        'id': 'al-1',
        'genre': 'Retrowave',
        'year': 2024,
      });

      final artistTags = await client.getArtistTags('ar-1');
      expect(artistTags.id, 'ar-1');
      expect(artistTags.name, 'Artist A');
      expect(artistTags.albumCount, 2);
      expect(artistTags.songCount, 18);
      expect(artistTags.albums.single.name, 'Night Drive');

      final artistRes = await client.renameArtistTags(
        'ar-1',
        newName: 'Artist Alpha',
        updateTrackArtists: true,
        updateAlbumArtists: false,
      );
      expect(artistRes.updated, 18);
      expect(requests.last.body, {
        'id': 'ar-1',
        'newName': 'Artist Alpha',
        'updateTrackArtists': true,
        'updateAlbumArtists': false,
      });

      final enqueueSong = await client.enqueueLibraryForTagger(
        songIds: ['s-1', 's-2'],
      );
      expect(enqueueSong.count, 2);
      expect(enqueueSong.queued, ['q-1', 'q-2']);
      expect(requests.last.body, {
        'songIds': ['s-1', 's-2'],
      });

      await client.enqueueLibraryForTagger(albumId: 'al-1');
      expect(requests.last.body, {'albumId': 'al-1'});

      await client.enqueueLibraryForTagger(artistId: 'ar-1');
      expect(requests.last.body, {'artistId': 'ar-1'});
    });
  });
}

class _RecordingApiLogger implements AppLogger {
  final List<String> warnMessages = [];
  final List<String> errorMessages = [];

  @override
  void warn(String message) => warnMessages.add(message);

  @override
  void error(String message) => errorMessages.add(message);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TrackingHttpClient extends http.BaseClient {
  _TrackingHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _handler;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _handler(request);

  @override
  void close() {
    closed = true;
    super.close();
  }
}
