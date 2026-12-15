import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testTrack = Track(
  id: 's1',
  title: 'Test Track',
  artist: 'Test Artist',
  album: 'Test Album',
  duration: 180,
);

ProviderContainer _createTestContainer({required String layout}) {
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
      .copyWith(expandedPlayerLayout: layout);
  return container;
}

void main() {
  testWidgets(
    'Modular layout (streamline): back-swipe pops swapped layout stack then closes player',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navKey = GlobalKey<NavigatorState>();
      final router = GoRouter(
        navigatorKey: navKey,
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('HOME_SCREEN')),
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = _createTestContainer(layout: 'streamline');
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Push ExpandedPlayerOverlay the same way main.dart does.
      navKey.currentState!.push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) =>
              const RepaintBoundary(child: ExpandedPlayerOverlay()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);
      expect(find.text('Lyrics'), findsOneWidget);

      // Tap the Lyrics layoutSwitch button.
      await tester.tap(find.text('Lyrics'));
      await tester.pumpAndSettle();

      // First Android back swipe pops the swapped layout stack.
      final handled = await WidgetsBinding.instance.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isTrue);
      expect(
        find.byType(ExpandedPlayerOverlay),
        findsOneWidget,
        reason:
            'First back swipe should return to primary layout, not close player',
      );

      // Second back swipe closes ExpandedPlayerOverlay.
      await WidgetsBinding.instance.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ExpandedPlayerOverlay), findsNothing);
      expect(find.text('HOME_SCREEN'), findsOneWidget);
    },
  );

  testWidgets(
    'Compact non-modular layout (immersive): back-swipe closes Lyrics/Queue section then closes player',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navKey = GlobalKey<NavigatorState>();
      final router = GoRouter(
        navigatorKey: navKey,
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('HOME_SCREEN')),
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = _createTestContainer(layout: 'immersive');
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      navKey.currentState!.push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) =>
              const RepaintBoundary(child: ExpandedPlayerOverlay()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);
      expect(
        find.byKey(const ValueKey('modular-saved:preset_immersive')),
        findsOneWidget,
      );

      // Open Lyrics sub-layout.
      await tester.tap(find.byTooltip('Lyrics'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('modular-saved:preset_sub_lyrics')),
        findsOneWidget,
      );

      // First back swipe returns to Immersive; player stays open.
      final handledLyrics = await WidgetsBinding.instance.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handledLyrics, isTrue);
      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);
      expect(
        find.byKey(const ValueKey('modular-saved:preset_immersive')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('modular-saved:preset_sub_lyrics')),
        findsNothing,
      );

      // Open Queue sub-layout.
      await tester.tap(find.byTooltip('Queue (1)'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('modular-saved:preset_sub_queue')),
        findsOneWidget,
      );

      // Back swipe returns to Immersive again; player stays open.
      final handledQueue = await WidgetsBinding.instance.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handledQueue, isTrue);
      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);
      expect(
        find.byKey(const ValueKey('modular-saved:preset_immersive')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('modular-saved:preset_sub_queue')),
        findsNothing,
      );

      // Next back swipe closes ExpandedPlayerOverlay.
      await WidgetsBinding.instance.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ExpandedPlayerOverlay), findsNothing);
      expect(find.text('HOME_SCREEN'), findsOneWidget);
    },
  );

  testWidgets(
    'ShellRoute with pushed detail route underneath ExpandedPlayerOverlay: back-swipe pops player, not hidden shell route',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final rootNavKey = GlobalKey<NavigatorState>();
      final shellNavKey = GlobalKey<NavigatorState>();
      final router = GoRouter(
        navigatorKey: rootNavKey,
        initialLocation: '/',
        routes: [
          ShellRoute(
            navigatorKey: shellNavKey,
            builder: (_, _, child) => Scaffold(body: child),
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Center(child: Text('HOME_SCREEN')),
              ),
              GoRoute(
                path: '/detail',
                builder: (_, _) => const Center(child: Text('DETAIL_SCREEN')),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = _createTestContainer(layout: 'immersive');
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Push a detail route inside the ShellRoute.
      unawaited(router.push('/detail'));
      await tester.pumpAndSettle();
      expect(find.text('DETAIL_SCREEN'), findsOneWidget);

      // Push ExpandedPlayerOverlay onto the root navigator over the ShellRoute.
      rootNavKey.currentState!.push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) =>
              const RepaintBoundary(child: ExpandedPlayerOverlay()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);

      // Back swipe should pop ExpandedPlayerOverlay and reveal DETAIL_SCREEN,
      // NOT pop the hidden /detail route inside ShellRoute.
      final handled = await WidgetsBinding.instance.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.byType(ExpandedPlayerOverlay), findsNothing);
      expect(
        find.text('DETAIL_SCREEN'),
        findsOneWidget,
        reason: 'Hidden ShellRoute detail route must remain intact',
      );
    },
  );
}
