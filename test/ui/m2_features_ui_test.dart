import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/mix/mix_engine.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/main.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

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
      isAdmin: true,
    ),
  );
  return db;
}

const _alb = Album(
  id: 'al-1',
  name: 'Signal',
  artist: 'Wave',
  songs: [
    Track(
      id: 'tr-1',
      title: 'Pulse',
      artist: 'Wave',
      album: 'Signal',
      albumId: 'al-1',
      duration: 180,
      suffix: 'flac',
    ),
  ],
);

void main() {
  testWidgets(
    'Desktop: Quick picks row renders collage & ExpandedPlayer Lyrics tab renders synced LyricsView',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const lyricsEntry = StructuredLyrics(
        lang: 'en',
        kind: 'main',
        synced: true,
        source: 'lrc.red',
        lines: [
          LyricLine(start: 0, end: 3000, type: 'verse', value: 'Bright city'),
        ],
        cueLines: [
          LyricCueLine(
            index: 0,
            start: 0,
            end: 3000,
            value: 'Bright city',
            cues: [
              LyricCue(start: 0, end: 1200, byteStart: 0, byteEnd: 5, value: 'Bright'),
              LyricCue(start: 1300, end: 3000, byteStart: 7, byteEnd: 10, value: 'city'),
            ],
          ),
        ],
      );

      final pick = QuickPick(
        id: 'for_you',
        title: 'For you',
        subtitle: 'Plays & favorites',
        seedTrack: _alb.songs.first,
        collageCoverIds: const ['c1', 'c2'],
        heuristicPool: const [
          Track(id: 'tr-2', title: 'Echo', artist: 'Wave', duration: 150),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWith(
              (_) async => const HomeFeedData(recent: [_alb]),
            ),
            quickPicksProvider.overrideWith((_) async => [pick]),
            trackLyricsProvider('tr-1').overrideWith((_) async => [lyricsEntry]),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quick picks'), findsOneWidget);
      expect(find.text('For you'), findsOneWidget);

      await tester.tap(find.text('For you'));
      await tester.pumpAndSettle();
      expect(find.text('QUICK PICK · INSTANT MIX'), findsOneWidget);
      expect(find.text('Echo'), findsOneWidget);
      expect(find.text('Save playlist'), findsOneWidget);

      await tester.tap(find.text('Play').first);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(LucideIcons.listMusic));
      await tester.pumpAndSettle();
      expect(find.byType(QueuePanel), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(QueuePanel),
          matching: find.byIcon(LucideIcons.listPlus),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(LucideIcons.x).last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pulse').last);
      await tester.pumpAndSettle();
      expect(find.byType(ExpandedPlayerOverlay), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(QueuePanel),
          matching: find.byIcon(LucideIcons.listPlus),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(LucideIcons.cloudUpload), findsOneWidget);
      expect(find.byIcon(LucideIcons.cloudDownload), findsOneWidget);
      expect(find.byIcon(LucideIcons.sparkles), findsOneWidget);
      expect(find.byIcon(LucideIcons.panelRightClose), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byIcon(LucideIcons.heart),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byTooltip('More track options'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ExpandedPlayerOverlay),
          matching: find.byType(QualityChip),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(LucideIcons.panelRightClose));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.panelRightOpen), findsOneWidget);
      expect(find.byIcon(LucideIcons.cloudUpload), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.panelRightOpen));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lyrics'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(LyricsView), findsOneWidget);
      expect(find.text('WORD SYNC'), findsNothing);
      expect(find.text('Provided by LRC.Red'), findsOneWidget);
      final clockInPlayer = find.descendant(
        of: find.byType(ExpandedPlayerOverlay),
        matching: find.byIcon(LucideIcons.clock),
      );
      expect(clockInPlayer, findsOneWidget);

      await tester.tap(find.byIcon(Icons.pause_rounded).last);
      await tester.pumpAndSettle();

      await tester.tap(clockInPlayer);
      await tester.pumpAndSettle();
      expect(find.text('Lyrics options'), findsOneWidget);
      expect(find.text('+50 ms'), findsOneWidget);
      expect(find.text('-50 ms'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Library hides upload button when unsupported and shows when upload.view is supported',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            homeFeedProvider.overrideWith((_) async => const HomeFeedData()),
            libraryOverviewProvider.overrideWith(
              (_) async => const LibraryOverviewData(albums: [_alb]),
            ),
            uploadSupportedProvider.overrideWith((_) async => false),
          ],
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.upload), findsNothing);
      expect(find.byIcon(LucideIcons.share2), findsOneWidget);
      expect(find.byIcon(LucideIcons.refreshCw), findsOneWidget);
    },
  );
}
