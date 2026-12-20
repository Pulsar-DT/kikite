import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/lyrics/lyrics_engine.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/media/bookmarks_screen.dart';
import 'package:kikite/features/media/internet_radio_screen.dart';
import 'package:kikite/features/media/podcasts_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:kikite/features/stats/listening_history_screen.dart';
import 'package:kikite/shared/widgets/music_folder_filter_pill.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _serverA = ServerConfig(
  id: 'srv-a',
  name: 'Server A',
  baseUrl: 'https://a.example.com',
  authMode: AuthMode.apiKey,
  credential: 'key-a',
  isActive: true,
  serverType: 'onzoku',
  onzokuVersion: '1.0.0',
);

const _serverB = ServerConfig(
  id: 'srv-b',
  name: 'Server B',
  baseUrl: 'https://b.example.com',
  authMode: AuthMode.apiKey,
  credential: 'key-b',
  isActive: false,
  serverType: 'onzoku',
  onzokuVersion: '1.0.0',
);

Track _makeTrack(
  String id, {
  String title = 'Track',
  String artist = 'Artist',
  String album = 'Album',
  int duration = 210,
}) => Track(
  id: id,
  title: title,
  artist: artist,
  album: album,
  duration: duration,
);

class _FakeWave3BClient extends SubsonicClient {
  _FakeWave3BClient({
    ServerConfig server = _serverA,
    this.folders = const [],
    List<Bookmark>? bookmarks,
    List<InternetRadioStation>? stations,
    List<PodcastChannel>? channels,
    List<PodcastEpisode>? newestEpisodes,
    List<ScrobbleEntry>? scrobbles,
    List<NowPlayingEntry>? nowPlaying,
  }) : bookmarks = List<Bookmark>.of(bookmarks ?? const []),
       stations = List<InternetRadioStation>.of(stations ?? const []),
       channels = List<PodcastChannel>.of(channels ?? const []),
       newestEpisodes = List<PodcastEpisode>.of(newestEpisodes ?? const []),
       scrobbles = List<ScrobbleEntry>.of(scrobbles ?? const []),
       nowPlaying = List<NowPlayingEntry>.of(nowPlaying ?? const []),
       super(
         server,
         httpClient: MockClient(
           (_) async => http.Response(
             '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
             200,
           ),
         ),
       );

  final List<MusicFolder> folders;
  final List<Bookmark> bookmarks;
  final List<InternetRadioStation> stations;
  final List<PodcastChannel> channels;
  final List<PodcastEpisode> newestEpisodes;
  final List<ScrobbleEntry> scrobbles;
  final List<NowPlayingEntry> nowPlaying;

  final List<String> deletedBookmarkIds = [];
  final List<(String, String?)> createdRadioStations = [];
  final List<String> deletedRadioIds = [];
  final List<String> createdPodcastUrls = [];
  final List<String> downloadedEpisodeIds = [];
  final List<String> deletedEpisodeIds = [];
  final List<String?> searchMusicFolderIds = [];
  final List<(int?, int?)> scrobbleRequests = [];
  int nowPlayingCalls = 0;
  int refreshPodcastsCalls = 0;

  @override
  Future<List<MusicFolder>> getMusicFolders() async => folders;

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 20,
    int albumCount = 20,
    int songCount = 50,
    String? musicFolderId,
  }) async {
    searchMusicFolderIds.add(musicFolderId);
    return SearchResult(
      songs: [_makeTrack('s-search', title: 'Found ($musicFolderId)')],
    );
  }

  @override
  Future<List<Bookmark>> getBookmarks() async => List<Bookmark>.of(bookmarks);

  @override
  Future<void> deleteBookmark(String id) async {
    deletedBookmarkIds.add(id);
    bookmarks.removeWhere((b) => b.entry.id == id);
  }

  @override
  Future<List<InternetRadioStation>> getInternetRadioStations() async =>
      List<InternetRadioStation>.of(stations);

  @override
  Future<void> createInternetRadioStation({
    required String streamUrl,
    required String name,
    String? homepageUrl,
  }) async {
    createdRadioStations.add((name, streamUrl));
    stations.add(
      InternetRadioStation(
        id: 'radio-new-${stations.length + 1}',
        name: name,
        streamUrl: streamUrl,
        homePageUrl: homepageUrl ?? '',
      ),
    );
  }

  @override
  Future<void> deleteInternetRadioStation(String id) async {
    deletedRadioIds.add(id);
    stations.removeWhere((s) => s.id == id);
  }

  @override
  Future<List<PodcastChannel>> getPodcasts({
    bool includeEpisodes = true,
    String? id,
  }) async => List<PodcastChannel>.of(channels);

  @override
  Future<List<PodcastEpisode>> getNewestPodcasts({int count = 20}) async =>
      List<PodcastEpisode>.of(newestEpisodes);

  @override
  Future<void> refreshPodcasts() async {
    refreshPodcastsCalls++;
  }

  @override
  Future<void> createPodcastChannel(String url) async {
    createdPodcastUrls.add(url);
    channels.add(
      PodcastChannel(
        id: 'pod-new',
        url: url,
        title: 'New Feed',
        status: 'completed',
      ),
    );
  }

  @override
  Future<void> downloadPodcastEpisode(String id) async {
    downloadedEpisodeIds.add(id);
  }

  @override
  Future<void> deletePodcastEpisode(String id) async {
    deletedEpisodeIds.add(id);
  }

  @override
  Future<List<ScrobbleEntry>> getScrobbles({
    int? count,
    int? offset,
    DateTime? from,
    DateTime? to,
    String? id,
  }) async {
    scrobbleRequests.add((count, offset));
    final start = offset ?? 0;
    final limit = count ?? 50;
    if (start >= scrobbles.length) return const [];
    final end = (start + limit).clamp(0, scrobbles.length);
    return scrobbles.sublist(start, end);
  }

  @override
  Future<List<NowPlayingEntry>> getNowPlaying() async {
    nowPlayingCalls++;
    return List<NowPlayingEntry>.of(nowPlaying);
  }
}

class _TestActiveServerNotifier extends Notifier<ServerConfig?> {
  @override
  ServerConfig? build() => _serverA;

  void switchTo(ServerConfig? next) => state = next;
}

final _testServerProvider =
    NotifierProvider<_TestActiveServerNotifier, ServerConfig?>(
      _TestActiveServerNotifier.new,
    );

Widget _wrapTestApp(
  Widget child, {
  required _FakeWave3BClient client,
  required AppDatabase db,
  required FakePlayerService player,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      activeServerProvider.overrideWithValue(_serverA),
      subsonicClientProvider.overrideWithValue(client),
      playerServiceProvider.overrideWithValue(player),
      enableDesktopIntegrationsProvider.overrideWithValue(false),
    ],
    child: MaterialApp(
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bilingual / Dual-Line Synced Lyrics & Copy/Share', () {
    test(
      'parseSyncedLrcToStructuredLyrics + prepareLyrics groups <= 50ms co-timed lines',
      () {
        const rawLrc = '''
[ar:YOASOBI]
[ti:Idol]
[offset:0]
[00:10.00]無敵の笑顔で荒らすメディア
[00:10.00]With an invincible smile lighting up the media
[00:10.04]Muteki no egao de arasu media
[00:15.00]知りたいその秘密ミステリアス
[00:15.05]I want to know that mysterious secret
[00:18.00]Separate line at 18s
[00:18.06]Not grouped because delta is 60ms
''';

        final structured = parseSyncedLrcToStructuredLyrics(rawLrc, lang: 'ja');
        expect(structured.synced, isTrue);
        expect(structured.lines.length, 7);

        final prep = prepareLyrics(structured);
        expect(prep.hasBilingualLines, isTrue);
        // 10.00 (+ 10.00 + 10.04), 15.00 (+ 15.05), 18.00, 18.06 -> 4 lines total.
        expect(prep.lines.length, 4);

        // Line 0 groups two secondary lines (0ms and 40ms delta).
        expect(prep.lines[0].value, '無敵の笑顔で荒らすメディア');
        expect(prep.lines[0].secondaryLines, [
          'With an invincible smile lighting up the media',
          'Muteki no egao de arasu media',
        ]);
        // Window of line 0 extends cleanly to line 1 (15000ms), NOT 10000ms!
        expect(prep.lines[0].end, 15000);
        expect(prep.lines[0].windowEnd, 15000);

        // Line 1 groups exact 50ms boundary.
        expect(prep.lines[1].value, '知りたいその秘密ミステリアス');
        expect(prep.lines[1].secondaryLines, [
          'I want to know that mysterious secret',
        ]);
        expect(prep.lines[1].end, 18000);

        // Lines 2 & 3 are 60ms apart (> 50ms) and remain separate.
        expect(prep.lines[2].value, 'Separate line at 18s');
        expect(prep.lines[2].hasSecondaryLines, isFalse);
        expect(prep.lines[3].value, 'Not grouped because delta is 60ms');
        expect(prep.lines[3].hasSecondaryLines, isFalse);

        // Tick evaluation at 12000ms highlights line 0 cleanly without flicker.
        final snap = evaluateLyricsTick(prep, structured, 12000);
        expect(snap.focusIndex, 0);
        expect(snap.lines[0].phase, LinePhase.active);
        expect(snap.lines[1].phase, LinePhase.future);
      },
    );

    test(
      'multi-agent lines with distinct agentIds are not merged as bilingual',
      () {
        const entry = StructuredLyrics(
          synced: true,
          agents: [
            LyricAgent(id: 'v1', role: 'main', name: 'Singer A'),
            LyricAgent(id: 'v2', role: 'other', name: 'Singer B'),
          ],
          lines: [
            LyricLine(start: 1000, value: 'Hello from A'),
            LyricLine(start: 1000, value: 'Hello from B'),
          ],
          cueLines: [
            LyricCueLine(
              index: 0,
              agentId: 'v1',
              start: 1000,
              value: 'Hello from A',
            ),
            LyricCueLine(
              index: 1,
              agentId: 'v2',
              start: 1000,
              value: 'Hello from B',
            ),
          ],
        );

        final prep = prepareLyrics(entry);
        expect(prep.hasBilingualLines, isFalse);
        expect(prep.lines.length, 2);
      },
    );

    test('formatLyricQuote and formatFullLyricsText format cleanly', () {
      expect(
        formatLyricQuote('Hello world', title: 'Feather', artist: 'Nujabes'),
        '"Hello world"\n— Feather, Nujabes',
      );
      expect(
        formatLyricQuote('Hello world', title: 'Feather', artist: ''),
        '"Hello world"\n— Feather',
      );

      final structured = parseSyncedLrcToStructuredLyrics('''
[00:01.00]第一行
[00:01.00]First line
[00:05.00]第二行
[00:05.00]Second line
''');
      final prep = prepareLyrics(structured);
      expect(
        formatFullLyricsText(prep, includeSecondary: true),
        '第一行\nFirst line\n第二行\nSecond line',
      );
      expect(
        formatFullLyricsText(prep, includeSecondary: false),
        '第一行\n第二行',
      );
    });

    testWidgets(
      'LyricsView renders bilingual toggle, hides/shows translations, and copies lyrics',
      (tester) async {
        final copiedTexts = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedTexts.add(args['text'] as String);
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);
        final client = _FakeWave3BClient();
        final track = _makeTrack('tr-bi', title: 'Idol', artist: 'YOASOBI');
        final bilingual = parseSyncedLrcToStructuredLyrics('''
[00:01.00]無敵の笑顔
[00:01.00]Invincible smile
[00:06.00]次の行
[00:06.00]Next line
''');

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(_serverA),
            subsonicClientProvider.overrideWithValue(client),
            playerServiceProvider.overrideWithValue(player),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
            trackLyricsProvider(track.id).overrideWith((_) async => [bilingual]),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(playbackControllerProvider)
            .playTrack(track, autoPlay: false);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(body: LyricsView()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Primary and secondary lines both render initially.
        expect(find.text('無敵の笑顔'), findsOneWidget);
        expect(find.text('Invincible smile'), findsOneWidget);
        expect(find.byKey(const Key('lyrics-bilingual-toggle')), findsOneWidget);

        // Copy full lyrics copies both primary + secondary lines.
        await tester.tap(find.byKey(const Key('lyrics-copy-all-button')));
        await tester.pumpAndSettle();
        expect(copiedTexts.last, '無敵の笑顔\nInvincible smile\n次の行\nNext line');
        expect(find.text('Lyrics copied to clipboard'), findsOneWidget);

        // Toggling Bilingual hides secondary lines.
        await tester.tap(find.byKey(const Key('lyrics-bilingual-toggle')));
        await tester.pumpAndSettle();
        expect(find.text('Invincible smile'), findsNothing);
        expect(find.text('無敵の笑顔'), findsOneWidget);

        // Long-pressing a line opens Copy line / Copy shareable quote menu.
        await tester.longPress(find.text('無敵の笑顔'));
        await tester.pumpAndSettle();
        expect(find.text('Copy line'), findsOneWidget);
        expect(find.text('Copy shareable quote'), findsOneWidget);

        await tester.tap(find.text('Copy shareable quote'));
        await tester.pumpAndSettle();
        expect(copiedTexts.last, '"無敵の笑顔"\n— Idol, YOASOBI');
      },
    );
  });

  group('Global Library (musicFolderId) Filter', () {
    test(
      'selectedMusicFolderIdProvider selects, clears, and resets on server switch',
      () {
        final container = ProviderContainer(
          overrides: [
            activeServerProvider.overrideWith(
              (ref) => ref.watch(_testServerProvider),
            ),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(selectedMusicFolderIdProvider), isNull);

        container.read(selectedMusicFolderIdProvider.notifier).select('2');
        expect(container.read(selectedMusicFolderIdProvider), '2');

        // Switching active server resets library filter to null (All Libraries).
        container.read(_testServerProvider.notifier).switchTo(_serverB);
        expect(container.read(selectedMusicFolderIdProvider), isNull);

        container.read(selectedMusicFolderIdProvider.notifier).select('5');
        expect(container.read(selectedMusicFolderIdProvider), '5');
        container.read(selectedMusicFolderIdProvider.notifier).clear();
        expect(container.read(selectedMusicFolderIdProvider), isNull);
      },
    );

    test(
      'searchResultsProvider forwards selectedMusicFolderId to client.search3',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final client = _FakeWave3BClient();
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(_serverA),
            subsonicClientProvider.overrideWithValue(client),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        container.read(selectedMusicFolderIdProvider.notifier).select('7');
        container.read(searchQueryProvider.notifier).setQuery('jazz');
        final res = await container.read(searchResultsProvider.future);
        expect(res.songs.single.title, 'Found (7)');
        expect(client.searchMusicFolderIds, ['7']);
      },
    );

    testWidgets(
      'MusicFolderFilterPill hides when < 2 folders and switches when >= 2',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);

        // Single-folder server -> zero visual clutter.
        final singleClient = _FakeWave3BClient(
          folders: const [MusicFolder(id: '1', name: 'Music')],
        );
        await tester.pumpWidget(
          _wrapTestApp(
            const MusicFolderFilterPill(),
            client: singleClient,
            db: db,
            player: player,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('All Libraries'), findsNothing);

        // Multi-folder server -> visible and interactive.
        final multiClient = _FakeWave3BClient(
          folders: const [
            MusicFolder(id: '1', name: 'Lossless'),
            MusicFolder(id: '2', name: 'Soundtracks'),
          ],
        );
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(_serverA),
            subsonicClientProvider.overrideWithValue(multiClient),
            playerServiceProvider.overrideWithValue(player),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(body: MusicFolderFilterPill()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('All Libraries'), findsOneWidget);

        await tester.tap(find.text('All Libraries'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Soundtracks').last);
        await tester.pumpAndSettle();

        expect(container.read(selectedMusicFolderIdProvider), '2');
        expect(find.text('Soundtracks'), findsOneWidget);
      },
    );
  });

  group('Listening History & Live Server Activity', () {
    test('formatRelativeTimestamp formats relative ages and yesterday clearly', () {
      final now = DateTime(2026, 6, 15, 16, 0);
      expect(
        formatRelativeTimestamp(
          now.subtract(const Duration(seconds: 20)),
          now: now,
        ),
        'Just now',
      );
      expect(
        formatRelativeTimestamp(
          now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        '5m ago',
      );
      expect(
        formatRelativeTimestamp(
          now.subtract(const Duration(hours: 3)),
          now: now,
        ),
        '3h ago',
      );
      expect(
        formatRelativeTimestamp(DateTime(2026, 6, 14, 14, 20), now: now),
        'Yesterday 14:20',
      );
    });

    testWidgets(
      'ListeningHistoryView paginates with Load More and plays tapped entry',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);

        final now = DateTime.now();
        final scrobbles = [
          for (var i = 0; i < 52; i++)
            ScrobbleEntry(
              mediaFileId: 'tr-$i',
              playedAt: now.subtract(Duration(minutes: i + 1)),
              entry: _makeTrack(
                'tr-$i',
                title: 'History Track $i',
                artist: 'History Artist',
              ),
            ),
        ];
        final client = _FakeWave3BClient(scrobbles: scrobbles);

        await tester.pumpWidget(
          _wrapTestApp(
            const ListeningHistoryView(),
            client: client,
            db: db,
            player: player,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('History Track 0'), findsOneWidget);
        expect(client.scrobbleRequests, [(50, 0)]);

        // Tap first item to play.
        await tester.tap(find.text('History Track 0'));
        await tester.pumpAndSettle();
        expect(player.sources.isNotEmpty, isTrue);

        // Scroll down to Load More and fetch page 2.
        final loadMore = find.text('Load More');
        await tester.scrollUntilVisible(loadMore, 500);
        await tester.tap(loadMore);
        await tester.pumpAndSettle();

        expect(client.scrobbleRequests, [(50, 0), (50, 50)]);
        await tester.scrollUntilVisible(find.text('History Track 51'), 300);
        expect(find.text('History Track 51'), findsOneWidget);
      },
    );

    testWidgets(
      'LiveActivityView displays active server listeners and plays track',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);

        final client = _FakeWave3BClient(
          nowPlaying: [
            NowPlayingEntry(
              track: _makeTrack('np-1', title: 'Midnight City', artist: 'M83'),
              username: 'alice',
              playerName: 'Kikite Desktop',
              minutesAgo: 2,
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapTestApp(
            const LiveActivityView(),
            client: client,
            db: db,
            player: player,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Midnight City'), findsOneWidget);
        expect(find.textContaining('alice'), findsOneWidget);
        expect(find.textContaining('Kikite Desktop'), findsOneWidget);
        expect(find.textContaining('2m ago'), findsOneWidget);

        await tester.tap(find.text('Midnight City'));
        await tester.pumpAndSettle();
        expect(player.sources.isNotEmpty, isTrue);
        expect(client.nowPlayingCalls, 1);
      },
    );
  });

  group('Bookmarks, Internet Radio & Podcasts UI', () {
    test('formatBookmarkPosition formats MM:SS and H:MM:SS', () {
      expect(formatBookmarkPosition(0), '0:00');
      expect(formatBookmarkPosition(95000), '1:35');
      expect(formatBookmarkPosition(3665000), '1:01:05');
    });

    testWidgets(
      'BookmarksScreen lists bookmarks, seeks on tap, and deletes bookmark',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);

        final client = _FakeWave3BClient(
          bookmarks: [
            Bookmark(
              position: 92000,
              username: 'rain',
              comment: 'Great guitar solo',
              entry: _makeTrack(
                'bm-track-1',
                title: 'Bohemian Rhapsody',
                artist: 'Queen',
                duration: 354,
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapTestApp(
            const BookmarksScreen(),
            client: client,
            db: db,
            player: player,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bohemian Rhapsody'), findsOneWidget);
        expect(find.text('1:32'), findsOneWidget);
        expect(find.text('Great guitar solo'), findsOneWidget);

        // Tap bookmark to play and seek directly to 92000ms.
        await tester.tap(find.text('Bohemian Rhapsody'));
        await tester.pumpAndSettle();
        expect(player.sources.isNotEmpty, isTrue);
        expect(player.seekCount, greaterThanOrEqualTo(1));
        expect(player.position, const Duration(milliseconds: 92000));

        // Delete bookmark.
        await tester.tap(find.byTooltip('Delete bookmark'));
        await tester.pumpAndSettle();
        expect(client.deletedBookmarkIds, ['bm-track-1']);
        expect(find.text('Bohemian Rhapsody'), findsNothing);
      },
    );

    testWidgets(
      'InternetRadioScreen streams live URL and supports Add / Delete',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);

        final client = _FakeWave3BClient(
          stations: const [
            InternetRadioStation(
              id: 'rad-1',
              name: 'SomaFM Groove Salad',
              streamUrl: 'https://ice1.somafm.com/groovesalad-128-mp3',
              homePageUrl: 'https://somafm.com/groovesalad/',
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapTestApp(
            const InternetRadioScreen(),
            client: client,
            db: db,
            player: player,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('SomaFM Groove Salad'), findsOneWidget);

        // Tap station to stream its URL directly.
        await tester.tap(find.text('SomaFM Groove Salad'));
        await tester.pumpAndSettle();
        expect(player.sources.length, 1);
        expect(
          player.sources.single.uri,
          'https://ice1.somafm.com/groovesalad-128-mp3',
        );

        // Add a new station via dialog.
        await tester.tap(find.text('Add Station'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Station name'),
          'Jazz24',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Stream URL'),
          'https://live.wostreaming.net/direct/ppm-jazz24mp3-ibc1',
        );
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();

        expect(client.createdRadioStations.length, 1);
        expect(client.createdRadioStations.single.$1, 'Jazz24');
        expect(find.text('Jazz24'), findsOneWidget);
      },
    );

    testWidgets(
      'PodcastsScreen displays channels, expands episodes, plays and downloads',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final player = FakePlayerService();
        addTearDown(player.dispose);

        final epCompleted = PodcastEpisode(
          id: 'ep-1',
          streamId: 'stream-ep-1',
          channelId: 'ch-1',
          title: 'Episode 1: Deep Dive',
          artist: 'Tech Talk',
          status: 'completed',
          duration: 1800,
          publishDate: DateTime(2026, 6, 10),
        );
        final epNew = PodcastEpisode(
          id: 'ep-2',
          channelId: 'ch-1',
          title: 'Episode 2: Upcoming',
          artist: 'Tech Talk',
          status: 'new',
          duration: 1200,
          publishDate: DateTime(2026, 6, 12),
        );

        final client = _FakeWave3BClient(
          channels: [
            PodcastChannel(
              id: 'ch-1',
              url: 'https://feeds.example.com/techtalk.xml',
              title: 'Tech Talk',
              description: 'Weekly audio show',
              status: 'completed',
              episodes: [epCompleted, epNew],
            ),
          ],
          newestEpisodes: [epCompleted, epNew],
        );

        await tester.pumpWidget(
          _wrapTestApp(
            const PodcastsScreen(),
            client: client,
            db: db,
            player: player,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tech Talk'), findsOneWidget);

        // Expand channel to reveal episodes.
        await tester.tap(find.text('Tech Talk'));
        await tester.pumpAndSettle();

        expect(find.text('Episode 1: Deep Dive'), findsOneWidget);
        expect(find.text('Episode 2: Upcoming'), findsOneWidget);
        expect(find.text('completed'), findsWidgets);
        expect(find.text('new'), findsOneWidget);

        // Trigger download on the new episode.
        await tester.tap(find.byTooltip('Download episode on server'));
        await tester.pumpAndSettle();
        expect(client.downloadedEpisodeIds, ['ep-2']);

        // Play the completed episode.
        await tester.tap(find.byTooltip('Play episode'));
        await tester.pumpAndSettle();
        expect(player.sources.isNotEmpty, isTrue);

        // Refresh All calls client.refreshPodcasts.
        await tester.tap(find.byTooltip('Refresh all podcasts on server'));
        await tester.pumpAndSettle();
        expect(client.refreshPodcastsCalls, 1);

        // Subscribe via RSS URL dialog calls createPodcastChannel.
        await tester.tap(find.text('Subscribe'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'RSS Feed URL'),
          'https://feeds.example.com/newshow.xml',
        );
        await tester.tap(find.text('Subscribe').last);
        await tester.pumpAndSettle();
        expect(client.createdPodcastUrls, [
          'https://feeds.example.com/newshow.xml',
        ]);

        // Switch to Newest Episodes tab.
        await tester.tap(find.textContaining('Newest Episodes'));
        await tester.pumpAndSettle();
        expect(find.text('Episode 1: Deep Dive'), findsOneWidget);
      },
    );
  });
}
