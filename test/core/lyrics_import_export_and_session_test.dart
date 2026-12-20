import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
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
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/lyrics/lrc_editor_model.dart';
import 'package:kikite/features/lyrics/lyrics_editor_screen.dart';
import 'package:kikite/features/lyrics/lyrics_export.dart';
import 'package:kikite/features/lyrics/lyrics_file_importer.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-onzoku',
  name: 'Onzoku Local',
  baseUrl: 'http://localhost:4500',
  authMode: AuthMode.apiKey,
  username: 'rain',
  credential: 'test-key',
  isActive: true,
  serverType: 'onzoku',
  isAdmin: true,
  extensions: [
    OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
    OpenSubsonicExtension(
      name: 'onzoku',
      versions: [1],
      capabilities: ['sharedSessions'],
    ),
  ],
);

const _testTrack = Track(
  id: 'tr-101',
  title: 'Night Drive',
  artists: [ArtistRef(id: 'ar-1', name: 'Synthwave')],
  album: 'Neon',
  duration: 145,
);

Map<String, dynamic> _sessionJson({
  required String id,
  required int revision,
  required List<String> queue,
  int currentIndex = 0,
  bool playing = false,
  int positionMs = 0,
  int positionUpdatedAtMs = 1000000,
  String lastCommandDeviceId = 'dev-local',
  bool localOutputActive = true,
  bool remoteOutputActive = true,
  bool includeRemote = true,
}) => {
  'id': id,
  'name': 'Sync Session',
  'ownerUsername': 'rain',
  'joinCode': 'LYR123',
  'allowOthers': true,
  'guestAccess': 'full_queue',
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'repeatMode': 'off',
  'shuffle': false,
  'startAtMs': 0,
  'lastCommandDeviceId': lastCommandDeviceId,
  'devices': [
    {
      'deviceId': 'dev-local',
      'username': 'rain',
      'name': 'Linux Desktop',
      'platform': 'linux',
      'audioOutputs': [
        {'id': 'auto', 'name': 'Default', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': localOutputActive,
      'volume': 1.0,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
    if (includeRemote)
      {
        'deviceId': 'dev-remote',
        'username': 'rain',
        'name': 'Pixel Phone',
        'platform': 'android',
        'audioOutputs': [
          {'id': 'auto', 'name': 'Speaker', 'isDefault': true},
        ],
        'activeOutputId': 'auto',
        'isOutputActive': remoteOutputActive,
        'volume': 1.0,
        'rttMs': 0,
        'lastSeenMs': positionUpdatedAtMs,
      },
  ],
};

void main() {
  group('Multi-format lyrics file importer', () {
    test('imports standard .lrc with UTF-8 BOM, metadata, and multi-timestamps', () {
      const content =
          '\uFEFF[ar:Synthwave]\n[ti:Night Drive]\n[00:01.25] First line\n[00:10.00][00:30.50] Chorus line\n';
      final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(content.substring(1))]);
      final result = importLyricsFromBytes(bytes, fileName: 'night_drive.lrc');

      expect(result.format, LyricsImportFormat.lrc);
      expect(result.hasLineTimestamps, isTrue);
      expect(result.hasWordTimestamps, isFalse);
      expect(result.document.metaTags.length, 2);
      expect(result.document.lines.length, 3);
      expect(result.document.lines[0].timeMs, 1250);
      expect(result.document.lines[0].text, 'First line');
      expect(result.document.lines[1].timeMs, 10000);
      expect(result.document.lines[2].timeMs, 30500);
      expect(result.document.lines[2].text, 'Chorus line');
    });

    test('imports Enhanced LRC (.elrc) preserving word timestamps, end tag, and multi-timestamp delta', () {
      const elrc = '''
[ar:Artist]
[00:02.00][00:22.00] <00:02.00>Hello <00:02.60>world <00:03.20>
''';
      final result = importLyricsFromString(elrc, fileName: 'song.elrc');

      expect(result.format, LyricsImportFormat.enhancedLrc);
      expect(result.hasWordTimestamps, isTrue);
      expect(result.document.lines.length, 2);

      final first = result.document.lines[0];
      expect(first.timeMs, 2000);
      expect(first.text, 'Hello world');
      expect(first.words.length, 2);
      expect(first.words[0].text, 'Hello ');
      expect(first.words[0].startMs, 2000);
      expect(first.words[1].text, 'world');
      expect(first.words[1].startMs, 2600);
      expect(first.words[1].endMs, 3200);

      final repeat = result.document.lines[1];
      expect(repeat.timeMs, 22000);
      expect(repeat.words[0].startMs, 22000);
      expect(repeat.words[1].startMs, 22600);
      expect(repeat.words[1].endMs, 23200);
    });

    test('imports .lyricsfile.yaml preserving word sync and language', () {
      const yaml = '''
metadata:
  language: ja
lines:
  - text: "Yoru wo hashiru"
    start_ms: 4200
    words:
      - text: "Yoru"
        start_ms: 4200
        end_ms: 4600
      - text: "wo"
        start_ms: 4650
      - text: "hashiru"
        start_ms: 4900
''';
      final result = importLyricsFromString(
        yaml,
        fileName: 'track.lyricsfile.yaml',
      );
      expect(result.format, LyricsImportFormat.lyricsfileYaml);
      expect(result.hasWordTimestamps, isTrue);
      expect(result.document.language, 'ja');
      expect(result.document.lines.single.timeMs, 4200);
      expect(result.document.lines.single.words.length, 3);
      expect(result.document.lines.single.words[0].endMs, 4600);
    });

    test('imports .srt stripping HTML/SSA tags and decoding HTML entities', () {
      const srt = '''
1
00:00:01,500 --> 00:00:04,250
<i>Hello &amp; welcome</i>
to the <b>night</b>

2
00:00:05,000 --> 00:00:07,000
{\\an8}Rock &apos;n&apos; Roll &#x266A;
''';
      final result = importLyricsFromString(srt, fileName: 'movie.srt');

      expect(result.format, LyricsImportFormat.srt);
      expect(result.hasLineTimestamps, isTrue);
      expect(result.hasWordTimestamps, isFalse);
      expect(result.document.lines.length, 2);
      expect(result.document.lines[0].timeMs, 1500);
      expect(result.document.lines[0].text, 'Hello & welcome to the night');
      expect(result.document.lines[1].timeMs, 5000);
      expect(result.document.lines[1].text, "Rock 'n' Roll ♪");
    });

    test('imports .vtt skipping headers/NOTE/STYLE and preserving inline karaoke timestamps', () {
      const vtt = '''
WEBVTT - Demo track

NOTE This is a comment block
that spans two lines.

STYLE
::cue { color: white; }

cue-1
00:01.000 --> 00:03.500 align:start
First plain line

00:05.000 --> 00:08.000
<00:05.000>Neon <00:05.800>city <00:06.500>lights
''';
      final result = importLyricsFromString(vtt, fileName: 'demo.vtt');

      expect(result.format, LyricsImportFormat.vtt);
      expect(result.hasLineTimestamps, isTrue);
      expect(result.hasWordTimestamps, isTrue);
      expect(result.document.lines.length, 2);
      expect(result.document.lines[0].timeMs, 1000);
      expect(result.document.lines[0].text, 'First plain line');
      expect(result.document.lines[1].timeMs, 5000);
      expect(result.document.lines[1].text, 'Neon city lights');
      expect(result.document.lines[1].words.length, 3);
      expect(result.document.lines[1].words[0].startMs, 5000);
      expect(result.document.lines[1].words[1].startMs, 5800);
      expect(result.document.lines[1].words[2].startMs, 6500);
    });

    test('imports .ttml with xml:lang, word spans, x-bg unwrapping, and translation skipping', () {
      const ttml = '''
<?xml version="1.0" encoding="UTF-8"?>
<tt xml:lang="en" xmlns="http://www.w3.org/ns/ttml" xmlns:ttm="http://www.w3.org/ns/ttml#metadata">
  <body>
    <div>
      <p begin="00:01.200" end="00:04.000">
        <span begin="1.2s" end="1.8s">Drive </span>
        <span begin="1850ms" end="2400ms">fast</span>
        <span ttm:role="x-bg"><span begin="2.5s" end="3.1s">(yeah)</span></span>
        <span ttm:role="x-translation">Translated line</span>
        <span ttm:role="x-roman">Romanized</span>
      </p>
      <p begin="00:05.000" end="00:08.000">Simple line &amp; chorus</p>
    </div>
  </body>
</tt>
''';
      final result = importLyricsFromString(ttml, fileName: 'apple.ttml');

      expect(result.format, LyricsImportFormat.ttml);
      expect(result.document.language, 'en');
      expect(result.hasWordTimestamps, isTrue);
      expect(result.document.lines.length, 2);

      final line0 = result.document.lines[0];
      expect(line0.timeMs, 1200);
      expect(line0.text, contains('Drive'));
      expect(line0.text, contains('fast'));
      expect(line0.text, contains('(yeah)'));
      expect(line0.text, isNot(contains('Translated')));
      expect(line0.text, isNot(contains('Romanized')));
      expect(line0.words.length, 3);
      expect(line0.words[0].startMs, 1200);
      expect(line0.words[0].endMs, 1800);
      expect(line0.words[1].startMs, 1850);
      expect(line0.words[1].endMs, 2400);
      expect(line0.words[2].startMs, 2500);

      final line1 = result.document.lines[1];
      expect(line1.timeMs, 5000);
      expect(line1.text, 'Simple line & chorus');
    });

    test('imports .ass with custom Format order, karaoke \\k/\\kf tags, and \\N newlines', () {
      const ass = '''
[Script Info]
Title: Starlight

[Events]
Format: Layer, Start, End, Style, Text
Dialogue: 0,0:00:02.50,0:00:05.00,Default,{\\k50}Star{\\kf100}light {\\ko75}night
Dialogue: 0,0:00:06.00,0:00:08.00,Default,{\\pos(100,200)}Line one\\NLine two
''';
      final result = importLyricsFromString(ass, fileName: 'karaoke.ass');

      expect(result.format, LyricsImportFormat.ass);
      expect(result.hasWordTimestamps, isTrue);
      expect(
        result.document.metaTags,
        contains(const LrcMetaTag(key: 'ti', value: 'Starlight')),
      );
      expect(result.document.lines.length, 2);

      final kLine = result.document.lines[0];
      expect(kLine.timeMs, 2500);
      expect(kLine.words.length, 3);
      expect(kLine.words[0].text, 'Star');
      expect(kLine.words[0].startMs, 2500);
      expect(kLine.words[0].endMs, 3000);
      expect(kLine.words[1].text, 'light ');
      expect(kLine.words[1].startMs, 3000);
      expect(kLine.words[1].endMs, 4000);
      expect(kLine.words[2].text, 'night');
      expect(kLine.words[2].startMs, 4000);
      expect(kLine.words[2].endMs, 4750);

      expect(result.document.lines[1].timeMs, 6000);
      expect(result.document.lines[1].text, 'Line one Line two');
    });

    test('imports plain .txt, UTF-16 LE BOM, and Latin-1 fallback bytes', () {
      final plain = importLyricsFromString(
        'Line A\n\nLine B\n',
        fileName: 'notes.txt',
      );
      expect(plain.format, LyricsImportFormat.plainText);
      expect(plain.hasLineTimestamps, isFalse);
      expect(plain.document.lines.length, 2);
      expect(plain.document.lines[0].text, 'Line A');
      expect(plain.document.lines[1].text, 'Line B');

      // UTF-16 LE with BOM: "[00:01.00] Hi"
      const utf16Text = '[00:01.00] Hi';
      final utf16Bytes = <int>[0xFF, 0xFE];
      for (final cu in utf16Text.codeUnits) {
        utf16Bytes.add(cu & 0xFF);
        utf16Bytes.add((cu >> 8) & 0xFF);
      }
      final fromUtf16 = importLyricsFromBytes(
        Uint8List.fromList(utf16Bytes),
        fileName: 'utf16.lrc',
      );
      expect(fromUtf16.document.lines.single.timeMs, 1000);
      expect(fromUtf16.document.lines.single.text, 'Hi');

      // Invalid UTF-8 byte sequence (Latin-1 'Café') falls back cleanly.
      final latin1Bytes = Uint8List.fromList([0x43, 0x61, 0x66, 0xE9]);
      expect(decodeLyricsBytes(latin1Bytes), 'Café');
    });
  });

  group('Lyrics export payload & filename helpers', () {
    test('buildLyricsExportPayload merges metadata without duplicating existing tags', () {
      final doc = LrcDocument(
        language: 'en',
        metaTags: const [LrcMetaTag(key: 'ti', value: 'Custom Title')],
        lines: [
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: 1200,
            text: 'Hello world',
            words: const [
              LrcEditableWord(text: 'Hello', startMs: 1200, endMs: 1600),
              LrcEditableWord(text: 'world', startMs: 1650, endMs: 2100),
            ],
          ),
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: null,
            text: 'Outro line',
          ),
        ],
      );

      final payload = buildLyricsExportPayload(
        doc: doc,
        trackId: 'tr-101',
        trackTitle: 'Night Drive',
        artistName: 'Synthwave',
        albumName: 'Neon',
        durationSeconds: 145,
      );

      expect(payload.hasLineSync, isTrue);
      expect(payload.hasWordSync, isTrue);
      expect(payload.plainLyrics, 'Hello world\nOutro line');
      expect(payload.syncedLyrics, '[00:01.20] Hello world');
      expect(payload.taggedLrc, contains('[ti:Custom Title]'));
      expect(payload.taggedLrc, isNot(contains('[ti:Night Drive]')));
      expect(payload.taggedLrc, contains('[ar:Synthwave]'));
      expect(payload.taggedLrc, contains('[al:Neon]'));
      expect(payload.taggedLrc, contains('[length:02:25]'));
      expect(payload.lyricsfileYaml, contains('start_ms: 1200'));

      final json = payload.toStandardJson();
      expect(json['trackName'], 'Night Drive');
      expect(json['artistName'], 'Synthwave');
      expect(json['albumName'], 'Neon');
      expect(json['duration'], 145);
      expect(json['plainLyrics'], 'Hello world\nOutro line');
      expect(json['syncedLyrics'], '[00:01.20] Hello world');
    });

    test('suggestedLyricsFileName sanitizes invalid filesystem characters', () {
      expect(
        suggestedLyricsFileName(
          artistName: 'AC/DC',
          trackTitle: 'Back: In *Black*?',
          extension: '.lrc',
        ),
        'AC DC - Back In Black.lrc',
      );
      expect(
        suggestedLyricsFileName(
          artistName: '',
          trackTitle: '',
          extension: 'lyricsfile.yaml',
        ),
        'lyrics.lyricsfile.yaml',
      );
    });
  });

  group('Linux desktop lifecycle & EOF Play recovery', () {
    test('main.dart does not unconditionally force-reconnect SSE on desktop onResume', () {
      final source = File('lib/main.dart').readAsStringSync();
      expect(source, isNot(contains('ensureConnected(forceReconnect: true)')));
      expect(source, contains('ensureConnected(forceReconnect: isMobile)'));
      expect(
        source,
        contains('!kIsWeb && (Platform.isAndroid || Platform.isIOS)'),
      );
    });

    test('togglePlayPause restarts from 0 when paused at EOF (local and shared session)', () async {
      final sseController = StreamController<SessionSseEvent>.broadcast();
      addTearDown(sseController.close);
      final commands = <Map<String, dynamic>>[];

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
          return http.Response(
            jsonEncode({
              'session': _sessionJson(
                id: 'sess-eof',
                revision: 50,
                queue: ['tr-101'],
                playing: false,
                positionMs: 191079, // past 145s track duration
                localOutputActive: true,
                remoteOutputActive: false,
                includeRemote: false,
              ),
              'serverNowMs': 1000000,
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/onzoku/sessions/command')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          commands.add(body);
          final command = body['command'] as String?;
          final pos = command == 'seek'
              ? (body['positionMs'] as num?)?.toInt() ?? 0
              : 0;
          return http.Response(
            jsonEncode({
              'session': _sessionJson(
                id: 'sess-eof',
                revision: 50 + commands.length,
                queue: ['tr-101'],
                playing: command == 'play',
                positionMs: pos,
                localOutputActive: true,
                remoteOutputActive: false,
                includeRemote: false,
              ),
              'serverNowMs': 1000000,
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/getSong.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'song': {
                  'id': 'tr-101',
                  'title': 'Night Drive',
                  'artist': 'Synthwave',
                  'duration': 145,
                },
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final client = SubsonicClient(_testServer, httpClient: mockHttp);
      final player = FakePlayerService();
      final sessCtrl = SharedSessionController(
        getServer: () => _testServer,
        getClient: () => client,
        isOnline: () => true,
        getAudioOutputs: () => const [],
        getActiveOutputId: () => 'auto',
        deviceId: 'dev-local',
        deviceName: 'Linux Desktop',
        platform: 'linux',
        nowMs: () => 1000000,
        openEvents: (_, _, _) => sseController.stream,
      );
      addTearDown(sessCtrl.dispose);

      final pb = PlaybackController(
        player: player,
        getServer: () => _testServer,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
      );
      addTearDown(pb.dispose);
      pb.attachSharedSession(sessCtrl);

      // Load track, pause at EOF (145s/145s).
      await pb.playTrack(_testTrack);
      await pb.togglePlayPause();
      player.simulatePosition(const Duration(seconds: 145));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.playing, isFalse);
      expect(pb.state.position, const Duration(seconds: 145));

      // Local play from EOF should seek back to 0 and start playing.
      await pb.togglePlayPause();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(player.position, Duration.zero);
      expect(player.playing, isTrue);

      // Now join a paused session stuck past EOF (191,079ms on 145s track).
      await sessCtrl.joinSession(sessionId: 'sess-eof');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      player.simulatePosition(const Duration(seconds: 145));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      commands.clear();

      // Pressing Play should send seek(0) before play so it doesn't bounce back to paused.
      await pb.togglePlayPause();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(
        commands.map((c) => c['command']).toList(),
        containsAllInOrder(['seek', 'play']),
      );
      expect(
        commands.firstWhere((c) => c['command'] == 'seek')['positionMs'],
        0,
      );
      expect(player.position, Duration.zero);
      expect(player.playing, isTrue);
    });

    test('incoming shared session play with past-EOF positionMs starts from 0', () async {
      final sseController = StreamController<SessionSseEvent>.broadcast();
      addTearDown(sseController.close);

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
          return http.Response(
            jsonEncode({
              'session': _sessionJson(
                id: 'sess-eof-2',
                revision: 1,
                queue: ['tr-101'],
                playing: false,
                positionMs: 145000,
                localOutputActive: true,
                remoteOutputActive: false,
                includeRemote: false,
              ),
              'serverNowMs': 1000000,
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/rest/getSong.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'song': {
                  'id': 'tr-101',
                  'title': 'Night Drive',
                  'artist': 'Synthwave',
                  'duration': 145,
                },
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final client = SubsonicClient(_testServer, httpClient: mockHttp);
      final player = FakePlayerService();
      final sessCtrl = SharedSessionController(
        getServer: () => _testServer,
        getClient: () => client,
        isOnline: () => true,
        getAudioOutputs: () => const [],
        getActiveOutputId: () => 'auto',
        deviceId: 'dev-local',
        deviceName: 'Linux Desktop',
        platform: 'linux',
        nowMs: () => 1000000,
        openEvents: (_, _, _) => sseController.stream,
      );
      addTearDown(sessCtrl.dispose);

      final pb = PlaybackController(
        player: player,
        getServer: () => _testServer,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
      );
      addTearDown(pb.dispose);
      pb.attachSharedSession(sessCtrl);

      await sessCtrl.joinSession(sessionId: 'sess-eof-2');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(player.playing, isFalse);

      // Remote peer sends playing=true with positionMs past EOF (191079ms > 145000ms).
      await sessCtrl.handleSseEvent(
        SessionSseEvent(
          type: SessionSseEventType.state,
          sessionId: 'sess-eof-2',
          session: SharedSession.fromJson(
            _sessionJson(
              id: 'sess-eof-2',
              revision: 2,
              queue: ['tr-101'],
              playing: true,
              positionMs: 191079,
              lastCommandDeviceId: 'dev-remote',
              localOutputActive: true,
              remoteOutputActive: false,
              includeRemote: false,
            ),
          ),
          serverNowMs: 1000000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(player.playing, isTrue);
      expect(player.position, Duration.zero);
    });
  });

  group('LyricsEditorScreen import, export hook, slider debounce & session UI', () {
    SubsonicClient buildMockLyricsClient() {
      return SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/lyrics/raw') {
            return http.Response(
              jsonEncode({
                'trackId': 'tr-101',
                'title': 'Night Drive',
                'artist': 'Synthwave',
                'source': 'sidecar',
                'lrc': '[00:01.00] Initial line',
                'lyricsfile': '',
                'hasWordSync': false,
                'writable': true,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/getSong.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {
                    'id': 'tr-101',
                    'title': 'Night Drive',
                    'artist': 'Synthwave',
                    'album': 'Neon',
                    'duration': 145,
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/join')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-ui',
                  revision: 1,
                  queue: ['tr-101'],
                  playing: false,
                  positionMs: 2000,
                  localOutputActive: true,
                  remoteOutputActive: true,
                  includeRemote: true,
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );
    }

    testWidgets(
      'drag-and-drop imports .srt and .ttml, slider only seeks onChangeEnd, and export menu invokes external publisher hook',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = buildMockLyricsClient();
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

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        LyricsExportPayload? capturedPayload;
        final fakePublisher = ExternalLyricsPublisherConfig(
          label: 'Publish to Custom Target',
          subtitle: 'Plugin hook',
          publish: (payload) async {
            capturedPayload = payload;
            return 'Published via plugin!';
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              activeServerProvider.overrideWithValue(_testServer),
              subsonicClientProvider.overrideWithValue(mockClient),
              playbackControllerProvider.overrideWithValue(controller),
              externalLyricsPublisherProvider.overrideWithValue(fakePublisher),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
              home: const LyricsEditorScreen(trackId: 'tr-101'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify slider debouncing: onChanged previews without calling seek;
        //    onChangeEnd fires exactly one seek.
        final seeksBefore = fakePlayer.seekCount;
        final slider = tester.widget<Slider>(find.byType(Slider));
        slider.onChanged?.call(30000);
        await tester.pump();
        slider.onChanged?.call(45000);
        await tester.pump();
        expect(fakePlayer.seekCount, seeksBefore);
        expect(find.text('00:45.00 / 02:25.00'), findsOneWidget);

        slider.onChangeEnd?.call(45000);
        await tester.pumpAndSettle();
        expect(fakePlayer.seekCount, seeksBefore + 1);
        expect(fakePlayer.position, const Duration(seconds: 45));

        // 2. Drag-and-drop an .srt file via DropTarget -> switches to Line Sync
        //    and populates lines.
        const srtContent = '''
1
00:00:03,200 --> 00:00:06,000
Dropped subtitle line
''';
        final dropTarget = tester.widget<DropTarget>(find.byType(DropTarget));
        dropTarget.onDragDone?.call(
          DropDoneDetails(
            files: [
              DropItemFile.fromData(
                Uint8List.fromList(utf8.encode(srtContent)),
                name: 'dropped.srt',
              ),
            ],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('[00:03.20]'), findsOneWidget);
        expect(find.text('Dropped subtitle line'), findsOneWidget);

        // 3. Drag-and-drop a word-synced .ttml file -> switches to Word Sync.
        const ttmlContent = '''
<tt xml:lang="en" xmlns="http://www.w3.org/ns/ttml">
  <body><div>
    <p begin="00:07.000" end="00:09.000">
      <span begin="7.0s" end="7.5s">Alpha </span>
      <span begin="7.6s" end="8.2s">Beta</span>
    </p>
  </div></body>
</tt>
''';
        dropTarget.onDragDone?.call(
          DropDoneDetails(
            files: [
              DropItemFile.fromData(
                Uint8List.fromList(utf8.encode(ttmlContent)),
                name: 'karaoke.ttml',
              ),
            ],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Alpha'), findsOneWidget);
        expect(find.text('Beta'), findsOneWidget);

        // 4. Open Export menu and verify built-in actions + external publisher hook.
        await tester.tap(find.byTooltip('Export / Copy lyrics'));
        await tester.pumpAndSettle();

        expect(find.text('Export .lrc file'), findsOneWidget);
        expect(find.text('Export .lyricsfile.yaml'), findsOneWidget);
        expect(find.text('Copy tagged .lrc'), findsOneWidget);
        expect(find.text('Copy plain lyrics'), findsOneWidget);
        expect(find.text('Publish to Custom Target'), findsOneWidget);

        await tester.tap(find.text('Publish to Custom Target'));
        await tester.pumpAndSettle();

        expect(capturedPayload, isNotNull);
        expect(capturedPayload!.trackId, 'tr-101');
        expect(capturedPayload!.trackTitle, 'Night Drive');
        expect(capturedPayload!.artistName, 'Synthwave');
        expect(capturedPayload!.albumName, 'Neon');
        expect(capturedPayload!.durationSeconds, 145);
        expect(capturedPayload!.hasWordSync, isTrue);
        expect(capturedPayload!.plainLyrics, contains('Alpha'));
        expect(capturedPayload!.syncedLyrics, contains('[00:07.00]'));
        expect(find.text('Published via plugin!'), findsOneWidget);
      },
    );

    testWidgets(
      'displays multi-device session banner and locks speed chips when in multi-device session',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final sseController = StreamController<SessionSseEvent>.broadcast();
        addTearDown(sseController.close);

        final mockClient = buildMockLyricsClient();
        final fakePlayer = FakePlayerService();
        final sessCtrl = SharedSessionController(
          getServer: () => _testServer,
          getClient: () => mockClient,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Linux Desktop',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseController.stream,
        );

        final pb = PlaybackController(
          player: fakePlayer,
          getServer: () => _testServer,
          getClient: () => mockClient,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => false,
        );
        pb.attachSharedSession(sessCtrl);

        await tester.runAsync(() async {
          await sessCtrl.joinSession(sessionId: 'sess-ui');
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              activeServerProvider.overrideWithValue(_testServer),
              subsonicClientProvider.overrideWithValue(mockClient),
              playbackControllerProvider.overrideWithValue(pb),
              sharedSessionControllerProvider.overrideWithValue(sessCtrl),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.blue),
              home: const LyricsEditorScreen(trackId: 'tr-101'),
            ),
          ),
        );
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.textContaining('In listening session (2 devices)'), findsOneWidget);
        expect(find.text('Leave session (sync solo)'), findsOneWidget);

        // Speed chips (0.5×, 0.75×) are disabled while speed is locked by session.
        final halfSpeedChip = tester.widget<ChoiceChip>(
          find.ancestor(of: find.text('0.5×'), matching: find.byType(ChoiceChip)),
        );
        expect(halfSpeedChip.onSelected, isNull);

        // Unmount widget and tear down session timers cleanly before FakeAsync verification.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          sessCtrl.dispose();
          await pb.dispose();
        });
      },
    );
  });
}
