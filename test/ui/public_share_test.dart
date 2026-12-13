import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/router.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/shares/public_share_screen.dart';
import 'package:kikite/features/shares/shares_sheet.dart';
import 'package:kikite/features/upload/upload_sheet.dart';
import 'package:kikite/main.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('ShareKind inference & public URL helpers', () {
    test('inferShareKind distinguishes track, album, playlist & kindHint', () {
      const singleTrack = ShareInfo(
        id: 's1',
        description: 'Midnight',
        entries: [
          Track(
            id: 't1',
            title: 'Midnight',
            artist: 'Artist A',
            album: 'Night Album',
            albumId: 'al-1',
          ),
        ],
      );
      expect(inferShareKind(singleTrack), ShareKind.track);
      expect(inferShareKind(singleTrack, kindHint: 'album'), ShareKind.album);
      expect(
        inferShareKind(singleTrack, kindHint: 'playlist'),
        ShareKind.playlist,
      );

      const albumShare = ShareInfo(
        id: 's2',
        description: 'Night Album',
        entries: [
          Track(
            id: 't1',
            title: 'Track 1',
            artist: 'Artist A',
            album: 'Night Album',
            albumId: 'al-1',
          ),
          Track(
            id: 't2',
            title: 'Track 2',
            artist: 'Artist A',
            album: 'Night Album',
            albumId: 'al-1',
          ),
        ],
      );
      expect(inferShareKind(albumShare), ShareKind.album);

      const namedPlaylistSameAlbum = ShareInfo(
        id: 's3',
        description: 'Late Night Vibes',
        entries: [
          Track(
            id: 't1',
            title: 'Track 1',
            artist: 'Artist A',
            album: 'Night Album',
            albumId: 'al-1',
          ),
          Track(
            id: 't2',
            title: 'Track 2',
            artist: 'Artist A',
            album: 'Night Album',
            albumId: 'al-1',
          ),
        ],
      );
      expect(inferShareKind(namedPlaylistSameAlbum), ShareKind.playlist);

      const mixedPlaylist = ShareInfo(
        id: 's4',
        description: 'For you',
        entries: [
          Track(id: 't1', title: 'One', album: 'Alb 1', albumId: 'al-1'),
          Track(id: 't2', title: 'Two', album: 'Alb 2', albumId: 'al-2'),
        ],
      );
      expect(inferShareKind(mixedPlaylist), ShareKind.playlist);
    });

    test('buildCoverArtUri resolves absolute public URLs without server', () {
      final uri = buildCoverArtUri(
        null,
        'https://music.example.com/rest/publicCover.view?share=s1&id=al-1',
        size: 256,
      );
      expect(uri, isNotNull);
      expect(uri!.path, '/rest/publicCover.view');
      expect(uri.queryParameters['share'], 's1');
      expect(uri.queryParameters['size'], '256');
    });

    test('buildPublicShareCoverUri & buildPublicShareStreamUri include pass', () {
      final cover = buildPublicShareCoverUri(
        'https://music.example.com',
        's-abc',
        'mf-9',
        password: 'pw',
        size: 512,
      );
      expect(cover.toString(), contains('/rest/publicCover.view'));
      expect(cover!.queryParameters['share'], 's-abc');
      expect(cover.queryParameters['id'], 'mf-9');
      expect(cover.queryParameters['pass'], 'pw');
      expect(cover.queryParameters['size'], '512');

      final stream = buildPublicShareStreamUri(
        'https://music.example.com',
        's-abc',
        't-9',
        password: 'pw',
      );
      expect(stream!.path, '/rest/shareStream.view');
      expect(stream.queryParameters['shareId'], 's-abc');
      expect(stream.queryParameters['id'], 't-9');
      expect(stream.queryParameters['pass'], 'pw');
    });

    test('initialLocationForUri resolves /share/<id> on web only', () {
      expect(
        initialLocationForUri(
          Uri.parse('https://music.example.com/share/abc?kind=album'),
          isWeb: true,
        ),
        '/share/abc?kind=album',
      );
      expect(
        initialLocationForUri(
          Uri.parse('https://music.example.com/share/abc?kind=album'),
          isWeb: false,
        ),
        '/',
      );
      expect(
        initialLocationForUri(
          Uri.parse('https://music.example.com/'),
          isWeb: true,
        ),
        '/',
      );
    });

    test('SubsonicClient.fetchPublicShare & fetchPublicShareLyrics work unauthenticated', () async {
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/rest/getShare.view')) {
          expect(req.url.queryParameters['shareId'], 'sh-1');
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'share': {
                  'id': 'sh-1',
                  'description': 'Friday Mix',
                  'username': 'alice',
                  'entry': [
                    {
                      'id': 't-1',
                      'title': 'Song One',
                      'artist': 'Artist One',
                      'album': 'Alb One',
                      'albumId': 'al-1',
                      'coverArt': 'al-1',
                      'duration': 185,
                    },
                  ],
                },
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/shareLyrics.view')) {
          expect(req.url.queryParameters['shareId'], 'sh-1');
          expect(req.url.queryParameters['id'], 't-1');
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'lyricsList': {
                  'structuredLyrics': [
                    {
                      'lang': 'en',
                      'synced': true,
                      'line': [
                        {'start': 0, 'value': 'Shared lyric line'},
                      ],
                    },
                  ],
                },
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final sh = await SubsonicClient.fetchPublicShare(
        'https://music.example.com',
        'sh-1',
        httpClient: mock,
      );
      expect(sh.entries, hasLength(1));
      expect(
        sh.entries.first.coverArt,
        contains('/rest/publicCover.view?share=sh-1&id=al-1'),
      );

      final lyrics = await SubsonicClient.fetchPublicShareLyrics(
        'https://music.example.com',
        'sh-1',
        't-1',
        httpClient: mock,
      );
      expect(lyrics, hasLength(1));
      expect(lyrics.first.lines.first.value, 'Shared lyric line');
    });
  });

  group('PublicShareScreen UI & Guest lockout', () {
    ThemeData testTheme() => ThemeData.dark(useMaterial3: true).copyWith(
      extensions: [AppColors.from(AppThemeMode.dark, AppAccent.values.first)],
    );

    Widget wrapShare({
      required AppDatabase db,
      required FakePlayerService fake,
      required String shareId,
      String? kindHint,
      required PublicShareLoader loader,
    }) {
      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
        ],
        child: MaterialApp(
          theme: testTheme(),
          home: Scaffold(
            body: PublicShareScreen(
              shareId: shareId,
              kindHint: kindHint,
              serverUrl: 'https://music.example.com',
              shareLoader: loader,
            ),
          ),
        ),
      );
    }

    testWidgets('Playlist view renders tracks and starts guest playback', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        wrapShare(
          db: db,
          fake: fake,
          shareId: 'sh-pl',
          kindHint: 'playlist',
          loader: (_, _, {password}) async => const ShareInfo(
            id: 'sh-pl',
            description: 'For you',
            username: 'admin',
            entries: [
              Track(
                id: 'tr-1',
                title: 'CENTERSTAGE',
                artist: 'Don Toliver',
                album: 'NITROUS',
                duration: 135,
              ),
              Track(
                id: 'tr-2',
                title: 'Gone Girl',
                artist: 'SZA',
                album: 'SOS Deluxe: LANA',
                duration: 244,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('For you'), findsOneWidget);
      expect(find.text('CENTERSTAGE'), findsOneWidget);
      expect(find.text('Gone Girl'), findsOneWidget);
      expect(find.textContaining('Shared by admin'), findsOneWidget);

      await tester.tap(find.text('Play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(fake.sources, hasLength(2));
      expect(
        fake.sources.first.uri,
        'https://music.example.com/rest/shareStream.view?shareId=sh-pl&id=tr-1',
      );
    });

    testWidgets('Album view renders disc tracks and artist subtitle', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        wrapShare(
          db: db,
          fake: fake,
          shareId: 'sh-al',
          kindHint: 'album',
          loader: (_, _, {password}) async => const ShareInfo(
            id: 'sh-al',
            description: 'Dramachine',
            username: 'admin',
            entries: [
              Track(
                id: 'tr-1',
                title: 'Hari Ng Sablay',
                artist: 'Sugarfree',
                album: 'Dramachine',
                albumId: 'al-1',
                track: 1,
                year: 2004,
                duration: 294,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dramachine'), findsOneWidget);
      expect(find.text('Sugarfree'), findsNWidgets(2));
      expect(find.text('Hari Ng Sablay'), findsOneWidget);
    });

    testWidgets('Track view plays & opens full player surface', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: testTheme(),
            home: Scaffold(
              body: PublicShareScreen(
                shareId: 'sh-tr',
                kindHint: 'track',
                serverUrl: 'https://music.example.com',
                shareLoader: (_, _, {password}) async => const ShareInfo(
                  id: 'sh-tr',
                  description: 'Ever Seen',
                  username: 'admin',
                  entries: [
                    Track(
                      id: 'tr-99',
                      title: 'Ever Seen',
                      artist: 'beabadoobee',
                      album: 'This Is How Tomorrow Moves',
                      duration: 203,
                      suffix: 'flac',
                      bitRate: 950,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ever Seen'), findsOneWidget);
      expect(find.text('Full player'), findsOneWidget);

      await tester.tap(find.text('Full player'));
      await tester.pumpAndSettle();

      expect(
        container.read(playerSurfaceProvider),
        PlayerSurfaceMode.expanded,
      );
      expect(fake.sources, hasLength(1));
      expect(
        fake.sources.first.uri,
        'https://music.example.com/rest/shareStream.view?shareId=sh-tr&id=tr-99',
      );
    });

    testWidgets('Protected share prompts for password and unlocks on submit', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      await tester.pumpWidget(
        wrapShare(
          db: db,
          fake: fake,
          shareId: 'sh-pw',
          kindHint: 'track',
          loader: (_, _, {password}) async {
            if (password != 'secret') {
              throw const SubsonicException(
                code: 10,
                message: 'Required parameter missing',
              );
            }
            return const ShareInfo(
              id: 'sh-pw',
              description: 'Secret Track',
              username: 'admin',
              entries: [
                Track(
                  id: 'tr-pw',
                  title: 'Secret Track',
                  artist: 'Hidden Artist',
                  duration: 180,
                ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(LucideIcons.lock), findsOneWidget);
      expect(find.text('Protected Share'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(find.text('Secret Track'), findsOneWidget);
    });

    testWidgets('Open in Kikite banner emits kikite://share deep link', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      String? launchedUri;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: Scaffold(
              body: PublicShareScreen(
                shareId: 'sh-open',
                kindHint: 'playlist',
                serverUrl: 'https://music.example.com',
                showOpenInAppPrompt: true,
                onOpenInApp: (uri) => launchedUri = uri,
                shareLoader: (_, _, {password}) async => const ShareInfo(
                  id: 'sh-open',
                  description: 'Open Mix',
                  username: 'admin',
                  entries: [
                    Track(
                      id: 't-1',
                      title: 'One',
                      artist: 'Artist',
                      duration: 180,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Open in Kikite'), findsOneWidget);
      await tester.tap(find.text('Open app'));
      await tester.pumpAndSettle();

      expect(launchedUri, isNotNull);
      final parsed = Uri.parse(launchedUri!);
      expect(parsed.scheme, 'kikite');
      expect(parsed.host, 'share');
      expect(parsed.pathSegments, ['sh-open']);
      expect(parsed.queryParameters['server'], 'https://music.example.com');
      expect(parsed.queryParameters['kind'], 'playlist');
    });

    testWidgets('Logged-out router allows /share/:id and locks Home to /onboarding', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      final router = container.read(routerProvider);
      router.go('/share/sh-guest');
      await tester.pumpAndSettle();

      expect(router.routeInformationProvider.value.uri.path, '/share/sh-guest');
      expect(find.text('Sign in'), findsWidgets);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();

      expect(router.routeInformationProvider.value.uri.path, '/onboarding');
    });

    testWidgets(
      'Cross-server share streams from share host even when logged into a different server',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.upsertServer(
          const ServerConfig(
            id: 'srv-a',
            name: 'Server A',
            baseUrl: 'https://server-a.example.com',
            authMode: AuthMode.apiKey,
            credential: 'key-a',
            isActive: true,
          ),
        );
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fake),
            ],
            child: MaterialApp(
              theme: testTheme(),
              home: Scaffold(
                body: PublicShareScreen(
                  shareId: 'sh-b',
                  kindHint: 'track',
                  serverUrl: 'https://server-b.example.com',
                  shareLoader: (_, _, {password}) async => const ShareInfo(
                    id: 'sh-b',
                    description: 'Remote B Track',
                    username: 'bob',
                    entries: [
                      Track(
                        id: 'tr-b1',
                        title: 'Remote B Track',
                        artist: 'Bob Artist',
                        duration: 210,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Play'));
        await tester.pumpAndSettle();

        expect(fake.sources, hasLength(1));
        expect(
          fake.sources.first.uri,
          'https://server-b.example.com/rest/shareStream.view?shareId=sh-b&id=tr-b1',
        );
      },
    );

    test('buildShareUploadFilename resolves extension & sanitizes title', () {
      expect(
        buildShareUploadFilename(
          const Track(id: '1', title: 'Bad/Name:Here', track: 3, suffix: 'flac'),
          const {},
        ),
        '03 - Bad_Name_Here.flac',
      );
      expect(
        buildShareUploadFilename(
          const Track(id: '2', title: 'Streamed'),
          const {'content-disposition': 'attachment; filename="song.opus"'},
        ),
        'Streamed.opus',
      );
      expect(
        buildShareUploadFilename(
          const Track(id: '3', title: 'Fallback'),
          const {'content-type': 'audio/mp4'},
        ),
        'Fallback.m4a',
      );
    });

    testWidgets(
      'Cross-server share shows Upload to [server] and transfers tracks + playlist',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        const srvA = ServerConfig(
          id: 'srv-a',
          name: 'Home Onzoku',
          baseUrl: 'https://home.example.com',
          authMode: AuthMode.apiKey,
          credential: 'key-a',
          isActive: true,
        );
        await db.upsertServer(srvA);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        var uploadedCount = 0;
        String? createdPlaylistName;
        var createdPlaylistSongs = <String>[];

        final mockShareHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/shareStream.view')) {
            return http.Response.bytes([1, 2, 3, 4], 200);
          }
          return http.Response('not found', 404);
        });

        final mockTargetHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/upload.view')) {
            uploadedCount++;
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'upload': {
                    'upload': [
                      {
                        'id': 'new-tr-$uploadedCount',
                        'title': 'Transferred $uploadedCount',
                        'suffix': 'flac',
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/createPlaylist.view')) {
            createdPlaylistName = req.url.queryParameters['name'];
            createdPlaylistSongs = req.url.queryParametersAll['songId'] ?? [];
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'playlist': {'id': 'pl-new', 'name': createdPlaylistName ?? ''},
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fake),
              subsonicClientProvider.overrideWithValue(
                SubsonicClient(srvA, httpClient: mockTargetHttp),
              ),
              uploadSupportedProvider.overrideWith((_) async => true),
              musicFoldersProvider.overrideWith(
                (_) async => const [MusicFolder(id: 'f1', name: 'Uploads')],
              ),
            ],
            child: MaterialApp(
              theme: testTheme(),
              home: Scaffold(
                body: PublicShareScreen(
                  shareId: 'sh-pl-b',
                  kindHint: 'playlist',
                  serverUrl: 'https://remote.example.com',
                  shareHttpClient: mockShareHttp,
                  shareLoader: (_, _, {password}) async => const ShareInfo(
                    id: 'sh-pl-b',
                    description: 'Remote Vibes',
                    username: 'bob',
                    entries: [
                      Track(
                        id: 'rb-1',
                        title: 'Track One',
                        artist: 'Bob',
                        suffix: 'flac',
                        duration: 180,
                      ),
                      Track(
                        id: 'rb-2',
                        title: 'Track Two',
                        artist: 'Bob',
                        suffix: 'flac',
                        duration: 200,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Upload to Home Onzoku'), findsOneWidget);
        await tester.tap(find.text('Upload to Home Onzoku'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Start upload'));
        await tester.pumpAndSettle();

        expect(uploadedCount, 2);
        expect(createdPlaylistName, 'Remote Vibes');
        expect(createdPlaylistSongs, ['new-tr-1', 'new-tr-2']);
        expect(find.textContaining('Saved playlist "Remote Vibes"'), findsOneWidget);
      },
    );

    testWidgets('Same-server share hides Upload button', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.upsertServer(
        const ServerConfig(
          id: 'srv-a',
          name: 'Home Onzoku',
          baseUrl: 'https://home.example.com',
          authMode: AuthMode.apiKey,
          credential: 'key-a',
          isActive: true,
        ),
      );
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            uploadSupportedProvider.overrideWith((_) async => true),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: Scaffold(
              body: PublicShareScreen(
                shareId: 'sh-same',
                kindHint: 'track',
                serverUrl: 'https://home.example.com/',
                shareLoader: (_, _, {password}) async => const ShareInfo(
                  id: 'sh-same',
                  description: 'Local Track',
                  username: 'alice',
                  entries: [
                    Track(
                      id: 'l-1',
                      title: 'Local Track',
                      artist: 'Alice',
                      duration: 150,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Upload to Home Onzoku'), findsNothing);
    });

    test('resolvePublicShareUrl rewrites loopback server URL to reachable server', () {
      const lanServer = ServerConfig(
        id: 's-lan',
        name: 'LAN',
        baseUrl: 'http://10.0.0.5:4500',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );
      expect(
        resolvePublicShareUrl(
          'http://127.0.0.1:4500/share/abc123',
          lanServer,
          kind: ShareKind.playlist,
        ),
        'http://10.0.0.5:4500/share/abc123?kind=playlist',
      );

      const tlsServer = ServerConfig(
        id: 's-tls',
        name: 'TLS',
        baseUrl: 'https://music.example.com/onzoku',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );
      expect(
        resolvePublicShareUrl(
          'http://127.0.0.1:4500/share/xyz',
          tlsServer,
          kind: ShareKind.track,
        ),
        'https://music.example.com/onzoku/share/xyz?kind=track',
      );
    });

    testWidgets('Router translates raw kikite://share URI pushed on warm resume', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      final router = container.read(routerProvider);
      router.go(
        'kikite://share/be872e96?server=http%3A%2F%2F10.0.0.5%3A4500&kind=track',
      );
      await tester.pumpAndSettle();

      final activeUri = router.routeInformationProvider.value.uri;
      expect(activeUri.path, '/share/be872e96');
      expect(activeUri.queryParameters['kind'], 'track');
      expect(find.text('Page Not Found'), findsNothing);
    });
  });
}
