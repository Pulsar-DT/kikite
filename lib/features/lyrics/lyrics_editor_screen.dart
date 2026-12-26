import 'dart:async';
import 'dart:convert';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/local_library/local_library_index.dart';
import '../../core/local_library/local_lyrics.dart';
import '../../core/sessions/shared_session_controller.dart';
import '../../core/theme/tokens.dart';
import '../sessions/sessions_sheet.dart';
import 'lrc_editor_model.dart';
import 'lyrics_export.dart';
import 'lyrics_file_importer.dart';

enum LyricsEditorMode {
  raw(LucideIcons.fileText),
  lineSync(LucideIcons.alignLeft),
  wordSync(LucideIcons.sparkles);

  const LyricsEditorMode(this.icon);
  final IconData icon;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    LyricsEditorMode.raw => l10n.plrLyricsEditorModeRaw,
    LyricsEditorMode.lineSync => l10n.plrLyricsEditorModeLineSync,
    LyricsEditorMode.wordSync => l10n.plrLyricsEditorModeWordSync,
  };
}

/// Full LRCLIB-style Synced Lyrics Editor supporting Plain/Raw, Line Sync,
/// and Word Sync (`.lyricsfile.yaml`) with live audio transport & global offset.
class LyricsEditorScreen extends ConsumerStatefulWidget {
  const LyricsEditorScreen({super.key, required this.trackId});

  final String trackId;

  @override
  ConsumerState<LyricsEditorScreen> createState() => _LyricsEditorScreenState();
}

class _LyricsEditorScreenState extends ConsumerState<LyricsEditorScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _rawCtrl = TextEditingController();
  final TextEditingController _customOffsetCtrl = TextEditingController();
  final TextEditingController _inlineLineCtrl = TextEditingController();
  final FocusNode _editorFocus = FocusNode(debugLabel: 'lyricsEditorFocus');
  final FocusNode _inlineLineFocus = FocusNode(debugLabel: 'inlineLineFocus');
  final Object _inlineEditTapGroup = Object();
  final ScrollController _listScrollCtrl = ScrollController();

  late final Ticker _clockTicker;
  final Stopwatch _clockSw = Stopwatch()..start();
  int _lastSyncUs = 0;
  Duration _lastSyncPos = Duration.zero;
  int _liveClockMs = 0;

  OnzokuRawLyrics? _rawLyrics;
  Track? _trackMeta;
  bool _isLocalMode = false;
  String? _localAudioPath;
  String? _localSidecarPath;
  LrcDocument _doc = const LrcDocument();
  String _initialLrc = '';
  String _initialLyricsfile = '';
  LyricsEditorMode _mode = LyricsEditorMode.lineSync;

  int _activeLineIndex = 0;
  int _activeWordIndex = 0;
  int? _editingLineId;
  int _loadEpoch = 0;
  int _editRevision = 0;

  bool _loading = true;
  bool _importing = false;
  bool _saving = false;
  bool _refetching = false;
  bool _loadingTrack = false;
  bool _publishingExternal = false;
  bool _isDraggingFile = false;
  bool _dirty = false;
  double? _draggingSliderMs;
  String Function(AppLocalizations)? _errorBuilder;

  static const int _maxImportFileBytes = 5 * 1024 * 1024;

  final Map<int, GlobalKey> _rowKeys = {};

  @override
  void initState() {
    super.initState();
    _clockTicker = createTicker(_onClockTick);
    _rawCtrl.addListener(_onRawTextChanged);
    unawaited(_loadRawLyrics());
  }

  @override
  void didUpdateWidget(covariant LyricsEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackId != widget.trackId) {
      _loadEpoch++;
      if (_clockTicker.isActive) _clockTicker.stop();
      _liveClockMs = 0;
      _trackMeta = null;
      _rawLyrics = null;
      _doc = const LrcDocument();
      _localAudioPath = null;
      _localSidecarPath = null;
      _initialLrc = '';
      _initialLyricsfile = '';
      _editingLineId = null;
      _activeLineIndex = 0;
      _activeWordIndex = 0;
      _editRevision = 0;
      _dirty = false;
      _importing = false;
      _saving = false;
      _refetching = false;
      _loadingTrack = false;
      _isDraggingFile = false;
      _draggingSliderMs = null;
      _errorBuilder = null;
      _rowKeys.clear();
      unawaited(_loadRawLyrics());
    }
  }

  @override
  void dispose() {
    _clockTicker.dispose();
    _rawCtrl.removeListener(_onRawTextChanged);
    _rawCtrl.dispose();
    _customOffsetCtrl.dispose();
    _inlineLineCtrl.dispose();
    _editorFocus.dispose();
    _inlineLineFocus.dispose();
    _listScrollCtrl.dispose();
    super.dispose();
  }

  void _onRawTextChanged() {
    if (_mode == LyricsEditorMode.raw && !_loading) {
      _editRevision++;
      if (!_dirty) {
        setState(() => _dirty = true);
      }
    }
  }

  void _onClockTick(Duration _) {
    if (!mounted) return;
    final pb = ref.read(playbackProvider);
    if (pb.currentTrack?.id != widget.trackId || !pb.playing) {
      if (_clockTicker.isActive) _clockTicker.stop();
      return;
    }
    final nextMs = _currentPlaybackMs();
    if ((nextMs - _liveClockMs).abs() >= 15) {
      setState(() => _liveClockMs = nextMs);
    }
  }

  void _syncClockTicker(bool isThisTrack, bool playing, Duration position) {
    if (isThisTrack && playing) {
      if (!_clockTicker.isActive) {
        _lastSyncUs = _clockSw.elapsedMicroseconds;
        _lastSyncPos = position;
        _clockTicker.start();
      }
    } else {
      if (_clockTicker.isActive) _clockTicker.stop();
      _liveClockMs = isThisTrack ? position.inMilliseconds : 0;
    }
  }

  int _currentPlaybackMs() {
    final pb = ref.read(playbackProvider);
    if (pb.currentTrack?.id != widget.trackId) return 0;
    final sessionState = ref.read(sharedSessionProvider);
    if (sessionState.isRemoteControlling && sessionState.session != null) {
      final liveMs = sessionState.livePosition().inMilliseconds;
      final durMs = pb.duration.inMilliseconds;
      if (durMs > 0) return liveMs.clamp(0, durMs);
      return liveMs < 0 ? 0 : liveMs;
    }
    if (!pb.playing) return pb.position.inMilliseconds;
    final deltaMs = (_clockSw.elapsedMicroseconds - _lastSyncUs) / 1000.0;
    final clampedDelta = deltaMs.clamp(0.0, 400.0);
    return (_lastSyncPos.inMilliseconds + clampedDelta * pb.playbackSpeed)
        .round();
  }

  void _seedTrackMetaFromPlayback() {
    final pb = ref.read(playbackProvider);
    if (pb.currentTrack?.id == widget.trackId) {
      _trackMeta = pb.currentTrack;
      return;
    }
    for (final item in pb.queue.items) {
      if (item.track.id == widget.trackId) {
        _trackMeta = item.track;
        return;
      }
    }
  }

  Future<void> _fetchTrackMetaInBackground(int loadEpoch, String trackId) async {
    if (_trackMeta != null) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      final song = await client.getSong(trackId);
      if (!mounted || loadEpoch != _loadEpoch) return;
      _trackMeta = song;
    } catch (_) {
      // Best-effort metadata for export tags.
    }
  }

  Future<void> _loadRawLyrics() async {
    final loadEpoch = ++_loadEpoch;
    final trackId = widget.trackId;
    _seedTrackMetaFromPlayback();
    final srv = ref.read(activeServerProvider);
    final isLocal = srv?.isLocal == true;
    final client = ref.read(subsonicClientProvider);
    if (!isLocal && client == null) {
      setState(() {
        _loading = false;
        _importing = false;
        _saving = false;
        _refetching = false;
        _loadingTrack = false;
        _errorBuilder = (l10n) => l10n.plrNoActiveServerConnected;
      });
      return;
    }
    setState(() {
      _loading = true;
      _importing = false;
      _saving = false;
      _refetching = false;
      _loadingTrack = false;
      _isDraggingFile = false;
      _draggingSliderMs = null;
      _errorBuilder = null;
      _isLocalMode = isLocal;
      _localAudioPath = null;
      _localSidecarPath = null;
    });

    if (isLocal) {
      if (kIsWeb) {
        setState(() {
          _loading = false;
          _errorBuilder = (l10n) => l10n.plrLocalLyricsWebUnsupported;
        });
        return;
      }
      try {
        final db = ref.read(appDatabaseProvider);
        var localTrack = await db.getLocalTrack(trackId);
        if (!mounted || loadEpoch != _loadEpoch) return;
        localTrack ??=
            ref.read(localLibraryIndexProvider).tracksById[trackId];
        if (localTrack == null) {
          setState(() {
            _loading = false;
            _errorBuilder = (l10n) => l10n.plrLocalTrackNotFound;
          });
          return;
        }
        final trackMeta = localTrackToTrack(localTrack);
        _trackMeta ??= trackMeta;
        final localRaw = await readLocalRawLyricsForEditor(
          localTrack.filePath,
          embeddedLyrics: localTrack.embeddedLyrics,
        );
        if (!mounted || loadEpoch != _loadEpoch) return;
        _localAudioPath = localTrack.filePath;
        _localSidecarPath = localRaw.sidecarPath.isNotEmpty
            ? localRaw.sidecarPath
            : null;
        final raw = OnzokuRawLyrics(
          trackId: trackId,
          title: trackMeta.title,
          artist: trackMeta.artist,
          source: localRaw.source,
          path: localRaw.sidecarPath.isNotEmpty
              ? localRaw.sidecarPath
              : localTrack.filePath,
          lrc: localRaw.lrc,
          lyricsfile: localRaw.lyricsfileYaml,
          hasWordSync: localRaw.hasWordSync,
          writable: localRaw.writable,
        );
        _applyLoadedPayload(raw, chooseInitialMode: true);
      } catch (e) {
        if (!mounted || loadEpoch != _loadEpoch) return;
        setState(() {
          _loading = false;
          _errorBuilder = (l10n) => l10n.plrCouldNotLoadLocalLyrics('$e');
        });
      }
      return;
    }

    unawaited(_fetchTrackMetaInBackground(loadEpoch, trackId));
    try {
      final raw = await client!.getOnzokuRawLyrics(trackId);
      if (!mounted || loadEpoch != _loadEpoch) return;
      _applyLoadedPayload(raw, chooseInitialMode: true);
    } catch (e) {
      if (!mounted || loadEpoch != _loadEpoch) return;
      setState(() {
        _loading = false;
        _errorBuilder = (l10n) => l10n.plrCouldNotLoadRawLyrics('$e');
      });
    }
  }

  void _applyLoadedPayload(
    OnzokuRawLyrics raw, {
    bool chooseInitialMode = false,
  }) {
    final lrcDoc = parseLrcDocument(raw.lrc);
    final LrcDocument effectiveDoc;
    if (raw.lyricsfile.trim().isNotEmpty) {
      final yamlDoc = parseLyricsfileYaml(raw.lyricsfile, fallbackDoc: lrcDoc);
      effectiveDoc = lrcDoc.lines.isNotEmpty
          ? mergeWordSyncIntoLrcDocument(lrcDoc, yamlDoc)
          : yamlDoc;
    } else {
      effectiveDoc = lrcDoc;
    }
    final nextMode = chooseInitialMode
        ? (raw.hasWordSync || effectiveDoc.hasWordTimestamps
              ? LyricsEditorMode.wordSync
              : LyricsEditorMode.lineSync)
        : _mode;

    _rawLyrics = raw;
    _initialLrc = raw.lrc;
    _initialLyricsfile = raw.lyricsfile;
    _doc = nextMode == LyricsEditorMode.wordSync
        ? effectiveDoc.ensureWordsTokenized()
        : effectiveDoc;
    _rawCtrl.text = raw.lrc.isNotEmpty
        ? raw.lrc
        : serializeLrcDocument(_doc);
    _activeLineIndex = 0;
    _activeWordIndex = 0;
    _editingLineId = null;
    setState(() {
      _mode = nextMode;
      _loading = false;
      _dirty = false;
      _errorBuilder = null;
    });
  }

  LrcDocument _parseRawPreservingWords(String rawText) {
    final parsed = parseLrcDocument(rawText);
    // Preserve word timestamps on lines whose text hasn't changed.
    final mergedLines = <LrcEditableLine>[];
    for (var i = 0; i < parsed.lines.length; i++) {
      final pl = parsed.lines[i];
      if (i < _doc.lines.length &&
          _doc.lines[i].text == pl.text &&
          _doc.lines[i].words.isNotEmpty) {
        mergedLines.add(pl.copyWith(words: _doc.lines[i].words));
      } else {
        mergedLines.add(pl);
      }
    }
    return parsed.copyWith(lines: mergedLines, language: _doc.language);
  }

  void _switchMode(LyricsEditorMode next) {
    if (next == _mode) return;
    _commitInlineEdit();
    if (_mode == LyricsEditorMode.raw) {
      // Parse edited raw text back into structured document.
      _doc = _parseRawPreservingWords(_rawCtrl.text);
    } else if (next == LyricsEditorMode.raw) {
      _rawCtrl.text = serializeLrcDocument(_doc);
    }

    if (next == LyricsEditorMode.wordSync) {
      _doc = _doc.ensureWordsTokenized();
      _clampSelection();
    } else if (next == LyricsEditorMode.lineSync) {
      _clampSelection();
    }

    setState(() {
      _mode = next;
    });
    if (next != LyricsEditorMode.raw) {
      _editorFocus.requestFocus();
    }
  }

  void _clampSelection() {
    if (_doc.lines.isEmpty) {
      _activeLineIndex = 0;
      _activeWordIndex = 0;
      return;
    }
    _activeLineIndex = _activeLineIndex.clamp(0, _doc.lines.length - 1);
    final words = _doc.lines[_activeLineIndex].words;
    if (words.isEmpty) {
      _activeWordIndex = 0;
    } else {
      _activeWordIndex = _activeWordIndex.clamp(0, words.length - 1);
    }
  }

  void _applyGlobalShift(int deltaMs) {
    if (deltaMs == 0) return;
    _commitInlineEdit();
    var target = _mode == LyricsEditorMode.raw
        ? _parseRawPreservingWords(_rawCtrl.text)
        : _doc;
    target = target.shiftAllTimestamps(deltaMs);
    setState(() {
      _doc = target;
      _editRevision++;
      _dirty = true;
      if (_mode == LyricsEditorMode.raw) {
        _rawCtrl.text = serializeLrcDocument(target);
      }
    });
    _showSnack(
      context.l10n.plrShiftedAllTimestamps(
        '${deltaMs >= 0 ? '+' : ''}$deltaMs',
      ),
    );
  }

  void _applyCustomShift() {
    final raw = _customOffsetCtrl.text.trim();
    if (raw.isEmpty) return;
    final parsed = int.tryParse(raw.replaceAll('ms', '').trim());
    if (parsed == null) {
      _showSnack(context.l10n.plrEnterValidOffsetMs);
      return;
    }
    _applyGlobalShift(parsed);
  }

  void _stripTimestamps() {
    final source = _mode == LyricsEditorMode.raw
        ? _rawCtrl.text
        : serializeLrcDocument(_doc);
    final stripped = stripTimestampsFromRaw(source);
    final parsed = parseLrcDocument(stripped);
    final nextDoc = _mode == LyricsEditorMode.wordSync
        ? parsed.ensureWordsTokenized()
        : parsed;
    setState(() {
      _doc = nextDoc;
      _rawCtrl.text = stripped;
      _editRevision++;
      _dirty = true;
      _clampSelection();
    });
    _showSnack(context.l10n.plrTimestampsStripped);
  }

  void _stampActiveLineAndAdvance() {
    if (_doc.lines.isEmpty) return;
    _commitInlineEdit();
    _clampSelection();
    final nowMs = _currentPlaybackMs();
    final idx = _activeLineIndex;
    final lines = [..._doc.lines];
    lines[idx] = lines[idx].copyWith(timeMs: nowMs);
    final nextIdx = (idx + 1 < lines.length) ? idx + 1 : idx;
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _activeLineIndex = nextIdx;
      _editRevision++;
      _dirty = true;
    });
    _scrollRowIntoView(nextIdx);
  }

  void _stampActiveWordAndAdvance() {
    if (_doc.lines.isEmpty) return;
    _clampSelection();
    final nowMs = _currentPlaybackMs();
    var lineIdx = _activeLineIndex;
    var wordIdx = _activeWordIndex;
    final lines = [..._doc.lines];

    // If current line has no words, tokenize or skip to next line with words.
    if (lines[lineIdx].words.isEmpty && lines[lineIdx].text.trim().isNotEmpty) {
      lines[lineIdx] = lines[lineIdx].copyWith(
        words: tokenizeWordsForLine(lines[lineIdx].text),
      );
    }
    final curWords = [...lines[lineIdx].words];
    if (curWords.isEmpty) {
      if (lineIdx + 1 < lines.length) {
        setState(() {
          _activeLineIndex = lineIdx + 1;
          _activeWordIndex = 0;
        });
        _scrollRowIntoView(_activeLineIndex);
      }
      return;
    }

    wordIdx = wordIdx.clamp(0, curWords.length - 1);
    final prevEnd = curWords[wordIdx].endMs;
    curWords[wordIdx] = curWords[wordIdx].copyWith(
      startMs: nowMs,
      clearEnd: prevEnd != null && prevEnd < nowMs,
    );
    final updatedLineTime =
        (wordIdx == 0 || lines[lineIdx].timeMs == null)
            ? nowMs
            : lines[lineIdx].timeMs;
    lines[lineIdx] = lines[lineIdx].copyWith(
      timeMs: updatedLineTime,
      words: curWords,
    );

    // Advance to next word, or seamlessly to the next non-empty line's first word.
    var nextLine = lineIdx;
    var nextWord = wordIdx + 1;
    if (nextWord >= curWords.length) {
      var candidate = lineIdx + 1;
      while (candidate < lines.length &&
          lines[candidate].words.isEmpty &&
          lines[candidate].text.trim().isEmpty) {
        candidate++;
      }
      if (candidate < lines.length) {
        nextLine = candidate;
        nextWord = 0;
      } else {
        nextWord = curWords.length - 1;
      }
    }

    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _activeLineIndex = nextLine;
      _activeWordIndex = nextWord;
      _editRevision++;
      _dirty = true;
    });
    if (nextLine != lineIdx) {
      _scrollRowIntoView(nextLine);
    }
  }

  void _nudgeLine(int index, int deltaMs) {
    if (index < 0 || index >= _doc.lines.length) return;
    final line = _doc.lines[index];
    if (line.timeMs == null) return;
    final nextTime = (line.timeMs! + deltaMs).clamp(0, 1 << 30);
    final lines = [..._doc.lines];
    lines[index] = line.copyWith(timeMs: nextTime);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _editRevision++;
      _dirty = true;
    });
  }

  void _nudgeActiveWord(int deltaMs) {
    if (_doc.lines.isEmpty) return;
    _clampSelection();
    final line = _doc.lines[_activeLineIndex];
    if (_activeWordIndex < 0 || _activeWordIndex >= line.words.length) return;
    final word = line.words[_activeWordIndex];
    if (word.startMs == null) return;
    final nextStart = (word.startMs! + deltaMs).clamp(0, 1 << 30);
    final words = [...line.words];
    words[_activeWordIndex] = word.copyWith(
      startMs: nextStart,
      endMs: word.endMs == null
          ? null
          : (word.endMs! + deltaMs).clamp(0, 1 << 30),
    );
    final lines = [..._doc.lines];
    lines[_activeLineIndex] = line.copyWith(
      timeMs: _activeWordIndex == 0 ? nextStart : line.timeMs,
      words: words,
    );
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _editRevision++;
      _dirty = true;
    });
  }

  void _clearActiveWordTimestamp() {
    if (_doc.lines.isEmpty) return;
    _clampSelection();
    final line = _doc.lines[_activeLineIndex];
    if (_activeWordIndex < 0 || _activeWordIndex >= line.words.length) return;
    final words = [...line.words];
    words[_activeWordIndex] = words[_activeWordIndex].copyWith(
      clearStart: true,
      clearEnd: true,
    );
    final lines = [..._doc.lines];
    lines[_activeLineIndex] = line.copyWith(words: words);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _editRevision++;
      _dirty = true;
    });
  }

  void _clearLineTimestamp(int index) {
    if (index < 0 || index >= _doc.lines.length) return;
    final lines = [..._doc.lines];
    lines[index] = lines[index].copyWith(clearTime: true);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _editRevision++;
      _dirty = true;
    });
  }

  void _insertLineBelow(int index) {
    _commitInlineEdit();
    final lines = [..._doc.lines];
    final newLine = LrcEditableLine(id: nextLrcEditableLineId(), text: '');
    final insertAt = (index + 1).clamp(0, lines.length);
    lines.insert(insertAt, newLine);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _activeLineIndex = insertAt;
      _editingLineId = newLine.id;
      _inlineLineCtrl.text = '';
      _editRevision++;
      _dirty = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inlineLineFocus.requestFocus();
    });
  }

  void _deleteLine(int index) {
    if (index < 0 || index >= _doc.lines.length) return;
    _commitInlineEdit();
    final lines = [..._doc.lines]..removeAt(index);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _clampSelection();
      _editRevision++;
      _dirty = true;
    });
  }

  void _startInlineEdit(int index) {
    _commitInlineEdit();
    final line = _doc.lines[index];
    setState(() {
      _activeLineIndex = index;
      _editingLineId = line.id;
      _inlineLineCtrl.text = line.text;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inlineLineFocus.requestFocus();
    });
  }

  static List<LrcEditableWord> _mergeWordTimestamps(
    List<LrcEditableWord> oldWords,
    List<LrcEditableWord> newWords,
  ) {
    if (oldWords.isEmpty || newWords.isEmpty) return newWords;
    final m = oldWords.length;
    final n = newWords.length;
    // Longest common subsequence on word text so unchanged words keep their
    // existing startMs/endMs even across typo fixes, insertions, or deletions.
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (var i = m - 1; i >= 0; i--) {
      for (var j = n - 1; j >= 0; j--) {
        if (oldWords[i].text.trim() == newWords[j].text.trim()) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1]
              ? dp[i + 1][j]
              : dp[i][j + 1];
        }
      }
    }
    final merged = List<LrcEditableWord>.of(newWords);
    var i = 0;
    var j = 0;
    while (i < m && j < n) {
      if (oldWords[i].text.trim() == newWords[j].text.trim()) {
        merged[j] = newWords[j].copyWith(
          startMs: oldWords[i].startMs,
          endMs: oldWords[i].endMs,
        );
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    return merged;
  }

  void _commitInlineEdit() {
    final editId = _editingLineId;
    if (editId == null) return;
    final idx = _doc.lines.indexWhere((l) => l.id == editId);
    if (idx >= 0) {
      final newText = _inlineLineCtrl.text;
      final oldLine = _doc.lines[idx];
      if (newText != oldLine.text) {
        final lines = [..._doc.lines];
        final nextWords = oldLine.words.isNotEmpty
            ? _mergeWordTimestamps(oldLine.words, tokenizeWordsForLine(newText))
            : const <LrcEditableWord>[];
        lines[idx] = oldLine.copyWith(
          text: newText,
          words: nextWords,
        );
        _doc = _doc.copyWith(lines: lines);
        _editRevision++;
        _dirty = true;
      }
    }
    _editingLineId = null;
  }

  Future<void> _editTimestampDialog(int index) async {
    if (index < 0 || index >= _doc.lines.length) return;
    final epoch = _loadEpoch;
    final line = _doc.lines[index];
    final lineId = line.id;
    final res = await showDialog<String>(
      context: context,
      builder: (_) => _EditTimestampDialog(
        initialValue:
            line.timeMs != null ? formatShortTimestamp(line.timeMs!) : '',
      ),
    );
    if (res == null || !mounted || epoch != _loadEpoch) return;
    final resolvedIndex = _doc.lines.indexWhere((l) => l.id == lineId);
    if (resolvedIndex < 0) return;
    final trimmed = res.trim();
    if (trimmed.isEmpty) {
      _clearLineTimestamp(resolvedIndex);
      return;
    }
    final ms = parseLrcTimestamp(trimmed);
    if (ms == null) {
      _showSnack(context.l10n.plrInvalidTimestampFormat);
      return;
    }
    final lines = [..._doc.lines];
    lines[resolvedIndex] = lines[resolvedIndex].copyWith(timeMs: ms);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
      _editRevision++;
      _dirty = true;
    });
  }

  void _scrollRowIntoView(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _rowKeys[index]?.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.35,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _seekToMs(int ms, {bool startPlaying = false}) async {
    final epoch = _loadEpoch;
    final sessionState = ref.read(sharedSessionProvider);
    if (!sessionState.canControlPlayback) {
      _showSnack(context.l10n.plrPlaybackControlsListenOnly);
      return;
    }
    final pb = ref.read(playbackProvider);
    if (pb.currentTrack?.id != widget.trackId) {
      final started = await _playThisTrack();
      if (!started || !mounted || epoch != _loadEpoch) return;
    }
    final ctrl = ref.read(playbackControllerProvider);
    final clamped = ms < 0 ? 0 : ms;
    await ctrl.seek(Duration(milliseconds: clamped));
    if (!mounted || epoch != _loadEpoch) return;
    _lastSyncUs = _clockSw.elapsedMicroseconds;
    _lastSyncPos = Duration(milliseconds: clamped);
    setState(() => _liveClockMs = clamped);
    if (startPlaying && !ref.read(playbackProvider).playing) {
      await ctrl.togglePlayPause();
    }
  }

  Future<void> _nudgePlayback(int deltaMs) async {
    final cur = _currentPlaybackMs();
    final dur = ref.read(playbackProvider).duration.inMilliseconds;
    final next = dur > 0
        ? (cur + deltaMs).clamp(0, dur)
        : (cur + deltaMs).clamp(0, 1 << 30);
    await _seekToMs(next);
  }

  Future<bool> _playThisTrack() async {
    if (_loadingTrack) return false;
    final epoch = _loadEpoch;
    final trackId = widget.trackId;
    final pb = ref.read(playbackProvider);
    final sessionState = ref.read(sharedSessionProvider);
    final ctrl = ref.read(playbackControllerProvider);

    // If this track is already in the active queue, jump to it instead of
    // wiping the whole queue (especially important during shared sessions).
    final existingIdx = pb.queue.items.indexWhere(
      (item) => item.track.id == trackId,
    );
    if (existingIdx >= 0) {
      if (!sessionState.canControlPlayback) {
        _showSnack(context.l10n.plrPlaybackControlsListenOnly);
        return false;
      }
      setState(() => _loadingTrack = true);
      try {
        await ctrl.jumpToQueueIndex(existingIdx);
        return mounted && epoch == _loadEpoch;
      } catch (e) {
        if (mounted && epoch == _loadEpoch) {
          _showSnack(context.l10n.plrCouldNotStartTrack('$e'));
        }
        return false;
      } finally {
        if (mounted && epoch == _loadEpoch) {
          setState(() => _loadingTrack = false);
        }
      }
    }

    if (!sessionState.canEditQueue) {
      _showSnack(context.l10n.plrCannotReplaceSessionQueue);
      return false;
    }

    setState(() => _loadingTrack = true);
    try {
      if (sessionState.isMultiDevice || sessionState.isRemoteControlling) {
        final choice = await showDialog<String>(
          context: context,
          builder: (ctx) {
            final l10n = ctx.l10n;
            return AlertDialog(
              title: Text(l10n.plrActiveListeningSession),
              content: Text(
                sessionState.isRemoteControlling
                    ? l10n.plrSessionReplaceRemotePrompt(
                        sessionState.primaryRemoteOutputDevice?.name ??
                            l10n.plrTheRemoteDevice,
                      )
                    : l10n.plrSessionReplaceGroupPrompt(
                        sessionState.session?.totalListenerCount ?? 2,
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop('cancel'),
                  child: Text(l10n.commonCancel),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop('leave'),
                  child: Text(l10n.plrLeaveAndPlaySolo),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop('replace'),
                  child: Text(l10n.plrReplaceSessionQueue),
                ),
              ],
            );
          },
        );
        if (!mounted ||
            epoch != _loadEpoch ||
            choice == null ||
            choice == 'cancel') {
          return false;
        }
        if (choice == 'leave') {
          await ref.read(sharedSessionControllerProvider).leaveSession();
          if (!mounted || epoch != _loadEpoch) return false;
        }
      }

      final client = ref.read(subsonicClientProvider);
      if (_trackMeta == null && client == null) return false;
      final track = _trackMeta ?? await client!.getSong(trackId);
      if (!mounted || epoch != _loadEpoch) return false;
      _trackMeta = track;
      await ctrl.playTrack(track);
      return mounted && epoch == _loadEpoch;
    } catch (e) {
      if (mounted && epoch == _loadEpoch) {
        _showSnack(context.l10n.plrCouldNotStartTrack('$e'));
      }
      return false;
    } finally {
      if (mounted && epoch == _loadEpoch) setState(() => _loadingTrack = false);
    }
  }

  static bool _isDesktopDropSupported() =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows);

  Future<void> _pickAndImportFile() async {
    if (_importing || _saving || _refetching) return;
    final epoch = _loadEpoch;
    setState(() => _importing = true);
    try {
      final group = XTypeGroup(
        label: context.l10n.plrLyricsFiles,
        extensions: supportedLyricsImportExtensions,
      );
      final file = await openFile(acceptedTypeGroups: [group]);
      if (file == null ||
          !mounted ||
          epoch != _loadEpoch ||
          _saving ||
          _refetching) {
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted || epoch != _loadEpoch || _saving || _refetching) return;
      if (bytes.length > _maxImportFileBytes) {
        _showSnack(context.l10n.plrImportFileTooLarge);
        return;
      }
      _applyImportedBytes(bytes, fileName: file.name);
    } catch (e) {
      if (mounted && epoch == _loadEpoch) {
        _showSnack(context.l10n.plrImportFailed('$e'));
      }
    } finally {
      if (mounted && epoch == _loadEpoch) setState(() => _importing = false);
    }
  }

  Future<void> _handleDroppedFiles(List<XFile> files) async {
    if (_importing || _saving || _refetching || files.isEmpty) return;
    final epoch = _loadEpoch;
    XFile? selected;
    for (final f in files) {
      if (isSupportedLyricsFileName(f.name)) {
        selected = f;
        break;
      }
    }
    selected ??= files.first;
    setState(() => _importing = true);
    try {
      final bytes = await selected.readAsBytes();
      if (!mounted || epoch != _loadEpoch || _saving || _refetching) return;
      if (bytes.length > _maxImportFileBytes) {
        _showSnack(context.l10n.plrDroppedFileTooLarge);
        return;
      }
      _applyImportedBytes(bytes, fileName: selected.name);
    } catch (e) {
      if (mounted && epoch == _loadEpoch) {
        _showSnack(context.l10n.plrCouldNotReadDroppedFile('$e'));
      }
    } finally {
      if (mounted && epoch == _loadEpoch) setState(() => _importing = false);
    }
  }

  void _applyImportedBytes(Uint8List bytes, {String? fileName}) {
    _commitInlineEdit();
    final l10n = context.l10n;
    final imported = importLyricsFromBytes(bytes, fileName: fileName);
    if (imported.document.lines.isEmpty) {
      _showSnack(
        l10n.plrNoLyricLinesInFile(fileName ?? l10n.plrGenericFile),
      );
      return;
    }
    final nextMode = imported.hasWordTimestamps
        ? LyricsEditorMode.wordSync
        : (imported.hasLineTimestamps
              ? LyricsEditorMode.lineSync
              : LyricsEditorMode.raw);
    final nextDoc = nextMode == LyricsEditorMode.wordSync
        ? imported.document.ensureWordsTokenized()
        : imported.document;
    _doc = nextDoc;
    _rawCtrl.text = serializeLrcDocument(nextDoc);
    _activeLineIndex = 0;
    _activeWordIndex = 0;
    _editingLineId = null;
    _editRevision++;
    setState(() {
      _mode = nextMode;
      _dirty = true;
    });
    final hasFileName = fileName != null && fileName.isNotEmpty;
    final formatLabel = imported.format.label;
    final message = switch ((hasFileName, imported.hasWordTimestamps)) {
      (true, true) => l10n.plrLyricsImportedFromWordSynced(
        imported.lineCount,
        fileName!,
        formatLabel,
      ),
      (true, false) => l10n.plrLyricsImportedFrom(
        imported.lineCount,
        fileName!,
        formatLabel,
      ),
      (false, true) => l10n.plrLyricsImportedWordSynced(
        imported.lineCount,
        formatLabel,
      ),
      (false, false) => l10n.plrLyricsImported(
        imported.lineCount,
        formatLabel,
      ),
    };
    _showSnack(message);
  }

  LyricsExportPayload _buildCurrentExportPayload() {
    _commitInlineEdit();
    final LrcDocument currentDoc = _mode == LyricsEditorMode.raw
        ? _parseRawPreservingWords(_rawCtrl.text)
        : _doc;
    final pb = ref.read(playbackProvider);
    final metaTrack =
        (pb.currentTrack?.id == widget.trackId ? pb.currentTrack : null) ??
        _trackMeta;
    final title = (_rawLyrics?.title.isNotEmpty ?? false)
        ? _rawLyrics!.title
        : (metaTrack?.title ?? '');
    final artist = (_rawLyrics?.artist.isNotEmpty ?? false)
        ? _rawLyrics!.artist
        : (metaTrack?.formattedArtist ?? '');
    final album = metaTrack?.album ?? '';
    final durationSec = (pb.currentTrack?.id == widget.trackId &&
            pb.duration.inSeconds > 0)
        ? pb.duration.inSeconds
        : (metaTrack?.duration ?? 0);
    return buildLyricsExportPayload(
      doc: currentDoc,
      trackId: widget.trackId,
      trackTitle: title,
      artistName: artist,
      albumName: album,
      durationSeconds: durationSec,
    );
  }

  Future<void> _exportLyricsFile({required bool yaml}) async {
    final payload = _buildCurrentExportPayload();
    final content = yaml ? payload.lyricsfileYaml : payload.taggedLrc;
    if (content.trim().isEmpty) {
      _showSnack(
        yaml
            ? context.l10n.plrNoWordSyncedLyricsToExport
            : context.l10n.plrNoLyricsToExport,
      );
      return;
    }
    final ext = yaml ? 'lyricsfile.yaml' : 'lrc';
    final filename = suggestedLyricsFileName(
      artistName: payload.artistName,
      trackTitle: payload.trackTitle,
      extension: ext,
    );
    final bytes = Uint8List.fromList(utf8.encode(content));
    final mime = yaml ? 'text/yaml' : 'text/plain';

    final isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS);
    final isMobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    try {
      if (isDesktop) {
        final loc = await getSaveLocation(
          suggestedName: filename,
          acceptedTypeGroups: [
            XTypeGroup(
              label: yaml
                  ? context.l10n.plrLyricsYamlLabel
                  : context.l10n.plrLrcLyricsLabel,
              extensions: yaml ? const ['yaml', 'yml'] : const ['lrc'],
            ),
          ],
        );
        if (loc == null) return;
        await XFile.fromData(bytes, name: filename, mimeType: mime)
            .saveTo(loc.path);
        if (mounted) {
          _showSnack(
            context.l10n.plrExportedFileToPath(filename, loc.path),
          );
        }
        return;
      }
      if (isMobile) {
        final tempDir = await getTemporaryDirectory();
        final savePath = '${tempDir.path}/$filename';
        await XFile.fromData(bytes, name: filename, mimeType: mime)
            .saveTo(savePath);
        if (!mounted) return;
        Rect? shareOrigin;
        final box = context.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          shareOrigin = box.localToGlobal(Offset.zero) & box.size;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(savePath, mimeType: mime)],
            subject: filename,
            sharePositionOrigin: shareOrigin,
          ),
        );
        return;
      }
      await Clipboard.setData(ClipboardData(text: content));
      if (mounted) {
        _showSnack(context.l10n.plrCopiedFileContents(filename));
      }
    } catch (e) {
      if (mounted) _showSnack(context.l10n.plrExportFailed('$e'));
    }
  }

  Future<void> _copyLyricsToClipboard({required bool synced}) async {
    final payload = _buildCurrentExportPayload();
    final text = synced ? payload.taggedLrc : payload.plainLyrics;
    if (text.trim().isEmpty) {
      _showSnack(context.l10n.plrNoLyricsToCopy);
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      _showSnack(
        synced
            ? context.l10n.plrCopiedTaggedLrc
            : context.l10n.plrCopiedPlainLyrics,
      );
    }
  }

  Future<void> _runExternalPublisher(
    ExternalLyricsPublisherConfig publisher,
  ) async {
    if (_publishingExternal) return;
    final payload = _buildCurrentExportPayload();
    setState(() => _publishingExternal = true);
    try {
      final msg = await publisher.publish(payload);
      if (mounted) {
        _showSnack(
          msg?.trim().isNotEmpty == true
              ? msg!
              : context.l10n.plrPublisherComplete(publisher.label),
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnack(context.l10n.plrPublisherFailed(publisher.label, '$e'));
      }
    } finally {
      if (mounted) setState(() => _publishingExternal = false);
    }
  }

  void _applySavedPayload(OnzokuRawLyrics saved, {required int saveRev}) {
    if (_editRevision == saveRev) {
      _applyLoadedPayload(saved);
    } else {
      setState(() {
        _rawLyrics = saved;
        _initialLrc = saved.lrc;
        _initialLyricsfile = saved.lyricsfile;
        _dirty = true;
      });
    }
  }

  Future<void> _save() async {
    if (_importing ||
        _saving ||
        _refetching ||
        !(_rawLyrics?.writable ?? false)) {
      return;
    }
    final srv = ref.read(activeServerProvider);
    final isLocal = srv?.isLocal == true || _isLocalMode;
    final client = ref.read(subsonicClientProvider);
    if (!isLocal && client == null) return;
    _commitInlineEdit();
    final saveRev = _editRevision;

    final LrcDocument docToSave;
    final String lrcPayload;
    if (_mode == LyricsEditorMode.raw) {
      lrcPayload = _rawCtrl.text;
      docToSave = _parseRawPreservingWords(lrcPayload);
    } else {
      docToSave = _doc;
      lrcPayload = serializeLrcDocument(docToSave);
    }

    // Write `.lyricsfile.yaml` whenever word timestamps exist; otherwise send
    // empty string so stale `.lyricsfile.yaml` sidecars are removed.
    final String lyricsfilePayload =
        (_mode == LyricsEditorMode.wordSync || docToSave.hasWordTimestamps) &&
            docToSave.hasWordTimestamps
        ? serializeLyricsfileYaml(docToSave)
        : '';

    final trackId = widget.trackId;
    final epoch = _loadEpoch;
    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    setState(() => _saving = true);
    try {
      if (isLocal) {
        final audioPath = _localAudioPath;
        if (audioPath == null || audioPath.isEmpty) {
          throw StateError(context.l10n.plrMissingLocalAudioPath);
        }
        final savedLrcPath = await saveLocalSidecarLyrics(
          audioPath,
          lrc: lrcPayload,
          lyricsfileYaml: lyricsfilePayload,
        );
        final serverId = srv?.id ?? ServerConfig.localServerId;
        cache.invalidatePrefix(serverId, 'lyrics::$trackId::');
        if (!mounted) return;
        ref.invalidate(trackLyricsProvider(trackId));
        if (epoch != _loadEpoch) return;
        _localSidecarPath = savedLrcPath;
        final saved = OnzokuRawLyrics(
          trackId: trackId,
          title: _rawLyrics?.title ?? _trackMeta?.title ?? '',
          artist: _rawLyrics?.artist ?? _trackMeta?.artist ?? '',
          source: lyricsfilePayload.isNotEmpty ? 'sidecar-yaml' : 'sidecar-lrc',
          path: savedLrcPath,
          lrc: lrcPayload,
          lyricsfile: lyricsfilePayload,
          hasWordSync: lyricsfilePayload.isNotEmpty,
          writable: true,
        );
        _applySavedPayload(saved, saveRev: saveRev);
        _showSnack(
          context.l10n.plrSavedLyricsToFile(p.basename(savedLrcPath)),
        );
        return;
      }

      final saved = await client!.saveOnzokuLyrics(
        trackId: trackId,
        lrc: lrcPayload,
        lyricsfile: lyricsfilePayload,
      );
      if (srv != null) {
        cache.invalidatePrefix(srv.id, 'lyrics::$trackId::');
      }
      await dm.clearCachedLyrics(trackId);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(trackId));
      if (epoch != _loadEpoch) return;
      _applySavedPayload(saved, saveRev: saveRev);
      _showSnack(
        lyricsfilePayload.isNotEmpty
            ? context.l10n.plrSavedWordSyncedLyrics
            : context.l10n.plrSavedLyrics,
      );
    } catch (e) {
      if (!mounted || epoch != _loadEpoch) return;
      setState(() => _saving = false);
      _showSnack(context.l10n.plrSaveFailed('$e'));
    } finally {
      if (mounted && _saving && epoch == _loadEpoch) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _refetch() async {
    if (_importing || _saving || _refetching) return;
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv?.isOnzoku != true) return;
    final trackId = widget.trackId;
    final epoch = _loadEpoch;
    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    setState(() => _refetching = true);
    try {
      final refreshed = await client.refetchOnzokuLyrics(trackId);
      if (srv != null) {
        cache.invalidatePrefix(srv.id, 'lyrics::$trackId::');
      }
      await dm.clearCachedLyrics(trackId);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(trackId));
      if (epoch != _loadEpoch) return;
      _applyLoadedPayload(refreshed, chooseInitialMode: true);
      _showSnack(context.l10n.plrRefetchedLyricsFromProviders);
    } catch (e) {
      if (!mounted || epoch != _loadEpoch) return;
      _showSnack(context.l10n.plrRefetchFailed('$e'));
    } finally {
      if (mounted && epoch == _loadEpoch) setState(() => _refetching = false);
    }
  }

  void _revert() {
    if (_importing || _saving || _refetching || _rawLyrics == null) return;
    _commitInlineEdit();
    _applyLoadedPayload(
      _rawLyrics!.copyWith(lrc: _initialLrc, lyricsfile: _initialLyricsfile),
    );
    _showSnack(context.l10n.plrRevertedUnsavedChanges);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_mode == LyricsEditorMode.raw || _editingLineId != null) {
      return KeyEventResult.ignored;
    }
    final primaryWidget = FocusManager.instance.primaryFocus?.context?.widget;
    if (primaryWidget is EditableText) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final shiftPressed = HardwareKeyboard.instance.isShiftPressed;

    if (key == LogicalKeyboardKey.space && shiftPressed) {
      final pb = ref.read(playbackProvider);
      final sessionState = ref.read(sharedSessionProvider);
      if (pb.currentTrack?.id == widget.trackId &&
          sessionState.canControlPlayback) {
        unawaited(ref.read(playbackControllerProvider).togglePlayPause());
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_mode == LyricsEditorMode.wordSync) {
        _stampActiveWordAndAdvance();
      } else {
        _stampActiveLineAndAdvance();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      if (_doc.lines.isNotEmpty && _activeLineIndex + 1 < _doc.lines.length) {
        setState(() {
          _activeLineIndex++;
          _activeWordIndex = 0;
        });
        _scrollRowIntoView(_activeLineIndex);
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp) {
      if (_activeLineIndex > 0) {
        setState(() {
          _activeLineIndex--;
          _activeWordIndex = 0;
        });
        _scrollRowIntoView(_activeLineIndex);
      }
      return KeyEventResult.handled;
    }

    if (_mode == LyricsEditorMode.wordSync) {
      if (key == LogicalKeyboardKey.arrowRight) {
        _moveWordSelection(1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        _moveWordSelection(-1);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _moveWordSelection(int dir) {
    if (_doc.lines.isEmpty) return;
    _clampSelection();
    final words = _doc.lines[_activeLineIndex].words;
    if (dir > 0) {
      if (_activeWordIndex + 1 < words.length) {
        setState(() => _activeWordIndex++);
      } else if (_activeLineIndex + 1 < _doc.lines.length) {
        setState(() {
          _activeLineIndex++;
          _activeWordIndex = 0;
        });
        _scrollRowIntoView(_activeLineIndex);
      }
    } else if (dir < 0) {
      if (_activeWordIndex > 0) {
        setState(() => _activeWordIndex--);
      } else if (_activeLineIndex > 0) {
        final prevWords = _doc.lines[_activeLineIndex - 1].words;
        setState(() {
          _activeLineIndex--;
          _activeWordIndex = prevWords.isEmpty ? 0 : prevWords.length - 1;
        });
        _scrollRowIntoView(_activeLineIndex);
      }
    }
  }

  String _prettySource(AppLocalizations l10n, String raw) {
    final s = raw.trim();
    if (s.isEmpty || s == 'none') return l10n.plrSourceEmpty;
    if (s == 'sidecar' ||
        s.startsWith('sidecar-') ||
        s == 'stored:sidecar' ||
        s.startsWith('stored:sidecar:')) {
      return l10n.plrSavedLyricsFile;
    }
    if (s == 'embedded' ||
        s == 'stored:embedded' ||
        s.startsWith('stored:')) {
      return l10n.plrEmbeddedTags;
    }
    if (s == 'lrclib') return 'LRCLIB';
    if (s == 'lrc.red') return 'LRC.Red';
    if (s == 'netease') return 'NetEase';
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final pb = ref.watch(playbackProvider);
    final sessionState = ref.watch(sharedSessionProvider);
    final externalPublisher = ref.watch(externalLyricsPublisherProvider);
    final isThisTrack = pb.currentTrack?.id == widget.trackId;
    final writable = _rawLyrics?.writable ?? false;
    final canRefetch = ref.watch(activeServerProvider)?.isOnzoku == true;
    final showSessionBanner =
        sessionState.isInSession &&
        (sessionState.isMultiDevice ||
            sessionState.isRemoteControlling ||
            sessionState.isGuestSession ||
            !sessionState.canControlPlayback);

    ref.listen<(Duration, bool, String?)>(
      playbackProvider.select((s) => (s.position, s.playing, s.currentTrack?.id)),
      (_, next) {
        final (nextPos, nextPlaying, nextTrackId) = next;
        if (nextTrackId == widget.trackId) {
          _lastSyncUs = _clockSw.elapsedMicroseconds;
          _lastSyncPos = nextPos;
          if (!nextPlaying && mounted) {
            setState(() => _liveClockMs = nextPos.inMilliseconds);
          }
        }
      },
    );
    _syncClockTicker(isThisTrack, pb.playing, pb.position);

    final title = (_rawLyrics?.title.isNotEmpty ?? false)
        ? _rawLyrics!.title
        : (isThisTrack ? pb.currentTrack!.title : l10n.plrLyricsEditorTitle);
    final artist = (_rawLyrics?.artist.isNotEmpty ?? false)
        ? _rawLyrics!.artist
        : (isThisTrack ? pb.currentTrack!.artist : '');

    final isCompact = MediaQuery.sizeOf(context).width < 720;
    final dropEnabled =
        !_loading &&
        _errorBuilder == null &&
        !_importing &&
        !_saving &&
        !_refetching;
    if (!dropEnabled && _isDraggingFile) {
      _isDraggingFile = false;
    }

    final editorBody = Focus(
      focusNode: _editorFocus,
      onKeyEvent: _handleKeyEvent,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorBuilder != null
          ? _buildErrorState(c)
          : Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!writable)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.card,
                          border: Border(bottom: BorderSide(color: c.line)),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.lock, size: 14, color: c.warn),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _isLocalMode
                                    ? l10n.plrReadOnlyLocalLyrics
                                    : l10n.plrReadOnlyServerLyrics,
                                style: TextStyle(fontSize: 12.5, color: c.dim),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (showSessionBanner)
                      _buildSessionBanner(c, sessionState),
                    _buildTransportBar(c, pb, isThisTrack, sessionState),
                    _buildGlobalOffsetBar(c),
                    _buildModeBar(c),
                    Expanded(
                      child: switch (_mode) {
                        LyricsEditorMode.raw => _buildRawEditor(c),
                        LyricsEditorMode.lineSync =>
                          _buildLineSyncList(c, sessionState.canControlPlayback),
                        LyricsEditorMode.wordSync =>
                          _buildWordSyncList(c, sessionState.canControlPlayback),
                      },
                    ),
                  ],
                ),
                if (_isDraggingFile && dropEnabled) _buildDropOverlay(c),
              ],
            ),
    );

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: c.line),
        ),
        leading: IconButton(
          tooltip: l10n.commonBack,
          icon: const Icon(LucideIcons.arrowLeft, size: 18),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        titleSpacing: 4,
        title: Row(
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  if (artist.isNotEmpty)
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.dim),
                    ),
                ],
              ),
            ),
            if (!_loading && _rawLyrics != null && !isCompact) ...[
              const SizedBox(width: 12),
              if (_isLocalMode && (_localSidecarPath?.isNotEmpty ?? false))
                Tooltip(
                  message: _localSidecarPath!,
                  child: _SourcePill(
                    label: _prettySource(l10n, _rawLyrics!.source),
                    color: c.dim,
                    borderColor: c.line,
                  ),
                )
              else
                _SourcePill(
                  label: _prettySource(l10n, _rawLyrics!.source),
                  color: c.dim,
                  borderColor: c.line,
                ),
              if (_doc.hasWordTimestamps) ...[
                const SizedBox(width: 6),
                _SourcePill(
                  label: l10n.plrLyricsEditorModeWordSync,
                  color: c.accent,
                  borderColor: c.accentLine,
                ),
              ],
              if (!writable) ...[
                const SizedBox(width: 6),
                _SourcePill(
                  label: l10n.plrReadOnlyBadge,
                  color: c.warn,
                  borderColor: c.warn.withValues(alpha: 0.4),
                ),
              ],
            ],
          ],
        ),
        actions: [
          if (!_loading && _errorBuilder == null) ...[
            if (sessionState.supported || sessionState.isInSession)
              IconButton(
                tooltip: sessionState.isRemoteControlling &&
                        sessionState.primaryRemoteOutputDevice != null
                    ? l10n.plrControllingDevice(
                        sessionState.primaryRemoteOutputDevice!.name,
                      )
                    : l10n.sessionTitle,
                onPressed: () => unawaited(showSessionsSheet(context, ref)),
                icon: Icon(
                  LucideIcons.radio,
                  size: 16,
                  color: sessionState.isHighlightActive ? c.accent : c.dim,
                ),
              ),
            if (isCompact)
              IconButton(
                tooltip: l10n.plrImportLyricsFile,
                onPressed: (_importing || _saving || _refetching)
                    ? null
                    : () => unawaited(_pickAndImportFile()),
                icon: const Icon(LucideIcons.upload, size: 16),
              )
            else
              OutlinedButton.icon(
                onPressed: (_importing || _saving || _refetching)
                    ? null
                    : () => unawaited(_pickAndImportFile()),
                icon: const Icon(LucideIcons.upload, size: 14),
                label: Text(l10n.playlistImport),
              ),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              tooltip: l10n.plrExportCopyLyrics,
              enabled: !_saving && !_publishingExternal,
              onSelected: (value) {
                switch (value) {
                  case 'export_lrc':
                    unawaited(_exportLyricsFile(yaml: false));
                  case 'export_yaml':
                    unawaited(_exportLyricsFile(yaml: true));
                  case 'copy_lrc':
                    unawaited(_copyLyricsToClipboard(synced: true));
                  case 'copy_plain':
                    unawaited(_copyLyricsToClipboard(synced: false));
                  case 'external_publish':
                    if (externalPublisher != null) {
                      unawaited(_runExternalPublisher(externalPublisher));
                    }
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'export_lrc',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.download, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ctx.l10n.plrExportLrcFile,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_doc.hasWordTimestamps)
                  PopupMenuItem(
                    value: 'export_yaml',
                    child: Row(
                      children: [
                        const Icon(LucideIcons.sparkles, size: 15),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ctx.l10n.plrExportLyricsYaml,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'copy_lrc',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.copy, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ctx.l10n.plrCopyTaggedLrc,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'copy_plain',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.fileText, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ctx.l10n.plrCopyPlainLyrics,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (externalPublisher != null) ...[
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'external_publish',
                    child: Row(
                      children: [
                        const Icon(LucideIcons.send, size: 15),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                externalPublisher.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (externalPublisher.subtitle != null &&
                                  externalPublisher.subtitle!.isNotEmpty)
                                Text(
                                  externalPublisher.subtitle!,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: c.dim),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
              child: isCompact
                  ? Padding(
                      padding: const EdgeInsets.all(8),
                      child: _publishingExternal
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.share2, size: 16),
                    )
                  : IgnorePointer(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: _publishingExternal
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(LucideIcons.share2, size: 14),
                        label: Text(l10n.plrExportAction),
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            if (canRefetch) ...[
              if (isCompact)
                IconButton(
                  tooltip: l10n.plrRefetchLyrics,
                  onPressed: (_importing || _saving || _refetching)
                      ? null
                      : () => unawaited(_refetch()),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                )
              else
                OutlinedButton.icon(
                  onPressed: (_importing || _saving || _refetching)
                      ? null
                      : () => unawaited(_refetch()),
                  icon: _refetching
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.refreshCw, size: 14),
                  label: Text(l10n.plrRefetchShort),
                ),
              const SizedBox(width: 6),
            ],
            if (isCompact)
              IconButton(
                tooltip: l10n.plrRevertChanges,
                onPressed: (_dirty && !_importing && !_saving && !_refetching)
                    ? _revert
                    : null,
                icon: const Icon(LucideIcons.rotateCcw, size: 16),
              )
            else
              OutlinedButton.icon(
                onPressed: (_dirty && !_importing && !_saving && !_refetching)
                    ? _revert
                    : null,
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: Text(l10n.plrRevertAction),
              ),
            const SizedBox(width: 6),
            FilledButton.icon(
              onPressed: (writable && !_importing && !_saving && !_refetching)
                  ? () => unawaited(_save())
                  : null,
              icon: _saving
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.save, size: 14),
              label: Text(_saving ? l10n.plrSavingDots : l10n.commonSave),
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      body: _isDesktopDropSupported()
          ? DropTarget(
              enable: dropEnabled,
              onDragEntered: (_) {
                if (mounted && !_isDraggingFile) {
                  setState(() => _isDraggingFile = true);
                }
              },
              onDragExited: (_) {
                if (mounted && _isDraggingFile) {
                  setState(() => _isDraggingFile = false);
                }
              },
              onDragDone: (details) {
                if (mounted && _isDraggingFile) {
                  setState(() => _isDraggingFile = false);
                }
                unawaited(_handleDroppedFiles(details.files));
              },
              child: editorBody,
            )
          : editorBody,
    );
  }

  Widget _buildDropOverlay(AppColors c) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: c.bg.withValues(alpha: 0.86),
          alignment: Alignment.center,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            decoration: BoxDecoration(
              color: c.elevated,
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              border: Border.all(color: c.accent, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.fileUp, size: 36, color: c.accent),
                const SizedBox(height: 12),
                Text(
                  context.l10n.plrDropLyricsToImport,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.plrSupportedLyricsFormats,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.dim),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSessionBanner(AppColors c, SharedSessionState sessionState) {
    final l10n = context.l10n;
    final listeners = sessionState.session?.totalListenerCount ?? 1;
    final remoteName = sessionState.primaryRemoteOutputDevice?.name;
    final String summary;
    if (!sessionState.canControlPlayback) {
      summary = l10n.plrSessionBannerListenOnly;
    } else if (sessionState.isRemoteControlling) {
      summary = l10n.plrSessionBannerRemoteControl(
        remoteName ?? l10n.plrAnotherDevice,
      );
    } else if (sessionState.isMultiDevice) {
      summary = l10n.plrSessionBannerMultiDevice(listeners);
    } else {
      summary = l10n.plrSessionBannerConnected;
    }

    final canSwitchHere =
        sessionState.isRemoteControlling &&
        sessionState.deviceId.isNotEmpty &&
        sessionState.canSwitchOutputFor(sessionState.deviceId);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: c.accentDim.withValues(alpha: 0.45),
        border: Border(bottom: BorderSide(color: c.accentLine)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(LucideIcons.radio, size: 14, color: c.accent),
          Text(
            summary,
            style: TextStyle(fontSize: 12.5, color: c.text),
          ),
          if (canSwitchHere)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(0, 30),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => unawaited(
                ref
                    .read(sharedSessionControllerProvider)
                    .selectOutputDevice(sessionState.deviceId),
              ),
              icon: const Icon(LucideIcons.headphones, size: 13),
              label: Text(l10n.plrPlayHere, style: const TextStyle(fontSize: 12)),
            ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 30),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => unawaited(
              ref.read(sharedSessionControllerProvider).leaveSession(),
            ),
            icon: const Icon(LucideIcons.logOut, size: 13),
            label: Text(
              l10n.plrLeaveSessionSyncSolo,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(AppColors c) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.alertCircle, size: 36, color: c.err),
            const SizedBox(height: 12),
            Text(
              _errorBuilder?.call(l10n) ?? l10n.plrUnknownError,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.text, fontSize: 14),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => unawaited(_loadRawLyrics()),
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: Text(l10n.commonRetry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransportBar(
    AppColors c,
    PlaybackState pb,
    bool isThisTrack,
    SharedSessionState sessionState,
  ) {
    final canControl = sessionState.canControlPlayback;
    final speedLocked = pb.isPlaybackSpeedLockedBySession;
    final durMs = isThisTrack ? pb.duration.inMilliseconds : 0;
    if (!isThisTrack || !canControl || durMs <= 0) {
      _draggingSliderMs = null;
    }
    final sliderMax = durMs > 0 ? durMs.toDouble() : 1.0;
    final displayedPosMs = isThisTrack
        ? (_draggingSliderMs?.round() ?? _liveClockMs)
        : 0;
    final sliderVal = displayedPosMs.toDouble().clamp(0.0, sliderMax).toDouble();
    final speed = pb.playbackSpeed;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isThisTrack)
            Row(
              children: [
                Icon(LucideIcons.music, size: 15, color: c.dim),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.plrTrackNotLoadedInPlayer,
                    style: TextStyle(fontSize: 12.5, color: c.dim),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: (_loadingTrack || !canControl)
                      ? null
                      : () => unawaited(_playThisTrack()),
                  icon: _loadingTrack
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.play, size: 14),
                  label: Text(context.l10n.plrPlayThisTrack),
                ),
              ],
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _MiniButton(
                  label: '-5s',
                  onPressed: canControl
                      ? () => unawaited(_nudgePlayback(-5000))
                      : null,
                ),
                _MiniButton(
                  label: '-1s',
                  onPressed: canControl
                      ? () => unawaited(_nudgePlayback(-1000))
                      : null,
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 34),
                  ),
                  onPressed: canControl
                      ? () => unawaited(
                          ref.read(playbackControllerProvider).togglePlayPause(),
                        )
                      : null,
                  icon: Icon(
                    pb.playing ? LucideIcons.pause : LucideIcons.play,
                    size: 14,
                  ),
                  label: Text(
                    pb.playing
                        ? context.l10n.commonPause
                        : context.l10n.commonPlay,
                  ),
                ),
                _MiniButton(
                  label: '+1s',
                  onPressed: canControl
                      ? () => unawaited(_nudgePlayback(1000))
                      : null,
                ),
                _MiniButton(
                  label: '+5s',
                  onPressed: canControl
                      ? () => unawaited(_nudgePlayback(5000))
                      : null,
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.line),
                  ),
                  child: Text(
                    '${formatShortTimestamp(displayedPosMs)} / ${formatShortTimestamp(durMs)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                for (final rate in const [0.5, 0.75, 1.0])
                  Tooltip(
                    message: (speedLocked && rate != 1.0)
                        ? context.l10n.plrSpeedLockedLeaveSession
                        : context.l10n.plrPlaybackSpeedRate(
                            rate == 1.0 ? '1.0' : '$rate',
                          ),
                    child: ChoiceChip(
                      label: Text(
                        '${rate == 1.0 ? '1.0' : rate}×',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      selected: (speed - rate).abs() < 0.02,
                      visualDensity: VisualDensity.compact,
                      onSelected: (speedLocked && rate != 1.0)
                          ? null
                          : (_) => unawaited(
                              ref
                                  .read(playbackControllerProvider)
                                  .setPlaybackSpeed(rate),
                            ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 6,
                ),
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: 12,
                ),
              ),
              child: Slider(
                value: sliderVal,
                min: 0,
                max: sliderMax,
                onChanged: (durMs > 0 && canControl)
                    ? (v) => setState(() => _draggingSliderMs = v)
                    : null,
                onChangeEnd: (durMs > 0 && canControl)
                    ? (v) {
                        setState(() => _draggingSliderMs = null);
                        unawaited(_seekToMs(v.round()));
                      }
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGlobalOffsetBar(AppColors c) {
    const quickShifts = [
      ('-5s', -5000),
      ('-1s', -1000),
      ('-500ms', -500),
      ('-100ms', -100),
      ('+100ms', 100),
      ('+500ms', 500),
      ('+1s', 1000),
      ('+5s', 5000),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            context.l10n.plrShiftAll,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.dim,
            ),
          ),
          for (final (label, ms) in quickShifts)
            _MiniButton(
              label: label,
              onPressed: () => _applyGlobalShift(ms),
            ),
          const SizedBox(width: 6),
          SizedBox(
            width: 110,
            height: 32,
            child: TextField(
              controller: _customOffsetCtrl,
              style: const TextStyle(fontSize: 12.5),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 7,
                ),
                hintText: '±ms',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _applyCustomShift(),
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: _applyCustomShift,
            child: Text(
              context.l10n.plrApplyShift,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeBar(AppColors c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Container(
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final m in LyricsEditorMode.values)
                  InkWell(
                    onTap: () => _switchMode(m),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _mode == m ? c.accentDim : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            m.icon,
                            size: 13.5,
                            color: _mode == m ? c.accent : c.dim,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            m.localizedLabel(context.l10n),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: _mode == m
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _mode == m ? c.accent : c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_mode == LyricsEditorMode.raw)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _stripTimestamps,
              icon: const Icon(LucideIcons.eraser, size: 14),
              label: Text(context.l10n.plrStripTimestamps),
            ),
          if (_mode == LyricsEditorMode.lineSync)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _doc.lines.isEmpty
                      ? null
                      : _stampActiveLineAndAdvance,
                  icon: const Icon(LucideIcons.timer, size: 15),
                  label: Text(context.l10n.plrStampCurrentTimeAndNext),
                ),
                OutlinedButton.icon(
                  onPressed: () => _insertLineBelow(
                    _doc.lines.isEmpty ? -1 : _activeLineIndex,
                  ),
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: Text(context.l10n.plrAddLine),
                ),
                Text(
                  context.l10n.plrLineSyncShortcutsHint,
                  style: TextStyle(fontSize: 11.5, color: c.faint),
                ),
              ],
            ),
          if (_mode == LyricsEditorMode.wordSync)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _doc.lines.isEmpty
                      ? null
                      : _stampActiveWordAndAdvance,
                  icon: const Icon(LucideIcons.sparkles, size: 15),
                  label: Text(context.l10n.plrStampWordAndNext),
                ),
                _MiniButton(
                  label: '-50ms',
                  onPressed: () => _nudgeActiveWord(-50),
                ),
                _MiniButton(
                  label: '+50ms',
                  onPressed: () => _nudgeActiveWord(50),
                ),
                IconButton(
                  tooltip: context.l10n.plrClearWordTimestamp,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(LucideIcons.x, size: 14, color: c.dim),
                  onPressed: _clearActiveWordTimestamp,
                ),
                Text(
                  context.l10n.plrWordSyncShortcutsHint,
                  style: TextStyle(fontSize: 11.5, color: c.faint),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRawEditor(AppColors c) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(color: c.line),
        ),
        child: TextField(
          controller: _rawCtrl,
          expands: true,
          maxLines: null,
          minLines: null,
          textAlignVertical: TextAlignVertical.top,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13.5,
            height: 1.55,
            color: c.text,
          ),
          decoration: InputDecoration(
            border: InputBorder.none,
            contentPadding: const EdgeInsets.all(14),
            hintText: context.l10n.plrRawLyricsPlaceholder,
            hintStyle: TextStyle(color: c.faint),
          ),
        ),
      ),
    );
  }

  Widget _buildLineSyncList(AppColors c, bool canControlPlayback) {
    final l10n = context.l10n;
    if (_doc.lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.micOff, size: 32, color: c.dim),
            const SizedBox(height: 10),
            Text(
              l10n.plrNoLyricsLinesYet,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.plrNoLyricsLinesEmptyHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: c.dim),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _insertLineBelow(-1),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: Text(l10n.plrAddFirstLine),
                ),
                OutlinedButton.icon(
                  onPressed: () => unawaited(_pickAndImportFile()),
                  icon: const Icon(LucideIcons.upload, size: 14),
                  label: Text(l10n.plrImportFile),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return ListView.builder(
          controller: _listScrollCtrl,
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: _doc.lines.length,
          itemBuilder: (context, idx) {
            final line = _doc.lines[idx];
            final isActive = idx == _activeLineIndex;
            final isEditing = _editingLineId == line.id;
            final key = _rowKeys.putIfAbsent(idx, GlobalKey.new);

            final lineNumber = SizedBox(
              width: 28,
              child: Text(
                '${idx + 1}',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11,
                  color: isActive ? c.accent : c.faint,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            );
            final timestampChip = InkWell(
              onTap: () => unawaited(_editTimestampDialog(idx)),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              child: Container(
                width: 84,
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: line.timeMs != null
                        ? (isActive ? c.accentLine : c.line)
                        : c.line,
                  ),
                ),
                child: Text(
                  line.timeMs != null
                      ? formatLrcTimestamp(line.timeMs!)
                      : '--:--.--',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: line.timeMs != null
                        ? (isActive ? c.accent : c.text)
                        : c.faint,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            );
            final playBtn = IconButton(
              tooltip: canControlPlayback
                  ? l10n.plrPlayFromHere
                  : l10n.plrDisabledInListenOnly,
              visualDensity: VisualDensity.compact,
              onPressed: (line.timeMs == null || !canControlPlayback)
                  ? null
                  : () => unawaited(
                      _seekToMs(line.timeMs!, startPlaying: true),
                    ),
              icon: Icon(
                LucideIcons.play,
                size: 14,
                color: (line.timeMs != null && canControlPlayback)
                    ? c.text
                    : c.faint,
              ),
            );
            final nudgeMinus = _MiniButton(
              label: '-100ms',
              onPressed: line.timeMs == null
                  ? null
                  : () => _nudgeLine(idx, -100),
            );
            final nudgePlus = _MiniButton(
              label: '+100ms',
              onPressed: line.timeMs == null
                  ? null
                  : () => _nudgeLine(idx, 100),
            );
            final lineContent = isEditing
                ? TextField(
                    controller: _inlineLineCtrl,
                    focusNode: _inlineLineFocus,
                    groupId: _inlineEditTapGroup,
                    style: TextStyle(fontSize: 14, color: c.text),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _editRevision++,
                    onSubmitted: (_) {
                      setState(_commitInlineEdit);
                      _editorFocus.requestFocus();
                    },
                    onTapOutside: (_) {
                      setState(_commitInlineEdit);
                    },
                  )
                : Text(
                    line.text.isEmpty
                        ? l10n.plrEmptyLinePlaceholder
                        : line.text,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isActive
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: line.text.isEmpty ? c.faint : c.text,
                    ),
                  );
            final actionButtons = <Widget>[
              TapRegion(
                groupId: _inlineEditTapGroup,
                child: IconButton(
                  tooltip: l10n.plrEditText,
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    if (isEditing) {
                      setState(_commitInlineEdit);
                    } else {
                      _startInlineEdit(idx);
                    }
                  },
                  icon: Icon(
                    isEditing ? LucideIcons.check : LucideIcons.pencil,
                    size: 14,
                    color: c.dim,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.plrClearTimestamp,
                visualDensity: VisualDensity.compact,
                onPressed: line.timeMs == null
                    ? null
                    : () => _clearLineTimestamp(idx),
                icon: Icon(
                  LucideIcons.clock,
                  size: 14,
                  color: line.timeMs != null ? c.dim : c.faint,
                ),
              ),
              IconButton(
                tooltip: l10n.plrInsertLineBelow,
                visualDensity: VisualDensity.compact,
                onPressed: () => _insertLineBelow(idx),
                icon: Icon(LucideIcons.plus, size: 14, color: c.dim),
              ),
              IconButton(
                tooltip: l10n.plrDeleteLine,
                visualDensity: VisualDensity.compact,
                onPressed: () => _deleteLine(idx),
                icon: Icon(LucideIcons.trash2, size: 14, color: c.dim),
              ),
            ];

            return InkWell(
              key: key,
              onTap: () {
                if (!isEditing) {
                  _commitInlineEdit();
                  setState(() => _activeLineIndex = idx);
                  _editorFocus.requestFocus();
                }
              },
              onDoubleTap: () => _startInlineEdit(idx),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 10 : 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isActive ? c.accentDim.withValues(alpha: 0.45) : c.bg,
                  border: Border(
                    left: BorderSide(
                      width: 3,
                      color: isActive ? c.accent : Colors.transparent,
                    ),
                    bottom: BorderSide(color: c.line),
                  ),
                ),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              lineNumber,
                              const SizedBox(width: 8),
                              timestampChip,
                              const SizedBox(width: 4),
                              playBtn,
                              nudgeMinus,
                              const SizedBox(width: 4),
                              nudgePlus,
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const SizedBox(width: 36),
                              Expanded(child: lineContent),
                              ...actionButtons,
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          lineNumber,
                          const SizedBox(width: 10),
                          timestampChip,
                          const SizedBox(width: 4),
                          playBtn,
                          nudgeMinus,
                          const SizedBox(width: 4),
                          nudgePlus,
                          const SizedBox(width: 12),
                          Expanded(child: lineContent),
                          ...actionButtons,
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildWordSyncList(AppColors c, bool canControlPlayback) {
    final l10n = context.l10n;
    if (_doc.lines.isEmpty) {
      return Center(
        child: Text(
          l10n.plrWordSyncEmptyHint,
          style: TextStyle(fontSize: 13.5, color: c.dim),
        ),
      );
    }

    return ListView.builder(
      controller: _listScrollCtrl,
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: _doc.lines.length,
      itemBuilder: (context, lineIdx) {
        final line = _doc.lines[lineIdx];
        final isActiveLine = lineIdx == _activeLineIndex;
        final key = _rowKeys.putIfAbsent(lineIdx, GlobalKey.new);

        return Container(
          key: key,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isActiveLine ? c.accentDim.withValues(alpha: 0.35) : c.bg,
            border: Border(
              left: BorderSide(
                width: 3,
                color: isActiveLine ? c.accent : Colors.transparent,
              ),
              bottom: BorderSide(color: c.line),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 26,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${lineIdx + 1}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      color: isActiveLine ? c.accent : c.faint,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: SizedBox(
                  width: 78,
                  child: Text(
                    line.timeMs != null
                        ? formatLrcTimestamp(line.timeMs!)
                        : '--:--.--',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: line.timeMs != null ? c.dim : c.faint,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: canControlPlayback
                    ? l10n.plrPlayLine
                    : l10n.plrDisabledInListenOnly,
                visualDensity: VisualDensity.compact,
                onPressed: (line.timeMs == null || !canControlPlayback)
                    ? null
                    : () => unawaited(
                        _seekToMs(line.timeMs!, startPlaying: true),
                      ),
                icon: Icon(
                  LucideIcons.play,
                  size: 13,
                  color: (line.timeMs != null && canControlPlayback)
                      ? c.text
                      : c.faint,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: line.words.isEmpty
                    ? Text(
                        line.text.isEmpty
                            ? l10n.plrEmptyLinePlaceholder
                            : line.text,
                        style: TextStyle(fontSize: 13, color: c.faint),
                      )
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var wIdx = 0; wIdx < line.words.length; wIdx++)
                            _WordTokenChip(
                              word: line.words[wIdx],
                              active:
                                  isActiveLine && wIdx == _activeWordIndex,
                              onTap: () {
                                setState(() {
                                  _activeLineIndex = lineIdx;
                                  _activeWordIndex = wIdx;
                                });
                                _editorFocus.requestFocus();
                              },
                              onDoubleTap: (line.words[wIdx].startMs == null ||
                                      !canControlPlayback)
                                  ? null
                                  : () => unawaited(
                                      _seekToMs(
                                        line.words[wIdx].startMs!,
                                        startPlaying: true,
                                      ),
                                    ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WordTokenChip extends StatelessWidget {
  const _WordTokenChip({
    required this.word,
    required this.active,
    required this.onTap,
    this.onDoubleTap,
  });

  final LrcEditableWord word;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasTs = word.startMs != null;
    return InkWell(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? c.accentDim
              : (hasTs ? c.card : c.bg),
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(
            color: active
                ? c.accent
                : (hasTs ? c.accentLine.withValues(alpha: 0.6) : c.line),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              word.text.trim(),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? c.accent : c.text,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              hasTs ? formatShortTimestamp(word.startMs!) : '--',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: active
                    ? c.accent
                    : (hasTs ? c.dim : c.faint),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourcePill extends StatelessWidget {
  const _SourcePill({
    required this.label,
    required this.color,
    required this.borderColor,
  });

  final String label;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        minimumSize: const Size(0, 30),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _EditTimestampDialog extends StatefulWidget {
  const _EditTimestampDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_EditTimestampDialog> createState() => _EditTimestampDialogState();
}

class _EditTimestampDialogState extends State<_EditTimestampDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.plrEditTimestamp),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'mm:ss.xx',
          hintText: context.l10n.plrTimestampHintClear,
        ),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(context.l10n.commonApply),
        ),
      ],
    );
  }
}
