import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/search/search_screen.dart';
import 'package:kikite/features/search/unified_search_helper.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
);

const _synthTrack = Track(
  id: 'tr-synth-1',
  title: 'Synth Skyline',
  artist: 'Neon Pulse',
  artistId: 'ar-neon',
  album: 'Synth Horizons',
  albumId: 'al-synth',
  duration: 210,
  genre: 'Synthwave',
);

const _jazzTrack = Track(
  id: 'tr-jazz-1',
  title: 'Midnight Blue',
  artist: 'Velvet Quartet',
  artistId: 'ar-velvet',
  album: 'After Hours',
  albumId: 'al-hours',
  duration: 245,
  genre: 'Jazz',
);

const _offlineTrack = Track(
  id: 'tr-off-1',
  title: 'Neon Highway',
  artist: 'Chrome Runner',
  artistId: 'ar-chrome',
  album: 'Neon Nights',
  albumId: 'al-neon',
  duration: 198,
  genre: 'Synthwave',
  track: 1,
);

const _queuedTrack = Track(
  id: 'tr-queued-1',
  title: 'Neon Pending',
  artist: 'Pending Artist',
  artistId: 'ar-pending',
  album: 'Pending Album',
  albumId: 'al-pending',
  duration: 180,
  genre: 'Synthwave',
);

const _testAlbum = Album(
  id: 'al-synth',
  name: 'Synth Horizons',
  artist: 'Neon Pulse',
  artistId: 'ar-neon',
  songCount: 8,
  songs: [_synthTrack],
);

const _testArtist = Artist(
  id: 'ar-neon',
  name: 'Neon Pulse',
  albumCount: 3,
);

const _playlists = [
  Playlist(
    id: 'pl-1',
    name: 'Late Night Synth',
    comment: 'Curated retro drive vibes',
    owner: 'rain',
    songCount: 12,
  ),
  Playlist(
    id: 'pl-2',
    name: 'Morning Coffee',
    comment: 'Includes soft synthwave instrumentals',
    owner: 'rain',
    songCount: 9,
  ),
  Playlist(
    id: 'pl-3',
    name: 'Classical Focus',
    comment: 'Piano and strings',
    owner: 'rain',
    songCount: 20,
  ),
];

const _genres = [
  SubsonicGenre(value: 'Synthwave', songCount: 42, albumCount: 6),
  SubsonicGenre(value: 'Synthpop', songCount: 18, albumCount: 3),
  SubsonicGenre(value: 'Jazz', songCount: 30, albumCount: 5),
];

DownloadsState _buildSampleDownloads() {
  final now = DateTime(2026, 1, 1);
  return DownloadsState.precomputed(
    serverId: _testServer.id,
    tracks: {
      _offlineTrack.id: OfflineTrackEntry(
        track: _offlineTrack,
        status: DownloadTaskStatus.completed,
        localPath: '/tmp/neon_highway.flac',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'max',
        format: 'flac',
        bitRate: 1000,
        fileBytes: 12345678,
        bytesReceived: 12345678,
        totalBytes: 12345678,
        addedAt: now,
        lastPlayedAt: now,
        completedAt: now,
      ),
      _queuedTrack.id: OfflineTrackEntry(
        track: _queuedTrack,
        status: DownloadTaskStatus.queued,
        localPath: '',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'max',
        format: 'flac',
        bitRate: 0,
        fileBytes: 0,
        bytesReceived: 0,
        totalBytes: 0,
        addedAt: now,
        lastPlayedAt: now,
      ),
    },
    containers: [
      OfflineContainerEntry(
        type: 'album',
        id: _offlineTrack.albumId,
        title: _offlineTrack.album,
        subtitle: _offlineTrack.artist,
        coverId: '',
        trackIds: [_offlineTrack.id],
        addedAt: now,
      ),
      OfflineContainerEntry(
        type: 'playlist',
        id: 'pl-off-1',
        title: 'Offline Neon Mix',
        subtitle: 'Roadtrip favorites',
        coverId: '',
        trackIds: [_offlineTrack.id],
        addedAt: now,
      ),
    ],
  );
}

class _FixedDownloadsNotifier extends DownloadsNotifier {
  _FixedDownloadsNotifier(this._value);

  final DownloadsState _value;

  @override
  DownloadsState build() => _value;
}

class _FakeUnifiedSearchClient extends SubsonicClient {
  _FakeUnifiedSearchClient({this.failSearch = false})
    : super(
        _testServer,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

  final bool failSearch;
  int searchCalls = 0;
  String? lastPlayedGenre;

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 10,
    int albumCount = 15,
    int songCount = 30,
    String? musicFolderId,
  }) async {
    searchCalls++;
    if (failSearch) {
      throw Exception('SocketException: Failed host lookup');
    }
    return const SearchResult(
      artists: [_testArtist],
      albums: [_testAlbum],
      songs: [_synthTrack],
    );
  }

  @override
  Future<List<Playlist>> getPlaylists() async => _playlists;

  @override
  Future<List<SubsonicGenre>> getGenres() async => _genres;

  @override
  Future<List<Track>> getSongsByGenre(
    String genre, {
    int count = 50,
    int offset = 0,
    String? musicFolderId,
  }) async {
    lastPlayedGenre = genre;
    return const [_synthTrack, _jazzTrack];
  }
}

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

void main() {
  group('unified_search_helper unit tests', () {
    test('filterMatchingPlaylists matches name, comment, and owner', () {
      final bySynth = filterMatchingPlaylists(_playlists, 'synth');
      expect(bySynth.map((p) => p.id).toList(), ['pl-1', 'pl-2']);

      final byComment = filterMatchingPlaylists(_playlists, 'retro drive');
      expect(byComment.map((p) => p.id).toList(), ['pl-1']);

      final empty = filterMatchingPlaylists(_playlists, '   ');
      expect(empty, isEmpty);
    });

    test('filterMatchingGenres matches name and sorts by relevance', () {
      final matched = filterMatchingGenres(_genres, 'synth');
      expect(matched.map((g) => g.value).toList(), ['Synthwave', 'Synthpop']);

      final exact = filterMatchingGenres(_genres, 'jazz');
      expect(exact.map((g) => g.value).toList(), ['Jazz']);

      expect(filterMatchingGenres(_genres, ''), isEmpty);
    });

    test(
      'buildOfflineSearchResults matches completed tracks, albums, artists, playlists, genres and ignores queued',
      () {
        final downloads = _buildSampleDownloads();

        final neonRes = buildOfflineSearchResults(downloads, 'neon');
        expect(neonRes.songs.map((t) => t.id).toList(), [_offlineTrack.id]);
        expect(neonRes.albums.map((a) => a.id).toList(), [
          _offlineTrack.albumId,
        ]);
        expect(neonRes.playlists.map((p) => p.id).toList(), ['pl-off-1']);
        // Queued track should never appear in offline results.
        expect(
          neonRes.songs.any((t) => t.id == _queuedTrack.id),
          isFalse,
        );

        final artistRes = buildOfflineSearchResults(downloads, 'chrome');
        expect(artistRes.artists.map((a) => a.name).toList(), [
          'Chrome Runner',
        ]);

        final genreRes = buildOfflineSearchResults(downloads, 'synthwave');
        expect(genreRes.genres.map((g) => g.value).toList(), ['Synthwave']);
        expect(genreRes.genres.first.songCount, 1);
        expect(genreRes.genres.first.albumCount, 1);
      },
    );
  });

  group('SearchScreen unified playlists, genres & offline fallback', () {
    testWidgets(
      'displays matching Playlists and Genres alongside Artists, Albums, and Songs with working filter chips',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fakeClient = _FakeUnifiedSearchClient();
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              subsonicClientProvider.overrideWithValue(fakeClient),
              playerServiceProvider.overrideWithValue(fakePlayer),
              isDeviceOfflineProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                AppThemeMode.values.first,
                AppAccent.values.first,
              ),
              home: const Scaffold(body: SearchScreen(initialQuery: 'synth')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Filter chips include Playlists (2) and Genres (2).
        expect(find.text('Playlists (2)'), findsOneWidget);
        expect(find.text('Genres (2)'), findsOneWidget);

        // Matching playlists (both name match and comment match) appear.
        expect(find.text('Late Night Synth'), findsOneWidget);
        expect(find.text('Morning Coffee'), findsOneWidget);
        expect(find.text('Classical Focus'), findsNothing);

        // Matching genres appear.
        expect(find.text('Synthwave'), findsOneWidget);
        expect(find.text('Synthpop'), findsOneWidget);
        expect(find.text('Jazz'), findsNothing);

        // Filter to Playlists only.
        await tester.ensureVisible(find.text('Playlists (2)'));
        await tester.tap(find.text('Playlists (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Late Night Synth'), findsOneWidget);
        expect(find.text('Synthwave'), findsNothing);
        expect(find.text('Synth Skyline'), findsNothing);

        // Filter to Genres only and tap a genre chip to play it.
        await tester.ensureVisible(find.text('Genres (2)'));
        await tester.tap(find.text('Genres (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Synthwave'), findsOneWidget);
        expect(find.text('Late Night Synth'), findsNothing);

        await tester.tap(find.text('Synthwave'));
        await tester.pumpAndSettle();
        expect(fakeClient.lastPlayedGenre, 'Synthwave');
      },
    );

    testWidgets(
      'automatically searches offline library with subtle indicator when device is offline',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fakeClient = _FakeUnifiedSearchClient(failSearch: true);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);
        final downloads = _buildSampleDownloads();

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              subsonicClientProvider.overrideWithValue(fakeClient),
              playerServiceProvider.overrideWithValue(fakePlayer),
              isDeviceOfflineProvider.overrideWithValue(true),
              downloadsProvider.overrideWith(
                () => _FixedDownloadsNotifier(downloads),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                AppThemeMode.values.first,
                AppAccent.values.first,
              ),
              home: const Scaffold(body: SearchScreen(initialQuery: 'neon')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Did not call remote search3 while offline.
        expect(fakeClient.searchCalls, 0);

        // Shows subtle offline indicator instead of an error screen.
        expect(find.text('Searching offline library'), findsOneWidget);
        expect(find.text('Neon Nights'), findsOneWidget);
        expect(find.text('Offline Neon Mix'), findsOneWidget);

        // Tap Songs filter chip to verify matching offline track is rendered.
        await tester.ensureVisible(find.text('Songs (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Songs (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Neon Highway'), findsOneWidget);
      },
    );

    testWidgets(
      'falls back to offline library with Retry action when remote search3 fails',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fakeClient = _FakeUnifiedSearchClient(failSearch: true);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);
        final downloads = _buildSampleDownloads();

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              subsonicClientProvider.overrideWithValue(fakeClient),
              playerServiceProvider.overrideWithValue(fakePlayer),
              isDeviceOfflineProvider.overrideWithValue(false),
              downloadsProvider.overrideWith(
                () => _FixedDownloadsNotifier(downloads),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                AppThemeMode.values.first,
                AppAccent.values.first,
              ),
              home: const Scaffold(body: SearchScreen(initialQuery: 'neon')),
            ),
          ),
        );
        // Allow _withRetries backoff (250ms + 500ms) to complete and fail.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();

        expect(fakeClient.searchCalls, greaterThan(0));
        expect(find.text('Searching offline library'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Neon Nights'), findsOneWidget);
        expect(find.text('Offline Neon Mix'), findsOneWidget);

        await tester.ensureVisible(find.text('Songs (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Songs (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Neon Highway'), findsOneWidget);
      },
    );
  });
}
