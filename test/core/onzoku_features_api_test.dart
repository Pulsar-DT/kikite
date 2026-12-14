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
  group('ListeningStats API & parsing', () {
    test('parses raw JSON listening stats response', () async {
      late Uri capturedUri;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          capturedUri = req.url;
          return http.Response(
            jsonEncode({
              'range': '90d',
              'totalPlays': 142,
              'totalDurationSec': 36000,
              'uniqueTracks': 85,
              'uniqueArtists': 24,
              'uniqueAlbums': 31,
              'topArtists': [
                {
                  'id': 'ar-1',
                  'name': 'Daft Punk',
                  'playCount': 32,
                  'durationSec': 9000,
                  'coverArt': 'ar-1',
                },
              ],
              'topAlbums': [
                {
                  'id': 'al-1',
                  'name': 'Discovery',
                  'artist': 'Daft Punk',
                  'playCount': 28,
                  'durationSec': 7800,
                  'coverArt': 'al-1',
                },
              ],
              'topTracks': [
                {
                  'id': 'tr-1',
                  'title': 'Digital Love',
                  'artist': 'Daft Punk',
                  'album': 'Discovery',
                  'playCount': 14,
                  'durationSec': 301,
                  'coverArt': 'tr-1',
                },
              ],
              'topGenres': [
                {'genre': 'Electronic', 'playCount': 90},
                {'genre': 'House', 'playCount': 30},
              ],
            }),
            200,
          );
        }),
      );

      final stats = await client.getStats(range: '90d', limit: 15);
      expect(capturedUri.path, '/rest/onzoku/stats');
      expect(capturedUri.queryParameters['range'], '90d');
      expect(capturedUri.queryParameters['limit'], '15');
      expect(stats.range, '90d');
      expect(stats.totalPlays, 142);
      expect(stats.totalHours, closeTo(10.0, 0.001));
      expect(stats.uniqueTracks, 85);
      expect(stats.uniqueArtists, 24);
      expect(stats.uniqueAlbums, 31);
      expect(stats.topArtists.single.name, 'Daft Punk');
      expect(stats.topAlbums.single.name, 'Discovery');
      expect(stats.topTracks.single.title, 'Digital Love');
      expect(stats.topGenres.length, 2);
      expect(stats.topGenres.first.genre, 'Electronic');
    });

    test('unwraps subsonic-response envelope for stats', () async {
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'stats': {
                  'range': '7d',
                  'totalPlays': 12,
                  'totalDurationSec': 1800,
                  'uniqueTracks': 10,
                  'uniqueArtists': 4,
                  'uniqueAlbums': 5,
                },
              },
            }),
            200,
          );
        }),
      );

      final stats = await client.getStats(range: '7d');
      expect(stats.range, '7d');
      expect(stats.totalPlays, 12);
      expect(stats.uniqueArtists, 4);
    });
  });

  group('SmartPlaylist API & parsing', () {
    test('getSmartPlaylists, saveSmartPlaylist, and deleteSmartPlaylist', () async {
      final requests = <({String method, String path, String body, Map<String, String> query})>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add((
            method: req.method,
            path: req.url.path,
            body: req.body,
            query: req.url.queryParameters,
          ));
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'smartPlaylists': [
                  {
                    'id': 'smart:1',
                    'name': 'High Bitrate Electronic',
                    'comment': 'Lossless synth',
                    'public': true,
                    'sortBy': 'playCountDesc',
                    'maxItems': 40,
                    'rules': {
                      'match': 'all',
                      'conditions': [
                        {'field': 'genre', 'op': 'contains', 'value': 'Electronic'},
                        {'field': 'bitrate', 'op': 'gte', 'value': 320},
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST') {
            final payload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'smartPlaylist': {
                  ...payload,
                  'id': 'smart:2',
                },
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      final list = await client.getSmartPlaylists();
      expect(list.length, 1);
      expect(list.first.id, 'smart:1');
      expect(list.first.rules.match, 'all');
      expect(list.first.rules.conditions.length, 2);
      expect(list.first.rules.conditions[1].value, 320);

      final saved = await client.saveSmartPlaylist(
        const SmartPlaylist(
          name: 'Unplayed Gems',
          rules: SmartPlaylistRules(
            match: 'any',
            conditions: [
              SmartPlaylistCondition(field: 'neverPlayed', op: 'is', value: true),
              SmartPlaylistCondition(field: 'addedWithinDays', op: 'lte', value: 14),
            ],
          ),
          sortBy: 'recentlyAdded',
          maxItems: 25,
        ),
      );
      expect(saved.id, 'smart:2');
      expect(saved.name, 'Unplayed Gems');
      expect(saved.rules.match, 'any');
      expect(saved.maxItems, 25);

      await client.deleteSmartPlaylist('smart:2');
      expect(requests.last.method, 'DELETE');
      expect(requests.last.path, '/rest/onzoku/smartPlaylist');
      expect(requests.last.query['id'], 'smart:2');
    });
  });

  group('Beets Tagger API & parsing', () {
    test('parses TaggerStatus, presets, libraries, and config', () async {
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(
              jsonEncode({
                'status': {
                  'installed': true,
                  'installing': false,
                  'pythonAvailable': true,
                  'fpcalcAvailable': true,
                  'beetsVersion': '2.2.0',
                  'venvPath': '/var/lib/onzoku/beets',
                  'pendingCount': 2,
                  'totalQueueCount': 5,
                  'config': {
                    'enabled': true,
                    'autoApplyThreshold': 0.92,
                    'reviewAll': false,
                    'pathTemplate': r'$albumartist/$album/$track - $title',
                    'fetchArt': true,
                    'useAcoustID': true,
                    'organizeFiles': true,
                  },
                },
                'presets': [
                  {
                    'name': 'Standard',
                    'template': r'$albumartist/$album ($year)/$track - $title',
                    'description': 'Default layout',
                  },
                ],
                'libraries': [
                  {'id': 1, 'name': 'Main', 'path': '/music'},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      final status = await client.getTaggerStatus();
      expect(status.installed, isTrue);
      expect(status.pythonAvailable, isTrue);
      expect(status.fpcalcAvailable, isTrue);
      expect(status.beetsVersion, '2.2.0');
      expect(status.pendingCount, 2);
      expect(status.config.enabled, isTrue);
      expect(status.config.autoApplyThreshold, closeTo(0.92, 0.001));
      expect(status.presets.single.name, 'Standard');
      expect(status.libraries.single.name, 'Main');
    });

    test('parses TaggerQueueItem candidates, tracks, and apply/skip/delete', () async {
      final calls = <String>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'q-1',
                    'status': 'pending_review',
                    'libraryId': 1,
                    'sourceDir': '/music/uploads/album1',
                    'files': ['/music/uploads/album1/01.flac'],
                    'candidates': [
                      {
                        'id': 'cand-1',
                        'dataSource': 'MusicBrainz',
                        'album': 'Random Access Memories',
                        'artist': 'Daft Punk',
                        'year': 2013,
                        'country': 'US',
                        'media': 'Digital Media',
                        'trackCount': 13,
                        'confidence': 0.94,
                        'distance': 0.06,
                        'coverUrl': 'https://coverartarchive.org/release/abc/front-250',
                        'tracks': [
                          {
                            'sourcePath': '/music/uploads/album1/01.flac',
                            'before': {
                              'filename': '01.flac',
                              'title': 'Track 1',
                            },
                            'after': {
                              'title': 'Give Life Back to Music',
                              'artist': 'Daft Punk',
                              'track': 1,
                            },
                            'destPath': '/music/Daft Punk/Random Access Memories (2013)/01 - Give Life Back to Music.flac',
                            'distance': 0.05,
                          },
                        ],
                      },
                    ],
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/tagger/apply') {
            return http.Response(
              jsonEncode({
                'item': {'id': 'q-1', 'status': 'applied'},
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/tagger/previewPath') {
            return http.Response(
              jsonEncode({
                'template': r'$artist/$title',
                'samples': ['Daft Punk/Digital Love.flac'],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      final queue = await client.getTaggerQueue();
      expect(queue.length, 1);
      final item = queue.first;
      expect(item.id, 'q-1');
      expect(item.status, 'pending_review');
      expect(item.bestCandidate?.album, 'Random Access Memories');
      expect(item.bestCandidate?.confidencePercent, 94);
      expect(item.bestCandidate?.tracks.single.after.title, 'Give Life Back to Music');

      final applied = await client.applyTagger(
        queueId: 'q-1',
        candidateId: 'cand-1',
      );
      expect(applied.status, 'applied');

      final preview = await client.previewTaggerPath(r'$artist/$title');
      expect(preview.samples.single, 'Daft Punk/Digital Love.flac');

      await client.skipTagger('q-1');
      await client.deleteTaggerQueueItem('q-1');

      expect(calls, [
        'GET /rest/onzoku/tagger/queue',
        'POST /rest/onzoku/tagger/apply',
        'POST /rest/onzoku/tagger/previewPath',
        'POST /rest/onzoku/tagger/skip',
        'POST /rest/onzoku/tagger/delete',
      ]);
    });
  });

  group('Onzoku Server-Side Discord Presence API', () {
    test('get, update, and delete discord-presence config', () async {
      final calls = <String>[];
      Map<String, dynamic>? lastPutBody;
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'enabled': true,
                'hasToken': true,
                'showSessionParty': true,
                'status': 'connected',
                'lastError': '',
                'connectedSince': 1735000000,
              }),
              200,
            );
          }
          if (req.method == 'PUT') {
            lastPutBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'enabled': lastPutBody!['enabled'] ?? true,
                'hasToken': lastPutBody!['clearToken'] == true ? false : true,
                'showSessionParty': lastPutBody!['showSessionParty'] ?? true,
                'status': 'idle',
                'lastError': '',
                'connectedSince': 0,
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      final initial = await client.getOnzokuDiscordPresence();
      expect(initial.enabled, isTrue);
      expect(initial.hasToken, isTrue);
      expect(initial.showSessionParty, isTrue);
      expect(initial.status, 'connected');
      expect(initial.lastError, isEmpty);
      expect(initial.connectedSince, 1735000000);

      final updated = await client.updateOnzokuDiscordPresence(
        enabled: true,
        token: 'secret-token',
        showSessionParty: false,
      );
      expect(lastPutBody, {
        'enabled': true,
        'token': 'secret-token',
        'showSessionParty': false,
      });
      expect(updated.showSessionParty, isFalse);
      expect(updated.status, 'idle');
      expect(updated.connectedSince, 0);

      final authFailed = OnzokuDiscordPresenceConfig.fromJson({
        'enabled': true,
        'hasToken': true,
        'status': 'auth_failed',
        'lastError': '4004 Authentication failed',
        'connectedSince': 0,
      });
      expect(authFailed.status, 'auth_failed');
      expect(authFailed.lastError, '4004 Authentication failed');
      expect(authFailed.connectedSince, 0);

      await client.deleteOnzokuDiscordPresence();
      expect(calls, [
        'GET /rest/onzoku/user/discord-presence',
        'PUT /rest/onzoku/user/discord-presence',
        'DELETE /rest/onzoku/user/discord-presence',
      ]);
    });
  });
}
