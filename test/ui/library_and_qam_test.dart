import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/shell.dart';
import 'package:kikite/app/splash.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/core/web/web_settings.dart';
import 'package:kikite/features/admin/admin_screen.dart';
import 'package:kikite/features/auth/auth_screens.dart';
import 'package:kikite/features/library/library_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/settings/settings_screen.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

void main() {
  testWidgets('Mobile QAM renders bottom sheet modal instead of popup menu', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const album = Album(
      id: 'al-1',
      name: 'Mobile Album',
      artist: 'Mobile Artist',
      year: 2024,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: ElevatedButton(
                  onPressed: () => showAlbumContextMenu(
                    context,
                    ref,
                    album,
                    const Offset(200, 300),
                  ),
                  child: const Text('Open QAM'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open QAM'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Mobile Album'), findsOneWidget);
    expect(find.text('Add to playlist…'), findsOneWidget);
    expect(find.text('Play next'), findsOneWidget);
  });

  testWidgets('Library sorting, A-Z artist scrubber, and playlist creation work', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      credential: 'test-key',
      isActive: true,
    );
    await db.upsertServer(srv);
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    String? createdPlaylistName;
    final mockSubsonic = SubsonicClient(
      srv,
      httpClient: MockClient((req) async {
        if (req.url.path.contains('createPlaylist')) {
          createdPlaylistName = req.url.queryParameters['name'];
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'playlist': {
                  'id': 'pl-new',
                  'name': createdPlaylistName ?? 'Mix',
                  'songCount': 0,
                },
              },
            }),
            200,
          );
        }
        return http.Response(
          '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
          200,
        );
      }),
    );

    final artists = [
      for (var i = 0; i < 20; i++)
        Artist(id: 'ar-a-$i', name: 'Alpha ${i.toString().padLeft(2, '0')}', albumCount: 2),
      const Artist(id: 'ar-z', name: 'Zebra', albumCount: 5),
    ];

    const libData = LibraryOverviewData(
      albums: [
        Album(id: 'al-old', name: 'Beta Old', artist: 'Alpha', year: 1995),
        Album(id: 'al-new', name: 'Alpha New', artist: 'Zebra', year: 2025),
      ],
      artists: [],
    );
    final seededLib = LibraryOverviewData(
      albums: libData.albums,
      artists: artists,
    );

    tester.view.physicalSize = const Size(1280, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          subsonicClientProvider.overrideWithValue(mockSubsonic),
          libraryOverviewProvider.overrideWithBuild((_, _) => seededLib),
          uploadSupportedProvider.overrideWith((_) async => false),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const Scaffold(body: LibraryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Name (A–Z)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year (newest)'));
    await tester.pumpAndSettle();
    expect(find.text('Year (newest)'), findsOneWidget);

    await tester.tap(find.text('Artists'));
    await tester.pumpAndSettle();
    expect(find.text('Z'), findsOneWidget);
    await tester.tap(find.text('Z'));
    await tester.pumpAndSettle();
    expect(find.text('Zebra'), findsOneWidget);

    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Late Night',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(createdPlaylistName, 'Late Night');
  });

  testWidgets('ColdStartSplashOverlay waits post-frame settle before running pulse', (
    tester,
  ) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
        home: ColdStartSplashOverlay(
          onFinished: () => finished = true,
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 200));
    expect(finished, isFalse);
    expect(find.text('Kikite'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    expect(finished, isFalse);

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
  });

  test('classifyConnectivityResults detects cellular vs unmetered wifi/ethernet', () {
    expect(
      classifyConnectivityResults([ConnectivityResult.mobile]),
      NetworkCondition.cellular,
    );
    expect(
      classifyConnectivityResults([
        ConnectivityResult.mobile,
        ConnectivityResult.vpn,
      ]),
      NetworkCondition.cellular,
    );
    expect(
      classifyConnectivityResults([ConnectivityResult.wifi, ConnectivityResult.mobile]),
      NetworkCondition.wifi,
    );
    expect(
      classifyConnectivityResults([
        ConnectivityResult.wifi,
        ConnectivityResult.vpn,
      ]),
      NetworkCondition.wifi,
    );
    expect(
      classifyConnectivityResults([ConnectivityResult.ethernet]),
      NetworkCondition.wifi,
    );
  });

  test('Quality switch updates both next and previous tracks cleanly without double-skip', () async {
    final fake = FakePlayerService();
    addTearDown(fake.dispose);

    const srv = ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
      baseUrl: 'https://music.example.org',
      authMode: AuthMode.apiKey,
      credential: 'k',
      isActive: true,
    );
    var adaptive = true;
    var network = NetworkCondition.cellular;

    final ctrl = PlaybackController(
      player: fake,
      getServer: () => srv,
      getClient: () => null,
      getQualityPreset: () => AudioQualityPreset.max,
      getMobileQualityPreset: () => AudioQualityPreset.opus192,
      getReplayGainMode: () => ReplayGainMode.off,
      getGaplessEnabled: () => true,
      getAdaptiveQuality: () => adaptive,
      getNetworkCondition: () => network,
    );
    addTearDown(ctrl.dispose);

    await ctrl.playTracks(const [
      Track(id: 'tr-1', title: 'First', artist: 'A', suffix: 'flac', bitRate: 900, duration: 180),
      Track(id: 'tr-2', title: 'Second', artist: 'A', suffix: 'flac', bitRate: 900, duration: 180),
    ]);
    expect(ctrl.state.qualityChipLabel, '192 OPUS');

    adaptive = false;
    network = NetworkCondition.wifi;
    await ctrl.applyPlaybackPreferences(qualityChanged: true);
    expect(ctrl.state.qualityChipLabel, '192 OPUS');

    await ctrl.next();
    expect(ctrl.state.currentTrack?.id, 'tr-2');
    expect(ctrl.state.qualityChipLabel, 'MAX');

    await ctrl.previous();
    expect(ctrl.state.currentTrack?.id, 'tr-1');
    expect(ctrl.state.qualityChipLabel, 'MAX');
    expect(fake.sources.first.quality.chipLabel, 'MAX');
  });

  test(
    'Mid-track network switch hands off active stream with timeOffset and handles backward seek & RepeatMode.one reset',
    () async {
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      const srv = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'https://music.example.org',
        authMode: AuthMode.apiKey,
        credential: 'k',
        isActive: true,
      );
      var network = NetworkCondition.wifi;

      final ctrl = PlaybackController(
        player: fake,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getMobileQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getAdaptiveQuality: () => true,
        getNetworkCondition: () => network,
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks(const [
        Track(
          id: 'tr-1',
          title: 'First',
          artist: 'A',
          suffix: 'flac',
          bitRate: 900,
          duration: 180,
        ),
        Track(
          id: 'tr-2',
          title: 'Second',
          artist: 'A',
          suffix: 'flac',
          bitRate: 900,
          duration: 180,
        ),
      ]);
      expect(ctrl.state.qualityChipLabel, 'MAX');
      expect(fake.openPlaylistCount, 1);

      fake.simulatePosition(const Duration(seconds: 45));

      network = NetworkCondition.cellular;
      await ctrl.applyPlaybackPreferences(qualityChanged: true);
      await Future<void>.delayed(Duration.zero);

      expect(fake.openPlaylistCount, 1);
      expect(fake.handoffCount, 1);
      expect(ctrl.state.qualityChipLabel, '192 OPUS');
      expect(fake.sources.first.startOffset, const Duration(seconds: 48));
      expect(ctrl.state.position, const Duration(seconds: 48));

      final uri = Uri.parse(fake.sources.first.uri);
      expect(uri.queryParameters['format'], 'opus');
      expect(uri.queryParameters['maxBitRate'], '192');
      expect(uri.queryParameters['timeOffset'], '48');

      // Chunked / partial duration emissions on timeOffset streams never shrink total track duration.
      fake.simulateDuration(Duration.zero);
      expect(ctrl.state.duration, const Duration(seconds: 180));
      fake.simulateDuration(const Duration(seconds: 100));
      expect(ctrl.state.duration, const Duration(seconds: 180));

      // Seeking forward past an active timeOffset re-anchors instead of snapping back.
      await ctrl.seek(const Duration(seconds: 120));
      expect(ctrl.state.position, const Duration(seconds: 120));
      expect(fake.sources.first.startOffset, const Duration(seconds: 120));
      expect(
        Uri.parse(fake.sources.first.uri).queryParameters['timeOffset'],
        '120',
      );
      // Interrupted load error right after re-anchoring must not reset position to 0:00.
      fake.simulateError('PlatformException(abort, Loading interrupted, null, null)');
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.position, const Duration(seconds: 120));
      expect(ctrl.state.duration, const Duration(seconds: 180));

      // Seeking earlier than the active timeOffset also re-anchors cleanly.
      await ctrl.seek(const Duration(seconds: 12));
      expect(ctrl.state.position, const Duration(seconds: 12));
      expect(fake.sources.first.startOffset, const Duration(seconds: 12));
      expect(
        Uri.parse(fake.sources.first.uri).queryParameters['timeOffset'],
        '12',
      );

      // RepeatMode.one looping on an offset stream resets back to 0:00.
      await ctrl.cycleRepeatMode(); // off -> all
      await ctrl.cycleRepeatMode(); // all -> one
      expect(ctrl.state.queue.repeatMode, RepeatMode.one);
      fake.simulateCompleted();
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.position, Duration.zero);
      expect(fake.sources.first.startOffset, Duration.zero);
      expect(
        Uri.parse(fake.sources.first.uri).queryParameters.containsKey('timeOffset'),
        isFalse,
      );
    },
  );

  test(
    'Rapid network toggle cancels stale handoff & near-end track skips mid-track swap',
    () async {
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      const srv = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'https://music.example.org',
        authMode: AuthMode.apiKey,
        credential: 'k',
        isActive: true,
      );
      var network = NetworkCondition.wifi;

      final ctrl = PlaybackController(
        player: fake,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getMobileQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getAdaptiveQuality: () => true,
        getNetworkCondition: () => network,
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks(const [
        Track(
          id: 'tr-1',
          title: 'First',
          artist: 'A',
          suffix: 'flac',
          bitRate: 900,
          duration: 180,
        ),
        Track(
          id: 'tr-2',
          title: 'Second',
          artist: 'A',
          suffix: 'flac',
          bitRate: 900,
          duration: 180,
        ),
      ]);
      fake.simulatePosition(const Duration(seconds: 45));

      final gate = Completer<void>();
      fake.pendingHandoffGate = gate;
      network = NetworkCondition.cellular;
      await ctrl.applyPlaybackPreferences(qualityChanged: true);

      // Flip back to Wi-Fi before standby player finishes preparing.
      network = NetworkCondition.wifi;
      await ctrl.applyPlaybackPreferences(qualityChanged: true);
      gate.complete();
      await Future<void>.delayed(Duration.zero);

      expect(fake.handoffCount, 0);
      expect(ctrl.state.qualityChipLabel, 'MAX');
      expect(fake.sources.first.quality.chipLabel, 'MAX');

      // Near track end (<= 6s remaining), next track updates without active swap.
      fake.pendingHandoffGate = null;
      fake.simulatePosition(const Duration(seconds: 176));
      network = NetworkCondition.cellular;
      await ctrl.applyPlaybackPreferences(qualityChanged: true);
      await Future<void>.delayed(Duration.zero);

      expect(fake.handoffCount, 0);
      expect(ctrl.state.qualityChipLabel, 'MAX');
      expect(fake.sources[1].quality.chipLabel, '192 OPUS');
    },
  );

  testWidgets('Tablet shell applies top SafeArea inset & TrackRowTile overflow matches unified QAM', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      credential: 'k',
      isActive: true,
    );
    await db.upsertServer(srv);
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const track = Track(
      id: 'tr-unified',
      title: 'Unified Row Track',
      artist: 'Unified Artist',
      album: 'Unified Album',
      albumId: 'al-1',
      duration: 200,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
          homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(900, 700),
              padding: EdgeInsets.only(top: 32),
            ),
            child: AppShell(
              location: '/search',
              child: Consumer(
                builder: (ctx, ref, _) => ListView(
                  children: [
                    buildPlayableTrackRow(
                      context: ctx,
                      ref: ref,
                      track: track,
                      trackList: const [track],
                      listIndex: 0,
                      includeAlbumAction: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final logoTop = tester.getTopLeft(find.text('Kikite')).dy;
    expect(logoTop, greaterThanOrEqualTo(32.0));

    await tester.tap(find.byTooltip('Track options'));
    await tester.pumpAndSettle();
    expect(find.text('Add to playlist…'), findsOneWidget);
    expect(find.text('Start radio'), findsOneWidget);
  });

  test('CoverArtView quantizes buckets into 256 / 384 / 640', () {
    expect(quantizeCoverBucketPx(160), 256);
    expect(quantizeCoverBucketPx(280), 256);
    expect(quantizeCoverBucketPx(281), 384);
    expect(quantizeCoverBucketPx(480), 384);
    expect(quantizeCoverBucketPx(520), 384);
    expect(quantizeCoverBucketPx(521), 640);
    expect(quantizeCoverBucketPx(1080), 640);
  });

  testWidgets('LyricsView disables scrollbars even on overflowing lines', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const srv = ServerConfig(
      id: 'srv-lyr',
      name: 'Onzoku',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      credential: 'k',
      isActive: true,
    );
    await db.upsertServer(srv);

    const track = Track(id: 'tr-lyr', title: 'Song', artist: 'Band', duration: 120);
    final entry = StructuredLyrics(
      synced: true,
      source: 'test',
      lines: [
        for (var i = 0; i < 25; i++)
          LyricLine(start: i * 3000, value: 'Lyric line number $i'),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          activeServerProvider.overrideWithValue(srv),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
          trackLyricsProvider('tr-lyr').overrideWith((_) async => [entry]),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
          home: const Scaffold(
            body: SizedBox(
              width: 500,
              height: 400,
              child: LyricsView(),
            ),
          ),
        ),
      ),
    );
    await ProviderScope.containerOf(
      tester.element(find.byType(LyricsView)),
    ).read(playbackControllerProvider).playTracks([track]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.byType(Scrollbar), findsNothing);
  });

  test('WebRuntimeSettings parses server-lock and autoplay error helper matches DOMExceptions', () {
    final cfg = WebRuntimeSettings.fromMap({
      'serverLock': true,
      'serverUrl': 'https://music.example.org',
      'serverName': 'Studio Onzoku',
      'username': 'alice',
      'password': 'secret',
    });
    expect(cfg.serverLock, isTrue);
    expect(cfg.effectiveServerUrl, 'https://music.example.org');
    expect(cfg.serverName, 'Studio Onzoku');
    expect(cfg.hasAutoLogin, isTrue);

    expect(
      PlaybackController.isAutoplayBlockedError(
        "play() failed because the user didn't interact with the document first.",
      ),
      isTrue,
    );
    expect(PlaybackController.isAutoplayBlockedError('NotAllowedError'), isTrue);
    expect(PlaybackController.isAutoplayBlockedError('404 Not Found'), isFalse);
  });

  testWidgets('Web autoplay rejection pauses gracefully without skipping tracks', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 'srv-web',
      name: 'Onzoku',
      baseUrl: 'http://127.0.0.1:4100',
      authMode: AuthMode.apiKey,
      credential: 'k',
      isActive: true,
    );
    await db.upsertServer(srv);
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    const tracks = [
      Track(id: 'tr-1', title: 'Track One', artist: 'Artist', duration: 120),
      Track(id: 'tr-2', title: 'Track Two', artist: 'Artist', duration: 120),
    ];

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fake),
        activeServerProvider.overrideWithValue(srv),
        enableDesktopIntegrationsProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);

    final ctrl = container.read(playbackControllerProvider);
    await ctrl.playTracks(tracks);
    fake.simulateError(
      "play() failed because the user didn't interact with the document first.",
    );
    await tester.pump();

    expect(ctrl.state.currentTrack?.id, 'tr-1');
    expect(ctrl.state.playing, isFalse);
    expect(ctrl.state.retryAttempt, 0);
    expect(ctrl.state.lastError, contains('autoplay'));
  });

  testWidgets('Server-locked OnboardingScreen hides URL and Name fields cleanly', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
          webSettingsProvider.overrideWithValue(
            const WebRuntimeSettings(
              serverLock: true,
              serverUrl: 'https://onzoku.local:4100',
              serverName: 'Locked Onzoku',
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in to Locked Onzoku'), findsOneWidget);
    expect(find.text('Locked Onzoku'), findsOneWidget);
    expect(find.text('https://onzoku.local:4100'), findsOneWidget);
    expect(find.text('NAME'), findsNothing);
    expect(find.text('URL'), findsNothing);
    expect(find.text('USERNAME'), findsOneWidget);
    expect(find.text('PASSWORD'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
  });

  testWidgets('SettingsScreen exposes Sign out and Server admin actions', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 'srv-admin',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.token,
      username: 'admin',
      credential: 'pw',
      isActive: true,
      isAdmin: true,
      serverType: 'Onzoku',
      serverVersion: '1.0',
    );
    await db.upsertServer(srv);
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1-click Server admin is exposed right on the base hub page for admins.
    expect(find.text('Server admin'), findsOneWidget);
    expect(
      find.text(
        'Overview, scan, users, keys, integrations, lyrics, transcode & logs',
      ),
      findsOneWidget,
    );

    // Open Server & Account category to access Sign out.
    await tester.tap(find.text('Server & Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(await db.loadServers(), isEmpty);
  });

  testWidgets('ServerAdminScreen renders all Onzoku admin tabs natively including Settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 'srv-admin',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.token,
      username: 'admin',
      credential: 'pw',
      isActive: true,
      isAdmin: true,
      serverType: 'Onzoku',
      serverVersion: '1.0',
    );
    await db.upsertServer(srv);
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    var savedFederationEnabled = false;
    final mockHttp = MockClient((request) async {
      final path = request.url.path.replaceFirst(RegExp(r'\.view$'), '');
      Map<String, dynamic> ok(Map<String, dynamic> body) => {
        'subsonic-response': {'status': 'ok', 'version': '1.16.1', ...body},
      };

      if (path.endsWith('onzoku/server')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuServerInfo': {
                'version': '1.0.0',
                'uptimeSec': 7265,
                'db': {
                  'engine': 'postgres',
                  'sizeBytes': 1048576,
                  'ftsRows': 912,
                  'mediaFiles': 912,
                  'ftsHealthy': true,
                },
                'ffmpeg': {
                  'path': '/usr/bin/ffmpeg',
                  'present': true,
                  'version': '7.1',
                },
                'libraries': {
                  'count': 1,
                  'songs': 912,
                  'albums': 88,
                  'artists': 42,
                  'sizeBytes': 4294967296,
                  'durationSec': 180000,
                },
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/scan')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuScan': {
                'scanning': false,
                'paused': false,
                'processed': 912,
                'total': 912,
                'lastScan': '2026-12-08T10:00:00Z',
                'onzokuLibraryScan': [
                  {
                    'libraryId': 1,
                    'name': 'Main',
                    'path': '/music',
                    'state': 'idle',
                    'processed': 912,
                    'total': 912,
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/library')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuLibraries': {
                'onzokuLibrary': [
                  {
                    'id': 1,
                    'name': 'Main',
                    'path': '/music',
                    'songCount': 912,
                    'size': 4294967296,
                    'duration': 180000,
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('getUsers')) {
        return http.Response(
          jsonEncode(
            ok({
              'users': {
                'user': [
                  {
                    'id': '1',
                    'username': 'admin',
                    'email': 'admin@example.com',
                    'adminRole': true,
                    'streamRole': true,
                    'downloadRole': true,
                    'shareRole': true,
                    'jukeboxRole': true,
                    'uploadRole': true,
                    'folder': [1],
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/apiKey')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuApiKeys': {
                'onzokuApiKey': [
                  {
                    'id': '7',
                    'userId': '1',
                    'user': 'admin',
                    'name': 'Web Desktop',
                    'createdAt': '2026-12-01T00:00:00Z',
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/integrations')) {
        return http.Response(
          jsonEncode(
            ok({
              'integrations': {
                'artistInfo': {
                  'enabled': true,
                  'running': false,
                  'total': 42,
                  'enriched': 40,
                  'missing': 2,
                },
                'albumInfo': {
                  'enabled': true,
                  'running': false,
                  'total': 88,
                  'enriched': 80,
                  'missing': 8,
                },
                'listenBrainz': {'linked': true, 'username': 'rapid'},
                'listenBrainzSync': {'syncing': false, 'total': 2},
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('getLyricProviders')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuLyricProviders': {
                'provider': [
                  {
                    'provider': 'lrclib',
                    'enabled': true,
                    'order': 0,
                    'quality': 'word',
                  },
                  {
                    'provider': 'lrc.red',
                    'enabled': true,
                    'order': 1,
                    'quality': 'word',
                  },
                  {
                    'provider': 'embedded',
                    'enabled': true,
                    'order': 2,
                    'quality': 'line',
                  },
                  {
                    'provider': 'lrclib',
                    'enabled': true,
                    'order': 3,
                    'quality': 'line',
                  },
                  {
                    'provider': 'lrclib',
                    'enabled': true,
                    'order': 4,
                    'quality': 'plain',
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/transcodeProfile')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuTranscodeProfiles': {
                'onzokuTranscodeProfile': [
                  {
                    'id': 'opus-160',
                    'format': 'opus',
                    'bitRate': 160,
                    'enabled': true,
                  },
                ],
                'prefs': {'onzokuTranscodePref': []},
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/lyricsTrace')) {
        expect(request.url.queryParameters['live'], 'true');
        expect(request.url.queryParameters['all'], 'true');
        return http.Response(
          jsonEncode(
            ok({
              'onzokuLyricsTrace': {
                'id': 'tr-1',
                'title': 'Trace Song',
                'artist': 'Trace Artist',
                'winner': 'lrclib',
                'timing': 'word',
                'cached': true,
                'step': [
                  {
                    'provider': 'lrclib',
                    'consulted': true,
                    'outcome': 'hit',
                    'rank': 'word',
                    'detail': 'matched track',
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      if (path.endsWith('onzoku/settings')) {
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          savedFederationEnabled = body['federationEnabled'] == true;
          return http.Response(jsonEncode({'settings': body}), 200);
        }
        return http.Response(
          jsonEncode({
            'settings': {
              'federationEnabled': savedFederationEnabled,
              'federationAllowPrivate': false,
              'federationCacheMB': 512,
              'watchEnabled': true,
              'watchDebounceSeconds': 5,
              'scanInterval': '6h',
              'computeReplayGain': true,
              'uploadFolder': '/media/uploads',
              'logLevel': 'info',
            },
          }),
          200,
        );
      }
      if (path.endsWith('onzoku/sonic/status')) {
        return http.Response(
          jsonEncode({
            'sonicStatus': {
              'installed': true,
              'installing': false,
              'pythonAvailable': true,
              'ffmpegAvailable': true,
              'enabled': true,
              'autoAnalyze': true,
              'running': false,
              'analyzed': 1240,
              'total': 1500,
              'workers': 4,
              'maxWorkers': 16,
              'stats': {
                'analyzedCount': 1240,
                'totalCount': 1500,
                'avgBpm': 118.4,
                'minBpm': 64.0,
                'maxBpm': 174.0,
                'avgEnergy': 0.68,
                'avgBrightness': 0.54,
                'moodCounts': [
                  {'mood': 'energetic', 'count': 520},
                  {'mood': 'chill', 'count': 410},
                  {'mood': 'melancholic', 'count': 310},
                ],
              },
            },
          }),
          200,
        );
      }
      if (path.endsWith('onzoku/logs')) {
        return http.Response(
          jsonEncode(
            ok({
              'onzokuLogEntries': {
                'next': 2,
                'count': 1,
                'capacity': 500,
                'onzokuLogEntry': [
                  {
                    'seq': 1,
                    'time': '2026-12-08T10:00:01Z',
                    'level': 'info',
                    'line': 'server listening on :4500',
                  },
                ],
              },
            }),
          ),
          200,
        );
      }
      return http.Response(jsonEncode(ok({})), 200);
    });

    final client = SubsonicClient(srv, httpClient: mockHttp);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          activeServerProvider.overrideWithValue(srv),
          subsonicClientProvider.overrideWithValue(client),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
          home: const ServerAdminScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Exit admin'), findsOneWidget);
    expect(find.textContaining('912'), findsAtLeastNWidgets(1));
    expect(find.textContaining('postgres'), findsAtLeastNWidgets(1));

    for (final tab in [
      'Scan',
      'Users',
      'Keys',
      'Integrations',
      'Lyrics',
      'Sonic',
      'Transcode',
      'Settings',
      'Logs',
    ]) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('server listening on :4500'), findsOneWidget);

    await tester.tap(find.text('Integrations'));
    await tester.pumpAndSettle();
    expect(find.text('ListenBrainz'), findsOneWidget);
    expect(find.text('MusicBrainz enrichment'), findsOneWidget);
    expect(find.textContaining('AudioMuse'), findsNothing);
    expect(find.textContaining('Internal Sonic'), findsNothing);

    await tester.tap(find.text('Sonic'));
    await tester.pumpAndSettle();
    expect(find.text('Sonic Analyzer'), findsOneWidget);
    expect(find.textContaining('Internal'), findsNothing);
    expect(find.text('4 of 16 cores'), findsOneWidget);
    expect(find.text('Library Analysis Stats'), findsOneWidget);
    expect(find.text('1,240 / 1,500 · 83%'), findsOneWidget);
    expect(find.text('118 BPM'), findsOneWidget);
    expect(find.text('Mood Distribution'), findsOneWidget);
    expect(find.text('Energetic'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Enable federation'), findsOneWidget);
    expect(
      find.text('Changes apply live immediately without restarting Onzoku.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Enable federation'));
    await tester.pumpAndSettle();
    expect(savedFederationEnabled, isTrue);
    expect(find.text('Federation enabled live.'), findsOneWidget);

    await tester.tap(find.text('Lyrics'));
    await tester.pumpAndSettle();
    expect(find.text('LRCLib'), findsNWidgets(3));
    expect(find.text('LRC.Red'), findsOneWidget);
    expect(find.text('Embedded tags & .lrc'), findsOneWidget);
    expect(find.text('Word'), findsNWidgets(2));
    expect(find.text('Line'), findsNWidgets(2));
    expect(find.text('Unsynced'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'tr-1');
    await tester.tap(find.text('Trace resolution'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Winner: LRCLIB'), findsOneWidget);
    expect(find.textContaining('matched track'), findsOneWidget);
  });

  test('OnzokuSonicStatus and SonicLibraryStats parse JSON and updateSonicConfig sends workers', () async {
    final parsed = OnzokuSonicStatus.fromJson({
      'installed': true,
      'installing': false,
      'pythonAvailable': true,
      'ffmpegAvailable': true,
      'enabled': true,
      'autoAnalyze': true,
      'running': false,
      'analyzed': 1240,
      'total': 1500,
      'currentTrack': '',
      'lastError': '',
      'installLog': 'pip install ok',
      'workers': 4,
      'maxWorkers': 16,
      'stats': {
        'analyzedCount': 1240,
        'totalCount': 1500,
        'avgBpm': 118.5,
        'minBpm': 62,
        'maxBpm': 180,
        'avgEnergy': 0.72,
        'avgBrightness': 0.45,
        'moodCounts': [
          {'mood': 'energetic', 'count': 600},
          {'mood': 'calm', 'count': 400},
          {'mood': '', 'count': 10},
        ],
      },
    });

    expect(parsed.installed, isTrue);
    expect(parsed.workers, 4);
    expect(parsed.maxWorkers, 16);
    expect(parsed.installLog, 'pip install ok');
    expect(parsed.stats, isNotNull);
    expect(parsed.stats!.analyzedCount, 1240);
    expect(parsed.stats!.totalCount, 1500);
    expect(parsed.stats!.avgBpm, closeTo(118.5, 0.001));
    expect(parsed.stats!.minBpm, closeTo(62.0, 0.001));
    expect(parsed.stats!.maxBpm, closeTo(180.0, 0.001));
    expect(parsed.stats!.avgEnergy, closeTo(0.72, 0.001));
    expect(parsed.stats!.avgBrightness, closeTo(0.45, 0.001));
    expect(parsed.stats!.moodCounts, hasLength(2));
    expect(parsed.stats!.moodCounts.first.mood, 'energetic');
    expect(parsed.stats!.moodCounts.first.count, 600);

    final fallback = OnzokuSonicStatus.fromJson(const {});
    expect(fallback.workers, 1);
    expect(fallback.maxWorkers, 1);
    expect(fallback.stats, isNull);

    Map<String, dynamic>? sentBody;
    const srv = ServerConfig(
      id: 'srv-sonic',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.apiKey,
      username: 'admin',
      credential: 'key-1',
      isActive: true,
      isAdmin: true,
    );
    final mockHttp = MockClient((request) async {
      sentBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'sonicStatus': {
            'installed': true,
            'enabled': true,
            'autoAnalyze': false,
            'workers': 8,
            'maxWorkers': 16,
          },
        }),
        200,
      );
    });
    final client = SubsonicClient(srv, httpClient: mockHttp);
    final updated = await client.updateSonicConfig(
      enabled: true,
      autoAnalyze: false,
      workers: 8,
    );
    expect(sentBody, {'enabled': true, 'autoAnalyze': false, 'workers': 8});
    expect(updated.workers, 8);
    expect(updated.maxWorkers, 16);
  });

  testWidgets('ServerBrandIcon renders Onzoku asset vs generic server icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
        home: const Scaffold(
          body: Row(
            children: [
              ServerBrandIcon(isOnzoku: true, size: 18),
              ServerBrandIcon(isOnzoku: false, size: 18),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(OnzokuBrandMark), findsOneWidget);
    expect(find.byType(Icon), findsOneWidget);
  });

  testWidgets(
    'SettingsScreen hides Network-adaptive quality on desktop and shows on mobile',
    (tester) async {
      Future<void> pumpSettings() async {
        final db = AppDatabase(NativeDatabase.memory());
        final fake = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fake.dispose);
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fake),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // testWidgets defaults to TargetPlatform.android; force Linux to verify desktop hiding.
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpSettings();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      expect(find.text('Dynamic app icon'), findsNothing);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Playback & Audio'));
      await tester.pumpAndSettle();
      expect(find.text('Network-adaptive quality'), findsNothing);

      // Mobile platform reveals both in their respective category sub-pages.
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await pumpSettings();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Dynamic app icon'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Dynamic app icon'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Playback & Audio'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Network-adaptive quality'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Network-adaptive quality'), findsOneWidget);
    },
  );

  test('PlaybackController.loadServerQueueFromServer arms ScrobbleTracker', () async {
    const srv = ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.token,
      username: 'admin',
      credential: 'pw',
      isActive: true,
    );
    var scrobbleCalls = 0;
    final mockHttp = MockClient((request) async {
      final path = request.url.path.replaceFirst(RegExp(r'\.view$'), '');
      if (path.endsWith('getPlayQueue')) {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'version': '1.16.1',
              'playQueue': {
                'current': 't-restored',
                'position': 45000,
                'entry': [
                  {
                    'id': 't-restored',
                    'title': 'Restored Song',
                    'artist': 'Artist',
                    'album': 'Album',
                    'duration': 180,
                  },
                ],
              },
            },
          }),
          200,
        );
      }
      if (path.endsWith('scrobble')) {
        scrobbleCalls++;
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
        }),
        200,
      );
    });
    final client = SubsonicClient(srv, httpClient: mockHttp);
    final fake = FakePlayerService();
    final ctrl = PlaybackController(
      player: fake,
      getServer: () => srv,
      getClient: () => client,
      getQualityPreset: () => AudioQualityPreset.max,
      getReplayGainMode: () => ReplayGainMode.off,
      getGaplessEnabled: () => false,
    );

    final loaded = await ctrl.loadServerQueueFromServer();
    expect(loaded, isTrue);
    await ctrl.togglePlayPause();
    await fake.seek(const Duration(seconds: 46));
    await Future<void>.delayed(Duration.zero);
    expect(scrobbleCalls, greaterThanOrEqualTo(1));

    await ctrl.dispose();
    await fake.dispose();
  });

  test(
    'Restoring a server queue with a resume position while duration is unknown never loops re-anchoring',
    () async {
      const srv = ServerConfig(
        id: 'srv-web',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.token,
        username: 'admin',
        credential: 'pw',
        isActive: true,
      );
      final mockHttp = MockClient((request) async {
        final path = request.url.path.replaceFirst(RegExp(r'\.view$'), '');
        if (path.endsWith('getPlayQueue')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'playQueue': {
                  'current': 't-web',
                  'position': 45000,
                  'entry': [
                    {'id': 't-web', 'title': 'Web Song', 'duration': 180},
                  ],
                },
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
        );
      });
      final client = SubsonicClient(srv, httpClient: mockHttp);
      // media_kit on web reports duration 0 (not seekable) right after open.
      final fake = FakePlayerService()..simulateSeekable = false;
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => srv,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
      );

      final loaded = await ctrl
          .loadServerQueueFromServer()
          .timeout(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(loaded, isTrue);
      expect(fake.openPlaylistCount, 1);
      expect(ctrl.state.position, const Duration(seconds: 45));

      // Once the engine knows the duration, the pending resume is applied once.
      fake.simulateSeekable = true;
      final seeksBefore = fake.seekCount;
      fake.simulateDuration(const Duration(seconds: 180));
      await Future<void>.delayed(Duration.zero);
      expect(fake.seekCount, seeksBefore + 1);
      expect(fake.position, const Duration(seconds: 45));
      expect(fake.openPlaylistCount, 1);

      await ctrl.dispose();
      await fake.dispose();
    },
  );

  test('lyricsPreloaderProvider preloads current and next queue tracks', () async {
    const srv = ServerConfig(
      id: 'srv-preload',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.token,
      username: 'admin',
      credential: 'pw',
      isActive: true,
    );
    const t1 = Track(id: 'pre-1', title: 'One', artist: 'A', album: 'Alb', duration: 180);
    const t2 = Track(id: 'pre-2', title: 'Two', artist: 'A', album: 'Alb', duration: 180);
    const t3 = Track(id: 'pre-3', title: 'Three', artist: 'A', album: 'Alb', duration: 180);
    final preloadedIds = <String>[];

    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fake),
        activeServerProvider.overrideWithValue(srv),
        enableDesktopIntegrationsProvider.overrideWithValue(false),
        trackLyricsProvider.overrideWith((ref, id) async {
          preloadedIds.add(id);
          return const [];
        }),
      ],
    );
    addTearDown(container.dispose);

    container.read(lyricsPreloaderProvider);
    await container.read(playbackControllerProvider).playTracks([t1, t2, t3]);
    await Future<void>.delayed(Duration.zero);

    expect(preloadedIds, containsAll(['pre-1', 'pre-2', 'pre-3']));
  });

  test('Switching from non-v2 server to Onzoku enables songLyrics v2 and extension toggles control behavior', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    const legacySrv = ServerConfig(
      id: 'srv-a',
      name: 'Classic Server',
      baseUrl: 'http://legacy.example.org',
      authMode: AuthMode.token,
      username: 'u',
      credential: 'p',
      isActive: true,
      extensions: [
        OpenSubsonicExtension(name: 'songLyrics', versions: [1]),
      ],
    );
    const onzokuSrv = ServerConfig(
      id: 'srv-b',
      name: 'Onzoku Home',
      baseUrl: 'http://onzoku.example.org',
      authMode: AuthMode.apiKey,
      credential: 'api-k',
      isActive: false,
      extensions: [
        OpenSubsonicExtension(name: 'songLyrics', versions: [1, 2]),
        OpenSubsonicExtension(name: 'onzoku', versions: [1]),
        OpenSubsonicExtension(name: 'formPost', versions: [1]),
      ],
    );
    await db.upsertServer(legacySrv);
    await db.upsertServer(onzokuSrv);

    final enhancedCalls = <String>[];
    final legacyMock = SubsonicClient(
      legacySrv,
      httpClient: MockClient((req) async {
        if (!req.url.path.endsWith('/getLyricsBySongId.view')) {
          return http.Response(
            jsonEncode({'subsonic-response': {'status': 'ok'}}),
            200,
          );
        }
        final enhanced = req.url.queryParameters['enhanced'] == 'true';
        enhancedCalls.add('A:$enhanced');
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'lyricsList': {
                'structuredLyrics': [
                  {
                    'lang': 'eng',
                    'synced': true,
                    'line': [
                      {'start': 1000, 'value': 'Legacy line'},
                    ],
                  },
                ],
              },
            },
          }),
          200,
        );
      }),
    );
    final onzokuMock = SubsonicClient(
      onzokuSrv,
      httpClient: MockClient((req) async {
        if (!req.url.path.endsWith('/getLyricsBySongId.view')) {
          return http.Response(
            jsonEncode({'subsonic-response': {'status': 'ok'}}),
            200,
          );
        }
        final enhanced = req.url.queryParameters['enhanced'] == 'true';
        enhancedCalls.add('B:$enhanced');
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'lyricsList': {
                'structuredLyrics': [
                  {
                    'lang': 'eng',
                    'synced': true,
                    if (enhanced) 'cueLine': [
                      {
                        'lineIndex': 0,
                        'cues': [
                          {'start': 1000, 'end': 1500, 'value': 'Word'},
                          {'start': 1500, 'end': 2200, 'value': 'Sync'},
                        ],
                      },
                    ],
                    'line': [
                      {'start': 1000, 'value': 'Word Sync'},
                    ],
                  },
                ],
              },
            },
          }),
          200,
        );
      }),
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fake),
        enableDesktopIntegrationsProvider.overrideWithValue(false),
        subsonicClientProvider.overrideWith((ref) {
          final srv = ref.watch(activeServerProvider);
          if (srv == null) return null;
          return srv.id == 'srv-a' ? legacyMock : onzokuMock;
        }),
      ],
    );
    addTearDown(container.dispose);

    await container.read(serversProvider.notifier).load();
    final aLyrics = await container.read(trackLyricsProvider('tr-shared').future);
    expect(enhancedCalls, ['A:false']);
    expect(aLyrics.single.hasCues, isFalse);

    // Switch to Onzoku server: must immediately request enhanced=true (songLyrics v2).
    await container.read(serversProvider.notifier).switchServer('srv-b');
    final bLyrics = await container.read(trackLyricsProvider('tr-shared').future);
    expect(enhancedCalls, ['A:false', 'B:true']);
    expect(bLyrics.single.hasCues, isTrue);

    // Turning off the songLyrics v2 extension toggle falls back cleanly to enhanced=false.
    await container.read(settingsProvider.notifier).setExtSongLyricsV2(false);
    final v1Lyrics = await container.read(trackLyricsProvider('tr-shared').future);
    expect(enhancedCalls, ['A:false', 'B:true', 'B:false']);
    expect(v1Lyrics.single.hasCues, isFalse);
  });

  testWidgets('SettingsScreen exposes OpenSubsonic extension toggles with server status', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 'srv-ext',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.apiKey,
      credential: 'k',
      isActive: true,
      extensions: [
        OpenSubsonicExtension(name: 'formPost', versions: [1]),
        OpenSubsonicExtension(name: 'songLyrics', versions: [1, 2]),
        OpenSubsonicExtension(name: 'transcodeOffset', versions: [1]),
      ],
    );
    await db.upsertServer(srv);
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(find.text('OPENSUBSONIC EXTENSIONS'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Word-sync lyrics (songLyrics v2)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Use POST requests (formPost)'), findsOneWidget);
    expect(find.text('Word-sync lyrics (songLyrics v2)'), findsOneWidget);
    expect(
      find.textContaining('Supported by Onzoku (v1, v2)'),
      findsWidgets,
    );
  });

  test('OnzokuRuntimeSettings parses JSON, serializes, and updates via SubsonicClient', () async {
    final parsed = OnzokuRuntimeSettings.fromJson(const {
      'publicUrl': 'https://music.example.com',
      'federationEnabled': true,
      'federationAllowPrivate': true,
      'federationCacheMB': 1024,
      'watchEnabled': true,
      'watchDebounceSeconds': 10,
      'scanInterval': '12h',
      'computeReplayGain': false,
      'uploadFolder': '/srv/uploads',
      'logLevel': 'DEBUG',
    });
    expect(parsed.publicUrl, 'https://music.example.com');
    expect(parsed.federationEnabled, isTrue);
    expect(parsed.federationAllowPrivate, isTrue);
    expect(parsed.federationCacheMB, 1024);
    expect(parsed.watchEnabled, isTrue);
    expect(parsed.watchDebounceSeconds, 10);
    expect(parsed.scanInterval, '12h');
    expect(parsed.computeReplayGain, isFalse);
    expect(parsed.uploadFolder, '/srv/uploads');
    expect(parsed.logLevel, 'debug');
    expect(OnzokuRuntimeSettings.fromJson(parsed.toJson()), parsed);
    expect(OnzokuRuntimeSettings.fromJson(const {}).publicUrl, '');

    const srv = ServerConfig(
      id: 'srv-settings',
      name: 'Onzoku',
      baseUrl: 'http://localhost:4500',
      authMode: AuthMode.apiKey,
      credential: 'k',
      isActive: true,
      isAdmin: true,
    );
    Map<String, dynamic>? posted;
    final client = SubsonicClient(
      srv,
      httpClient: MockClient((req) async {
        if (req.url.path.endsWith('/rest/onzoku/settings')) {
          if (req.method == 'POST') {
            posted = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(jsonEncode({'settings': posted}), 200);
          }
          return http.Response(
            jsonEncode({'settings': parsed.toJson()}),
            200,
          );
        }
        return http.Response('{"subsonic-response":{"status":"ok"}}', 200);
      }),
    );

    final fetched = await client.getOnzokuSettings();
    expect(fetched, parsed);

    final updated = await client.updateOnzokuSettings(
      fetched.copyWith(
        publicUrl: 'https://radio.example.org',
        logLevel: 'warn',
        federationCacheMB: 512,
      ),
    );
    expect(posted?['publicUrl'], 'https://radio.example.org');
    expect(posted?['logLevel'], 'warn');
    expect(posted?['federationCacheMB'], 512);
    expect(updated.publicUrl, 'https://radio.example.org');
    expect(updated.logLevel, 'warn');
    expect(updated.federationCacheMB, 512);
  });

  testWidgets('SettingsScreen adapts between desktop two-pane and mobile flat list', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    // Wide desktop (>= 840px): shows two-pane category rail + right content pane.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings-desktop-rail')), findsOneWidget);
    expect(find.byKey(const Key('settings-desktop-content')), findsOneWidget);
    await tester.tap(find.text('Playback & Audio'));
    await tester.pumpAndSettle();
    expect(find.text('Streaming quality'), findsOneWidget);

    // Compact mobile (< 840px): drops rail and renders Category Hub.
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-desktop-rail')), findsNothing);
    expect(find.text('Server & Account'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Playback & Audio'), findsOneWidget);
  });
}
