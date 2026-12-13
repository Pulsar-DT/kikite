import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  ThemeData testTheme({
    AppThemeMode mode = AppThemeMode.dark,
    AppAccent accent = AppAccent.teal,
  }) {
    final base = mode == AppThemeMode.light
        ? ThemeData.light(useMaterial3: true)
        : ThemeData.dark(useMaterial3: true);
    return base.copyWith(extensions: [AppColors.from(mode, accent)]);
  }

  group('PlaylistCoverArt', () {
    testWidgets('renders explicit playlist coverArt as a single CoverArtView', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      const playlist = Playlist(
        id: 'pl-1',
        name: 'Explicit Art',
        coverArt: 'pl-cover-1',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: const Scaffold(
              body: PlaylistCoverArt(
                playlist: playlist,
                size: 80,
                fallbackCoverIds: ['al-1', 'al-2', 'al-3', 'al-4'],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final covers = tester
          .widgetList<CoverArtView>(find.byType(CoverArtView))
          .toList();
      expect(covers, hasLength(1));
      expect(covers.first.coverIdOrUrl, 'pl-cover-1');
      expect(covers.first.size, 80);
    });

    testWidgets('renders 2x2 collage from fallbackCoverIds when coverArt is empty', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      const playlist = Playlist(id: 'pl-2', name: 'Collage Mix');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: const Scaffold(
              body: PlaylistCoverArt(
                playlist: playlist,
                size: 80,
                fallbackCoverIds: ['al-1', 'al-2', 'al-3', 'al-4'],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final covers = tester
          .widgetList<CoverArtView>(find.byType(CoverArtView))
          .toList();
      expect(covers, hasLength(4));
      expect(
        covers.map((c) => c.coverIdOrUrl).toList(),
        ['al-1', 'al-2', 'al-3', 'al-4'],
      );
      for (final tile in covers) {
        expect(tile.size, 40);
        expect(tile.radius, 0);
      }
    });

    testWidgets('renders empty placeholder when no coverArt or fallbacks exist', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      const playlist = Playlist(id: 'pl-3', name: 'Empty Playlist');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: const Scaffold(
              body: PlaylistCoverArt(playlist: playlist, size: 64),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final covers = tester
          .widgetList<CoverArtView>(find.byType(CoverArtView))
          .toList();
      expect(covers, hasLength(1));
      expect(covers.first.coverIdOrUrl, isEmpty);
      expect(covers.first.size, 64);
      expect(covers.first.fallbackIcon, LucideIcons.listMusic);
      expect(find.byIcon(LucideIcons.listMusic), findsOneWidget);
    });
  });

  group('PlayableTrackRow', () {
    testWidgets('renders track metadata and triggers playback on tap', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      const srv = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'test-key',
        isActive: true,
      );
      await db.upsertServer(srv);
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      const tracks = [
        Track(
          id: 'tr-1',
          title: 'Opening Theme',
          artist: 'Artist Alpha',
          album: 'Album One',
          albumId: 'al-1',
          duration: 185,
        ),
        Track(
          id: 'tr-2',
          title: 'Midnight Echo',
          artist: 'Artist Beta',
          album: 'Album One',
          albumId: 'al-1',
          duration: 242,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: Scaffold(
              body: Column(
                children: [
                  PlayableTrackRow(
                    track: tracks[0],
                    trackList: tracks,
                    listIndex: 0,
                    displayIndex: 1,
                  ),
                  PlayableTrackRow(
                    track: tracks[1],
                    trackList: tracks,
                    listIndex: 1,
                    displayIndex: 2,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Opening Theme'), findsOneWidget);
      expect(find.text('Midnight Echo'), findsOneWidget);
      expect(find.text('Artist Beta'), findsOneWidget);

      await tester.tap(find.text('Midnight Echo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(fake.openPlaylistCount, 1);
      expect(fake.playing, isTrue);
      expect(fake.currentIndex, 1);
      expect(fake.sources[fake.currentIndex].track.id, 'tr-2');

      // Tapping the already-active row toggles play/pause.
      await tester.tap(find.text('Midnight Echo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(fake.playing, isFalse);
    });
  });

  group('AppColors Light-mode contrast sanity', () {
    test('light-mode accents and semantic colors differ from dark-mode neon values', () {
      for (final accent in AppAccent.values) {
        final light = AppColors.from(AppThemeMode.light, accent);
        final dark = AppColors.from(AppThemeMode.dark, accent);

        expect(light.isLight, isTrue);
        expect(dark.isLight, isFalse);

        // Light mode uses deeper, higher-contrast accent shades than dark mode.
        expect(light.accent, equals(accent.lightColor));
        expect(dark.accent, equals(accent.color));
        expect(light.accent, isNot(equals(dark.accent)));
        expect(
          light.accent.computeLuminance(),
          lessThan(dark.accent.computeLuminance()),
          reason: 'Light accent for ${accent.id} should be darker than dark neon',
        );

        // Semantic status colors use light-mode accessible variants.
        expect(light.ok, AppColors.semanticOkLight);
        expect(light.warn, AppColors.semanticWarnLight);
        expect(light.err, AppColors.semanticErrLight);
        expect(light.ok, isNot(equals(dark.ok)));
        expect(light.warn, isNot(equals(dark.warn)));
        expect(light.err, isNot(equals(dark.err)));
        expect(
          light.ok.computeLuminance(),
          lessThan(dark.ok.computeLuminance()),
        );
        expect(
          light.warn.computeLuminance(),
          lessThan(dark.warn.computeLuminance()),
        );
        expect(
          light.err.computeLuminance(),
          lessThan(dark.err.computeLuminance()),
        );

        // Text on light background is dark for legibility.
        expect(
          light.text.computeLuminance(),
          lessThan(light.bg.computeLuminance()),
        );
      }
    });
  });
}
