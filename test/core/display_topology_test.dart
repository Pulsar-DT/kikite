import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/display_topology.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';

import '../helpers/fake_player_service.dart';

const _sampleTracks = [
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
];

const _sampleServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_sampleServer);
  return db;
}

void main() {
  group('DisplayTopology.from', () {
    test('standard phone and desktop have no hinge flags', () {
      final phone = DisplayTopology.from(
        screenSize: const Size(390, 844),
        displayFeatures: const [],
      );
      expect(phone.isBookMode, isFalse);
      expect(phone.isTabletopMode, isFalse);
      expect(phone.isUltraNarrow, isFalse);
      expect(phone.isUltraWide, isFalse);
      expect(phone.verticalHinge, isNull);
      expect(phone.horizontalHinge, isNull);
      expect(phone.leftPaneWidth, 0);
      expect(phone.rightPaneWidth, 0);
      expect(phone.topPaneHeight, 0);
      expect(phone.bottomPaneHeight, 0);

      final desktop = DisplayTopology.from(
        screenSize: const Size(1440, 900),
        displayFeatures: const [],
      );
      expect(desktop.isBookMode, isFalse);
      expect(desktop.isTabletopMode, isFalse);
      expect(desktop.isUltraNarrow, isFalse);
      expect(desktop.isUltraWide, isFalse);
    });

    test('Book mode vertical hinge (840x900) computes pane widths', () {
      const hinge = Rect.fromLTWH(406, 0, 28, 900);
      final topology = DisplayTopology.from(
        screenSize: const Size(840, 900),
        displayFeatures: const [
          DisplayFeature(
            bounds: hinge,
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      expect(topology.isBookMode, isTrue);
      expect(topology.isTabletopMode, isFalse);
      expect(topology.verticalHinge, hinge);
      expect(topology.leftPaneWidth, 406);
      expect(topology.verticalHingeWidth, 28);
      expect(topology.rightPaneWidth, 406);
    });

    test('Tabletop mode horizontal half-opened fold (412x880)', () {
      const fold = Rect.fromLTWH(0, 430, 412, 20);
      final topology = DisplayTopology.from(
        screenSize: const Size(412, 880),
        displayFeatures: const [
          DisplayFeature(
            bounds: fold,
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );
      expect(topology.isBookMode, isFalse);
      expect(topology.isTabletopMode, isTrue);
      expect(topology.horizontalHinge, fold);
      expect(topology.topPaneHeight, 430);
      expect(topology.horizontalHingeHeight, 20);
      expect(topology.bottomPaneHeight, 430);
    });

    test('Flat horizontal fold does NOT activate tabletop mode', () {
      const fold = Rect.fromLTWH(0, 430, 412, 20);
      final topology = DisplayTopology.from(
        screenSize: const Size(412, 880),
        displayFeatures: const [
          DisplayFeature(
            bounds: fold,
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      expect(topology.isBookMode, isFalse);
      expect(topology.isTabletopMode, isFalse);
      expect(topology.horizontalHinge, isNull);
    });

    test('Ultra-narrow (320x740) and ultra-wide (2560x1080) flags', () {
      final cover = DisplayTopology.from(
        screenSize: const Size(320, 740),
        displayFeatures: const [],
      );
      expect(cover.isUltraNarrow, isTrue);
      expect(cover.isUltraWide, isFalse);

      final ultrawide = DisplayTopology.from(
        screenSize: const Size(2560, 1080),
        displayFeatures: const [],
      );
      expect(ultrawide.isUltraNarrow, isFalse);
      expect(ultrawide.isUltraWide, isTrue);
    });
  });

  group('ExpandedPlayerOverlay foldable layouts', () {
    testWidgets(
      'renders Book mode hinge-aligned two-pane layout without overflow',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        const screenSize = Size(840, 900);
        tester.view.physicalSize = screenSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(_sampleServer),
            playerServiceProvider.overrideWithValue(fake),
            playerAmbiencePaletteProvider.overrideWith(
              (_) async => const AmbiencePalette(
                Color(0xFF1F4B6E),
                Color(0xFF6B2D5C),
              ),
            ),
            trackLyricsProvider('tr-1').overrideWith((_) async => const []),
          ],
        );
        addTearDown(container.dispose);

        await container.read(playbackControllerProvider).playTracks(
          _sampleTracks,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: screenSize,
                  displayFeatures: [
                    DisplayFeature(
                      bounds: Rect.fromLTWH(406, 0, 28, 900),
                      type: DisplayFeatureType.hinge,
                      state: DisplayFeatureState.postureFlat,
                    ),
                  ],
                ),
                child: ExpandedPlayerOverlay(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(tester.takeException(), isNull);
        expect(find.text('Static Bloom'), findsWidgets);
        expect(find.text('Queue (2)'), findsOneWidget);
        expect(find.text('Lyrics'), findsOneWidget);

        // Verify right pane sits to the right of the vertical hinge (x >= 434).
        final queueTabRect = tester.getRect(find.text('Queue (2)'));
        expect(queueTabRect.left, greaterThanOrEqualTo(434));

        // Switch to Queue tab and confirm QueuePanel renders in right pane.
        await tester.tap(find.text('Queue (2)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
        expect(find.byType(QueuePanel), findsOneWidget);
        final queuePanelRect = tester.getRect(find.byType(QueuePanel));
        expect(queuePanelRect.left, greaterThanOrEqualTo(434));
      },
    );

    testWidgets(
      'renders Tabletop mode horizontal fold layout without overflow',
      (tester) async {
        final db = await _seedDb();
        addTearDown(db.close);
        final fake = FakePlayerService();
        addTearDown(fake.dispose);

        const screenSize = Size(412, 880);
        tester.view.physicalSize = screenSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(_sampleServer),
            playerServiceProvider.overrideWithValue(fake),
            playerAmbiencePaletteProvider.overrideWith(
              (_) async => const AmbiencePalette(
                Color(0xFF1F4B6E),
                Color(0xFF6B2D5C),
              ),
            ),
            trackLyricsProvider('tr-1').overrideWith((_) async => const []),
          ],
        );
        addTearDown(container.dispose);

        await container.read(playbackControllerProvider).playTracks(
          _sampleTracks,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: screenSize,
                  displayFeatures: [
                    DisplayFeature(
                      bounds: Rect.fromLTWH(0, 430, 412, 20),
                      type: DisplayFeatureType.fold,
                      state: DisplayFeatureState.postureHalfOpened,
                    ),
                  ],
                ),
                child: ExpandedPlayerOverlay(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(tester.takeException(), isNull);
        expect(find.text('NOW PLAYING'), findsOneWidget);
        expect(find.text('Static Bloom'), findsWidgets);
        expect(find.byTooltip('Lyrics'), findsOneWidget);

        // Header sits in top half (above y = 430) and title sits in bottom half (below y = 450).
        final headerRect = tester.getRect(find.text('NOW PLAYING'));
        final titleRect = tester.getRect(find.text('Static Bloom').first);
        expect(headerRect.bottom, lessThanOrEqualTo(430));
        expect(titleRect.top, greaterThanOrEqualTo(450));

        // Toggle Lyrics into the top pane.
        await tester.tap(find.byTooltip('Lyrics'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.takeException(), isNull);
        expect(find.byType(LyricsView), findsOneWidget);
        final lyricsRect = tester.getRect(find.byType(LyricsView));
        expect(lyricsRect.bottom, lessThanOrEqualTo(430));
      },
    );
  });
}
