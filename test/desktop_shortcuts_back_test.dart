import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/app/router.dart';
import 'package:kikite/core/desktop/desktop_shortcuts.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Desktop Back key (XF86Back / LogicalKeyboardKey.goBack)', () {
    // Matches the exact physical key produced by ivi-homescreen for Linux
    // evdev KEY_BACK (158 / 0x9e) on the Linux plane (0x00600000 | 158).
    const linuxBackPhysicalKey = PhysicalKeyboardKey(0x0060009e);

    Future<void> sendGoBack(WidgetTester tester) async {
      final onKeyData = tester.binding.platformDispatcher.onKeyData!;
      onKeyData(
        ui.KeyData(
          timeStamp: Duration.zero,
          type: ui.KeyEventType.down,
          physical: linuxBackPhysicalKey.usbHidUsage,
          logical: LogicalKeyboardKey.goBack.keyId,
          character: null,
          synthesized: true,
        ),
      );
      onKeyData(
        ui.KeyData(
          timeStamp: const Duration(milliseconds: 10),
          type: ui.KeyEventType.up,
          physical: linuxBackPhysicalKey.usbHidUsage,
          logical: LogicalKeyboardKey.goBack.keyId,
          character: null,
          synthesized: true,
        ),
      );
      await tester.pumpAndSettle();
    }

    Widget buildHarness({
      required GoRouter router,
      bool Function()? onNavigateBack,
      bool Function()? onNavigateForward,
    }) {
      return ProviderScope(
        overrides: [routerProvider.overrideWithValue(router)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            routerConfig: router,
            builder: (ctx, child) => Focus(
              autofocus: true,
              skipTraversal: true,
              onKeyEvent: (_, event) => handleDesktopKeyEvent(
                event: event,
                context: ctx,
                ref: ref,
                hasTrack: false,
                isTextInputFocused: isTextInputFocused,
                getPreMuteVolume: () => 1.0,
                setPreMuteVolume: (_) {},
                onNavigateBack: onNavigateBack,
                onNavigateForward: onNavigateForward,
              ),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      );
    }

    testWidgets('goBack closes an open modal dialog without hitting history', (
      tester,
    ) async {
      var historyBackCalls = 0;
      final navKey = GlobalKey<NavigatorState>();
      final router = GoRouter(
        navigatorKey: navKey,
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(title: Text('Dialog')),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildHarness(
          router: router,
          onNavigateBack: () {
            historyBackCalls++;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Dialog'), findsOneWidget);

      await sendGoBack(tester);

      expect(find.text('Dialog'), findsNothing);
      expect(historyBackCalls, 0);
    });

    testWidgets('goBack respects PopScope before popping or calling history', (
      tester,
    ) async {
      var popScopeTriggered = 0;
      var historyBackCalls = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) {
                  popScopeTriggered++;
                }
              },
              child: const Scaffold(body: Text('Home')),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildHarness(
          router: router,
          onNavigateBack: () {
            historyBackCalls++;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();

      await sendGoBack(tester);

      expect(popScopeTriggered, 1);
      expect(historyBackCalls, 0);
    });

    testWidgets('goBack invokes BackButtonListener before popping route', (
      tester,
    ) async {
      var listenerCalls = 0;
      var historyBackCalls = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => BackButtonListener(
              onBackButtonPressed: () async {
                listenerCalls++;
                return true;
              },
              child: const Scaffold(body: Text('Overlay')),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildHarness(
          router: router,
          onNavigateBack: () {
            historyBackCalls++;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();

      await sendGoBack(tester);

      expect(listenerCalls, 1);
      expect(historyBackCalls, 0);
    });

    testWidgets('goBack pops pushed route, then falls back to history', (
      tester,
    ) async {
      var historyBackCalls = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Root')),
          ),
          GoRoute(
            path: '/detail',
            builder: (_, _) => const Scaffold(body: Text('Detail')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildHarness(
          router: router,
          onNavigateBack: () {
            historyBackCalls++;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();

      unawaited(router.push('/detail'));
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsOneWidget);

      // First Back pops the pushed detail route.
      await sendGoBack(tester);
      expect(find.text('Root'), findsOneWidget);
      expect(historyBackCalls, 0);

      // Second Back has nothing left to pop, so it falls back to history.
      await sendGoBack(tester);
      expect(historyBackCalls, 1);
    });

    testWidgets('goBack still works while a TextField is focused', (
      tester,
    ) async {
      var historyBackCalls = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: TextField(autofocus: true)),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildHarness(
          router: router,
          onNavigateBack: () {
            historyBackCalls++;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(isTextInputFocused(), isTrue);

      await sendGoBack(tester);
      expect(historyBackCalls, 1);
    });

    testWidgets('browserForward navigates forward in history', (tester) async {
      var forwardCalls = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Root')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildHarness(
          router: router,
          onNavigateForward: () {
            forwardCalls++;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.browserForward);
      await tester.pumpAndSettle();
      expect(forwardCalls, 1);
    });
  });
}
