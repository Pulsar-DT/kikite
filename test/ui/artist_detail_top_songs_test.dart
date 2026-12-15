import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/detail/detail_screens.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

Track _makeTrack(int i, {String albumId = 'al-1'}) => Track(
  id: 'tr-$i',
  title: 'Song $i',
  artist: 'Test Artist',
  artistId: 'ar-1',
  album: 'Album $albumId',
  albumId: albumId,
  duration: 180,
);

void main() {
  const srv = ServerConfig(
    id: 'srv-1',
    name: 'Onzoku',
    baseUrl: 'http://127.0.0.1:4500',
    authMode: AuthMode.apiKey,
    credential: 'test-key',
    isActive: true,
  );

  testWidgets(
    'ArtistDetailScreen shows 10 top songs initially, expands/collapses all, and Play/Shuffle queue all tracks',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final allTracks = List<Track>.generate(15, (i) => _makeTrack(i + 1));
      var albumDetailCalls = 0;

      final bundle = ArtistDetailBundle(
        artist: const Artist(
          id: 'ar-1',
          name: 'Test Artist',
          albumCount: 1,
          albums: [
            Album(
              id: 'al-1',
              name: 'Album 1',
              artist: 'Test Artist',
              songCount: 15,
            ),
          ],
        ),
        info: const ArtistInfo(),
        topSongs: allTracks,
      );

      late ProviderContainer container;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const Scaffold(
              body: ArtistDetailScreen(artistId: 'ar-1'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(srv),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
            artistDetailProvider('ar-1').overrideWith((ref) async => bundle),
            albumDetailProvider('al-1').overrideWith((ref) async {
              albumDetailCalls++;
              return AlbumDetailBundle(
                album: Album(
                  id: 'al-1',
                  name: 'Album 1',
                  artist: 'Test Artist',
                  songCount: 15,
                  songs: allTracks,
                ),
                info: const AlbumInfo(),
              );
            }),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp.router(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                routerConfig: router,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially only the first 10 top songs are rendered.
      expect(find.text('Song 1'), findsOneWidget);
      expect(find.text('Song 10'), findsOneWidget);
      expect(find.text('Song 11'), findsNothing);
      expect(find.text('Song 15'), findsNothing);

      final toggleFinder = find.byKey(const ValueKey('artist-top-songs-toggle'));
      await tester.scrollUntilVisible(
        toggleFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(toggleFinder, findsOneWidget);
      expect(find.text('Show all (15)'), findsOneWidget);

      // Tap "Show all (15)" -> reveals tracks 11..15 and switches to "Show less".
      await tester.ensureVisible(toggleFinder);
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      expect(find.text('Song 11'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Song 15'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Song 15'), findsOneWidget);
      await tester.scrollUntilVisible(
        toggleFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Show less'), findsOneWidget);

      // Tap "Show less" -> collapses back to 10.
      await tester.ensureVisible(toggleFinder);
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      expect(find.text('Song 11'), findsNothing);
      expect(find.text('Song 15'), findsNothing);
      expect(find.text('Show all (15)'), findsOneWidget);

      // Scroll back to top and tap Play -> queues all 15 tracks with 0 extra album fetches.
      await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Play'));
      await tester.pump(const Duration(milliseconds: 100));

      final playQueue = container.read(playbackProvider).queue;
      expect(playQueue.items.length, 15);
      expect(playQueue.items.first.track.id, 'tr-1');
      expect(playQueue.items.last.track.id, 'tr-15');
      expect(albumDetailCalls, 0);

      // Tap Shuffle -> queues all 15 tracks with shuffle enabled.
      await tester.tap(find.byTooltip('Shuffle'));
      await tester.pump(const Duration(milliseconds: 100));

      final shuffleState = container.read(playbackProvider);
      expect(shuffleState.queue.items.length, 15);
      expect(shuffleState.queue.shuffled, isTrue);
      expect(albumDetailCalls, 0);
    },
  );

  testWidgets(
    'ArtistDetailScreen Play/Shuffle backfills all album tracks when topSongs is server-capped',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final album1Tracks = List<Track>.generate(
        6,
        (i) => _makeTrack(i + 1, albumId: 'al-1'),
      );
      final album2Tracks = List<Track>.generate(
        6,
        (i) => _makeTrack(i + 7, albumId: 'al-2'),
      );
      // Simulate a third-party server that only returned 3 top songs.
      final cappedTopSongs = [album1Tracks[1], album2Tracks[0], album1Tracks[0]];

      final bundle = ArtistDetailBundle(
        artist: const Artist(
          id: 'ar-2',
          name: 'Capped Artist',
          albumCount: 2,
          albums: [
            Album(
              id: 'al-1',
              name: 'Album 1',
              artist: 'Capped Artist',
              songCount: 6,
            ),
            Album(
              id: 'al-2',
              name: 'Album 2',
              artist: 'Capped Artist',
              songCount: 6,
            ),
          ],
        ),
        info: const ArtistInfo(),
        topSongs: cappedTopSongs,
      );

      late ProviderContainer container;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const Scaffold(
              body: ArtistDetailScreen(artistId: 'ar-2'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            activeServerProvider.overrideWithValue(srv),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
            artistDetailProvider('ar-2').overrideWith((ref) async => bundle),
            albumDetailProvider('al-1').overrideWith(
              (ref) async => AlbumDetailBundle(
                album: Album(
                  id: 'al-1',
                  name: 'Album 1',
                  artist: 'Capped Artist',
                  songCount: 6,
                  songs: album1Tracks,
                ),
                info: const AlbumInfo(),
              ),
            ),
            albumDetailProvider('al-2').overrideWith(
              (ref) async => AlbumDetailBundle(
                album: Album(
                  id: 'al-2',
                  name: 'Album 2',
                  artist: 'Capped Artist',
                  songCount: 6,
                  songs: album2Tracks,
                ),
                info: const AlbumInfo(),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp.router(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                routerConfig: router,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only 3 top songs -> no "Show all" toggle needed.
      expect(
        find.byKey(const ValueKey('artist-top-songs-toggle')),
        findsNothing,
      );

      // Play merges topSongs first, then remaining album tracks deduplicated (12 total).
      await tester.tap(find.text('Play'));
      await tester.pump(const Duration(milliseconds: 100));

      final playTracks = container
          .read(playbackProvider)
          .queue
          .items
          .map((e) => e.track)
          .toList();
      expect(playTracks.length, 12);
      expect(playTracks.map((t) => t.id).toSet().length, 12);
      expect(playTracks.take(3).map((t) => t.id).toList(), [
        'tr-2',
        'tr-7',
        'tr-1',
      ]);

      // Shuffle also queues all 12 tracks.
      await tester.tap(find.byTooltip('Shuffle'));
      await tester.pump(const Duration(milliseconds: 100));

      final shuffleState = container.read(playbackProvider);
      expect(shuffleState.queue.items.length, 12);
      expect(shuffleState.queue.shuffled, isTrue);
    },
  );

  test('artistDetailProvider requests getTopSongs with high count', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    String? requestedCount;
    final mockClient = SubsonicClient(
      srv,
      httpClient: MockClient((req) async {
        if (req.url.path.contains('getArtistInfo2')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'artistInfo2': <String, dynamic>{},
              },
            }),
            200,
          );
        }
        if (req.url.path.contains('getArtist')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'artist': {
                  'id': 'ar-9',
                  'name': 'Big Artist',
                  'albumCount': 1,
                  'album': [],
                },
              },
            }),
            200,
          );
        }
        if (req.url.path.contains('getTopSongs')) {
          requestedCount = req.url.queryParameters['count'];
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'topSongs': {'song': []},
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }),
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        activeServerProvider.overrideWithValue(srv),
        subsonicClientProvider.overrideWithValue(mockClient),
      ],
    );
    addTearDown(container.dispose);

    await container.read(artistDetailProvider('ar-9').future);
    expect(int.tryParse(requestedCount ?? ''), greaterThanOrEqualTo(500));
  });
}
