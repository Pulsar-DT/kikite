import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/desktop/window_controls.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/shared/desktop_window_chrome.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _windowChannel = MethodChannel('kikite/window');

const _testTrack = Track(
  id: 'track-1',
  title: 'Frameless Test Track',
  artist: 'Desktop Artist',
  album: 'Window Album',
  duration: 210,
);

ProviderContainer _createContainer({
  required bool customTitleBar,
  String layout = 'immersive',
  PlayerSurfaceMode surface = PlayerSurfaceMode.expanded,
}) {
  final fakePlayer = FakePlayerService();
  final container = ProviderContainer(
    overrides: [
      playerServiceProvider.overrideWithValue(fakePlayer),
    ],
  );
  container.read(playbackProvider.notifier).state =
      container.read(playbackProvider).copyWith(
            queue: const QueueState(
              items: [QueueItem(uid: 'q1', track: _testTrack)],
              currentIndex: 0,
            ),
          );
  container.read(settingsProvider.notifier).state = container
      .read(settingsProvider)
      .copyWith(
        desktopCustomTitleBar: customTitleBar,
        expandedPlayerLayout: layout,
      );
  container.read(playerSurfaceProvider.notifier).state = surface;
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> windowCalls;
  late bool fakeMaximized;

  setUp(() {
    windowCalls = <String>[];
    fakeMaximized = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, (call) async {
          windowCalls.add(call.method);
          switch (call.method) {
            case 'isMaximized':
              return fakeMaximized;
            case 'toggleMaximize':
              fakeMaximized = !fakeMaximized;
              return fakeMaximized;
            default:
              return true;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, null);
  });

  testWidgets(
    'ExpandedPlayerOverlay shows draggable titlebar and window controls when desktopCustomTitleBar is enabled',
    (tester) async {
      if (!DesktopWindow.isSupported) return;

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = _createContainer(customTitleBar: true);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const ExpandedPlayerOverlay(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dragArea = find.byKey(const ValueKey('desktop_window_drag_area'));
      expect(dragArea, findsOneWidget);
      expect(find.byType(DesktopWindowButtons), findsOneWidget);
      expect(
        find.byKey(const ValueKey('desktop_window_minimize')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop_window_maximize')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop_window_close')),
        findsOneWidget,
      );

      // Drag on empty header space -> invokes native startDrag.
      final headerRect = tester.getRect(dragArea);
      final emptyHeaderPoint = Offset(
        headerRect.left + headerRect.width * 0.25,
        headerRect.center.dy,
      );
      await tester.dragFrom(emptyHeaderPoint, const Offset(40, 20));
      await tester.pump(const Duration(milliseconds: 100));
      expect(windowCalls, contains('startDrag'));

      // Double-tap on empty header space -> invokes native toggleMaximize.
      windowCalls.clear();
      await tester.tapAt(emptyHeaderPoint);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(emptyHeaderPoint);
      await tester.pump(const Duration(milliseconds: 100));
      expect(windowCalls, contains('toggleMaximize'));

      // Fitts's Law: Close button is flush to top-right corner and full titlebar height.
      final closeFinder = find.byKey(const ValueKey('desktop_window_close'));
      final closeRect = tester.getRect(closeFinder);
      expect(closeRect.top, 0.0);
      expect(closeRect.right, 1280.0);
      expect(closeRect.height, headerRect.height);

      // Window control buttons invoke minimize / toggleMaximize / close immediately.
      windowCalls.clear();
      await tester.tap(find.byKey(const ValueKey('desktop_window_minimize')));
      await tester.pump();
      expect(windowCalls, contains('minimize'));

      await tester.tap(find.byKey(const ValueKey('desktop_window_maximize')));
      await tester.pump();
      expect(windowCalls, contains('toggleMaximize'));

      // Tapping the very top-right corner pixel invokes close.
      await tester.tapAt(const Offset(1279.5, 0.5));
      await tester.pump();
      expect(windowCalls, contains('close'));

      // Existing header controls remain clickable (collapse button).
      await tester.tap(find.byTooltip('Collapse player (Esc)'));
      await tester.pumpAndSettle();
      expect(container.read(playerSurfaceProvider), PlayerSurfaceMode.mini);
    },
  );

  testWidgets(
    'ExpandedPlayerOverlay omits window controls when desktopCustomTitleBar is false or in fullscreen',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Disabled setting.
      final containerOff = _createContainer(customTitleBar: false);
      addTearDown(containerOff.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: containerOff,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const ExpandedPlayerOverlay(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop_window_drag_area')),
        findsNothing,
      );
      expect(find.byType(DesktopWindowButtons), findsNothing);

      // Enabled setting, but fullscreen mode.
      final containerFs = _createContainer(
        customTitleBar: true,
        surface: PlayerSurfaceMode.fullscreen,
      );
      addTearDown(containerFs.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: containerFs,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const ExpandedPlayerOverlay(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop_window_drag_area')),
        findsNothing,
      );
      expect(find.byType(DesktopWindowButtons), findsNothing);
    },
  );

  testWidgets(
    'ExpandedPlayerOverlay with modular layout renders single header drag area & window controls',
    (tester) async {
      if (!DesktopWindow.isSupported) return;

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = _createContainer(
        customTitleBar: true,
        layout: 'streamline',
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const ExpandedPlayerOverlay(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop_window_drag_area')),
        findsOneWidget,
      );
      expect(find.byType(DesktopWindowButtons), findsOneWidget);
    },
  );

  testWidgets(
    'ModularWorkspaceScreen editor mode and live preview include drag area & window controls',
    (tester) async {
      if (!DesktopWindow.isSupported) return;

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = _createContainer(customTitleBar: true);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const ModularWorkspaceScreen(initialEditMode: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop_window_drag_area')),
        findsOneWidget,
      );
      expect(find.byType(DesktopWindowButtons), findsOneWidget);
      final editorCloseRect = tester.getRect(
        find.byKey(const ValueKey('desktop_window_close')),
      );
      expect(editorCloseRect.top, 0.0);
      expect(editorCloseRect.right, 1280.0);

      // Enter Live Preview mode — top drag strip and window buttons remain available.
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();

      expect(find.text('Exit Preview'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('desktop_window_drag_area')),
        findsOneWidget,
      );
      expect(find.byType(DesktopWindowButtons), findsOneWidget);
      final previewCloseRect = tester.getRect(
        find.byKey(const ValueKey('desktop_window_close')),
      );
      expect(previewCloseRect.top, 0.0);
      expect(previewCloseRect.right, 1280.0);
    },
  );

  testWidgets(
    'ModularWorkspaceScreen standalone live player mode includes top drag strip & window controls',
    (tester) async {
      if (!DesktopWindow.isSupported) return;

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = _createContainer(
        customTitleBar: true,
        layout: 'streamline',
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: ModularWorkspaceScreen(embeddedInPlayer: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop_window_drag_area')),
        findsOneWidget,
      );
      expect(find.byType(DesktopWindowButtons), findsOneWidget);
      final standaloneCloseRect = tester.getRect(
        find.byKey(const ValueKey('desktop_window_close')),
      );
      expect(standaloneCloseRect.top, 0.0);
      expect(standaloneCloseRect.right, 1280.0);
      expect(standaloneCloseRect.height, 36.0);
    },
  );
}
