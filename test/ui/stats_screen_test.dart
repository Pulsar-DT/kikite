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
import 'package:kikite/features/stats/stats_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _onzokuServer = ServerConfig(
  id: 'srv-stats',
  name: 'Onzoku',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  serverType: 'onzoku',
  onzokuVersion: '1.0.0',
);

class _FakeStatsClient extends SubsonicClient {
  _FakeStatsClient()
    : super(
        _onzokuServer,
        httpClient: MockClient(
          (_) async => http.Response(
            '{"subsonic-response":{"status":"ok","version":"1.16.1","playlists":{"playlist":[]}}}',
            200,
          ),
        ),
      );

  final List<String> requestedRanges = [];
  String? createdPlaylistName;
  List<String>? createdPlaylistSongIds;

  static ListeningStats _statsForRange(String range) {
    final multiplier = switch (range) {
      '7d' => 1,
      '30d' => 2,
      '90d' => 3,
      '1y' => 4,
      'all' => 5,
      _ => 2,
    };
    return ListeningStats(
      range: range,
      totalPlays: 21 * multiplier,
      totalDurationSec: 4500 * multiplier, // 2.5h for 30d
      uniqueArtists: 4 * multiplier,
      uniqueAlbums: 6 * multiplier,
      topArtists: [
        StatsArtist(
          id: 'ar-1',
          name: 'Nujabes',
          playCount: 15 * multiplier,
          durationSec: 3600,
        ),
        StatsArtist(
          id: 'ar-2',
          name: 'Uyama Hiroto',
          playCount: 10 * multiplier,
          durationSec: 1800,
        ),
      ],
      topAlbums: [
        StatsAlbum(
          id: 'al-1',
          name: 'Modal Soul',
          artist: 'Nujabes',
          playCount: 14 * multiplier,
        ),
        StatsAlbum(
          id: 'al-2',
          name: 'A Son of the Sun',
          artist: 'Uyama Hiroto',
          playCount: 9 * multiplier,
        ),
      ],
      topTracks: [
        StatsTrack(
          id: 'tr-1',
          title: 'Feather',
          artist: 'Nujabes',
          album: 'Modal Soul',
          durationSec: 175,
          playCount: 12 * multiplier,
        ),
        StatsTrack(
          id: 'tr-2',
          title: 'Luv(sic.) Pt. 3',
          artist: 'Nujabes',
          album: 'Modal Soul',
          durationSec: 336,
          playCount: 9 * multiplier,
        ),
        StatsTrack(
          id: 'tr-3',
          title: '81summer',
          artist: 'Uyama Hiroto',
          album: 'A Son of the Sun',
          durationSec: 254,
          playCount: 7 * multiplier,
        ),
      ],
      topGenres: const [
        StatsGenre(genre: 'Jazz Hop', playCount: 30),
      ],
    );
  }

  @override
  Future<ListeningStats> getStats({
    String range = '30d',
    int limit = 10,
  }) async {
    requestedRanges.add(range);
    return _statsForRange(range);
  }

  @override
  Future<Playlist?> createPlaylist({
    required String name,
    List<String> songIds = const [],
  }) async {
    createdPlaylistName = name;
    createdPlaylistSongIds = songIds;
    return Playlist(
      id: 'pl-new',
      name: name,
      songCount: songIds.length,
    );
  }
}

Future<Widget> _buildStatsHarness({
  required AppDatabase db,
  required FakePlayerService fakePlayer,
  required _FakeStatsClient fakeClient,
}) async {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      playerServiceProvider.overrideWithValue(fakePlayer),
      subsonicClientProvider.overrideWithValue(fakeClient),
      activeServerProvider.overrideWithValue(_onzokuServer),
      enableDesktopIntegrationsProvider.overrideWithValue(false),
    ],
    child: MaterialApp(
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
      home: const Scaffold(body: StatsScreen()),
    ),
  );
}

void main() {
  group('StatsScreen', () {
    testWidgets(
      'renders KPI cards, Top Artists/Albums/Tracks, and switches ranges 7D/30D/90D/1Y/All',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeStatsClient();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          await _buildStatsHarness(
            db: db,
            fakePlayer: fakePlayer,
            fakeClient: fakeClient,
          ),
        );
        await tester.pumpAndSettle();

        // Default range is 30D (multiplier = 2)
        expect(fakeClient.requestedRanges, ['30d']);
        expect(find.text('Listening Stats'), findsOneWidget);
        expect(find.text('Last 30 days'), findsOneWidget);
        expect(find.text('Hours Listened'), findsOneWidget);
        expect(find.text('2.5h'), findsOneWidget);
        expect(find.text('Total Plays'), findsOneWidget);
        expect(find.text('42'), findsOneWidget);
        expect(find.text('Unique Artists'), findsOneWidget);
        expect(find.text('8'), findsOneWidget);
        expect(find.text('Unique Albums'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);

        expect(find.text('Top Artists'), findsOneWidget);
        expect(find.text('Nujabes'), findsWidgets);
        expect(find.text('Uyama Hiroto'), findsWidgets);
        expect(find.text('Top Albums'), findsOneWidget);
        expect(find.text('Modal Soul'), findsWidgets);
        expect(find.text('Top Tracks'), findsOneWidget);
        expect(find.text('Feather'), findsOneWidget);
        expect(find.text('Luv(sic.) Pt. 3'), findsOneWidget);
        expect(find.text('81summer'), findsOneWidget);

        // Switch through remaining ranges: 7D, 90D, 1Y, All.
        await tester.tap(find.text('7D'));
        await tester.pumpAndSettle();
        expect(find.text('Last 7 days'), findsOneWidget);
        expect(find.text('21'), findsOneWidget);

        await tester.tap(find.text('90D'));
        await tester.pumpAndSettle();
        expect(find.text('Last 90 days'), findsOneWidget);
        expect(find.text('63'), findsOneWidget);

        await tester.tap(find.text('1Y'));
        await tester.pumpAndSettle();
        expect(find.text('Last year'), findsOneWidget);
        expect(find.text('84'), findsOneWidget);

        await tester.tap(find.text('All'));
        await tester.pumpAndSettle();
        expect(find.text('All time'), findsOneWidget);
        expect(find.text('105'), findsOneWidget);

        expect(fakeClient.requestedRanges, ['30d', '7d', '90d', '1y', 'all']);
      },
    );

    testWidgets(
      'tapping a Top Track queues the full top tracks list starting at that track',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeStatsClient();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          await _buildStatsHarness(
            db: db,
            fakePlayer: fakePlayer,
            fakeClient: fakeClient,
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Luv(sic.) Pt. 3'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Luv(sic.) Pt. 3'));
        await tester.pumpAndSettle();

        expect(
          fakePlayer.sources.map((s) => s.track.id).toList(),
          ['tr-1', 'tr-2', 'tr-3'],
        );
        expect(fakePlayer.currentIndex, 1);
      },
    );

    testWidgets(
      'Save Top Tracks as Playlist opens create dialog and creates playlist with all top track IDs',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeStatsClient();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          await _buildStatsHarness(
            db: db,
            fakePlayer: fakePlayer,
            fakeClient: fakeClient,
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Save Top Tracks as Playlist'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Save Top Tracks as Playlist'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, 'My 30D Recap');
        await tester.tap(find.text('Create'));
        await tester.pumpAndSettle();

        expect(fakeClient.createdPlaylistName, 'My 30D Recap');
        expect(fakeClient.createdPlaylistSongIds, ['tr-1', 'tr-2', 'tr-3']);
      },
    );
  });
}
