import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/api/user_events_client.dart';

class _StreamingMockClient extends http.BaseClient {
  _StreamingMockClient(this._handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _handler(request);
}

void main() {
  const apiKeyServer = ServerConfig(
    id: 'onzoku-1',
    name: 'Onzoku',
    baseUrl: 'https://music.example.com',
    authMode: AuthMode.apiKey,
    credential: 'onzoku-secret-key',
    extensions: [OpenSubsonicExtension(name: 'formPost', versions: [1])],
  );

  group('#X-11 Authorization: Bearer header auth', () {
    test('sends Bearer header and omits apiKey query param on REST calls', () async {
      final captured = <http.Request>[];
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          captured.add(req);
          if (req.url.path.endsWith('/ping.view')) {
            return http.Response(
              jsonEncode({'subsonic-response': {'status': 'ok'}}),
              200,
            );
          }
          if (req.url.path.endsWith('/getGenres.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'genres': {'genre': []},
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/onzoku/logs/download')) {
            return http.Response('log-line', 200);
          }
          return http.Response(jsonEncode({'targets': []}), 200);
        }),
        preferFormPost: true,
      );
      addTearDown(client.close);

      await client.ping(); // GET
      await client.getGenres(); // formPost POST
      await client.getScrobbleTargets(); // _callOnzokuJson GET
      await client.downloadOnzokuLogsText(); // _getRawText GET

      expect(captured.length, 4);
      for (final req in captured) {
        expect(req.headers['Authorization'], 'Bearer onzoku-secret-key');
        expect(req.url.queryParameters.containsKey('apiKey'), isFalse);
        if (req.method == 'POST') {
          expect(req.body.contains('apiKey='), isFalse);
        }
      }
    });

    test('keeps apiKey query-param fallback on stream and cover URLs', () {
      final streamUri = buildStreamUri(apiKeyServer, 'track-1');
      final coverUri = buildCoverArtUri(apiKeyServer, 'al-1', size: 300);

      expect(streamUri?.queryParameters['apiKey'], 'onzoku-secret-key');
      expect(coverUri?.queryParameters['apiKey'], 'onzoku-secret-key');
    });

    test('does not send Bearer header for non-apiKey auth modes', () async {
      const tokenServer = ServerConfig(
        id: 'tok-1',
        name: 'Token Server',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.token,
        username: 'alice',
        credential: 'hunter2',
      );
      http.Request? captured;
      final client = SubsonicClient(
        tokenServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({'subsonic-response': {'status': 'ok'}}),
            200,
          );
        }),
      );
      addTearDown(client.close);

      await client.ping();
      expect(captured?.headers.containsKey('Authorization'), isFalse);
      expect(captured?.url.queryParameters['u'], 'alice');
    });
  });

  group('#X-16/#X-18 getSonicMix', () {
    test('posts seedTrackIds, playlistId, excludeTrackIds, count, respectFeedback and parses tracks', () async {
      http.Request? captured;
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'seedCount': 2,
                'respectFeedback': false,
                'songs': {
                  'song': [
                    {
                      'id': 't-10',
                      'title': 'Midnight Groove',
                      'artist': 'Artist A',
                      'duration': 210,
                    },
                    {
                      'id': 't-11',
                      'title': 'Neon Skyline',
                      'artist': 'Artist B',
                      'duration': 185,
                    },
                  ],
                },
              },
            }),
            200,
          );
        }),
      );
      addTearDown(client.close);

      final tracks = await client.getSonicMix(
        seedTrackIds: ['t-1', 't-2'],
        playlistId: 'pl-1',
        excludeTrackIds: ['t-99'],
        count: 15,
        respectFeedback: false,
      );

      expect(captured?.method, 'POST');
      expect(captured?.url.path, '/rest/onzoku/sonic/mix');
      expect(captured?.headers['Authorization'], 'Bearer onzoku-secret-key');
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['seedTrackIds'], ['t-1', 't-2']);
      expect(body['playlistId'], 'pl-1');
      expect(body['excludeTrackIds'], ['t-99']);
      expect(body['count'], 15);
      expect(body['respectFeedback'], isFalse);

      expect(tracks.length, 2);
      expect(tracks[0].id, 't-10');
      expect(tracks[0].title, 'Midnight Groove');
      expect(tracks[1].id, 't-11');
    });
  });

  group('#O-30 getAcousticRadio', () {
    test('queries /rest/onzoku/sonic/radio and parses sonicRadio.tracks entries', () async {
      http.Request? captured;
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'sonicRadio': {
                  'preset': 'upbeat',
                  'trackCount': 2,
                  'tracks': [
                    {
                      'entry': {
                        'id': 'r-1',
                        'title': 'Sunburst',
                        'artist': 'DJ Sol',
                        'duration': 200,
                      },
                      'score': 0.94,
                    },
                    {
                      'entry': {
                        'id': 'r-2',
                        'title': 'Electric Tide',
                        'artist': 'Waveforms',
                        'duration': 240,
                      },
                      'score': 0.88,
                    },
                  ],
                },
              },
            }),
            200,
          );
        }),
      );
      addTearDown(client.close);

      final tracks = await client.getAcousticRadio(
        preset: 'upbeat',
        bpmMin: 110.0,
        bpmMax: 135.5,
        energyMin: 0.6,
        energyMax: 0.95,
        count: 20,
      );

      expect(captured?.method, 'GET');
      expect(captured?.url.path, '/rest/onzoku/sonic/radio');
      expect(captured?.url.queryParameters['preset'], 'upbeat');
      expect(captured?.url.queryParameters['bpmMin'], '110.0');
      expect(captured?.url.queryParameters['bpmMax'], '135.5');
      expect(captured?.url.queryParameters['energyMin'], '0.6');
      expect(captured?.url.queryParameters['energyMax'], '0.95');
      expect(captured?.url.queryParameters['count'], '20');

      expect(tracks.length, 2);
      expect(tracks.map((t) => t.id), ['r-1', 'r-2']);
      expect(tracks.first.title, 'Sunburst');
    });
  });

  group('#X-22 freezeSmartPlaylist', () {
    test('posts to /rest/onzoku/smartPlaylist/freeze and returns static Playlist', () async {
      http.Request? captured;
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'playlist': {
                'id': 'pl-frozen-1',
                'name': 'Late Night Snapshot',
                'comment': 'Frozen from smart playlist',
                'public': true,
                'songCount': 12,
                'duration': 2400,
              },
              'songCount': 12,
              'sourceId': 'sp-42',
            }),
            201,
          );
        }),
      );
      addTearDown(client.close);

      final frozen = await client.freezeSmartPlaylist(
        'sp-42',
        name: 'Late Night Snapshot',
        comment: 'Frozen from smart playlist',
        isPublic: true,
      );

      expect(captured?.method, 'POST');
      expect(captured?.url.path, '/rest/onzoku/smartPlaylist/freeze');
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body, {
        'id': 'sp-42',
        'name': 'Late Night Snapshot',
        'comment': 'Frozen from smart playlist',
        'public': true,
      });

      expect(frozen.id, 'pl-frozen-1');
      expect(frozen.name, 'Late Night Snapshot');
      expect(frozen.songCount, 12);
      expect(frozen.public, isTrue);
    });
  });

  group('#X-24 collaborator role playlist access helpers', () {
    test('updatePlaylist passes allowedUserToAdd, allowedUserToRemove, and role', () async {
      http.Request? captured;
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({'subsonic-response': {'status': 'ok'}}),
            200,
          );
        }),
      );
      addTearDown(client.close);

      await client.updatePlaylist(
        playlistId: 'pl-1',
        allowedUsersToAdd: ['bob', 'carol'],
        allowedUsersToRemove: ['dave'],
        role: 'editor',
      );

      expect(captured?.url.path, '/rest/updatePlaylist.view');
      expect(captured?.url.queryParameters['playlistId'], 'pl-1');
      expect(captured?.url.queryParameters['role'], 'editor');
      expect(
        captured?.url.queryParametersAll['allowedUserToAdd'],
        ['bob', 'carol'],
      );
      expect(
        captured?.url.queryParametersAll['allowedUserToRemove'],
        ['dave'],
      );
    });

    test('getPlaylistAccess and updatePlaylistAccess support viewer/editor roles', () async {
      final requests = <http.Request>[];
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          requests.add(req);
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'playlistId': 'pl-1',
                'allowedUser': ['bob', 'carol'],
                'collaborators': [
                  {'userId': 'u-2', 'username': 'bob', 'role': 'editor'},
                  {'userId': 'u-3', 'username': 'carol', 'role': 'viewer'},
                ],
                'role': 'owner',
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'playlistId': 'pl-1',
              'allowedUser': ['bob', 'carol'],
              'collaborators': [
                {'userId': 'u-2', 'username': 'bob', 'role': 'editor'},
                {'userId': 'u-3', 'username': 'carol', 'role': 'editor'},
              ],
              'role': 'owner',
            }),
            200,
          );
        }),
      );
      addTearDown(client.close);

      final info = await client.getPlaylistAccess('pl-1');
      expect(requests.first.url.path, '/rest/onzokuPlaylistAccess');
      expect(requests.first.url.queryParameters['playlistId'], 'pl-1');
      expect(info.playlistId, 'pl-1');
      expect(info.role, 'owner');
      expect(info.allowedUsers, ['bob', 'carol']);
      expect(info.collaborators.length, 2);
      expect(info.collaborators[0].username, 'bob');
      expect(info.collaborators[0].role, 'editor');
      expect(info.collaborators[1].username, 'carol');
      expect(info.collaborators[1].role, 'viewer');

      final updated = await client.updatePlaylistAccess(
        playlistId: 'pl-1',
        collaborators: const [
          PlaylistCollaborator(username: 'bob', role: 'editor'),
          PlaylistCollaborator(username: 'carol', role: 'editor'),
        ],
      );
      expect(requests.last.method, 'POST');
      expect(requests.last.url.path, '/rest/onzokuPlaylistAccess');
      final body = jsonDecode(requests.last.body) as Map<String, dynamic>;
      expect(body['playlistId'], 'pl-1');
      expect(body['collaborators'], [
        {'username': 'bob', 'role': 'editor'},
        {'username': 'carol', 'role': 'editor'},
      ]);
      expect(updated.collaborators[1].role, 'editor');
    });
  });

  group('#W3-38 patchPlaylist', () {
    test('returns updated revision and trackIds on HTTP 200', () async {
      http.Request? captured;
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'revision': '1700000000000-abcdef1234567890',
              'trackCount': 3,
              'trackIds': ['t-1', 't-3', 't-2'],
            }),
            200,
          );
        }),
      );
      addTearDown(client.close);

      final result = await client.patchPlaylist(
        playlistId: 'pl-1',
        expectedRevision: '1700000000000-0000000000000000',
        ops: [
          {'op': 'add', 'trackId': 't-3', 'afterTrackId': 't-1'},
        ],
      );

      expect(captured?.method, 'POST');
      expect(captured?.url.path, '/rest/onzoku/playlists/patch');
      expect(captured?.headers['Authorization'], 'Bearer onzoku-secret-key');
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['playlistId'], 'pl-1');
      expect(body['expectedRevision'], '1700000000000-0000000000000000');
      expect(body['ops'], [
        {'op': 'add', 'trackId': 't-3', 'afterTrackId': 't-1'},
      ]);

      expect(result.isConflict, isFalse);
      expect(result.revision, '1700000000000-abcdef1234567890');
      expect(result.trackCount, 3);
      expect(result.trackIds, ['t-1', 't-3', 't-2']);
    });

    test('returns typed conflict result on HTTP 409 Conflict', () async {
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': 'conflict',
              'currentRevision': '1700000000999-fedcba9876543210',
              'currentTrackIds': ['t-1', 't-9'],
            }),
            409,
          ),
        ),
      );
      addTearDown(client.close);

      final result = await client.patchPlaylist(
        playlistId: 'pl-1',
        expectedRevision: 'stale-rev',
        ops: [
          {'op': 'remove', 'trackId': 't-2'},
        ],
      );

      expect(result.isConflict, isTrue);
      expect(result.currentRevision, '1700000000999-fedcba9876543210');
      expect(result.currentTrackIds, ['t-1', 't-9']);
    });
  });

  group('#O-20 ListenBrainz-compatible scrobbleTargets', () {
    test('supports list, create, update, delete, and test endpoints', () async {
      final calls = <String>[];
      final bodies = <Map<String, dynamic>?>[];
      final client = SubsonicClient(
        apiKeyServer,
        httpClient: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          bodies.add(
            req.body.isNotEmpty
                ? jsonDecode(req.body) as Map<String, dynamic>
                : null,
          );
          if (req.method == 'GET' &&
              req.url.path == '/rest/onzoku/integrations/scrobbleTargets') {
            return http.Response(
              jsonEncode({
                'targets': [
                  {
                    'id': 'st-1',
                    'name': 'Maloja Home',
                    'baseUrl': 'https://maloja.example.com/apis/listenbrainz',
                    'username': 'rain',
                    'hasToken': true,
                    'enabled': true,
                    'scrobbleEnabled': true,
                    'nowPlayingEnabled': true,
                    'loveEnabled': false,
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/rest/onzoku/integrations/scrobbleTargets') {
            return http.Response(
              jsonEncode({
                'target': {
                  'id': 'st-2',
                  'name': 'ListenBrainz',
                  'baseUrl': 'https://api.listenbrainz.org',
                  'username': 'rain',
                  'hasToken': true,
                  'enabled': true,
                },
              }),
              201,
            );
          }
          if (req.method == 'PUT' &&
              req.url.path == '/rest/onzoku/integrations/scrobbleTargets/st-2') {
            return http.Response(
              jsonEncode({
                'target': {
                  'id': 'st-2',
                  'name': 'ListenBrainz Primary',
                  'baseUrl': 'https://api.listenbrainz.org',
                  'username': 'rain',
                  'hasToken': true,
                  'enabled': false,
                },
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path ==
                  '/rest/onzoku/integrations/scrobbleTargets/st-2/test') {
            return http.Response(
              jsonEncode({'ok': true, 'username': 'rain', 'latencyMs': 84}),
              200,
            );
          }
          if (req.method == 'DELETE' &&
              req.url.path == '/rest/onzoku/integrations/scrobbleTargets/st-2') {
            return http.Response(
              jsonEncode({'deleted': true, 'id': 'st-2'}),
              200,
            );
          }
          return http.Response('Not found', 404);
        }),
      );
      addTearDown(client.close);

      final targets = await client.getScrobbleTargets();
      expect(targets.length, 1);
      expect(targets.first.id, 'st-1');
      expect(targets.first.name, 'Maloja Home');
      expect(targets.first.hasToken, isTrue);
      expect(targets.first.loveEnabled, isFalse);

      final created = await client.upsertScrobbleTarget(
        name: 'ListenBrainz',
        baseUrl: 'https://api.listenbrainz.org',
        token: 'lb-user-token',
      );
      expect(created.id, 'st-2');
      expect(bodies[1]?['baseUrl'], 'https://api.listenbrainz.org');
      expect(bodies[1]?['token'], 'lb-user-token');

      final updated = await client.upsertScrobbleTarget(
        id: 'st-2',
        name: 'ListenBrainz Primary',
        baseUrl: 'https://api.listenbrainz.org',
        enabled: false,
      );
      expect(updated.name, 'ListenBrainz Primary');
      expect(updated.enabled, isFalse);

      final testRes = await client.testScrobbleTarget('st-2');
      expect(testRes.ok, isTrue);
      expect(testRes.username, 'rain');
      expect(testRes.latencyMs, 84);

      await client.deleteScrobbleTarget('st-2');

      expect(calls, [
        'GET /rest/onzoku/integrations/scrobbleTargets',
        'POST /rest/onzoku/integrations/scrobbleTargets',
        'PUT /rest/onzoku/integrations/scrobbleTargets/st-2',
        'POST /rest/onzoku/integrations/scrobbleTargets/st-2/test',
        'DELETE /rest/onzoku/integrations/scrobbleTargets/st-2',
      ]);
    });
  });

  group('#X-2 UserEventsClient SSE parsing & Last-Event-ID reconnect', () {
    test('parseUserEventsLineStream emits all 7 typed event types and skips keepalives', () async {
      final rawSse = [
        ': connected',
        '',
        'id: 1',
        'event: star.changed',
        'data: {"id":1,"type":"star.changed","timestamp":1700000000000,"payload":{"itemId":"t-1","starred":true}}',
        '',
        ': keepalive',
        '',
        'id: 2',
        'event: rating.changed',
        'data: {"id":2,"type":"rating.changed","timestamp":1700000001000,"payload":{"itemId":"t-1","rating":5}}',
        '',
        'id: 3',
        'event: playlist.updated',
        'data: {"id":3,"type":"playlist.updated","payload":{"playlistId":"pl-1"}}',
        '',
        'id: 4',
        'event: playlist.deleted',
        'data: {"id":4,"type":"playlist.deleted","payload":{"playlistId":"pl-2"}}',
        '',
        'id: 5',
        'event: preferences.updated',
        'data: {"id":5,"type":"preferences.updated","payload":{"theme":"dark"}}',
        '',
        'id: 6',
        'event: playQueue.updated',
        'data: {"id":6,"type":"playQueue.updated","payload":{"current":"t-2"}}',
        '',
        'id: 7',
        'event: scan.completed',
        'data: {"id":7,"type":"scan.completed","payload":{"count":420}}',
        '',
      ];

      final events = await parseUserEventsLineStream(
        Stream<String>.fromIterable(rawSse),
      ).toList();

      expect(events.length, 7);
      expect(events.map((e) => e.id), ['1', '2', '3', '4', '5', '6', '7']);
      expect(events.map((e) => e.type), [
        OnzokuUserEventType.starChanged,
        OnzokuUserEventType.ratingChanged,
        OnzokuUserEventType.playlistUpdated,
        OnzokuUserEventType.playlistDeleted,
        OnzokuUserEventType.preferencesUpdated,
        OnzokuUserEventType.playQueueUpdated,
        OnzokuUserEventType.scanCompleted,
      ]);
      expect(events[0].payload['itemId'], 't-1');
      expect(events[0].payload['starred'], isTrue);
      expect(
        events[0].timestamp,
        DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true),
      );
      expect(events[6].payload['count'], 420);
    });

    test('computes exponential backoff clamped to maxBackoff', () {
      final client = UserEventsClient(
        apiKeyServer,
        httpClient: MockClient((_) async => http.Response('', 200)),
        initialBackoff: const Duration(milliseconds: 500),
        maxBackoff: const Duration(seconds: 3),
        backoffMultiplier: 2.0,
      );
      addTearDown(client.dispose);

      expect(client.computeBackoff(1), const Duration(milliseconds: 500));
      expect(client.computeBackoff(2), const Duration(milliseconds: 1000));
      expect(client.computeBackoff(3), const Duration(milliseconds: 2000));
      expect(client.computeBackoff(4), const Duration(seconds: 3));
      expect(client.computeBackoff(10), const Duration(seconds: 3));
    });

    test('reconnects with Last-Event-ID and Bearer header after stream drop', () async {
      final seenRequests = <http.BaseRequest>[];
      var connectionNum = 0;

      final mock = _StreamingMockClient((req) async {
        seenRequests.add(req);
        connectionNum++;
        if (connectionNum == 1) {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable([
              utf8.encode(
                ': connected\n\n'
                'id: 41\n'
                'event: star.changed\n'
                'data: {"id":41,"type":"star.changed","payload":{"itemId":"t-1","starred":true}}\n\n',
              ),
            ]),
            200,
          );
        }
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            utf8.encode(
              'id: 42\n'
              'event: scan.completed\n'
              'data: {"id":42,"type":"scan.completed","payload":{"count":10}}\n\n',
            ),
          ]),
          200,
        );
      });

      final client = UserEventsClient(
        apiKeyServer,
        httpClient: mock,
        initialBackoff: const Duration(milliseconds: 10),
        maxBackoff: const Duration(milliseconds: 20),
        maxReconnectAttempts: 1,
      );
      addTearDown(client.dispose);

      final received = <OnzokuUserEvent>[];
      final twoEvents = Completer<void>();
      final sub = client.events.listen((ev) {
        received.add(ev);
        if (received.length == 2 && !twoEvents.isCompleted) {
          twoEvents.complete();
        }
      });
      addTearDown(sub.cancel);

      client.start();
      await twoEvents.future.timeout(const Duration(seconds: 5));
      await client.stop();

      expect(seenRequests.length, greaterThanOrEqualTo(2));
      expect(seenRequests[0].url.path, '/rest/onzoku/events');
      expect(seenRequests[0].url.queryParameters.containsKey('apiKey'), isFalse);
      expect(
        seenRequests[0].headers['Authorization'],
        'Bearer onzoku-secret-key',
      );
      expect(seenRequests[0].headers.containsKey('Last-Event-ID'), isFalse);

      expect(seenRequests[1].headers['Last-Event-ID'], '41');
      expect(
        seenRequests[1].headers['Authorization'],
        'Bearer onzoku-secret-key',
      );

      expect(received.map((e) => e.id), ['41', '42']);
      expect(received[0].type, OnzokuUserEventType.starChanged);
      expect(received[1].type, OnzokuUserEventType.scanCompleted);
      expect(client.lastEventId, '42');
    });
  });
}
