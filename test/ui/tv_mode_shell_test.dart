import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/shell.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/qr_code_widget.dart';
import 'package:kikite/features/tv/tv_now_playing_screen.dart';
import 'package:kikite/features/tv/tv_pair_screen.dart';
import 'package:kikite/features/tv/tv_shell.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

Future<AppDatabase> _seedServerDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(
    const ServerConfig(
      id: 'srv-1',
      name: 'Onzoku TV',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      credential: 'test-key',
      isActive: true,
    ),
  );
  return db;
}

const _sampleAlbum = Album(
  id: 'alb-1',
  name: 'Night Roads',
  artist: 'Cassette Summer',
  year: 2024,
  songs: [
    Track(
      id: 'tr-1',
      title: 'Static Bloom',
      artist: 'Cassette Summer',
      album: 'Night Roads',
      albumId: 'alb-1',
      year: 2024,
      duration: 191,
      track: 1,
      suffix: 'flac',
      bitRate: 1024,
    ),
    Track(
      id: 'tr-2',
      title: 'Neon Highway',
      artist: 'Midnight Runner',
      album: 'Night Roads',
      albumId: 'alb-1',
      year: 2024,
      duration: 215,
      track: 2,
      suffix: 'flac',
      bitRate: 980,
    ),
  ],
);

Finder _findRailTab(TvTab tab) {
  final byText = find.text(tab.label);
  if (byText.evaluate().isNotEmpty) return byText.first;
  return find.byTooltip(tab.label);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TvShell navigation rail and tab switching', () {
    testWidgets(
      'renders all left rail tabs and switches tabs cleanly',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              homeFeedProvider.overrideWithBuild(
                (_, _) => const HomeFeedData(),
              ),
              libraryOverviewProvider.overrideWithBuild(
                (_, _) => const LibraryOverviewData(albums: [_sampleAlbum]),
              ),
              playerAmbiencePaletteProvider.overrideWith((_) async => null),
              playerCoverImageProvider.overrideWith((_) async => null),
              nextTrackAmbiencePreloaderProvider.overrideWith(
                (_) async => null,
              ),
              trackLyricsProvider.overrideWith((_, _) async => const []),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: TvShell(
                startPair: (_, _) async => {
                  'code': 'A1B2C3',
                  'pollToken': 'tok-rail',
                  'approveUrl': 'http://127.0.0.1:4500/pair/A1B2C3',
                  'expiresIn': 300,
                },
                pollPair: (_, _) async => {'status': 'pending'},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Rail initially renders all 6 tabs (collapsed tooltips until focused).
        for (final tab in TvTab.values) {
          expect(find.byTooltip(tab.label), findsOneWidget);
        }

        // Request focus on the first rail button (Home) to verify the rail
        // expands to show the Kikite TV header and all 6 tab text labels.
        final homeButtonFocus = Focus.of(
          tester.element(
            find.descendant(
              of: find.byTooltip(TvTab.home.label),
              matching: find.byType(AnimatedContainer),
            ).first,
          ),
        );
        homeButtonFocus.requestFocus();
        await tester.pumpAndSettle();

        expect(find.text('Kikite TV'), findsOneWidget);
        expect(find.text('Home'), findsWidgets);
        expect(find.text('Library'), findsOneWidget);
        expect(find.text('Search'), findsOneWidget);
        expect(find.text('Now Playing'), findsOneWidget);
        expect(find.text('Pair TV'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);

        // Switch to Library tab.
        await tester.tap(_findRailTab(TvTab.library));
        await tester.pumpAndSettle();
        expect(find.text('Albums'), findsOneWidget);
        expect(find.text('Artists'), findsOneWidget);
        expect(find.text('Playlists'), findsOneWidget);
        expect(find.text('Favorites'), findsOneWidget);
        expect(find.text('Night Roads'), findsOneWidget);

        // Switch to Search tab.
        await tester.tap(_findRailTab(TvTab.search));
        await tester.pumpAndSettle();
        expect(
          find.text('Search songs, albums, or artists...'),
          findsOneWidget,
        );

        // Switch to Settings tab (autofocus moves to content, collapsing rail).
        await tester.tap(_findRailTab(TvTab.settings));
        await tester.pumpAndSettle();
        expect(find.text('TV Settings'), findsOneWidget);
        expect(find.text('Exit TV Mode'), findsOneWidget);
        expect(find.text('Screensaver Delay'), findsOneWidget);
        expect(find.text('OLED Burn-In Pixel Shift'), findsOneWidget);

        // Switch to Pair TV tab.
        await tester.tap(_findRailTab(TvTab.pairTv));
        await tester.pumpAndSettle();
        expect(find.text('Pair TV with Onzoku'), findsOneWidget);
        expect(find.byType(QrCodeWidget), findsOneWidget);
        expect(find.text('A1B-2C3'), findsOneWidget);

        // Switch to Now Playing tab (rail hides for full-screen view).
        await tester.tap(_findRailTab(TvTab.nowPlaying));
        await tester.pumpAndSettle();
        expect(find.byType(TvNowPlayingScreen), findsOneWidget);
        expect(find.text('Nothing playing yet'), findsOneWidget);
        expect(find.byTooltip('Home'), findsNothing);

        // Return from Now Playing restores the previous tab (Pair TV).
        await tester.tap(find.text('Browse Music'));
        await tester.pumpAndSettle();
        expect(find.byType(TvNowPlayingScreen), findsNothing);
        expect(find.text('Pair TV with Onzoku'), findsOneWidget);

        // Switch back to Home tab.
        await tester.tap(_findRailTab(TvTab.home));
        await tester.pumpAndSettle();
        expect(find.text('Pair TV with Onzoku'), findsNothing);
      },
    );
  });

  group('TvNowPlayingScreen', () {
    testWidgets(
      'renders track metadata & transport controls, enters screensaver after screensaverSeconds, and wakes on key press',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            playerAmbiencePaletteProvider.overrideWith((_) async => null),
            playerCoverImageProvider.overrideWith((_) async => null),
            nextTrackAmbiencePreloaderProvider.overrideWith((_) async => null),
            trackLyricsProvider.overrideWith((_, _) async => const []),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const TvNowPlayingScreen(
                screensaverSeconds: 5,
                oledBurnInShift: true,
                initialShowVisualizer: false,
              ),
            ),
          ),
        );
        await tester.pump();

        // Start playback via PlaybackController backed by FakePlayerService.
        await container
            .read(playbackControllerProvider)
            .playTracks(_sampleAlbum.songs, startIndex: 0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Renders track title, artist, album, and transport controls.
        expect(find.text('Static Bloom'), findsOneWidget);
        expect(find.text('Cassette Summer'), findsOneWidget);
        expect(find.text('Night Roads · 2024'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
        expect(find.byTooltip('Pause'), findsOneWidget);
        expect(find.byTooltip('Previous track'), findsOneWidget);
        expect(find.byTooltip('Next track'), findsOneWidget);
        expect(find.byTooltip('Toggle shuffle'), findsOneWidget);
        expect(find.text('Queue'), findsOneWidget);
        expect(find.text('Visualizer'), findsOneWidget);
        expect(fakePlayer.playing, isTrue);

        // Transport controls work against FakePlayerService.
        await tester.tap(find.byTooltip('Next track'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Neon Highway'), findsOneWidget);
        expect(find.text('Midnight Runner'), findsOneWidget);

        await tester.tap(find.byTooltip('Pause'));
        await tester.pump();
        expect(fakePlayer.playing, isFalse);
        expect(find.byTooltip('Play'), findsOneWidget);

        // Resume playing so screensaver inactivity timer arms.
        await tester.tap(find.byTooltip('Play'));
        await tester.pump();
        expect(fakePlayer.playing, isTrue);
        expect(find.byTooltip('Pause'), findsOneWidget);

        // Wait past screensaverSeconds (5s) + fade animation (380ms).
        await tester.pump(const Duration(seconds: 6));
        await tester.pump(const Duration(milliseconds: 450));

        // Screensaver active: transport chrome is hidden, track metadata remains.
        expect(find.text('Neon Highway'), findsOneWidget);
        expect(find.byTooltip('Pause'), findsNothing);
        expect(find.byTooltip('Next track'), findsNothing);
        expect(find.text('Back'), findsNothing);

        // Press a remote/keyboard key -> wakes transport controls immediately.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        expect(find.byTooltip('Pause'), findsOneWidget);
        expect(find.byTooltip('Next track'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
      },
    );
  });

  group('TvPairScreen', () {
    testWidgets(
      'calls startPair, displays QR code and pairing code, polls pollPair, and invokes onPaired on approval',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final mockHttp = MockClient((req) async {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'type': 'Onzoku',
                'serverVersion': '1.0.0',
              },
            }),
            200,
          );
        });

        String? startedUrl;
        String? startedDeviceName;
        final pollTokens = <String>[];
        var pollCount = 0;
        var onPairedCalled = false;

        await http.runWithClient(() async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                playerServiceProvider.overrideWithValue(fakePlayer),
              ],
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: TvPairScreen(
                  initialServerUrl: 'https://music.example.com',
                  startPair: (baseUrl, deviceName) async {
                    startedUrl = baseUrl;
                    startedDeviceName = deviceName;
                    return {
                      'code': 'K7M9P2',
                      'pollToken': 'poll-tok-1',
                      'approveUrl': 'https://music.example.com/pair/K7M9P2',
                      'expiresIn': 300,
                    };
                  },
                  pollPair: (baseUrl, pollToken) async {
                    pollTokens.add(pollToken);
                    pollCount++;
                    if (pollCount == 1) {
                      return {'status': 'pending'};
                    }
                    return {
                      'status': 'approved',
                      'apiKey': 'onz_tv_secret',
                      'username': 'rain',
                      'serverName': 'Living Room Onzoku',
                    };
                  },
                  onPaired: () => onPairedCalled = true,
                ),
              ),
            ),
          );

          // Pump post-frame callback so startPair resolves and QR/code appear.
          await tester.pump();
          await tester.pump();

          expect(startedUrl, 'https://music.example.com');
          expect(startedDeviceName, isNotEmpty);

          final qr = tester.widget<QrCodeWidget>(find.byType(QrCodeWidget));
          expect(qr.data, 'https://music.example.com/pair/K7M9P2');
          expect(find.text('K7M-9P2'), findsOneWidget);
          expect(find.text('ENTER THIS CODE TO APPROVE'), findsOneWidget);
          expect(onPairedCalled, isFalse);

          // First 2-second poll tick -> still pending.
          await tester.pump(const Duration(seconds: 2));
          await tester.pump();
          expect(pollTokens, ['poll-tok-1']);
          expect(onPairedCalled, isFalse);

          // Second 2-second poll tick -> approved -> saves server & fires onPaired.
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();

          expect(pollTokens, ['poll-tok-1', 'poll-tok-1']);
          expect(onPairedCalled, isTrue);

          final savedServers = await db.loadServers();
          expect(savedServers, hasLength(1));
          expect(savedServers.first.name, 'Living Room Onzoku');
          expect(savedServers.first.baseUrl, 'https://music.example.com');
          expect(savedServers.first.credential, 'onz_tv_secret');
          expect(savedServers.first.username, 'rain');
        }, () => mockHttp);
      },
    );
  });

  group('AppShell TV mode switching', () {
    testWidgets(
      'switches to TvShell when isTvModeProvider is overridden to true',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            ShellRoute(
              builder: (_, state, child) =>
                  AppShell(location: state.uri.toString(), child: child),
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const Center(child: Text('Standard Home')),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              isTvModeProvider.overrideWithValue(true),
              homeFeedProvider.overrideWithBuild(
                (_, _) => const HomeFeedData(),
              ),
              playerAmbiencePaletteProvider.overrideWith((_) async => null),
              playerCoverImageProvider.overrideWith((_) async => null),
              nextTrackAmbiencePreloaderProvider.overrideWith(
                (_) async => null,
              ),
            ],
            child: MaterialApp.router(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TvShell), findsOneWidget);
        expect(find.byIcon(LucideIcons.tv), findsOneWidget);
        expect(find.byTooltip('Home'), findsOneWidget);
        expect(find.byTooltip('Pair TV'), findsOneWidget);
        expect(find.text('Standard Home'), findsNothing);

        // Focusing the rail expands the Kikite TV header.
        final homeButtonFocus = Focus.of(
          tester.element(
            find.descendant(
              of: find.byTooltip(TvTab.home.label),
              matching: find.byType(AnimatedContainer),
            ).first,
          ),
        );
        homeButtonFocus.requestFocus();
        await tester.pumpAndSettle();
        expect(find.text('Kikite TV'), findsOneWidget);
      },
    );

    testWidgets(
      'stays on standard shell when isTvModeProvider is overridden to false',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            ShellRoute(
              builder: (_, state, child) =>
                  AppShell(location: state.uri.toString(), child: child),
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const Center(child: Text('Standard Home')),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              isTvModeProvider.overrideWithValue(false),
              homeFeedProvider.overrideWithBuild(
                (_, _) => const HomeFeedData(),
              ),
              playerAmbiencePaletteProvider.overrideWith((_) async => null),
              playerCoverImageProvider.overrideWith((_) async => null),
              nextTrackAmbiencePreloaderProvider.overrideWith(
                (_) async => null,
              ),
            ],
            child: MaterialApp.router(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TvShell), findsNothing);
        expect(find.text('Standard Home'), findsOneWidget);
      },
    );
  });

  group('Android TV 1080p (960x540 logical dp) regressions', () {
    testWidgets(
      'TvNowPlayingScreen renders at 960x540 with zero overflow both with and without visualizer',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            playerAmbiencePaletteProvider.overrideWith((_) async => null),
            playerCoverImageProvider.overrideWith((_) async => null),
            nextTrackAmbiencePreloaderProvider.overrideWith((_) async => null),
            trackLyricsProvider.overrideWith((_, _) async => const []),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const TvNowPlayingScreen(
                screensaverSeconds: 0,
                initialShowVisualizer: true,
              ),
            ),
          ),
        );
        await container
            .read(playbackControllerProvider)
            .playTracks(_sampleAlbum.songs, startIndex: 0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(find.text('Static Bloom'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
        expect(find.text('Add / Edit lyrics'), findsNothing);

        // Toggle visualizer off and verify zero layout exceptions.
        await tester.tap(find.text('Visualizer'));
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TvPairScreen fits at 960x540 without clipping the top header',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: TvPairScreen(
                initialServerUrl: 'http://127.0.0.1:14533',
                startPair: (_, _) async => {
                  'code': 'J6UNL7',
                  'pollToken': 'tok-540',
                  'approveUrl': 'http://127.0.0.1:14533/pair/J6UNL7',
                  'expiresIn': 300,
                },
                pollPair: (_, _) async => {'status': 'pending'},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);
        final titleTop = tester.getTopLeft(find.text('Pair TV with Onzoku')).dy;
        expect(titleTop, greaterThanOrEqualTo(0));
        expect(find.text('J6U-NL7'), findsOneWidget);
        expect(find.byType(QrCodeWidget), findsOneWidget);
      },
    );

    testWidgets(
      'TvShell Back navigation steps cleanly: Now Playing -> Album Detail -> Home -> Rail',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              homeFeedProvider.overrideWithBuild(
                (_, _) => const HomeFeedData(newest: [_sampleAlbum]),
              ),
              libraryOverviewProvider.overrideWithBuild(
                (_, _) => const LibraryOverviewData(albums: [_sampleAlbum]),
              ),
              albumDetailProvider.overrideWith(
                (_, _) async => const AlbumDetailBundle(
                  album: _sampleAlbum,
                  info: AlbumInfo(),
                ),
              ),
              playerAmbiencePaletteProvider.overrideWith((_) async => null),
              playerCoverImageProvider.overrideWith((_) async => null),
              nextTrackAmbiencePreloaderProvider.overrideWith((_) async => null),
              trackLyricsProvider.overrideWith((_, _) async => const []),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const TvShell(initialScreensaverSeconds: 0),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Drill into album detail from Home shelf.
        await tester.tap(find.text('Night Roads'));
        await tester.pumpAndSettle();
        expect(find.text('Play All'), findsOneWidget);

        // Start playback -> enters TvNowPlayingScreen.
        await tester.tap(find.text('Play All'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(TvNowPlayingScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // System Back #1 -> exits Now Playing back to Album Detail (NOT Home!).
        final navState = tester.state<NavigatorState>(find.byType(Navigator));
        await navState.maybePop();
        await tester.pumpAndSettle();
        expect(find.byType(TvNowPlayingScreen), findsNothing);
        expect(find.text('Play All'), findsOneWidget);

        // System Back #2 -> pops Album Detail back to Home shelves.
        await navState.maybePop();
        await tester.pumpAndSettle();
        expect(find.text('Play All'), findsNothing);
        expect(find.text('Recently Added'), findsOneWidget);

        // Switch to Library at 960x540 (checks responsive grid card sizing)
        // and verify System Back returns to Home.
        await tester.tap(_findRailTab(TvTab.library));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Albums'), findsOneWidget);

        await navState.maybePop();
        await tester.pumpAndSettle();
        expect(find.text('Recently Added'), findsOneWidget);
      },
    );

    testWidgets(
      'TvShell inside GoRouter intercepts hardware Back via BackButtonListener without exiting app',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            ShellRoute(
              builder: (_, state, child) =>
                  AppShell(location: state.uri.toString(), child: child),
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              isTvModeProvider.overrideWithValue(true),
              homeFeedProvider.overrideWithBuild(
                (_, _) => const HomeFeedData(newest: [_sampleAlbum]),
              ),
              libraryOverviewProvider.overrideWithBuild(
                (_, _) => const LibraryOverviewData(albums: [_sampleAlbum]),
              ),
              albumDetailProvider.overrideWith(
                (_, _) async => const AlbumDetailBundle(
                  album: _sampleAlbum,
                  info: AlbumInfo(),
                ),
              ),
              playerAmbiencePaletteProvider.overrideWith((_) async => null),
              playerCoverImageProvider.overrideWith((_) async => null),
              nextTrackAmbiencePreloaderProvider.overrideWith((_) async => null),
              trackLyricsProvider.overrideWith((_, _) async => const []),
            ],
            child: MaterialApp.router(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Drill into album and play -> opens TvNowPlayingScreen.
        await tester.tap(find.text('Night Roads'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Play All'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(TvNowPlayingScreen), findsOneWidget);

        final dispatcher = Router.of(
          tester.element(find.byType(TvShell)),
        ).backButtonDispatcher!;

        // Hardware Back #1: handled -> returns to Album Detail.
        expect(await dispatcher.invokeCallback(Future<bool>.value(false)), isTrue);
        await tester.pumpAndSettle();
        expect(find.byType(TvNowPlayingScreen), findsNothing);
        expect(find.text('Play All'), findsOneWidget);

        // Hardware Back #2: handled -> returns to Home shelves.
        expect(await dispatcher.invokeCallback(Future<bool>.value(false)), isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Play All'), findsNothing);
        expect(find.text('Recently Added'), findsOneWidget);

        // Hardware Back #3: handled -> focuses left rail.
        expect(await dispatcher.invokeCallback(Future<bool>.value(false)), isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Kikite TV'), findsOneWidget);
      },
    );
  });
}
