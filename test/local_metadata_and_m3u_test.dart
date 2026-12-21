import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/local_library/local_lyrics.dart';
import 'package:kikite/core/local_library/local_metadata_reader.dart';
import 'package:kikite/core/local_library/m3u_playlist_codec.dart';
import 'package:kikite/core/lyrics/lyrics_engine.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ReplayGain & R128 parsing', () {
    test('parseReplayGainDb parses standard and edge-case formats', () {
      expect(parseReplayGainDb('-6.52 dB'), closeTo(-6.52, 1e-6));
      expect(parseReplayGainDb('+2.10 dB'), closeTo(2.10, 1e-6));
      expect(parseReplayGainDb('  -7.25DB  '), closeTo(-7.25, 1e-6));
      expect(parseReplayGainDb('-4.5'), closeTo(-4.5, 1e-6));
      expect(parseReplayGainDb('-6,25 dB'), closeTo(-6.25, 1e-6));
      expect(parseReplayGainDb('\u0000-3.14 dB\u0000'), closeTo(-3.14, 1e-6));
      expect(parseReplayGainDb('0 dB'), closeTo(0.0, 1e-6));
      expect(parseReplayGainDb(null), isNull);
      expect(parseReplayGainDb(''), isNull);
      expect(parseReplayGainDb('not a gain'), isNull);
      expect(parseReplayGainDb('999.0 dB'), isNull);
    });

    test('parseReplayGainPeak parses valid linear peaks and rejects invalid', () {
      expect(parseReplayGainPeak('0.988525'), closeTo(0.988525, 1e-6));
      expect(parseReplayGainPeak('1,0234'), closeTo(1.0234, 1e-6));
      expect(parseReplayGainPeak('-0.5'), isNull);
      expect(parseReplayGainPeak('abc'), isNull);
      expect(parseReplayGainPeak(null), isNull);
    });

    test('parseR128GainDb converts Q7.8 fixed-point with +5.0 dB LUFS offset', () {
      expect(parseR128GainDb('-1280'), closeTo(0.0, 1e-6));
      expect(parseR128GainDb('-2560'), closeTo(-5.0, 1e-6));
      expect(parseR128GainDb('0'), closeTo(5.0, 1e-6));
      expect(parseR128GainDb('+512'), closeTo(7.0, 1e-6));
      expect(parseR128GainDb('  -640\u0000 '), closeTo(2.5, 1e-6));
      expect(parseR128GainDb('-6.5 dB'), isNull);
      expect(parseR128GainDb('invalid'), isNull);
      expect(parseR128GainDb(null), isNull);
    });

    test('extractReplayGainFromKeyValues matches case-insensitively with R128 fallback', () {
      final rg = extractReplayGainFromKeyValues(const {
        'ReplayGain_Track_Gain': '-5.40 dB',
        'REPLAYGAIN_ALBUM_GAIN': '-4.80 dB',
        'replaygain_track_peak': '0.95',
        'REPLAYGAIN_ALBUM_PEAK': '0.99',
        'R128_TRACK_GAIN': '-2560',
      });
      expect(rg.trackGain, closeTo(-5.40, 1e-6));
      expect(rg.albumGain, closeTo(-4.80, 1e-6));
      expect(rg.trackPeak, closeTo(0.95, 1e-6));
      expect(rg.albumPeak, closeTo(0.99, 1e-6));

      final r128Only = extractReplayGainFromKeyValues(const {
        'r128_track_gain': '-2048',
        'R128_ALBUM_GAIN': '-1536',
      });
      expect(r128Only.trackGain, closeTo(-3.0, 1e-6));
      expect(r128Only.albumGain, closeTo(-1.0, 1e-6));
    });

    test('normalizeBitrateToKbps converts bps to kbps cleanly', () {
      expect(normalizeBitrateToKbps(320000), 320);
      expect(normalizeBitrateToKbps(1411200), 1411);
      expect(normalizeBitrateToKbps(320), 320);
      expect(normalizeBitrateToKbps(128), 128);
      expect(normalizeBitrateToKbps(0), 0);
      expect(normalizeBitrateToKbps(-100), 0);
      expect(normalizeBitrateToKbps(null), 0);
    });
  });

  group('Filename & folder fallback parsing', () {
    test('parses simple track-numbered filename', () {
      final fb = parseFilenameFallback('01 - Song.flac');
      expect(fb.trackNumber, 1);
      expect(fb.title, 'Song');
      expect(fb.suffix, 'flac');
      expect(fb.artist, isEmpty);
      expect(fb.album, isEmpty);
    });

    test('parses Artist/Album/02. Track.mp3', () {
      final fb = parseFilenameFallback('/home/rain/Music/Artist/Album/02. Track.mp3');
      expect(fb.artist, 'Artist');
      expect(fb.album, 'Album');
      expect(fb.trackNumber, 2);
      expect(fb.title, 'Track');
      expect(fb.suffix, 'mp3');
    });

    test('parses disc subfolder, album year, and disc-track prefix', () {
      final fb = parseFilenameFallback(
        '/Music/Radiohead/(1997) OK Computer/CD 2/2-05 - Let Down.flac',
      );
      expect(fb.artist, 'Radiohead');
      expect(fb.album, 'OK Computer');
      expect(fb.year, 1997);
      expect(fb.discNumber, 2);
      expect(fb.trackNumber, 5);
      expect(fb.title, 'Let Down');
    });

    test('parses Artist - Album folder and underscore filenames', () {
      final fb = parseFilenameFallback(
        '/Music/Daft Punk - Discovery/04_Harder_Better_Faster_Stronger.ogg',
      );
      expect(fb.artist, 'Daft Punk');
      expect(fb.album, 'Discovery');
      expect(fb.trackNumber, 4);
      expect(fb.title, 'Harder Better Faster Stronger');
    });

    test('splits Artist - Title inside Various Artists folder', () {
      final fb = parseFilenameFallback(
        '/Music/Various Artists/Summer Mix/03 - Boards of Canada - Roygbiv.mp3',
      );
      expect(fb.artist, 'Boards of Canada');
      expect(fb.album, 'Summer Mix');
      expect(fb.trackNumber, 3);
      expect(fb.title, 'Roygbiv');
    });

    test('preserves single-digit leading numbers in titles without separator', () {
      final fb = parseFilenameFallback('/Music/Ariana Grande/Thank U Next/7 Rings.mp3');
      expect(fb.trackNumber, 0);
      expect(fb.title, '7 Rings');
    });

    test('handles Windows backslashes and file:// URIs', () {
      final win = parseFilenameFallback(r'C:\Music\Nujabes\Modal Soul\01 - Feather.m4a');
      expect(win.artist, 'Nujabes');
      expect(win.album, 'Modal Soul');
      expect(win.trackNumber, 1);
      expect(win.title, 'Feather');
      expect(win.suffix, 'm4a');

      final uri = parseFilenameFallback(
        'file:///home/user/Music/Daft%20Punk/Discovery/01%20One%20More%20Time.flac',
      );
      expect(uri.artist, 'Daft Punk');
      expect(uri.album, 'Discovery');
      expect(uri.trackNumber, 1);
      expect(uri.title, 'One More Time');
    });
  });

  group('Audio metadata & cover reading (IO)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('kikite_local_meta_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('reads Vorbis comments, ReplayGain, lyrics, and embedded cover from FLAC', () async {
      final pngBytes = Uint8List.fromList(<int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      ]);
      final flacBytes = _buildMinimalFlac(
        sampleRate: 44100,
        bitsPerSample: 16,
        totalSamples: 44100 * 185,
        comments: const {
          'TITLE': 'Aruarian Dance',
          'ARTIST': 'Nujabes',
          'ALBUMARTIST': 'Nujabes',
          'ALBUM': 'Samurai Champloo Music Record',
          'GENRE': 'Hip-Hop',
          'DATE': '2004',
          'TRACKNUMBER': '3/18',
          'DISCNUMBER': '1/2',
          'LYRICS': '[00:05.00] Instrumental vibes',
          'REPLAYGAIN_TRACK_GAIN': '-6.25 dB',
          'REPLAYGAIN_ALBUM_GAIN': '-5.80 dB',
          'REPLAYGAIN_TRACK_PEAK': '0.9712',
          'REPLAYGAIN_ALBUM_PEAK': '0.9950',
        },
        pictureBytes: pngBytes,
        pictureMime: 'image/png',
      );
      final file = File(p.join(tempDir.path, '03 - fallback.flac'));
      await file.writeAsBytes(flacBytes);

      final meta = await readLocalAudioMetadata(file.path, readCover: true);
      expect(meta.usedFallback, isFalse);
      expect(meta.title, 'Aruarian Dance');
      expect(meta.artist, 'Nujabes');
      expect(meta.albumArtist, 'Nujabes');
      expect(meta.album, 'Samurai Champloo Music Record');
      expect(meta.genre, 'Hip-Hop');
      expect(meta.year, 2004);
      expect(meta.trackNumber, 3);
      expect(meta.discNumber, 1);
      expect(meta.durationSec, 185);
      expect(meta.sampleRate, 44100);
      expect(meta.bitRate, greaterThan(0));
      expect(meta.bitRate, lessThan(10000));
      expect(meta.suffix, 'flac');
      expect(meta.contentType, 'audio/flac');
      expect(meta.embeddedLyrics, '[00:05.00] Instrumental vibes');
      expect(meta.replayGain.trackGain, closeTo(-6.25, 1e-6));
      expect(meta.replayGain.albumGain, closeTo(-5.80, 1e-6));
      expect(meta.replayGain.trackPeak, closeTo(0.9712, 1e-6));
      expect(meta.replayGain.albumPeak, closeTo(0.9950, 1e-6));
      expect(meta.coverBytes, isNotNull);
      expect(meta.coverBytes!.mimeType, 'image/png');
      expect(meta.coverBytes!.bytes, equals(pngBytes));

      final metaNoCover = await readLocalAudioMetadata(file.path, readCover: false);
      expect(metaNoCover.coverBytes, isNull);
      expect(metaNoCover.title, 'Aruarian Dance');
    });

    test('reads R128_TRACK_GAIN / R128_ALBUM_GAIN from Vorbis unknowns', () async {
      final flacBytes = _buildMinimalFlac(
        sampleRate: 48000,
        bitsPerSample: 16,
        totalSamples: 48000 * 60,
        comments: const {
          'TITLE': 'Opus Style',
          'ARTIST': 'Tester',
          'R128_TRACK_GAIN': '-2560',
          'R128_ALBUM_GAIN': '-1280',
        },
      );
      final file = File(p.join(tempDir.path, 'r128.flac'));
      await file.writeAsBytes(flacBytes);

      final meta = await readLocalAudioMetadata(file.path, readCover: false);
      expect(meta.replayGain.trackGain, closeTo(-5.0, 1e-6));
      expect(meta.replayGain.albumGain, closeTo(0.0, 1e-6));
    });

    test('reads ID3v2 tags and TXXX ReplayGain from MP3', () async {
      final mp3Bytes = _buildMinimalMp3WithId3v23(
        frames: const [
          ('TIT2', 'Digital Love'),
          ('TPE1', 'Daft Punk'),
          ('TPE2', 'Daft Punk'),
          ('TALB', 'Discovery'),
          ('TYER', '2001'),
          ('TRCK', '3/14'),
          ('TPOS', '1/1'),
          ('TCON', 'Electronic'),
        ],
        txxxFrames: const [
          ('replaygain_track_gain', '-7.15 dB'),
          ('REPLAYGAIN_ALBUM_GAIN', '-6.40 dB'),
          ('replaygain_track_peak', '0.9881'),
        ],
      );
      final file = File(p.join(tempDir.path, '03.mp3'));
      await file.writeAsBytes(mp3Bytes);

      final meta = await readLocalAudioMetadata(file.path, readCover: false);
      expect(meta.usedFallback, isFalse);
      expect(meta.title, 'Digital Love');
      expect(meta.artist, 'Daft Punk');
      expect(meta.albumArtist, 'Daft Punk');
      expect(meta.album, 'Discovery');
      expect(meta.year, 2001);
      expect(meta.trackNumber, 3);
      expect(meta.discNumber, 1);
      expect(meta.suffix, 'mp3');
      expect(meta.contentType, 'audio/mpeg');
      expect(meta.replayGain.trackGain, closeTo(-7.15, 1e-6));
      expect(meta.replayGain.albumGain, closeTo(-6.40, 1e-6));
      expect(meta.replayGain.trackPeak, closeTo(0.9881, 1e-6));
    });

    test('falls back gracefully on corrupted or missing audio files', () async {
      final albumDir = Directory(p.join(tempDir.path, 'Bonobo', 'Black Sands'));
      await albumDir.create(recursive: true);
      final badFile = File(p.join(albumDir.path, '01 - Prelude.flac'));
      await badFile.writeAsBytes(utf8.encode('not actually a flac file'));

      final meta = await readLocalAudioMetadata(badFile.path);
      expect(meta.usedFallback, isTrue);
      expect(meta.title, 'Prelude');
      expect(meta.artist, 'Bonobo');
      expect(meta.album, 'Black Sands');
      expect(meta.trackNumber, 1);
      expect(meta.suffix, 'flac');
      expect(meta.contentType, 'audio/flac');

      final missing = await readLocalAudioMetadata(
        p.join(albumDir.path, '02 - Kiara.mp3'),
      );
      expect(missing.usedFallback, isTrue);
      expect(missing.title, 'Kiara');
      expect(missing.trackNumber, 2);

      final saf = await readLocalAudioMetadata(
        'content://com.android.externalstorage.documents/document/primary%3AMusic%2F01.flac',
        fallbackRelativePath: 'Bonobo/Black Sands/02 - Kiara.flac',
      );
      expect(saf.usedFallback, isTrue);
      expect(saf.title, 'Kiara');
      expect(saf.artist, 'Bonobo');
      expect(saf.album, 'Black Sands');
    });

    test('findFolderCoverPath detects cover images case-insensitively by priority', () async {
      final dir = Directory(p.join(tempDir.path, 'album'));
      await dir.create(recursive: true);
      final track = File(p.join(dir.path, '01 - Track.flac'));
      await track.writeAsBytes(const [0, 1, 2]);

      expect(await findFolderCoverPath(track.path), isNull);

      final artwork = File(p.join(dir.path, 'ARTWORK.WEBP'));
      await artwork.writeAsBytes(const [1, 2, 3]);
      expect(await findFolderCoverPath(track.path), artwork.path);

      final folderJpg = File(p.join(dir.path, 'Folder.JPG'));
      await folderJpg.writeAsBytes(const [1, 2, 3]);
      expect(await findFolderCoverPath(track.path), folderJpg.path);

      final coverPng = File(p.join(dir.path, 'Cover.PNG'));
      await coverPng.writeAsBytes(const [1, 2, 3]);
      expect(await findFolderCoverPath(track.path), coverPng.path);

      expect(
        await findFolderCoverPath('content://tree/doc/01.flac'),
        isNull,
      );
    });
  });

  group('Local sidecar & embedded lyrics', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('kikite_local_lyrics_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('reads sidecar .lrc and falls back to synced/plain embedded lyrics', () async {
      final audioPath = p.join(tempDir.path, '01 - Hello.flac');
      await File(audioPath).writeAsBytes(const [0]);

      // Plain embedded fallback
      final plainEmbedded = await readLocalTrackLyrics(
        audioPath,
        embeddedLyrics: 'Line one\nLine two',
        displayArtist: 'Artist',
        displayTitle: 'Hello',
      );
      expect(plainEmbedded, hasLength(1));
      expect(plainEmbedded.first.synced, isFalse);
      expect(plainEmbedded.first.source, 'embedded');
      expect(plainEmbedded.first.lines.map((l) => l.value), ['Line one', 'Line two']);

      // Synced embedded fallback
      final syncedEmbedded = await readLocalTrackLyrics(
        audioPath,
        embeddedLyrics: '[00:01.50] First line\n[00:04.00] Second line',
      );
      expect(syncedEmbedded, hasLength(1));
      expect(syncedEmbedded.first.synced, isTrue);
      expect(syncedEmbedded.first.lines[0].start, 1500);
      expect(syncedEmbedded.first.lines[0].value, 'First line');
      expect(syncedEmbedded.first.lines[1].start, 4000);

      // Sidecar .lrc overrides embedded
      final lrcFile = File(p.join(tempDir.path, '01 - Hello.lrc'));
      await lrcFile.writeAsString(
        '[ar:Custom Artist]\n[offset:250]\n[00:02.00] Sidecar line\n',
      );
      final fromLrc = await readLocalTrackLyrics(
        audioPath,
        embeddedLyrics: '[00:01.50] Embedded line',
      );
      expect(fromLrc, hasLength(1));
      expect(fromLrc.first.source, 'sidecar-lrc');
      expect(fromLrc.first.offset, 250);
      expect(fromLrc.first.displayArtist, 'Custom Artist');
      expect(fromLrc.first.lines.single.start, 2000);
      expect(fromLrc.first.lines.single.value, 'Sidecar line');
    });

    test('saveLocalSidecarLyrics round-trips LRC + word-sync YAML and removes stale YAML', () async {
      final audioPath = p.join(tempDir.path, 'track.mp3');
      await File(audioPath).writeAsBytes(const [0]);

      const lrc = '[00:01.00] Hello world\n[00:03.00] Good night\n';
      const yaml = '''
metadata:
  language: en
lines:
  - text: "Hello world"
    start_ms: 1000
    words:
      - text: "Hello "
        start_ms: 1000
        end_ms: 1500
      - text: "world"
        start_ms: 1500
        end_ms: 2100
  - text: "Good night"
    start_ms: 3000
    words:
      - text: "Good "
        start_ms: 3000
        end_ms: 3400
      - text: "night"
        start_ms: 3400
        end_ms: 3900
''';

      final writtenLrcPath = await saveLocalSidecarLyrics(
        audioPath,
        lrc: lrc,
        lyricsfileYaml: yaml,
      );
      expect(writtenLrcPath, p.join(tempDir.path, 'track.lrc'));
      expect(await File(writtenLrcPath).exists(), isTrue);
      expect(
        await File(p.join(tempDir.path, 'track.lyricsfile.yaml')).exists(),
        isTrue,
      );

      // Raw editor read
      final raw = await readLocalRawLyricsForEditor(audioPath);
      expect(raw.writable, isTrue);
      expect(raw.source, 'sidecar-yaml');
      expect(raw.lrc, lrc);
      expect(raw.lyricsfileYaml, yaml);
      expect(raw.sidecarPath, writtenLrcPath);

      // Structured playback read preserves word cues with valid byte offsets
      final structuredList = await readLocalTrackLyrics(audioPath);
      expect(structuredList, hasLength(1));
      final structured = structuredList.first;
      expect(structured.synced, isTrue);
      expect(structured.lang, 'en');
      expect(structured.timing, 'word');
      expect(structured.cueLines, hasLength(2));
      expect(structured.cueLines.first.cues, hasLength(2));
      expect(structured.cueLines.first.cues[0].value, 'Hello');
      expect(structured.cueLines.first.cues[0].start, 1000);
      expect(structured.cueLines.first.cues[0].end, 1500);
      expect(structured.cueLines.first.cues[1].value, 'world');
      expect(structured.cueLines.first.cues[1].start, 1500);

      final prepared = prepareLyrics(structured);
      final conformance = checkLyricsConformance(structured, prepared);
      expect(conformance.ok, isTrue, reason: conformance.notes.join('; '));

      // Saving again with empty lyricsfileYaml removes stale .lyricsfile.yaml
      await saveLocalSidecarLyrics(audioPath, lrc: lrc, lyricsfileYaml: '');
      expect(
        await File(p.join(tempDir.path, 'track.lyricsfile.yaml')).exists(),
        isFalse,
      );
      final rawAfter = await readLocalRawLyricsForEditor(audioPath);
      expect(rawAfter.hasWordSync, isFalse);
      expect(rawAfter.source, 'sidecar-lrc');
    });

    test('reads .elrc and .srt sidecars when higher-priority files are absent', () async {
      final elrcTrack = p.join(tempDir.path, 'karaoke.flac');
      await File(elrcTrack).writeAsBytes(const [0]);
      await File(p.join(tempDir.path, 'karaoke.elrc')).writeAsString(
        '[00:01.00]<00:01.00>Sing <00:01.50>along<00:02.00>\n',
      );

      final elrcParsed = await readLocalTrackLyrics(elrcTrack);
      expect(elrcParsed, hasLength(1));
      expect(elrcParsed.first.source, 'sidecar-elrc');
      expect(elrcParsed.first.hasCues, isTrue);
      expect(elrcParsed.first.cueLines.single.cues.map((c) => c.value), ['Sing', 'along']);

      final srtTrack = p.join(tempDir.path, 'subtitled.flac');
      await File(srtTrack).writeAsBytes(const [0]);
      await File(p.join(tempDir.path, 'subtitled.srt')).writeAsString(
        '1\n00:00:02,500 --> 00:00:05,000\nSubtitle line\n',
      );
      final srtParsed = await readLocalTrackLyrics(srtTrack);
      expect(srtParsed, hasLength(1));
      expect(srtParsed.first.source, 'sidecar-srt');
      expect(srtParsed.first.synced, isTrue);
      expect(srtParsed.first.lines.single.start, 2500);
      expect(srtParsed.first.lines.single.value, 'Subtitle line');
    });

    test('content:// URIs report writable=false and reject sidecar writes', () async {
      final raw = await readLocalRawLyricsForEditor(
        'content://com.android.externalstorage/track.flac',
        embeddedLyrics: 'Embedded text',
      );
      expect(raw.writable, isFalse);
      expect(raw.lrc, 'Embedded text');
      expect(raw.source, 'embedded');

      expect(
        () => saveLocalSidecarLyrics(
          'content://com.android.externalstorage/track.flac',
          lrc: '[00:01.00] Hi',
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('M3U8 playlist codec', () {
    test('parseM3u resolves relative paths, file:// URIs, BOM, and ignores comments', () {
      const m3u = '\uFEFF#EXTM3U\r\n'
          '#PLAYLIST:Night Drive\r\n'
          '\r\n'
          '#EXTINF:245,Kavinsky - Nightcall\r\n'
          '../Synthwave/01 - Nightcall.flac\r\n'
          '# A comment line\r\n'
          'Sub\\02 - Track.mp3\r\n'
          'file:///home/rain/Music/Daft%20Punk/01%20-%20One%20More%20Time.flac\r\n'
          '/absolute/path/track.opus\r\n'
          'content://com.android.externalstorage/doc/42\r\n';

      expect(parseM3uPlaylistName(m3u), 'Night Drive');

      final paths = parseM3u(m3u, baseDir: '/home/rain/Music/Playlists');
      expect(paths, [
        '/home/rain/Music/Synthwave/01 - Nightcall.flac',
        '/home/rain/Music/Playlists/Sub/02 - Track.mp3',
        '/home/rain/Music/Daft Punk/01 - One More Time.flac',
        '/absolute/path/track.opus',
        'content://com.android.externalstorage/doc/42',
      ]);
    });

    test('encodeM3u8 outputs Extended M3U8 and round-trips through parseM3u', () {
      const tracks = [
        Track(
          id: 't1',
          title: 'Nightcall',
          artist: 'Kavinsky',
          duration: 258,
          path: '/music/Kavinsky/OutRun/01 - Nightcall.flac',
        ),
        Track(
          id: 't2',
          title: 'No Artist Track',
          duration: 180,
          path: '/music/misc/instrumental.mp3',
        ),
        Track(
          id: 't3',
          title: 'Missing Path Should Be Skipped',
          artist: 'Ghost',
          duration: 100,
        ),
      ];

      final encoded = encodeM3u8('Synth Favorites', tracks);
      expect(
        encoded,
        '#EXTM3U\n'
        '#PLAYLIST:Synth Favorites\n'
        '#EXTINF:258,Kavinsky - Nightcall\n'
        '/music/Kavinsky/OutRun/01 - Nightcall.flac\n'
        '#EXTINF:180,No Artist Track\n'
        '/music/misc/instrumental.mp3\n',
      );

      expect(parseM3uPlaylistName(encoded), 'Synth Favorites');
      final decoded = parseM3u(encoded, baseDir: '/music');
      expect(decoded, [
        '/music/Kavinsky/OutRun/01 - Nightcall.flac',
        '/music/misc/instrumental.mp3',
      ]);
    });
  });
}

// ---------------------------------------------------------------------------
// Synthetic binary audio test helpers
// ---------------------------------------------------------------------------

Uint8List _buildMinimalFlac({
  required int sampleRate,
  required int bitsPerSample,
  required int totalSamples,
  required Map<String, String> comments,
  Uint8List? pictureBytes,
  String pictureMime = 'image/png',
}) {
  final out = BytesBuilder();
  out.add(ascii.encode('fLaC'));

  // 1. STREAMINFO block (type 0, 34 bytes).
  final streamInfo = Uint8List(34);
  // min/max block size = 4096
  streamInfo[0] = 0x10;
  streamInfo[1] = 0x00;
  streamInfo[2] = 0x10;
  streamInfo[3] = 0x00;
  // bytes 10..17 pack: sampleRate (20 bits) | channels-1 (3 bits) |
  // bps-1 (5 bits) | totalSamples (36 bits)
  const channelsMinus1 = 1; // stereo
  final bpsMinus1 = bitsPerSample - 1;
  streamInfo[10] = (sampleRate >> 12) & 0xFF;
  streamInfo[11] = (sampleRate >> 4) & 0xFF;
  streamInfo[12] =
      ((sampleRate & 0x0F) << 4) |
      ((channelsMinus1 & 0x07) << 1) |
      ((bpsMinus1 >> 4) & 0x01);
  streamInfo[13] = ((bpsMinus1 & 0x0F) << 4) | ((totalSamples >> 32) & 0x0F);
  streamInfo[14] = (totalSamples >> 24) & 0xFF;
  streamInfo[15] = (totalSamples >> 16) & 0xFF;
  streamInfo[16] = (totalSamples >> 8) & 0xFF;
  streamInfo[17] = totalSamples & 0xFF;
  _addFlacBlock(out, type: 0, isLast: false, payload: streamInfo);

  // 2. VORBIS_COMMENT block (type 4).
  final vc = BytesBuilder();
  final vendor = utf8.encode('kikite-test');
  vc.add(_uint32LE(vendor.length));
  vc.add(vendor);
  vc.add(_uint32LE(comments.length));
  for (final entry in comments.entries) {
    final kv = utf8.encode('${entry.key}=${entry.value}');
    vc.add(_uint32LE(kv.length));
    vc.add(kv);
  }
  final hasPicture = pictureBytes != null && pictureBytes.isNotEmpty;
  _addFlacBlock(out, type: 4, isLast: !hasPicture, payload: vc.toBytes());

  // 3. Optional PICTURE block (type 6).
  if (hasPicture) {
    final pic = BytesBuilder();
    final mimeBytes = ascii.encode(pictureMime);
    pic.add(_uint32BE(3)); // coverFront
    pic.add(_uint32BE(mimeBytes.length));
    pic.add(mimeBytes);
    pic.add(_uint32BE(0)); // description length
    pic.add(_uint32BE(1)); // width
    pic.add(_uint32BE(1)); // height
    pic.add(_uint32BE(24)); // depth
    pic.add(_uint32BE(0)); // colors
    pic.add(_uint32BE(pictureBytes.length));
    pic.add(pictureBytes);
    _addFlacBlock(out, type: 6, isLast: true, payload: pic.toBytes());
  }

  return out.toBytes();
}

void _addFlacBlock(
  BytesBuilder out, {
  required int type,
  required bool isLast,
  required Uint8List payload,
}) {
  final header = Uint8List(4);
  header[0] = (isLast ? 0x80 : 0x00) | (type & 0x7F);
  header[1] = (payload.length >> 16) & 0xFF;
  header[2] = (payload.length >> 8) & 0xFF;
  header[3] = payload.length & 0xFF;
  out.add(header);
  out.add(payload);
}

Uint8List _buildMinimalMp3WithId3v23({
  required List<(String id, String text)> frames,
  required List<(String desc, String value)> txxxFrames,
}) {
  final body = BytesBuilder();
  for (final (id, text) in frames) {
    final encoded = utf8.encode(text);
    final payload = Uint8List(1 + encoded.length);
    payload[0] = 3; // UTF-8
    payload.setRange(1, payload.length, encoded);
    body.add(ascii.encode(id));
    body.add(_uint32BE(payload.length));
    body.add(const [0, 0]); // flags
    body.add(payload);
  }
  for (final (desc, value) in txxxFrames) {
    final descBytes = utf8.encode(desc);
    final valBytes = utf8.encode(value);
    final payload = Uint8List(1 + descBytes.length + 1 + valBytes.length);
    payload[0] = 3; // UTF-8
    payload.setRange(1, 1 + descBytes.length, descBytes);
    payload[1 + descBytes.length] = 0; // null separator
    payload.setRange(1 + descBytes.length + 1, payload.length, valBytes);
    body.add(ascii.encode('TXXX'));
    body.add(_uint32BE(payload.length));
    body.add(const [0, 0]);
    body.add(payload);
  }

  final bodyBytes = body.toBytes();
  final size = bodyBytes.length;
  final id3Header = Uint8List.fromList(<int>[
    0x49, 0x44, 0x33, // "ID3"
    0x03, 0x00, // v2.3.0
    0x00, // flags
    (size >> 21) & 0x7F,
    (size >> 14) & 0x7F,
    (size >> 7) & 0x7F,
    size & 0x7F,
  ]);

  // Append a valid MPEG1 Layer III 128kbps 44.1kHz stereo frame (417 bytes).
  final mpegFrame = Uint8List(417);
  mpegFrame[0] = 0xFF;
  mpegFrame[1] = 0xFB;
  mpegFrame[2] = 0x90;
  mpegFrame[3] = 0x00;

  final out = BytesBuilder();
  out.add(id3Header);
  out.add(bodyBytes);
  out.add(mpegFrame);
  return out.toBytes();
}

Uint8List _uint32LE(int v) {
  final b = Uint8List(4);
  ByteData.sublistView(b).setUint32(0, v, Endian.little);
  return b;
}

Uint8List _uint32BE(int v) {
  final b = Uint8List(4);
  ByteData.sublistView(b).setUint32(0, v, Endian.big);
  return b;
}
