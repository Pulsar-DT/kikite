import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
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
import 'package:kikite/features/search/command_palette.dart';
import 'package:kikite/features/search/search_screen.dart';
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

const _testTrack = Track(
  id: 'tr-1',
  title: 'Midnight Echo',
  artist: 'Neon Pulse',
  artistId: 'ar-1',
  album: 'Night Drive',
  albumId: 'al-1',
  duration: 215,
);

const _testAlbum = Album(
  id: 'al-1',
  name: 'Night Drive',
  artist: 'Neon Pulse',
  artistId: 'ar-1',
  songCount: 8,
  songs: [_testTrack],
);

const _testArtist = Artist(
  id: 'ar-1',
  name: 'Neon Pulse',
  albumCount: 3,
);

class _FakeSearchClient extends SubsonicClient {
  _FakeSearchClient()
    : super(
        _testServer,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 10,
    int albumCount = 15,
    int songCount = 30,
    String? musicFolderId,
  }) async => const SearchResult(
    artists: [_testArtist],
    albums: [_testAlbum],
    songs: [_testTrack],
  );

  @override
  Future<List<Track>> getSimilarSongs2(String id, {int count = 30}) async =>
      const [_testTrack];
}

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

void main() {
  testWidgets(
    'CommandPaletteDialog supports right-click QAM and inline queue/radio buttons on search results',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fakeClient = _FakeSearchClient();
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);
      var closedCount = 0;

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            subsonicClientProvider.overrideWithValue(fakeClient),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
          child: MaterialApp(
            theme: buildAppTheme(
              AppThemeMode.values.first,
              AppAccent.values.first,
            ),
            home: Scaffold(
              body: CommandPaletteDialog(onClose: () => closedCount++),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Type a query >= 2 chars and wait for debounce + fake search3.
      await tester.enterText(find.byType(TextField), 'night');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Midnight Echo'), findsOneWidget);
      expect(find.text('Night Drive'), findsOneWidget);
      expect(find.text('Neon Pulse'), findsWidgets);

      // Verify inline quick-action buttons are present on search results.
      expect(find.byTooltip('Play next'), findsNWidgets(2)); // Track + Album
      expect(find.byTooltip('Add to queue'), findsNWidgets(2)); // Track + Album
      expect(find.byTooltip('Start radio'), findsNWidgets(2)); // Track + Album
      expect(find.byTooltip('Start artist radio'), findsOneWidget);

      // Click inline Add to queue on the Track result (dialog stays open).
      await tester.tap(find.byTooltip('Add to queue').first);
      await tester.pump(const Duration(milliseconds: 50));
      expect(closedCount, 0);
      // Let the 700ms check flash timer finish.
      await tester.pump(const Duration(milliseconds: 800));

      // Right-click the Track result to open the Track QAM.
      await tester.tap(
        find.text('Midnight Echo'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Play next'), findsOneWidget);
      expect(find.text('Add to queue'), findsOneWidget);
      expect(find.text('Start radio'), findsOneWidget);

      // Dismiss the Track QAM.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Right-click the Album result to open the Album QAM.
      await tester.tap(
        find.text('Night Drive'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Go to album'), findsOneWidget);
      expect(find.text('Play next'), findsOneWidget);

      // Dismiss the Album QAM.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Click inline Start radio on the Track result (closes palette).
      await tester.tap(find.byTooltip('Start radio').first);
      await tester.pumpAndSettle();
      expect(closedCount, 1);
    },
  );

  testWidgets('SearchScreen supports right-click QAM on Artist results', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final fakeClient = _FakeSearchClient();
    final fakePlayer = FakePlayerService();
    addTearDown(fakePlayer.dispose);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          subsonicClientProvider.overrideWithValue(fakeClient),
          playerServiceProvider.overrideWithValue(fakePlayer),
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

    expect(find.text('Artists'), findsOneWidget);
    // Right-click the artist card under Artists section.
    final artistTile = find
        .descendant(
          of: find.byType(InkWell),
          matching: find.text('Neon Pulse'),
        )
        .first;
    await tester.tap(artistTile, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    expect(find.text('Play top songs'), findsOneWidget);
    expect(find.text('Add top songs to queue'), findsOneWidget);
    expect(find.text('Start artist radio'), findsOneWidget);
  });
}
