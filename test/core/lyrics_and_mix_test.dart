import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/lyrics/lyrics_engine.dart';
import 'package:kikite/core/mix/mix_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';

import '../helpers/fake_player_service.dart';

const _srv = ServerConfig(
  id: 'srv-m2',
  name: 'Onzoku M2',
  baseUrl: 'http://127.0.0.1:4500',
  username: 'alice',
  authMode: AuthMode.apiKey,
  credential: 'key-123',
);

Track _t(
  String id, {
  String artist = 'Artist',
  String genre = 'Hip-Hop',
  int playCount = 0,
  String starred = '',
  List<String> moods = const [],
}) => Track(
  id: id,
  title: 'Title $id',
  artist: artist,
  album: 'Album $id',
  albumId: 'al-$id',
  coverArt: 'cov-$id',
  duration: 200,
  suffix: 'flac',
  bitRate: 1024,
  genre: genre,
  playCount: playCount,
  starred: starred,
  moods: moods,
);

void main() {
  group('LyricsEngine (§6.13 parity)', () {
    test('multi-agent zones, shared grid, bg linger & labels-once', () {
      const entry = StructuredLyrics(
        lang: 'en',
        kind: 'main',
        synced: true,
        source: 'lrc.red',
        agents: [
          LyricAgent(id: 'v1', name: 'Kendrick', role: 'main'),
          LyricAgent(id: 'v2', name: 'Baby Keem', role: 'voice'),
          LyricAgent(id: 'v1000', name: 'Crowd', role: 'voice'),
        ],
        lines: [
          LyricLine(start: 1000, end: 2500, type: 'verse', value: 'Hello world'),
          LyricLine(start: 2000, end: 2300, value: '(yeah)'),
          LyricLine(start: 3000, end: 4000, type: 'chorus', value: 'Together'),
          LyricLine(start: 4500, end: 5500, value: 'Shared line'),
          LyricLine(start: 6000, end: 7000, value: 'Feature bar'),
          LyricLine(start: 7200, end: 8000, value: 'Inherited side'),
        ],
        cueLines: [
          LyricCueLine(
            index: 0,
            agentId: 'v1',
            start: 1000,
            end: 2500,
            value: 'Hello world',
            cues: [
              LyricCue(start: 1000, end: 1700, byteStart: 0, byteEnd: 4, value: 'Hello'),
              LyricCue(start: 1800, end: 2500, byteStart: 6, byteEnd: 10, value: 'world'),
            ],
          ),
          LyricCueLine(
            index: 1,
            agentId: 'v2',
            role: 'bg',
            start: 2000,
            end: 2300,
            value: '(yeah)',
            cues: [
              LyricCue(start: 2000, end: 2300, byteStart: 0, byteEnd: 5, value: '(yeah)'),
            ],
          ),
          LyricCueLine(
            index: 2,
            agentId: 'v1000',
            start: 3000,
            end: 4000,
            value: 'Together',
            cues: [
              LyricCue(start: 3000, end: 4000, byteStart: 0, byteEnd: 7, value: 'Together'),
            ],
          ),
          LyricCueLine(
            index: 3,
            agentId: 'v2',
            start: 4500,
            end: 5500,
            value: 'Keem bar',
            cues: [
              LyricCue(start: 4500, end: 5500, byteStart: 0, byteEnd: 7, value: 'Keem bar'),
            ],
          ),
          LyricCueLine(
            index: 3,
            agentId: 'v1',
            start: 4500,
            end: 5500,
            value: 'Dot bar',
            cues: [
              LyricCue(start: 4500, end: 5500, byteStart: 0, byteEnd: 6, value: 'Dot bar'),
            ],
          ),
          LyricCueLine(
            index: 4,
            agentId: 'v2',
            start: 6000,
            end: 7000,
            value: 'Feature bar',
            cues: [
              LyricCue(start: 6000, end: 7000, byteStart: 0, byteEnd: 10, value: 'Feature bar'),
            ],
          ),
        ],
      );

      final prep = prepareLyrics(entry);
      expect(prep.mode, LyricsMode.word);
      expect(prep.lines[0].side, 0);
      expect(prep.lines[0].windowEnd, 3000);
      expect(prep.lines[0].columns.first.showAgentLabel, isFalse);

      expect(prep.lines[1].isBg, isTrue);
      expect(prep.lines[1].side, 2);
      expect(prep.lines[1].windowEnd, 2700);
      expect(prep.lines[1].columns.first.showAgentLabel, isTrue);

      expect(prep.lines[2].side, 1);
      expect(prep.lines[2].columns.first.showAgentLabel, isTrue);

      expect(prep.lines[3].isGrid, isTrue);
      expect(prep.lines[3].side, 0);
      expect(prep.lines[3].columns.first.agentId, 'v1');
      expect(prep.lines[3].columns.first.showAgentLabel, isTrue);
      expect(prep.lines[3].columns[1].showAgentLabel, isFalse);

      expect(prep.lines[4].side, 2);
      expect(prep.lines[5].side, 2);

      final conf = checkLyricsConformance(entry, prep);
      expect(conf.ok, isFalse);
      expect(conf.notes, contains('MAIN NOT FIRST (1)'));
      expect(conf.notes, contains('byte offsets OK (7 cues)'));
      expect(conf.notes, contains('cue ends all-or-none'));

      final compliantEntry = StructuredLyrics(
        lang: entry.lang,
        synced: entry.synced,
        source: entry.source,
        agents: entry.agents,
        lines: entry.lines,
        cueLines: [
          entry.cueLines[0],
          entry.cueLines[1],
          entry.cueLines[2],
          entry.cueLines[4], // v1 first
          entry.cueLines[3], // v2 second
          entry.cueLines[5],
        ],
      );
      final confOk = checkLyricsConformance(
        compliantEntry,
        prepareLyrics(compliantEntry),
      );
      expect(confOk.ok, isTrue, reason: confOk.notes.join(', '));
    });

    test('fallback cue extraction avoids double spaces when cues carry whitespace', () {
      const entry = StructuredLyrics(
        lang: 'en',
        kind: 'main',
        synced: true,
        source: 'sidecar',
        lines: [
          LyricLine(start: 1000, end: 3000, value: 'Hello brave world'),
          LyricLine(start: 3500, end: 5000, value: 'Second line'),
          LyricLine(start: 5500, end: 7000, value: 'Third line'),
        ],
        cueLines: [
          // Trailing-space cues (as emitted by tokenizeWordsForLine) without byte ranges.
          LyricCueLine(
            index: 0,
            start: 1000,
            end: 3000,
            value: '',
            cues: [
              LyricCue(start: 1000, end: 1800, value: 'Hello '),
              LyricCue(start: 1800, end: 2400, value: 'brave '),
              LyricCue(start: 2400, end: 3000, value: 'world'),
            ],
          ),
          // Leading-space cues without byte ranges.
          LyricCueLine(
            index: 1,
            start: 3500,
            end: 5000,
            value: '',
            cues: [
              LyricCue(start: 3500, end: 4200, value: 'Second'),
              LyricCue(start: 4200, end: 5000, value: ' line'),
            ],
          ),
          // Bare word tokens without spaces or byte ranges.
          LyricCueLine(
            index: 2,
            start: 5500,
            end: 7000,
            value: '',
            cues: [
              LyricCue(start: 5500, end: 6200, value: 'Third'),
              LyricCue(start: 6200, end: 7000, value: 'line'),
            ],
          ),
        ],
      );

      final prep = prepareLyrics(entry);
      expect(prep.mode, LyricsMode.word);
      expect(prep.lines.length, 3);

      String renderLine(PreparedLine line) {
        final cues = line.columns.first.cues;
        return cues
            .map((c) => '${c.leadingGap}${c.value}${c.trailingGap}')
            .join();
      }

      expect(renderLine(prep.lines[0]), 'Hello brave world');
      expect(renderLine(prep.lines[1]), 'Second line');
      expect(renderLine(prep.lines[2]), 'Third line');
    });

    test('tick word sweep, settle on past, reset on seek-back & synthetic LRC', () {
      const entry = StructuredLyrics(
        lang: 'en',
        synced: true,
        lines: [
          LyricLine(start: 1000, value: 'First line'),
          LyricLine(start: 5000, value: 'Second line'),
        ],
      );
      final prep = prepareLyrics(entry);
      expect(prep.mode, LyricsMode.line);

      final snap1 = evaluateLyricsTick(prep, entry, 1100);
      expect(snap1.focusIndex, 0);
      expect(snap1.lines[0].phase, LinePhase.active);
      expect(snap1.lines[0].cueStates[0][0].fillFraction, 1.0);
      expect(snap1.lines[0].cueStates[0][0].glowOpacity, 1.0);

      final snap2 = evaluateLyricsTick(prep, entry, 7000);
      expect(snap2.lines[0].phase, LinePhase.past);
      expect(snap2.lines[0].cueStates[0][0].isDone, isTrue);
      expect(snap2.lines[0].cueStates[0][0].glowOpacity, 0.0);

      final snap3 = evaluateLyricsTick(prep, entry, 0);
      expect(snap3.lines[0].phase, LinePhase.future);
      expect(snap3.lines[0].cueStates[0][0].isDone, isFalse);
      expect(snap3.lines[0].cueStates[0][0].fillFraction, 0.0);
    });

    test('conformance detects invalid UTF-8 byte offsets', () {
      const bad = StructuredLyrics(
        lang: 'en',
        lines: [LyricLine(start: 0, value: 'café')],
        cueLines: [
          LyricCueLine(
            index: 0,
            start: 0,
            end: 500,
            value: 'café',
            cues: [
              LyricCue(start: 0, end: 500, byteStart: 0, byteEnd: 3, value: 'café'),
            ],
          ),
        ],
      );
      final prep = prepareLyrics(bad);
      final conf = checkLyricsConformance(bad, prep);
      expect(conf.ok, isFalse);
      expect(conf.notes.join(' '), contains('BYTE OFFSETS BAD'));
    });
  });

  group('MixEngine & Network-adaptive quality & Controller M2 ops', () {
    test('dailyPickSeed & buildQuickPicks are stable within a day and flip at midnight', () {
      final d1 = DateTime(2026, 12, 7, 9, 0);
      final d1Night = DateTime(2026, 12, 7, 23, 55);
      final d2 = DateTime(2026, 12, 8, 0, 5);
      expect(dailyPickSeed(d1), equals(dailyPickSeed(d1Night)));
      expect(dailyPickSeed(d1), isNot(equals(dailyPickSeed(d2))));

      final pool = [
        _t('1', artist: 'Don Toliver', playCount: 15, starred: 'now'),
        _t('2', artist: 'Kendrick', genre: 'Rap', playCount: 2),
        _t('3', artist: 'Bonobo', genre: 'Electronic', moods: ['chill']),
        _t('4', artist: 'Nujabes', genre: 'Hip-Hop', moods: ['chill', 'focus']),
        _t('5', artist: 'SZA', genre: 'R&B', playCount: 8),
      ];
      final picks = buildQuickPicks(
        recent: const [],
        frequent: const [],
        newest: const [],
        poolTracks: pool,
        day: d1,
      );
      expect(picks.length, greaterThanOrEqualTo(4));
      expect(picks.first.collageCoverIds.isNotEmpty, isTrue);

      final heuristic = buildLocalHeuristicMix(
        pool[2],
        pool,
        random: Random(1),
      );
      expect(heuristic.any((t) => t.id == '3'), isFalse);
      expect(heuristic.first.id, '4'); // Shared mood / chill-focus score wins
    });

    test('resolveEffectiveQuality caps cellular stream to 192 OPUS when adaptive is enabled', () {
      final track = _t('tr-1');
      final wifiMax = resolveEffectiveQuality(
        AudioQualityPreset.max,
        track,
        adaptiveQuality: true,
        network: NetworkCondition.wifi,
      );
      expect(wifiMax.chipLabel, 'MAX');

      final cellMax = resolveEffectiveQuality(
        AudioQualityPreset.max,
        track,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(cellMax.chipLabel, '192 OPUS');
      expect(cellMax.requestMaxBitRate, 192);
      expect(cellMax.requestFormat, 'opus');

      final customCell = resolveEffectiveQuality(
        AudioQualityPreset.max,
        track,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
        mobilePreset: AudioQualityPreset.mp3_320,
      );
      expect(customCell.chipLabel, '320 MP3');
      expect(customCell.requestMaxBitRate, 320);
      expect(customCell.requestFormat, 'mp3');

      final downloaded = resolveEffectiveQuality(
        AudioQualityPreset.max,
        track,
        isDownloaded: true,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(downloaded.chipLabel, 'DOWNLOADED');
    });

    test('sleep timer end-of-track pauses on completion & server queue sync restores paused at offset', () async {
      final fake = FakePlayerService();
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/getPlayQueue.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'playQueue': {
                  'current': 'q2',
                  'position': 42000,
                  'entry': [
                    {'id': 'q1', 'title': 'One', 'artist': 'A', 'duration': 180},
                    {'id': 'q2', 'title': 'Two', 'artist': 'B', 'duration': 200},
                  ],
                },
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
        );
      });
      final client = SubsonicClient(_srv, httpClient: mockHttp);

      final ctrl = PlaybackController(
        player: fake,
        getServer: () => _srv,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.auto,
        getGaplessEnabled: () => true,
        retryBackoffs: const [Duration(milliseconds: 1)],
      );

      await ctrl.loadServerQueueOnLaunch();
      expect(ctrl.state.queue.items.length, 2);
      expect(ctrl.state.currentTrack?.id, 'q2');
      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.position, const Duration(seconds: 42));

      final seed = _t('seed-1');
      await ctrl.startRadio(
        seed,
        fallbackPool: [_t('mix-1'), _t('mix-2'), seed],
      );
      expect(ctrl.state.currentTrack?.id, 'seed-1');
      expect(ctrl.state.playing, isTrue);
      expect(ctrl.state.buildingMix, isFalse);
      final mixIds = ctrl.state.queue.items.map((e) => e.track.id).toList();
      expect(mixIds.first, 'seed-1');
      expect(mixIds.sublist(1), unorderedEquals(['mix-1', 'mix-2']));

      ctrl.setSleepEndOfTrack();
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.endOfTrack);
      fake.simulateCompleted(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);

      await ctrl.onServerSwitched();
      expect(ctrl.state.queue.isEmpty, isTrue);
      final reloaded = await ctrl.loadServerQueueFromServer(force: true);
      expect(reloaded, isTrue);
      expect(ctrl.state.queue.items.length, 2);
      expect(ctrl.state.currentTrack?.id, 'q2');

      await ctrl.dispose();
      await fake.dispose();
    });

    test('dedupeMixTracks strips edition tags, keeps live/remix/acoustic/instrumental, and respects excludeTracks', () {
      Track song(String id, String title, {String artist = 'Kendrick Lamar'}) =>
          Track(
            id: id,
            title: title,
            artist: artist,
            album: 'Album $id',
            albumId: 'al-$id',
            coverArt: 'cov-$id',
            duration: 200,
          );

      final seed = song('s0', 'HUMBLE.');
      final candidates = [
        song('s1', 'HUMBLE. (Single Version)'),
        song('s2', 'HUMBLE. (Explicit)'),
        song('s3', 'HUMBLE. - 2020 Remastered'),
        song('s4', 'HUMBLE. (Live)'),
        song('s5', 'HUMBLE. (Skrillex Remix)'),
        song('s6', 'DNA.', artist: 'Kendrick Lamar'),
        song('s7', 'DNA. (Deluxe Edition)', artist: 'Kendrick Lamar feat. Kid Capri'),
        song('s8', 'DNA. (Acoustic)'),
        song('s9', 'DNA. (Instrumental)'),
        song('s10', 'LOYALTY. (feat. Rihanna)', artist: 'Kendrick Lamar'),
        song('s11', 'LOYALTY.', artist: 'Kendrick Lamar, Rihanna'),
      ];

      final result = dedupeMixTracks(
        candidates,
        excludeTracks: [seed],
        limit: 40,
      );
      expect(
        result.map((t) => t.id).toList(),
        equals(['s4', 's5', 's6', 's8', 's9', 's10']),
      );
    });

    test('capAndSpreadMixTracks caps per-album and per-artist and spreads consecutive tracks', () {
      final tracks = <Track>[
        for (var i = 0; i < 6; i++)
          Track(
            id: 'a-$i',
            title: 'Song A$i',
            artist: 'Artist A',
            album: 'Album A',
            albumId: 'al-a',
            coverArt: 'cov-a',
            duration: 180,
          ),
        for (var i = 0; i < 6; i++)
          Track(
            id: 'b-$i',
            title: 'Song B$i',
            artist: 'Artist B',
            album: 'Album B',
            albumId: 'al-b',
            coverArt: 'cov-b',
            duration: 180,
          ),
        for (var i = 0; i < 6; i++)
          Track(
            id: 'c-$i',
            title: 'Song C$i',
            artist: 'Artist C',
            album: 'Album C',
            albumId: 'al-c',
            coverArt: 'cov-c',
            duration: 180,
          ),
      ];

      final spread = capAndSpreadMixTracks(
        tracks,
        maxPerAlbum: 3,
        maxPerArtist: 3,
        limit: 20,
      );
      expect(spread.length, 9);

      final albumCounts = <String, int>{};
      for (final t in spread) {
        albumCounts[t.albumId] = (albumCounts[t.albumId] ?? 0) + 1;
      }
      expect(albumCounts.values.every((c) => c <= 3), isTrue);

      for (var i = 1; i < spread.length; i++) {
        expect(spread[i].albumId, isNot(equals(spread[i - 1].albumId)));
        expect(spread[i].artist, isNot(equals(spread[i - 1].artist)));
      }
    });

    test('buildQuickPicks derives collageCoverIds strictly from pool and rotates with seedOverride', () {
      final pool = [
        for (var i = 1; i <= 16; i++)
          _t('t$i', artist: 'Artist $i', playCount: 20 - i),
      ];
      const unrelatedRecent = [
        Album(
          id: 'unmatched-al-1',
          name: 'Unmatched Album',
          artist: 'Ghost',
          coverArt: 'cov-unmatched-999',
        ),
      ];

      final picksA = buildQuickPicks(
        recent: unrelatedRecent,
        frequent: const [],
        newest: const [],
        poolTracks: pool,
        day: DateTime(2026, 12, 7),
        seedOverride: 101,
      );
      final picksB = buildQuickPicks(
        recent: unrelatedRecent,
        frequent: const [],
        newest: const [],
        poolTracks: pool,
        day: DateTime(2026, 12, 7),
        seedOverride: 99999,
      );

      final poolCoverIds = {for (final t in pool) t.coverArt};
      for (final pick in picksA) {
        expect(pick.collageCoverIds, isNot(contains('cov-unmatched-999')));
        for (final cid in pick.collageCoverIds) {
          expect(poolCoverIds, contains(cid));
        }
      }

      // Rotating seedOverride changes seedTrack / pool ordering on at least one pick.
      final seedsA = picksA.map((p) => p.seedTrack.id).toList();
      final seedsB = picksB.map((p) => p.seedTrack.id).toList();
      expect(seedsA, isNot(equals(seedsB)));
    });
  });
}
