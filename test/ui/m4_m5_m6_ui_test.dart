import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/downloads/downloads_screen.dart';
import 'package:kikite/features/player/cast_sheet.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

class _TestCastBridge implements CastBridge {
  final devicesCtrl = StreamController<List<CastDeviceInfo>>.broadcast();
  final sessionCtrl = StreamController<CastSessionSnapshot>.broadcast();
  final mediaCtrl = StreamController<CastMediaStatusSnapshot?>.broadcast();
  final posCtrl = StreamController<Duration>.broadcast();
  bool startedDiscovery = false;

  @override
  bool get isSupported => true;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => devicesCtrl.stream;

  @override
  Stream<CastSessionSnapshot> get sessionStream => sessionCtrl.stream;

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream => mediaCtrl.stream;

  @override
  Stream<Duration> get positionStream => posCtrl.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {
    startedDiscovery = true;
    devicesCtrl.add(const [
      CastDeviceInfo(
        id: 'chromecast-1',
        name: 'Kitchen Speaker',
        modelName: 'Nest Mini',
      ),
    ]);
  }

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> connect(CastDeviceInfo device) async {
    sessionCtrl.add(
      CastSessionSnapshot(phase: CastConnectionPhase.connected, device: device),
    );
    return true;
  }

  @override
  Future<void> disconnect({bool stopCasting = true}) async {}

  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<void> jumpToItemAt(int index) async {}

  @override
  Future<void> setVolume(double volume01) async {}

  @override
  Future<void> dispose() async {
    await devicesCtrl.close();
    await sessionCtrl.close();
    await mediaCtrl.close();
    await posCtrl.close();
  }
}

void main() {
  testWidgets('DownloadsScreen renders storage cap controls and tabs', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await db.upsertServer(
        const ServerConfig(
          id: 's1',
          name: 'Home',
          baseUrl: 'http://127.0.0.1:4500',
          authMode: AuthMode.apiKey,
          credential: 'k1',
          isActive: true,
        ),
      );
      await db.upsertDownloadContainer(
        DownloadContainersCompanion.insert(
          serverId: 's1',
          containerType: 'album',
          containerId: 'al-1',
          title: 'Offline Album',
          subtitle: const Value('Offline Artist'),
        ),
      );
    });
    final fakePlayer = FakePlayerService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const Scaffold(body: DownloadsScreen()),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Mobile/compact width omits the duplicate "Downloads" heading (shown in AppBar).
    expect(find.text('Downloads'), findsNothing);
    expect(find.textContaining('Cap: 4 GB'), findsOneWidget);
    expect(find.text('Albums (1)'), findsOneWidget);
    expect(find.text('Offline Album'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(fakePlayer.dispose);
    await tester.runAsync(db.close);
  });

  testWidgets('showCastSheet discovers devices and triggers Cast handoff', (
    tester,
  ) async {
    final bridge = _TestCastBridge();
    final db = AppDatabase(NativeDatabase.memory());
    final fakePlayer = FakePlayerService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          castBridgeProvider.overrideWithValue(bridge),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () => showCastSheet(context, ref),
                  child: const Text('Open Cast'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open Cast'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 50));

    expect(bridge.startedDiscovery, isTrue);
    expect(find.text('Cast to device'), findsOneWidget);
    expect(find.text('Kitchen Speaker'), findsOneWidget);
    expect(find.text('Nest Mini'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(bridge.dispose);
    await tester.runAsync(fakePlayer.dispose);
    await tester.runAsync(db.close);
  });

  testWidgets('QueueTrackPager slides adjacent track on swipe and Next', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    const srv = ServerConfig(
      id: 's1',
      name: 'Home',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      credential: 'k1',
      isActive: true,
    );
    final fakePlayer = FakePlayerService();
    const tracks = [
      Track(id: 'tr-1', title: 'First Song', artist: 'Artist One'),
      Track(id: 'tr-2', title: 'Second Song', artist: 'Artist Two'),
      Track(id: 'tr-3', title: 'Third Song', artist: 'Artist Three'),
    ];

    late PlaybackController ctrl;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          activeServerProvider.overrideWithValue(srv),
          subsonicClientProvider.overrideWithValue(null),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                ctrl = ref.read(playbackControllerProvider);
                return SizedBox(
                  width: 320,
                  height: 160,
                  child: QueueTrackPager(
                    itemBuilder: (_, item) => Center(child: Text(item.track.title)),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.runAsync(() => ctrl.playTracks(tracks));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('First Song'), findsOneWidget);

    // Swipe left to advance to Second Song cleanly.
    await tester.drag(find.byType(PageView), const Offset(-260, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Second Song'), findsOneWidget);
    expect(fakePlayer.currentIndex, 1);

    // Programmatic Next animates Third Song in cleanly.
    await tester.runAsync(() => ctrl.next());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Third Song'), findsOneWidget);
    expect(fakePlayer.currentIndex, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(fakePlayer.dispose);
    await tester.runAsync(db.close);
  });

  testWidgets(
    'QueueTrackPager does not ghost-swipe or rewind when TickerMode resumes after multi-skip',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      const srv = ServerConfig(
        id: 's1',
        name: 'Home',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
        isActive: true,
      );
      final fakePlayer = FakePlayerService();
      const tracks = [
        Track(id: 'tr-1', title: 'First Song', artist: 'Artist One'),
        Track(id: 'tr-2', title: 'Second Song', artist: 'Artist Two'),
        Track(id: 'tr-3', title: 'Third Song', artist: 'Artist Three'),
      ];

      final tickerEnabled = ValueNotifier<bool>(true);
      addTearDown(tickerEnabled.dispose);
      late PlaybackController ctrl;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(null),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: ValueListenableBuilder<bool>(
              valueListenable: tickerEnabled,
              builder: (_, enabled, _) => TickerMode(
                enabled: enabled,
                child: Scaffold(
                  body: Consumer(
                    builder: (context, ref, _) {
                      ctrl = ref.read(playbackControllerProvider);
                      return SizedBox(
                        width: 320,
                        height: 160,
                        child: QueueTrackPager(
                          itemBuilder: (_, item) =>
                              Center(child: Text(item.track.title)),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.runAsync(() => ctrl.playTracks(tracks));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('First Song'), findsOneWidget);

      // Simulate ExpandedPlayerOverlay opening (MiniPlayerCard TickerMode off).
      tickerEnabled.value = false;
      await tester.pump();

      // Advance twice while paused behind the overlay.
      await tester.runAsync(() => ctrl.next());
      await tester.pump();
      await tester.runAsync(() => ctrl.next());
      await tester.pump();
      expect(fakePlayer.currentIndex, 2);

      // Exit overlay (TickerMode resumes): must stay on Third Song (no rewind to Second Song).
      tickerEnabled.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Third Song'), findsOneWidget);
      expect(fakePlayer.currentIndex, 2);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(fakePlayer.dispose);
      await tester.runAsync(db.close);
    },
  );

  testWidgets(
    'Progress sliders and mini progress strip display buffered cache ahead of position',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      const srv = ServerConfig(
        id: 's1',
        name: 'Home',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
        isActive: true,
      );
      final fakePlayer = FakePlayerService();
      const tracks = [
        Track(
          id: 'tr-1',
          title: 'Buffered Track',
          artist: 'Artist',
          duration: 100,
        ),
      ];

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      late PlaybackController ctrl;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(null),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  ctrl = ref.read(playbackControllerProvider);
                  return const Column(
                    children: [
                      MiniPlayerCard(),
                      MiniPlayerBar(),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.runAsync(() => ctrl.playTracks(tracks));
      fakePlayer.simulateDuration(const Duration(seconds: 100));
      fakePlayer.simulatePosition(const Duration(seconds: 20));
      fakePlayer.simulateBuffer(const Duration(seconds: 65));
      await tester.pump();
      await tester.pump();

      final seekSlider = tester
          .widgetList<Slider>(find.byType(Slider))
          .firstWhere((s) => (s.max - 100.0).abs() < 0.01);
      expect(seekSlider.value, closeTo(20.0, 0.5));
      expect(seekSlider.secondaryTrackValue, closeTo(65.0, 0.5));

      final widths = tester
          .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
          .map((w) => w.widthFactor)
          .whereType<double>()
          .toList();
      expect(widths, containsAll(<double>[0.2, 0.65]));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(fakePlayer.dispose);
      await tester.runAsync(db.close);
    },
  );
}
