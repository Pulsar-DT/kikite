import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/sections/tagging_settings_section.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _onzokuServer = ServerProfile(
  id: 'srv-tagger-1',
  name: 'Onzoku Tagger',
  baseUrl: 'https://onzoku.example.com',
  authMode: AuthMode.apiKey,
  username: 'rain',
  credential: 'key-tagger',
  isActive: true,
  isAdmin: true,
  serverType: 'onzoku',
  onzokuVersion: '1.5.0',
);

const _sampleReleaseUuid = '550e8400-e29b-41d4-a716-446655440000';
const _sampleRecordingUuid = '9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d';

Map<String, dynamic> _readyStatusJson() => {
  'status': {
    'installed': true,
    'installing': false,
    'pythonAvailable': true,
    'fpcalcAvailable': true,
    'beetsVersion': '2.1.0',
    'config': {'enabled': true},
    'pendingCount': 1,
    'totalQueueCount': 1,
  },
};

Future<void> _pumpTaggingSection(
  WidgetTester tester, {
  required SubsonicClient client,
  required AppDatabase db,
  required FakePlayerService player,
}) async {
  tester.view.physicalSize = const Size(1280, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(player),
        activeServerProvider.overrideWithValue(_onzokuServer),
        subsonicClientProvider.overrideWithValue(client),
        uploadSupportedProvider.overrideWith((ref) async => true),
        enableDesktopIntegrationsProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
        home: const Scaffold(
          body: SingleChildScrollView(child: TaggingSettingsSection()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('extractMusicBrainzId', () {
    test('parses bare UUIDs regardless of case or surrounding whitespace', () {
      expect(
        extractMusicBrainzId(_sampleReleaseUuid),
        equals((kind: null, id: _sampleReleaseUuid)),
      );
      expect(
        extractMusicBrainzId('  ${_sampleReleaseUuid.toUpperCase()}  '),
        equals((kind: null, id: _sampleReleaseUuid)),
      );
    });

    test('parses release and recording URLs with trailing paths and query params', () {
      expect(
        extractMusicBrainzId(
          'https://musicbrainz.org/release/$_sampleReleaseUuid',
        ),
        equals((kind: 'release', id: _sampleReleaseUuid)),
      );
      expect(
        extractMusicBrainzId(
          'https://musicbrainz.org/recording/$_sampleRecordingUuid/',
        ),
        equals((kind: 'recording', id: _sampleRecordingUuid)),
      );
      expect(
        extractMusicBrainzId(
          'https://beta.musicbrainz.org/release/${_sampleReleaseUuid.toUpperCase()}/cover-art?tab=all#front',
        ),
        equals((kind: 'release', id: _sampleReleaseUuid)),
      );
      expect(
        extractMusicBrainzId(
          'http://musicbrainz.org/recording/$_sampleRecordingUuid?inc=releases',
        ),
        equals((kind: 'recording', id: _sampleRecordingUuid)),
      );
      expect(
        extractMusicBrainzId(
          'musicbrainz.org/release/$_sampleReleaseUuid',
        ),
        equals((kind: 'release', id: _sampleReleaseUuid)),
      );
    });

    test('returns null for invalid inputs and unsupported URLs', () {
      expect(extractMusicBrainzId(''), isNull);
      expect(extractMusicBrainzId('   '), isNull);
      expect(extractMusicBrainzId('not-a-uuid'), isNull);
      expect(
        extractMusicBrainzId('550e8400-e29b-41d4-a716-44665544000'),
        isNull,
      );
      expect(
        extractMusicBrainzId(
          'https://musicbrainz.org/release/not-a-valid-uuid',
        ),
        isNull,
      );
      expect(
        extractMusicBrainzId(
          'https://musicbrainz.org/artist/$_sampleReleaseUuid',
        ),
        isNull,
      );
      expect(
        extractMusicBrainzId(
          'https://musicbrainz.org/release-group/$_sampleReleaseUuid',
        ),
        isNull,
      );
      expect(
        extractMusicBrainzId(
          'https://example.com/release/$_sampleReleaseUuid',
        ),
        isNull,
      );
    });
  });

  group('TaggerCandidate & TaggerTrackMatch serialization', () {
    test('round-trips candidate and nested track match toJson/fromJson', () {
      const candidate = TaggerCandidate(
        id: _sampleReleaseUuid,
        dataSource: 'MusicBrainz',
        album: 'Discovery',
        artist: 'Daft Punk',
        year: 2001,
        country: 'FR',
        media: 'CD',
        label: 'Virgin',
        trackCount: 14,
        confidence: 96.5,
        distance: 0.035,
        coverUrl: 'https://coverartarchive.org/release/$_sampleReleaseUuid/front-250',
        tracks: [
          TaggerTrackMatch(
            sourcePath: '/uploads/01.flac',
            destPath: 'Daft Punk/Discovery (2001)/01 - One More Time.flac',
            distance: 0.02,
            before: TaggerTrackTags(
              path: '/uploads/01.flac',
              filename: '01.flac',
              title: 'one more time',
              artist: 'daft punk',
            ),
            after: TaggerTrackTags(
              path: '/uploads/01.flac',
              filename: '01.flac',
              title: 'One More Time',
              artist: 'Daft Punk',
              album: 'Discovery',
              albumArtist: 'Daft Punk',
              year: 2001,
              track: 1,
              trackTotal: 14,
              disc: 1,
              discTotal: 1,
              genre: 'Electronic',
              mbRecordingId: _sampleRecordingUuid,
              mbReleaseId: _sampleReleaseUuid,
            ),
          ),
        ],
      );

      final reparsed = TaggerCandidate.fromJson(candidate.toJson());
      expect(reparsed.id, candidate.id);
      expect(reparsed.dataSource, 'MusicBrainz');
      expect(reparsed.album, 'Discovery');
      expect(reparsed.artist, 'Daft Punk');
      expect(reparsed.year, 2001);
      expect(reparsed.country, 'FR');
      expect(reparsed.media, 'CD');
      expect(reparsed.label, 'Virgin');
      expect(reparsed.trackCount, 14);
      expect(reparsed.confidencePercent, 97);
      expect(reparsed.coverUrl, candidate.coverUrl);
      expect(reparsed.tracks, hasLength(1));
      expect(reparsed.tracks.single.sourcePath, '/uploads/01.flac');
      expect(
        reparsed.tracks.single.destPath,
        'Daft Punk/Discovery (2001)/01 - One More Time.flac',
      );
      expect(reparsed.tracks.single.after.title, 'One More Time');
      expect(reparsed.tracks.single.after.mbRecordingId, _sampleRecordingUuid);
      expect(reparsed.tracks.single.after.mbReleaseId, _sampleReleaseUuid);
    });
  });

  group('SubsonicClient manual tagger search & attach endpoints', () {
    test('searchTaggerCandidates sends POST /api/tagger/queue/search and parses results', () async {
      Uri? capturedUri;
      String? capturedMethod;
      Map<String, dynamic>? capturedBody;

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          capturedUri = req.url;
          capturedMethod = req.method;
          capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'ok': true,
              'candidates': [
                {
                  'id': _sampleReleaseUuid,
                  'dataSource': 'MusicBrainz',
                  'album': 'Discovery',
                  'artist': 'Daft Punk',
                  'year': 2001,
                  'country': 'FR',
                  'media': 'CD',
                  'label': 'Virgin',
                  'trackCount': 14,
                  'confidence': 94.0,
                  'distance': 0.06,
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final results = await client.searchTaggerCandidates(
        queueId: 'q-42',
        artist: ' Daft Punk ',
        album: 'Discovery',
        title: '   ',
        query: 'Virgin',
        limit: 12,
      );

      expect(capturedMethod, 'POST');
      expect(capturedUri?.path, '/api/tagger/queue/search');
      expect(capturedBody, {
        'queueId': 'q-42',
        'artist': 'Daft Punk',
        'album': 'Discovery',
        'query': 'Virgin',
        'limit': 12,
      });
      expect(results, hasLength(1));
      expect(results.single.id, _sampleReleaseUuid);
      expect(results.single.album, 'Discovery');
      expect(results.single.confidencePercent, 94);
    });

    test('attachTaggerCandidate sends POST /api/tagger/queue/attach with candidate or MBID', () async {
      final capturedRequests = <({String path, Map<String, dynamic> body})>[];

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          capturedRequests.add((
            path: req.url.path,
            body: jsonDecode(req.body) as Map<String, dynamic>,
          ));
          return http.Response(
            jsonEncode({
              'ok': true,
              'item': {
                'id': 'q-42',
                'status': 'pending_review',
                'selectedCandidateId': _sampleReleaseUuid,
                'candidates': [
                  {
                    'id': _sampleReleaseUuid,
                    'album': 'Discovery',
                    'artist': 'Daft Punk',
                    'year': 2001,
                    'confidence': 98.0,
                  },
                ],
              },
              'candidate': {
                'id': _sampleReleaseUuid,
                'album': 'Discovery',
                'artist': 'Daft Punk',
                'year': 2001,
                'confidence': 98.0,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      const cand = TaggerCandidate(
        id: _sampleReleaseUuid,
        album: 'Discovery',
        artist: 'Daft Punk',
        year: 2001,
        confidence: 94.0,
      );
      final attachedByCand = await client.attachTaggerCandidate(
        queueId: 'q-42',
        candidate: cand,
      );
      expect(attachedByCand.item.id, 'q-42');
      expect(attachedByCand.candidate?.id, _sampleReleaseUuid);
      expect(capturedRequests[0].path, '/api/tagger/queue/attach');
      expect(capturedRequests[0].body['queueId'], 'q-42');
      expect(
        (capturedRequests[0].body['candidate'] as Map<String, dynamic>)['album'],
        'Discovery',
      );

      final attachedById = await client.attachTaggerCandidate(
        queueId: 'q-42',
        releaseId: _sampleReleaseUuid,
      );
      expect(attachedById.item.selectedCandidateId, _sampleReleaseUuid);
      expect(capturedRequests[1].path, '/api/tagger/queue/attach');
      expect(capturedRequests[1].body, {
        'queueId': 'q-42',
        'releaseId': _sampleReleaseUuid,
      });
    });
  });

  group('TaggingSettingsSection Picard interactive workflows', () {
    testWidgets('visual candidate picker switches active candidate and updates diff preview', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(jsonEncode(_readyStatusJson()), 200);
          }
          if (req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'q-multi',
                    'status': 'pending_review',
                    'label': 'Daft Punk - Discovery',
                    'files': ['/uploads/01.flac'],
                    'selectedCandidateId': 'cand-1',
                    'candidates': [
                      {
                        'id': 'cand-1',
                        'dataSource': 'MusicBrainz',
                        'album': 'Discovery (Original FR)',
                        'artist': 'Daft Punk',
                        'year': 2001,
                        'country': 'FR',
                        'media': 'CD',
                        'label': 'Virgin',
                        'trackCount': 14,
                        'confidence': 95.0,
                        'tracks': [
                          {
                            'sourcePath': '/uploads/01.flac',
                            'before': {
                              'filename': '01.flac',
                              'title': '01 One More Time',
                              'album': 'Discovery',
                            },
                            'after': {
                              'title': 'One More Time (FR Cut)',
                              'artist': 'Daft Punk',
                              'album': 'Discovery (Original FR)',
                              'year': 2001,
                              'track': 1,
                            },
                          },
                        ],
                      },
                      {
                        'id': 'cand-2',
                        'dataSource': 'MusicBrainz',
                        'album': 'Discovery (Japanese Edition)',
                        'artist': 'Daft Punk',
                        'year': 2001,
                        'country': 'JP',
                        'media': 'CD',
                        'label': 'Toshiba EMI',
                        'trackCount': 15,
                        'confidence': 76.0,
                        'tracks': [
                          {
                            'sourcePath': '/uploads/01.flac',
                            'before': {
                              'filename': '01.flac',
                              'title': '01 One More Time',
                              'album': 'Discovery',
                            },
                            'after': {
                              'title': 'One More Time (JP Remaster)',
                              'artist': 'Daft Punk',
                              'album': 'Discovery (Japanese Edition)',
                              'year': 2001,
                              'track': 1,
                            },
                          },
                        ],
                      },
                      {
                        'id': 'cand-3',
                        'dataSource': 'MusicBrainz',
                        'album': 'Discovery (Bootleg)',
                        'artist': 'Daft Punk',
                        'year': 2002,
                        'confidence': 42.0,
                      },
                      {
                        'id': 'cand-4',
                        'dataSource': 'MusicBrainz',
                        'album': 'Discovery (Vinyl)',
                        'artist': 'Daft Punk',
                        'year': 2001,
                        'media': '2x12" Vinyl',
                        'confidence': 88.0,
                      },
                    ],
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await _pumpTaggingSection(tester, client: client, db: db, player: player);

      // Visual candidate rows rendered (not hidden in a dropdown).
      expect(find.byKey(const Key('tagger-candidate-row-q-multi-cand-1')), findsOneWidget);
      expect(find.byKey(const Key('tagger-candidate-row-q-multi-cand-2')), findsOneWidget);
      expect(find.text('One More Time (FR Cut)'), findsOneWidget);
      expect(find.text('One More Time (JP Remaster)'), findsNothing);

      // Tap second candidate row -> diff updates immediately.
      await tester.tap(find.byKey(const Key('tagger-candidate-row-q-multi-cand-2')));
      await tester.pumpAndSettle();

      expect(find.text('One More Time (JP Remaster)'), findsOneWidget);
      expect(find.text('One More Time (FR Cut)'), findsNothing);
    });

    testWidgets('Search / MBID… dialog searches MusicBrainz and attaches selected candidate in-place', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      Map<String, dynamic>? searchPayload;
      Map<String, dynamic>? attachPayload;

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(jsonEncode(_readyStatusJson()), 200);
          }
          if (req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'q-err',
                    'status': 'error',
                    'error': 'No confident automatic match found',
                    'files': ['/uploads/unknown_album/01 - Nightcall.flac'],
                    'currentTags': [
                      {
                        'path': '/uploads/unknown_album/01 - Nightcall.flac',
                        'filename': '01 - Nightcall.flac',
                        'title': 'Nightcall',
                        'artist': 'Kavinsky',
                        'album': 'OutRun',
                      },
                    ],
                    'candidates': [],
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/api/tagger/queue/search') {
            searchPayload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'ok': true,
                'candidates': [
                  {
                    'id': _sampleReleaseUuid,
                    'dataSource': 'MusicBrainz',
                    'album': 'OutRun',
                    'artist': 'Kavinsky',
                    'year': 2013,
                    'country': 'FR',
                    'media': 'CD',
                    'label': 'Record Makers',
                    'trackCount': 13,
                    'confidence': 96.0,
                    'distance': 0.04,
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/api/tagger/queue/attach') {
            attachPayload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'ok': true,
                'item': {
                  'id': 'q-err',
                  'status': 'pending_review',
                  'files': ['/uploads/unknown_album/01 - Nightcall.flac'],
                  'selectedCandidateId': _sampleReleaseUuid,
                  'candidates': [
                    {
                      'id': _sampleReleaseUuid,
                      'dataSource': 'MusicBrainz',
                      'album': 'OutRun',
                      'artist': 'Kavinsky',
                      'year': 2013,
                      'confidence': 96.0,
                      'tracks': [
                        {
                          'sourcePath': '/uploads/unknown_album/01 - Nightcall.flac',
                          'before': {
                            'filename': '01 - Nightcall.flac',
                            'title': 'Nightcall',
                            'artist': 'Kavinsky',
                          },
                          'after': {
                            'title': 'Nightcall (Album Version)',
                            'artist': 'Kavinsky',
                            'album': 'OutRun',
                            'year': 2013,
                            'track': 3,
                          },
                        },
                      ],
                    },
                  ],
                },
                'candidate': {
                  'id': _sampleReleaseUuid,
                  'album': 'OutRun',
                  'artist': 'Kavinsky',
                  'year': 2013,
                  'confidence': 96.0,
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await _pumpTaggingSection(tester, client: client, db: db, player: player);

      // Search / MBID… button is present even on an error item with 0 candidates.
      await tester.tap(find.byKey(const Key('tagger-search-mbid-q-err')));
      await tester.pumpAndSettle();

      // Pre-filled from currentTags.
      final artistField = tester.widget<TextField>(
        find.byKey(const Key('mb-search-artist')),
      );
      final albumField = tester.widget<TextField>(
        find.byKey(const Key('mb-search-album')),
      );
      expect(artistField.controller?.text, 'Kavinsky');
      expect(albumField.controller?.text, 'OutRun');

      // Add a freeform query and trigger search.
      await tester.enterText(find.byKey(const Key('mb-search-query')), 'Record Makers');
      await tester.pump();
      await tester.tap(find.byKey(const Key('mb-search-submit')));
      await tester.pumpAndSettle();

      expect(searchPayload?['queueId'], 'q-err');
      expect(searchPayload?['artist'], 'Kavinsky');
      expect(searchPayload?['album'], 'OutRun');
      expect(searchPayload?['query'], 'Record Makers');
      expect(searchPayload?['limit'], 15);

      expect(
        find.byKey(const Key('mb-search-result-$_sampleReleaseUuid')),
        findsOneWidget,
      );

      // Select the candidate -> attaches in-place and shows tag diff.
      await tester.tap(
        find.byKey(const Key('mb-search-select-$_sampleReleaseUuid')),
      );
      await tester.pumpAndSettle();

      expect(attachPayload?['queueId'], 'q-err');
      expect(
        (attachPayload?['candidate'] as Map<String, dynamic>)['id'],
        _sampleReleaseUuid,
      );
      expect(find.text('Search MusicBrainz / MBID'), findsNothing);
      expect(find.text('Nightcall (Album Version)'), findsOneWidget);
      expect(find.byKey(const Key('tagger-apply-q-err')), findsOneWidget);
    });

    testWidgets('Search / MBID… dialog parses pasted MusicBrainz URL, previews, and attaches', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      Map<String, dynamic>? previewPayload;
      Map<String, dynamic>? attachPayload;

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(jsonEncode(_readyStatusJson()), 200);
          }
          if (req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'q-url',
                    'status': 'pending_review',
                    'files': ['/uploads/Artist - Track.flac'],
                    'candidates': [],
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/api/tagger/queue/search') {
            previewPayload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'ok': true,
                'candidates': [
                  {
                    'id': _sampleRecordingUuid,
                    'dataSource': 'MusicBrainz',
                    'album': 'Single Release',
                    'artist': 'Justice',
                    'year': 2007,
                    'confidence': 100.0,
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/api/tagger/queue/attach') {
            attachPayload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'ok': true,
                'item': {
                  'id': 'q-url',
                  'status': 'pending_review',
                  'files': ['/uploads/Artist - Track.flac'],
                  'selectedCandidateId': _sampleRecordingUuid,
                  'candidates': [
                    {
                      'id': _sampleRecordingUuid,
                      'dataSource': 'MusicBrainz',
                      'album': 'Cross',
                      'artist': 'Justice',
                      'year': 2007,
                      'confidence': 100.0,
                      'tracks': [
                        {
                          'sourcePath': '/uploads/Artist - Track.flac',
                          'before': {'filename': 'Artist - Track.flac'},
                          'after': {
                            'title': 'D.A.N.C.E.',
                            'artist': 'Justice',
                            'album': 'Cross',
                            'year': 2007,
                          },
                        },
                      ],
                    },
                  ],
                },
                'candidate': {
                  'id': _sampleRecordingUuid,
                  'album': 'Cross',
                  'artist': 'Justice',
                  'year': 2007,
                  'confidence': 100.0,
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await _pumpTaggingSection(tester, client: client, db: db, player: player);

      await tester.tap(find.byKey(const Key('tagger-search-mbid-q-url')));
      await tester.pumpAndSettle();

      // Switch to MusicBrainz ID / URL mode.
      await tester.tap(find.text('MusicBrainz ID / URL'));
      await tester.pumpAndSettle();

      // Paste a recording URL with query params -> auto-detects Recording.
      await tester.enterText(
        find.byKey(const Key('mb-mbid-input')),
        'https://musicbrainz.org/recording/$_sampleRecordingUuid?inc=releases',
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Detected Recording MBID: $_sampleRecordingUuid'),
        findsOneWidget,
      );

      // Click Preview -> calls search with recordingId.
      await tester.tap(find.byKey(const Key('mb-mbid-preview')));
      await tester.pumpAndSettle();
      expect(previewPayload?['queueId'], 'q-url');
      expect(previewPayload?['recordingId'], _sampleRecordingUuid);
      expect(previewPayload?.containsKey('releaseId'), isFalse);

      // Click Lookup & Attach -> calls attach with recordingId and closes dialog.
      await tester.tap(find.byKey(const Key('mb-mbid-attach')));
      await tester.pumpAndSettle();

      expect(attachPayload, {
        'queueId': 'q-url',
        'recordingId': _sampleRecordingUuid,
      });
      expect(find.text('D.A.N.C.E.'), findsOneWidget);
    });

    testWidgets('Edit Tags dialog submits manual tag overrides even without MusicBrainz candidates', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      Map<String, dynamic>? applyPayload;

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(jsonEncode(_readyStatusJson()), 200);
          }
          if (req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'q-obscure',
                    'status': 'error',
                    'error': 'No MusicBrainz match',
                    'files': ['/uploads/demo_tape.flac'],
                    'currentTags': [
                      {
                        'path': '/uploads/demo_tape.flac',
                        'filename': 'demo_tape.flac',
                        'title': 'Demo Tape',
                        'artist': 'Local Band',
                      },
                    ],
                    'candidates': [],
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/rest/onzoku/tagger/apply') {
            applyPayload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'item': {'id': 'q-obscure', 'status': 'applied'},
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await _pumpTaggingSection(tester, client: client, db: db, player: player);

      await tester.tap(find.byKey(const Key('tagger-edit-tags-q-obscure')));
      await tester.pumpAndSettle();

      expect(find.text('Edit Tags Manually'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('manual-tag-title')),
        'Basement Jam (Live)',
      );
      await tester.enterText(
        find.byKey(const Key('manual-tag-artist')),
        'The Basements',
      );
      await tester.enterText(
        find.byKey(const Key('manual-tag-album')),
        'Garage Demos',
      );
      await tester.enterText(
        find.byKey(const Key('manual-tag-album-artist')),
        'The Basements',
      );
      await tester.enterText(find.byKey(const Key('manual-tag-year')), '2024');
      await tester.enterText(find.byKey(const Key('manual-tag-genre')), 'Indie Rock');
      await tester.enterText(find.byKey(const Key('manual-tag-track')), '1');
      await tester.enterText(find.byKey(const Key('manual-tag-track-total')), '4');
      await tester.enterText(find.byKey(const Key('manual-tag-disc')), '1');
      await tester.enterText(find.byKey(const Key('manual-tag-disc-total')), '1');
      await tester.enterText(
        find.byKey(const Key('manual-tag-mb-recording-id')),
        _sampleRecordingUuid,
      );
      await tester.enterText(
        find.byKey(const Key('manual-tag-mb-release-id')),
        _sampleReleaseUuid,
      );

      await tester.tap(find.byKey(const Key('manual-tag-apply')));
      await tester.pumpAndSettle();

      expect(applyPayload, isNotNull);
      expect(applyPayload?['queueId'], 'q-obscure');
      expect(applyPayload?.containsKey('candidateId'), isFalse);
      final overrides = applyPayload?['overrides'] as List<dynamic>;
      expect(overrides, hasLength(1));
      final first = overrides.single as Map<String, dynamic>;
      expect(first['path'], '/uploads/demo_tape.flac');
      expect(first['title'], 'Basement Jam (Live)');
      expect(first['artist'], 'The Basements');
      expect(first['album'], 'Garage Demos');
      expect(first['albumArtist'], 'The Basements');
      expect(first['year'], 2024);
      expect(first['genre'], 'Indie Rock');
      expect(first['track'], 1);
      expect(first['trackTotal'], 4);
      expect(first['disc'], 1);
      expect(first['discTotal'], 1);
      expect(first['mbRecordingId'], _sampleRecordingUuid);
      expect(first['mbReleaseId'], _sampleReleaseUuid);
    });

    testWidgets('library items in skipped/error status show Remove (not Skip) and Clear finished works', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      final deletedIds = <String>[];
      var queueItems = <Map<String, dynamic>>[
        {
          'id': 'q-lib-skipped',
          'status': 'skipped',
          'isLibraryItem': true,
          'label': 'Skipped Library Album',
          'files': ['/music/Skipped/01.flac'],
        },
        {
          'id': 'q-lib-error',
          'status': 'error',
          'isLibraryItem': true,
          'label': 'Errored Library Track',
          'error': 'AcoustID timeout',
          'files': ['/music/Err/01.flac'],
        },
        {
          'id': 'q-lib-pending',
          'status': 'pending_review',
          'isLibraryItem': true,
          'label': 'Pending Library Album',
          'files': ['/music/Pending/01.flac'],
        },
      ];

      final client = SubsonicClient(
        _onzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(jsonEncode(_readyStatusJson()), 200);
          }
          if (req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(jsonEncode({'items': queueItems}), 200);
          }
          if (req.method == 'POST' && req.url.path == '/rest/onzoku/tagger/delete') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final id = body['id'] as String;
            deletedIds.add(id);
            queueItems = queueItems
                .where((item) => item['id'] != id)
                .toList(growable: false);
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response('{}', 200);
        }),
      );

      await _pumpTaggingSection(tester, client: client, db: db, player: player);

      // Every queue item — including library items in skipped/error status — has Remove.
      expect(find.byKey(const Key('tagger-remove-q-lib-skipped')), findsOneWidget);
      expect(find.byKey(const Key('tagger-remove-q-lib-error')), findsOneWidget);
      expect(find.byKey(const Key('tagger-remove-q-lib-pending')), findsOneWidget);

      // Skip is ONLY shown on pending_review items (NOT skipped or error).
      expect(find.byKey(const Key('tagger-skip-q-lib-skipped')), findsNothing);
      expect(find.byKey(const Key('tagger-skip-q-lib-error')), findsNothing);
      expect(find.byKey(const Key('tagger-skip-q-lib-pending')), findsOneWidget);

      // Remove a single skipped library item cleanly.
      await tester.tap(find.byKey(const Key('tagger-remove-q-lib-skipped')));
      await tester.pumpAndSettle();

      expect(deletedIds, ['q-lib-skipped']);
      expect(find.byKey(const Key('tagging-queue-item-q-lib-skipped')), findsNothing);

      // "Clear finished" removes remaining errored item while keeping pending item.
      expect(
        find.byKey(const Key('tagging-queue-clear-finished-button')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('tagging-queue-clear-finished-button')),
      );
      await tester.pumpAndSettle();

      expect(deletedIds, ['q-lib-skipped', 'q-lib-error']);
      expect(find.byKey(const Key('tagging-queue-item-q-lib-error')), findsNothing);
      expect(find.byKey(const Key('tagging-queue-item-q-lib-pending')), findsOneWidget);
      // No finished items left -> Clear finished button disappears.
      expect(
        find.byKey(const Key('tagging-queue-clear-finished-button')),
        findsNothing,
      );
    });
  });
}
