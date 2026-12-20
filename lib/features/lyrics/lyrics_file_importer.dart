import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'lrc_editor_model.dart';

/// File extensions accepted by the Lyrics Editor drag-and-drop zone and picker.
const List<String> supportedLyricsImportExtensions = [
  'lrc',
  'elrc',
  'srt',
  'vtt',
  'ttml',
  'xml',
  'ass',
  'ssa',
  'yaml',
  'yml',
  'txt',
];

/// Recognized lyric/subtitle file formats supported for editor import.
enum LyricsImportFormat {
  enhancedLrc('Enhanced LRC'),
  lrc('LRC'),
  lyricsfileYaml('Lyrics YAML'),
  ttml('TTML'),
  srt('SubRip (SRT)'),
  vtt('WebVTT'),
  ass('ASS / SSA'),
  plainText('Plain text');

  const LyricsImportFormat(this.label);
  final String label;
}

/// Result of importing an external lyric/subtitle file into the editor.
@immutable
class ImportedLyricsResult {
  const ImportedLyricsResult({
    required this.format,
    required this.document,
    this.fileName,
  });

  final LyricsImportFormat format;
  final LrcDocument document;
  final String? fileName;

  int get lineCount => document.lines.length;
  bool get hasWordTimestamps => document.hasWordTimestamps;
  bool get hasLineTimestamps => document.hasLineTimestamps;
}

/// Decodes raw file bytes into a string, stripping UTF-8/UTF-16 BOMs and
/// falling back gracefully to Latin-1 if the file is not valid UTF-8.
String decodeLyricsBytes(Uint8List bytes) {
  if (bytes.isEmpty) return '';
  // UTF-8 BOM
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return _decodeUtf8OrLatin1(bytes.sublist(3));
  }
  // UTF-16 LE BOM
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: true);
  }
  // UTF-16 BE BOM
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: false);
  }
  return _decodeUtf8OrLatin1(bytes);
}

String _decodeUtf8OrLatin1(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
  final count = bytes.length ~/ 2;
  final units = Uint16List(count);
  for (var i = 0; i < count; i++) {
    final lo = bytes[i * 2];
    final hi = bytes[i * 2 + 1];
    units[i] = littleEndian ? (lo | (hi << 8)) : ((lo << 8) | hi);
  }
  return String.fromCharCodes(units);
}

String _extensionOf(String? fileName) {
  if (fileName == null || fileName.isEmpty) return '';
  final lower = fileName.trim().toLowerCase();
  if (lower.endsWith('.lyricsfile.yaml')) return 'yaml';
  final dot = lower.lastIndexOf('.');
  if (dot < 0 || dot == lower.length - 1) return '';
  return lower.substring(dot + 1);
}

/// Returns `true` if [fileName] has one of [supportedLyricsImportExtensions].
bool isSupportedLyricsFileName(String fileName) {
  final ext = _extensionOf(fileName);
  return supportedLyricsImportExtensions.contains(ext);
}

final RegExp _inlineWordTsRe = RegExp(
  r'<(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?>',
);
final RegExp _leadingLrcTsRe = RegExp(
  r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
);
final RegExp _srtTimingLineRe = RegExp(
  r'^\s*(\d{1,2}:)?(\d{1,2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d{1,2}:)?(\d{1,2}):(\d{2})[,.](\d{1,3})',
);
final RegExp _assDialogueCheckRe = RegExp(
  r'^\s*Dialogue\s*:',
  multiLine: true,
  caseSensitive: false,
);

/// Detects the lyric/subtitle format from [fileName] and [content].
LyricsImportFormat detectLyricsImportFormat(
  String content, {
  String? fileName,
}) {
  final normalized = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final trimmed = normalized.trimLeft();
  final ext = _extensionOf(fileName);

  // Strong content-based signatures first for unambiguous formats.
  if (trimmed.startsWith('WEBVTT')) return LyricsImportFormat.vtt;
  if (_looksLikeTtml(trimmed)) return LyricsImportFormat.ttml;
  if (_looksLikeAss(trimmed)) return LyricsImportFormat.ass;
  if (_looksLikeLyricsfileYaml(trimmed)) {
    return LyricsImportFormat.lyricsfileYaml;
  }

  // Extension-guided detection.
  switch (ext) {
    case 'elrc':
      return _inlineWordTsRe.hasMatch(normalized)
          ? LyricsImportFormat.enhancedLrc
          : LyricsImportFormat.lrc;
    case 'lrc':
      return _inlineWordTsRe.hasMatch(normalized)
          ? LyricsImportFormat.enhancedLrc
          : LyricsImportFormat.lrc;
    case 'srt':
      return LyricsImportFormat.srt;
    case 'vtt':
      return LyricsImportFormat.vtt;
    case 'ttml':
    case 'xml':
      return _looksLikeTtml(trimmed)
          ? LyricsImportFormat.ttml
          : LyricsImportFormat.plainText;
    case 'ass':
    case 'ssa':
      return LyricsImportFormat.ass;
    case 'yaml':
    case 'yml':
      return LyricsImportFormat.lyricsfileYaml;
  }

  // Content sniffing fallback (e.g., `.txt` containing LRC/SRT/VTT).
  if (_looksLikeSrtOrVtt(normalized)) {
    return normalized.contains(',') &&
            RegExp(r'\d{2}:\d{2},\d{3}\s*-->').hasMatch(normalized)
        ? LyricsImportFormat.srt
        : LyricsImportFormat.vtt;
  }
  if (_leadingLrcTsRe.hasMatch(normalized)) {
    return _inlineWordTsRe.hasMatch(normalized)
        ? LyricsImportFormat.enhancedLrc
        : LyricsImportFormat.lrc;
  }

  return LyricsImportFormat.plainText;
}

bool _looksLikeTtml(String trimmed) {
  final lower = trimmed.toLowerCase();
  return lower.contains('<tt') &&
      (lower.contains('ttml') ||
          lower.contains('<body') ||
          lower.contains('<p '));
}

bool _looksLikeAss(String trimmed) {
  final lower = trimmed.toLowerCase();
  return (lower.contains('[script info]') || lower.contains('[events]')) &&
      _assDialogueCheckRe.hasMatch(trimmed);
}

bool _looksLikeLyricsfileYaml(String trimmed) {
  return RegExp(r'^lines\s*:', multiLine: true).hasMatch(trimmed) &&
      trimmed.contains('start_ms:');
}

bool _looksLikeSrtOrVtt(String normalized) {
  for (final line in normalized.split('\n')) {
    if (_srtTimingLineRe.hasMatch(line)) return true;
  }
  return false;
}

/// Imports lyric bytes from a dropped or selected file into an [LrcDocument].
ImportedLyricsResult importLyricsFromBytes(
  Uint8List bytes, {
  String? fileName,
}) {
  final text = decodeLyricsBytes(bytes);
  return importLyricsFromString(text, fileName: fileName);
}

/// Imports lyric text from any supported format into an [LrcDocument].
ImportedLyricsResult importLyricsFromString(
  String rawContent, {
  String? fileName,
}) {
  final cleaned = rawContent.startsWith('\uFEFF')
      ? rawContent.substring(1)
      : rawContent;
  final format = detectLyricsImportFormat(cleaned, fileName: fileName);
  final doc = switch (format) {
    LyricsImportFormat.enhancedLrc => parseEnhancedLrcDocument(cleaned),
    LyricsImportFormat.lrc => parseLrcDocument(cleaned),
    LyricsImportFormat.lyricsfileYaml => parseLyricsfileYaml(cleaned),
    LyricsImportFormat.ttml => parseTtmlDocument(cleaned),
    LyricsImportFormat.srt => parseSrtDocument(cleaned),
    LyricsImportFormat.vtt => parseVttDocument(cleaned),
    LyricsImportFormat.ass => parseAssDocument(cleaned),
    LyricsImportFormat.plainText => parseLrcDocument(cleaned),
  };
  return ImportedLyricsResult(
    format: format,
    document: doc,
    fileName: fileName,
  );
}

// ---------------------------------------------------------------------------
// Enhanced LRC (`.elrc` / `.lrc` with `<mm:ss.xx>` word timestamps)
// ---------------------------------------------------------------------------

final RegExp _metaTagRe = RegExp(r'^\[([a-zA-Z][a-zA-Z0-9_-]*):(.*)\]$');

/// Parses Enhanced LRC preserving `<mm:ss.xx>` word-level timestamps into
/// [LrcEditableLine.words].
LrcDocument parseEnhancedLrcDocument(String raw) {
  final metaTags = <LrcMetaTag>[];
  final lines = <LrcEditableLine>[];

  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  for (final rawLine in normalized.split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;

    final matches = <Match>[];
    var cursor = 0;
    while (cursor < trimmed.length) {
      final sub = trimmed.substring(cursor);
      final m = _leadingLrcTsRe.matchAsPrefix(sub);
      if (m == null) break;
      matches.add(m);
      cursor += m.end;
      while (cursor < trimmed.length && trimmed[cursor] == ' ') {
        cursor++;
      }
    }

    if (matches.isNotEmpty) {
      final rawBody = trimmed.substring(cursor);
      final firstLineMs = parseLrcTimestamp(matches.first.group(0)!);
      final parsedWords = _parseEnhancedLrcWords(
        rawBody,
        fallbackStartMs: firstLineMs,
      );
      final plainBody = stripInlineWordMarkers(rawBody).trim();

      for (var i = 0; i < matches.length; i++) {
        final ts = parseLrcTimestamp(matches[i].group(0)!);
        final deltaMs = (ts != null && firstLineMs != null)
            ? ts - firstLineMs
            : 0;
        final shiftedWords = parsedWords.isEmpty
            ? const <LrcEditableWord>[]
            : (deltaMs == 0
                  ? parsedWords
                  : [
                      for (final w in parsedWords)
                        w.copyWith(
                          startMs: w.startMs == null
                              ? null
                              : (w.startMs! + deltaMs).clamp(0, 1 << 30),
                          endMs: w.endMs == null
                              ? null
                              : (w.endMs! + deltaMs).clamp(0, 1 << 30),
                        ),
                    ]);
        lines.add(
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: ts ?? shiftedWords.firstOrNull?.startMs,
            text: plainBody,
            words: shiftedWords,
          ),
        );
      }
      continue;
    }

    final meta = _metaTagRe.firstMatch(trimmed);
    if (meta != null) {
      metaTags.add(
        LrcMetaTag(
          key: meta.group(1)!.trim(),
          value: meta.group(2)!.trim(),
        ),
      );
      continue;
    }

    lines.add(
      LrcEditableLine(
        id: nextLrcEditableLineId(),
        timeMs: null,
        text: stripInlineWordMarkers(trimmed).trim(),
      ),
    );
  }

  return LrcDocument(metaTags: metaTags, lines: lines);
}

List<LrcEditableWord> _parseEnhancedLrcWords(
  String rawBody, {
  int? fallbackStartMs,
}) {
  final tagMatches = _inlineWordTsRe.allMatches(rawBody).toList();
  if (tagMatches.isEmpty) return const [];

  final words = <LrcEditableWord>[];
  // Text before first `<mm:ss.xx>` marker, if any.
  final prefix = rawBody.substring(0, tagMatches.first.start);
  if (prefix.trim().isNotEmpty) {
    final firstTagMs = _parseAngleTimestamp(tagMatches.first);
    words.add(
      LrcEditableWord(
        text: prefix.trimLeft(),
        startMs: fallbackStartMs,
        endMs: firstTagMs,
      ),
    );
  }

  for (var i = 0; i < tagMatches.length; i++) {
    final m = tagMatches[i];
    final startMs = _parseAngleTimestamp(m);
    final nextStart = i + 1 < tagMatches.length
        ? tagMatches[i + 1].start
        : rawBody.length;
    final nextTs = i + 1 < tagMatches.length
        ? _parseAngleTimestamp(tagMatches[i + 1])
        : null;
    final segment = rawBody.substring(m.end, nextStart);

    // Trailing timestamp like `<00:15.20>` with no following text acts as endMs
    // for the preceding word.
    if (segment.trim().isEmpty) {
      if (words.isNotEmpty && startMs != null && words.last.endMs == null) {
        final prev = words.removeLast();
        words.add(prev.copyWith(endMs: startMs));
      }
      continue;
    }

    // Split multi-word segment cleanly while preserving trailing spaces.
    final hasTrailingSpace = segment.endsWith(' ');
    final trimmedSeg = segment.trim();
    final tokens = RegExp(r'\S+').allMatches(trimmedSeg).toList();
    for (var t = 0; t < tokens.length; t++) {
      final isLastInSeg = t == tokens.length - 1;
      final tokenText = tokens[t].group(0)!;
      final needsSpace = !isLastInSeg || (hasTrailingSpace && i + 1 < tagMatches.length);
      words.add(
        LrcEditableWord(
          text: needsSpace ? '$tokenText ' : tokenText,
          startMs: t == 0 ? startMs : null,
          endMs: isLastInSeg ? nextTs : null,
        ),
      );
    }
  }

  // Trim trailing space on final word.
  if (words.isNotEmpty && words.last.text.endsWith(' ')) {
    final last = words.removeLast();
    words.add(last.copyWith(text: last.text.trimRight()));
  }
  return words;
}

int? _parseAngleTimestamp(Match m) {
  final inner = '${m.group(1)}:${m.group(2)}${m.group(3) != null ? '.${m.group(3)}' : ''}';
  return parseLrcTimestamp(inner);
}

// ---------------------------------------------------------------------------
// SubRip (`.srt`)
// ---------------------------------------------------------------------------

/// Parses SubRip (`.srt`) subtitle cues into an [LrcDocument].
LrcDocument parseSrtDocument(String raw) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final blocks = normalized.split(RegExp(r'\n{2,}'));
  final lines = <LrcEditableLine>[];

  for (final block in blocks) {
    final rawLines = block
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (rawLines.isEmpty) continue;

    var timingIdx = -1;
    Match? timingMatch;
    for (var i = 0; i < rawLines.length; i++) {
      final m = _srtTimingLineRe.firstMatch(rawLines[i]);
      if (m != null) {
        timingIdx = i;
        timingMatch = m;
        break;
      }
    }
    if (timingMatch == null || timingIdx < 0) continue;

    final startMs = _parseCueTimeMatch(
      timingMatch.group(1),
      timingMatch.group(2)!,
      timingMatch.group(3)!,
      timingMatch.group(4)!,
    );
    final textParts = <String>[];
    for (var i = timingIdx + 1; i < rawLines.length; i++) {
      final cleaned = _cleanSubtitleMarkup(rawLines[i]);
      if (cleaned.isNotEmpty) textParts.add(cleaned);
    }
    if (textParts.isEmpty) continue;
    lines.add(
      LrcEditableLine(
        id: nextLrcEditableLineId(),
        timeMs: startMs,
        text: textParts.join(' '),
      ),
    );
  }

  return LrcDocument(lines: lines);
}

// ---------------------------------------------------------------------------
// WebVTT (`.vtt`) — including inline `<HH:MM:SS.mmm>` karaoke timestamps
// ---------------------------------------------------------------------------

final RegExp _vttInlineTsRe = RegExp(
  r'<(\d{1,2}:)?(\d{2}):(\d{2})\.(\d{1,3})>',
);

/// Parses WebVTT (`.vtt`) cues into an [LrcDocument], preserving inline
/// karaoke `<mm:ss.mmm>` / `<hh:mm:ss.mmm>` word timestamps when present.
LrcDocument parseVttDocument(String raw) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final blocks = normalized.split(RegExp(r'\n{2,}'));
  final lines = <LrcEditableLine>[];

  for (final block in blocks) {
    final trimmedBlock = block.trim();
    if (trimmedBlock.isEmpty) continue;
    if (trimmedBlock.startsWith('WEBVTT') ||
        trimmedBlock.startsWith('NOTE') ||
        trimmedBlock.startsWith('STYLE') ||
        trimmedBlock.startsWith('REGION')) {
      continue;
    }

    final rawLines = trimmedBlock
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (rawLines.isEmpty) continue;

    var timingIdx = -1;
    Match? timingMatch;
    for (var i = 0; i < rawLines.length; i++) {
      final m = _srtTimingLineRe.firstMatch(rawLines[i]);
      if (m != null) {
        timingIdx = i;
        timingMatch = m;
        break;
      }
    }
    if (timingMatch == null || timingIdx < 0) continue;

    final startMs = _parseCueTimeMatch(
      timingMatch.group(1),
      timingMatch.group(2)!,
      timingMatch.group(3)!,
      timingMatch.group(4)!,
    );
    final endMs = _parseCueTimeMatch(
      timingMatch.group(5),
      timingMatch.group(6)!,
      timingMatch.group(7)!,
      timingMatch.group(8)!,
    );

    final rawCueText = rawLines.sublist(timingIdx + 1).join(' ');
    if (_vttInlineTsRe.hasMatch(rawCueText)) {
      final words = _parseVttKaraokeWords(
        rawCueText,
        cueStartMs: startMs,
        cueEndMs: endMs,
      );
      final plainText = words.map((w) => w.text).join('').trim();
      if (plainText.isEmpty) continue;
      lines.add(
        LrcEditableLine(
          id: nextLrcEditableLineId(),
          timeMs: startMs,
          text: plainText,
          words: words,
        ),
      );
    } else {
      final cleaned = _cleanSubtitleMarkup(rawCueText);
      if (cleaned.isEmpty) continue;
      lines.add(
        LrcEditableLine(
          id: nextLrcEditableLineId(),
          timeMs: startMs,
          text: cleaned,
        ),
      );
    }
  }

  return LrcDocument(lines: lines);
}

List<LrcEditableWord> _parseVttKaraokeWords(
  String rawCue, {
  required int cueStartMs,
  required int cueEndMs,
}) {
  final matches = _vttInlineTsRe.allMatches(rawCue).toList();
  if (matches.isEmpty) return const [];

  final words = <LrcEditableWord>[];
  final leadRaw = rawCue.substring(0, matches.first.start);
  final leadClean = _cleanSubtitleMarkup(leadRaw);
  final firstInlineMs = _parseCueTimeMatch(
    matches.first.group(1),
    matches.first.group(2)!,
    matches.first.group(3)!,
    matches.first.group(4)!,
  );
  if (leadClean.isNotEmpty) {
    words.add(
      LrcEditableWord(
        text: '$leadClean ',
        startMs: cueStartMs,
        endMs: firstInlineMs,
      ),
    );
  }

  for (var i = 0; i < matches.length; i++) {
    final m = matches[i];
    final tsMs = _parseCueTimeMatch(
      m.group(1),
      m.group(2)!,
      m.group(3)!,
      m.group(4)!,
    );
    final nextStart = i + 1 < matches.length ? matches[i + 1].start : rawCue.length;
    final nextMs = i + 1 < matches.length
        ? _parseCueTimeMatch(
            matches[i + 1].group(1),
            matches[i + 1].group(2)!,
            matches[i + 1].group(3)!,
            matches[i + 1].group(4)!,
          )
        : cueEndMs;
    final seg = _cleanSubtitleMarkup(rawCue.substring(m.end, nextStart));
    if (seg.isEmpty) continue;
    words.add(
      LrcEditableWord(
        text: i + 1 < matches.length ? '$seg ' : seg,
        startMs: tsMs,
        endMs: nextMs >= tsMs ? nextMs : null,
      ),
    );
  }

  if (words.isNotEmpty && words.last.text.endsWith(' ')) {
    final last = words.removeLast();
    words.add(last.copyWith(text: last.text.trimRight()));
  }
  return words;
}

int _parseCueTimeMatch(
  String? hoursWithColon,
  String minsStr,
  String secsStr,
  String fracStr,
) {
  final hours = hoursWithColon == null
      ? 0
      : (int.tryParse(hoursWithColon.replaceAll(':', '')) ?? 0);
  final mins = int.tryParse(minsStr) ?? 0;
  final secs = int.tryParse(secsStr) ?? 0;
  final fracRaw = int.tryParse(fracStr) ?? 0;
  final ms = switch (fracStr.length) {
    1 => fracRaw * 100,
    2 => fracRaw * 10,
    _ => fracRaw,
  };
  return ((hours * 3600 + mins * 60 + secs) * 1000) + ms;
}

String _cleanSubtitleMarkup(String raw) {
  var s = raw
      .replaceAll(RegExp(r'\{\\[^}]*\}'), '')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  s = _decodeHtmlEntities(s);
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

// ---------------------------------------------------------------------------
// TTML / Apple Music Timed Text (`.ttml` / `.xml`)
// ---------------------------------------------------------------------------

final RegExp _xmlLangRe = RegExp(
  r'''xml:lang\s*=\s*["']([^"']+)["']''',
  caseSensitive: false,
);
final RegExp _ttmlPRe = RegExp(
  r'<p\b([^>]*)>([\s\S]*?)</p>',
  caseSensitive: false,
);
final RegExp _ttmlSpanRe = RegExp(
  r'<span\b([^>]*)>([\s\S]*?)</span>',
  caseSensitive: false,
);

/// Parses W3C / Apple Music TTML (`.ttml` / `.xml`) into an [LrcDocument],
/// preserving word-level `<span begin="..." end="...">` timestamps.
LrcDocument parseTtmlDocument(String raw) {
  final langMatch = _xmlLangRe.firstMatch(raw);
  final language = langMatch?.group(1)?.trim() ?? 'und';
  final lines = <LrcEditableLine>[];

  for (final pMatch in _ttmlPRe.allMatches(raw)) {
    final attrs = pMatch.group(1) ?? '';
    final inner = pMatch.group(2) ?? '';
    final pBegin = parseTtmlTimestamp(_xmlAttr(attrs, 'begin'));
    final pEnd = parseTtmlTimestamp(_xmlAttr(attrs, 'end'));

    // Strip translation / romanization spans so lyrics are not duplicated.
    final filteredInner = _stripExcludedTtmlSpans(inner);
    final words = _extractTtmlWords(filteredInner);

    if (words.isNotEmpty) {
      final lineText = words.map((w) => w.text).join('').trim();
      if (lineText.isEmpty) continue;
      final lineStart =
          pBegin ?? words.where((w) => w.startMs != null).firstOrNull?.startMs;
      lines.add(
        LrcEditableLine(
          id: nextLrcEditableLineId(),
          timeMs: lineStart,
          text: lineText,
          words: words,
        ),
      );
      continue;
    }

    final plain = _decodeHtmlEntities(
      filteredInner
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
          .replaceAll(RegExp(r'<[^>]+>'), ''),
    ).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (plain.isEmpty && pBegin == null && pEnd == null) continue;
    if (plain.isEmpty) continue;
    lines.add(
      LrcEditableLine(
        id: nextLrcEditableLineId(),
        timeMs: pBegin,
        text: plain,
      ),
    );
  }

  return LrcDocument(lines: lines, language: language);
}

String _stripExcludedTtmlSpans(String inner) {
  return inner.replaceAllMapped(_ttmlSpanRe, (m) {
    final attrs = m.group(1) ?? '';
    final role = (_xmlAttr(attrs, 'ttm:role') ?? _xmlAttr(attrs, 'role') ?? '')
        .toLowerCase();
    if (role == 'x-translation' || role == 'x-roman') {
      return '';
    }
    return m.group(0)!;
  });
}

List<LrcEditableWord> _extractTtmlWords(String inner) {
  // Unwrap wrapper spans that have no `begin` (such as `ttm:role="x-bg"`).
  final unwrapped = inner.replaceAllMapped(
    RegExp(r'<span\b([^>]*)>([\s\S]*?)</span>', caseSensitive: false),
    (m) {
      final attrs = m.group(1) ?? '';
      if (_xmlAttr(attrs, 'begin') == null && m.group(2)!.contains('<span')) {
        return m.group(2)!;
      }
      return m.group(0)!;
    },
  );

  final spanMatches = _ttmlSpanRe.allMatches(unwrapped).toList();
  if (spanMatches.isEmpty) return const [];

  final words = <LrcEditableWord>[];
  var hasAnyWordTiming = false;

  for (var i = 0; i < spanMatches.length; i++) {
    final m = spanMatches[i];
    final attrs = m.group(1) ?? '';
    final beginMs = parseTtmlTimestamp(_xmlAttr(attrs, 'begin'));
    final endMs = parseTtmlTimestamp(_xmlAttr(attrs, 'end'));
    if (beginMs != null) hasAnyWordTiming = true;

    final rawText = _decodeHtmlEntities(
      (m.group(2) ?? '').replaceAll(RegExp(r'<[^>]+>'), ''),
    );
    final trimmedText = rawText.trim();
    if (trimmedText.isEmpty) continue;

    // Detect whether whitespace separates this span from the next span.
    var trailingSpace = rawText.endsWith(' ');
    if (!trailingSpace && i + 1 < spanMatches.length) {
      final between = unwrapped.substring(m.end, spanMatches[i + 1].start);
      if (between.contains(' ') || between.contains('\n') || between.contains('\t')) {
        trailingSpace = true;
      }
    }

    words.add(
      LrcEditableWord(
        text: trailingSpace ? '$trimmedText ' : trimmedText,
        startMs: beginMs,
        endMs: endMs,
      ),
    );
  }

  if (!hasAnyWordTiming) return const [];
  if (words.isNotEmpty && words.last.text.endsWith(' ')) {
    final last = words.removeLast();
    words.add(last.copyWith(text: last.text.trimRight()));
  }
  return words;
}

String? _xmlAttr(String attrs, String name) {
  final re = RegExp(
    '(?:^|\\s)${RegExp.escape(name)}\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')',
    caseSensitive: false,
  );
  final m = re.firstMatch(attrs);
  if (m == null) return null;
  return m.group(1) ?? m.group(2);
}

/// Parses TTML time expressions (`HH:MM:SS.mmm`, `MM:SS.mmm`, `12.34s`, `1234ms`, `1.5m`).
int? parseTtmlTimestamp(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  if (s.isEmpty) return null;

  if (s.endsWith('ms')) {
    final v = double.tryParse(s.substring(0, s.length - 2));
    return v?.round().clamp(0, 1 << 30);
  }
  if (s.endsWith('s')) {
    final v = double.tryParse(s.substring(0, s.length - 1));
    return v == null ? null : (v * 1000).round().clamp(0, 1 << 30);
  }
  if (s.endsWith('m')) {
    final v = double.tryParse(s.substring(0, s.length - 1));
    return v == null ? null : (v * 60000).round().clamp(0, 1 << 30);
  }
  if (s.endsWith('h')) {
    final v = double.tryParse(s.substring(0, s.length - 1));
    return v == null ? null : (v * 3600000).round().clamp(0, 1 << 30);
  }

  final parts = s.split(':');
  if (parts.length == 2) {
    final mins = int.tryParse(parts[0]);
    final secs = double.tryParse(parts[1]);
    if (mins == null || secs == null) return null;
    return ((mins * 60 + secs) * 1000).round().clamp(0, 1 << 30);
  }
  if (parts.length == 3) {
    final hours = int.tryParse(parts[0]);
    final mins = int.tryParse(parts[1]);
    final secs = double.tryParse(parts[2]);
    if (hours == null || mins == null || secs == null) return null;
    return ((hours * 3600 + mins * 60 + secs) * 1000).round().clamp(0, 1 << 30);
  }
  if (parts.length == 4) {
    // HH:MM:SS:FF (default 30fps)
    final hours = int.tryParse(parts[0]);
    final mins = int.tryParse(parts[1]);
    final secs = int.tryParse(parts[2]);
    final frames = int.tryParse(parts[3]);
    if (hours == null || mins == null || secs == null || frames == null) {
      return null;
    }
    return ((hours * 3600 + mins * 60 + secs) * 1000 + (frames * 1000 / 30))
        .round()
        .clamp(0, 1 << 30);
  }
  final plainSecs = double.tryParse(s);
  if (plainSecs != null) {
    return (plainSecs * 1000).round().clamp(0, 1 << 30);
  }
  return null;
}

// ---------------------------------------------------------------------------
// SubStation Alpha (`.ass` / `.ssa`) — including `\k`/`\kf`/`\ko` karaoke
// ---------------------------------------------------------------------------

final RegExp _assKaraokeTagRe = RegExp(
  r'\{[^}]*\\(?:kf|ko|k|K)(\d+)[^}]*\}',
);
final RegExp _assTimeRe = RegExp(r'^(\d+):(\d{2}):(\d{2})[.:](\d{1,3})$');

/// Parses `.ass` / `.ssa` subtitle files into an [LrcDocument], converting
/// `\k`/`\kf`/`\ko`/`\K` karaoke timing tags into word-level timestamps.
LrcDocument parseAssDocument(String raw) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final metaTags = <LrcMetaTag>[];
  final lines = <LrcEditableLine>[];

  var section = '';
  var startCol = 1;
  var textCol = 9;
  var totalCols = 10;

  for (final rawLine in normalized.split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty || trimmed.startsWith(';')) continue;
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      section = trimmed.substring(1, trimmed.length - 1).trim().toLowerCase();
      continue;
    }

    if (section == 'script info') {
      if (trimmed.toLowerCase().startsWith('title:')) {
        final title = trimmed.substring(6).trim();
        if (title.isNotEmpty) {
          metaTags.add(LrcMetaTag(key: 'ti', value: title));
        }
      }
      continue;
    }

    if (section == 'events') {
      final lower = trimmed.toLowerCase();
      if (lower.startsWith('format:')) {
        final cols = trimmed
            .substring(7)
            .split(',')
            .map((c) => c.trim().toLowerCase())
            .toList();
        totalCols = cols.length;
        final sIdx = cols.indexOf('start');
        final tIdx = cols.indexOf('text');
        if (sIdx >= 0) startCol = sIdx;
        if (tIdx >= 0) textCol = tIdx;
        continue;
      }
      if (lower.startsWith('dialogue:')) {
        final payload = trimmed.substring(9).trimLeft();
        final fields = _splitAssFields(payload, totalCols);
        if (fields.length <= textCol || fields.length <= startCol) continue;
        final startMs = _parseAssTimestamp(fields[startCol].trim());
        final rawText = fields[textCol]
            .replaceAll(r'\N', ' ')
            .replaceAll(r'\n', ' ')
            .replaceAll(r'\h', ' ');

        if (startMs != null && _assKaraokeTagRe.hasMatch(rawText)) {
          final words = _parseAssKaraokeWords(rawText, lineStartMs: startMs);
          final plain = words.map((w) => w.text).join('').trim();
          if (plain.isEmpty) continue;
          lines.add(
            LrcEditableLine(
              id: nextLrcEditableLineId(),
              timeMs: startMs,
              text: plain,
              words: words,
            ),
          );
        } else {
          final plain = rawText
              .replaceAll(RegExp(r'\{[^}]*\}'), '')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (plain.isEmpty) continue;
          lines.add(
            LrcEditableLine(
              id: nextLrcEditableLineId(),
              timeMs: startMs,
              text: plain,
            ),
          );
        }
      }
    }
  }

  lines.sort((a, b) => (a.timeMs ?? 1 << 30).compareTo(b.timeMs ?? 1 << 30));
  return LrcDocument(metaTags: metaTags, lines: lines);
}

List<String> _splitAssFields(String payload, int expectedCols) {
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < payload.length && out.length < expectedCols - 1; i++) {
    if (payload[i] == ',') {
      out.add(payload.substring(start, i));
      start = i + 1;
    }
  }
  out.add(payload.substring(start));
  return out;
}

int? _parseAssTimestamp(String raw) {
  final m = _assTimeRe.firstMatch(raw.trim());
  if (m == null) return null;
  final hours = int.tryParse(m.group(1)!);
  final mins = int.tryParse(m.group(2)!);
  final secs = int.tryParse(m.group(3)!);
  final fracStr = m.group(4)!;
  final frac = int.tryParse(fracStr);
  if (hours == null || mins == null || secs == null || frac == null) {
    return null;
  }
  final ms = switch (fracStr.length) {
    1 => frac * 100,
    2 => frac * 10,
    _ => frac,
  };
  return ((hours * 3600 + mins * 60 + secs) * 1000) + ms;
}

List<LrcEditableWord> _parseAssKaraokeWords(
  String rawText, {
  required int lineStartMs,
}) {
  final matches = _assKaraokeTagRe.allMatches(rawText).toList();
  if (matches.isEmpty) return const [];

  final words = <LrcEditableWord>[];
  var cursorMs = lineStartMs;
  for (var i = 0; i < matches.length; i++) {
    final m = matches[i];
    final centis = int.tryParse(m.group(1)!) ?? 0;
    final durMs = centis * 10;
    final segEnd = i + 1 < matches.length ? matches[i + 1].start : rawText.length;
    final segRaw = rawText
        .substring(m.end, segEnd)
        .replaceAll(RegExp(r'\{[^}]*\}'), '');
    final wordStart = cursorMs;
    final wordEnd = cursorMs + durMs;
    cursorMs = wordEnd;

    if (segRaw.trim().isEmpty) continue;
    words.add(
      LrcEditableWord(
        text: segRaw,
        startMs: wordStart,
        endMs: durMs > 0 ? wordEnd : null,
      ),
    );
  }
  if (words.isNotEmpty && words.last.text.endsWith(' ')) {
    final last = words.removeLast();
    words.add(last.copyWith(text: last.text.trimRight()));
  }
  return words;
}

// ---------------------------------------------------------------------------
// HTML / XML entity decoding
// ---------------------------------------------------------------------------

String _decodeHtmlEntities(String input) {
  if (!input.contains('&')) return input;
  return input
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
        final cp = int.tryParse(m.group(1)!, radix: 16);
        return (cp != null && cp <= 0x10FFFF)
            ? String.fromCharCode(cp)
            : m.group(0)!;
      })
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
        final cp = int.tryParse(m.group(1)!);
        return (cp != null && cp <= 0x10FFFF)
            ? String.fromCharCode(cp)
            : m.group(0)!;
      });
}
