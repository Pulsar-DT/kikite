import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_player_service.dart';

/// Smoke test: the real root widget passed to `runApp` (`KikiteApp`) builds
/// and settles on first launch with no saved servers.
void main() {
  testWidgets('KikiteApp boots to onboarding on a fresh install', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final fakePlayer = FakePlayerService();
    addTearDown(fakePlayer.dispose);

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
        child: const KikiteApp(enableSplash: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(KikiteApp), findsOneWidget);
    expect(find.text('Connect to a music server'), findsOneWidget);
  });
}
