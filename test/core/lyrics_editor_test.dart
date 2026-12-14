import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/lyrics/lrc_editor_model.dart';
import 'package:kikite/features/lyrics/lyrics_editor_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-onzoku',
  name: 'Onzoku Local',
  baseUrl: 'http://localhost:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  serverType: 'onzoku',
  isAdmin: true,
);

const _testTrack = Track(
  id: 'tr-101',
  title: 'Night Drive',
  artists: [ArtistRef(id: 'ar-1', name: 'Synthwave')],
  album: 'Neon',
  duration: 210,
);

void main() {
  group('LRC timestamp helpers & parser/serializer', () {
    test('formatLrcTimestamp and parseLrcTimestamp round-trip cleanly', () {
      expect(formatLrcTimestamp(0), '[00:00.00]');
      expect(formatLrcTimestamp(-500), '[00:00.00]');
      expect(formatLrcTimestamp(12340), '[00:12.34]');
      expect(formatLrcTimestamp(75050), '[01:15.05]');

      expect(parseLrcTimestamp('[00:12.34]'), 12340);
      expect(parseLrcTimestamp('01:15.05'), 75050);
      expect(parseLrcTimestamp('[02:03.456]'), 123456);
      expect(parseLrcTimestamp('[00:05]'), 5000);
      expect(parseLrcTimestamp('invalid'), isNull);
      expect(parseLrcTimestamp('[00:65.00]'), isNull);
    });

    test('parseLrcDocument / serializeLrcDocument round-trip with metadata, unsynced lines, and word-marker stripping', () {
      const raw = '''
[ar:Synthwave]
[ti:Night Drive]
[al:Neon]
[00:01.50] <00:01.50>Driving <00:02.10>through the night
[00:05.00][00:45.00] Neon lights
Plain unsynced bridge
''';
      final doc = parseLrcDocument(raw);
      expect(doc.metaTags.length, 3);
      expect(doc.metaTags[0], const LrcMetaTag(key: 'ar', value: 'Synthwave'));
      expect(doc.metaTags[1], const LrcMetaTag(key: 'ti', value: 'Night Drive'));
      expect(doc.metaTags[2], const LrcMetaTag(key: 'al', value: 'Neon'));

      expect(doc.lines.length, 4);
      expect(doc.lines[0].timeMs, 1500);
      expect(doc.lines[0].text, 'Driving through the night');
      expect(doc.lines[1].timeMs, 5000);
      expect(doc.lines[1].text, 'Neon lights');
      expect(doc.lines[2].timeMs, 45000);
      expect(doc.lines[2].text, 'Neon lights');
      expect(doc.lines[3].timeMs, isNull);
      expect(doc.lines[3].text, 'Plain unsynced bridge');

      final serialized = serializeLrcDocument(doc);
      expect(
        serialized,
        '[ar:Synthwave]\n'
        '[ti:Night Drive]\n'
        '[al:Neon]\n'
        '[00:01.50] Driving through the night\n'
        '[00:05.00] Neon lights\n'
        '[00:45.00] Neon lights\n'
        'Plain unsynced bridge',
      );
    });

    test('stripTimestampsFromRaw strips tags, metadata, and word markers', () {
      const raw = '''
[ar:Artist]
[00:01.00] <00:01.00>Hello <00:01.50>world
[00:04.20] Second line
''';
      expect(stripTimestampsFromRaw(raw), 'Hello world\nSecond line');
    });

    test('shiftAllTimestamps shifts lines and words, clamps at 0ms, and strips [offset:...]', () {
      final doc = LrcDocument(
        metaTags: const [
          LrcMetaTag(key: 'ti', value: 'Test'),
          LrcMetaTag(key: 'offset', value: '+250'),
        ],
        lines: [
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: 300,
            text: 'Hello world',
            words: const [
              LrcEditableWord(text: 'Hello', startMs: 300, endMs: 600),
              LrcEditableWord(text: 'world', startMs: 700, endMs: 1100),
            ],
          ),
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: 2500,
            text: 'Second line',
          ),
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: null,
            text: 'Unsynced',
          ),
        ],
      );

      final plus = doc.shiftAllTimestamps(500);
      expect(plus.metaTags.length, 1);
      expect(plus.metaTags.single.key, 'ti');
      expect(plus.lines[0].timeMs, 800);
      expect(plus.lines[0].words[0].startMs, 800);
      expect(plus.lines[0].words[0].endMs, 1100);
      expect(plus.lines[0].words[1].startMs, 1200);
      expect(plus.lines[1].timeMs, 3000);
      expect(plus.lines[2].timeMs, isNull);

      final minus = doc.shiftAllTimestamps(-500);
      expect(minus.lines[0].timeMs, 0);
      expect(minus.lines[0].words[0].startMs, 0);
      expect(minus.lines[0].words[0].endMs, 100);
      expect(minus.lines[0].words[1].startMs, 200);
      expect(minus.lines[1].timeMs, 2000);
      expect(minus.lines[2].timeMs, isNull);
    });

    test('parseLyricsfileYaml and serializeLyricsfileYaml round-trip word sync', () {
      const yaml = '''
metadata:
  language: en
lines:
  - text: "Hello world"
    start_ms: 1200
    words:
      - text: "Hello"
        start_ms: 1200
        end_ms: 1650
      - text: "world"
        start_ms: 1700
  - text: "Second line"
    start_ms: 3500
    words:
      - text: "Second"
        start_ms: 3500
      - text: "line"
        start_ms: 3950
''';
      final fallback = parseLrcDocument('[ar:Artist]\n[ti:Song]');
      final doc = parseLyricsfileYaml(yaml, fallbackDoc: fallback);

      expect(doc.language, 'en');
      expect(doc.metaTags.length, 2);
      expect(doc.hasWordTimestamps, isTrue);
      expect(doc.lines.length, 2);
      expect(doc.lines[0].text, 'Hello world');
      expect(doc.lines[0].timeMs, 1200);
      expect(doc.lines[0].words.length, 2);
      expect(doc.lines[0].words[0].text, 'Hello');
      expect(doc.lines[0].words[0].startMs, 1200);
      expect(doc.lines[0].words[0].endMs, 1650);
      expect(doc.lines[0].words[1].text, 'world');
      expect(doc.lines[0].words[1].startMs, 1700);
      expect(doc.lines[0].words[1].endMs, isNull);

      final outYaml = serializeLyricsfileYaml(doc);
      final reparsed = parseLyricsfileYaml(outYaml);
      expect(reparsed.language, 'en');
      expect(reparsed.lines.length, 2);
      expect(reparsed.lines[0].words[0].startMs, 1200);
      expect(reparsed.lines[0].words[0].endMs, 1650);
      expect(reparsed.lines[1].words[1].startMs, 3950);
    });

    test(
      'mergeWordSyncIntoLrcDocument preserves unstamped lines and attaches word timestamps',
      () {
        const lrc = '''
[ar:Synthwave]
[ti:Night Drive]
[00:01.23] Hello world
Unstamped bridge line
[00:10.00] Chorus line
Chorus line
[00:20.00] Chorus line
Final unstamped outro
''';
        final lrcDoc = parseLrcDocument(lrc);
        final docToSave = lrcDoc.copyWith(
          language: 'en',
          lines: [
            lrcDoc.lines[0].copyWith(
              timeMs: 1234, // rounds to [00:01.23] = 1230ms in LRC
              words: const [
                LrcEditableWord(text: 'Hello ', startMs: 1234, endMs: 1600),
                LrcEditableWord(text: 'world', startMs: 1650, endMs: 2000),
              ],
            ),
            lrcDoc.lines[1], // unstamped
            lrcDoc.lines[2].copyWith(
              words: const [
                LrcEditableWord(text: 'Chorus ', startMs: 10000),
                LrcEditableWord(text: 'line', startMs: 10500),
              ],
            ),
            lrcDoc.lines[3], // unstamped duplicate chorus
            lrcDoc.lines[4].copyWith(
              words: const [
                LrcEditableWord(text: 'Chorus ', startMs: 20000),
                LrcEditableWord(text: 'line', startMs: 20600),
              ],
            ),
            lrcDoc.lines[5], // unstamped outro
          ],
        );

        final savedLrc = serializeLrcDocument(docToSave);
        final savedYaml = serializeLyricsfileYaml(docToSave);

        final reloadedLrc = parseLrcDocument(savedLrc);
        final reloadedYaml = parseLyricsfileYaml(
          savedYaml,
          fallbackDoc: reloadedLrc,
        );
        final merged = mergeWordSyncIntoLrcDocument(reloadedLrc, reloadedYaml);

        expect(merged.language, 'en');
        expect(merged.metaTags.length, 2);
        expect(merged.lines.length, 6);

        // Line 0: matched within 10ms tolerance, preserves exact YAML ms + words.
        expect(merged.lines[0].text, 'Hello world');
        expect(merged.lines[0].timeMs, 1234);
        expect(merged.lines[0].words.length, 2);
        expect(merged.lines[0].words[0].startMs, 1234);

        // Line 1: unstamped bridge preserved.
        expect(merged.lines[1].text, 'Unstamped bridge line');
        expect(merged.lines[1].timeMs, isNull);
        expect(merged.lines[1].words, isEmpty);

        // Line 2: first chorus matched by timestamp + text.
        expect(merged.lines[2].timeMs, 10000);
        expect(merged.lines[2].words[1].startMs, 10500);

        // Line 3: unstamped duplicate chorus NOT hijacked by line 4's words.
        expect(merged.lines[3].text, 'Chorus line');
        expect(merged.lines[3].timeMs, isNull);
        expect(merged.lines[3].words, isEmpty);

        // Line 4: second chorus matched by timestamp + text.
        expect(merged.lines[4].timeMs, 20000);
        expect(merged.lines[4].words[1].startMs, 20600);

        // Line 5: unstamped outro preserved.
        expect(merged.lines[5].text, 'Final unstamped outro');
        expect(merged.lines[5].timeMs, isNull);
      },
    );
  });

  group('SubsonicClient Onzoku raw lyrics API', () {
    test('getOnzokuRawLyrics, saveOnzokuLyrics, and refetchOnzokuLyrics', () async {
      final requests = <http.Request>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add(req);
          if (req.url.path == '/rest/onzoku/lyrics/raw') {
            return http.Response(
              jsonEncode({
                'trackId': 'tr-101',
                'title': 'Night Drive',
                'artist': 'Synthwave',
                'source': 'sidecar',
                'path': '/music/night.lrc',
                'lrc': '[00:01.00] First line',
                'lyricsfile': '',
                'hasWordSync': false,
                'writable': true,
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/lyrics/save') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'trackId': body['id'],
                'title': 'Night Drive',
                'artist': 'Synthwave',
                'source': 'sidecar',
                'lrc': body['lrc'],
                'lyricsfile': body['lyricsfile'] ?? '',
                'hasWordSync': (body['lyricsfile'] as String? ?? '').isNotEmpty,
                'writable': true,
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/lyrics/refetch') {
            return http.Response(
              jsonEncode({
                'trackId': 'tr-101',
                'title': 'Night Drive',
                'artist': 'Synthwave',
                'source': 'lrclib',
                'lrc': '[00:02.00] Refetched line',
                'writable': true,
              }),
              200,
            );
          }
          return http.Response('not found', 404);
        }),
      );

      final raw = await client.getOnzokuRawLyrics('tr-101');
      expect(raw.trackId, 'tr-101');
      expect(raw.source, 'sidecar');
      expect(raw.writable, isTrue);
      expect(raw.lrc, '[00:01.00] First line');

      final saved = await client.saveOnzokuLyrics(
        trackId: 'tr-101',
        lrc: '[00:01.50] Edited',
        lyricsfile: '',
      );
      expect(saved.lrc, '[00:01.50] Edited');
      final saveReq = requests[1];
      expect(saveReq.method, 'POST');
      expect(jsonDecode(saveReq.body), {
        'id': 'tr-101',
        'lrc': '[00:01.50] Edited',
        'lyricsfile': '',
      });

      final refetched = await client.refetchOnzokuLyrics('tr-101');
      expect(refetched.source, 'lrclib');
      expect(refetched.lrc, '[00:02.00] Refetched line');
      expect(requests[2].method, 'POST');
      expect(jsonDecode(requests[2].body), {'id': 'tr-101'});
    });
  });

  group('Per-track persisted lyrics timing offset', () {
    test('persists offset per track in KvSettings and switches on track change', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final fakePlayer = FakePlayerService();
      final controller = PlaybackController(
        player: fakePlayer,
        getServer: () => _testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
      );
      addTearDown(controller.dispose);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playbackControllerProvider.overrideWithValue(controller),
        ],
      );
      addTearDown(container.dispose);

      // Start on track 1
      await controller.playTracks(const [
        _testTrack,
        Track(
          id: 'tr-202',
          title: 'Second Track',
          artists: [ArtistRef(id: 'ar-2', name: 'Other')],
          duration: 180,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(container.read(lyricsTimingOffsetProvider), 0);
      container.read(lyricsTimingOffsetProvider.notifier).adjust(250);
      expect(container.read(lyricsTimingOffsetProvider), 250);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Switch to track 2 -> offset loads 0
      await controller.next();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(lyricsTimingOffsetProvider), 0);

      container.read(lyricsTimingOffsetProvider.notifier).setOffset(-400);
      expect(container.read(lyricsTimingOffsetProvider), -400);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Switch back to track 1 -> restores +250
      await controller.previous();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(lyricsTimingOffsetProvider), 250);

      // Verify persisted JSON in KvSettings
      final persisted = (await db.loadAllSettings())['lyrics.offsetsByTrack'];
      expect(persisted, isNotNull);
      final map = jsonDecode(persisted!) as Map<String, dynamic>;
      expect(map['tr-101'], 250);
      expect(map['tr-202'], -400);
    });
  });

  group('LyricsEditorScreen widget tests', () {
    testWidgets(
      'loads raw LRC, switches modes, shifts offset, stamps line & word, and saves',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Map<String, dynamic>? savedBody;
        final mockClient = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path == '/rest/onzoku/lyrics/raw') {
              return http.Response(
                jsonEncode({
                  'trackId': 'tr-101',
                  'title': 'Night Drive',
                  'artist': 'Synthwave',
                  'source': 'sidecar',
                  'lrc': '[00:01.00] Hello world\n[00:05.00] Second line',
                  'lyricsfile': '',
                  'hasWordSync': false,
                  'writable': true,
                }),
                200,
              );
            }
            if (req.url.path == '/rest/onzoku/lyrics/save') {
              savedBody = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'trackId': 'tr-101',
                  'title': 'Night Drive',
                  'artist': 'Synthwave',
                  'source': 'sidecar',
                  'lrc': savedBody!['lrc'],
                  'lyricsfile': savedBody!['lyricsfile'] ?? '',
                  'hasWordSync':
                      (savedBody!['lyricsfile'] as String? ?? '').isNotEmpty,
                  'writable': true,
                }),
                200,
              );
            }
            return http.Response('ok', 200);
          }),
        );

        final fakePlayer = FakePlayerService();
        final controller = PlaybackController(
          player: fakePlayer,
          getServer: () => _testServer,
          getClient: () => mockClient,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => false,
        );
        addTearDown(controller.dispose);
        await controller.playTrack(_testTrack);
        await controller.togglePlayPause();
        await controller.seek(const Duration(milliseconds: 2340));

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              activeServerProvider.overrideWithValue(_testServer),
              subsonicClientProvider.overrideWithValue(mockClient),
              playbackControllerProvider.overrideWithValue(controller),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
              home: const LyricsEditorScreen(trackId: 'tr-101'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Loaded title and synced lines in Line Sync mode
        expect(find.text('Night Drive'), findsOneWidget);
        expect(find.text('[00:01.00]'), findsOneWidget);
        expect(find.text('Hello world'), findsOneWidget);

        // Apply +500ms global shift -> [00:01.00] becomes [00:01.50]
        await tester.tap(find.text('+500ms'));
        await tester.pumpAndSettle();
        expect(find.text('[00:01.50]'), findsOneWidget);
        expect(find.text('[00:05.50]'), findsOneWidget);

        // Stamp active line (line 0) with current playback time (2340ms -> [00:02.34])
        await tester.tap(find.text('Stamp current time & next (Space)'));
        await tester.pumpAndSettle();
        expect(find.text('[00:02.34]'), findsOneWidget);

        // Switch to Plain / Raw mode and verify serialized text reflects edits
        await tester.tap(find.text('Plain / Raw'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('[00:02.34] Hello world'),
          findsOneWidget,
        );

        // Switch to Word Sync mode, stamp first word ("Hello"), and save
        await tester.tap(find.text('Word Sync'));
        await tester.pumpAndSettle();
        expect(find.text('Hello'), findsOneWidget);
        expect(find.text('world'), findsOneWidget);

        await tester.tap(find.text('Stamp word & next (Space)'));
        await tester.pumpAndSettle();

        // Save sends both lrc and lyricsfile YAML
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(savedBody, isNotNull);
        expect(savedBody!['id'], 'tr-101');
        expect(savedBody!['lrc'], contains('[00:02.34] Hello world'));
        expect(savedBody!['lyricsfile'], contains('metadata:'));
        expect(savedBody!['lyricsfile'], contains('start_ms: 2340'));
      },
    );
  });
}
