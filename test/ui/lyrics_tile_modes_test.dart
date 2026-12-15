import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart' hide Playlist;
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:kikite/features/workspace/layout_editor_inspector.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:material_ui/material_ui.dart';

class _StaticLyricsTimingOffsetNotifier extends LyricsTimingOffsetNotifier {
  @override
  int build() => 0;
}

class _MutablePlaybackNotifier extends PlaybackNotifier {
  _MutablePlaybackNotifier(this._initial);

  final PlaybackState _initial;

  @override
  PlaybackState build() => _initial;

  void update(PlaybackState next) {
    state = next;
  }
}

const Track _sampleTrack = Track(
  id: 'track-lyrics-modes',
  title: 'Starlight Resonance',
  artist: 'Test Artist',
  album: 'Test Album',
  duration: 180,
);

final QueueState _sampleQueue = const QueueState(
  items: <QueueItem>[QueueItem(uid: 'q1', track: _sampleTrack)],
  currentIndex: 0,
);

StructuredLyrics _wordSyncedLyrics() {
  const texts = <String>[
    'First line softly begins',
    'Second active spotlight chorus line',
    'Third upcoming verse follows next',
  ];
  const starts = <int>[1000, 5000, 10000];
  const ends = <int>[4000, 9000, 14000];

  final lines = <LyricLine>[];
  final cueLines = <LyricCueLine>[];

  for (var i = 0; i < texts.length; i++) {
    final text = texts[i];
    final words = text.split(' ');
    final cues = <LyricCue>[];
    var byteOffset = 0;
    final step = (ends[i] - starts[i]) ~/ words.length;
    for (var w = 0; w < words.length; w++) {
      final word = words[w];
      final start = starts[i] + w * step;
      final end = start + step - 40;
      cues.add(
        LyricCue(
          start: start,
          end: end,
          value: word,
          byteStart: byteOffset,
          byteEnd: byteOffset + word.length - 1,
        ),
      );
      byteOffset += word.length + 1;
    }
    lines.add(LyricLine(start: starts[i], end: ends[i], value: text));
    cueLines.add(
      LyricCueLine(index: i, start: starts[i], value: text, cues: cues),
    );
  }

  return StructuredLyrics(
    displayArtist: 'Test Artist',
    displayTitle: 'Starlight Resonance',
    lang: 'en',
    synced: true,
    source: 'lrclib',
    lines: lines,
    cueLines: cueLines,
  );
}

Widget _wrapLyricsHarness({
  required Widget child,
  required _MutablePlaybackNotifier playbackNotifier,
  required List<StructuredLyrics> lyrics,
  Size boxSize = const Size(400, 300),
}) {
  return ProviderScope(
    overrides: [
      playbackProvider.overrideWith(() => playbackNotifier),
      lyricsTimingOffsetProvider.overrideWith(
        _StaticLyricsTimingOffsetNotifier.new,
      ),
      trackLyricsProvider(_sampleTrack.id).overrideWith((ref) async => lyrics),
      activeServerProvider.overrideWithValue(null),
    ],
    child: MaterialApp(
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: boxSize.width,
            height: boxSize.height,
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('WorkspaceTile lyrics getters & JSON roundtrip', () {
    test('returns expected defaults when config is empty', () {
      const tile = WorkspaceTile(
        id: 'lyrics_1',
        type: WorkspaceModuleType.lyrics,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 4,
      );

      expect(tile.lyricsStyle, 'scrolling');
      expect(tile.lyricsAlign, 'left');
      expect(tile.karaoke, isTrue);
      expect(tile.lyricsScale, 1.0);
      expect(tile.lyricsEdgeFade, isTrue);
      expect(tile.lyricsTapAction, 'seek');
      expect(tile.lyricsTapTarget, isNull);
    });

    test('parses custom values, clamps lyricsScale, and roundtrips JSON', () {
      const tile = WorkspaceTile(
        id: 'lyrics_custom',
        type: WorkspaceModuleType.lyrics,
        col: 2,
        row: 1,
        colSpan: 6,
        rowSpan: 3,
        config: <String, dynamic>{
          'lyricsStyle': 'spotlight',
          'lyricsAlign': 'center',
          'karaoke': false,
          'lyricsScale': 1.35,
          'lyricsEdgeFade': false,
          'lyricsTapAction': 'open_lyrics',
          'lyricsTapTarget': 'saved:my_full_lyrics',
        },
      );

      final roundtripped = WorkspaceTile.fromJson(
        tile.toJson(),
        cols: 12,
        rows: 8,
      );
      expect(roundtripped, isNotNull);
      expect(roundtripped!.lyricsStyle, 'spotlight');
      expect(roundtripped.lyricsAlign, 'center');
      expect(roundtripped.karaoke, isFalse);
      expect(roundtripped.lyricsScale, closeTo(1.35, 1e-6));
      expect(roundtripped.lyricsEdgeFade, isFalse);
      expect(roundtripped.lyricsTapAction, 'open_lyrics');
      expect(roundtripped.lyricsTapTarget, 'saved:my_full_lyrics');
    });

    test('falls back safely on out-of-range or invalid values', () {
      const lowTile = WorkspaceTile(
        id: 'lyrics_low',
        type: WorkspaceModuleType.lyrics,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 2,
        config: <String, dynamic>{
          'lyricsStyle': 'unknown_style',
          'lyricsAlign': 'justify',
          'lyricsScale': 0.2,
          'lyricsTapAction': 'bogus',
          'lyricsTapTarget': '   ',
        },
      );
      expect(lowTile.lyricsStyle, 'scrolling');
      expect(lowTile.lyricsAlign, 'left');
      expect(lowTile.lyricsScale, 0.7);
      expect(lowTile.lyricsTapAction, 'seek');
      expect(lowTile.lyricsTapTarget, isNull);

      const highTile = WorkspaceTile(
        id: 'lyrics_high',
        type: WorkspaceModuleType.lyrics,
        col: 0,
        row: 0,
        colSpan: 4,
        rowSpan: 2,
        config: <String, dynamic>{
          'lyricsStyle': 'caption',
          'lyricsAlign': 'right',
          'lyricsScale': 4.0,
        },
      );
      expect(highTile.lyricsStyle, 'caption');
      expect(highTile.lyricsAlign, 'right');
      expect(highTile.lyricsScale, 1.5);
    });
  });

  group('LyricsView display modes', () {
    testWidgets(
      'scrolling mode applies edgeFade ShaderMask, center alignment, karaoke: false, fontScale, and onTap',
      (tester) async {
        final pb = _MutablePlaybackNotifier(
          PlaybackState(
            queue: _sampleQueue,
            playing: false,
            position: const Duration(milliseconds: 6500),
            duration: const Duration(seconds: 180),
          ),
        );
        var tapped = 0;

        await tester.pumpWidget(
          _wrapLyricsHarness(
            playbackNotifier: pb,
            lyrics: <StructuredLyrics>[_wordSyncedLyrics()],
            boxSize: const Size(420, 320),
            child: LyricsView(
              hideToolbar: true,
              displayStyle: LyricsDisplayStyle.scrolling,
              textAlign: TextAlign.center,
              karaoke: false,
              fontScale: 1.25,
              edgeFade: true,
              onTap: () => tapped++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Edge fade uses ShaderMask with BlendMode.dstIn.
        final maskFinder = find.byWidgetPredicate(
          (w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        );
        expect(maskFinder, findsOneWidget);

        // With karaoke: false, the active word-synced line renders as a single
        // whole-line Text widget with center alignment.
        final activeTextFinder = find.text(
          'Second active spotlight chorus line',
        );
        expect(activeTextFinder, findsOneWidget);
        final activeText = tester.widget<Text>(activeTextFinder);
        expect(activeText.textAlign, TextAlign.center);

        // Tapping triggers onTap instead of seeking.
        await tester.tap(activeTextFinder);
        await tester.pump();
        expect(tapped, 1);
      },
    );

    testWidgets(
      'spotlight mode renders prev/active/next without overflow in 400x120 and 400x70 tiles and supports onTap',
      (tester) async {
        final pb = _MutablePlaybackNotifier(
          PlaybackState(
            queue: _sampleQueue,
            playing: false,
            position: const Duration(milliseconds: 6500),
            duration: const Duration(seconds: 180),
          ),
        );
        var tapped = 0;

        await tester.pumpWidget(
          _wrapLyricsHarness(
            playbackNotifier: pb,
            lyrics: <StructuredLyrics>[_wordSyncedLyrics()],
            boxSize: const Size(400, 120),
            child: LyricsView(
              hideToolbar: true,
              displayStyle: LyricsDisplayStyle.spotlight,
              textAlign: TextAlign.center,
              karaoke: false,
              fontScale: 1.35,
              onTap: () => tapped++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('First line softly begins'), findsOneWidget);
        expect(
          find.text('Second active spotlight chorus line'),
          findsOneWidget,
        );
        expect(find.text('Third upcoming verse follows next'), findsOneWidget);

        await tester.tap(find.text('Second active spotlight chorus line'));
        await tester.pump();
        expect(tapped, 1);

        // Verify ultra-compact 400x70 tile also renders with zero overflows.
        await tester.pumpWidget(
          _wrapLyricsHarness(
            playbackNotifier: pb,
            lyrics: <StructuredLyrics>[_wordSyncedLyrics()],
            boxSize: const Size(400, 70),
            child: LyricsView(
              hideToolbar: true,
              displayStyle: LyricsDisplayStyle.spotlight,
              textAlign: TextAlign.center,
              karaoke: true,
              fontScale: 1.4,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'caption mode renders single active line without overflow in 400x70 tile and responds to position updates & onTap',
      (tester) async {
        final pb = _MutablePlaybackNotifier(
          PlaybackState(
            queue: _sampleQueue,
            playing: false,
            position: const Duration(milliseconds: 6500),
            duration: const Duration(seconds: 180),
          ),
        );
        var tapped = 0;

        await tester.pumpWidget(
          _wrapLyricsHarness(
            playbackNotifier: pb,
            lyrics: <StructuredLyrics>[_wordSyncedLyrics()],
            boxSize: const Size(400, 70),
            child: LyricsView(
              hideToolbar: true,
              displayStyle: LyricsDisplayStyle.caption,
              textAlign: TextAlign.center,
              karaoke: false,
              fontScale: 1.4,
              onTap: () => tapped++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          find.text('Second active spotlight chorus line'),
          findsOneWidget,
        );
        expect(find.text('First line softly begins'), findsNothing);
        expect(find.text('Third upcoming verse follows next'), findsNothing);

        await tester.tap(find.text('Second active spotlight chorus line'));
        await tester.pump();
        expect(tapped, 1);

        // Advance playback to line 3 and verify caption updates smoothly.
        pb.update(
          PlaybackState(
            queue: _sampleQueue,
            playing: false,
            position: const Duration(milliseconds: 11500),
            duration: const Duration(seconds: 180),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Third upcoming verse follows next'), findsOneWidget);
      },
    );

    testWidgets(
      'spotlight and caption show minimal unobtrusive empty state when lyrics are missing',
      (tester) async {
        final pb = _MutablePlaybackNotifier(
          PlaybackState(
            queue: _sampleQueue,
            playing: false,
            position: Duration.zero,
            duration: const Duration(seconds: 180),
          ),
        );

        await tester.pumpWidget(
          _wrapLyricsHarness(
            playbackNotifier: pb,
            lyrics: const <StructuredLyrics>[],
            boxSize: const Size(400, 70),
            child: const LyricsView(
              hideToolbar: true,
              displayStyle: LyricsDisplayStyle.spotlight,
              textAlign: TextAlign.center,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('No lyrics'), findsOneWidget);
        expect(find.text('No lyrics found'), findsNothing);

        await tester.pumpWidget(
          _wrapLyricsHarness(
            playbackNotifier: pb,
            lyrics: const <StructuredLyrics>[],
            boxSize: const Size(400, 70),
            child: const LyricsView(
              hideToolbar: true,
              displayStyle: LyricsDisplayStyle.caption,
              textAlign: TextAlign.center,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('No lyrics found'), findsNothing);
      },
    );
  });

  group('LayoutTileInspectorContent lyrics controls', () {
    testWidgets(
      'updates display style, edge fade visibility, and tap action',
      (tester) async {
        var tile = const WorkspaceTile(
          id: 'lyrics_tile',
          type: WorkspaceModuleType.lyrics,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        );
        Map<String, dynamic>? latestConfig;

        Widget buildInspector(WorkspaceTile currentTile) {
          return MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 900,
                child: LayoutTileInspectorContent(
                  bucket: WorkspaceAspectBucket.landscape,
                  currentBucketLayout: WorkspaceBucketLayout(
                    preset: WorkspacePreset.foobarStudio,
                    tiles: <WorkspaceTile>[currentTile],
                  ),
                  tile: currentTile,
                  savedPresets: const <SavedPlayerLayoutPreset>[],
                  onUpdateGeometry: ({col, row, colSpan, rowSpan}) {},
                  onUpdateConfig: (next) {
                    latestConfig = next;
                    tile = currentTile.copyWith(config: next);
                  },
                  onDuplicateTile: () {},
                  onDeleteTile: () {},
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildInspector(tile));
        await tester.pumpAndSettle();

        // Scroll to the Lyrics section.
        final styleControl = find.byKey(
          const Key('tile-lyrics-style-segmented'),
        );
        await tester.scrollUntilVisible(
          styleControl,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(styleControl, findsOneWidget);

        // Edge fade is visible in scrolling mode.
        final edgeFadeSwitch = find.byKey(
          const Key('tile-lyrics-edge-fade-switch'),
        );
        await tester.scrollUntilVisible(
          edgeFadeSwitch,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(edgeFadeSwitch, findsOneWidget);

        // Switch display style to Spotlight -> hides Edge fade.
        await tester.scrollUntilVisible(
          styleControl,
          -150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Spotlight'));
        await tester.pumpAndSettle();
        expect(latestConfig?['lyricsStyle'], 'spotlight');

        await tester.pumpWidget(buildInspector(tile));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tile-lyrics-edge-fade-switch')),
          findsNothing,
        );

        // Select "Open full lyrics" on tap action.
        final openLyricsChip = find.byKey(
          const Key('tile-lyrics-tap-open_lyrics'),
        );
        await tester.scrollUntilVisible(
          openLyricsChip,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(openLyricsChip);
        await tester.pumpAndSettle();
        expect(latestConfig?['lyricsTapAction'], 'open_lyrics');
      },
    );
  });
}
