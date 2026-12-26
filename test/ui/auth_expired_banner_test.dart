import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/main.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-auth-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'expired-key',
  isActive: true,
);

class _FakeServersNotifier extends ServersNotifier {
  _FakeServersNotifier(this._initial);

  final ServersState _initial;

  @override
  ServersState build() => _initial;

  void setTestState(ServersState next) {
    state = next;
  }
}

void main() {
  testWidgets(
    'AppShell shows _AuthExpiredBanner on authError, hides on dismiss/clear, and reappears on new error',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final serversNotifier = _FakeServersNotifier(
        const ServersState(
          servers: [_testServer],
          activeServer: _testServer,
          loaded: true,
          reachable: false,
          authError: 'Wrong username or password',
        ),
      );

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            serversProvider.overrideWith(() => serversNotifier),
            homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      // Banner renders with the auth error and actionable buttons, and does
      // not show the generic "Server unreachable" offline banner.
      expect(find.byKey(const Key('auth-expired-banner')), findsOneWidget);
      expect(
        find.text('Sign in failed: Wrong username or password'),
        findsOneWidget,
      );
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Switch server'), findsOneWidget);
      expect(
        find.text('Server unreachable — offline mode'),
        findsNothing,
      );

      // Dismiss hides the banner for the current error instance.
      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth-expired-banner')), findsNothing);

      // Clearing authError keeps the banner hidden.
      serversNotifier.setTestState(
        serversNotifier.state.copyWith(
          reachable: true,
          clearAuthError: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth-expired-banner')), findsNothing);

      // A subsequent authError (even with the same message) shows it again.
      serversNotifier.setTestState(
        serversNotifier.state.copyWith(
          reachable: false,
          authError: 'Wrong username or password',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth-expired-banner')), findsOneWidget);

      // Clearing authError directly hides the banner without tapping Dismiss.
      serversNotifier.setTestState(
        serversNotifier.state.copyWith(
          reachable: true,
          clearAuthError: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth-expired-banner')), findsNothing);
    },
  );

  testWidgets(
    'AppShell _AuthExpiredBanner Sign in button navigates to server re-auth screen',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final serversNotifier = _FakeServersNotifier(
        const ServersState(
          servers: [_testServer],
          activeServer: _testServer,
          loaded: true,
          reachable: false,
          authError: 'Token expired',
        ),
      );

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            serversProvider.overrideWith(() => serversNotifier),
            homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth-expired-banner')), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('auth-expired-banner')),
          matching: find.text('Sign in'),
        ),
      );
      await tester.pumpAndSettle();

      // Re-auth opens the Edit server screen prefilled with the active server.
      expect(find.text('Edit server'), findsOneWidget);
    },
  );
}
