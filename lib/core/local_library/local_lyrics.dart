import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../features/lyrics/lrc_editor_model.dart';
import '../../features/lyrics/lyrics_file_importer.dart';
import '../api/subsonic_models.dart';
import 'local_lyrics_stub.dart'
    if (dart.library.io) 'local_lyrics_io.dart'
    as impl;

/// Ordered sidecar lyric extensions searched adjacent to a local audio file.
const List<String> localLyricsSidecarSuffixes = <String>[
  '.lyricsfile.yaml',
  '.lrc',
  '.elrc',
  '.srt',
  '.vtt',
  '.ttml',
  '.txt',
];

/// Raw local lyrics payload loaded for the Lyrics Editor.
@immutable
class LocalRawLyrics {
  const LocalRawLyrics({
    this.lrc = '',
    this.lyricsfileYaml = '',
    this.source = '',
    this.writable = false,
    this.sidecarPath = '',
  });

  final String lrc;
  final String lyricsfileYaml;
  final String source;
  final bool writable;
  final String sidecarPath;

  bool get hasWordSync => lyricsfileYaml.trim().isNotEmpty;
  bool get isEmpty => lrc.trim().isEmpty && lyricsfileYaml.trim().isEmpty;

  LocalRawLyrics copyWith({
    String? lrc,
    String? lyricsfileYaml,
    String? source,
    bool? writable,
    String? sidecarPath,
  }) => LocalRawLyrics(
    lrc: lrc ?? this.lrc,
    lyricsfileYaml: lyricsfileYaml ?? this.lyricsfileYaml,
    source: source ?? this.source,
    writable: writable ?? this.writable,
    sidecarPath: sidecarPath ?? this.sidecarPath,
  );
}

/// Loads lyrics for a local audio track, checking adjacent sidecar files first
/// (`.lyricsfile.yaml`, `.lrc`, `.elrc`, `.srt`, `.vtt`, `.ttml`, `.txt`) and
/// falling back to [embeddedLyrics].
Future<List<StructuredLyrics>> readLocalTrackLyrics(
  String audioFilePath, {
  String? embeddedLyrics,
  String displayArtist = '',
  String displayTitle = '',
}) => impl.readLocalTrackLyrics(
  audioFilePath,
  embeddedLyrics: embeddedLyrics,
  displayArtist: displayArtist,
  displayTitle: displayTitle,
);

/// Loads editable raw LRC and optional `.lyricsfile.yaml` content for a local
/// audio track.
Future<LocalRawLyrics> readLocalRawLyricsForEditor(
  String audioFilePath, {
  String? embeddedLyrics,
}) => impl.readLocalRawLyricsForEditor(
  audioFilePath,
  embeddedLyrics: embeddedLyrics,
);

/// Atomically writes `<base>.lrc` (and `<base>.lyricsfile.yaml` when
/// [lyricsfileYaml] is non-empty, or removes any stale `.lyricsfile.yaml` when
/// empty) next to [audioFilePath].
///
/// Returns the written `.lrc` sidecar path.
Future<String> saveLocalSidecarLyrics(
  String audioFilePath, {
  required String lrc,
  String lyricsfileYaml = '',
}) => impl.saveLocalSidecarLyrics(
  audioFilePath,
  lrc: lrc,
  lyricsfileYaml: lyricsfileYaml,
);

/// Parses raw lyric text (embedded tags or sidecar content) into a
/// [StructuredLyrics] entry, auto-detecting synced LRC/ELRC/SRT/VTT/TTML/YAML
/// vs plain text and preserving word-level cues.
StructuredLyrics? parseLocalLyricsText(
  String rawText, {
  String? fileName,
  String source = 'embedded',
  String displayArtist = '',
  String displayTitle = '',
}) {
  final trimmed = rawText.trim();
  if (trimmed.isEmpty) return null;
  final imported = importLyricsFromString(rawText, fileName: fileName);
  return lrcDocumentToStructuredLyrics(
    imported.document,
    source: source,
    displayArtist: displayArtist,
    displayTitle: displayTitle,
  );
}

/// Converts an [LrcDocument] into a [StructuredLyrics] payload ready for
/// `prepareLyrics`, preserving line timestamps, offset, language, and
/// byte-offset-accurate word cues.
StructuredLyrics? lrcDocumentToStructuredLyrics(
  LrcDocument doc, {
  String source = 'lrc',
  String displayArtist = '',
  String displayTitle = '',
}) {
  if (doc.lines.isEmpty) return null;

  var offsetMs = 0;
  var lang = doc.language.trim().isNotEmpty ? doc.language.trim() : 'und';
  var artist = displayArtist.trim();
  var title = displayTitle.trim();

  for (final tag in doc.metaTags) {
    final key = tag.key.trim().toLowerCase();
    final val = tag.value.trim();
    if (val.isEmpty) continue;
    switch (key) {
      case 'offset':
        offsetMs = int.tryParse(val) ?? offsetMs;
      case 'la' || 'lang' || 'language':
        if (lang == 'und') lang = val;
      case 'ar':
        if (artist.isEmpty) artist = val;
      case 'ti':
        if (title.isEmpty) title = val;
    }
  }

  final synced = doc.hasLineTimestamps || doc.hasWordTimestamps;
  final indexedLines = <(int order, LrcEditableLine line)>[
    for (var i = 0; i < doc.lines.length; i++) (i, doc.lines[i]),
  ];

  if (synced) {
    indexedLines.sort((a, b) {
      final aStart = _effectiveLineStartMs(a.$2);
      final bStart = _effectiveLineStartMs(b.$2);
      if (aStart == null && bStart == null) return a.$1.compareTo(b.$1);
      if (aStart == null) return 1;
      if (bStart == null) return -1;
      final cmp = aStart.compareTo(bStart);
      return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
    });
  }

  final lyricLines = <LyricLine>[];
  final cueLines = <LyricCueLine>[];

  for (final entry in indexedLines) {
    final editable = entry.$2;
    final lineStart = synced ? _effectiveLineStartMs(editable) : null;
    final lineIndex = lyricLines.length;

    if (editable.hasWordTimestamps) {
      final built = _buildCueLine(
        index: lineIndex,
        line: editable,
        lineStartMs: lineStart,
      );
      if (built != null) {
        lyricLines.add(
          LyricLine(
            start: built.start ?? lineStart,
            end: built.end,
            value: built.value,
          ),
        );
        cueLines.add(built);
        continue;
      }
    }

    lyricLines.add(
      LyricLine(
        start: lineStart,
        value: editable.text,
      ),
    );
  }

  if (lyricLines.isEmpty) return null;

  final timing = cueLines.isNotEmpty
      ? 'word'
      : (synced ? 'line' : 'unsynced');

  return StructuredLyrics(
    displayArtist: artist,
    displayTitle: title,
    lang: lang,
    offset: offsetMs,
    synced: synced,
    lines: lyricLines,
    cueLines: cueLines,
    source: source,
    timing: timing,
  );
}

int? _effectiveLineStartMs(LrcEditableLine line) {
  if (line.timeMs != null) return line.timeMs;
  for (final w in line.words) {
    if (w.startMs != null) return w.startMs;
  }
  return null;
}

LyricCueLine? _buildCueLine({
  required int index,
  required LrcEditableLine line,
  required int? lineStartMs,
}) {
  final textParts = <String>[];
  final rawDrafts =
      <(int start, int? end, int byteStart, int byteEnd, String value)>[];
  var byteCursor = 0;
  var lastStart = lineStartMs ?? 0;

  for (final word in line.words) {
    final rawWord = word.text;
    if (rawWord.isEmpty) continue;

    if (textParts.isNotEmpty &&
        !textParts.last.endsWith(' ') &&
        !rawWord.startsWith(' ')) {
      textParts.add(' ');
      byteCursor += 1;
    }

    final trimmedLeft = rawWord.replaceFirst(RegExp(r'^\s+'), '');
    final leading = rawWord.substring(0, rawWord.length - trimmedLeft.length);
    final core = trimmedLeft.replaceFirst(RegExp(r'\s+$'), '');
    final trailing = trimmedLeft.substring(core.length);

    if (leading.isNotEmpty) {
      textParts.add(leading);
      byteCursor += utf8.encode(leading).length;
    }

    if (core.isNotEmpty) {
      final coreBytes = utf8.encode(core);
      final bStart = byteCursor;
      final bEnd = byteCursor + coreBytes.length - 1;
      final wStart = word.startMs ?? lastStart;
      lastStart = wStart;
      rawDrafts.add((wStart, word.endMs, bStart, bEnd, core));
      textParts.add(core);
      byteCursor += coreBytes.length;
    }

    if (trailing.isNotEmpty) {
      textParts.add(trailing);
      byteCursor += utf8.encode(trailing).length;
    }
  }

  if (rawDrafts.isEmpty) return null;

  final fullValue = textParts.join('');
  // Fill missing intermediate end timestamps if the line carries end timing,
  // and enforce all-or-none end timestamps for LyricsEngine conformance.
  final hasAnyEnd = rawDrafts.any((d) => d.$2 != null);
  final resolvedEnds = <int?>[];
  for (var i = 0; i < rawDrafts.length; i++) {
    var end = rawDrafts[i].$2;
    if (end == null && hasAnyEnd && i + 1 < rawDrafts.length) {
      final nextStart = rawDrafts[i + 1].$1;
      if (nextStart >= rawDrafts[i].$1) {
        end = nextStart;
      }
    }
    resolvedEnds.add(end);
  }
  final allHaveEnd = resolvedEnds.every((e) => e != null);

  final cues = <LyricCue>[
    for (var i = 0; i < rawDrafts.length; i++)
      LyricCue(
        start: rawDrafts[i].$1,
        end: allHaveEnd ? resolvedEnds[i] : null,
        byteStart: rawDrafts[i].$3,
        byteEnd: rawDrafts[i].$4,
        value: rawDrafts[i].$5,
      ),
  ];

  final effectiveStart = lineStartMs ?? cues.first.start;
  final effectiveEnd = allHaveEnd ? cues.last.end : null;

  return LyricCueLine(
    index: index,
    start: effectiveStart,
    end: effectiveEnd,
    value: fullValue.isNotEmpty ? fullValue : line.text,
    cues: cues,
  );
}
