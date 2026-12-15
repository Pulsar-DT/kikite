import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';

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
    if (client == null || srv == null || _refetching) return;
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
        _statusMsg = 'Lyrics re-fetched from server.';
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _refetching = false;
        _statusMsg = 'Re-fetch failed: $e';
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

    return AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('Lyrics options'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Timing offset (saved per track)',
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
                    'Tap to reset',
                    style: TextStyle(fontSize: 11, color: c.faint),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton(
                  style: compactBtnStyle,
                  onPressed: () =>
                      ref.read(lyricsTimingOffsetProvider.notifier).adjust(-1000),
                  child: const Text('-1s', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 4),
                OutlinedButton(
                  style: compactBtnStyle,
                  onPressed: () =>
                      ref.read(lyricsTimingOffsetProvider.notifier).adjust(-100),
                  child: const Text('-100ms', style: TextStyle(fontSize: 12)),
                ),
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: offsetMs == 0
                        ? null
                        : () => ref
                              .read(lyricsTimingOffsetProvider.notifier)
                              .reset(),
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
                  ),
                ),
                OutlinedButton(
                  style: compactBtnStyle,
                  onPressed: () =>
                      ref.read(lyricsTimingOffsetProvider.notifier).adjust(100),
                  child: const Text('+100ms', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 4),
                OutlinedButton(
                  style: compactBtnStyle,
                  onPressed: () =>
                      ref.read(lyricsTimingOffsetProvider.notifier).adjust(1000),
                  child: const Text('+1s', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (entries.length > 1 && activeEntry != null) ...[
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                'Lyrics track',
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
              onPressed: isOnzoku ? _openEditor : null,
              icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
              label: const Text('Open Synced Lyrics Editor'),
            ),
            if (!isOnzoku) ...[
              const SizedBox(height: 6),
              Text(
                'Synced Lyrics Editor requires an Onzoku server.',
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
                label: Text(_refetching ? 'Re-fetching...' : 'Re-fetch lyrics'),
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({
    super.key,
    this.hideToolbar = false,
    this.fullscreen = false,
    @visibleForTesting this.clockUs,
  });

  final bool hideToolbar;
  final bool fullscreen;
  final int Function()? clockUs;

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ScrollController _scrollCtrl = ScrollController();

  String _trackId = '';
  bool _autoScroll = true;
  Timer? _scrollResumeTimer;
  int _lastFocusIndex = -2;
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

    if (snap.focusIndex != _lastFocusIndex) {
      _lastFocusIndex = snap.focusIndex;
      if (_autoScroll && snap.focusIndex >= 0) {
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
          SnackBar(content: Text('Re-fetch failed: $e')),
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

    if (track == null) {
      _clearLyricsCache();
      _syncTickerState(false, LyricsMode.none);
      return const _LyricsEmptyState(
        icon: LucideIcons.micVocal,
        title: 'No track playing',
        subtitle: 'Start playing a track to load synced lyrics.',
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
        return const Center(child: CircularProgressIndicator());
      },
      error: (err, _) {
        _clearLyricsCache();
        _syncTickerState(false, LyricsMode.none);
        return _LyricsEmptyState(
          icon: LucideIcons.alertCircle,
          title: 'Could not load lyrics',
          subtitle: err.toString(),
          onRetry: () => ref.invalidate(trackLyricsProvider(track.id)),
        );
      },
      data: (entries) {
        final activeSrv = ref.watch(activeServerProvider);
        final canManageOnzokuLyrics =
            activeSrv?.isOnzoku == true && !track.id.startsWith('fed:');
        final canRefetchOnzokuLyrics =
            activeSrv?.isOnzoku == true && !track.id.startsWith('fed:');
        final onRefetch = canRefetchOnzokuLyrics && !_refetchingLyrics
            ? () => unawaited(_onTapInlineRefetch(track.id))
            : null;
        final onEdit = canManageOnzokuLyrics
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
          return _LyricsEmptyState(
            icon: LucideIcons.micOff,
            title: 'No lyrics found',
            subtitle: 'Neither local tags nor lyric providers returned text.',
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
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
          return _LyricsEmptyState(
            icon: LucideIcons.micOff,
            title: 'No lyrics found',
            subtitle: 'Neither local tags nor lyric providers returned text.',
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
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

        if (prep.instrumental && prep.lines.isEmpty) {
          return _LyricsEmptyState(
            icon: LucideIcons.music,
            title: 'Instrumental',
            subtitle: 'Source marks this recording as instrumental.',
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
          );
        }

        if (prep.mode == LyricsMode.none) {
          return _LyricsEmptyState(
            icon: LucideIcons.micOff,
            title: 'No lyrics lines',
            subtitle: 'Empty lyrics payload returned by server.',
            onRefetch: onRefetch,
            refetching: _refetchingLyrics,
            refetchArmed: _refetchConfirmArmed,
            onEdit: onEdit,
          );
        }

        if (_autoScroll &&
            snap.focusIndex >= 0 &&
            snap.focusIndex != _lastFocusIndex) {
          _lastFocusIndex = snap.focusIndex;
          _centerLine(snap.focusIndex);
        }

        final sourceLabel = _prettyLyricsSource(entry.source);
        final (syncLabel, syncIcon) = switch (prep.mode) {
          LyricsMode.word => ('Word-synced', LucideIcons.sparkles),
          LyricsMode.line => ('Line-synced', LucideIcons.captions),
          LyricsMode.unsynced => ('Unsynced', LucideIcons.alignLeft),
          LyricsMode.none => ('', LucideIcons.alignLeft),
        };
        final footerFontSize = _lyricFontSize(
          context,
          isBg: false,
          fullscreen: widget.fullscreen,
        ) * 0.64;

        final scrollChild = ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              44,
              AppTokens.spaceLg,
              140,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (syncLabel.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            syncIcon,
                            size: 12.5,
                            color: c.text.withValues(alpha: 0.42),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            syncLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.2,
                              color: c.text.withValues(alpha: 0.42),
                            ),
                          ),
                        ],
                      ),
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
                        onSeekMs: _seekToMs,
                      ),
                    ),
                  ),
                if (sourceLabel.isNotEmpty || canManageOnzokuLyrics)
                  Padding(
                    padding: const EdgeInsets.only(top: 28, bottom: 16),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        if (sourceLabel.isNotEmpty)
                          Text(
                            'Provided by $sourceLabel',
                            style: TextStyle(
                              fontSize: footerFontSize.clamp(12.0, 22.0),
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                              color: c.text.withValues(alpha: 0.34),
                            ),
                          ),
                        if (canManageOnzokuLyrics) ...[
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
                                          ? 'Re-fetching...'
                                          : _refetchConfirmArmed
                                          ? 'Tap again to re-fetch'
                                          : 'Re-fetch',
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
                            message: 'Edit synced lyrics',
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

        return Stack(
          children: [
            Listener(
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
            ),
            if (!_autoScroll && prep.mode != LyricsMode.unsynced && !widget.hideToolbar)
              Positioned(
                right: AppTokens.spaceLg,
                bottom: AppTokens.spaceLg,
                child: ActionChip(
                  avatar: Icon(
                    LucideIcons.locateFixed,
                    size: 14,
                    color: c.accent,
                  ),
                  label: const Text('Follow'),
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
    required this.onSeekMs,
  });

  final PreparedLine line;
  final LineTickState? state;
  final bool isUnsynced;
  final bool fullscreen;
  final ValueChanged<int> onSeekMs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phase = state?.phase ?? LinePhase.future;
    final isActive = phase == LinePhase.active;
    final isInstrumental = line.type.toLowerCase() == 'instrumental';

    final textAlign = switch (line.side) {
      1 => TextAlign.center,
      2 => TextAlign.right,
      _ => TextAlign.left,
    };
    final align = switch (line.side) {
      1 => Alignment.center,
      2 => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };

    final topPad = line.isBg ? 3.0 : 10.0;
    final bottomPad = line.isBg ? 8.0 : 10.0;

    return Padding(
      padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
      child: Column(
        crossAxisAlignment: switch (line.side) {
          1 => CrossAxisAlignment.center,
          2 => CrossAxisAlignment.end,
          _ => CrossAxisAlignment.start,
        },
        children: [
          if (line.type.isNotEmpty && !line.isBg) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line.type.toUpperCase(),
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
                      isPastLine: phase == LinePhase.past,
                      isIdleColumn: state != null &&
                          i < state!.columnIdle.length &&
                          state!.columnIdle[i],
                      isBg: line.columns[i].role == 'bg',
                      isInstrumental: isInstrumental,
                      isUnsynced: isUnsynced,
                      fullscreen: fullscreen,
                      textAlign: TextAlign.left,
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
                isPastLine: phase == LinePhase.past,
                isIdleColumn: false,
                isBg: line.isBg,
                isInstrumental: isInstrumental,
                isUnsynced: isUnsynced,
                fullscreen: fullscreen,
                textAlign: textAlign,
                fallbackStartMs: line.start,
                onSeekMs: onSeekMs,
              ),
            ),
        ],
      ),
    );
  }
}

double _lyricFontSize(
  BuildContext context, {
  required bool isBg,
  required bool fullscreen,
}) {
  final size = MediaQuery.sizeOf(context);
  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
  final scaleNorm = textScale > 1.0 ? textScale : 1.0;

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

  final mainFont = visualPx / scaleNorm;
  return isBg ? mainFont * 0.67 : mainFont;
}

String _prettyLyricsSource(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return '';
  if (s == 'lrc.red') return 'LRC.Red';
  if (s == 'lrclib') return 'LRCLIB';
  if (s == 'netease') return 'NetEase';
  if (s == 'qq') return 'QQ Music';
  if (s == 'sidecar' ||
      s == 'stored:sidecar' ||
      s.startsWith('stored:sidecar:')) {
    return 'Local lyrics file';
  }
  if (s == 'embedded' ||
      s == 'stored:embedded' ||
      s.startsWith('stored:')) {
    return 'Embedded tags';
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
    required this.textAlign,
    required this.fallbackStartMs,
    required this.onSeekMs,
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
  final TextAlign textAlign;
  final int? fallbackStartMs;
  final ValueChanged<int> onSeekMs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fontSize = _lyricFontSize(
      context,
      isBg: isBg,
      fullscreen: fullscreen,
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
      height: 1.38,
      fontWeight: isBg ? FontWeight.w500 : FontWeight.w700,
      color: c.text.withValues(alpha: lineAlpha),
    );

    final Widget body;
    if (column.cues.isEmpty || isUnsynced) {
      final text = column.value.trim();
      body = InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: fallbackStartMs != null ? () => onSeekMs(fallbackStartMs!) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            text.isEmpty ? '♪' : text,
            textAlign: textAlign,
            style: baseStyle,
          ),
        ),
      );
    } else if (column.synthetic) {
      final cue = column.cues.first;
      final litColor = c.isLight ? Colors.black : Colors.white;
      // Line-synced lyrics rely on clean editorial contrast rather than a
      // whole-line blur glow (reserving subtle glow strictly for word-synced
      // karaoke sweeps).
      body = InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onSeekMs(cue.start),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            cue.value,
            textAlign: textAlign,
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
      body = InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onSeekMs(seekMs),
        child: Text(
          text.isEmpty ? '♪' : text,
          textAlign: textAlign,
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
              onTap: () => onSeekMs(column.cues[j].start),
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
  final VoidCallback onTap;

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
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onRetry;
  final VoidCallback? onRefetch;
  final bool refetching;
  final bool refetchArmed;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: c.text.withValues(alpha: 0.4)),
            const SizedBox(height: AppTokens.spaceMd),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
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
                alignment: WrapAlignment.center,
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceSm,
                children: [
                  if (onRetry != null)
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(LucideIcons.refreshCw, size: 15),
                      label: const Text('Retry'),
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
                            ? 'Re-fetching...'
                            : refetchArmed
                            ? 'Tap again to re-fetch'
                            : 'Re-fetch lyrics',
                      ),
                    ),
                  if (onEdit != null)
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(LucideIcons.pencil, size: 15),
                      label: const Text('Add / Edit lyrics'),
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
