import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku Local',
  baseUrl: 'http://localhost:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-api-key',
);

void main() {
  group('Onzoku transcode stats & cache endpoints', () {
    test('getTranscodeStats fetches and parses OnzokuTranscodeStats', () async {
      late http.Request captured;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'onzokuTranscodeStats': {
                'ffmpegReady': true,
                'ffmpegPath': '/usr/bin/ffmpeg',
                'cacheDir': '/var/cache/onzoku/transcode',
                'fileCount': 42,
                'sizeBytes': 10485760,
                'maxBytes': 1073741824,
                'maxConcurrent': 4,
              },
            }),
            200,
          );
        }),
      );

      final stats = await client.getTranscodeStats();
      expect(captured.method, 'GET');
      expect(captured.url.path, '/rest/onzoku/transcodeStats');
      expect(stats.ffmpegReady, isTrue);
      expect(stats.ffmpegPath, '/usr/bin/ffmpeg');
      expect(stats.cacheDir, '/var/cache/onzoku/transcode');
      expect(stats.fileCount, 42);
      expect(stats.sizeBytes, 10485760);
      expect(stats.maxBytes, 1073741824);
      expect(stats.maxConcurrent, 4);
    });

    test('clearTranscodeCache sends POST and returns removed count', () async {
      late http.Request captured;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'onzokuTranscodeClear': {'removed': 17},
            }),
            200,
          );
        }),
      );

      final removed = await client.clearTranscodeCache();
      expect(captured.method, 'POST');
      expect(captured.url.path, '/rest/onzoku/transcodeClear');
      expect(removed, 17);
    });
  });

  group('Sonic path & smart playlist preview', () {
    test('findSonicPath queries /rest/findSonicPath.view and parses tracks', () async {
      late Uri capturedUri;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          capturedUri = req.url;
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'sonicMatch': [
                  {
                    'entry': {
                      'id': 'tr-1',
                      'title': 'Start Song',
                      'artist': 'Artist A',
                      'duration': 200,
                    },
                  },
                  {
                    'entry': {
                      'id': 'tr-2',
                      'title': 'Bridge Song',
                      'artist': 'Artist B',
                      'duration': 210,
                    },
                  },
                ],
              },
            }),
            200,
          );
        }),
      );

      final tracks = await client.findSonicPath('tr-1', 'tr-3', maxSteps: 12);
      expect(capturedUri.path, '/rest/findSonicPath.view');
      expect(capturedUri.queryParameters['startSongId'], 'tr-1');
      expect(capturedUri.queryParameters['endSongId'], 'tr-3');
      expect(capturedUri.queryParameters['count'], '12');
      expect(tracks.map((t) => t.id), ['tr-1', 'tr-2']);
      expect(tracks[1].title, 'Bridge Song');
    });

    test('previewSmartPlaylist posts rules and parses totalCount + sampleTracks', () async {
      late http.Request captured;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'totalCount': 84,
              'sampleTracks': [
                {
                  'id': 'tr-9',
                  'title': 'Lossless Opener',
                  'artist': 'Synth Co',
                  'duration': 245,
                },
              ],
            }),
            200,
          );
        }),
      );

      const rules = SmartPlaylistRules(
        match: 'all',
        conditions: [
          SmartPlaylistCondition(field: 'lossless', op: 'eq', value: true),
          SmartPlaylistCondition(field: 'bpm', op: 'gte', value: 110),
        ],
      );

      final preview = await client.previewSmartPlaylist(
        rules,
        sortBy: 'random',
        maxItems: 50,
        sampleLimit: 6,
      );

      expect(captured.method, 'POST');
      expect(captured.url.path, '/rest/onzoku/smartPlaylist/preview');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['sortBy'], 'random');
      expect(body['maxItems'], 50);
      expect(body['sampleLimit'], 6);
      final encodedRules = body['rules'] as Map<String, dynamic>;
      expect(encodedRules['match'], 'all');
      expect((encodedRules['conditions'] as List).length, 2);
      expect(preview.totalCount, 84);
      expect(preview.sampleTracks.single.title, 'Lossless Opener');
    });
  });

  group('Playlist M3U8 export & import', () {
    test('exportPlaylistM3U8 returns raw M3U8 string', () async {
      late Uri capturedUri;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          capturedUri = req.url;
          return http.Response(
            '#EXTM3U\n#EXTINF:200,Artist - Title\n/music/track.flac\n',
            200,
            headers: {'content-type': 'application/vnd.apple.mpegurl'},
          );
        }),
      );

      final m3u = await client.exportPlaylistM3U8('pl-123');
      expect(capturedUri.path, '/rest/onzoku/playlist/export.m3u8');
      expect(capturedUri.queryParameters['id'], 'pl-123');
      expect(m3u, contains('#EXTM3U'));
      expect(m3u, contains('/music/track.flac'));
    });

    test('importPlaylistM3U8 posts payload and parses M3UImportResult', () async {
      late http.Request captured;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'ok': true,
              'created': true,
              'playlist': {
                'id': 'pl-new',
                'name': 'Imported Mix',
                'songCount': 2,
              },
              'totalEntries': 3,
              'matchedCount': 2,
              'unmatchedCount': 1,
              'unmatched': ['/missing/song.mp3'],
            }),
            200,
          );
        }),
      );

      final res = await client.importPlaylistM3U8(
        name: 'Imported Mix',
        mode: 'replace',
        public: false,
        content: '#EXTM3U\n/song1.flac\n/song2.flac\n/missing/song.mp3\n',
      );

      expect(captured.method, 'POST');
      expect(captured.url.path, '/rest/onzoku/playlist/import.m3u8');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['name'], 'Imported Mix');
      expect(body['mode'], 'replace');
      expect(body['public'], isFalse);
      expect(body['content'], contains('#EXTM3U'));

      expect(res.ok, isTrue);
      expect(res.created, isTrue);
      expect(res.playlist?.id, 'pl-new');
      expect(res.totalEntries, 3);
      expect(res.matchedCount, 2);
      expect(res.unmatchedCount, 1);
      expect(res.unmatched, ['/missing/song.mp3']);
    });
  });

  group('Genres, folders, and paged search3', () {
    test('getGenres parses SubsonicGenre list', () async {
      late Uri capturedUri;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          capturedUri = req.url;
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'genres': {
                  'genre': [
                    {'value': 'Electronic', 'songCount': 120, 'albumCount': 14},
                    {'value': 'Jazz', 'songCount': 45, 'albumCount': 6},
                  ],
                },
              },
            }),
            200,
          );
        }),
      );

      final genres = await client.getGenres();
      expect(capturedUri.path, '/rest/getGenres.view');
      expect(genres.length, 2);
      expect(genres[0].value, 'Electronic');
      expect(genres[0].songCount, 120);
      expect(genres[0].albumCount, 14);
    });

    test('getIndexes and getMusicDirectory parse folders and tracks', () async {
      final paths = <String>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          paths.add(req.url.path);
          if (req.url.path.contains('getIndexes')) {
            expect(req.url.queryParameters['musicFolderId'], 'mf-1');
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'indexes': {
                    'index': [
                      {
                        'name': 'A',
                        'artist': [
                          {'id': 'dir-1', 'name': 'Aphex Twin', 'coverArt': 'c-1'},
                        ],
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          expect(req.url.queryParameters['id'], 'dir-1');
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'directory': {
                  'id': 'dir-1',
                  'name': 'Aphex Twin',
                  'parent': 'mf-1',
                  'child': [
                    {
                      'id': 'dir-2',
                      'title': 'Selected Ambient Works',
                      'isDir': true,
                      'songCount': 13,
                    },
                    {
                      'id': 'tr-10',
                      'title': 'Xtal',
                      'isDir': false,
                      'duration': 294,
                    },
                  ],
                },
              },
            }),
            200,
          );
        }),
      );

      final root = await client.getIndexes(musicFolderId: 'mf-1');
      expect(root.folders.single.id, 'dir-1');
      expect(root.folders.single.title, 'Aphex Twin');

      final dir = await client.getMusicDirectory('dir-1');
      expect(dir.name, 'Aphex Twin');
      expect(dir.folders.single.id, 'dir-2');
      expect(dir.folders.single.songCount, 13);
      expect(dir.tracks.single.title, 'Xtal');
      expect(paths, ['/rest/getIndexes.view', '/rest/getMusicDirectory.view']);
    });

    test('search3Paged forwards non-zero offsets to /rest/search3.view', () async {
      late Uri capturedUri;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          capturedUri = req.url;
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'searchResult3': {
                  'song': [
                    {'id': 'tr-31', 'title': 'Page Two Track', 'duration': 180},
                  ],
                },
              },
            }),
            200,
          );
        }),
      );

      final res = await client.search3Paged(
        'ambient',
        artistCount: 0,
        artistOffset: 10,
        albumCount: 0,
        albumOffset: 15,
        songCount: 30,
        songOffset: 30,
      );
      expect(capturedUri.path, '/rest/search3.view');
      expect(capturedUri.queryParameters['query'], 'ambient');
      expect(capturedUri.queryParameters['songOffset'], '30');
      expect(capturedUri.queryParameters['songCount'], '30');
      expect(res.songs.single.title, 'Page Two Track');
    });
  });
}
