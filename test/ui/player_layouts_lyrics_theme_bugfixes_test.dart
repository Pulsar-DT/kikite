import 'dart:async';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/router.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/mix/mix_engine.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/features/home/home_screen.dart';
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

class _StubAmbienceExtractor extends AmbienceExtractor {
  _StubAmbienceExtractor(this._handler);

  final Future<AmbiencePalette?> Function(
    String key,
    ImageProvider provider,
    String? imageUrl,
  )
  _handler;

  final List<String> keys = [];

  @override
  Future<AmbiencePalette?> extract(
    String key,
    ImageProvider provider, {
    String? imageUrl,
  }) {
    keys.add(key);
    return _handler(key, provider, imageUrl);
  }
}

class _StaticPlaybackNotifier extends PlaybackNotifier {
  _StaticPlaybackNotifier(this._state);
  final PlaybackState _state;

  @override
  PlaybackState build() => _state;
}

class _StaticDownloadsNotifier extends DownloadsNotifier {
  _StaticDownloadsNotifier(this._state);
  final DownloadsState _state;

  @override
  DownloadsState build() => _state;
}

class _StaticHomeFeedNotifier extends HomeFeedNotifier {
  _StaticHomeFeedNotifier(this._data);
  final HomeFeedData _data;

  @override
  Future<HomeFeedData> build() async => _data;
}

class _StaticQuickPicksNotifier extends QuickPicksNotifier {
  _StaticQuickPicksNotifier(this._picks);
  final List<QuickPick> _picks;

  @override
  Future<List<QuickPick>> build() async => _picks;
}

class _StaticStarredNotifier extends StarredNotifier {
  _StaticStarredNotifier(this._result);
  final SearchResult _result;

  @override
  Future<SearchResult> build() async => _result;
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

    test(
      'playerAmbiencePaletteProvider falls back to network when local cover file fails',
      () async {
        const srv = ServerConfig(
          id: 'srv-1',
          name: 'Test Server',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          credential: 'secret-key',
          isActive: true,
        );
        const track = Track(
          id: 't-1',
          title: 'Track One',
          artist: 'Artist',
          album: 'Album',
          coverArt: 'cov-1',
        );
        const networkPalette = AmbiencePalette(
          Color(0xFF112233),
          Color(0xFF445566),
        );
        final extractor = _StubAmbienceExtractor((key, provider, imageUrl) async {
          if (key.startsWith('file::')) {
            expect(provider, isA<FileImage>());
            return null;
          }
          expect(provider, isA<NetworkImage>());
          return networkPalette;
        });
        addTearDown(extractor.dispose);

        final downloads = DownloadsState.precomputed(
          serverId: srv.id,
          tracks: {
            track.id: OfflineTrackEntry(
              track: track,
              status: DownloadTaskStatus.completed,
              localPath: '/nonexistent/t-1.flac',
              coverPath: '/nonexistent/deleted-cover.jpg',
              lyricsJson: null,
              qualityPreset: 'original',
              format: 'flac',
              bitRate: 0,
              fileBytes: 1024,
              bytesReceived: 1024,
              totalBytes: 1024,
              addedAt: DateTime(2026),
              lastPlayedAt: DateTime(2026),
              completedAt: DateTime(2026),
            ),
          },
        );
        final playbackState = PlaybackState(
          queue: QueueState(
            items: [const QueueItem(uid: 'u-1', track: track)],
            currentIndex: 0,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            activeServerProvider.overrideWithValue(srv),
            playbackProvider.overrideWith(
              () => _StaticPlaybackNotifier(playbackState),
            ),
            downloadsProvider.overrideWith(
              () => _StaticDownloadsNotifier(downloads),
            ),
            ambienceExtractorProvider.overrideWithValue(extractor),
          ],
        );
        addTearDown(container.dispose);

        final palette = await container.read(
          playerAmbiencePaletteProvider.future,
        );
        expect(palette, same(networkPalette));
        expect(extractor.keys.length, 2);
        expect(extractor.keys.first, 'file::/nonexistent/deleted-cover.jpg');
        expect(extractor.keys.last, contains('/rest/getCoverArt.view'));
        expect(extractor.keys.last, contains('id=cov-1'));
      },
    );

    test(
      'playerAmbiencePaletteProvider resolves public share cover URI when no server is active',
      () async {
        const track = Track(
          id: 't-share',
          title: 'Shared Track',
          artist: 'Artist',
          album: 'Album',
          coverArt: 'cov-share',
        );
        const sharePalette = AmbiencePalette(
          Color(0xFF224466),
          Color(0xFF664422),
        );
        final extractor = _StubAmbienceExtractor((key, provider, imageUrl) async {
          expect(provider, isA<NetworkImage>());
          return sharePalette;
        });
        addTearDown(extractor.dispose);

        final playbackState = PlaybackState(
          queue: QueueState(
            items: [const QueueItem(uid: 'u-share', track: track)],
            currentIndex: 0,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            activeServerProvider.overrideWithValue(null),
            playbackProvider.overrideWith(
              () => _StaticPlaybackNotifier(playbackState),
            ),
            downloadsProvider.overrideWith(
              () => _StaticDownloadsNotifier(const DownloadsState()),
            ),
            ambienceExtractorProvider.overrideWithValue(extractor),
          ],
        );
        addTearDown(container.dispose);

        container.read(publicShareSessionProvider.notifier).setSession(
          const PublicShareSession(
            shareId: 'sh-42',
            baseUrl: 'https://share.example.com',
            password: 'pw',
            trackIds: {'t-share'},
          ),
        );

        final palette = await container.read(
          playerAmbiencePaletteProvider.future,
        );
        expect(palette, same(sharePalette));
        expect(extractor.keys.length, 1);
        expect(extractor.keys.single, contains('/rest/publicCover.view'));
        expect(extractor.keys.single, contains('share=sh-42'));
        expect(extractor.keys.single, contains('id=cov-share'));
        expect(extractor.keys.single, contains('pass=pw'));
      },
    );

    testWidgets(
      'HomeScreen hero slide ambience is not clobbered back to slide 0 on rebuild',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeAudio = FakePlayerService();
        addTearDown(fakeAudio.dispose);

        const srv = ServerConfig(
          id: 'srv-1',
          name: 'Test Server',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.apiKey,
          credential: 'secret-key',
          isActive: true,
        );
        const track0 = Track(
          id: 't-0',
          title: 'Hero Zero',
          artist: 'Artist 0',
          album: 'Album 0',
          coverArt: 'cov-0',
        );
        const track1 = Track(
          id: 't-1',
          title: 'Hero One',
          artist: 'Artist 1',
          album: 'Album 1',
          coverArt: 'cov-1',
        );
        const palette0 = AmbiencePalette(Color(0xFF102030), Color(0xFF302010));
        const palette1 = AmbiencePalette(Color(0xFFAA3355), Color(0xFF5533AA));
        final slide1Completer = Completer<AmbiencePalette?>();

        final extractor = _StubAmbienceExtractor((key, provider, imageUrl) {
          if (key == 'srv-1:cov-0') return Future.value(palette0);
          if (key == 'srv-1:cov-1') return slide1Completer.future;
          return Future.value(null);
        });
        addTearDown(extractor.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakeAudio),
            activeServerProvider.overrideWithValue(srv),
            homeFeedProvider.overrideWith(
              () => _StaticHomeFeedNotifier(
                const HomeFeedData(heroSongs: [track0, track1]),
              ),
            ),
            quickPicksProvider.overrideWith(
              () => _StaticQuickPicksNotifier(const []),
            ),
            starredProvider.overrideWith(
              () => _StaticStarredNotifier(const SearchResult()),
            ),
            ambienceExtractorProvider.overrideWithValue(extractor),
          ],
        );
        addTearDown(container.dispose);

        final rebuildTick = ValueNotifier<int>(0);
        addTearDown(rebuildTick.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(800, 900),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: ValueListenableBuilder<int>(
                    valueListenable: rebuildTick,
                    builder: (context, _, _) => const HomeScreen(),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(container.read(ambiencePaletteProvider), same(palette0));
        // Slide 0 is extracted immediately and adjacent slide 1 is prefetched.
        expect(extractor.keys, ['srv-1:cov-0', 'srv-1:cov-1']);

        // Swipe hero carousel to slide 1.
        await tester.drag(find.byType(PageView), const Offset(-600, 0));
        await tester.pumpAndSettle();
        final keysAfterSwipe = List<String>.from(extractor.keys);
        expect(keysAfterSwipe.last, 'srv-1:cov-1');

        // Trigger a rebuild of HomeScreen while slide 1 extraction is in flight.
        rebuildTick.value++;
        await tester.pump();
        container.invalidate(quickPicksProvider);
        await tester.pumpAndSettle();

        // Slide 0 must NOT have been re-synced on rebuild.
        expect(extractor.keys, keysAfterSwipe);

        // Completing slide 1's extraction must apply palette1 (not be dropped).
        slide1Completer.complete(palette1);
        await tester.pump();
        expect(container.read(ambiencePaletteProvider), same(palette1));
      },
    );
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
