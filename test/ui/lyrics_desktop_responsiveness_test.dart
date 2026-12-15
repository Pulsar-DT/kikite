import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart' hide Playlist;
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart' hide Track;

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

class _FakePlayerStream implements PlayerStream {
  final playlistCtrl = StreamController<Playlist>.broadcast();
  final playingCtrl = StreamController<bool>.broadcast();
  final completedCtrl = StreamController<bool>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration>.broadcast();
  final volumeCtrl = StreamController<double>.broadcast();
  final rateCtrl = StreamController<double>.broadcast();
  final pitchCtrl = StreamController<double>.broadcast();
  final bufferingCtrl = StreamController<bool>.broadcast();
  final bufferCtrl = StreamController<Duration>.broadcast();
  final playlistModeCtrl = StreamController<PlaylistMode>.broadcast();
  final audioBitrateCtrl = StreamController<double?>.broadcast();
  final audioDeviceCtrl = StreamController<AudioDevice>.broadcast();
  final audioDevicesCtrl = StreamController<List<AudioDevice>>.broadcast();
  final errorCtrl = StreamController<String>.broadcast();
  final logCtrl = StreamController<PlayerLog>.broadcast();

  @override
  Stream<Playlist> get playlist => playlistCtrl.stream;
  @override
  Stream<bool> get playing => playingCtrl.stream;
  @override
  Stream<bool> get completed => completedCtrl.stream;
  @override
  Stream<Duration> get position => positionCtrl.stream;
  @override
  Stream<Duration> get duration => durationCtrl.stream;
  @override
  Stream<double> get volume => volumeCtrl.stream;
  @override
  Stream<double> get rate => rateCtrl.stream;
  @override
  Stream<double> get pitch => pitchCtrl.stream;
  @override
  Stream<bool> get buffering => bufferingCtrl.stream;
  @override
  Stream<Duration> get buffer => bufferCtrl.stream;
  @override
  Stream<PlaylistMode> get playlistMode => playlistModeCtrl.stream;
  @override
  Stream<double?> get audioBitrate => audioBitrateCtrl.stream;
  @override
  Stream<AudioDevice> get audioDevice => audioDeviceCtrl.stream;
  @override
  Stream<List<AudioDevice>> get audioDevices => audioDevicesCtrl.stream;
  @override
  Stream<String> get error => errorCtrl.stream;
  @override
  Stream<PlayerLog> get log => logCtrl.stream;

  Future<void> close() async {
    await playlistCtrl.close();
    await playingCtrl.close();
    await completedCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await volumeCtrl.close();
    await rateCtrl.close();
    await pitchCtrl.close();
    await bufferingCtrl.close();
    await bufferCtrl.close();
    await playlistModeCtrl.close();
    await audioBitrateCtrl.close();
    await audioDeviceCtrl.close();
    await audioDevicesCtrl.close();
    await errorCtrl.close();
    await logCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePlayer implements Player {
  _FakePlayer({Duration duration = const Duration(seconds: 60)})
    : _state = PlayerState(duration: duration);

  final _FakePlayerStream _stream = _FakePlayerStream();
  PlayerState _state;

  @override
  PlayerState get state => _state;

  @override
  PlayerStream get stream => _stream;

  @override
  PlatformPlayer? get platform => null;

  void emitPlaying(bool playing) {
    _state = _state.copyWith(playing: playing);
    _stream.playingCtrl.add(playing);
  }

  void emitBuffering(bool buffering) {
    _state = _state.copyWith(buffering: buffering);
    _stream.bufferingCtrl.add(buffering);
  }

  void emitPosition(Duration pos) {
    _state = _state.copyWith(position: pos);
    _stream.positionCtrl.add(pos);
  }

  @override
  Future<void> open(Playable playable, {bool play = true}) async {}

  @override
  Future<void> setVolume(double volume) async {
    _state = _state.copyWith(volume: volume);
  }

  @override
  Future<void> seek(Duration position) async {
    emitPosition(position);
  }

  @override
  Future<void> setRate(double rate) async {
    _state = _state.copyWith(rate: rate);
    _stream.rateCtrl.add(rate);
  }

  @override
  Future<void> pause() async {
    emitPlaying(false);
  }

  @override
  Future<void> stop() async {
    emitPlaying(false);
    emitPosition(Duration.zero);
  }

  @override
  Future<void> dispose() async {
    await _stream.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Track _testTrack() => const Track(
  id: 'track-desktop-lyrics',
  title: 'Desktop Lyrics Track',
  artist: 'Test Artist',
  album: 'Test Album',
  duration: 180,
);

List<StructuredLyrics> _lineSyncedLyrics() => const [
  StructuredLyrics(
    lang: 'en',
    synced: true,
    source: 'lrclib',
    lines: [
      LyricLine(start: 0, end: 500, value: 'First lyric line'),
      LyricLine(start: 500, end: 1000, value: 'Second lyric line'),
      LyricLine(start: 1000, end: 2500, value: 'Third lyric line'),
      LyricLine(start: 2500, end: 4000, value: 'Fourth lyric line'),
    ],
  ),
];

bool _isLineHighlighted(WidgetTester tester, String lineText) {
  final textWidget = tester.widget<Text>(find.text(lineText));
  final color = textWidget.style?.color;
  return color != null && color.a >= 0.99;
}

class _FakeLyricsPlaybackController implements PlaybackController {
  _FakeLyricsPlaybackController(this.notifier);

  final _MutablePlaybackNotifier notifier;
  final List<Duration> seekCalls = [];
  int togglePlayPauseCalls = 0;
  Completer<void>? seekGate;

  @override
  Future<void> seek(Duration position) async {
    seekCalls.add(position);
    notifier.update(notifier.state.copyWith(position: position));
    final gate = seekGate;
    if (gate != null) {
      seekGate = null;
      await gate.future;
    }
  }

  @override
  Future<void> togglePlayPause() async {
    togglePlayPauseCalls += 1;
    notifier.update(notifier.state.copyWith(playing: !notifier.state.playing));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

StructuredLyrics _buildWordSyncedSong({
  required int lineCount,
  required int wordsPerLine,
}) {
  final lines = <LyricLine>[];
  final cueLines = <LyricCueLine>[];
  for (var i = 0; i < lineCount; i++) {
    final lineStart = i * 3000;
    final lineEnd = lineStart + 2800;
    final words = <String>[
      for (var w = 0; w < wordsPerLine; w++) 'L${i}W$w',
    ];
    final text = words.join(' ');
    final cues = <LyricCue>[];
    var byteOffset = 0;
    for (var w = 0; w < wordsPerLine; w++) {
      final word = words[w];
      final start = lineStart + w * 200;
      final end = start + 180;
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
    lines.add(LyricLine(start: lineStart, end: lineEnd, value: text));
    cueLines.add(
      LyricCueLine(
        index: i,
        start: lineStart,
        value: text,
        cues: cues,
      ),
    );
  }
  return StructuredLyrics(
    lang: 'en',
    synced: true,
    source: 'lrc.red',
    lines: lines,
    cueLines: cueLines,
  );
}

void main() {
  group('LyricsView desktop responsiveness', () {
    testWidgets(
      'activates ticker for line-synced lyrics and interpolates >350ms without freezing',
      (tester) async {
        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        final notifier = _MutablePlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: true,
            position: Duration.zero,
            duration: const Duration(seconds: 180),
          ),
        );
        var nowUs = 0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playbackProvider.overrideWith(() => notifier),
              lyricsTimingOffsetProvider.overrideWith(
                _StaticLyricsTimingOffsetNotifier.new,
              ),
              activeServerProvider.overrideWithValue(null),
              trackLyricsProvider(
                track.id,
              ).overrideWith((_) async => _lineSyncedLyrics()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: Scaffold(
                body: SizedBox(
                  width: 800,
                  height: 600,
                  child: LyricsView(clockUs: () => nowUs),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Line-synced'), findsOneWidget);
        expect(_isLineHighlighted(tester, 'First lyric line'), isTrue);
        expect(_isLineHighlighted(tester, 'Second lyric line'), isFalse);

        // Advance fake clock by 600 ms (> old 350 ms clamp) with NO new
        // playbackProvider position update. Line-synced ticker must still
        // advance the active line smoothly.
        nowUs = 600 * 1000;
        await tester.pump(const Duration(milliseconds: 16));

        expect(_isLineHighlighted(tester, 'First lyric line'), isFalse);
        expect(_isLineHighlighted(tester, 'Second lyric line'), isTrue);

        // Advance to 1100 ms (still within 1200 ms clamp) with no position
        // event -> third line becomes active.
        nowUs = 1100 * 1000;
        await tester.pump(const Duration(milliseconds: 16));

        expect(_isLineHighlighted(tester, 'Second lyric line'), isFalse);
        expect(_isLineHighlighted(tester, 'Third lyric line'), isTrue);

        // Stop playback so ticker cleanly stops before teardown.
        notifier.update(notifier.state.copyWith(playing: false));
        await tester.pump();
      },
    );

    testWidgets(
      'ignores minor <60ms backwards position jitter while allowing real backwards seeks',
      (tester) async {
        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        final notifier = _MutablePlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: true,
            position: const Duration(milliseconds: 980),
            duration: const Duration(seconds: 180),
          ),
        );
        var nowUs = 0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playbackProvider.overrideWith(() => notifier),
              lyricsTimingOffsetProvider.overrideWith(
                _StaticLyricsTimingOffsetNotifier.new,
              ),
              activeServerProvider.overrideWithValue(null),
              trackLyricsProvider(
                track.id,
              ).overrideWith((_) async => _lineSyncedLyrics()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: Scaffold(
                body: SizedBox(
                  width: 800,
                  height: 600,
                  child: LyricsView(clockUs: () => nowUs),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Advance 40 ms -> interpolated position is 1020 ms (Third lyric line).
        nowUs = 40 * 1000;
        await tester.pump(const Duration(milliseconds: 16));
        expect(_isLineHighlighted(tester, 'Third lyric line'), isTrue);

        // Emit a minor 35 ms backwards jitter (985 ms < 1020 ms, diff = 35 ms < 60 ms).
        // Must NOT snap back to Second lyric line.
        notifier.update(
          notifier.state.copyWith(position: const Duration(milliseconds: 985)),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(_isLineHighlighted(tester, 'Third lyric line'), isTrue);

        // Emit a real backwards seek to 100 ms -> must immediately jump back
        // to First lyric line.
        notifier.update(
          notifier.state.copyWith(position: const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(_isLineHighlighted(tester, 'First lyric line'), isTrue);

        notifier.update(notifier.state.copyWith(playing: false));
        await tester.pump();
      },
    );

    testWidgets(
      'PointerScrollEvent pauses auto-scroll and shows Follow chip on desktop',
      (tester) async {
        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        final notifier = _MutablePlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: false,
            position: Duration.zero,
            duration: const Duration(seconds: 180),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playbackProvider.overrideWith(() => notifier),
              lyricsTimingOffsetProvider.overrideWith(
                _StaticLyricsTimingOffsetNotifier.new,
              ),
              activeServerProvider.overrideWithValue(null),
              trackLyricsProvider(
                track.id,
              ).overrideWith((_) async => _lineSyncedLyrics()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const Scaffold(
                body: SizedBox(width: 800, height: 600, child: LyricsView()),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Follow'), findsNothing);

        final scrollViewCenter = tester.getCenter(
          find.byType(SingleChildScrollView),
        );
        final mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(mouse.hover(scrollViewCenter));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 80)));
        await tester.pump();

        expect(find.text('Follow'), findsOneWidget);

        // Tap Follow to cancel the auto-resume timer cleanly before test end.
        await tester.tap(find.text('Follow'));
        await tester.pump();
        expect(find.text('Follow'), findsNothing);
      },
    );
  });

  group('LyricsView word-synced lightweight rendering & seek', () {
    testWidgets(
      'renders only active line as Wrap, inactive tap seeks to line start, active word tap seeks to word start',
      (tester) async {
        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        final notifier = _MutablePlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: true,
            position: Duration.zero,
            duration: const Duration(seconds: 300),
          ),
        );
        final ctrl = _FakeLyricsPlaybackController(notifier);
        final song = _buildWordSyncedSong(lineCount: 6, wordsPerLine: 4);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playbackProvider.overrideWith(() => notifier),
              playbackControllerProvider.overrideWithValue(ctrl),
              lyricsTimingOffsetProvider.overrideWith(
                _StaticLyricsTimingOffsetNotifier.new,
              ),
              activeServerProvider.overrideWithValue(null),
              trackLyricsProvider(track.id).overrideWith((_) async => [song]),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const Scaffold(
                body: SizedBox(width: 800, height: 600, child: LyricsView()),
              ),
            ),
          ),
        );
        await tester.pump();

        // Only the active line (line 0) uses Wrap for per-word cues, plus 1
        // footer Wrap for "Provided by ...". All 5 inactive lines are plain Text.
        expect(find.byType(Wrap), findsNWidgets(2));
        expect(find.text('L2W0 L2W1 L2W2 L2W3'), findsOneWidget);

        // Tap word 2 on the active line (line 0, word 2 starts at 400ms).
        await tester.tap(find.text('L0W2'));
        await tester.pump();
        expect(ctrl.seekCalls, [const Duration(milliseconds: 400)]);

        // Tap inactive line 2 -> seeks to line 2's first cue start (6000ms).
        await tester.tap(find.text('L2W0 L2W1 L2W2 L2W3'));
        await tester.pump();
        expect(ctrl.seekCalls, [
          const Duration(milliseconds: 400),
          const Duration(milliseconds: 6000),
        ]);

        // Now line 2 is active (uses Wrap with per-word cues) and line 0 is
        // inactive (lightweight Text).
        expect(find.byType(Wrap), findsNWidgets(2));
        expect(find.text('L0W0 L0W1 L0W2 L0W3'), findsOneWidget);
        expect(find.text('L2W3'), findsOneWidget);

        notifier.update(notifier.state.copyWith(playing: false));
        await tester.pump();
      },
    );

    testWidgets(
      'renders and seeks 80-line x 12-word lyric sheet cleanly on narrow 320px portrait without overflow',
      (tester) async {
        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        final notifier = _MutablePlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: true,
            position: Duration.zero,
            duration: const Duration(seconds: 300),
          ),
        );
        final ctrl = _FakeLyricsPlaybackController(notifier);
        final song = _buildWordSyncedSong(lineCount: 80, wordsPerLine: 12);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playbackProvider.overrideWith(() => notifier),
              playbackControllerProvider.overrideWithValue(ctrl),
              lyricsTimingOffsetProvider.overrideWith(
                _StaticLyricsTimingOffsetNotifier.new,
              ),
              activeServerProvider.overrideWithValue(null),
              trackLyricsProvider(track.id).overrideWith((_) async => [song]),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const Scaffold(
                body: SizedBox(width: 320, height: 640, child: LyricsView()),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        // Only 1 active lyric Wrap + 1 footer Wrap (not 80 Wraps!).
        expect(find.byType(Wrap), findsNWidgets(2));

        // Scroll down to line 65 and tap it to jump across 65 lines.
        final line65Text = [for (var w = 0; w < 12; w++) 'L65W$w'].join(' ');
        final line65Finder = find.text(line65Text);
        await tester.ensureVisible(line65Finder);
        await tester.pump();
        await tester.tap(line65Finder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(ctrl.seekCalls.last, const Duration(milliseconds: 65 * 3000));
        // Still only 1 active lyric Wrap + 1 footer Wrap.
        expect(find.byType(Wrap), findsNWidgets(2));

        notifier.update(notifier.state.copyWith(playing: false));
        await tester.pump();
      },
    );

    testWidgets(
      'coalesces overlapping rapid taps while paused and resumes once without pausing again',
      (tester) async {
        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        final notifier = _MutablePlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: false,
            position: Duration.zero,
            duration: const Duration(seconds: 300),
          ),
        );
        final ctrl = _FakeLyricsPlaybackController(notifier);
        final firstSeekGate = Completer<void>();
        ctrl.seekGate = firstSeekGate;
        final song = _buildWordSyncedSong(lineCount: 5, wordsPerLine: 3);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playbackProvider.overrideWith(() => notifier),
              playbackControllerProvider.overrideWithValue(ctrl),
              lyricsTimingOffsetProvider.overrideWith(
                _StaticLyricsTimingOffsetNotifier.new,
              ),
              activeServerProvider.overrideWithValue(null),
              trackLyricsProvider(track.id).overrideWith((_) async => [song]),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const Scaffold(
                body: SizedBox(width: 800, height: 600, child: LyricsView()),
              ),
            ),
          ),
        );
        await tester.pump();

        // Tap line 1 (starts first in-flight seek), then immediately tap line 3
        // before the first seek completes.
        await tester.tap(find.text('L1W0 L1W1 L1W2'));
        await tester.pump();
        await tester.tap(find.text('L3W0 L3W1 L3W2'));
        await tester.pump();

        // Second seek is queued behind the first, not fired concurrently.
        expect(ctrl.seekCalls, [const Duration(milliseconds: 3000)]);

        firstSeekGate.complete();
        await tester.pump();
        await tester.pump();

        expect(ctrl.seekCalls, [
          const Duration(milliseconds: 3000),
          const Duration(milliseconds: 9000),
        ]);
        // Must only toggle paused -> playing ONCE (never back to paused).
        expect(ctrl.togglePlayPauseCalls, 1);
        expect(notifier.state.playing, isTrue);
        expect(notifier.state.position, const Duration(milliseconds: 9000));

        notifier.update(notifier.state.copyWith(playing: false));
        await tester.pump();
      },
    );
  });

  group('MediaKitPlayerService position interpolation', () {
    test(
      'emits periodic interpolated positions while playing and stops on pause/buffering',
      () async {
        final fakePlayer = _FakePlayer(duration: const Duration(seconds: 30));
        final service = MediaKitPlayerService(player: fakePlayer);
        addTearDown(service.dispose);

        final emitted = <Duration>[];
        final sub = service.positionStream.listen(emitted.add);
        addTearDown(sub.cancel);

        fakePlayer.emitPosition(const Duration(seconds: 1));
        fakePlayer.emitPlaying(true);

        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(emitted.length, greaterThanOrEqualTo(3));
        expect(emitted.last, greaterThan(const Duration(milliseconds: 1100)));

        // Buffering stops interpolation.
        fakePlayer.emitBuffering(true);
        final countOnBuffer = emitted.length;
        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(emitted.length, countOnBuffer);

        // Resuming from buffering restarts interpolation.
        fakePlayer.emitBuffering(false);
        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(emitted.length, greaterThan(countOnBuffer));

        // Pause stops interpolation.
        fakePlayer.emitPlaying(false);
        final countOnPause = emitted.length;
        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(emitted.length, countOnPause);
      },
    );

    test(
      'suppresses <40ms backwards jitter while playing but emits real seeks',
      () async {
        final fakePlayer = _FakePlayer(duration: const Duration(seconds: 30));
        final service = MediaKitPlayerService(player: fakePlayer);
        addTearDown(service.dispose);

        final emitted = <Duration>[];
        final sub = service.positionStream.listen(emitted.add);
        addTearDown(sub.cancel);

        fakePlayer.emitPosition(const Duration(seconds: 5));
        fakePlayer.emitPlaying(true);

        await Future<void>.delayed(const Duration(milliseconds: 90));
        final latest = emitted.last;
        expect(latest, greaterThan(const Duration(seconds: 5)));

        // Minor 20 ms backwards jitter should not be emitted.
        final jitterPos = latest - const Duration(milliseconds: 20);
        fakePlayer.emitPosition(jitterPos);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(emitted.last, greaterThanOrEqualTo(latest));

        // Real seek backwards should always emit.
        await service.seek(const Duration(seconds: 2));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(emitted.last, const Duration(seconds: 2));
      },
    );

    test(
      'does not fake-advance position after loadQueue until real mpv audio progress arrives',
      () async {
        final fakePlayer = _FakePlayer(duration: const Duration(seconds: 180));
        final service = MediaKitPlayerService(player: fakePlayer);
        addTearDown(service.dispose);

        final emittedPositions = <Duration>[];
        final emittedBuffering = <bool>[];
        final posSub = service.positionStream.listen(emittedPositions.add);
        final bufSub = service.bufferingStream.listen(emittedBuffering.add);
        addTearDown(posSub.cancel);
        addTearDown(bufSub.cancel);

        await service.openPlaylist(
          [
            PlaybackTrackSource(
              uid: 'u1',
              track: _testTrack(),
              uri: 'http://127.0.0.1:4500/rest/stream?id=t1',
              quality: const ResolvedQuality(
                source: PlaybackSource.stream,
                effectiveFormat: 'flac',
                effectiveBitrate: 0,
                requestFormat: 'raw',
                requestMaxBitRate: 0,
              ),
            ),
          ],
          play: true,
        );

        // mpv emits playing=true immediately on open while still probing a
        // large lossless FLAC stream (position is still 0).
        fakePlayer.emitPlaying(true);
        fakePlayer.emitPosition(Duration.zero);

        await Future<void>.delayed(const Duration(milliseconds: 160));
        // Must report buffering and must NOT fake-advance position past 0.
        expect(service.buffering, isTrue);
        expect(emittedBuffering.last, isTrue);
        expect(
          emittedPositions.every((d) => d == Duration.zero),
          isTrue,
          reason: 'Should not interpolate before real mpv position > 0 arrives',
        );

        // Once mpv decodes audio and emits real position > 0, buffering clears
        // and interpolation resumes smoothly.
        fakePlayer.emitPosition(const Duration(milliseconds: 60));
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(service.buffering, isFalse);
        expect(emittedBuffering.last, isFalse);
        expect(
          emittedPositions.last,
          greaterThan(const Duration(milliseconds: 100)),
        );
      },
    );
  });
}
