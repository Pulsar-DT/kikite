import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/main.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(
    const ServerConfig(
      id: 'srv-1',
      name: 'Onzoku',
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
      duration: 191,
      track: 1,
      suffix: 'flac',
    ),
    Track(
      id: 'tr-2',
      title: 'Neon Highway',
      artist: 'Cassette Summer',
      album: 'Night Roads',
      albumId: 'alb-1',
      duration: 215,
      track: 2,
      suffix: 'flac',
    ),
  ],
);

void main() {
  testWidgets(
    'Desktop: tap-to-play, inline quality chip, split expanded player & F cycle',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWithBuild(
              (_, _) => const HomeFeedData(recent: [_sampleAlbum]),
            ),
            albumDetailProvider('alb-1').overrideWith(
              (_) async => const AlbumDetailBundle(
                album: _sampleAlbum,
                info: AlbumInfo(),
              ),
            ),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Night Roads').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Static Bloom').first);
      await _pumpFrames(tester);

      expect(fake.openPlaylistCount, 1);
      expect(fake.playing, isTrue);

      expect(find.byType(MiniPlayerBar), findsOneWidget);
      expect(find.byType(QualityChip), findsOneWidget);
      expect(find.text('MAX'), findsOneWidget);

      await tester.tap(find.byType(QualityChip));
      await _pumpFrames(tester);
      expect(find.text('Streaming quality'), findsOneWidget);
      await tester.tap(find.text('High · 320 MP3'));
      await _pumpFrames(tester);
      expect(fake.openPlaylistCount, 1);

      final windowCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('kikite/window'),
        (call) async {
          windowCalls.add(call);
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('kikite/window'),
          null,
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await _pumpFrames(tester);
      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);
      expect(find.text('NOW PLAYING'), findsOneWidget);
      expect(find.text('Queue (2)'), findsOneWidget);
      expect(find.text('Lyrics'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await _pumpFrames(tester);
      expect(find.byIcon(LucideIcons.minimize2), findsOneWidget);
      expect(windowCalls.last.method, 'setFullscreen');
      expect(windowCalls.last.arguments, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await _pumpFrames(tester);
      expect(find.byType(ExpandedPlayerOverlay), findsNothing);
      expect(windowCalls.last.method, 'setFullscreen');
      expect(windowCalls.last.arguments, isFalse);
    },
  );

  testWidgets(
    'Compact: MiniPlayerCard keeps play button & opens full-screen Queue overlay',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWithBuild(
              (_, _) => const HomeFeedData(recent: [_sampleAlbum]),
            ),
            albumDetailProvider('alb-1').overrideWith(
              (_) async => const AlbumDetailBundle(
                album: _sampleAlbum,
                info: AlbumInfo(),
              ),
            ),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Night Roads').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play').first);
      await _pumpFrames(tester);

      expect(find.byType(MiniPlayerCard), findsOneWidget);
      expect(find.byType(QualityChip), findsOneWidget);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

      await tester.tap(find.byType(MiniPlayerCard));
      await _pumpFrames(tester);
      expect(find.text('NOW PLAYING'), findsOneWidget);
      expect(find.byTooltip('Queue (2)'), findsOneWidget);
      expect(find.byTooltip('Lyrics'), findsOneWidget);
      expect(find.byTooltip('Cast'), findsNothing);
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(find.byIcon(LucideIcons.maximize2), findsNothing);
      expect(find.byIcon(LucideIcons.minimize2), findsNothing);

      await tester.tap(find.byTooltip('Queue (2)'));
      await _pumpFrames(tester);
      expect(find.byType(QueuePanel), findsOneWidget);
      expect(find.text('Play queue'), findsOneWidget);
      final queueMenu = find.descendant(
        of: find.byType(QueuePanel),
        matching: find.byType(PopupMenuButton<String>),
      );
      expect(queueMenu, findsOneWidget);
      await tester.tap(queueMenu);
      await _pumpFrames(tester);
      expect(find.text('Clear up next'), findsOneWidget);
      // Dismiss popup menu
      await tester.tapAt(const Offset(10, 10));
      await _pumpFrames(tester);
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.text('Neon Highway'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('MarqueeText stays static when short and scrolls when overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 140,
            child: Column(
              children: [
                MarqueeText('Short'),
                MarqueeText(
                  'VOGUE (feat. Tame Impala & FKA Twigs) - Extended Album Version',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ClipRect), findsOneWidget);
    expect(find.text('Short'), findsOneWidget);
  });

  testWidgets('Full-bleed AmbienceBackdrop renders across Blur, Gradient, Solid', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final fake = FakePlayerService();
    addTearDown(fake.dispose);

    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const palette = AmbiencePalette(
      Color(0xFF1F4B6E),
      Color(0xFF6B2D5C),
      imageUrl: 'mock://cover',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          playerAmbiencePaletteProvider.overrideWith((_) async => palette),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const SizedBox(
            width: 1280,
            height: 720,
            child: AmbienceBackdrop(
              style: AmbienceStyle.blur,
              palette: palette,
              isDesktop: true,
              fullBleed: true,
              child: Center(child: Text('Player Content')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(AmbienceBackdrop)),
      const Size(1280, 720),
    );
    expect(find.text('Player Content'), findsOneWidget);
  });

  testWidgets(
    'Desktop: context menu opens at clicked AlbumCard X (no sidebar offset) & queue context menu + inline quality chip',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const album = Album(
        id: 'alb-ctx',
        name: 'NITROUS',
        artist: 'Don Toliver',
        year: 2026,
        songs: [
          Track(
            id: 'tr-c1',
            title: 'CENTERSTAGE',
            artist: 'Don Toliver',
            album: 'NITROUS',
            albumId: 'alb-ctx',
            duration: 145,
            track: 1,
            suffix: 'flac',
            bitRate: 1024,
          ),
          Track(
            id: 'tr-c2',
            title: 'VOGUE',
            artist: 'Don Toliver',
            album: 'NITROUS',
            albumId: 'alb-ctx',
            duration: 187,
            track: 2,
            suffix: 'flac',
            bitRate: 980,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWithBuild(
              (_, _) => const HomeFeedData(
                recent: [album],
              ),
            ),
            albumDetailProvider('alb-ctx').overrideWith(
              (_) async => const AlbumDetailBundle(
                album: album,
                info: AlbumInfo(),
              ),
            ),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      final cardFinder = find.byType(AlbumCard).first;
      await tester.ensureVisible(cardFinder);
      await tester.pumpAndSettle();
      final cardCenter = tester.getCenter(cardFinder);
      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.addPointer(location: cardCenter);
      await gesture.down(cardCenter);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Go to album'), findsOneWidget);
      final menuPos = tester.getTopLeft(find.text('Go to album'));
      expect((menuPos.dx - cardCenter.dx).abs(), lessThan(180));
      await gesture.removePointer();

      await tester.tap(
        find.descendant(
          of: find.byType(PopupMenuItem<String>),
          matching: find.text('Play'),
        ),
      );
      await _pumpFrames(tester);
      await tester.tap(find.text('CENTERSTAGE'));
      await _pumpFrames(tester);
      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);

      final specsFinder = find.descendant(
        of: find.byType(ExpandedPlayerOverlay),
        matching: find.textContaining('FLAC'),
      );
      expect(specsFinder, findsOneWidget);
      await tester.tap(specsFinder);
      await _pumpFrames(tester);
      expect(find.textContaining('Direct Stream · FLAC · 1024 kbps'), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.x).last);
      await _pumpFrames(tester);

      await tester.tap(find.text('Queue (2)'));
      await _pumpFrames(tester);

      final queueItemFinder = find.text('VOGUE').last;
      final queueCenter = tester.getCenter(queueItemFinder);
      final qGesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await qGesture.addPointer(location: queueCenter);
      await qGesture.down(queueCenter);
      await qGesture.up();
      await _pumpFrames(tester);
      await qGesture.removePointer();

      expect(find.text('Play now'), findsOneWidget);
      expect(find.text('Play next'), findsOneWidget);
      expect(find.text('Remove from queue'), findsOneWidget);
      expect(find.text('Go to album'), findsOneWidget);
    },
  );

  testWidgets(
    'Mobile MiniPlayerCard: swipe down stops playback, clears queue & hides card without toast, respects setting',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(400, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWithBuild(
              (_, _) => const HomeFeedData(recent: [_sampleAlbum]),
            ),
            albumDetailProvider('alb-1').overrideWith(
              (_) async => const AlbumDetailBundle(
                album: _sampleAlbum,
                info: AlbumInfo(),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, child) {
              container = ProviderScope.containerOf(context);
              return child!;
            },
            child: const KikiteApp(enableSplash: false),
          ),
        ),
      );
      await _pumpFrames(tester);

      // Mini player card stays hidden while the queue is empty.
      final miniCard = find.byKey(const Key('mini-player-card-swipe-dismiss'));
      expect(miniCard, findsNothing);

      // Start playing two tracks.
      await container
          .read(playbackControllerProvider)
          .playTracks(_sampleAlbum.songs);
      await _pumpFrames(tester);
      expect(container.read(playbackProvider).queue.items.length, 2);
      expect(container.read(playbackProvider).playing, isTrue);

      // Swipe down on the mobile mini player card past the dismiss threshold.
      expect(miniCard, findsOneWidget);
      await tester.drag(miniCard, const Offset(0, 56));
      await _pumpFrames(tester);

      expect(container.read(playbackProvider).queue.items, isEmpty);
      expect(container.read(playbackProvider).playing, isFalse);
      expect(miniCard, findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      // Starting playback again brings the mini player card back.
      await container
          .read(playbackControllerProvider)
          .playTracks(_sampleAlbum.songs);
      await _pumpFrames(tester);
      expect(container.read(playbackProvider).queue.items.length, 2);
      expect(miniCard, findsOneWidget);

      // Disabling the setting prevents swipe-down from clearing the queue.
      await container
          .read(settingsProvider.notifier)
          .setMiniPlayerSwipeDownToDismiss(false);
      await _pumpFrames(tester);

      await tester.drag(miniCard, const Offset(0, 56));
      await _pumpFrames(tester);
      expect(container.read(playbackProvider).queue.items.length, 2);
      expect(miniCard, findsOneWidget);
    },
  );

  testWidgets(
    'Desktop MiniPlayerBar: hidden when queue is empty, hides silently on swipe-down dismiss, reappears on playback',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWithBuild(
              (_, _) => const HomeFeedData(recent: [_sampleAlbum]),
            ),
            albumDetailProvider('alb-1').overrideWith(
              (_) async => const AlbumDetailBundle(
                album: _sampleAlbum,
                info: AlbumInfo(),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, child) {
              container = ProviderScope.containerOf(context);
              return child!;
            },
            child: const KikiteApp(enableSplash: false),
          ),
        ),
      );
      await _pumpFrames(tester);

      final miniBar = find.byKey(const Key('mini-player-bar-swipe-dismiss'));
      expect(miniBar, findsNothing);

      // Start playback -> mini player bar appears.
      await container
          .read(playbackControllerProvider)
          .playTracks(_sampleAlbum.songs);
      await _pumpFrames(tester);
      expect(miniBar, findsOneWidget);

      // Swipe down -> stops playback, clears queue, hides bar with no toast.
      await tester.drag(miniBar, const Offset(0, 56));
      await _pumpFrames(tester);
      expect(container.read(playbackProvider).queue.items, isEmpty);
      expect(container.read(playbackProvider).playing, isFalse);
      expect(miniBar, findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      // Starting playback again brings the bar back.
      await container
          .read(playbackControllerProvider)
          .playTracks(_sampleAlbum.songs);
      await _pumpFrames(tester);
      expect(container.read(playbackProvider).queue.items.length, 2);
      expect(miniBar, findsOneWidget);
    },
  );
}
