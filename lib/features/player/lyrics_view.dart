import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

Future<void> showLyricsOptionsDialog(
  BuildContext context,
  WidgetRef ref, {
  required String trackId,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _LyricsOptionsDialog(trackId: trackId),
  );
}

class _LyricsOptionsDialog extends ConsumerStatefulWidget {
  const _LyricsOptionsDialog({required this.trackId});

  final String trackId;

  @override
  ConsumerState<_LyricsOptionsDialog> createState() =>
      _LyricsOptionsDialogState();
}

class _LyricsOptionsDialogState extends ConsumerState<_LyricsOptionsDialog> {
  bool _refetching = false;
  String? _statusMsg;
  bool _statusIsError = false;

  Future<void> _refetch() async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null || !srv.isOnzoku || _refetching) return;
    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    setState(() {
      _refetching = true;
      _statusMsg = null;
      _statusIsError = false;
    });
    try {
      await client.refetchOnzokuLyrics(widget.trackId);
      cache.invalidatePrefix(srv.id, 'lyrics::${widget.trackId}::');
      await dm.clearCachedLyrics(widget.trackId);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(widget.trackId));
      setState(() {
        _refetching = false;
        _statusMsg = context.l10n.plrLyricsRefetchedFromServer;
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _refetching = false;
        _statusMsg = context.l10n.plrRefetchFailed('$e');
        _statusIsError = true;
      });
    }
  }

  void _openEditor() {
    final router = GoRouter.maybeOf(context);
    Navigator.of(context).pop();
    router?.push('/lyrics-editor/${Uri.encodeComponent(widget.trackId)}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final offsetMs = ref.watch(lyricsTimingOffsetProvider);
    final sel = ref.watch(lyricsSelectionProvider);
    final srv = ref.watch(activeServerProvider);
    final isOnzoku = srv?.isOnzoku ?? false;
    final isLocalEditable = (srv?.isLocal ?? false) && !kIsWeb;
    final canEditLyrics = isOnzoku || isLocalEditable;
    final entries =
        ref.watch(trackLyricsProvider(widget.trackId)).asData?.value ??
        const [];
    final activeEntry = selectPreferredLyrics(
      entries,
      preferredLang: sel.lang,
      preferredKind: sel.kind,
      preferredSource: sel.source,
    );

    final compactBtnStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );

    final offsetReadout = TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: offsetMs == 0
          ? null
          : () => ref.read(lyricsTimingOffsetProvider.notifier).reset(),
      child: Text(
        '${offsetMs >= 0 ? '+' : ''}${offsetMs}ms',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          color: offsetMs == 0 ? c.dim : c.accent,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final minus1sBtn = OutlinedButton(
      style: compactBtnStyle,
      onPressed: () =>
          ref.read(lyricsTimingOffsetProvider.notifier).adjust(-1000),
      child: const Text('-1s', style: TextStyle(fontSize: 12)),
    );
    final minus100Btn = OutlinedButton(
      style: compactBtnStyle,
      onPressed: () =>
          ref.read(lyricsTimingOffsetProvider.notifier).adjust(-100),
      child: const Text('-100ms', style: TextStyle(fontSize: 12)),
    );
    final plus100Btn = OutlinedButton(
      style: compactBtnStyle,
      onPressed: () =>
          ref.read(lyricsTimingOffsetProvider.notifier).adjust(100),
      child: const Text('+100ms', style: TextStyle(fontSize: 12)),
    );
    final plus1sBtn = OutlinedButton(
      style: compactBtnStyle,
      onPressed: () =>
          ref.read(lyricsTimingOffsetProvider.notifier).adjust(1000),
      child: const Text('+1s', style: TextStyle(fontSize: 12)),
    );

    return AlertDialog(
      backgroundColor: c.elevated,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(context.l10n.lyricsOptions),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.lyricsTimingOffset,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.dim,
                      ),
                    ),
                  ),
                  if (offsetMs != 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      context.l10n.lyricsTapToReset,
                      style: TextStyle(fontSize: 11, color: c.faint),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              if (math.min(380.0, MediaQuery.sizeOf(context).width - 80.0) >= 300)
                Row(
                  children: [
                    minus1sBtn,
                    const SizedBox(width: 4),
                    minus100Btn,
                    Expanded(child: Center(child: offsetReadout)),
                    plus100Btn,
                    const SizedBox(width: 4),
                    plus1sBtn,
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: offsetReadout),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        minus1sBtn,
                        minus100Btn,
                        plus100Btn,
                        plus1sBtn,
                      ],
                    ),
                  ],
                ),
            if (entries.length > 1 && activeEntry != null) ...[
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                context.l10n.lyricsTrack,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.dim,
                ),
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final rawIdx = entries.indexOf(activeEntry);
                  final activeIdx = rawIdx >= 0 ? rawIdx : 0;
                  return DropdownButtonFormField<int>(
                    key: ValueKey('lyrics-track-$activeIdx-${entries.length}'),
                    initialValue: activeIdx,
                    dropdownColor: c.elevated,
                    items: [
                      for (var i = 0; i < entries.length; i++)
                        DropdownMenuItem<int>(
                          value: i,
                          child: Text(entries[i].selectorLabel),
                        ),
                    ],
                    onChanged: (idx) {
                      if (idx == null || idx < 0 || idx >= entries.length) {
                        return;
                      }
                      final v = entries[idx];
                      ref.read(lyricsSelectionProvider.notifier).select(
                            lang: v.lang,
                            kind: v.kind,
                            source: v.source,
                          );
                    },
                  );
                },
              ),
            ],
            const SizedBox(height: AppTokens.spaceMd),
            Divider(height: 1, color: c.line),
            const SizedBox(height: AppTokens.spaceMd),
            FilledButton.tonalIcon(
              onPressed: canEditLyrics ? _openEditor : null,
              icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
              label: Text(context.l10n.lyricsOpenSyncedEditor),
            ),
            if (!canEditLyrics) ...[
              const SizedBox(height: 6),
              Text(
                context.l10n.plrLyricsEditorServerRequired,
                style: TextStyle(fontSize: 11.5, color: c.dim),
              ),
            ],
            if (isOnzoku) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _refetching ? null : () => unawaited(_refetch()),
                icon: _refetching
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.refreshCw, size: 14),
                label: Text(
                  _refetching
                      ? context.l10n.plrRefetching
                      : context.l10n.plrRefetchLyrics,
                ),
              ),
            ],
            if (_statusMsg != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMsg!,
                style: TextStyle(
                  fontSize: 12,
                  color: _statusIsError ? c.err : c.ok,
                ),
              ),
            ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonDone),
        ),
      ],
    );
  }
}

/// Formats a single lyric line (or bilingual pair) as a shareable quote:
/// `"<line>"\n— <Title>, <Artist>`.
String formatLyricQuote(
  String lineText, {
  required String title,
  required String artist,
}) {
  final cleaned = lineText.trim();
  final t = title.trim();
  final a = artist.trim();
  if (cleaned.isEmpty) return '';
  if (t.isNotEmpty && a.isNotEmpty) {
    return '"$cleaned"\n— $t, $a';
  }
  if (t.isNotEmpty) {
    return '"$cleaned"\n— $t';
  }
  if (a.isNotEmpty) {
    return '"$cleaned"\n— $a';
  }
  return '"$cleaned"';
}

/// Joins all lines of [prep] into plain text suitable for copying to clipboard.
String formatFullLyricsText(
  PreparedLyrics prep, {
  bool includeSecondary = true,
}) {
  final out = <String>[];
  for (final line in prep.lines) {
    final primary = _plainTextForPreparedLine(line).trim();
    if (primary.isNotEmpty) {
      out.add(primary);
    }
    if (includeSecondary && line.hasSecondaryLines) {
      for (final sec in line.secondaryLines) {
        final s = sec.trim();
        if (s.isNotEmpty) out.add(s);
      }
    }
  }
  return out.join('\n');
}

enum LyricsDisplayStyle { scrolling, spotlight, caption }

class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({
    super.key,
    this.hideToolbar = false,
    this.fullscreen = false,
    this.displayStyle = LyricsDisplayStyle.scrolling,
    this.textAlign,
    this.karaoke = true,
    this.fontScale = 1.0,
    this.edgeFade = false,
    this.readOnly = false,
    this.onTap,
    @visibleForTesting this.clockUs,
  });

  final bool hideToolbar;
  final bool fullscreen;
  final LyricsDisplayStyle displayStyle;
  final TextAlign? textAlign;
  final bool karaoke;
  final double fontScale;
  final bool edgeFade;
  final bool readOnly;
  final VoidCallback? onTap;
  final int Function()? clockUs;

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<int> _focusIndexNotifier = ValueNotifier<int>(-1);

  String _trackId = '';
  bool _autoScroll = true;
  Timer? _scrollResumeTimer;
  int _lastFocusIndex = -2;
  int _currentFocusIndex = -1;
  final Map<int, GlobalKey> _lineKeys = {};
  final Map<int, ValueNotifier<LineTickState?>> _lineNotifiers = {};

  List<StructuredLyrics>? _cachedEntries;
  String? _cachedSelLang;
  String? _cachedSelKind;
  String? _cachedSelSource;
  StructuredLyrics? _cachedEntry;
  PreparedLyrics? _cachedPrep;
  final Stopwatch _syncClock = Stopwatch()..start();
  int _lastPlayingSyncUs = 0;
  Duration _lastPlayingSyncPos = Duration.zero;
  bool _wasPlaying = false;
  bool _wasBuffering = false;

  int _nowUs() => widget.clockUs?.call() ?? _syncClock.elapsedMicroseconds;

  final List<ValueNotifier<LineTickState?>> _pendingDisposeNotifiers = [];
  bool _refetchConfirmArmed = false;
  bool _refetchingLyrics = false;
  Timer? _refetchConfirmTimer;
  int? _pendingCenterIndex;
  bool _seeking = false;
  int? _queuedSeekMs;
  bool _showSecondaryLines = true;

  Future<void> _copyToClipboard(
    String text, {
    required String confirmation,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    AppHaptics.selection();
    await Clipboard.setData(ClipboardData(text: trimmed));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(confirmation)));
  }

  String _copyableTextForLine(PreparedLine line) {
    final primary = _plainTextForPreparedLine(line).trim();
    if (!_showSecondaryLines || !line.hasSecondaryLines) return primary;
    final parts = <String>[
      if (primary.isNotEmpty) primary,
      for (final s in line.secondaryLines)
        if (s.trim().isNotEmpty) s.trim(),
    ];
    return parts.join('\n');
  }

  Future<void> _showLineCopyMenu(
    BuildContext context, {
    required PreparedLine line,
    required Track track,
    required Offset globalPosition,
  }) async {
    final lineText = _copyableTextForLine(line);
    if (lineText.isEmpty) return;
    AppHaptics.selection();
    final overlay =
        Overlay.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    final size = overlay?.size ?? MediaQuery.sizeOf(context);
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
        Offset.zero & size,
      ),
      items: [
        PopupMenuItem<String>(
          value: 'copy_line',
          child: Row(
            children: [
              const Icon(LucideIcons.copy, size: 15),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  context.l10n.lyricsCopyLine,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'copy_quote',
          child: Row(
            children: [
              const Icon(LucideIcons.quote, size: 15),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  context.l10n.lyricsCopyQuote,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (!mounted || !context.mounted || selected == null) return;
    if (selected == 'copy_line') {
      await _copyToClipboard(
        lineText,
        confirmation: context.l10n.plrLyricLineCopied,
      );
    } else if (selected == 'copy_quote') {
      final quote = formatLyricQuote(
        lineText,
        title: track.title,
        artist: track.formattedArtist,
      );
      await _copyToClipboard(
        quote,
        confirmation: context.l10n.plrLyricQuoteCopied,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scrollResumeTimer?.cancel();
    _refetchConfirmTimer?.cancel();
    _scrollCtrl.dispose();
    _focusIndexNotifier.dispose();
    for (final n in _lineNotifiers.values) {
      n.dispose();
    }
    _lineNotifiers.clear();
    _drainPendingNotifiers();
    super.dispose();
  }

  void _drainPendingNotifiers() {
    if (_pendingDisposeNotifiers.isEmpty) return;
    for (final n in _pendingDisposeNotifiers) {
      n.dispose();
    }
    _pendingDisposeNotifiers.clear();
  }

  void _clearLineNotifiers() {
    if (_lineNotifiers.isEmpty) return;
    final wasEmpty = _pendingDisposeNotifiers.isEmpty;
    _pendingDisposeNotifiers.addAll(_lineNotifiers.values);
    _lineNotifiers.clear();
    if (wasEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _drainPendingNotifiers();
      });
    }
  }

  (StructuredLyrics?, PreparedLyrics?) _selectAndPrepare(
    List<StructuredLyrics> entries, {
    required String? lang,
    required String? kind,
    required String? source,
  }) {
    if (identical(_cachedEntries, entries) &&
        _cachedSelLang == lang &&
        _cachedSelKind == kind &&
        _cachedSelSource == source &&
        _cachedEntry != null &&
        _cachedPrep != null) {
      return (_cachedEntry, _cachedPrep);
    }
    final entry = selectPreferredLyrics(
      entries,
      preferredLang: lang,
      preferredKind: kind,
      preferredSource: source,
    );
    _cachedEntries = entries;
    _cachedSelLang = lang;
    _cachedSelKind = kind;
    _cachedSelSource = source;
    if (entry == null) {
      if (_cachedEntry != null) {
        _lineKeys.clear();
        _clearLineNotifiers();
        _lastFocusIndex = -2;
      }
      _cachedEntry = null;
      _cachedPrep = null;
      return (null, null);
    }
    if (!identical(_cachedEntry, entry) || _cachedPrep == null) {
      if (_cachedEntry != null && !identical(_cachedEntry, entry)) {
        _lineKeys.clear();
        _clearLineNotifiers();
        _lastFocusIndex = -2;
      }
      _cachedEntry = entry;
      _cachedPrep = prepareLyrics(entry);
    }
    return (_cachedEntry, _cachedPrep);
  }

  void _clearLyricsCache() {
    _cachedEntries = null;
    _cachedSelLang = null;
    _cachedSelKind = null;
    _cachedSelSource = null;
    _cachedEntry = null;
    _cachedPrep = null;
  }

  ValueNotifier<LineTickState?> _notifierForLine(int idx, LineTickState? init) {
    return _lineNotifiers.putIfAbsent(idx, () => ValueNotifier(init));
  }

  void _onTick(Duration _) {
    if (!mounted) return;
    _recomputeSnapshot(fromTicker: true);
  }

  void _syncTickerState(bool playing, LyricsMode mode) {
    final shouldTick =
        playing && (mode == LyricsMode.word || mode == LyricsMode.line);
    if (shouldTick && !_ticker.isActive) {
      _lastPlayingSyncUs = _nowUs();
      _lastPlayingSyncPos = ref.read(playbackProvider).position;
      _ticker.start();
    } else if (!shouldTick && _ticker.isActive) {
      _ticker.stop();
    }
    _wasPlaying = playing;
  }

  double _interpolatedPositionMs() {
    final pb = ref.read(playbackProvider);
    if (!pb.playing || pb.buffering) {
      return pb.position.inMicroseconds / 1000.0;
    }
    final deltaMs = (_nowUs() - _lastPlayingSyncUs) / 1000.0;
    final clampedDelta = deltaMs.clamp(0.0, 1200.0);
    return _lastPlayingSyncPos.inMicroseconds / 1000.0 +
        clampedDelta * pb.playbackSpeed;
  }

  void _recomputeSnapshot({bool fromTicker = false}) {
    final entry = _cachedEntry;
    final prep = _cachedPrep;
    if (entry == null || prep == null) return;

    final pb = ref.read(playbackProvider);
    final manualOffsetMs = ref.read(lyricsTimingOffsetProvider);
    final posMs = fromTicker
        ? _interpolatedPositionMs()
        : pb.position.inMicroseconds / 1000.0;
    final snap = evaluateLyricsTick(
      prep,
      entry,
      posMs,
      manualOffsetMs: manualOffsetMs,
    );

    if (!mounted) return;
    for (var i = 0; i < snap.lines.length; i++) {
      final n = _lineNotifiers[i];
      if (n == null) continue;
      final nextState = snap.lines[i];
      if (!_lineTickEquals(n.value, nextState)) {
        n.value = nextState;
      }
    }

    _currentFocusIndex = snap.focusIndex;
    if (_focusIndexNotifier.value != snap.focusIndex) {
      _focusIndexNotifier.value = snap.focusIndex;
    }

    if (snap.focusIndex != _lastFocusIndex) {
      _lastFocusIndex = snap.focusIndex;
      if (_autoScroll &&
          widget.displayStyle == LyricsDisplayStyle.scrolling &&
          snap.focusIndex >= 0) {
        _centerLine(snap.focusIndex);
      }
    }
  }

  void _centerLine(int index) {
    final alreadyScheduled = _pendingCenterIndex != null;
    _pendingCenterIndex = index;
    if (alreadyScheduled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final targetIndex = _pendingCenterIndex;
      _pendingCenterIndex = null;
      if (targetIndex == null || !mounted || !_scrollCtrl.hasClients) return;
      final ctx = _lineKeys[targetIndex]?.currentContext;
      if (ctx == null) return;
      final box = ctx.findRenderObject();
      if (box is! RenderBox || !box.attached) return;
      final viewport = RenderAbstractViewport.of(box);
      final targetOffset = viewport.getOffsetToReveal(box, 0.5).offset;
      final clamped = targetOffset.clamp(
        _scrollCtrl.position.minScrollExtent,
        _scrollCtrl.position.maxScrollExtent,
      );
      if ((_scrollCtrl.offset - clamped).abs() < 1.0) return;
      unawaited(
        _scrollCtrl.animateTo(
          clamped,
          duration: const Duration(milliseconds: kLyricsScrollMs),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  void _pauseAutoScrollTemporarily() {
    if (_autoScroll) {
      setState(() => _autoScroll = false);
    }
    _scrollResumeTimer?.cancel();
    _scrollResumeTimer = Timer(
      const Duration(milliseconds: kLyricsScrollResumeMs),
      () {
        if (!mounted) return;
        setState(() => _autoScroll = true);
        if (_lastFocusIndex >= 0) _centerLine(_lastFocusIndex);
      },
    );
  }

  Future<void> _onTapInlineRefetch(String trackId) async {
    if (_refetchingLyrics) return;
    if (!_refetchConfirmArmed) {
      AppHaptics.selection();
      _refetchConfirmTimer?.cancel();
      setState(() => _refetchConfirmArmed = true);
      _refetchConfirmTimer = Timer(const Duration(seconds: 4), () {
        if (mounted && _refetchConfirmArmed) {
          setState(() => _refetchConfirmArmed = false);
        }
      });
      return;
    }
    _refetchConfirmTimer?.cancel();
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null || !srv.isOnzoku) return;
    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    AppHaptics.light();
    setState(() {
      _refetchConfirmArmed = false;
      _refetchingLyrics = true;
    });
    try {
      await client.refetchOnzokuLyrics(trackId);
      cache.invalidatePrefix(srv.id, 'lyrics::$trackId::');
      await dm.clearCachedLyrics(trackId);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(trackId));
      _clearLyricsCache();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.l10n.plrRefetchFailed('$e'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _refetchingLyrics = false);
      }
    }
  }

  Future<void> _seekToMs(int ms) async {
    AppHaptics.selection();
    if (_seeking) {
      _queuedSeekMs = ms;
      return;
    }
    _seeking = true;
    try {
      var targetMs = ms;
      while (mounted) {
        _queuedSeekMs = null;
        final ctrl = ref.read(playbackControllerProvider);
        final wasPlaying = ref.read(playbackProvider).playing;
        await ctrl.seek(Duration(milliseconds: targetMs));
        if (!mounted) return;
        if (!wasPlaying && !ref.read(playbackProvider).playing) {
          await ctrl.togglePlayPause();
          if (!mounted) return;
        }
        final queued = _queuedSeekMs;
        if (queued == null) break;
        targetMs = queued;
      }
      if (!mounted) return;
      _lastPlayingSyncUs = _nowUs();
      _lastPlayingSyncPos = ref.read(playbackProvider).position;
      _recomputeSnapshot(fromTicker: false);
    } finally {
      _seeking = false;
    }
  }

  Widget _wrapWithOnTap(Widget child) {
    final onTap = widget.onTap;
    if (onTap == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }

  Alignment _alignmentForTextAlign(TextAlign align) => switch (align) {
        TextAlign.center => Alignment.center,
        TextAlign.right => Alignment.centerRight,
        _ => Alignment.centerLeft,
      };

  CrossAxisAlignment _crossAxisForTextAlign(TextAlign align) => switch (align) {
        TextAlign.center => CrossAxisAlignment.center,
        TextAlign.right => CrossAxisAlignment.end,
        _ => CrossAxisAlignment.start,
      };

  Widget _buildCompactStatus(
    BuildContext context, {
    required String spotlightText,
    required String? captionText,
  }) {
    final c = context.colors;
    if (widget.displayStyle == LyricsDisplayStyle.caption) {
      if (captionText == null || captionText.isEmpty) {
        return _wrapWithOnTap(const SizedBox.shrink());
      }
      final align = widget.textAlign ?? TextAlign.center;
      return _wrapWithOnTap(
        ClipRect(
          child: Align(
            alignment: _alignmentForTextAlign(align),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: _alignmentForTextAlign(align),
                child: Text(
                  captionText,
                  textAlign: align,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13 * widget.fontScale.clamp(0.7, 1.5),
                    fontWeight: FontWeight.w500,
                    color: c.text.withValues(alpha: 0.36),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final align = widget.textAlign ?? TextAlign.center;
    return _wrapWithOnTap(
      ClipRect(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: _alignmentForTextAlign(align),
              child: Text(
                spotlightText,
                textAlign: align,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5 * widget.fontScale.clamp(0.7, 1.5),
                  fontWeight: FontWeight.w500,
                  color: c.text.withValues(alpha: 0.42),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpotlightView(
    BuildContext context, {
    required PreparedLyrics prep,
    required LyricsTickSnapshot snap,
  }) {
    final c = context.colors;
    final align = widget.textAlign ?? TextAlign.center;
    final alignGeom = _alignmentForTextAlign(align);
    final crossAxis = _crossAxisForTextAlign(align);
    final isUnsynced = prep.mode == LyricsMode.unsynced;
    final scale = widget.fontScale.clamp(0.7, 1.5);
    final seekCallback = widget.onTap != null ? null : _seekToMs;

    return _wrapWithOnTap(
      ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final h = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : 160.0;
            final w = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 400.0;
            final uiScale = AppScale.of(context);
            final horizPad = (w * 0.04).clamp(8.0, 18.0);
            final vertPad = (h * 0.06).clamp(4.0, 12.0);
            final contentWidth = math.max(1.0, w - horizPad * 2);

            final rawActive = (h * 0.18).clamp(13.0, 26.0) * uiScale * scale;
            final activeFontSize =
                rawActive.clamp(11.0, (h * 0.34).clamp(13.0, 42.0));
            final neighborFontSize =
                (activeFontSize * 0.74).clamp(9.5, activeFontSize - 1.0);
            final gap = (h * 0.04).clamp(2.0, 8.0);
            final neighborMaxLines = h < 110 ? 1 : 2;
            final activeMaxLines = h < 95 ? 1 : 2;

            return ValueListenableBuilder<int>(
              valueListenable: _focusIndexNotifier,
              builder: (context, _, _) {
                final focusIdx = _currentFocusIndex;
                final lineCount = prep.lines.length;
                if (lineCount == 0) {
                  return _buildCompactStatus(
                    context,
                    spotlightText: prep.instrumental
                        ? '♪ ${context.l10n.lyricsInstrumental}'
                        : context.l10n.plrNoLyricsShort,
                    captionText: prep.instrumental ? '♪' : null,
                  );
                }

                final int? prevIdx;
                final int? activeIdx;
                final int? nextIdx;
                final int switchKey;

                if (isUnsynced) {
                  prevIdx = null;
                  activeIdx = 0;
                  nextIdx = lineCount > 1 ? 1 : null;
                  switchKey = -100;
                } else if (focusIdx < 0) {
                  prevIdx = null;
                  activeIdx = null;
                  nextIdx = 0;
                  switchKey = -1;
                } else {
                  prevIdx = focusIdx > 0 ? focusIdx - 1 : null;
                  activeIdx = focusIdx < lineCount ? focusIdx : null;
                  nextIdx = focusIdx + 1 < lineCount ? focusIdx + 1 : null;
                  switchKey = focusIdx;
                }

                Widget buildNeighborLine(int idx, double opacity) {
                  final line = prep.lines[idx];
                  final text = _plainTextForPreparedLine(line);
                  final child = AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: opacity,
                    child: Text(
                      text.isEmpty ? '♪' : text,
                      textAlign: align,
                      maxLines: neighborMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: neighborFontSize,
                        height: 1.28,
                        fontWeight: FontWeight.w500,
                        color: c.text,
                      ),
                    ),
                  );
                  if (seekCallback != null &&
                      !isUnsynced &&
                      line.start != null) {
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => seekCallback(line.start!),
                      child: child,
                    );
                  }
                  return child;
                }

                Widget buildActiveLine() {
                  if (activeIdx == null) {
                    return Text(
                      '♪',
                      textAlign: align,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: activeFontSize,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: c.text.withValues(alpha: 0.45),
                      ),
                    );
                  }
                  final line = prep.lines[activeIdx];
                  final initialState =
                      activeIdx < snap.lines.length ? snap.lines[activeIdx] : null;
                  return ValueListenableBuilder<LineTickState?>(
                    valueListenable: _notifierForLine(activeIdx, initialState),
                    builder: (_, lineState, _) {
                      final col = line.columns.first;
                      final cueStates =
                          lineState != null && lineState.cueStates.isNotEmpty
                              ? lineState.cueStates.first
                              : const <CueTickState>[];
                      final primaryCol = _LyricColumnWidget(
                        column: col,
                        cueStates: cueStates,
                        isActiveLine: !isUnsynced,
                        isPastLine: false,
                        isIdleColumn: false,
                        isBg: line.isBg,
                        isInstrumental:
                            line.type.toLowerCase() == 'instrumental',
                        isUnsynced: isUnsynced,
                        fullscreen: widget.fullscreen,
                        karaoke: widget.karaoke,
                        fontScale: scale,
                        fontSizeOverride: activeFontSize,
                        maxLines: activeMaxLines,
                        textAlign: align,
                        fallbackStartMs: line.start,
                        onSeekMs: seekCallback,
                      );
                      if (!_showSecondaryLines || !line.hasSecondaryLines) {
                        return primaryCol;
                      }
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: crossAxis,
                        children: [
                          primaryCol,
                          const SizedBox(height: 2),
                          Text(
                            line.secondaryLines.first,
                            textAlign: align,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (activeFontSize * 0.68).clamp(10.0, 24.0),
                              height: 1.25,
                              fontWeight: FontWeight.w500,
                              color: c.text.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                }

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizPad,
                    vertical: vertPad,
                  ),
                  child: Align(
                    alignment: alignGeom,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: alignGeom,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: contentWidth),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: Column(
                            key: ValueKey<int>(switchKey),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: crossAxis,
                            children: [
                              if (prevIdx != null) ...[
                                buildNeighborLine(prevIdx, 0.42),
                                SizedBox(height: gap),
                              ],
                              buildActiveLine(),
                              if (nextIdx != null) ...[
                                SizedBox(height: gap),
                                buildNeighborLine(nextIdx, 0.48),
                              ],
                              if (isUnsynced && lineCount > 2) ...[
                                SizedBox(height: gap),
                                buildNeighborLine(2, 0.36),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildCaptionView(
    BuildContext context, {
    required PreparedLyrics prep,
    required LyricsTickSnapshot snap,
  }) {
    final c = context.colors;
    final align = widget.textAlign ?? TextAlign.center;
    final alignGeom = _alignmentForTextAlign(align);
    final isUnsynced = prep.mode == LyricsMode.unsynced;
    final scale = widget.fontScale.clamp(0.7, 1.5);
    final seekCallback = widget.onTap != null ? null : _seekToMs;

    return _wrapWithOnTap(
      ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final h = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : 70.0;
            final w = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 400.0;
            final uiScale = AppScale.of(context);
            final horizPad = (w * 0.04).clamp(8.0, 18.0);
            final vertPad = (h * 0.06).clamp(2.0, 10.0);
            final contentWidth = math.max(1.0, w - horizPad * 2);

            final rawFont = (h * 0.30).clamp(13.0, 28.0) * uiScale * scale;
            final activeFontSize =
                rawFont.clamp(11.0, (h * 0.52).clamp(13.0, 44.0));

            return ValueListenableBuilder<int>(
              valueListenable: _focusIndexNotifier,
              builder: (context, _, _) {
                final focusIdx = _currentFocusIndex;
                final lineCount = prep.lines.length;
                if (lineCount == 0) {
                  return const SizedBox.shrink();
                }

                final int? activeIdx;
                if (isUnsynced) {
                  activeIdx = 0;
                } else if (focusIdx >= 0 && focusIdx < lineCount) {
                  activeIdx = focusIdx;
                } else {
                  activeIdx = null;
                }

                Widget content;
                if (activeIdx == null) {
                  content = Text(
                    '♪',
                    key: const ValueKey<int>(-1),
                    textAlign: align,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: activeFontSize * 0.85,
                      height: 1.25,
                      fontWeight: FontWeight.w500,
                      color: c.text.withValues(alpha: 0.36),
                    ),
                  );
                } else {
                  final line = prep.lines[activeIdx];
                  final initialState =
                      activeIdx < snap.lines.length ? snap.lines[activeIdx] : null;
                  content = ValueListenableBuilder<LineTickState?>(
                    key: ValueKey<int>(activeIdx),
                    valueListenable: _notifierForLine(activeIdx, initialState),
                    builder: (_, lineState, _) {
                      final col = line.columns.first;
                      final cueStates =
                          lineState != null && lineState.cueStates.isNotEmpty
                              ? lineState.cueStates.first
                              : const <CueTickState>[];
                      final primaryCol = _LyricColumnWidget(
                        column: col,
                        cueStates: cueStates,
                        isActiveLine: !isUnsynced,
                        isPastLine: false,
                        isIdleColumn: false,
                        isBg: line.isBg,
                        isInstrumental:
                            line.type.toLowerCase() == 'instrumental',
                        isUnsynced: isUnsynced,
                        fullscreen: widget.fullscreen,
                        karaoke: widget.karaoke,
                        fontScale: scale,
                        fontSizeOverride: activeFontSize,
                        maxLines: 2,
                        textAlign: align,
                        fallbackStartMs: line.start,
                        onSeekMs: seekCallback,
                      );
                      if (!_showSecondaryLines || !line.hasSecondaryLines) {
                        return primaryCol;
                      }
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: _crossAxisForTextAlign(align),
                        children: [
                          primaryCol,
                          const SizedBox(height: 2),
                          Text(
                            line.secondaryLines.first,
                            textAlign: align,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (activeFontSize * 0.66).clamp(10.0, 22.0),
                              height: 1.22,
                              fontWeight: FontWeight.w500,
                              color: c.text.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                }

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizPad,
                    vertical: vertPad,
                  ),
                  child: Align(
                    alignment: alignGeom,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: alignGeom,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: contentWidth),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            final slide = Tween<Offset>(
                              begin: const Offset(0, 0.14),
                              end: Offset.zero,
                            ).animate(animation);
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: slide,
                                child: child,
                              ),
                            );
                          },
                          child: content,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    final buffering = ref.watch(playbackProvider.select((s) => s.buffering));
    final manualOffsetMs = ref.watch(lyricsTimingOffsetProvider);
    final sel = ref.watch(lyricsSelectionProvider);

    ref.listen<Duration>(
      playbackProvider.select((s) => s.position),
      (_, nextPos) {
        final pb = ref.read(playbackProvider);
        final sameTrack =
            pb.currentTrack?.id == _trackId && _trackId.isNotEmpty;
        if (!_seeking && pb.playing && !pb.buffering && sameTrack) {
          final interpMs = _interpolatedPositionMs();
          final nextMs = nextPos.inMicroseconds / 1000.0;
          final behindMs = interpMs - nextMs;
          if (behindMs > 0.0 && behindMs < 60.0) {
            return;
          }
        }
        _lastPlayingSyncUs = _nowUs();
        _lastPlayingSyncPos = nextPos;
        if (!_seeking && (!playing || !_ticker.isActive)) {
          _recomputeSnapshot(fromTicker: false);
        }
      },
    );
    ref.listen<int>(lyricsTimingOffsetProvider, (prev, next) {
      if (prev != next) {
        _recomputeSnapshot(fromTicker: false);
      }
    });

    final isCompactStyle = widget.displayStyle != LyricsDisplayStyle.scrolling;

    if (track == null) {
      _clearLyricsCache();
      _syncTickerState(false, LyricsMode.none);
      if (isCompactStyle) {
        return _buildCompactStatus(
          context,
          spotlightText: '♪',
          captionText: null,
        );
      }
      return _LyricsEmptyState(
        icon: LucideIcons.micVocal,
        title: context.l10n.lyricsNoTrackPlaying,
        subtitle: context.l10n.lyricsStartPlayingHint,
        textAlign: widget.textAlign,
      );
    }

    if (track.id != _trackId) {
      final prevTrackId = _trackId;
      _trackId = track.id;
      _lastFocusIndex = -2;
      _lastPlayingSyncUs = _nowUs();
      _lastPlayingSyncPos = ref.read(playbackProvider).position;
      _clearLyricsCache();
      _lineKeys.clear();
      _clearLineNotifiers();
      _scrollResumeTimer?.cancel();
      _scrollResumeTimer = null;
      _refetchConfirmTimer?.cancel();
      _refetchConfirmTimer = null;
      _refetchConfirmArmed = false;
      _refetchingLyrics = false;
      _autoScroll = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_scrollCtrl.hasClients && _lastFocusIndex < 0 && _scrollCtrl.offset != 0) {
          _scrollCtrl.jumpTo(0);
        }
        if (prevTrackId.isNotEmpty) {
          ref.read(lyricsSelectionProvider.notifier).clear();
        }
      });
    }

    if (playing != _wasPlaying || buffering != _wasBuffering) {
      _lastPlayingSyncUs = _nowUs();
      _lastPlayingSyncPos = ref.read(playbackProvider).position;
      _wasBuffering = buffering;
    }

    final lyricsAsync = ref.watch(trackLyricsProvider(track.id));
    return lyricsAsync.when(
      loading: () {
        _clearLyricsCache();
        _syncTickerState(false, LyricsMode.none);
        if (isCompactStyle) {
          return _buildCompactStatus(
            context,
            spotlightText: '♪',
            captionText: null,
          );
        }
        return const Center(child: CircularProgressIndicator());
      },
      error: (err, _) {
        _clearLyricsCache();
        _syncTickerState(false, LyricsMode.none);
        if (isCompactStyle) {
          return _buildCompactStatus(
            context,
            spotlightText: context.l10n.plrNoLyricsShort,
            captionText: null,
          );
        }
        return _LyricsEmptyState(
          icon: LucideIcons.alertCircle,
          title: context.l10n.lyricsLoadError,
          subtitle: err.toString(),
          onRetry: () => ref.invalidate(trackLyricsProvider(track.id)),
          textAlign: widget.textAlign,
        );
      },
      data: (entries) {
        final activeSrv = ref.watch(activeServerProvider);
        final isOnzoku = activeSrv?.isOnzoku == true;
        final isLocalEditable = activeSrv?.isLocal == true && !kIsWeb;
        final canEditLyrics =
            !widget.readOnly &&
            (isOnzoku || isLocalEditable) &&
            !track.id.startsWith('fed:');
        final canRefetchOnzokuLyrics =
            !widget.readOnly &&
            isOnzoku &&
            !track.id.startsWith('fed:');
        final onRefetch = canRefetchOnzokuLyrics && !_refetchingLyrics
            ? () => unawaited(_onTapInlineRefetch(track.id))
            : null;
        final onEdit = canEditLyrics
            ? () {
                final router = GoRouter.maybeOf(context);
                if (router != null) {
                  unawaited(
                    router.push(
                      '/lyrics-editor/${Uri.encodeComponent(track.id)}',
                    ),
                  );
                }
              }
            : null;

        if (entries.isEmpty) {
          _clearLyricsCache();
          _syncTickerState(false, LyricsMode.none);
          if (isCompactStyle) {
            return _buildCompactStatus(
              context,
              spotlightText: context.l10n.plrNoLyricsShort,
              captionText: null,
            );
          }
          return _LyricsEmptyState(
            icon: LucideIcons.micOff,
            title: context.l10n.lyricsNoneFound,
            subtitle: context.l10n.plrLyricsEmptySourcesHint,
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
            textAlign: widget.textAlign,
          );
        }

        final (entry, prep) = _selectAndPrepare(
          entries,
          lang: sel.lang,
          kind: sel.kind,
          source: sel.source,
        );
        if (entry == null || prep == null) {
          _syncTickerState(false, LyricsMode.none);
          if (isCompactStyle) {
            return _buildCompactStatus(
              context,
              spotlightText: context.l10n.plrNoLyricsShort,
              captionText: null,
            );
          }
          return _LyricsEmptyState(
            icon: LucideIcons.micOff,
            title: context.l10n.lyricsNoneFound,
            subtitle: context.l10n.plrLyricsEmptySourcesHint,
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
            textAlign: widget.textAlign,
          );
        }
        _syncTickerState(playing, prep.mode);

        final posMs = _interpolatedPositionMs();
        final snap = evaluateLyricsTick(
          prep,
          entry,
          posMs,
          manualOffsetMs: manualOffsetMs,
        );

        _currentFocusIndex = snap.focusIndex;
        if (_focusIndexNotifier.value != snap.focusIndex) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _focusIndexNotifier.value != _currentFocusIndex) {
              _focusIndexNotifier.value = _currentFocusIndex;
            }
          });
        }

        if (prep.instrumental && prep.lines.isEmpty) {
          if (isCompactStyle) {
            return _buildCompactStatus(
              context,
              spotlightText: '♪ ${context.l10n.lyricsInstrumental}',
              captionText: '♪',
            );
          }
          return _LyricsEmptyState(
            icon: LucideIcons.music,
            title: context.l10n.lyricsInstrumental,
            subtitle: context.l10n.lyricsInstrumentalNotice,
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
            textAlign: widget.textAlign,
          );
        }

        if (prep.mode == LyricsMode.none) {
          if (isCompactStyle) {
            return _buildCompactStatus(
              context,
              spotlightText: context.l10n.plrNoLyricsShort,
              captionText: null,
            );
          }
          return _LyricsEmptyState(
            icon: LucideIcons.micOff,
            title: context.l10n.plrNoLyricsLines,
            subtitle: context.l10n.plrEmptyLyricsPayload,
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
            textAlign: widget.textAlign,
          );
        }

        if (widget.displayStyle == LyricsDisplayStyle.spotlight) {
          return _buildSpotlightView(context, prep: prep, snap: snap);
        }
        if (widget.displayStyle == LyricsDisplayStyle.caption) {
          return _buildCaptionView(context, prep: prep, snap: snap);
        }

        if (_autoScroll &&
            snap.focusIndex >= 0 &&
            snap.focusIndex != _lastFocusIndex) {
          _lastFocusIndex = snap.focusIndex;
          _centerLine(snap.focusIndex);
        }

        final sourceLabel = _prettyLyricsSource(context.l10n, entry.source);
        final (syncLabel, syncIcon) = switch (prep.mode) {
          LyricsMode.word => (
            context.l10n.plrLyricsModeWordSynced,
            LucideIcons.sparkles,
          ),
          LyricsMode.line => (
            context.l10n.plrLyricsModeLineSynced,
            LucideIcons.captions,
          ),
          LyricsMode.unsynced => (
            context.l10n.plrLyricsModeUnsynced,
            LucideIcons.alignLeft,
          ),
          LyricsMode.none => ('', LucideIcons.alignLeft),
        };
        final effectiveAlign = widget.textAlign ?? TextAlign.left;
        final footerFontSize = _lyricFontSize(
          context,
          isBg: false,
          fullscreen: widget.fullscreen,
          fontScale: widget.fontScale,
        ) * 0.64;

        final scrollChild = ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            padding: widget.hideToolbar
                ? const EdgeInsets.fromLTRB(
                    AppTokens.spaceMd,
                    16,
                    AppTokens.spaceMd,
                    36,
                  )
                : const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    44,
                    AppTokens.spaceLg,
                    140,
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (syncLabel.isNotEmpty || !widget.hideToolbar)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      mainAxisAlignment: switch (effectiveAlign) {
                        TextAlign.center => MainAxisAlignment.center,
                        TextAlign.right => MainAxisAlignment.end,
                        _ => MainAxisAlignment.spaceBetween,
                      },
                      children: [
                        if (syncLabel.isNotEmpty)
                          Flexible(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  syncIcon,
                                  size: 12.5,
                                  color: c.text.withValues(alpha: 0.42),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    syncLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.2,
                                      color: c.text.withValues(alpha: 0.42),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (!widget.hideToolbar) ...[
                          if (syncLabel.isNotEmpty) const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (prep.hasBilingualLines) ...[
                                Tooltip(
                                  message: _showSecondaryLines
                                      ? context.l10n.plrHideTranslations
                                      : context.l10n.plrShowTranslations,
                                  child: InkWell(
                                    key: const Key('lyrics-bilingual-toggle'),
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () {
                                      AppHaptics.selection();
                                      setState(
                                        () => _showSecondaryLines =
                                            !_showSecondaryLines,
                                      );
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _showSecondaryLines
                                            ? c.accent.withValues(alpha: 0.16)
                                            : c.text.withValues(alpha: 0.06),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: _showSecondaryLines
                                              ? c.accent.withValues(alpha: 0.45)
                                              : c.text.withValues(alpha: 0.12),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.languages,
                                            size: 12,
                                            color: _showSecondaryLines
                                                ? c.accent
                                                : c.text.withValues(
                                                    alpha: 0.54,
                                                  ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            context.l10n.lyricsBilingual,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: _showSecondaryLines
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                              color: _showSecondaryLines
                                                  ? c.accent
                                                  : c.text.withValues(
                                                      alpha: 0.54,
                                                    ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Tooltip(
                                message: context.l10n.plrCopyLyrics,
                                child: InkWell(
                                  key: const Key('lyrics-copy-all-button'),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => unawaited(
                                    _copyToClipboard(
                                      formatFullLyricsText(
                                        prep,
                                        includeSecondary: _showSecondaryLines,
                                      ),
                                      confirmation: context
                                          .l10n
                                          .plrLyricsCopiedToClipboard,
                                    ),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.text.withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: c.text.withValues(alpha: 0.12),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.copy,
                                          size: 12,
                                          color: c.text.withValues(alpha: 0.54),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          context.l10n.commonCopy,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                            color: c.text.withValues(
                                              alpha: 0.54,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                for (var idx = 0; idx < prep.lines.length; idx++)
                  RepaintBoundary(
                    child: ValueListenableBuilder<LineTickState?>(
                      valueListenable: _notifierForLine(
                        idx,
                        idx < snap.lines.length ? snap.lines[idx] : null,
                      ),
                      builder: (_, lineState, _) => _LyricLineRow(
                        key: _lineKeys.putIfAbsent(idx, GlobalKey.new),
                        line: prep.lines[idx],
                        state: lineState,
                        isUnsynced: prep.mode == LyricsMode.unsynced,
                        fullscreen: widget.fullscreen,
                        textAlignOverride: widget.textAlign,
                        karaoke: widget.karaoke,
                        fontScale: widget.fontScale,
                        showSecondaryLines: _showSecondaryLines,
                        onSeekMs: widget.onTap != null ? null : _seekToMs,
                        onOpenLineMenu: widget.onTap != null
                            ? null
                            : (pos) => unawaited(
                                _showLineCopyMenu(
                                  context,
                                  line: prep.lines[idx],
                                  track: track,
                                  globalPosition: pos,
                                ),
                              ),
                      ),
                    ),
                  ),
                if (sourceLabel.isNotEmpty || canEditLyrics)
                  Padding(
                    padding: const EdgeInsets.only(top: 28, bottom: 16),
                    child: Wrap(
                      alignment: switch (effectiveAlign) {
                        TextAlign.center => WrapAlignment.center,
                        TextAlign.right => WrapAlignment.end,
                        _ => WrapAlignment.start,
                      },
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        if (sourceLabel.isNotEmpty)
                          Text(
                            context.l10n.plrProvidedBySource(sourceLabel),
                            style: TextStyle(
                              fontSize: footerFontSize.clamp(12.0, 22.0),
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                              color: c.text.withValues(alpha: 0.34),
                            ),
                          ),
                        if (canEditLyrics) ...[
                          if (canRefetchOnzokuLyrics)
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: _refetchingLyrics
                                  ? null
                                  : () => unawaited(
                                      _onTapInlineRefetch(track.id),
                                    ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _refetchConfirmArmed
                                      ? c.accent.withValues(alpha: 0.16)
                                      : c.text.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _refetchConfirmArmed
                                        ? c.accent.withValues(alpha: 0.5)
                                        : c.text.withValues(alpha: 0.12),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_refetchingLyrics)
                                      SizedBox(
                                        width: 11,
                                        height: 11,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.6,
                                          color: c.accent,
                                        ),
                                      )
                                    else
                                      Icon(
                                        LucideIcons.refreshCw,
                                        size: 11.5,
                                        color: _refetchConfirmArmed
                                            ? c.accent
                                            : c.text.withValues(alpha: 0.48),
                                      ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _refetchingLyrics
                                          ? context.l10n.plrRefetching
                                          : _refetchConfirmArmed
                                          ? context.l10n.plrTapAgainToRefetch
                                          : context.l10n.plrRefetchShort,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: _refetchConfirmArmed
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: _refetchConfirmArmed
                                            ? c.accent
                                            : c.text.withValues(alpha: 0.48),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Tooltip(
                            message: context.l10n.plrEditSyncedLyrics,
                            child: InkWell(
                              key: const Key('lyrics-inline-edit-button'),
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => GoRouter.maybeOf(context)?.push(
                                '/lyrics-editor/${Uri.encodeComponent(track.id)}',
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.text.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: c.text.withValues(alpha: 0.12),
                                  ),
                                ),
                                child: Icon(
                                  LucideIcons.pencil,
                                  size: 12,
                                  color: c.text.withValues(alpha: 0.48),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );

        Widget scrollArea = Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent &&
                prep.mode != LyricsMode.unsynced) {
              _pauseAutoScrollTemporarily();
            }
          },
          child: NotificationListener<UserScrollNotification>(
            onNotification: (n) {
              if (n.direction != ScrollDirection.idle &&
                  prep.mode != LyricsMode.unsynced) {
                _pauseAutoScrollTemporarily();
              }
              return false;
            },
            child: scrollChild,
          ),
        );

        if (widget.edgeFade) {
          scrollArea = ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: <double>[0.0, 0.08, 0.90, 1.0],
            ).createShader(bounds),
            child: scrollArea,
          );
        }

        return _wrapWithOnTap(
          Stack(
            children: [
              scrollArea,
              if (!_autoScroll &&
                  prep.mode != LyricsMode.unsynced &&
                  !widget.hideToolbar)
                Positioned(
                  right: AppTokens.spaceLg,
                  bottom: AppTokens.spaceLg,
                  child: ActionChip(
                    avatar: Icon(
                      LucideIcons.locateFixed,
                      size: 14,
                      color: c.accent,
                    ),
                    label: Text(context.l10n.lyricsFollow),
                    backgroundColor: c.elevated.withValues(alpha: 0.92),
                    onPressed: () {
                      _scrollResumeTimer?.cancel();
                      setState(() => _autoScroll = true);
                      if (_lastFocusIndex >= 0) {
                        _centerLine(_lastFocusIndex);
                      }
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LyricLineRow extends StatelessWidget {
  const _LyricLineRow({
    super.key,
    required this.line,
    required this.state,
    required this.isUnsynced,
    this.fullscreen = false,
    this.textAlignOverride,
    this.karaoke = true,
    this.fontScale = 1.0,
    this.showSecondaryLines = true,
    this.onSeekMs,
    this.onOpenLineMenu,
  });

  final PreparedLine line;
  final LineTickState? state;
  final bool isUnsynced;
  final bool fullscreen;
  final TextAlign? textAlignOverride;
  final bool karaoke;
  final double fontScale;
  final bool showSecondaryLines;
  final ValueChanged<int>? onSeekMs;
  final void Function(Offset globalPosition)? onOpenLineMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phase = state?.phase ?? LinePhase.future;
    final isActive = phase == LinePhase.active;
    final isPast = phase == LinePhase.past;
    final isInstrumental = line.type.toLowerCase() == 'instrumental';

    final textAlign = textAlignOverride ??
        switch (line.side) {
          1 => TextAlign.center,
          2 => TextAlign.right,
          _ => TextAlign.left,
        };
    final align = switch (textAlign) {
      TextAlign.center => Alignment.center,
      TextAlign.right => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    final crossAxis = switch (textAlign) {
      TextAlign.center => CrossAxisAlignment.center,
      TextAlign.right => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };

    final topPad = line.isBg ? 3.0 : 10.0;
    final bottomPad = line.isBg ? 8.0 : 10.0;
    final primaryFontSize = _lyricFontSize(
      context,
      isBg: line.isBg,
      fullscreen: fullscreen,
      fontScale: fontScale,
    );
    final secondaryFontSize = (primaryFontSize * 0.72).clamp(12.0, 32.0);
    final secondaryColor = isUnsynced
        ? c.text.withValues(alpha: 0.64)
        : isActive
            ? (c.isLight ? Colors.black : Colors.white).withValues(alpha: 0.80)
            : c.text.withValues(alpha: isPast ? 0.36 : 0.24);

    final rowContent = Padding(
      padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
      child: Column(
        crossAxisAlignment: crossAxis,
        children: [
          if (line.type.isNotEmpty && !line.isBg) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line.type.toUpperCase(),
                textAlign: textAlign,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: c.text.withValues(
                    alpha: isInstrumental ? 0.34 : 0.48,
                  ),
                ),
              ),
            ),
          ],
          if (line.isGrid)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < line.columns.length; i++) ...[
                  if (i > 0) const SizedBox(width: 24),
                  Expanded(
                    child: _LyricColumnWidget(
                      column: line.columns[i],
                      cueStates: state != null && i < state!.cueStates.length
                          ? state!.cueStates[i]
                          : const [],
                      isActiveLine: isActive,
                      isPastLine: isPast,
                      isIdleColumn: state != null &&
                          i < state!.columnIdle.length &&
                          state!.columnIdle[i],
                      isBg: line.columns[i].role == 'bg',
                      isInstrumental: isInstrumental,
                      isUnsynced: isUnsynced,
                      fullscreen: fullscreen,
                      karaoke: karaoke,
                      fontScale: fontScale,
                      textAlign: textAlignOverride ?? TextAlign.left,
                      fallbackStartMs: line.start,
                      onSeekMs: onSeekMs,
                    ),
                  ),
                ],
              ],
            )
          else
            Align(
              alignment: align,
              child: _LyricColumnWidget(
                column: line.columns.first,
                cueStates:
                    state != null && state!.cueStates.isNotEmpty
                        ? state!.cueStates.first
                        : const [],
                isActiveLine: isActive,
                isPastLine: isPast,
                isIdleColumn: false,
                isBg: line.isBg,
                isInstrumental: isInstrumental,
                isUnsynced: isUnsynced,
                fullscreen: fullscreen,
                karaoke: karaoke,
                fontScale: fontScale,
                textAlign: textAlign,
                fallbackStartMs: line.start,
                onSeekMs: onSeekMs,
              ),
            ),
          if (showSecondaryLines && line.hasSecondaryLines)
            for (final secondary in line.secondaryLines)
              Align(
                alignment: align,
                child: Padding(
                  padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
                  child: onSeekMs != null && line.start != null
                      ? InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => onSeekMs!(line.start!),
                          child: Text(
                            secondary,
                            textAlign: textAlign,
                            style: TextStyle(
                              fontSize: secondaryFontSize,
                              height: 1.35,
                              fontWeight: isActive
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                              color: secondaryColor,
                            ),
                          ),
                        )
                      : Text(
                          secondary,
                          textAlign: textAlign,
                          style: TextStyle(
                            fontSize: secondaryFontSize,
                            height: 1.35,
                            fontWeight: isActive
                                ? FontWeight.w500
                                : FontWeight.w400,
                            color: secondaryColor,
                          ),
                        ),
                ),
              ),
        ],
      ),
    );

    if (onOpenLineMenu == null) return rowContent;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: (details) => onOpenLineMenu!(details.globalPosition),
      onSecondaryTapDown: (details) => onOpenLineMenu!(details.globalPosition),
      child: rowContent,
    );
  }
}

String _plainTextForPreparedLine(PreparedLine line) {
  final parts = <String>[];
  for (final col in line.columns) {
    final t = (col.cues.isEmpty ? col.value : col.plainText).trim();
    if (t.isNotEmpty) parts.add(t);
  }
  return parts.join(' ');
}

double _lyricFontSize(
  BuildContext context, {
  required bool isBg,
  required bool fullscreen,
  double fontScale = 1.0,
}) {
  final size = MediaQuery.sizeOf(context);
  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
  final scaleNorm = textScale > 1.0 ? textScale : 1.0;
  final uiScale = AppScale.of(context);

  final double visualPx;
  if (size.width < AppLayoutClass.compactMax) {
    visualPx = (size.width * 0.072).clamp(25.0, 32.0);
  } else {
    final byHeight = size.height * (fullscreen ? 0.0355 : 0.0295);
    final byWidth = size.width * (fullscreen ? 0.021 : 0.0185);
    visualPx = math
        .min(byHeight, byWidth)
        .clamp(fullscreen ? 26.0 : 22.0, fullscreen ? 52.0 : 42.0);
  }

  final mainFont = (visualPx / scaleNorm) * uiScale * fontScale.clamp(0.7, 1.5);
  return isBg ? mainFont * 0.67 : mainFont;
}

String _prettyLyricsSource(AppLocalizations l10n, String raw) {
  final s = raw.trim();
  if (s.isEmpty) return '';
  if (s == 'lrc.red') return 'LRC.Red';
  if (s == 'lrclib') return 'LRCLIB';
  if (s == 'netease') return 'NetEase';
  if (s == 'qq') return 'QQ Music';
  if (s == 'sidecar' ||
      s.startsWith('sidecar-') ||
      s == 'stored:sidecar' ||
      s.startsWith('stored:sidecar:')) {
    return l10n.plrLocalLyricsFile;
  }
  if (s == 'embedded' ||
      s == 'stored:embedded' ||
      s.startsWith('stored:')) {
    return l10n.plrEmbeddedTags;
  }
  return s;
}

class _LyricColumnWidget extends StatelessWidget {
  const _LyricColumnWidget({
    required this.column,
    required this.cueStates,
    required this.isActiveLine,
    required this.isPastLine,
    required this.isIdleColumn,
    required this.isBg,
    required this.isInstrumental,
    required this.isUnsynced,
    this.fullscreen = false,
    this.karaoke = true,
    this.fontScale = 1.0,
    this.fontSizeOverride,
    this.maxLines,
    required this.textAlign,
    required this.fallbackStartMs,
    this.onSeekMs,
  });

  final PreparedColumn column;
  final List<CueTickState> cueStates;
  final bool isActiveLine;
  final bool isPastLine;
  final bool isIdleColumn;
  final bool isBg;
  final bool isInstrumental;
  final bool isUnsynced;
  final bool fullscreen;
  final bool karaoke;
  final double fontScale;
  final double? fontSizeOverride;
  final int? maxLines;
  final TextAlign textAlign;
  final int? fallbackStartMs;
  final ValueChanged<int>? onSeekMs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fontSize = fontSizeOverride ??
        _lyricFontSize(
          context,
          isBg: isBg,
          fullscreen: fullscreen,
          fontScale: fontScale,
        );
    final lineAlpha = isInstrumental
        ? 0.36
        : isUnsynced
            ? 0.86
            : isActiveLine
                ? (isIdleColumn ? 0.42 : 1.0)
                : isPastLine
                    ? 0.48
                    : 0.34;
    final baseStyle = TextStyle(
      fontSize: fontSize,
      height: fontSizeOverride != null ? 1.28 : 1.38,
      fontWeight: isBg ? FontWeight.w500 : FontWeight.w700,
      color: c.text.withValues(alpha: lineAlpha),
    );

    Widget wrapSeek(int? seekMs, Widget child) {
      if (onSeekMs == null || seekMs == null) return child;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onSeekMs!(seekMs),
        child: child,
      );
    }

    final Widget body;
    if (column.cues.isEmpty || isUnsynced) {
      final text = column.value.trim();
      body = wrapSeek(
        fallbackStartMs,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            text.isEmpty ? '♪' : text,
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: maxLines != null ? TextOverflow.ellipsis : null,
            style: baseStyle,
          ),
        ),
      );
    } else if (column.synthetic || !karaoke) {
      final seekMs = column.cues.first.start;
      final text = column.synthetic ? column.cues.first.value : column.plainText;
      final litColor = isIdleColumn
          ? c.text.withValues(alpha: 0.48)
          : (c.isLight ? Colors.black : Colors.white);
      // Line-synced lyrics (and non-karaoke mode) rely on clean editorial
      // contrast rather than a whole-line blur glow (reserving subtle glow
      // strictly for word-synced karaoke sweeps).
      body = wrapSeek(
        seekMs,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            text.isEmpty ? '♪' : text,
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: maxLines != null ? TextOverflow.ellipsis : null,
            style: baseStyle.copyWith(
              color: isActiveLine
                  ? litColor
                  : c.text.withValues(alpha: isPastLine ? 0.48 : 0.32),
            ),
          ),
        ),
      );
    } else if (!isActiveLine) {
      final inactiveAlpha = isInstrumental
          ? 0.36
          : isPastLine
              ? 0.48
              : 0.34;
      final seekMs = column.cues.first.start;
      final text = column.plainText;
      body = wrapSeek(
        seekMs,
        Text(
          text.isEmpty ? '♪' : text,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: maxLines != null ? TextOverflow.ellipsis : null,
          style: baseStyle.copyWith(
            color: c.text.withValues(alpha: inactiveAlpha),
          ),
        ),
      );
    } else {
      body = Wrap(
        alignment: switch (textAlign) {
          TextAlign.center => WrapAlignment.center,
          TextAlign.right => WrapAlignment.end,
          _ => WrapAlignment.start,
        },
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var j = 0; j < column.cues.length; j++)
            _WordCueSpan(
              cue: column.cues[j],
              state: j < cueStates.length ? cueStates[j] : null,
              isActiveLine: isActiveLine,
              isPastLine: isPastLine,
              isIdleColumn: isIdleColumn,
              fontSize: fontSize,
              fontWeight: isBg ? FontWeight.w500 : FontWeight.w700,
              textAlign: textAlign,
              onTap: onSeekMs != null
                  ? () => onSeekMs!(column.cues[j].start)
                  : null,
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: switch (textAlign) {
        TextAlign.center => CrossAxisAlignment.center,
        TextAlign.right => CrossAxisAlignment.end,
        _ => CrossAxisAlignment.start,
      },
      children: [
        if (column.showAgentLabel)
          Padding(
            padding: const EdgeInsets.only(bottom: 3, left: 4, right: 4),
            child: Text(
              column.name,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: c.accent.withValues(alpha: 0.9),
                letterSpacing: 0.5,
              ),
            ),
          ),
        body,
      ],
    );
  }
}

class _WordCueSpan extends StatelessWidget {
  const _WordCueSpan({
    required this.cue,
    required this.state,
    required this.isActiveLine,
    required this.isPastLine,
    required this.isIdleColumn,
    required this.fontSize,
    required this.fontWeight,
    required this.textAlign,
    required this.onTap,
  });

  final PreparedCue cue;
  final CueTickState? state;
  final bool isActiveLine;
  final bool isPastLine;
  final bool isIdleColumn;
  final double fontSize;
  final FontWeight fontWeight;
  final TextAlign textAlign;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final st = state;
    final dimAlpha = isIdleColumn
        ? 0.34
        : isPastLine
            ? 0.48
            : isActiveLine
                ? 0.42
                : 0.34;

    final litColor = isIdleColumn
        ? c.text.withValues(alpha: 0.48)
        : (c.isLight ? Colors.black : Colors.white);
    final dimColor = c.text.withValues(alpha: dimAlpha);

    Widget wordWidget;
    if (isActiveLine && st != null && st.isCurrent) {
      final p = st.fillFraction.clamp(0.0, 1.0);
      final glow = st.glowOpacity;
      // Keep blurRadius constant so Skia/Impeller reuses the cached blurred glyph
      // mask while fading alpha continuously at native refresh rate.
      final glowAlpha = isIdleColumn ? 0.0 : (glow * p * 0.28).clamp(0.0, 0.28);
      final style = TextStyle(
        fontSize: fontSize,
        height: 1.38,
        fontWeight: fontWeight,
      );
      wordWidget = Stack(
        clipBehavior: Clip.none,
        children: [
          Text(
            cue.value,
            textAlign: textAlign,
            style: style.copyWith(
              color: dimColor,
              shadows: glowAlpha > 0.01
                  ? [
                      Shadow(
                        color: litColor.withValues(alpha: glowAlpha),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
          ),
          Positioned.fill(
            child: ClipRect(
              clipper: _WidthFractionClipper(p),
              child: Text(
                cue.value,
                textAlign: textAlign,
                style: style.copyWith(color: litColor),
              ),
            ),
          ),
        ],
      );
    } else {
      final sung = isActiveLine && (st?.isDone ?? false);
      wordWidget = Text(
        cue.value,
        textAlign: textAlign,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.38,
          fontWeight: fontWeight,
          color: sung ? litColor : dimColor,
        ),
      );
    }

    final hasLeadingGap = cue.leadingGap.isNotEmpty;
    final hasTrailingGap = cue.trailingGap.isNotEmpty;
    final Widget spanChild;
    if (!hasLeadingGap && !hasTrailingGap) {
      spanChild = wordWidget;
    } else {
      final gapStyle = TextStyle(
        fontSize: fontSize,
        height: 1.38,
        fontWeight: fontWeight,
        color: dimColor,
      );
      spanChild = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasLeadingGap) Text(cue.leadingGap, style: gapStyle),
          Flexible(child: wordWidget),
          if (hasTrailingGap) Text(cue.trailingGap, style: gapStyle),
        ],
      );
    }

    if (onTap == null) return spanChild;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: spanChild,
    );
  }
}

class _LyricsEmptyState extends StatelessWidget {
  const _LyricsEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onRetry,
    this.onRefetch,
    this.refetching = false,
    this.refetchArmed = false,
    this.onEdit,
    this.textAlign,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onRetry;
  final VoidCallback? onRefetch;
  final bool refetching;
  final bool refetchArmed;
  final VoidCallback? onEdit;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final align = textAlign ?? TextAlign.center;
    final crossAxis = switch (align) {
      TextAlign.left => CrossAxisAlignment.start,
      TextAlign.right => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.center,
    };
    final wrapAlign = switch (align) {
      TextAlign.left => WrapAlignment.start,
      TextAlign.right => WrapAlignment.end,
      _ => WrapAlignment.center,
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: crossAxis,
          children: [
            Icon(icon, size: 36, color: c.text.withValues(alpha: 0.4)),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              title,
              textAlign: align,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: align,
              style: TextStyle(
                color: c.text.withValues(alpha: 0.68),
                fontSize: 12.5,
              ),
            ),
            if (onRetry != null ||
                onRefetch != null ||
                refetching ||
                onEdit != null) ...[
              const SizedBox(height: AppTokens.spaceMd),
              Wrap(
                alignment: wrapAlign,
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceSm,
                children: [
                  if (onRetry != null)
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(LucideIcons.refreshCw, size: 15),
                      label: Text(context.l10n.commonRetry),
                    ),
                  if (onRefetch != null || refetching)
                    OutlinedButton.icon(
                      onPressed: refetching ? null : onRefetch,
                      icon: refetching
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: c.accent,
                              ),
                            )
                          : const Icon(LucideIcons.refreshCw, size: 15),
                      label: Text(
                        refetching
                            ? context.l10n.plrRefetching
                            : refetchArmed
                            ? context.l10n.plrTapAgainToRefetch
                            : context.l10n.plrRefetchLyrics,
                      ),
                    ),
                  if (onEdit != null)
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(LucideIcons.pencil, size: 15),
                      label: Text(context.l10n.lyricsAddOrEdit),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WidthFractionClipper extends CustomClipper<Rect> {
  const _WidthFractionClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) {
    final p = fraction.clamp(0.0, 1.0);
    if (p <= 0.001) return Rect.zero;
    return Rect.fromLTWH(0, -4, size.width * p, size.height + 8);
  }

  @override
  bool shouldReclip(_WidthFractionClipper oldClipper) =>
      (oldClipper.fraction - fraction).abs() > 0.002;
}

bool _lineTickEquals(LineTickState? a, LineTickState b) {
  if (identical(a, b)) return true;
  if (a == null || a.phase != b.phase) return false;
  if (a.phase != LinePhase.active) return true;
  if (a.columnIdle.length != b.columnIdle.length ||
      a.cueStates.length != b.cueStates.length) {
    return false;
  }
  for (var i = 0; i < a.columnIdle.length; i++) {
    if (a.columnIdle[i] != b.columnIdle[i]) return false;
  }
  for (var i = 0; i < a.cueStates.length; i++) {
    final ca = a.cueStates[i];
    final cb = b.cueStates[i];
    if (ca.length != cb.length) return false;
    for (var j = 0; j < ca.length; j++) {
      final x = ca[j];
      final y = cb[j];
      if (x.isDone != y.isDone ||
          x.isCurrent != y.isCurrent ||
          (x.fillFraction - y.fillFraction).abs() > 0.002 ||
          (x.glowOpacity - y.glowOpacity).abs() > 0.01) {
        return false;
      }
    }
  }
  return true;
}
