import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/theme/tokens.dart';
import 'lrc_editor_model.dart';

enum LyricsEditorMode {
  raw('Plain / Raw', LucideIcons.fileText),
  lineSync('Line Sync', LucideIcons.alignLeft),
  wordSync('Word Sync', LucideIcons.sparkles);

  const LyricsEditorMode(this.label, this.icon);
  final String label;
  final IconData icon;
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
  final ScrollController _listScrollCtrl = ScrollController();

  late final Ticker _clockTicker;
  final Stopwatch _clockSw = Stopwatch()..start();
  int _lastSyncUs = 0;
  Duration _lastSyncPos = Duration.zero;
  int _liveClockMs = 0;

  OnzokuRawLyrics? _rawLyrics;
  LrcDocument _doc = const LrcDocument();
  String _initialLrc = '';
  String _initialLyricsfile = '';
  LyricsEditorMode _mode = LyricsEditorMode.lineSync;

  int _activeLineIndex = 0;
  int _activeWordIndex = 0;
  int? _editingLineId;

  bool _loading = true;
  bool _saving = false;
  bool _refetching = false;
  bool _loadingTrack = false;
  bool _dirty = false;
  String? _error;

  final Map<int, GlobalKey> _rowKeys = {};

  @override
  void initState() {
    super.initState();
    _clockTicker = createTicker(_onClockTick);
    _rawCtrl.addListener(_onRawTextChanged);
    unawaited(_loadRawLyrics());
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
    if (!pb.playing) return pb.position.inMilliseconds;
    final deltaMs = (_clockSw.elapsedMicroseconds - _lastSyncUs) / 1000.0;
    final clampedDelta = deltaMs.clamp(0.0, 400.0);
    return (_lastSyncPos.inMilliseconds + clampedDelta * pb.playbackSpeed)
        .round();
  }

  Future<void> _loadRawLyrics() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _loading = false;
        _error = 'No active server connected.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await client.getOnzokuRawLyrics(widget.trackId);
      if (!mounted) return;
      _applyLoadedPayload(raw, chooseInitialMode: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load raw lyrics: $e';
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
      _error = null;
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
      _dirty = true;
      if (_mode == LyricsEditorMode.raw) {
        _rawCtrl.text = serializeLrcDocument(target);
      }
    });
    _showSnack(
      'Shifted all timestamps by ${deltaMs >= 0 ? '+' : ''}${deltaMs}ms',
    );
  }

  void _applyCustomShift() {
    final raw = _customOffsetCtrl.text.trim();
    if (raw.isEmpty) return;
    final parsed = int.tryParse(raw.replaceAll('ms', '').trim());
    if (parsed == null) {
      _showSnack('Enter a valid integer offset in ms (e.g. +250 or -300).');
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
      _dirty = true;
      _clampSelection();
    });
    _showSnack('Timestamps stripped.');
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
      _dirty = true;
    });
  }

  void _clearLineTimestamp(int index) {
    if (index < 0 || index >= _doc.lines.length) return;
    final lines = [..._doc.lines];
    lines[index] = lines[index].copyWith(clearTime: true);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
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
        _dirty = true;
      }
    }
    _editingLineId = null;
  }

  Future<void> _editTimestampDialog(int index) async {
    final line = _doc.lines[index];
    final ctrl = TextEditingController(
      text: line.timeMs != null ? formatShortTimestamp(line.timeMs!) : '',
    );
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit timestamp'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'mm:ss.xx',
            hintText: '01:23.45 (leave blank to clear)',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (res == null || !mounted) return;
    final trimmed = res.trim();
    if (trimmed.isEmpty) {
      _clearLineTimestamp(index);
      return;
    }
    final ms = parseLrcTimestamp(trimmed);
    if (ms == null) {
      _showSnack('Invalid timestamp. Use mm:ss.xx (e.g. 01:23.45).');
      return;
    }
    final lines = [..._doc.lines];
    lines[index] = line.copyWith(timeMs: ms);
    setState(() {
      _doc = _doc.copyWith(lines: lines);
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
    final pb = ref.read(playbackProvider);
    if (pb.currentTrack?.id != widget.trackId) {
      await _playThisTrack();
    }
    final ctrl = ref.read(playbackControllerProvider);
    final clamped = ms < 0 ? 0 : ms;
    await ctrl.seek(Duration(milliseconds: clamped));
    if (!mounted) return;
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

  Future<void> _playThisTrack() async {
    if (_loadingTrack) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() => _loadingTrack = true);
    try {
      final track = await client.getSong(widget.trackId);
      if (!mounted) return;
      await ref.read(playbackControllerProvider).playTrack(track);
    } catch (e) {
      if (mounted) _showSnack('Could not start track: $e');
    } finally {
      if (mounted) setState(() => _loadingTrack = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !(_rawLyrics?.writable ?? false)) return;
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null) return;
    _commitInlineEdit();

    final LrcDocument docToSave;
    final String lrcPayload;
    if (_mode == LyricsEditorMode.raw) {
      lrcPayload = _rawCtrl.text;
      docToSave = _parseRawPreservingWords(lrcPayload);
    } else {
      docToSave = _doc;
      lrcPayload = serializeLrcDocument(docToSave);
    }

    // Send `.lyricsfile.yaml` whenever word timestamps exist; otherwise send
    // empty string so Onzoku clears any stale `.lyricsfile.yaml`.
    final String lyricsfilePayload =
        (_mode == LyricsEditorMode.wordSync || docToSave.hasWordTimestamps) &&
            docToSave.hasWordTimestamps
        ? serializeLyricsfileYaml(docToSave)
        : '';

    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    setState(() => _saving = true);
    try {
      final saved = await client.saveOnzokuLyrics(
        trackId: widget.trackId,
        lrc: lrcPayload,
        lyricsfile: lyricsfilePayload,
      );
      if (srv != null) {
        cache.invalidatePrefix(srv.id, 'lyrics::${widget.trackId}::');
      }
      await dm.clearCachedLyrics(widget.trackId);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(widget.trackId));
      _applyLoadedPayload(saved);
      _showSnack(
        lyricsfilePayload.isNotEmpty
            ? 'Saved word-synced lyrics.'
            : 'Saved lyrics.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSnack('Save failed: $e');
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _refetch() async {
    if (_refetching) return;
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv?.canOpenAdmin != true) return;
    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    setState(() => _refetching = true);
    try {
      final refreshed = await client.refetchOnzokuLyrics(widget.trackId);
      if (srv != null) {
        cache.invalidatePrefix(srv.id, 'lyrics::${widget.trackId}::');
      }
      await dm.clearCachedLyrics(widget.trackId);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(widget.trackId));
      _applyLoadedPayload(refreshed, chooseInitialMode: true);
      _showSnack('Re-fetched lyrics from providers.');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Re-fetch failed: $e');
    } finally {
      if (mounted) setState(() => _refetching = false);
    }
  }

  void _revert() {
    if (_rawLyrics == null) return;
    _commitInlineEdit();
    _applyLoadedPayload(
      _rawLyrics!.copyWith(lrc: _initialLrc, lyricsfile: _initialLyricsfile),
    );
    _showSnack('Reverted unsaved changes.');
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
      unawaited(ref.read(playbackControllerProvider).togglePlayPause());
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

  String _prettySource(String raw) {
    final s = raw.trim();
    if (s.isEmpty || s == 'none') return 'Empty';
    if (s == 'sidecar' ||
        s == 'stored:sidecar' ||
        s.startsWith('stored:sidecar:')) {
      return 'Saved lyrics file';
    }
    if (s == 'embedded' ||
        s == 'stored:embedded' ||
        s.startsWith('stored:')) {
      return 'Embedded tags';
    }
    if (s == 'lrclib') return 'LRCLIB';
    if (s == 'lrc.red') return 'LRC.Red';
    if (s == 'netease') return 'NetEase';
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pb = ref.watch(playbackProvider);
    final isThisTrack = pb.currentTrack?.id == widget.trackId;
    final writable = _rawLyrics?.writable ?? false;
    final canRefetch = ref.watch(activeServerProvider)?.canOpenAdmin == true;

    ref.listen<Duration>(
      playbackProvider.select((s) => s.position),
      (_, nextPos) {
        if (ref.read(playbackProvider).currentTrack?.id == widget.trackId) {
          _lastSyncUs = _clockSw.elapsedMicroseconds;
          _lastSyncPos = nextPos;
          if (!ref.read(playbackProvider).playing && mounted) {
            setState(() => _liveClockMs = nextPos.inMilliseconds);
          }
        }
      },
    );
    _syncClockTicker(isThisTrack, pb.playing, pb.position);

    final title = (_rawLyrics?.title.isNotEmpty ?? false)
        ? _rawLyrics!.title
        : (isThisTrack ? pb.currentTrack!.title : 'Synced Lyrics Editor');
    final artist = (_rawLyrics?.artist.isNotEmpty ?? false)
        ? _rawLyrics!.artist
        : (isThisTrack ? pb.currentTrack!.artist : '');

    final isCompact = MediaQuery.sizeOf(context).width < 720;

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
          tooltip: 'Back',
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
              _SourcePill(
                label: _prettySource(_rawLyrics!.source),
                color: c.dim,
                borderColor: c.line,
              ),
              if (_doc.hasWordTimestamps) ...[
                const SizedBox(width: 6),
                _SourcePill(
                  label: 'Word Sync',
                  color: c.accent,
                  borderColor: c.accentLine,
                ),
              ],
              if (!writable) ...[
                const SizedBox(width: 6),
                _SourcePill(
                  label: 'Read-only',
                  color: c.warn,
                  borderColor: c.warn.withValues(alpha: 0.4),
                ),
              ],
            ],
          ],
        ),
        actions: [
          if (!_loading) ...[
            if (canRefetch) ...[
              if (isCompact)
                IconButton(
                  tooltip: 'Re-fetch lyrics',
                  onPressed: _refetching ? null : () => unawaited(_refetch()),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                )
              else
                OutlinedButton.icon(
                  onPressed: _refetching ? null : () => unawaited(_refetch()),
                  icon: _refetching
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.refreshCw, size: 14),
                  label: const Text('Re-fetch'),
                ),
              const SizedBox(width: 6),
            ],
            if (isCompact)
              IconButton(
                tooltip: 'Revert changes',
                onPressed: _dirty ? _revert : null,
                icon: const Icon(LucideIcons.rotateCcw, size: 16),
              )
            else
              OutlinedButton.icon(
                onPressed: _dirty ? _revert : null,
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: const Text('Revert'),
              ),
            const SizedBox(width: 6),
            FilledButton.icon(
              onPressed: (writable && !_saving) ? () => unawaited(_save()) : null,
              icon: _saving
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.save, size: 14),
              label: Text(_saving ? 'Saving...' : 'Save'),
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      body: Focus(
        focusNode: _editorFocus,
        onKeyEvent: _handleKeyEvent,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _buildErrorState(c)
            : Column(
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
                              'Read-only mode: this track or account cannot write sidecar lyrics on the server.',
                              style: TextStyle(fontSize: 12.5, color: c.dim),
                            ),
                          ),
                        ],
                      ),
                    ),
                  _buildTransportBar(c, pb, isThisTrack),
                  _buildGlobalOffsetBar(c),
                  _buildModeBar(c),
                  Expanded(
                    child: switch (_mode) {
                      LyricsEditorMode.raw => _buildRawEditor(c),
                      LyricsEditorMode.lineSync => _buildLineSyncList(c),
                      LyricsEditorMode.wordSync => _buildWordSyncList(c),
                    },
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildErrorState(AppColors c) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.alertCircle, size: 36, color: c.err),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Unknown error',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.text, fontSize: 14),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => unawaited(_loadRawLyrics()),
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransportBar(AppColors c, PlaybackState pb, bool isThisTrack) {
    final posMs = isThisTrack ? _liveClockMs : 0;
    final durMs = isThisTrack ? pb.duration.inMilliseconds : 0;
    final sliderMax = durMs > 0 ? durMs.toDouble() : 1.0;
    final sliderVal = posMs.toDouble().clamp(0.0, sliderMax).toDouble();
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
                    'This track is not currently loaded in the player.',
                    style: TextStyle(fontSize: 12.5, color: c.dim),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _loadingTrack
                      ? null
                      : () => unawaited(_playThisTrack()),
                  icon: _loadingTrack
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.play, size: 14),
                  label: const Text('Play this track'),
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
                  onPressed: () => unawaited(_nudgePlayback(-5000)),
                ),
                _MiniButton(
                  label: '-1s',
                  onPressed: () => unawaited(_nudgePlayback(-1000)),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 34),
                  ),
                  onPressed: () => unawaited(
                    ref.read(playbackControllerProvider).togglePlayPause(),
                  ),
                  icon: Icon(
                    pb.playing ? LucideIcons.pause : LucideIcons.play,
                    size: 14,
                  ),
                  label: Text(pb.playing ? 'Pause' : 'Play'),
                ),
                _MiniButton(
                  label: '+1s',
                  onPressed: () => unawaited(_nudgePlayback(1000)),
                ),
                _MiniButton(
                  label: '+5s',
                  onPressed: () => unawaited(_nudgePlayback(5000)),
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
                    '${formatShortTimestamp(posMs)} / ${formatShortTimestamp(durMs)}',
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
                  ChoiceChip(
                    label: Text(
                      '${rate == 1.0 ? '1.0' : rate}×',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: (speed - rate).abs() < 0.02,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => unawaited(
                      ref
                          .read(playbackControllerProvider)
                          .setPlaybackSpeed(rate),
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
                onChanged: durMs > 0
                    ? (v) => unawaited(_seekToMs(v.round()))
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
            'Shift all:',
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
            child: const Text('Apply shift', style: TextStyle(fontSize: 12)),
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
                            m.label,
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
              label: const Text('Strip timestamps'),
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
                  label: const Text('Stamp current time & next (Space)'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _insertLineBelow(
                    _doc.lines.isEmpty ? -1 : _activeLineIndex,
                  ),
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text('Add line'),
                ),
                Text(
                  'Space/Enter: Stamp · ↑/↓: Select · Shift+Space: Play',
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
                  label: const Text('Stamp word & next (Space)'),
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
                  tooltip: 'Clear word timestamp',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(LucideIcons.x, size: 14, color: c.dim),
                  onPressed: _clearActiveWordTimestamp,
                ),
                Text(
                  'Space/Enter: Stamp word · ←/→/↑/↓: Move',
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
            hintText:
                'Paste plain lyrics or .lrc timestamps here...\n[00:12.34] First line of lyrics',
            hintStyle: TextStyle(color: c.faint),
          ),
        ),
      ),
    );
  }

  Widget _buildLineSyncList(AppColors c) {
    if (_doc.lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.micOff, size: 32, color: c.dim),
            const SizedBox(height: 10),
            Text(
              'No lyrics lines yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Paste lyrics in Plain / Raw mode or add a line below.',
              style: TextStyle(fontSize: 12.5, color: c.dim),
            ),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: () => _insertLineBelow(-1),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Add first line'),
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
              tooltip: 'Play from here',
              visualDensity: VisualDensity.compact,
              onPressed: line.timeMs == null
                  ? null
                  : () => unawaited(
                      _seekToMs(line.timeMs!, startPlaying: true),
                    ),
              icon: Icon(
                LucideIcons.play,
                size: 14,
                color: line.timeMs != null ? c.text : c.faint,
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
                    style: TextStyle(fontSize: 14, color: c.text),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) {
                      setState(_commitInlineEdit);
                      _editorFocus.requestFocus();
                    },
                    onTapOutside: (_) {
                      setState(_commitInlineEdit);
                    },
                  )
                : Text(
                    line.text.isEmpty ? '(empty line)' : line.text,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isActive
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: line.text.isEmpty ? c.faint : c.text,
                    ),
                  );
            final actionButtons = <Widget>[
              IconButton(
                tooltip: 'Edit text',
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
              IconButton(
                tooltip: 'Clear timestamp',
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
                tooltip: 'Insert line below',
                visualDensity: VisualDensity.compact,
                onPressed: () => _insertLineBelow(idx),
                icon: Icon(LucideIcons.plus, size: 14, color: c.dim),
              ),
              IconButton(
                tooltip: 'Delete line',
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

  Widget _buildWordSyncList(AppColors c) {
    if (_doc.lines.isEmpty) {
      return Center(
        child: Text(
          'Add lyrics in Plain / Raw or Line Sync mode first.',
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
                tooltip: 'Play line',
                visualDensity: VisualDensity.compact,
                onPressed: line.timeMs == null
                    ? null
                    : () => unawaited(
                        _seekToMs(line.timeMs!, startPlaying: true),
                      ),
                icon: Icon(
                  LucideIcons.play,
                  size: 13,
                  color: line.timeMs != null ? c.text : c.faint,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: line.words.isEmpty
                    ? Text(
                        line.text.isEmpty ? '(empty line)' : line.text,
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
                              onDoubleTap: line.words[wIdx].startMs == null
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
