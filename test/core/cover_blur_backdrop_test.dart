import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart' hide Playlist;
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/workspace/layout_editor_inspector.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

// Minimal valid 1x1 opaque PNG (red pixel).
final Uint8List _kOneByOnePng = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53,
  0xDE, 0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41,
  0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
  0x00, 0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D,
  0xB0, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E,
  0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _StaticPlaybackNotifier extends PlaybackNotifier {
  _StaticPlaybackNotifier(this._initial);
  final PlaybackState _initial;

  @override
  PlaybackState build() => _initial;
}

class _StaticLyricsTimingOffsetNotifier extends LyricsTimingOffsetNotifier {
  @override
  int build() => 0;
}

class _StaticWorkspaceLayoutNotifier extends WorkspaceLayoutNotifier {
  _StaticWorkspaceLayoutNotifier(this._initial);
  final WorkspaceLayoutState _initial;

  @override
  WorkspaceLayoutState build() => _initial;
}

class _StaticSettingsNotifier extends SettingsNotifier {
  _StaticSettingsNotifier(this._initial);
  final SettingsState _initial;

  @override
  SettingsState build() => _initial;
}

Widget _wrapApp(Widget child, {AppThemeMode mode = AppThemeMode.dark}) {
  return MaterialApp(
    theme: buildAppTheme(mode, AppAccent.teal),
    home: Scaffold(body: child),
  );
}

void main() {
  group('Cover Blur serialization & resolution', () {
    test('AmbienceStyle.coverBlur parses and serializes cleanly', () {
      expect(AmbienceStyle.coverBlur.id, 'cover_blur');
      expect(AmbienceStyle.coverBlur.label, 'Cover Blur');
      expect(AmbienceStyle.fromId('cover_blur'), AmbienceStyle.coverBlur);
    });

    test(
      'WorkspaceBgMode.coverBlur and bgBlur round-trip through JSON and Base64',
      () {
        const defaultStyle = WorkspaceStyleConfig();
        expect(defaultStyle.bgBlur, isNull);
        expect(defaultStyle.effectiveBgBlur, 18.0);
        expect(defaultStyle.toJson().containsKey('bgBlur'), isFalse);

        const customStyle = WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.coverBlur,
          bgBlur: 26.5,
          bgScrim: 0.55,
        );
        expect(customStyle.summaryLabel, 'Cover Blur');
        expect(customStyle.toJson()['bgMode'], 'cover_blur');
        expect(customStyle.toJson()['bgBlur'], 26.5);

        final parsed = WorkspaceStyleConfig.fromJson(customStyle.toJson());
        expect(parsed, customStyle);
        expect(parsed.hashCode, customStyle.hashCode);
        expect(parsed.bgBlur, 26.5);

        // Clamping on fromJson & copyWith
        final clampedHigh = WorkspaceStyleConfig.fromJson(const {
          'bgMode': 'cover_blur',
          'bgBlur': 999,
        });
        expect(clampedHigh.bgBlur, WorkspaceStyleConfig.maxBgBlur);

        final clampedLow = customStyle.copyWith(bgBlur: -10);
        expect(clampedLow.bgBlur, WorkspaceStyleConfig.minBgBlur);

        final cleared = customStyle.copyWith(clearBgBlur: true);
        expect(cleared.bgBlur, isNull);
        expect(cleared.toJson().containsKey('bgBlur'), isFalse);

        // Full preset share-code (Base64) round-trip
        final layoutsByBucket = {
          for (final b in WorkspaceAspectBucket.values)
            b: WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, b),
        };
        final encoded = encodePlayerLayoutPresetBase64(
          name: 'Cover Blur Test',
          layoutsByBucket: layoutsByBucket,
          style: customStyle,
        );
        final decoded = decodePlayerLayoutPresetBase64(encoded);
        expect(decoded, isNotNull);
        expect(decoded!.style.bgMode, WorkspaceBgMode.coverBlur);
        expect(decoded.style.bgBlur, 26.5);
        expect(decoded.style.clampedBgScrim, closeTo(0.55, 0.001));
      },
    );

    test(
      'resolveWorkspaceTheme produces coverBlur ambience and readable light foreground',
      () {
        final lightBase = AppColors.from(AppThemeMode.light, AppAccent.teal);
        const style = WorkspaceStyleConfig(bgMode: WorkspaceBgMode.coverBlur);
        final resolved = resolveWorkspaceTheme(
          base: lightBase,
          style: style,
          palette: null,
        );
        expect(resolved.ambienceStyle, AmbienceStyle.coverBlur);
        expect(resolved.solidBackgroundColor, isNull);
        expect(resolved.scrimOpacity, closeTo(0.45, 0.001));
        expect(resolved.colors.isLight, isFalse);
        expect(resolved.colors.text, const Color(0xFFF8F9FA));
      },
    );
  });

  group('Cover Blur backdrop widgets', () {
    testWidgets(
      'WorkspaceStyleBackdrop renders ImageFiltered + Image with MemoryImage',
      (tester) async {
        final base = AppColors.from(AppThemeMode.dark, AppAccent.teal);
        const style = WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.coverBlur,
          bgBlur: 20.0,
          bgScrim: 0.5,
        );
        final resolved = resolveWorkspaceTheme(
          base: base,
          style: style,
          palette: null,
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              height: 240,
              child: WorkspaceStyleBackdrop(
                baseColors: base,
                style: style,
                resolvedTheme: resolved,
                palette: null,
                coverImageProvider: MemoryImage(_kOneByOnePng),
                isDesktopLayout: false,
                child: const Center(child: Text('Player Content')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Player Content'), findsOneWidget);
        expect(find.byType(CoverBlurLayer), findsOneWidget);
        expect(find.byType(ImageFiltered), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
      },
    );

    testWidgets(
      'WorkspaceStyleBackdrop skips ImageFiltered when bgBlur is 0',
      (tester) async {
        final base = AppColors.from(AppThemeMode.dark, AppAccent.teal);
        const style = WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.coverBlur,
          bgBlur: 0.0,
        );
        final resolved = resolveWorkspaceTheme(
          base: base,
          style: style,
          palette: null,
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              height: 240,
              child: WorkspaceStyleBackdrop(
                baseColors: base,
                style: style,
                resolvedTheme: resolved,
                palette: null,
                coverImageProvider: MemoryImage(_kOneByOnePng),
                isDesktopLayout: false,
                child: const Center(child: Text('Sharp Cover')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(CoverBlurLayer), findsOneWidget);
        expect(find.byType(ImageFiltered), findsNothing);
        expect(find.byType(Image), findsOneWidget);
      },
    );

    testWidgets(
      'WorkspaceStyleBackdrop falls back gracefully when coverImageProvider is null',
      (tester) async {
        final base = AppColors.from(AppThemeMode.dark, AppAccent.teal);
        const style = WorkspaceStyleConfig(bgMode: WorkspaceBgMode.coverBlur);
        final resolved = resolveWorkspaceTheme(
          base: base,
          style: style,
          palette: null,
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              height: 240,
              child: WorkspaceStyleBackdrop(
                baseColors: base,
                style: style,
                resolvedTheme: resolved,
                palette: null,
                coverImageProvider: null,
                isDesktopLayout: false,
                child: const Center(child: Text('Fallback Content')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Fallback Content'), findsOneWidget);
        expect(find.byType(CoverBlurLayer), findsNothing);
        expect(find.byType(AmbienceBackdrop), findsOneWidget);
      },
    );

    testWidgets(
      'AmbienceBackdrop renders Cover Blur with MemoryImage and falls back when null',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              height: 240,
              child: AmbienceBackdrop(
                style: AmbienceStyle.coverBlur,
                palette: const AmbiencePalette(
                  Color(0xFF335577),
                  Color(0xFF112233),
                ),
                coverImageProvider: MemoryImage(_kOneByOnePng),
                fullBleed: true,
                child: const Center(child: Text('Ambience Cover')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Ambience Cover'), findsOneWidget);
        expect(find.byType(CoverBlurLayer), findsOneWidget);
        expect(find.byType(ImageFiltered), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);

        // Null cover provider falls back cleanly without CoverBlurLayer
        await tester.pumpWidget(
          _wrapApp(
            const SizedBox(
              width: 320,
              height: 240,
              child: AmbienceBackdrop(
                style: AmbienceStyle.coverBlur,
                palette: AmbiencePalette(Color(0xFF335577), Color(0xFF112233)),
                coverImageProvider: null,
                fullBleed: true,
                child: Center(child: Text('Ambience Fallback')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Ambience Fallback'), findsOneWidget);
        expect(find.byType(CoverBlurLayer), findsNothing);
      },
    );
  });

  group('Fullscreen lyrics background & independent lyrics tab style', () {
    test('WorkspaceTile lyrics config getters have expected defaults & round-trip', () {
      const defaultTile = WorkspaceTile(
        id: 'lyr-1',
        type: WorkspaceModuleType.lyrics,
        col: 0,
        row: 0,
        colSpan: 6,
        rowSpan: 8,
      );
      expect(defaultTile.hideBgInFullscreen, isTrue);
      expect(defaultTile.lyricsBackgroundStyle, 'inherit');
      expect(defaultTile.lyricsCustomBgHex, isNull);

      final customTile = defaultTile.copyWith(
        config: const {
          'showQueueTab': true,
          'hideBgInFullscreen': false,
          'lyricsBackgroundStyle': 'custom',
          'lyricsCustomBgHex': '#223344',
        },
      );
      final roundTripped = WorkspaceTile.fromJson(
        customTile.toJson(),
        cols: 12,
        rows: 8,
      );
      expect(roundTripped, isNotNull);
      expect(roundTripped!.hideBgInFullscreen, isFalse);
      expect(roundTripped.lyricsBackgroundStyle, 'custom');
      expect(roundTripped.lyricsCustomBgHex, '#223344');
    });

    testWidgets(
      'Tabbed Queue|Lyrics panel applies independent lyricsBackgroundStyle and hides bg in fullscreen',
      (tester) async {
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        const track = Track(
          id: 'tr-1',
          title: 'Test Song',
          artist: 'Test Artist',
          album: 'Test Album',
          duration: 180,
        );
        final playback = const PlaybackState(
          queue: QueueState(
            items: [QueueItem(uid: 'u1', track: track)],
            currentIndex: 0,
          ),
        );

        SavedPlayerLayoutPreset buildPreset({
          bool hideBgInFullscreen = true,
          String lyricsBackgroundStyle = 'custom',
          String? lyricsCustomBgHex = '#223344',
        }) {
          final tile = WorkspaceTile(
            id: 'tabbed-lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 0,
            colSpan: 12,
            rowSpan: 8,
            config: {
              'showQueueTab': true,
              'bgStyle': 'panel',
              'showBorder': true,
              'hideBgInFullscreen': hideBgInFullscreen,
              'lyricsBackgroundStyle': lyricsBackgroundStyle,
              'lyricsCustomBgHex': ?lyricsCustomBgHex,
            },
          );
          final bucketLayout = WorkspaceBucketLayout(
            preset: WorkspacePreset.custom,
            tiles: [tile],
          );
          return SavedPlayerLayoutPreset(
            id: 'saved:test_tabbed',
            name: 'Test Tabbed',
            layoutsByBucket: {
              for (final b in WorkspaceAspectBucket.values) b: bucketLayout,
            },
          );
        }

        Future<void> pumpWorkspace({
          required SavedPlayerLayoutPreset preset,
          required bool fullscreen,
          required bool controlsVisible,
          String defaultTab = 'queue',
        }) async {
          final layoutState = WorkspaceLayoutState(
            savedPresets: [preset],
            layoutsByBucket: preset.layoutsByBucket,
          );
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey(
                'scope-${preset.id}-$fullscreen-$controlsVisible-$defaultTab-${preset.layoutsByBucket.values.first.tiles.first.hideBgInFullscreen}',
              ),
              overrides: [
                playerServiceProvider.overrideWithValue(fakePlayer),
                playbackProvider.overrideWith(
                  () => _StaticPlaybackNotifier(playback),
                ),
                workspaceLayoutProvider.overrideWith(
                  () => _StaticWorkspaceLayoutNotifier(layoutState),
                ),
                settingsProvider.overrideWith(
                  () => _StaticSettingsNotifier(
                    SettingsState(
                      expandedPlayerLayout: preset.id,
                      expandedDefaultPanelTab: defaultTab,
                    ),
                  ),
                ),
                lyricsTimingOffsetProvider.overrideWith(
                  _StaticLyricsTimingOffsetNotifier.new,
                ),
                trackLyricsProvider.overrideWith(
                  (ref, _) async => const <StructuredLyrics>[],
                ),
                playerAmbiencePaletteProvider.overrideWith((ref) async => null),
                playerCoverImageProvider.overrideWith((ref) async => null),
              ],
              child: _wrapApp(
                SizedBox(
                  width: 600,
                  height: 400,
                  child: ModularWorkspaceScreen(
                    embeddedInPlayer: true,
                    paintOwnBackdrop: false,
                    fullscreen: fullscreen,
                    controlsVisible: controlsVisible,
                    layoutIdOverride: preset.id,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        final preset = buildPreset();

        // 1. Non-fullscreen on Queue tab -> uses 'panel' background & shows border
        await pumpWorkspace(
          preset: preset,
          fullscreen: false,
          controlsVisible: true,
          defaultTab: 'queue',
        );
        Container surface = tester.widget<Container>(
          find.byKey(const Key('tabbed-queue-lyrics-surface')),
        );
        BoxDecoration deco = surface.decoration! as BoxDecoration;
        expect(deco.color, isNot(Colors.transparent));
        expect(deco.color, isNot(const Color(0xFF223344)));
        expect(deco.border, isNotNull);

        // 2. Tap Lyrics tab -> switches independently to custom '#223344'
        await tester.tap(find.text('Lyrics'));
        await tester.pumpAndSettle();
        surface = tester.widget<Container>(
          find.byKey(const Key('tabbed-queue-lyrics-surface')),
        );
        deco = surface.decoration! as BoxDecoration;
        expect(deco.color, const Color(0xFF223344));
        expect(deco.border, isNotNull);

        // 3. Fullscreen on Lyrics tab with hideBgInFullscreen: true -> transparent & borderless
        await pumpWorkspace(
          preset: preset,
          fullscreen: true,
          controlsVisible: false,
          defaultTab: 'lyrics',
        );
        surface = tester.widget<Container>(
          find.byKey(const Key('tabbed-queue-lyrics-surface')),
        );
        deco = surface.decoration! as BoxDecoration;
        expect(deco.color, Colors.transparent);
        expect(deco.border, isNull);
        // Tab bar collapsed when !controlsVisible in fullscreen lyrics
        expect(find.text('Lyrics'), findsNothing);

        // 4. Fullscreen on Lyrics tab with hideBgInFullscreen: false -> keeps background & border
        await pumpWorkspace(
          preset: buildPreset(hideBgInFullscreen: false),
          fullscreen: true,
          controlsVisible: true,
          defaultTab: 'lyrics',
        );
        surface = tester.widget<Container>(
          find.byKey(const Key('tabbed-queue-lyrics-surface')),
        );
        deco = surface.decoration! as BoxDecoration;
        expect(deco.color, const Color(0xFF223344));
        expect(deco.border, isNotNull);
      },
    );

    testWidgets(
      'Layout editor inspector exposes Cover Blur slider and lyrics tab background controls',
      (tester) async {
        WorkspaceStyleConfig currentStyle = const WorkspaceStyleConfig(
          bgMode: WorkspaceBgMode.coverBlur,
        );
        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              height: 560,
              child: StatefulBuilder(
                builder: (context, setState) => LayoutStyleInspectorContent(
                  style: currentStyle,
                  bucket: WorkspaceAspectBucket.landscape,
                  bucketLayout: const WorkspaceBucketLayout(
                    preset: WorkspacePreset.custom,
                    tiles: [],
                  ),
                  onUpdateStyle: (next) => setState(() => currentStyle = next),
                  onUpdateBucketAspectRatio: (_, _) {},
                  onUpdateGridScale: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cover Blur'), findsOneWidget);
        expect(find.text('Blur strength'), findsOneWidget);
        expect(find.byKey(const Key('preset-bg-blur-slider')), findsOneWidget);
        expect(find.text('Scrim / Intensity'), findsOneWidget);

        // Tile inspector for tabbed Queue|Lyrics tile
        WorkspaceTile currentTile = const WorkspaceTile(
          id: 'lyr-tab',
          type: WorkspaceModuleType.lyrics,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 8,
          config: {'showQueueTab': true},
        );
        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              height: 560,
              child: StatefulBuilder(
                builder: (context, setState) => LayoutTileInspectorContent(
                  tile: currentTile,
                  bucket: WorkspaceAspectBucket.landscape,
                  currentBucketLayout: WorkspaceBucketLayout(
                    preset: WorkspacePreset.custom,
                    tiles: [currentTile],
                  ),
                  savedPresets: const [],
                  onUpdateGeometry: ({col, row, colSpan, rowSpan}) {},
                  onUpdateConfig: (nextCfg) => setState(
                    () => currentTile = currentTile.copyWith(config: nextCfg),
                  ),
                  onDuplicateTile: () {},
                  onDeleteTile: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final hideBgSwitch = find.byKey(
          const Key('tile-lyrics-hide-bg-fullscreen-switch'),
        );
        await tester.scrollUntilVisible(
          hideBgSwitch,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(hideBgSwitch, findsOneWidget);

        final frostedChip = find.byKey(const Key('tile-lyrics-bg-blur'));
        await tester.scrollUntilVisible(
          frostedChip,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(frostedChip);
        await tester.pumpAndSettle();
        await tester.tap(frostedChip);
        await tester.pumpAndSettle();
        expect(currentTile.lyricsBackgroundStyle, 'blur');
      },
    );
  });
}
