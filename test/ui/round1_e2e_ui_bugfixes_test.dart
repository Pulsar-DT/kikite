import 'package:drift/native.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/auth/auth_screens.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/settings/sections/downloads_settings_section.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

class _StaticLyricsTimingOffsetNotifier extends LyricsTimingOffsetNotifier {
  @override
  int build() => 0;
}

class _StaticPlaybackNotifier extends PlaybackNotifier {
  _StaticPlaybackNotifier(this._initial);

  final PlaybackState _initial;

  @override
  PlaybackState build() => _initial;

  void update(PlaybackState next) {
    state = next;
  }
}

class _StaticSettingsNotifier extends SettingsNotifier {
  _StaticSettingsNotifier(this._initial);

  final SettingsState _initial;

  @override
  SettingsState build() => _initial;
}

class _StaticDownloadsNotifier extends DownloadsNotifier {
  @override
  DownloadsState build() => const DownloadsState();
}

Track _testTrack() => const Track(
  id: 'tr-aiaia',
  title: 'AiAiA',
  artist: 'Test Artist',
  album: 'Test Album',
  duration: 180,
);

List<StructuredLyrics> _wordSyncedLongCjkLyrics() => const [
  StructuredLyrics(
    synced: true,
    lang: 'ja',
    source: 'lrc.red',
    timing: 'word',
    lines: [
      LyricLine(start: 0, value: '信じられない落差のダウンフォール'),
      LyricLine(start: 4200, value: '信じられない落差のダウンフォール next'),
    ],
    cueLines: [
      LyricCueLine(
        index: 0,
        start: 0,
        end: 4000,
        value: '信じられない落差のダウンフォール',
        cues: [
          LyricCue(
            start: 0,
            end: 4000,
            value: '信じられない落差のダウンフォール',
          ),
        ],
      ),
      LyricCueLine(
        index: 1,
        start: 4200,
        end: 8000,
        value: '信じられない落差のダウンフォール next',
        cues: [
          LyricCue(
            start: 4200,
            end: 7000,
            value: '信じられない落差のダウンフォール',
          ),
          LyricCue(
            start: 7000,
            end: 8000,
            value: 'next',
          ),
        ],
      ),
    ],
  ),
];

void main() {
  group('Round 1 E2E UI bugfixes', () {
    testWidgets(
      'word-synced lyrics with long unspaced CJK cue wraps at 366px width with zero RenderFlex overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details);
        };

        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );
        // Position mid-way through the first long CJK cue so the active
        // karaoke Stack + ClipRect path is exercised alongside the inactive
        // line with a trailing space gap.
        final pbState = PlaybackState(
          queue: queue,
          playing: false,
          position: const Duration(milliseconds: 1800),
          duration: const Duration(seconds: 180),
        );

        tester.view.physicalSize = const Size(366, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                playbackProvider.overrideWith(
                  () => _StaticPlaybackNotifier(pbState),
                ),
                lyricsTimingOffsetProvider.overrideWith(
                  _StaticLyricsTimingOffsetNotifier.new,
                ),
                activeServerProvider.overrideWithValue(null),
                trackLyricsProvider(
                  track.id,
                ).overrideWith((_) async => _wordSyncedLongCjkLyrics()),
              ],
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
                home: const Scaffold(
                  body: SizedBox(
                    width: 366,
                    height: 780,
                    child: LyricsView(),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        } finally {
          FlutterError.onError = prevOnError;
        }

        expect(find.text('Word-synced'), findsOneWidget);
        expect(find.text('信じられない落差のダウンフォール'), findsWidgets);
        expect(
          errors,
          isEmpty,
          reason:
              'Expected zero FlutterError / RenderFlex overflow errors, got: '
              '${errors.map((e) => e.exceptionAsString()).join('\n')}',
        );
      },
    );

    testWidgets(
      'DownloadsSettingsSection hides Downloads folder picker on iOS',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsProvider.overrideWith(
                () => _StaticSettingsNotifier(const SettingsState()),
              ),
              downloadsProvider.overrideWith(_StaticDownloadsNotifier.new),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const Scaffold(
                body: SingleChildScrollView(child: DownloadsSettingsSection()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Offline storage & downloads'), findsOneWidget);
        expect(find.text('Downloads folder'), findsNothing);
        expect(find.text('Choose folder…'), findsNothing);
      },
    );

    testWidgets(
      'OnboardingScreen fits Connect button inside iPhone 18 Pro viewport with scrolledUnderElevation',
      (tester) async {
        tester.view.physicalSize = const Size(393, 874);
        tester.view.devicePixelRatio = 1.0;
        tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const OnboardingScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final connectFinder = find.widgetWithText(FilledButton, 'Connect');
        expect(connectFinder, findsOneWidget);
        final rect = tester.getRect(connectFinder);
        // Must sit cleanly above the bottom safe-area edge (874 - 34 = 840).
        expect(rect.bottom, lessThanOrEqualTo(840.0));

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.scrolledUnderElevation, greaterThan(0));
      },
    );

    testWidgets(
      'MiniPlayerBar and ExpandedPlayerOverlay primary Play/Pause buttons expose Play and Pause semantics labels',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final track = _testTrack();
        final queue = QueueState(
          items: [QueueItem(uid: 'q1', track: track)],
          currentIndex: 0,
        );

        final notifier = _StaticPlaybackNotifier(
          PlaybackState(
            queue: queue,
            playing: false,
            duration: const Duration(seconds: 180),
          ),
        );

        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              playbackProvider.overrideWith(() => notifier),
              settingsProvider.overrideWith(
                () => _StaticSettingsNotifier(const SettingsState()),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.purple),
              home: const Scaffold(
                body: Column(
                  children: [
                    Expanded(child: ExpandedPlayerOverlay()),
                    MiniPlayerBar(),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(MiniPlayerBar),
            matching: find.bySemanticsLabel('Play'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ExpandedPlayerOverlay),
            matching: find.bySemanticsLabel('Play'),
          ),
          findsWidgets,
        );

        notifier.update(notifier.state.copyWith(playing: true));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(MiniPlayerBar),
            matching: find.bySemanticsLabel('Pause'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ExpandedPlayerOverlay),
            matching: find.bySemanticsLabel('Pause'),
          ),
          findsWidgets,
        );
      },
    );

    test('readableArtistAccentColor lifts muted light-art accents for high contrast', () {
      // Muted grey/pastel accent produced by light cover art in dark mode.
      const mutedGrey = Color(0xFF8C8C94);
      final liftedDark = readableArtistAccentColor(mutedGrey, isLight: false);
      expect(liftedDark.computeLuminance(), greaterThan(0.60));

      // Low-luminance deep blue accent in dark mode.
      const deepBlue = Color(0xFF2B6CB0);
      final liftedBlue = readableArtistAccentColor(deepBlue, isLight: false);
      expect(liftedBlue.computeLuminance(), greaterThan(0.55));

      // Light mode should darken light accents for readability on light surfaces.
      const pastelLavender = Color(0xFF9E94C8);
      final darkenedLight = readableArtistAccentColor(
        pastelLavender,
        isLight: true,
      );
      expect(darkenedLight.computeLuminance(), lessThan(0.16));
    });
  });
}
