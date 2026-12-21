import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/main.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

Future<AppDatabase> _seedServerDb() async {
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

void main() {
  testWidgets('Fresh launch with zero servers shows Onboarding connect form', (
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

    expect(find.text('Connect to a music server'), findsOneWidget);
    expect(find.text('API Token'), findsOneWidget);
    expect(find.text('Username & Password'), findsOneWidget);
    expect(find.text('Legacy u/p auth'), findsOneWidget);

    await tester.tap(find.text('API Token'));
    await tester.pumpAndSettle();
    expect(find.text('Legacy u/p auth'), findsNothing);
  });

  testWidgets('Shell adapts by width across compact, medium, and expanded', (
    tester,
  ) async {
    final db = await _seedServerDb();
    addTearDown(db.close);
    final fakePlayer = FakePlayerService();
    addTearDown(fakePlayer.dispose);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
        ],
        child: const KikiteApp(enableSplash: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byKey(const Key('mini-player-card-swipe-dismiss')), findsNothing);
    expect(find.text('Ready to play'), findsNothing);

    tester.view.physicalSize = const Size(700, 1000);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const Key('mini-player-bar-swipe-dismiss')), findsNothing);
    expect(find.text('Pick any album, artist, or song'), findsNothing);

    await tester.tap(find.text('Downloads'));
    await tester.pumpAndSettle();
    final renders = tester
        .renderObjectList<RenderAnimatedOpacity>(find.byType(AnimatedOpacity))
        .toList();
    expect(renders.where((r) => r.opacity.value == 1.0), hasLength(1));
    expect(renders.where((r) => r.opacity.value == 0.0), hasLength(3));
  });

  testWidgets('Album detail stays inside persistent shell with two-column layout', (
    tester,
  ) async {
    final db = await _seedServerDb();
    addTearDown(db.close);
    final fakePlayer = FakePlayerService();
    addTearDown(fakePlayer.dispose);

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const mockAlbum = Album(
      id: 'alb-1',
      name: 'Night Roads',
      artist: 'Cassette Summer',
      year: 2024,
      songs: [
        Track(id: 't1', title: 'Static Bloom', artist: 'Cassette Summer', duration: 191, track: 1),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          homeFeedProvider.overrideWithBuild(
            (_, _) => const HomeFeedData(recent: [mockAlbum]),
          ),
          albumDetailProvider('alb-1').overrideWith(
            (_) async => const AlbumDetailBundle(
              album: mockAlbum,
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

    expect(find.text('Kikite'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.byKey(const Key('mini-player-bar-swipe-dismiss')), findsNothing);
    expect(find.text('TITLE'), findsOneWidget);
    expect(find.text('Static Bloom'), findsOneWidget);
  });

  testWidgets('Settings switches theme (Dark/Light/AMOLED) and filters items', (
    tester,
  ) async {
    final db = await _seedServerDb();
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
          homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
        ],
        child: const KikiteApp(enableSplash: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    // Wide desktop viewport (>= 840px) renders the two-pane preferences layout.
    expect(find.byKey(const Key('settings-desktop-rail')), findsOneWidget);
    expect(find.byKey(const Key('settings-desktop-content')), findsOneWidget);
    expect(find.text('Server & Account'), findsWidgets);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Playback & Audio'), findsOneWidget);
    expect(find.text('Advanced'), findsOneWidget);
    expect(find.text('About & Updates'), findsOneWidget);

    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(find.text('DIAGNOSTICS'), findsNothing);
    expect(find.text('Lyrics conformance readout'), findsNothing);
    expect(find.text('App logs'), findsOneWidget);

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AMOLED'));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.text('Settings').first);
    expect(ctx.colors.bg, const Color(0xFF000000));

    // Searching in the left rail surfaces matching sections in the right pane.
    await tester.enterText(find.byType(TextField), 'logs');
    await tester.pumpAndSettle();
    expect(find.text('App logs'), findsOneWidget);
    expect(find.text('AMOLED'), findsNothing);
  });
}
