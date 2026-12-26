import 'dart:async';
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
import 'package:kikite/features/admin/admin_integrations_transcode_views.dart';
import 'package:kikite/features/library/library_screen.dart';
import 'package:kikite/features/player/sonic_path_dialog.dart';
import 'package:kikite/features/playlists/smart_playlist_dialog.dart';
import 'package:kikite/features/search/command_palette.dart';
import 'package:kikite/features/search/search_screen.dart';
import 'package:kikite/features/stats/stats_screen.dart';
import 'package:kikite/shared/bulk_track_selection.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _onzokuServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
  serverType: 'onzoku',
);

const _tracks = [
  Track(
    id: 'tr-1',
    title: 'First Light',
    artist: 'Solaris',
    album: 'Dawn',
    duration: 210,
  ),
  Track(
    id: 'tr-2',
    title: 'Second Wave',
    artist: 'Solaris',
    album: 'Dawn',
    duration: 195,
  ),
  Track(
    id: 'tr-3',
    title: 'Third Horizon',
    artist: 'Solaris',
    album: 'Dawn',
    duration: 240,
  ),
];

class _FakeBackendClient extends SubsonicClient {
  _FakeBackendClient()
    : super(
        _onzokuServer,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

  final List<String> albumListTypes = [];
  int clearCacheCalls = 0;
  bool pagedSearchCalled = false;
  SmartPlaylistRules? lastPreviewRules;

  @override
  Future<OnzokuTranscodeStats> getTranscodeStats() async =>
      const OnzokuTranscodeStats(
        ffmpegReady: true,
        ffmpegPath: '/usr/bin/ffmpeg',
        cacheDir: '/tmp/transcode-cache',
        fileCount: 9,
        sizeBytes: 2048,
        maxBytes: 102400,
        maxConcurrent: 2,
      );

  @override
  Future<int> clearTranscodeCache() async {
    clearCacheCalls++;
    return 9;
  }

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 10,
    int albumCount = 15,
    int songCount = 30,
    String? musicFolderId,
  }) async => SearchResult(
    artists: const [Artist(id: 'ar-1', name: 'Solaris', albumCount: 2)],
    albums: const [
      Album(id: 'al-1', name: 'Dawn', artist: 'Solaris', year: 2024, songCount: 3),
    ],
    songs: query == 'solaris'
        ? [
            ..._tracks,
            for (var i = 4; i <= 30; i++)
              Track(
                id: 'tr-$i',
                title: 'Solaris Track $i',
                artist: 'Solaris',
                album: 'Dawn',
                duration: 180,
              ),
          ]
        : _tracks,
  );

  @override
  Future<SearchResult> search3Paged(
    String query, {
    int artistCount = 20,
    int artistOffset = 0,
    int albumCount = 20,
    int albumOffset = 0,
    int songCount = 30,
    int songOffset = 0,
    String? musicFolderId,
  }) async {
    if (songOffset > 0 || artistOffset > 0 || albumOffset > 0) {
      pagedSearchCalled = true;
      return const SearchResult(
        songs: [
          Track(
            id: 'tr-31',
            title: 'Loaded More Song',
            artist: 'Solaris',
            album: 'Dawn',
            duration: 180,
          ),
        ],
      );
    }
    return const SearchResult(
      artists: [Artist(id: 'ar-1', name: 'Solaris', albumCount: 2)],
      albums: [
        Album(id: 'al-1', name: 'Dawn', artist: 'Solaris', year: 2024, songCount: 3),
      ],
      songs: [
        ..._tracks,
        Track(id: 'tr-10', title: 'Track 10', artist: 'Solaris', duration: 100),
      ],
    );
  }

  @override
  Future<List<Track>> findSonicPath(
    String startSongId,
    String endSongId, {
    int? maxSteps,
  }) async => [
    _tracks[0],
    const Track(
      id: 'tr-bridge',
      title: 'Acoustic Bridge Track',
      artist: 'Interlude',
      duration: 205,
    ),
    _tracks[2],
  ];

  @override
  Future<SmartPlaylistPreview> previewSmartPlaylist(
    SmartPlaylistRules rules, {
    String sortBy = 'random',
    int maxItems = 50,
    int sampleLimit = 10,
  }) async {
    lastPreviewRules = rules;
    return SmartPlaylistPreview(
      totalCount: 12,
      sampleTracks: [_tracks[0]],
    );
  }

  @override
  Future<List<Album>> getAlbumList2({
    required String type,
    int size = 50,
    int offset = 0,
    int? fromYear,
    int? toYear,
    String? genre,
    String? musicFolderId,
  }) async {
    albumListTypes.add(type);
    if (type == 'newest') {
      return const [
        Album(
          id: 'al-new',
          name: 'Newest Server Album',
          artist: 'Future Artist',
          year: 2025,
          songCount: 8,
        ),
      ];
    }
    if (type == 'byYear') {
      return const [
        Album(
          id: 'al-2020s',
          name: 'Decade Album 2022',
          artist: 'Era Artist',
          year: 2022,
          songCount: 10,
        ),
      ];
    }
    return const [
      Album(
        id: 'al-alpha',
        name: 'Alpha Album',
        artist: 'Artist Alpha',
        year: 2021,
        songCount: 6,
      ),
    ];
  }

  @override
  Future<List<Artist>> getArtists({String? musicFolderId}) async => const [
    Artist(id: 'ar-1', name: 'Solaris', albumCount: 2),
  ];

  @override
  Future<List<Playlist>> getPlaylists() async => const [
    Playlist(id: 'pl-1', name: 'Chill Mix', songCount: 3, duration: 645),
  ];

  @override
  Future<SearchResult> getStarred2({String? musicFolderId}) async =>
      SearchResult(songs: [_tracks[0]]);

  @override
  Future<List<SubsonicGenre>> getGenres() async => const [
    SubsonicGenre(value: 'Ambient', songCount: 40, albumCount: 5),
  ];

  @override
  Future<List<MusicFolder>> getMusicFolders() async => const [
    MusicFolder(id: 'mf-1', name: 'Main Library'),
  ];

  @override
  Future<MusicDirectory> getIndexes({String? musicFolderId}) async =>
      const MusicDirectory(
        id: 'mf-1',
        folders: [
          MusicDirectoryFolder(id: 'dir-1', title: 'Solaris Folder', songCount: 3),
        ],
      );

  @override
  Future<MusicDirectory> getMusicDirectory(String id) async =>
      const MusicDirectory(
        id: 'dir-1',
        name: 'Solaris Folder',
        tracks: _tracks,
      );

  @override
  Future<ListeningStats> getStats({String range = '30d', int limit = 15}) async =>
      ListeningStats(
        range: range,
        totalPlays: 50,
        totalDurationSec: 7200,
        uniqueTracks: 15,
        uniqueArtists: 4,
        uniqueAlbums: 6,
        topArtists: const [
          StatsArtist(id: 'ar-1', name: 'Solaris', playCount: 30),
        ],
        topAlbums: const [
          StatsAlbum(
            id: 'al-1',
            name: 'Dawn',
            artist: 'Solaris',
            playCount: 25,
          ),
        ],
        topTracks: [
          for (var i = 0; i < _tracks.length; i++)
            StatsTrack(
              id: _tracks[i].id,
              title: _tracks[i].title,
              artist: _tracks[i].artist,
              album: _tracks[i].album,
              playCount: 20 - i * 3,
              durationSec: _tracks[i].duration,
            ),
        ],
        topGenres: const [StatsGenre(genre: 'Ambient', playCount: 40)],
      );
}

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_onzokuServer);
  return db;
}

Widget _wrapApp({
  required AppDatabase db,
  required FakePlayerService fakePlayer,
  required _FakeBackendClient fakeClient,
  required Widget home,
}) => ProviderScope(
  overrides: [
    appDatabaseProvider.overrideWithValue(db),
    playerServiceProvider.overrideWithValue(fakePlayer),
    subsonicClientProvider.overrideWithValue(fakeClient),
    activeServerProvider.overrideWithValue(_onzokuServer),
    enableDesktopIntegrationsProvider.overrideWithValue(false),
  ],
  child: MaterialApp(
    theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
    home: Scaffold(body: home),
  ),
);

void main() {
  testWidgets(
    'TrackSelectionController & BulkTrackActionBar support range select, Play Next, Queue, and Remove',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      final ctrl = TrackSelectionController();
      addTearDown(ctrl.dispose);

      // Anchor index 0, then shift-select index 2 => selects 0, 1, 2.
      ctrl.handlePrimaryTap(_tracks, 0);
      ctrl.handlePrimaryTap(_tracks, 2, shiftPressed: true);
      expect(ctrl.count, 3);
      expect(ctrl.selectedTracks(_tracks).map((t) => t.id), ['tr-1', 'tr-2', 'tr-3']);

      List<int> removedIndices = [];
      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: Stack(
            children: [
              const SizedBox.expand(),
              BulkTrackActionBar(
                controller: ctrl,
                tracks: _tracks,
                onRemoveFromPlaylist: (selected, indices) async {
                  removedIndices = indices;
                },
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 selected'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(removedIndices, [0, 1, 2]);

      await tester.tap(find.text('Play Next'));
      await tester.pumpAndSettle();
      expect(fakePlayer.opsLog, isNotEmpty);
    },
  );

  testWidgets(
    'AdminTranscodeTab displays FFmpeg cache stats and confirms Clear Transcode Cache',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: AdminTranscodeTab(
            client: fakeClient,
            transcode: const OnzokuTranscodeList(),
            users: const [],
            onRefresh: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Transcode Cache & FFmpeg Status'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);

      await tester.tap(find.text('Clear Transcode Cache'));
      await tester.pumpAndSettle();
      expect(find.text('Clear transcode cache?'), findsOneWidget);

      await tester.tap(find.text('Clear Cache'));
      await tester.pumpAndSettle();
      expect(fakeClient.clearCacheCalls, 1);
    },
  );

  testWidgets(
    'SonicPathDialog searches destination track, previews bridge, and plays it',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: Consumer(
            builder: (context, ref, _) => ElevatedButton(
              onPressed: () => showSonicPathDialog(
                context,
                ref,
                startTrack: _tracks.first,
              ),
              child: const Text('Open Sonic Path'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sonic Path'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Third');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Third Horizon'));
      await tester.tap(find.text('Third Horizon'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Preview (3 tracks)'));
      expect(find.text('Preview (3 tracks)'), findsOneWidget);
      expect(find.text('Acoustic Bridge Track'), findsOneWidget);

      await tester.tap(find.text('Play Bridge'));
      await tester.pumpAndSettle();
      expect(fakePlayer.sources.map((s) => s.track.id), ['tr-1', 'tr-bridge', 'tr-3']);
    },
  );

  testWidgets(
    'SonicPathDialog ignores stale findSonicPath responses and stale search errors',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final firstSearchCompleter = Completer<SearchResult>();
      final firstBridgeCompleter = Completer<List<Track>>();
      final secondBridgeCompleter = Completer<List<Track>>();
      var bridgeCalls = 0;
      final fakeClient = _StaleRaceBackendClient(
        onSearch: (query) {
          if (query == 'BadQuery') return firstSearchCompleter.future;
          return Future.value(
            const SearchResult(songs: _tracks),
          );
        },
        onFindSonicPath: (startId, endId, maxSteps) {
          bridgeCalls++;
          if (bridgeCalls == 1) return firstBridgeCompleter.future;
          return secondBridgeCompleter.future;
        },
      );
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: Consumer(
            builder: (context, ref, _) => ElevatedButton(
              onPressed: () => showSonicPathDialog(
                context,
                ref,
                startTrack: _tracks.first,
              ),
              child: const Text('Open Sonic Path'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sonic Path'));
      await tester.pumpAndSettle();

      // 1. Trigger a search that will fail later, then supersede it with a
      // newer query that succeeds.
      await tester.enterText(find.byType(TextField), 'BadQuery');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(find.byType(TextField), 'Third');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Third Horizon'), findsOneWidget);

      firstSearchCompleter.completeError(Exception('stale search failure'));
      await tester.pumpAndSettle();
      expect(find.textContaining('stale search failure'), findsNothing);
      expect(find.text('Third Horizon'), findsOneWidget);

      // 2. Select destination to start bridge #1, then trigger bridge #2 by
      // tapping another track or steps option before bridge #1 finishes.
      await tester.ensureVisible(find.text('Third Horizon'));
      await tester.tap(find.text('Third Horizon'));
      await tester.pump();
      expect(bridgeCalls, 1);

      // Change step count dropdown (to 12 tracks) to trigger bridge #2.
      final dropdown = find.byType(DropdownButton<int>);
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('12 tracks').last);
      await tester.pump();
      expect(bridgeCalls, 2);

      // Complete bridge #2 first with fresh result, then complete stale bridge #1.
      secondBridgeCompleter.complete([
        _tracks[0],
        const Track(
          id: 'tr-fresh',
          title: 'Fresh Bridge Track',
          artist: 'New',
          duration: 180,
        ),
        _tracks[2],
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Fresh Bridge Track'), findsOneWidget);

      firstBridgeCompleter.complete([
        _tracks[0],
        const Track(
          id: 'tr-stale',
          title: 'Stale Bridge Track',
          artist: 'Old',
          duration: 180,
        ),
        _tracks[2],
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Fresh Bridge Track'), findsOneWidget);
      expect(find.text('Stale Bridge Track'), findsNothing);
    },
  );

  testWidgets(
    'SonicPathDialog cancels pending search debounce and clears searching state on track selection',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      var searchCalls = 0;
      final fakeClient = _StaleRaceBackendClient(
        onSearch: (query) {
          searchCalls++;
          return Future.value(const SearchResult(songs: _tracks));
        },
        onFindSonicPath: (startId, endId, maxSteps) => Future.value(const []),
      );
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: Consumer(
            builder: (context, ref, _) => ElevatedButton(
              onPressed: () => showSonicPathDialog(
                context,
                ref,
                startTrack: _tracks.first,
              ),
              child: const Text('Open Sonic Path'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sonic Path'));
      await tester.pumpAndSettle();

      // Run an initial search so results are displayed.
      await tester.enterText(find.byType(TextField), 'Third');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(searchCalls, 1);
      expect(find.text('Third Horizon'), findsOneWidget);

      // Start typing a new query so _searching becomes true and a debounce
      // timer is pending, then select a displayed result before debounce fires.
      await tester.enterText(find.byType(TextField), 'Third H');
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await tester.ensureVisible(find.text('Third Horizon'));
      await tester.tap(find.text('Third Horizon'));
      await tester.pumpAndSettle();

      // _searching must be cleared and the pending debounce must not fire.
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.pump(const Duration(milliseconds: 350));
      expect(searchCalls, 1);
    },
  );

  testWidgets(
    'SmartPlaylistDialog applies Starter Templates, runs debounced Live Preview, and fits <360px width',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      tester.view.physicalSize = const Size(340, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: Consumer(
            builder: (context, ref, _) => ElevatedButton(
              onPressed: () => showSmartPlaylistDialog(context, ref),
              child: const Text('New Smart'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New Smart'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Lossless Only'));
      await tester.pumpAndSettle();
      expect(find.text('Lossless Only'), findsOneWidget);
      await tester.tap(find.text('Lossless Only'));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      expect(fakeClient.lastPreviewRules?.conditions.first.field, 'lossless');
      expect(find.text('Live preview: 12 matching tracks'), findsOneWidget);
    },
  );

  testWidgets(
    'LibraryScreen queries server for Newest sort, renders Genres/Decades/Folders tabs, and shows Import M3U8',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: const LibraryScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Newest').last);
      await tester.pumpAndSettle();
      expect(fakeClient.albumListTypes, contains('newest'));
      expect(find.text('Newest Server Album'), findsOneWidget);

      await tester.tap(find.text('Genres'));
      await tester.pumpAndSettle();
      expect(find.text('Ambient'), findsOneWidget);

      await tester.tap(find.text('Decades'));
      await tester.pumpAndSettle();
      expect(find.text('Decade Album 2022'), findsOneWidget);

      await tester.tap(find.text('Folders'));
      await tester.pumpAndSettle();
      expect(find.text('Solaris Folder'), findsOneWidget);

      await tester.ensureVisible(find.text('Playlists'));
      await tester.tap(find.text('Playlists'));
      await tester.pumpAndSettle();
      expect(find.text('Import M3U8'), findsOneWidget);
    },
  );

  testWidgets(
    'StatsScreen queues full Top Tracks list at tapped index and exposes Save Top Tracks as Playlist',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: const StatsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Save Top Tracks as Playlist'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second Wave'));
      await tester.pumpAndSettle();

      expect(fakePlayer.sources.map((s) => s.track.id), ['tr-1', 'tr-2', 'tr-3']);
    },
  );

  testWidgets(
    'SearchScreen persists recent searches, filters result types, and paginates with Load more',
    (tester) async {
      final db = await _seedDb();
      await db.setSetting(
        'search_recent_history_v1::${_onzokuServer.id}',
        jsonEncode(['solaris']),
      );
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: const SearchScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Recent searches'), findsOneWidget);
      await tester.tap(find.text('solaris'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Artists (1)'), findsOneWidget);
      expect(find.text('Albums (1)'), findsOneWidget);
      expect(find.text('Songs (30)'), findsOneWidget);

      await tester.tap(find.text('Songs (30)'));
      await tester.pumpAndSettle();
      expect(find.text('Artists'), findsNothing);
      expect(find.text('First Light'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Load more songs'),
        400,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Load more songs'));
      await tester.pumpAndSettle();
      expect(fakeClient.pagedSearchCalled, isTrue);
      expect(find.text('Songs (31)'), findsOneWidget);
    },
  );

  testWidgets(
    'CommandPaletteDialog includes Stats, Layout Editor, Equalizer, Acoustic Bridge, and Theme actions',
    (tester) async {
      final db = await _seedDb();
      final fakePlayer = FakePlayerService();
      final fakeClient = _FakeBackendClient();
      addTearDown(db.close);
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          fakePlayer: fakePlayer,
          fakeClient: fakeClient,
          home: CommandPaletteDialog(onClose: () {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'stats');
      await tester.pumpAndSettle();
      expect(find.text('Listening Stats'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'layout editor');
      await tester.pumpAndSettle();
      expect(find.text('Player Layout Editor'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'equalizer');
      await tester.pumpAndSettle();
      expect(find.text('Equalizer'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'sonic');
      await tester.pumpAndSettle();
      expect(find.text('Build Acoustic Bridge (Sonic Path)'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Toggle Light');
      await tester.pumpAndSettle();
      expect(find.text('Toggle Light / Dark Theme'), findsOneWidget);
    },
  );
}

class _StaleRaceBackendClient extends _FakeBackendClient {
  _StaleRaceBackendClient({
    required this.onSearch,
    required this.onFindSonicPath,
  });

  final Future<SearchResult> Function(String query) onSearch;
  final Future<List<Track>> Function(
    String startSongId,
    String endSongId,
    int? maxSteps,
  ) onFindSonicPath;

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 20,
    int albumCount = 20,
    int songCount = 20,
    String? musicFolderId,
  }) => onSearch(query);

  @override
  Future<List<Track>> findSonicPath(
    String startSongId,
    String endSongId, {
    int? maxSteps,
  }) => onFindSonicPath(startSongId, endSongId, maxSteps);
}
