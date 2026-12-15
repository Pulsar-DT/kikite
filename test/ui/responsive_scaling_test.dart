import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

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

const _sampleTrack = Track(
  id: 'tr-scale-1',
  title: 'Horizon Line',
  artist: 'Studio Lights',
  album: 'Wide Screen',
  albumId: 'alb-scale-1',
  duration: 214,
  track: 1,
  suffix: 'flac',
);

void main() {
  group('AppScale.uiScaleForWidth', () {
    test('returns expected piecewise-linear scale across viewports', () {
      expect(AppScale.uiScaleForWidth(430), closeTo(1.0, 0.0001));
      expect(AppScale.uiScaleForWidth(1280), closeTo(1.0, 0.0001));
      expect(AppScale.uiScaleForWidth(1600), closeTo(1.075, 0.0001));
      expect(AppScale.uiScaleForWidth(1920), closeTo(1.15, 0.0001));
      expect(AppScale.uiScaleForWidth(2560), closeTo(1.30, 0.0001));
      expect(AppScale.uiScaleForWidth(3840), closeTo(1.50, 0.0001));
      expect(AppScale.uiScaleForWidth(5120), closeTo(1.55, 0.0001));
    });
  });

  group('Responsive player control scaling', () {
    testWidgets(
      'MiniPlayerBar renders with zero overflows and scales play/pause button at 4K vs 1280px',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        Future<Size> pumpMiniBarAt(Size viewport) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fake),
              libraryOverviewProvider.overrideWithBuild(
                (_, _) => const LibraryOverviewData(),
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: MiniPlayerBar(),
                  ),
                ),
              ),
            ),
          );
          await container
              .read(playbackControllerProvider)
              .playTracks(const [_sampleTrack]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull);
          final playBtn = find.descendant(
            of: find.byType(MiniPlayerBar),
            matching: find.byType(FilledButton),
          );
          expect(playBtn, findsOneWidget);
          return tester.getSize(playBtn);
        }

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final size1280 = await pumpMiniBarAt(const Size(1280, 800));
        final size4k = await pumpMiniBarAt(const Size(3840, 2160));

        expect(size1280.width, closeTo(42.0, 1.0));
        expect(size4k.width, greaterThan(size1280.width + 15.0));
        expect(size4k.height, greaterThan(size1280.height + 15.0));
      },
    );

    testWidgets(
      'Modular workspace transport module renders cleanly across mobile, 1280px, and 4K and scales play button',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        Future<Size> pumpModularAt(Size viewport) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fake),
              libraryOverviewProvider.overrideWithBuild(
                (_, _) => const LibraryOverviewData(),
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const Scaffold(
                  body: ModularWorkspaceScreen(
                    embeddedInPlayer: true,
                    hasExternalTitleBar: true,
                    layoutIdOverride: 'modular_foobar',
                  ),
                ),
              ),
            ),
          );
          await container
              .read(playbackControllerProvider)
              .playTracks(const [_sampleTrack]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));

          expect(tester.takeException(), isNull);
          final playSemantics = find.bySemanticsLabel(RegExp('^(Play|Pause)\$'));
          expect(playSemantics, findsAtLeastNWidgets(1));
          return tester.getSize(playSemantics.first);
        }

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Mobile compact viewport should render with zero overflows.
        final sizeMobile = await pumpModularAt(const Size(430, 844));
        expect(sizeMobile.width, greaterThanOrEqualTo(32.0));

        final size1280 = await pumpModularAt(const Size(1280, 800));
        final size4k = await pumpModularAt(const Size(3840, 2160));

        expect(size4k.width, greaterThan(size1280.width + 12.0));
        expect(size4k.height, greaterThan(size1280.height + 12.0));
      },
    );
  });
}
