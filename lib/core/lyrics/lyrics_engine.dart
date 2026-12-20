import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';

/// Locked constants from the frozen lyrics reference.
const int kLyricsLeadMs = 70;
const double kLyricsFillSpeed = 1.6;
const int kLyricsSweetMs = 1000;
const int kLyricsLingerMs = 1200;
const int kLyricsScrollMs = 160;
const int kLyricsScrollResumeMs = 2500;
const int kLyricsCueMinSpanMs = 50;
const int kLyricsCueTailMs = 1500;
const int kLyricsLineTailMs = 2000;
const int kLyricsGlowFadeMs = 500;
const int kLyricsSweetHoldMs = 800;
const int kLyricsBgLingerMs = 400;

/// Maximum timestamp delta (in milliseconds) for grouping consecutive
/// co-timed synced lines into a bilingual primary + secondary line cluster.
const int kLyricsBilingualGroupThresholdMs = 50;

enum LyricsMode { word, line, unsynced, none }

enum LinePhase { future, active, past }

@immutable
class PreparedCue {
  const PreparedCue({
    required this.start,
    required this.end,
    required this.value,
    this.leadingGap = '',
    this.trailingGap = '',
  });

  final int start;
  final int end;
  final String value;
  final String leadingGap;
  final String trailingGap;
}

@immutable
class PreparedColumn {
  const PreparedColumn({
    required this.agentId,
    required this.role,
    required this.name,
    required this.value,
    required this.start,
    required this.cues,
    required this.synthetic,
    this.showAgentLabel = false,
    String? plainText,
  }) : plainText = plainText ?? value;

  final String? agentId;
  final String role;
  final String name;
  final String value;
  final String plainText;
  final int? start;
  final List<PreparedCue> cues;
  final bool synthetic;
  final bool showAgentLabel;

  bool get hasCues => cues.isNotEmpty;
}

@immutable
class PreparedLine {
  const PreparedLine({
    required this.index,
    required this.start,
    required this.end,
    required this.windowEnd,
    required this.value,
    required this.type,
    required this.columns,
    required this.isBg,
    required this.side,
    required this.pastState,
    required this.futureState,
    this.secondaryLines = const [],
  });

  final int index;
  final int? start;
  final int? end;
  final int windowEnd;
  final String value;
  final String type;
  final List<PreparedColumn> columns;
  final bool isBg;

  /// Zone side: 0 = left (`main` or shared grid), 1 = center (`v1000`), 2 = right (`v2+`/`v2000+`).
  final int side;

  /// Co-timed secondary lines (e.g. translation or romanization) grouped under
  /// this primary line when timestamps are within [kLyricsBilingualGroupThresholdMs].
  final List<String> secondaryLines;

  /// Precomputed immutable states for inactive lines so high-refresh tickers
  /// (120–480+ Hz) do zero heap allocations for past/future lines.
  final LineTickState pastState;
  final LineTickState futureState;

  bool get hasSecondaryLines => secondaryLines.isNotEmpty;

  bool get isGrid =>
      columns.where((c) => c.hasCues && c.role != 'bg').length > 1;
}

@immutable
class PreparedLyrics {
  const PreparedLyrics({
    required this.lines,
    required this.hasCues,
    required this.synced,
    required this.agents,
    required this.mode,
    required this.instrumental,
  });

  final List<PreparedLine> lines;
  final bool hasCues;
  final bool synced;
  final List<LyricAgent> agents;
  final LyricsMode mode;
  final bool instrumental;

  /// Whether at least one line carries grouped bilingual/translation lines.
  bool get hasBilingualLines => lines.any((l) => l.hasSecondaryLines);
}

@immutable
class CueTickState {
  const CueTickState({
    required this.isDone,
    required this.isCurrent,
    required this.fillFraction,
    required this.glowOpacity,
  });

  final bool isDone;
  final bool isCurrent;
  final double fillFraction;
  final double glowOpacity;
}

@immutable
class LineTickState {
  const LineTickState({
    required this.phase,
    required this.columnIdle,
    required this.cueStates,
  });

  final LinePhase phase;
  final List<bool> columnIdle;
  final List<List<CueTickState>> cueStates;
}

@immutable
class LyricsTickSnapshot {
  const LyricsTickSnapshot({
    required this.lyricsTimeMs,
    required this.focusIndex,
    required this.lines,
  });

  final int lyricsTimeMs;
  final int focusIndex;
  final List<LineTickState> lines;
}

@immutable
class LyricsConformanceReport {
  const LyricsConformanceReport({required this.ok, required this.notes});

  final bool ok;
  final List<String> notes;
}

StructuredLyrics? selectPreferredLyrics(
  List<StructuredLyrics> entries, {
  String? preferredLang,
  String? preferredKind,
  String? preferredSource,
}) {
  if (entries.isEmpty) return null;
  if (preferredLang != null && preferredLang.isNotEmpty) {
    for (final e in entries) {
      if (e.lang == preferredLang &&
          (preferredKind == null || e.kind == preferredKind) &&
          (preferredSource == null ||
              preferredSource.isEmpty ||
              e.source == preferredSource)) {
        return e;
      }
    }
  }
  for (final e in entries) {
    if (e.kind == 'main') return e;
  }
  for (final e in entries) {
    if (e.hasCues) return e;
  }
  for (final e in entries) {
    if (e.synced) return e;
  }
  return entries.first;
}

final _lrcTimestampRe = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
final _lrcOffsetTagRe = RegExp(
  r'^\s*\[offset\s*:\s*([+-]?\d+)\s*\]\s*$',
  caseSensitive: false,
);
final _lrcMetaTagRe = RegExp(r'^\s*\[[a-zA-Z]{2,12}\s*:[^\]]*\]\s*$');

/// Parses raw LRC text (including multi-timestamp lines and bilingual co-timed
/// original + translation/romaji lines) into a [StructuredLyrics] payload ready
/// for [prepareLyrics].
StructuredLyrics parseSyncedLrcToStructuredLyrics(
  String raw, {
  String lang = 'und',
  String source = 'lrc',
  String displayArtist = '',
  String displayTitle = '',
}) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final rawLines = normalized.split('\n');
  var offsetMs = 0;
  final timedEntries = <(int ms, int order, String text)>[];
  final plainLines = <LyricLine>[];
  var order = 0;

  for (final rawLine in rawLines) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;

    final offsetMatch = _lrcOffsetTagRe.firstMatch(trimmed);
    if (offsetMatch != null) {
      offsetMs = int.tryParse(offsetMatch.group(1)!) ?? offsetMs;
      continue;
    }

    final matches = _lrcTimestampRe.allMatches(rawLine).toList();
    if (matches.isEmpty) {
      if (_lrcMetaTagRe.hasMatch(trimmed)) continue;
      plainLines.add(LyricLine(value: trimmed));
      continue;
    }

    final text = rawLine.replaceAll(_lrcTimestampRe, '').trim();
    for (final m in matches) {
      final min = int.tryParse(m.group(1)!) ?? 0;
      final sec = int.tryParse(m.group(2)!) ?? 0;
      final fracRaw = m.group(3) ?? '';
      final ms = switch (fracRaw.length) {
        0 => 0,
        1 => (int.tryParse(fracRaw) ?? 0) * 100,
        2 => (int.tryParse(fracRaw) ?? 0) * 10,
        _ => int.tryParse(fracRaw.substring(0, 3)) ?? 0,
      };
      final startMs = min * 60000 + sec * 1000 + ms;
      timedEntries.add((startMs, order++, text));
    }
  }

  if (timedEntries.isNotEmpty) {
    timedEntries.sort((a, b) {
      final cmp = a.$1.compareTo(b.$1);
      return cmp != 0 ? cmp : a.$2.compareTo(b.$2);
    });
    return StructuredLyrics(
      lang: lang,
      synced: true,
      offset: offsetMs,
      source: source,
      displayArtist: displayArtist,
      displayTitle: displayTitle,
      lines: [
        for (final entry in timedEntries)
          LyricLine(start: entry.$1, value: entry.$3),
      ],
    );
  }

  return StructuredLyrics(
    lang: lang,
    synced: false,
    offset: offsetMs,
    source: source,
    displayArtist: displayArtist,
    displayTitle: displayTitle,
    lines: plainLines,
  );
}

/// Pure preparation step matching `prepareLyrics` + `computeWindows` in `onzoku/tools/lyrics-test.html`.
PreparedLyrics prepareLyrics(StructuredLyrics entry) {
  final agentsById = <String, LyricAgent>{};
  String? mainId;
  for (final a in entry.agents) {
    agentsById[a.id] = a;
    if (a.role == 'main') mainId = a.id;
  }

  final byIndex = <int, List<LyricCueLine>>{};
  for (final cl in entry.cueLines) {
    byIndex.putIfAbsent(cl.index, () => []).add(cl);
  }
  for (final cls in byIndex.values) {
    cls.sort((a, b) {
      final am = mainId != null && a.agentId == mainId;
      final bm = mainId != null && b.agentId == mainId;
      if (am == bm) return 0;
      return am ? -1 : 1;
    });
  }

  final draftLines = <_DraftLine>[];
  for (var i = 0; i < entry.lines.length; i++) {
    final ln = entry.lines[i];
    final cls = byIndex[i] ?? const <LyricCueLine>[];
    final cols = <_DraftCol>[];
    for (final cl in cls) {
      final ag = cl.agentId != null ? agentsById[cl.agentId] : null;
      final rawCues = cl.cues.isNotEmpty
          ? _extractPreparedCuesFromCueLine(cl)
          : null;
      cols.add(
        _DraftCol(
          agentId: cl.agentId,
          role: cl.role.isNotEmpty ? cl.role : (ag?.role ?? ''),
          name: ag?.name ?? '',
          value: cl.value.isNotEmpty ? cl.value : ln.value,
          start: cl.start,
          cues: rawCues,
        ),
      );
    }
    if (cols.isEmpty) {
      cols.add(
        _DraftCol(
          agentId: null,
          role: '',
          name: '',
          value: ln.value,
          start: null,
          cues: null,
        ),
      );
    }
    var start = ln.start;
    if (start == null) {
      for (final c in cols) {
        if (c.start != null) {
          start = c.start;
          break;
        }
      }
    }
    draftLines.add(
      _DraftLine(
        index: i,
        start: start,
        end: ln.end,
        value: ln.value,
        type: ln.type,
        cols: cols,
        isBg: cols.length == 1 && cols.first.role == 'bg',
      ),
    );
  }

  // Group consecutive co-timed lines (<= kLyricsBilingualGroupThresholdMs) into
  // primary + secondary lines for bilingual/translation/romaji synced lyrics
  // instead of flickering between them or truncating the primary line window.
  final groupedDraftLines = <_DraftLine>[];
  for (final curr in draftLines) {
    if (groupedDraftLines.isNotEmpty &&
        _canMergeAsBilingualSecondary(groupedDraftLines.last, curr)) {
      final prev = groupedDraftLines.last;
      final secondaryText = _draftLinePrimaryText(curr);
      if (secondaryText.isNotEmpty) {
        prev.secondaryLines.add(secondaryText);
        if (curr.end != null && (prev.end == null || curr.end! > prev.end!)) {
          prev.end = curr.end;
        }
        continue;
      }
    }
    groupedDraftLines.add(curr);
  }
  draftLines
    ..clear()
    ..addAll(groupedDraftLines);

  for (var i = 0; i < draftLines.length; i++) {
    final ln = draftLines[i];
    if (ln.start == null) continue;
    int? nextStart;
    for (var j = i + 1; j < draftLines.length; j++) {
      if (draftLines[j].start != null) {
        nextStart = draftLines[j].start;
        break;
      }
    }
    int? maxEnd;
    for (final col in ln.cols) {
      final existing = col.cues;
      if (existing != null && existing.isNotEmpty) {
        final last = existing.last;
        final colEnd =
            (last.end != null && last.end! > last.start)
                ? last.end!
                : last.start + kLyricsCueTailMs;
        final filled = <PreparedCue>[];
        for (var j = 0; j < existing.length; j++) {
          final c = existing[j];
          final end =
              (c.end == null || c.end! <= c.start)
                  ? (j + 1 < existing.length ? existing[j + 1].start : colEnd)
                  : c.end!;
          filled.add(
            PreparedCue(
              start: c.start,
              end: end,
              value: c.value,
              leadingGap: c.leadingGap,
              trailingGap: c.trailingGap,
            ),
          );
        }
        col.resolvedCues = filled;
        final ce = filled.last.end;
        if (maxEnd == null || ce > maxEnd) maxEnd = ce;
      } else {
        final cs = col.start ?? ln.start!;
        final text = col.value.trim();
        if (text.isNotEmpty) {
          final colEnd = nextStart ?? (cs + kLyricsLineTailMs);
          col.resolvedCues = [PreparedCue(start: cs, end: colEnd, value: text)];
          col.synthetic = true;
          if (maxEnd == null || colEnd > maxEnd) maxEnd = colEnd;
        } else {
          col.resolvedCues = const [];
        }
      }
    }
    if (maxEnd != null && (ln.end == null || maxEnd > ln.end!)) {
      ln.end = maxEnd;
    }
  }

  final known = <String, bool>{
    for (final e in agentsById.entries) e.key: e.value.role == 'main',
  };
  for (final ln in draftLines) {
    for (final c in ln.cols) {
      if (c.resolvedCues.isNotEmpty &&
          c.agentId != null &&
          !known.containsKey(c.agentId)) {
        known[c.agentId!] = false;
      }
    }
  }
  final zoneOf = <String, int>{
    for (final e in known.entries)
      e.key: e.value ? 0 : (_agentNumber(e.key) == 1000 ? 1 : 2),
  };

  var prevSide = 0;
  for (final ln in draftLines) {
    final withCue = ln.cols.where((c) => c.resolvedCues.isNotEmpty).toList();
    var side = prevSide;
    if (withCue.length == 1 && withCue.first.agentId != null) {
      side = zoneOf[withCue.first.agentId!] ?? 2;
    } else if (withCue.length > 1) {
      side = 0;
    }
    ln.side = side;
    prevSide = side;
  }

  final windows = List<int>.filled(draftLines.length, 0);
  for (var i = 0; i < draftLines.length; i++) {
    final ln = draftLines[i];
    if (ln.start == null) continue;
    final end = ln.end ?? ln.start!;
    if (ln.isBg) {
      windows[i] = end + kLyricsBgLingerMs;
      continue;
    }
    int? nextStart;
    for (var j = i + 1; j < draftLines.length; j++) {
      if (draftLines[j].start != null && !draftLines[j].isBg) {
        nextStart = draftLines[j].start;
        break;
      }
    }
    final lingered = end + kLyricsLingerMs;
    final clamped =
        nextStart == null ? lingered : math.min(lingered, nextStart);
    windows[i] = math.max(end, clamped);
  }

  final seenLabeledAgents = <String>{};
  final preparedLines = <PreparedLine>[];
  for (var i = 0; i < draftLines.length; i++) {
    final ln = draftLines[i];
    final isGrid = ln.cols.where((c) => c.resolvedCues.isNotEmpty && c.role != 'bg').length > 1;
    final builtCols = <PreparedColumn>[];
    for (final c in ln.cols) {
      var showLabel = false;
      final aid = c.agentId;
      if (aid != null &&
          c.name.isNotEmpty &&
          !seenLabeledAgents.contains(aid) &&
          (isGrid || ln.side != 0)) {
        seenLabeledAgents.add(aid);
        showLabel = true;
      }
      final String plainText;
      if (c.resolvedCues.isNotEmpty) {
        final buf = StringBuffer();
        for (final cue in c.resolvedCues) {
          buf
            ..write(cue.leadingGap)
            ..write(cue.value)
            ..write(cue.trailingGap);
        }
        final joined = buf.toString();
        plainText = joined.trim().isNotEmpty ? joined : c.value.trim();
      } else {
        plainText = c.value.trim();
      }
      builtCols.add(
        PreparedColumn(
          agentId: c.agentId,
          role: c.role,
          name: c.name,
          value: c.value,
          plainText: plainText,
          start: c.start,
          cues: List<PreparedCue>.unmodifiable(c.resolvedCues),
          synthetic: c.synthetic,
          showAgentLabel: showLabel,
        ),
      );
    }
    final immutableCols = List<PreparedColumn>.unmodifiable(builtCols);
    final staticIdle = List<bool>.unmodifiable(
      List<bool>.filled(immutableCols.length, false),
    );
    final futureState = LineTickState(
      phase: LinePhase.future,
      columnIdle: staticIdle,
      cueStates: List<List<CueTickState>>.unmodifiable([
        for (final col in immutableCols)
          List<CueTickState>.unmodifiable(
            List<CueTickState>.filled(
              col.cues.length,
              const CueTickState(
                isDone: false,
                isCurrent: false,
                fillFraction: 0,
                glowOpacity: 0,
              ),
            ),
          ),
      ]),
    );
    final pastState = LineTickState(
      phase: LinePhase.past,
      columnIdle: staticIdle,
      cueStates: List<List<CueTickState>>.unmodifiable([
        for (final col in immutableCols)
          List<CueTickState>.unmodifiable(
            List<CueTickState>.filled(
              col.cues.length,
              const CueTickState(
                isDone: true,
                isCurrent: false,
                fillFraction: 1,
                glowOpacity: 0,
              ),
            ),
          ),
      ]),
    );
    preparedLines.add(
      PreparedLine(
        index: ln.index,
        start: ln.start,
        end: ln.end,
        windowEnd: windows[i],
        value: ln.value,
        type: ln.type,
        columns: immutableCols,
        isBg: ln.isBg,
        side: ln.side,
        secondaryLines: List<String>.unmodifiable(ln.secondaryLines),
        pastState: pastState,
        futureState: futureState,
      ),
    );
  }

  final hasCues = byIndex.isNotEmpty;
  final anyTimedLine = preparedLines.any((l) => l.start != null);
  final synced = entry.synced || anyTimedLine;
  final LyricsMode mode;
  if (preparedLines.isEmpty) {
    mode = LyricsMode.none;
  } else if (hasCues) {
    mode = LyricsMode.word;
  } else if (synced) {
    mode = LyricsMode.line;
  } else {
    mode = LyricsMode.unsynced;
  }

  return PreparedLyrics(
    lines: List<PreparedLine>.unmodifiable(preparedLines),
    hasCues: hasCues,
    synced: synced,
    agents: List<LyricAgent>.unmodifiable(agentsById.values),
    mode: mode,
    instrumental: entry.instrumental,
  );
}

LyricsTickSnapshot evaluateLyricsTick(
  PreparedLyrics prep,
  StructuredLyrics entry,
  num audioMs, {
  int manualOffsetMs = 0,
}) {
  final t = audioMs.toDouble() + entry.offset + manualOffsetMs + kLyricsLeadMs;
  var focus = -1;
  final lineStates = <LineTickState>[];

  for (var i = 0; i < prep.lines.length; i++) {
    final ln = prep.lines[i];
    final start = ln.start;
    if (start == null) {
      lineStates.add(ln.futureState);
      continue;
    }

    if (start <= t) focus = i;
    if (t < start) {
      lineStates.add(ln.futureState);
      continue;
    }
    if (t > ln.windowEnd) {
      // Settle: mark all words done cleanly with zero glow/sweep freeze.
      lineStates.add(ln.pastState);
      continue;
    }

    const phase = LinePhase.active;

    final multi = ln.isGrid;
    final hot = List<bool>.filled(ln.columns.length, false);
    final perColCues = <List<CueTickState>>[];

    for (var colIdx = 0; colIdx < ln.columns.length; colIdx++) {
      final col = ln.columns[colIdx];
      final states = <CueTickState>[];
      for (final cue in col.cues) {
        final rawSpan = cue.end - cue.start;
        final span = rawSpan.clamp(kLyricsCueMinSpanMs, kLyricsSweetMs);
        final done = t >= cue.end;
        final now = !done && t >= cue.start;
        if (now) hot[colIdx] = true;

        var f = 0.0;
        var glow = 0.0;
        if (done) {
          f = 1.0;
        } else if (now) {
          f = col.synthetic
              ? 1.0
              : ((t - cue.start) * kLyricsFillSpeed / span).clamp(0.0, 1.0);
          final holdDoneAt =
              cue.start +
              (col.synthetic ? kLyricsSweetHoldMs : span / kLyricsFillSpeed);
          if (t < holdDoneAt) {
            glow = col.synthetic ? 1.0 : f;
          } else {
            glow =
                (1.0 - (t - holdDoneAt) / kLyricsGlowFadeMs).clamp(0.0, 1.0);
          }
        }
        states.add(
          CueTickState(
            isDone: done,
            isCurrent: now,
            fillFraction: f,
            glowOpacity: glow,
          ),
        );
      }
      perColCues.add(states);
    }

    final anyHot = hot.any((h) => h);
    final columnIdle = [
      for (var colIdx = 0; colIdx < ln.columns.length; colIdx++)
        multi && anyHot && !hot[colIdx],
    ];
    lineStates.add(
      LineTickState(phase: phase, columnIdle: columnIdle, cueStates: perColCues),
    );
  }

  return LyricsTickSnapshot(
    lyricsTimeMs: t.round(),
    focusIndex: focus,
    lines: lineStates,
  );
}

LyricsConformanceReport checkLyricsConformance(
  StructuredLyrics entry,
  PreparedLyrics prep,
) {
  final notes = <String>[];
  var ok = true;

  if (entry.agents.isNotEmpty) {
    final ids = <String>{};
    var dup = 0;
    var mains = 0;
    for (final a in entry.agents) {
      if (!ids.add(a.id)) dup++;
      if (a.role == 'main') mains++;
    }
    if (dup == 0) {
      notes.add('agent ids unique');
    } else {
      ok = false;
      notes.add('DUPLICATE agent ids ($dup)');
    }
    if (mains == 1) {
      notes.add('exactly 1 main');
    } else {
      ok = false;
      notes.add('MAIN COUNT $mains');
    }

    var badRef = 0;
    for (final cl in entry.cueLines) {
      if (cl.agentId != null && !ids.contains(cl.agentId)) badRef++;
    }
    if (badRef == 0) {
      notes.add('agentIds resolve');
    } else {
      ok = false;
      notes.add('UNRESOLVED agentId ($badRef)');
    }

    LyricAgent? main;
    for (final a in entry.agents) {
      if (a.role == 'main') {
        main = a;
        break;
      }
    }
    if (main != null) {
      final firstByIdx = <int, String?>{};
      final mainByIdx = <int>{};
      for (final cl in entry.cueLines) {
        if (cl.agentId == main.id) mainByIdx.add(cl.index);
        firstByIdx.putIfAbsent(cl.index, () => cl.agentId);
      }
      var notFirst = 0;
      for (final idx in mainByIdx) {
        if (firstByIdx[idx] != main.id) notFirst++;
      }
      if (notFirst == 0) {
        notes.add('main first');
      } else {
        ok = false;
        notes.add('MAIN NOT FIRST ($notFirst)');
      }
    }
  }

  if (prep.hasCues) {
    var badBytes = 0;
    var totalCues = 0;
    var partial = 0;
    for (final cl in entry.cueLines) {
      if (cl.cues.isEmpty) continue;
      final bytes = utf8.encode(cl.value);
      var withEnd = 0;
      for (final c in cl.cues) {
        totalCues++;
        if (c.end != null) withEnd++;
        if (c.byteStart < 0 ||
            c.byteEnd >= bytes.length ||
            c.byteEnd < c.byteStart) {
          badBytes++;
          continue;
        }
        final slice = utf8.decode(
          bytes.sublist(c.byteStart, c.byteEnd + 1),
          allowMalformed: true,
        );
        if (slice != c.value) badBytes++;
      }
      if (withEnd > 0 && withEnd < cl.cues.length) partial++;
    }
    if (badBytes == 0) {
      notes.add('byte offsets OK ($totalCues cues)');
    } else {
      ok = false;
      notes.add('BYTE OFFSETS BAD: $badBytes/$totalCues');
    }
    if (partial == 0) {
      notes.add('cue ends all-or-none');
    } else {
      ok = false;
      notes.add('PARTIAL cue ends in $partial line(s)');
    }
  }

  return LyricsConformanceReport(ok: ok, notes: notes);
}

List<_DraftCue> _extractPreparedCuesFromCueLine(LyricCueLine cl) {
  final bytes = utf8.encode(cl.value);
  final out = <_DraftCue>[];
  var cursor = 0;
  var usedValidBytes = false;
  for (var i = 0; i < cl.cues.length; i++) {
    final c = cl.cues[i];
    final validBytes =
        cl.value.isNotEmpty &&
        c.byteStart >= cursor &&
        c.byteEnd >= c.byteStart &&
        c.byteEnd < bytes.length;
    var leading = '';
    var text = c.value;
    var trailing = '';

    if (validBytes) {
      usedValidBytes = true;
      if (c.byteStart > cursor) {
        leading = utf8.decode(
          bytes.sublist(cursor, c.byteStart),
          allowMalformed: true,
        );
      }
      cursor = c.byteEnd + 1;
      final trimmedRight = text.replaceFirst(RegExp(r'\s+$'), '');
      if (trimmedRight.length < text.length) {
        trailing = text.substring(trimmedRight.length);
        text = trimmedRight;
      }
    } else {
      final trimmedLeft = text.replaceFirst(RegExp(r'^\s+'), '');
      if (trimmedLeft.length < text.length) {
        leading = text.substring(0, text.length - trimmedLeft.length);
        text = trimmedLeft;
      } else if (i > 0 && out.last.trailingGap.isEmpty) {
        leading = ' ';
      }
      final trimmedRight = text.replaceFirst(RegExp(r'\s+$'), '');
      if (trimmedRight.length < text.length) {
        trailing = text.substring(trimmedRight.length);
        text = trimmedRight;
      }
    }
    out.add(
      _DraftCue(
        start: c.start,
        end: c.end,
        value: text,
        leadingGap: leading,
        trailingGap: trailing,
      ),
    );
  }
  if (usedValidBytes &&
      bytes.isNotEmpty &&
      cursor < bytes.length &&
      out.isNotEmpty) {
    final tail = utf8.decode(bytes.sublist(cursor), allowMalformed: true);
    final last = out.removeLast();
    out.add(
      _DraftCue(
        start: last.start,
        end: last.end,
        value: last.value,
        leadingGap: last.leadingGap,
        trailingGap: last.trailingGap + tail,
      ),
    );
  }
  return out;
}

int _agentNumber(String id) {
  final m = RegExp(r'^v?(\d+)$').firstMatch(id);
  if (m == null) return 0;
  return int.tryParse(m.group(1)!) ?? 0;
}

class _DraftCue {
  const _DraftCue({
    required this.start,
    this.end,
    required this.value,
    this.leadingGap = '',
    this.trailingGap = '',
  });

  final int start;
  final int? end;
  final String value;
  final String leadingGap;
  final String trailingGap;
}

class _DraftCol {
  _DraftCol({
    required this.agentId,
    required this.role,
    required this.name,
    required this.value,
    required this.start,
    required this.cues,
  });

  final String? agentId;
  final String role;
  final String name;
  final String value;
  final int? start;
  final List<_DraftCue>? cues;
  List<PreparedCue> resolvedCues = const [];
  bool synthetic = false;
}

String _draftLinePrimaryText(_DraftLine line) {
  final raw = line.value.trim();
  if (raw.isNotEmpty) return raw;
  for (final col in line.cols) {
    final t = col.value.trim();
    if (t.isNotEmpty) return t;
  }
  return '';
}

bool _canMergeAsBilingualSecondary(_DraftLine prev, _DraftLine curr) {
  if (prev.start == null || curr.start == null) return false;
  if ((curr.start! - prev.start!).abs() > kLyricsBilingualGroupThresholdMs) {
    return false;
  }
  if (prev.isBg || curr.isBg) return false;
  if (curr.type.isNotEmpty) return false;
  if (_draftLinePrimaryText(prev).isEmpty ||
      _draftLinePrimaryText(curr).isEmpty) {
    return false;
  }
  // Keep multi-cue karaoke lines separate so word-level sync is never lost.
  if (curr.cols.any((c) => c.cues != null && c.cues!.length > 1)) {
    return false;
  }
  // Preserve multi-agent duets when distinct vocal agents sing together.
  final prevAgents = <String>{
    for (final c in prev.cols)
      if (c.agentId != null && c.agentId!.isNotEmpty) c.agentId!,
  };
  final currAgents = <String>{
    for (final c in curr.cols)
      if (c.agentId != null && c.agentId!.isNotEmpty) c.agentId!,
  };
  if (prevAgents.isNotEmpty &&
      currAgents.isNotEmpty &&
      !setEquals(prevAgents, currAgents)) {
    return false;
  }
  return true;
}

class _DraftLine {
  _DraftLine({
    required this.index,
    required this.start,
    required this.end,
    required this.value,
    required this.type,
    required this.cols,
    required this.isBg,
  });

  final int index;
  final int? start;
  int? end;
  final String value;
  final String type;
  final List<_DraftCol> cols;
  final bool isBg;
  final List<String> secondaryLines = <String>[];
  int side = 0;
}
