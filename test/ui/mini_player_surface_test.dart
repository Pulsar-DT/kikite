import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/shell.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/desktop/window_controls.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/mini_player_surface.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

const _windowChannel = MethodChannel('kikite/window');

const _track1 = Track(
  id: 'tr-1',
  title: 'Midnight Telemetry',
  artist: 'Analog Drift',
  album: 'Signal Path',
  duration: 214,
);

const _track2 = Track(
  id: 'tr-2',
  title: 'Glass Horizon',
  artist: 'Analog Drift',
  album: 'Signal Path',
  duration: 189,
);

const _track3 = Track(
  id: 'tr-3',
  title: 'Last Train to Shibuya',
  artist: 'City Pop Ensemble',
  album: 'Neon Reflections',
  duration: 245,
);

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

Future<AppDatabase> _seedDb() async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

ProviderContainer _createContainer({
  required FakePlayerService fakePlayer,
  AppDatabase? db,
}) {
  final container = ProviderContainer(
    overrides: [
      if (db != null) appDatabaseProvider.overrideWithValue(db),
      playerServiceProvider.overrideWithValue(fakePlayer),
    ],
  );
  container.read(playbackProvider.notifier).state =
      container.read(playbackProvider).copyWith(
        queue: const QueueState(
          items: [
            QueueItem(uid: 'q1', track: _track1),
            QueueItem(uid: 'q2', track: _track2),
            QueueItem(uid: 'q3', track: _track3),
          ],
          currentIndex: 0,
        ),
        playing: false,
        position: const Duration(seconds: 42),
        duration: const Duration(seconds: 214),
        volume: 0.8,
      );
  return container;
}

Widget _wrapApp(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> windowCalls;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    windowCalls = <MethodCall>[];
    DesktopWindow.miniPlayerModeNotifier.value = false;
    DesktopWindow.alwaysOnTopNotifier.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, (call) async {
          windowCalls.add(call);
          return true;
        });
  });

  tearDown(() {
    DesktopWindow.miniPlayerModeNotifier.value = false;
    DesktopWindow.alwaysOnTopNotifier.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, null);
  });

  testWidgets(
    'MiniPlayerSurface renders cleanly at 340x480 without overflow and shows controls',
    (tester) async {
      tester.view.physicalSize = const Size(340, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakePlayerService();
      addTearDown(fake.dispose);
      final container = _createContainer(fakePlayer: fake);
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrapApp(container, const MiniPlayerSurface()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('mini_player_surface')), findsOneWidget);
      expect(find.text('Midnight Telemetry'), findsAtLeastNWidgets(1));
      expect(find.text('Analog Drift'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('mini_player_play_pause_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mini_player_prev_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mini_player_next_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mini_player_seek_slider')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mini_player_favorite_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mini_player_pin_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mini_player_exit_button')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'MiniPlayerSurface renders cleanly at 320x200 and 300x180 without overflow',
    (tester) async {
      final fake = FakePlayerService();
      addTearDown(fake.dispose);
      final container = _createContainer(fakePlayer: fake);
      addTearDown(container.dispose);

      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in const [Size(320, 200), Size(300, 180)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(_wrapApp(container, const MiniPlayerSurface()));
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          tester.takeException(),
          isNull,
          reason: 'Expected zero overflow at ${size.width}x${size.height}',
        );
        expect(find.text('Midnight Telemetry'), findsAtLeastNWidgets(1));
        expect(
          find.byKey(const ValueKey('mini_player_play_pause_button')),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'MiniPlayerSurface responds to play/pause, next, previous, and Up Next drawer',
    (tester) async {
      tester.view.physicalSize = const Size(340, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);
      final container = _createContainer(fakePlayer: fake, db: db);
      addTearDown(container.dispose);

      // Ensure active server is hydrated before invoking playTracks.
      container.read(serversProvider.notifier).state =
          container.read(serversProvider).copyWith(
            servers: const [_testServer],
            activeServer: _testServer,
            loaded: true,
            reachable: true,
          );

      // Start playback via controller so FakePlayerService has the live queue.
      await container
          .read(playbackControllerProvider)
          .playTracks(const [_track1, _track2, _track3], startIndex: 0);

      await tester.pumpWidget(_wrapApp(container, const MiniPlayerSurface()));
      await tester.pump(const Duration(milliseconds: 150));

      expect(container.read(playbackProvider).playing, isTrue);
      expect(container.read(playbackProvider).currentTrack?.id, 'tr-1');

      // Pause
      await tester.tap(
        find.byKey(const ValueKey('mini_player_play_pause_button')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(container.read(playbackProvider).playing, isFalse);

      // Resume
      await tester.tap(
        find.byKey(const ValueKey('mini_player_play_pause_button')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(container.read(playbackProvider).playing, isTrue);

      // Next track
      await tester.tap(find.byKey(const ValueKey('mini_player_next_button')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(container.read(playbackProvider).currentTrack?.id, 'tr-2');
      expect(find.text('Glass Horizon'), findsAtLeastNWidgets(1));

      // Previous track (position is 0 so goes back to tr-1)
      await tester.tap(find.byKey(const ValueKey('mini_player_prev_button')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(container.read(playbackProvider).currentTrack?.id, 'tr-1');
      expect(find.text('Midnight Telemetry'), findsAtLeastNWidgets(1));

      // Open Up Next drawer and tap track 3
      await tester.tap(find.byKey(const ValueKey('mini_player_queue_button')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const ValueKey('mini_player_up_next_drawer')),
        findsOneWidget,
      );
      expect(find.text('Last Train to Shibuya'), findsOneWidget);

      await tester.tap(find.text('Last Train to Shibuya'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(container.read(playbackProvider).currentTrack?.id, 'tr-3');
    },
  );

  testWidgets(
    'MiniPlayerSurface toggles always-on-top pin and exits mini-player mode cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(340, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await DesktopWindow.setMiniPlayerMode(true);
      windowCalls.clear();

      final fake = FakePlayerService();
      addTearDown(fake.dispose);
      final container = _createContainer(fakePlayer: fake);
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrapApp(container, const MiniPlayerSurface()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(DesktopWindow.isMiniPlayerMode, isTrue);
      expect(DesktopWindow.isAlwaysOnTop, isTrue);

      // Toggle pin off
      await tester.tap(find.byKey(const ValueKey('mini_player_pin_button')));
      await tester.pump();
      expect(DesktopWindow.isAlwaysOnTop, isFalse);
      if (DesktopWindow.isSupported) {
        expect(
          windowCalls.any(
            (c) => c.method == 'setAlwaysOnTop' && c.arguments == false,
          ),
          isTrue,
        );
      }

      // Exit mini-player mode
      windowCalls.clear();
      await tester.tap(find.byKey(const ValueKey('mini_player_exit_button')));
      await tester.pump();
      expect(DesktopWindow.isMiniPlayerMode, isFalse);
      if (DesktopWindow.isSupported) {
        expect(
          windowCalls.any(
            (c) => c.method == 'setMiniPlayerMode' && c.arguments == false,
          ),
          isTrue,
        );
      }
    },
  );

  testWidgets(
    'AppShell swaps to MiniPlayerSurface on miniPlayerModeNotifier and restores cleanly without losing state',
    (tester) async {
      if (!DesktopWindow.isSupported) return;

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakePlayerService();
      addTearDown(fake.dispose);
      final container = _createContainer(fakePlayer: fake);
      addTearDown(container.dispose);

      final childKey = GlobalKey<_StatefulTestChildState>();

      await tester.pumpWidget(
        _wrapApp(
          container,
          AppShell(
            location: '/',
            child: _StatefulTestChild(key: childKey),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.byType(MiniPlayerBar), findsOneWidget);
      expect(find.byType(MiniPlayerSurface), findsNothing);
      expect(childKey.currentState?.counter, 0);
      childKey.currentState?.increment();
      await tester.pump();
      expect(childKey.currentState?.counter, 1);

      // Enter mini-player mode and shrink window to 340x480.
      tester.view.physicalSize = const Size(340, 480);
      await DesktopWindow.setMiniPlayerMode(true);
      await tester.pump(const Duration(milliseconds: 150));

      expect(tester.takeException(), isNull);
      expect(find.byType(MiniPlayerSurface), findsOneWidget);
      expect(find.byType(MiniPlayerBar), findsNothing);
      // Playback state is preserved.
      expect(container.read(playbackProvider).currentTrack?.id, 'tr-1');

      // Exit mini-player mode via the Exit button and restore window size.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.tap(find.byKey(const ValueKey('mini_player_exit_button')));
      await tester.pump(const Duration(milliseconds: 150));

      expect(tester.takeException(), isNull);
      expect(find.byType(MiniPlayerSurface), findsNothing);
      expect(find.byType(MiniPlayerBar), findsOneWidget);
      // Child state (representing active route / nav stack) was preserved!
      expect(childKey.currentState?.counter, 1);
      expect(container.read(playbackProvider).currentTrack?.id, 'tr-1');
    },
  );
}

class _StatefulTestChild extends StatefulWidget {
  const _StatefulTestChild({super.key});

  @override
  State<_StatefulTestChild> createState() => _StatefulTestChildState();
}

class _StatefulTestChildState extends State<_StatefulTestChild> {
  int counter = 0;

  void increment() => setState(() => counter++);

  @override
  Widget build(BuildContext context) {
    return Center(child: Text('Child counter: $counter'));
  }
}
