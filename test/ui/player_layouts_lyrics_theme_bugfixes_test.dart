import 'dart:async';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/router.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/features/lyrics/lrc_editor_model.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

class _CompletableImageProvider
    extends ImageProvider<_CompletableImageProvider> {
  _CompletableImageProvider(this.completer);

  final Completer<ImageInfo> completer;

  @override
  Future<_CompletableImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) => Future.value(this);

  @override
  ImageStreamCompleter loadImage(
    _CompletableImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(completer.future);
  }
}

Future<ui.Image> _makeSolidImage(int w, int h) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..color = const Color(0xFF3366CC),
  );
  final picture = recorder.endRecording();
  final img = await picture.toImage(w, h);
  picture.dispose();
  return img;
}

void main() {
  group('LrcEditorModel bugfixes', () {
    test(
      'tokenizeWordsForLine preserves trailing spaces on non-final words',
      () {
        final words = tokenizeWordsForLine('  Hello   world again  ');
        expect(words.map((w) => w.text).toList(), [
          'Hello ',
          'world ',
          'again',
        ]);
        expect(tokenizeWordsForLine('Single').map((w) => w.text).toList(), [
          'Single',
        ]);
        expect(tokenizeWordsForLine('   '), isEmpty);
      },
    );

    test(
      'parseLyricsfileYaml decodes unicode and hex escapes in one pass',
      () {
        const yaml = r'''
metadata:
  language: en
lines:
  - text: "Cafe\u00e9 \x41 \U0001F3B5 \\u0041"
    start_ms: 1000
    words:
      - text: "Cafe\u00e9 "
        start_ms: 1000
      - text: "\x41 "
        start_ms: 1200
      - text: "\U0001F3B5"
        start_ms: 1400
''';
        final doc = parseLyricsfileYaml(yaml);
        expect(doc.lines.length, 1);
        expect(doc.lines.first.text, 'Cafeé A 🎵 \\u0041');
        expect(doc.lines.first.words[0].text, 'Cafeé ');
        expect(doc.lines.first.words[1].text, 'A ');
        expect(doc.lines.first.words[2].text, '🎵');
      },
    );

    test(
      'serializeLyricsfileYaml skips unstamped lines and carries forward word start_ms',
      () {
        final doc = LrcDocument(
          language: 'en',
          lines: [
            LrcEditableLine(
              id: nextLrcEditableLineId(),
              timeMs: null,
              text: 'Unstamped intro',
            ),
            LrcEditableLine(
              id: nextLrcEditableLineId(),
              timeMs: 5000,
              text: 'Hello brave world',
              words: const [
                LrcEditableWord(text: 'Hello ', startMs: 5000, endMs: 5300),
                LrcEditableWord(text: 'brave ', startMs: null),
                LrcEditableWord(text: 'world', startMs: 5800),
              ],
            ),
          ],
        );

        final out = serializeLyricsfileYaml(doc);
        expect(out, isNot(contains('Unstamped intro')));
        final reparsed = parseLyricsfileYaml(out);
        expect(reparsed.lines.length, 1);
        expect(reparsed.lines.first.timeMs, 5000);
        expect(reparsed.lines.first.words.length, 3);
        expect(reparsed.lines.first.words[0].startMs, 5000);
        expect(reparsed.lines.first.words[1].startMs, 5000);
        expect(reparsed.lines.first.words[2].startMs, 5800);
      },
    );
  });

  group('WorkspaceLayoutNotifier.importPresetBase64 bugfixes', () {
    test(
      'does not remap unrelated hash-deduplicated existing presets and clears stale hash on overwrite',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(workspaceLayoutProvider.notifier);
        final presetA = notifier.saveCurrentAsPreset('Preset A');
        final bucket = WorkspaceAspectBucket.landscape;

        // Add a layoutSwitch tile pointing to Preset A, then save as Preset B.
        notifier.addModule(bucket, WorkspaceModuleType.layoutSwitch);
        final addedSwitch = container
            .read(workspaceLayoutProvider)
            .layoutFor(bucket)
            .tiles
            .lastWhere((t) => t.type == WorkspaceModuleType.layoutSwitch);
        notifier.updateTileConfig(bucket, addedSwitch.id, {
          ...addedSwitch.config,
          'targetLayout': presetA.id,
        });
        final presetB = notifier.saveCurrentAsPreset('Preset B');

        // Export preset B (includes dependency A).
        final encodedB = notifier.exportPresetBase64(savedPresetId: presetB.id);

        // Re-import preset B (hash-dedup hit): A and B must remain intact.
        final reimported = notifier.importPresetBase64(encodedB);
        expect(reimported, isNotNull);
        final afterReimportB = container
            .read(workspaceLayoutProvider)
            .savedPresets
            .firstWhere((p) => p.id == presetB.id);
        final switchAfter = afterReimportB
            .layoutFor(bucket)
            .tiles
            .firstWhere((t) => t.type == WorkspaceModuleType.layoutSwitch);
        expect(switchAfter.targetLayoutId, presetA.id);

        // Export old Preset A, then overwrite Preset A with different content.
        final encodedOldA = notifier.exportPresetBase64(
          savedPresetId: presetA.id,
        );
        notifier.selectPresetAllBuckets(WorkspacePreset.lyricsFocus);
        final tempModified = notifier.saveCurrentAsPreset('Temp Modified');
        final encodedModified = notifier.exportPresetBase64(
          savedPresetId: tempModified.id,
        );
        notifier.deleteSavedPreset(tempModified.id);

        final overwrittenA = notifier.importPresetBase64(
          encodedModified,
          overrideName: 'Preset A',
        );
        expect(overwrittenA, isNotNull);
        expect(overwrittenA!.id, presetA.id);

        // Importing encodedOldA as 'Restored A' must create a new preset
        // instead of matching Preset A's overwritten stale hash.
        final restoredA = notifier.importPresetBase64(
          encodedOldA,
          overrideName: 'Restored A',
        );
        expect(restoredA, isNotNull);
        expect(restoredA!.id, isNot(presetA.id));
      },
    );
  });

  group('Theme, Widgets, and Ambience bugfixes', () {
    test('SnackBarThemeData sets actionTextColor and closeIconColor', () {
      for (final mode in AppThemeMode.values) {
        final theme = buildAppTheme(mode, AppAccent.purple);
        final c = theme.extension<AppColors>()!;
        expect(theme.snackBarTheme.actionTextColor, c.accent);
        expect(theme.snackBarTheme.closeIconColor, c.dim);
      }
    });

    testWidgets(
      'InteractiveMarquee uses Text.rich on reduced-motion overflow and no Flexible when fitting',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: SizedBox(
                  width: 80,
                  child: InteractiveMarquee(
                    segments: [
                      MarqueeSegment(text: 'Very Long Artist Name '),
                      MarqueeSegment(text: 'feat. Another Very Long Name'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(RichText), findsOneWidget);
        expect(find.byType(Flexible), findsNothing);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: false),
              child: Scaffold(
                body: SizedBox(
                  width: 400,
                  child: InteractiveMarquee(
                    segments: [
                      MarqueeSegment(text: 'Short'),
                      MarqueeSegment(text: ' Title'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.byType(Flexible), findsNothing);
      },
    );

    test('AmbienceExtractor.clear discards stale in-flight extraction', () async {
      final extractor = AmbienceExtractor();
      addTearDown(extractor.dispose);

      final completer = Completer<ImageInfo>();
      final provider = _CompletableImageProvider(completer);
      final future = extractor.extract('track-1', provider);

      extractor.clear();

      final img = await _makeSolidImage(16, 16);
      completer.complete(ImageInfo(image: img));

      final result = await future;
      expect(result, isNull);
      expect(extractor.cached('track-1'), isNull);
    });
  });

  group('Player & Router bugfixes', () {
    testWidgets('QueuePanel wires provided ScrollController', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakeAudio = FakePlayerService();
      addTearDown(fakeAudio.dispose);
      final ctrl = ScrollController();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakeAudio),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
            home: Scaffold(body: QueuePanel(scrollController: ctrl)),
          ),
        ),
      );
      await tester.pump();

      expect(ctrl.hasClients, isTrue);
    });

    testWidgets(
      'ExpandedPlayerOverlay collapses surface when no track is active',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeAudio = FakePlayerService();
        addTearDown(fakeAudio.dispose);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakeAudio),
          ],
        );
        addTearDown(container.dispose);

        container.read(playerSurfaceProvider.notifier).openExpanded();
        expect(
          container.read(playerSurfaceProvider),
          PlayerSurfaceMode.expanded,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const ExpandedPlayerOverlay(),
            ),
          ),
        );
        await tester.pump();

        expect(container.read(playerSurfaceProvider), PlayerSurfaceMode.mini);
      },
    );

    testWidgets(
      'router allows /player-layouts when no servers are configured',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeAudio = FakePlayerService();
        addTearDown(fakeAudio.dispose);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakeAudio),
          ],
        );
        addTearDown(container.dispose);

        await tester.runAsync(() async {
          container.read(serversProvider);
          for (
            var i = 0;
            i < 50 && !container.read(serversProvider).loaded;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        expect(container.read(serversProvider).loaded, isTrue);
        expect(container.read(serversProvider).servers, isEmpty);

        final router = container.read(routerProvider);
        router.go('/player-layouts');
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
        expect(
          router.routeInformationProvider.value.uri.path,
          '/player-layouts',
        );
      },
    );
  });
}
