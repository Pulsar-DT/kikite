import 'dart:math' as math;

import 'package:flutter/foundation.dart';

int _nextEditableLineId = 1;

/// Allocates a monotonically increasing ID for stable widget keys in the editor.
int nextLrcEditableLineId() => _nextEditableLineId++;

@immutable
class LrcMetaTag {
  const LrcMetaTag({required this.key, required this.value});

  final String key;
  final String value;

  @override
  bool operator ==(Object other) =>
      other is LrcMetaTag && other.key == key && other.value == value;

  @override
  int get hashCode => Object.hash(key, value);

  @override
  String toString() => '[$key:$value]';
}

@immutable
class LrcEditableWord {
  const LrcEditableWord({
    required this.text,
    this.startMs,
    this.endMs,
  });

  final String text;
  final int? startMs;
  final int? endMs;

  LrcEditableWord copyWith({
    String? text,
    int? startMs,
    bool clearStart = false,
    int? endMs,
    bool clearEnd = false,
  }) => LrcEditableWord(
    text: text ?? this.text,
    startMs: clearStart ? null : (startMs ?? this.startMs),
    endMs: clearEnd ? null : (endMs ?? this.endMs),
  );

  @override
  bool operator ==(Object other) =>
      other is LrcEditableWord &&
      other.text == text &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(text, startMs, endMs);
}

@immutable
class LrcEditableLine {
  const LrcEditableLine({
    required this.id,
    this.timeMs,
    required this.text,
    this.words = const [],
  });

  final int id;
  final int? timeMs;
  final String text;
  final List<LrcEditableWord> words;

  bool get hasWordTimestamps => words.any((w) => w.startMs != null);

  LrcEditableLine copyWith({
    int? id,
    int? timeMs,
    bool clearTime = false,
    String? text,
    List<LrcEditableWord>? words,
  }) => LrcEditableLine(
    id: id ?? this.id,
    timeMs: clearTime ? null : (timeMs ?? this.timeMs),
    text: text ?? this.text,
    words: words ?? this.words,
  );
}

@immutable
class LrcDocument {
  const LrcDocument({
    this.metaTags = const [],
    this.lines = const [],
    this.language = 'und',
  });

  final List<LrcMetaTag> metaTags;
  final List<LrcEditableLine> lines;
  final String language;

  bool get hasLineTimestamps => lines.any((l) => l.timeMs != null);
  bool get hasWordTimestamps => lines.any((l) => l.hasWordTimestamps);

  LrcDocument copyWith({
    List<LrcMetaTag>? metaTags,
    List<LrcEditableLine>? lines,
    String? language,
  }) => LrcDocument(
    metaTags: metaTags ?? this.metaTags,
    lines: lines ?? this.lines,
    language: language ?? this.language,
  );

  /// Shifts all non-null line timestamps AND word timestamps by [deltaMs],
  /// clamped to `>= 0`. Strips any `[offset:...]` meta tag since the offset is
  /// now baked directly into the timestamps.
  LrcDocument shiftAllTimestamps(int deltaMs) {
    final cleanedMeta = metaTags
        .where((t) => t.key.trim().toLowerCase() != 'offset')
        .toList(growable: false);
    final shiftedLines = [
      for (final line in lines)
        line.copyWith(
          timeMs: line.timeMs == null
              ? null
              : math.max(0, line.timeMs! + deltaMs),
          words: line.words.isEmpty
              ? const []
              : [
                  for (final w in line.words)
                    w.copyWith(
                      startMs: w.startMs == null
                          ? null
                          : math.max(0, w.startMs! + deltaMs),
                      endMs: w.endMs == null
                          ? null
                          : math.max(0, w.endMs! + deltaMs),
                    ),
                ],
        ),
    ];
    return LrcDocument(
      metaTags: cleanedMeta,
      lines: shiftedLines,
      language: language,
    );
  }

  /// Ensures every non-empty line has tokenized [LrcEditableLine.words] for
  /// Word Sync editing while preserving any existing word timestamps.
  LrcDocument ensureWordsTokenized() {
    final nextLines = [
      for (final line in lines)
        if (line.words.isNotEmpty || line.text.trim().isEmpty)
          line
        else
          line.copyWith(words: tokenizeWordsForLine(line.text)),
    ];
    return copyWith(lines: nextLines);
  }

  /// Clears all line and word timestamps, keeping plain text and metadata.
  LrcDocument clearAllTimestamps() {
    return copyWith(
      lines: [
        for (final line in lines)
          line.copyWith(
            clearTime: true,
            words: [
              for (final w in line.words)
                w.copyWith(clearStart: true, clearEnd: true),
            ],
          ),
      ],
    );
  }
}

final RegExp _lrcTimestampRe = RegExp(
  r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
);
final RegExp _bareTimestampRe = RegExp(
  r'^\s*\[?(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]?\s*$',
);
final RegExp _metaTagRe = RegExp(r'^\[([a-zA-Z][a-zA-Z0-9_-]*):(.*)\]$');
final RegExp _wordMarkerRe = RegExp(
  r'<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>',
);

/// Formats [ms] as `mm:ss.xx` (without brackets). Clamps negative values to `0`.
String formatShortTimestamp(int ms) {
  final clamped = ms < 0 ? 0 : ms;
  final totalCentis = (clamped + 5) ~/ 10;
  final centis = totalCentis % 100;
  final totalSeconds = totalCentis ~/ 100;
  final seconds = totalSeconds % 60;
  final minutes = totalSeconds ~/ 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  final xx = centis.toString().padLeft(2, '0');
  return '$mm:$ss.$xx';
}

/// Formats [ms] as `[mm:ss.xx]`. Clamps negative values to `0`.
String formatLrcTimestamp(int ms) => '[${formatShortTimestamp(ms)}]';

/// Parses `[mm:ss.xx]`, `[mm:ss.xxx]`, `[mm:ss]`, or bare `mm:ss.xx` into ms.
int? parseLrcTimestamp(String s) {
  final m = _bareTimestampRe.firstMatch(s);
  if (m == null) return null;
  final minutes = int.tryParse(m.group(1)!);
  final seconds = int.tryParse(m.group(2)!);
  if (minutes == null || seconds == null || seconds >= 60) return null;
  final fracRaw = m.group(3);
  var fracMs = 0;
  if (fracRaw != null && fracRaw.isNotEmpty) {
    final parsed = int.tryParse(fracRaw);
    if (parsed == null) return null;
    if (fracRaw.length == 1) {
      fracMs = parsed * 100;
    } else if (fracRaw.length == 2) {
      fracMs = parsed * 10;
    } else {
      fracMs = parsed;
    }
  }
  return (minutes * 60 + seconds) * 1000 + fracMs;
}

/// Tokenizes a lyric line into word tokens for Word Sync mode.
/// Preserves a trailing space on non-final space-delimited tokens so rendered
/// word-synced lines don't concatenate words without spacing.
List<LrcEditableWord> tokenizeWordsForLine(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const [];
  final matches = RegExp(r'\S+\s*').allMatches(trimmed).toList();
  return [
    for (var i = 0; i < matches.length; i++)
      LrcEditableWord(
        text: i < matches.length - 1
            ? '${matches[i].group(0)!.trimRight()} '
            : matches[i].group(0)!.trimRight(),
      ),
  ];
}

/// Strips inline enhanced-LRC word markers like `<00:12.34>` from [text].
String stripInlineWordMarkers(String text) {
  if (!text.contains('<')) return text;
  return text.replaceAll(_wordMarkerRe, '');
}

/// Strips all `[mm:ss.xx]` timestamps, inline `<mm:ss.xx>` markers, and LRC
/// metadata tags from raw text to produce clean plain lyrics.
String stripTimestampsFromRaw(String raw) {
  final out = <String>[];
  for (final rawLine in raw.replaceAll('\r\n', '\n').split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) {
      out.add('');
      continue;
    }
    if (_metaTagRe.hasMatch(trimmed)) {
      continue;
    }
    final noTags = stripInlineWordMarkers(
      trimmed.replaceAll(_lrcTimestampRe, ''),
    ).trim();
    out.add(noTags);
  }
  // Trim leading/trailing empty lines.
  while (out.isNotEmpty && out.first.isEmpty) {
    out.removeAt(0);
  }
  while (out.isNotEmpty && out.last.isEmpty) {
    out.removeLast();
  }
  return out.join('\n');
}

/// Parses raw LRC (or plain text) into an editable [LrcDocument].
///
/// - Preserves metadata tags such as `[ar:...]`, `[ti:...]`, `[al:...]`, `[offset:...]`.
/// - Expands multi-timestamp lines (`[00:10.00][00:40.00]Chorus`) into separate lines.
/// - Strips inline `<mm:ss.xx>` word-sync markers cleanly from line text.
/// - Preserves unsynced lines with `timeMs: null`.
LrcDocument parseLrcDocument(String raw) {
  final metaTags = <LrcMetaTag>[];
  final lines = <LrcEditableLine>[];

  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  for (final rawLine in normalized.split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;

    // Check for leading timestamp(s).
    final matches = <Match>[];
    var cursor = 0;
    while (cursor < trimmed.length) {
      final sub = trimmed.substring(cursor);
      final m = _lrcTimestampRe.matchAsPrefix(sub);
      if (m == null) break;
      matches.add(m);
      cursor += m.end;
      while (cursor < trimmed.length && trimmed[cursor] == ' ') {
        cursor++;
      }
    }

    if (matches.isNotEmpty) {
      final body = stripInlineWordMarkers(trimmed.substring(cursor)).trim();
      for (final m in matches) {
        final ts = parseLrcTimestamp(m.group(0)!);
        lines.add(
          LrcEditableLine(
            id: nextLrcEditableLineId(),
            timeMs: ts,
            text: body,
          ),
        );
      }
      continue;
    }

    // Check for metadata tag like [ar:Artist] or [offset:+500].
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

    // Plain / unsynced lyric line.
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

/// Serializes [doc] back into standard `.lrc` format.
String serializeLrcDocument(LrcDocument doc) {
  final buf = <String>[];
  for (final tag in doc.metaTags) {
    buf.add('[${tag.key}:${tag.value}]');
  }
  for (final line in doc.lines) {
    if (line.timeMs != null) {
      final ts = formatLrcTimestamp(line.timeMs!);
      buf.add(line.text.isEmpty ? ts : '$ts ${line.text}');
    } else {
      buf.add(line.text);
    }
  }
  return buf.join('\n');
}

String _unquoteYamlString(String raw) {
  final s = raw.trim();
  if (s.length >= 2 && s.startsWith('"') && s.endsWith('"')) {
    final inner = s.substring(1, s.length - 1);
    return inner.replaceAllMapped(
      RegExp(r'\\(u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|x[0-9a-fA-F]{2}|.)'),
      (m) {
        final esc = m.group(1)!;
        if (esc.startsWith('u') && esc.length == 5) {
          final cp = int.tryParse(esc.substring(1), radix: 16);
          if (cp != null) return String.fromCharCode(cp);
        } else if (esc.startsWith('U') && esc.length == 9) {
          final cp = int.tryParse(esc.substring(1), radix: 16);
          if (cp != null && cp <= 0x10FFFF) return String.fromCharCode(cp);
        } else if (esc.startsWith('x') && esc.length == 3) {
          final cp = int.tryParse(esc.substring(1), radix: 16);
          if (cp != null) return String.fromCharCode(cp);
        }
        return switch (esc) {
          '"' => '"',
          'n' => '\n',
          't' => '\t',
          'r' => '\r',
          r'\' => r'\',
          final other => '\\$other',
        };
      },
    );
  }
  if (s.length >= 2 && s.startsWith("'") && s.endsWith("'")) {
    return s.substring(1, s.length - 1).replaceAll("''", "'");
  }
  return s;
}

String _quoteYamlString(String raw) {
  final escaped = raw
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', '')
      .replaceAll('\t', r'\t');
  return '"$escaped"';
}

/// Parses an Onzoku `.lyricsfile.yaml` payload into an [LrcDocument] with
/// per-line `words` timestamps. If [fallbackDoc] is provided, its metadata tags
/// are preserved.
LrcDocument parseLyricsfileYaml(String yaml, {LrcDocument? fallbackDoc}) {
  final normalized = yaml.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final rawLines = normalized.split('\n');

  var language = fallbackDoc?.language ?? 'und';
  final parsedLines = <LrcEditableLine>[];

  String section = '';
  bool inWords = false;

  String? curLineText;
  int? curLineStartMs;
  List<LrcEditableWord> curWords = [];
  bool hasCurLine = false;

  String? curWordText;
  int? curWordStartMs;
  int? curWordEndMs;
  bool hasCurWord = false;

  void flushWord() {
    if (!hasCurWord) return;
    curWords.add(
      LrcEditableWord(
        text: curWordText ?? '',
        startMs: curWordStartMs,
        endMs: curWordEndMs,
      ),
    );
    curWordText = null;
    curWordStartMs = null;
    curWordEndMs = null;
    hasCurWord = false;
  }

  void flushLine() {
    flushWord();
    if (!hasCurLine) return;
    final wordsList = List<LrcEditableWord>.unmodifiable(curWords);
    final effectiveText = (curLineText != null && curLineText!.isNotEmpty)
        ? curLineText!
        : (wordsList.any((w) => w.text.endsWith(' '))
              ? wordsList.map((w) => w.text).join('')
              : wordsList.map((w) => w.text).join(' '));
    final effectiveStart =
        curLineStartMs ??
        wordsList.where((w) => w.startMs != null).firstOrNull?.startMs;
    parsedLines.add(
      LrcEditableLine(
        id: nextLrcEditableLineId(),
        timeMs: effectiveStart,
        text: effectiveText,
        words: wordsList,
      ),
    );
    curLineText = null;
    curLineStartMs = null;
    curWords = [];
    hasCurLine = false;
    inWords = false;
  }

  (String, String)? splitKeyVal(String content) {
    final idx = content.indexOf(':');
    if (idx <= 0) return null;
    final k = content.substring(0, idx).trim();
    final v = content.substring(idx + 1).trim();
    return (k, v);
  }

  int? parseNullableInt(String v) {
    if (v.isEmpty || v == 'null' || v == '~') return null;
    return int.tryParse(v);
  }

  for (final raw in rawLines) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final indent = raw.length - raw.trimLeft().length;

    if (indent == 0) {
      flushLine();
      if (trimmed.startsWith('metadata:')) {
        section = 'metadata';
      } else if (trimmed.startsWith('lines:')) {
        section = 'lines';
      } else {
        section = '';
      }
      continue;
    }

    if (section == 'metadata') {
      final kv = splitKeyVal(trimmed);
      if (kv != null && kv.$1 == 'language' && kv.$2.isNotEmpty) {
        language = _unquoteYamlString(kv.$2);
      }
      continue;
    }

    if (section != 'lines') continue;

    // Inside `lines:`
    if (trimmed.startsWith('- ')) {
      final afterDash = trimmed.substring(2).trim();
      // Distinguish line item (indent <= 4 and not inside words at deeper indent)
      // vs word item (inWords and indent >= 6, or indent > 2 when inWords).
      final isWordItem = inWords && indent >= 4;
      if (isWordItem) {
        flushWord();
        hasCurWord = true;
        final kv = splitKeyVal(afterDash);
        if (kv != null) {
          switch (kv.$1) {
            case 'text':
              curWordText = _unquoteYamlString(kv.$2);
            case 'start_ms':
              curWordStartMs = parseNullableInt(kv.$2);
            case 'end_ms':
              curWordEndMs = parseNullableInt(kv.$2);
          }
        }
      } else {
        flushLine();
        hasCurLine = true;
        inWords = false;
        final kv = splitKeyVal(afterDash);
        if (kv != null) {
          switch (kv.$1) {
            case 'text':
              curLineText = _unquoteYamlString(kv.$2);
            case 'start_ms':
              curLineStartMs = parseNullableInt(kv.$2);
            case 'words':
              inWords = true;
          }
        }
      }
      continue;
    }

    // Continuation property of current word or current line
    final kv = splitKeyVal(trimmed);
    if (kv == null) continue;
    if (inWords && hasCurWord && indent >= 6) {
      switch (kv.$1) {
        case 'text':
          curWordText = _unquoteYamlString(kv.$2);
        case 'start_ms':
          curWordStartMs = parseNullableInt(kv.$2);
        case 'end_ms':
          curWordEndMs = parseNullableInt(kv.$2);
      }
    } else if (hasCurLine) {
      switch (kv.$1) {
        case 'text':
          curLineText = _unquoteYamlString(kv.$2);
        case 'start_ms':
          curLineStartMs = parseNullableInt(kv.$2);
        case 'words':
          inWords = true;
      }
    }
  }
  flushLine();

  if (parsedLines.isEmpty && fallbackDoc != null) {
    return fallbackDoc;
  }

  return LrcDocument(
    metaTags: fallbackDoc?.metaTags ?? const [],
    lines: parsedLines,
    language: language,
  );
}

/// Merges word-synced lines from [yamlDoc] onto [lrcDoc] without discarding
/// unstamped or extra lines present in [lrcDoc].
///
/// Matching is performed in two passes:
/// 1. Exact trimmed-text + timestamp match (within 10 ms to tolerate LRC
///    centisecond rounding).
/// 2. Ordered trimmed-text alignment for any remaining unmatched lines.
LrcDocument mergeWordSyncIntoLrcDocument(
  LrcDocument lrcDoc,
  LrcDocument yamlDoc,
) {
  final effectiveLanguage =
      yamlDoc.language.trim().isNotEmpty && yamlDoc.language != 'und'
      ? yamlDoc.language
      : lrcDoc.language;
  if (lrcDoc.lines.isEmpty) {
    return yamlDoc.copyWith(
      metaTags: lrcDoc.metaTags.isNotEmpty ? lrcDoc.metaTags : yamlDoc.metaTags,
      language: effectiveLanguage,
    );
  }
  if (yamlDoc.lines.isEmpty) {
    return lrcDoc.copyWith(language: effectiveLanguage);
  }

  final yamlLines = yamlDoc.lines;
  final usedYaml = List<bool>.filled(yamlLines.length, false);
  final matchedYamlIdx = List<int?>.filled(lrcDoc.lines.length, null);

  // Pass 1: Match by timestamp (within 10ms) + trimmed text.
  for (var i = 0; i < lrcDoc.lines.length; i++) {
    final lrcLine = lrcDoc.lines[i];
    if (lrcLine.timeMs == null) continue;
    final lrcText = lrcLine.text.trim();
    for (var j = 0; j < yamlLines.length; j++) {
      if (usedYaml[j]) continue;
      final yl = yamlLines[j];
      if (yl.timeMs == null) continue;
      if ((lrcLine.timeMs! - yl.timeMs!).abs() <= 10 &&
          yl.text.trim() == lrcText) {
        usedYaml[j] = true;
        matchedYamlIdx[i] = j;
        break;
      }
    }
  }

  // Pass 2: Ordered text alignment for any remaining unmatched lines.
  var yamlCursor = 0;
  for (var i = 0; i < lrcDoc.lines.length; i++) {
    if (matchedYamlIdx[i] != null) {
      if (matchedYamlIdx[i]! >= yamlCursor) {
        yamlCursor = matchedYamlIdx[i]! + 1;
      }
      continue;
    }
    final lrcText = lrcDoc.lines[i].text.trim();
    if (lrcText.isEmpty) continue;
    for (var j = yamlCursor; j < yamlLines.length; j++) {
      if (usedYaml[j]) continue;
      if (yamlLines[j].text.trim() == lrcText) {
        usedYaml[j] = true;
        matchedYamlIdx[i] = j;
        yamlCursor = j + 1;
        break;
      }
    }
  }

  final mergedLines = <LrcEditableLine>[
    for (var i = 0; i < lrcDoc.lines.length; i++)
      if (matchedYamlIdx[i] != null)
        lrcDoc.lines[i].copyWith(
          timeMs: yamlLines[matchedYamlIdx[i]!].timeMs ?? lrcDoc.lines[i].timeMs,
          words: yamlLines[matchedYamlIdx[i]!].words.isNotEmpty
              ? yamlLines[matchedYamlIdx[i]!].words
              : lrcDoc.lines[i].words,
        )
      else
        lrcDoc.lines[i],
  ];

  return LrcDocument(
    metaTags: lrcDoc.metaTags.isNotEmpty ? lrcDoc.metaTags : yamlDoc.metaTags,
    lines: mergedLines,
    language: effectiveLanguage,
  );
}

/// Serializes [doc] into Onzoku `.lyricsfile.yaml` format for word-synced lyrics.
String serializeLyricsfileYaml(LrcDocument doc) {
  final buf = StringBuffer();
  final lang = doc.language.trim().isEmpty ? 'und' : doc.language.trim();
  buf.writeln('metadata:');
  buf.writeln('  language: $lang');
  buf.writeln('lines:');
  for (final line in doc.lines) {
    final effectiveStart =
        line.timeMs ??
        line.words.where((w) => w.startMs != null).firstOrNull?.startMs;
    if (effectiveStart == null) continue;
    buf.writeln('  - text: ${_quoteYamlString(line.text)}');
    buf.writeln('    start_ms: $effectiveStart');
    if (line.hasWordTimestamps) {
      buf.writeln('    words:');
      var lastWordStart = effectiveStart;
      for (final w in line.words) {
        final wordStart = w.startMs ?? lastWordStart;
        lastWordStart = wordStart;
        buf.writeln('      - text: ${_quoteYamlString(w.text)}');
        buf.writeln('        start_ms: $wordStart');
        if (w.endMs != null) {
          buf.writeln('        end_ms: ${w.endMs}');
        }
      }
    }
  }
  return buf.toString();
}
