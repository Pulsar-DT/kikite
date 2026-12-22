import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../../l10n/l10n.dart';
import '../player/ambient_visualizer.dart';
import '../player/lyrics_view.dart';
import '../player/player_widgets.dart';
import 'tv_focus_widgets.dart';

/// Full-screen 10-foot Now Playing & Ambient Screensaver view.
class TvNowPlayingScreen extends ConsumerStatefulWidget {
  const TvNowPlayingScreen({
    super.key,
    this.onBack,
    this.screensaverSeconds = 20,
    this.oledBurnInShift = true,
    this.initialShowVisualizer,
    this.handlePopScope = true,
  });

  final VoidCallback? onBack;
  final int screensaverSeconds;
  final bool oledBurnInShift;

  /// Whether to show the audio visualizer initially. Defaults to `false` on
  /// Android so opening Now Playing on Android TV never triggers a runtime
  /// microphone (`RECORD_AUDIO`) permission prompt unexpectedly.
  final bool? initialShowVisualizer;

  /// Whether this widget registers its own [PopScope]. Set to `false` when
  /// hosted inside [TvShell], which owns the single route-level [PopScope].
  final bool handlePopScope;

  @override
  ConsumerState<TvNowPlayingScreen> createState() => TvNowPlayingScreenState();
}

class TvNowPlayingScreenState extends ConsumerState<TvNowPlayingScreen>
    with SingleTickerProviderStateMixin {
  bool _showQueue = false;
  late bool _showVisualizer;
  bool _screensaverActive = false;
  Timer? _inactivityTimer;
  late final AnimationController _driftController;
  final FocusNode _playPauseFocus = FocusNode(debugLabel: 'tv-np-play-pause');
  final FocusNode _screensaverFocus = FocusNode(debugLabel: 'tv-np-screensaver');

  @override
  void initState() {
    super.initState();
    _showVisualizer =
        widget.initialShowVisualizer ??
        (defaultTargetPlatform != TargetPlatform.android);
    _driftController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 75),
    );
    _syncScreensaverState();
  }

  @override
  void didUpdateWidget(covariant TvNowPlayingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.screensaverSeconds != widget.screensaverSeconds ||
        oldWidget.oledBurnInShift != widget.oledBurnInShift) {
      _syncScreensaverState();
    }
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _driftController.dispose();
    _playPauseFocus.dispose();
    _screensaverFocus.dispose();
    super.dispose();
  }

  void _syncScreensaverState() {
    final pb = ref.read(playbackProvider);
    final enabled = widget.screensaverSeconds > 0 && pb.playing && pb.hasTrack;
    if (!enabled) {
      _inactivityTimer?.cancel();
      if (_screensaverActive) {
        setState(() => _screensaverActive = false);
      }
      if (_driftController.isAnimating) {
        _driftController.stop();
      }
      return;
    }
    if (!_screensaverActive) {
      _armInactivityTimer();
    } else if (widget.oledBurnInShift && !_driftController.isAnimating) {
      unawaited(_driftController.repeat());
    } else if (!widget.oledBurnInShift && _driftController.isAnimating) {
      _driftController.stop();
    }
  }

  void _armInactivityTimer() {
    _inactivityTimer?.cancel();
    final delay = widget.screensaverSeconds;
    if (delay <= 0) return;
    final pb = ref.read(playbackProvider);
    if (!pb.playing || !pb.hasTrack) return;
    _inactivityTimer = Timer(Duration(seconds: delay), () {
      if (!mounted) return;
      final current = ref.read(playbackProvider);
      if (!current.playing || !current.hasTrack || widget.screensaverSeconds <= 0) {
        return;
      }
      setState(() => _screensaverActive = true);
      if (widget.oledBurnInShift && !_driftController.isAnimating) {
        unawaited(_driftController.repeat());
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _screensaverActive &&
            _screensaverFocus.canRequestFocus) {
          _screensaverFocus.requestFocus();
        }
      });
    });
  }

  void _registerActivity({bool wakeOnly = false}) {
    if (_screensaverActive) {
      setState(() => _screensaverActive = false);
      if (_driftController.isAnimating) {
        _driftController.stop();
      }
      if (wakeOnly) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _playPauseFocus.canRequestFocus) {
            _playPauseFocus.requestFocus();
          }
        });
      }
    }
    _armInactivityTimer();
  }

  bool _isMediaKey(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.mediaPlayPause ||
      key == LogicalKeyboardKey.mediaPlay ||
      key == LogicalKeyboardKey.mediaPause ||
      key == LogicalKeyboardKey.mediaTrackNext ||
      key == LogicalKeyboardKey.mediaTrackPrevious ||
      key == LogicalKeyboardKey.mediaStop;

  void handleBack() {
    if (_screensaverActive) {
      _registerActivity(wakeOnly: true);
      return;
    }
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      unawaited(Navigator.maybePop(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pb = ref.watch(playbackProvider);
    final ctrl = ref.read(playbackControllerProvider);
    final ambienceStyle = ref.watch(
      settingsProvider.select((s) => s.ambienceStyle),
    );
    final paletteAsync = ref.watch(playerAmbiencePaletteProvider);
    final coverImageAsync = ref.watch(playerCoverImageProvider);
    final palette =
        paletteAsync.asData?.value ?? AmbiencePalette(c.accent, c.elevated);
    final coverImageProvider =
        coverImageAsync.asData?.value ??
        paletteAsync.asData?.value?.coverImageProvider;
    final dynamicAccent =
        paletteAsync.asData?.value?.controlsColor(false) ?? c.accent;

    ref.listen<bool>(playbackProvider.select((s) => s.playing && s.hasTrack), (
      prev,
      next,
    ) {
      if (prev != next) {
        _syncScreensaverState();
      }
    });

    final track = pb.currentTrack;
    final chromeVisible = !_screensaverActive;

    final body = Focus(
      focusNode: _screensaverFocus,
      canRequestFocus: _screensaverActive,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (_isMediaKey(event.logicalKey)) {
          _registerActivity();
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.escape ||
            (defaultTargetPlatform != TargetPlatform.android &&
                event.logicalKey == LogicalKeyboardKey.goBack)) {
          handleBack();
          return KeyEventResult.handled;
        }
        if (_screensaverActive) {
          _registerActivity(wakeOnly: true);
          return KeyEventResult.handled;
        }
        _registerActivity();
        return KeyEventResult.ignored;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _registerActivity(),
        onPointerHover: (_) => _registerActivity(),
        child: MouseRegion(
          cursor: _screensaverActive
              ? SystemMouseCursors.none
              : SystemMouseCursors.basic,
          child: Material(
            color: Colors.black,
            child: AmbienceBackdrop(
              style: ambienceStyle == AmbienceStyle.none
                  ? AmbienceStyle.blur
                  : ambienceStyle,
              palette: palette,
              coverImageProvider: coverImageProvider,
              isDesktop: true,
              fullBleed: true,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Subtle dark vignette for crisp 10-foot legibility.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.15,
                        colors: [
                          Colors.black.withValues(alpha: 0.34),
                          Colors.black.withValues(alpha: 0.74),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: AnimatedBuilder(
                      animation: _driftController,
                      builder: (context, child) {
                        final Offset drift;
                        if (_screensaverActive && widget.oledBurnInShift) {
                          final theta = _driftController.value * math.pi * 2;
                          drift = Offset(
                            math.sin(theta) * 12.0,
                            math.cos(theta * 0.75) * 10.0,
                          );
                        } else {
                          drift = Offset.zero;
                        }
                        return TweenAnimationBuilder<Offset>(
                          tween: Tween<Offset>(end: drift),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, offset, inner) => Transform.translate(
                            offset: offset,
                            child: inner,
                          ),
                          child: child,
                        );
                      },
                      child: track == null
                          ? _TvEmptyNowPlaying(onBack: handleBack)
                          : _buildContent(
                              context,
                              pb: pb,
                              ctrl: ctrl,
                              track: track,
                              dynamicAccent: dynamicAccent,
                              chromeVisible: chromeVisible,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!widget.handlePopScope) return body;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack();
      },
      child: body,
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required PlaybackState pb,
    required PlaybackController ctrl,
    required Track track,
    required Color dynamicAccent,
    required bool chromeVisible,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final compact = h < 640;

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: (w * 0.04).clamp(20.0, 64.0),
            vertical: compact
                ? (h * 0.025).clamp(10.0, 18.0)
                : (h * 0.035).clamp(16.0, 36.0),
          ),
          child: Column(
            children: [
              // Main 16:9 side-by-side stage
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Left column: artwork, metadata, audio badge, progress bar
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: compact ? AppTokens.spaceXl : AppTokens.space2xl,
                        ),
                        child: LayoutBuilder(
                          builder: (context, leftBox) {
                            final lh = leftBox.maxHeight;
                            final lw = leftBox.maxWidth;
                            final hasAlbum = track.album.isNotEmpty;
                            // Reserve space for title, artist, optional album,
                            // audio badge, progress bar, and vertical gaps so
                            // artwork never causes a bottom overflow on 1080p TVs
                            // (960x540 logical dp) or 720p displays.
                            final reservedTextH = compact
                                ? (hasAlbum ? 174.0 : 154.0)
                                : (hasAlbum ? 232.0 : 206.0);
                            final maxArtByHeight = math.max(
                              88.0,
                              lh - reservedTextH,
                            );
                            final artSize = math
                                .min(
                                  math.min(lw * 0.78, w * 0.30),
                                  maxArtByHeight,
                                )
                                .clamp(88.0, compact ? 240.0 : 400.0);

                            return Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusXl + 4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.55,
                                        ),
                                        blurRadius: compact ? 24 : 36,
                                        offset: Offset(0, compact ? 12 : 18),
                                      ),
                                    ],
                                  ),
                                  child: CoverArtView(
                                    coverIdOrUrl: trackCoverId(track),
                                    size: artSize,
                                    radius: AppTokens.radiusXl,
                                  ),
                                ),
                                SizedBox(
                                  height: compact ? 12 : AppTokens.spaceXl,
                                ),
                                Text(
                                  track.title,
                                  maxLines: compact ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 23 : 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    height: 1.15,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: compact ? 4 : 8),
                                Text(
                                  track.formattedArtist.isNotEmpty
                                      ? track.formattedArtist
                                      : context.l10n.miscUnknownArtist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 16 : 21,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                                if (hasAlbum) ...[
                                  SizedBox(height: compact ? 2 : 4),
                                  Text(
                                    track.year > 0
                                        ? '${track.album} · ${track.year}'
                                        : track.album,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: compact ? 13.5 : 16,
                                      color: Colors.white.withValues(
                                        alpha: 0.62,
                                      ),
                                    ),
                                  ),
                                ],
                                SizedBox(
                                  height: compact ? 8 : AppTokens.spaceMd,
                                ),
                                _TvAudioSpecsBadge(
                                  pb: pb,
                                  track: track,
                                  accentColor: dynamicAccent,
                                ),
                                SizedBox(
                                  height: compact ? 10 : AppTokens.spaceLg,
                                ),
                                _TvProgressBar(
                                  position: pb.position,
                                  duration: pb.duration,
                                  accentColor: dynamicAccent,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    // Right column: synced karaoke lyrics OR Up Next queue
                    Expanded(
                      flex: 6,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        child: _showQueue
                            ? _TvUpNextQueuePanel(
                                key: const ValueKey('tv-np-queue'),
                                pb: pb,
                                ctrl: ctrl,
                                accentColor: dynamicAccent,
                              )
                            : Container(
                                key: const ValueKey('tv-np-lyrics'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppTokens.spaceMd,
                                  vertical: AppTokens.spaceSm,
                                ),
                                child: LyricsView(
                                  hideToolbar: true,
                                  fullscreen: true,
                                  readOnly: true,
                                  displayStyle: LyricsDisplayStyle.scrolling,
                                  karaoke: true,
                                  fontScale: compact ? 1.25 : 1.45,
                                  edgeFade: true,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              // Live 64-band audio visualizer along the bottom
              if (_showVisualizer) ...[
                SizedBox(height: compact ? 8 : AppTokens.spaceMd),
                RepaintBoundary(
                  child: AmbientVisualizerBar(
                    accentColor: dynamicAccent,
                    secondaryColor: Colors.white.withValues(alpha: 0.5),
                    baselineColor: Colors.white.withValues(alpha: 0.14),
                    height: compact ? 36 : 48,
                    barCountOverride: 64,
                  ),
                ),
              ],
              // Transport bar (fades out cleanly in screensaver mode)
              AnimatedSize(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: chromeVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 380),
                  child: IgnorePointer(
                    ignoring: !chromeVisible,
                    child: chromeVisible
                        ? Padding(
                            padding: EdgeInsets.only(
                              top: compact ? 10 : AppTokens.spaceLg,
                            ),
                            child: _TvTransportBar(
                              pb: pb,
                              ctrl: ctrl,
                              accentColor: dynamicAccent,
                              playPauseFocus: _playPauseFocus,
                              showQueue: _showQueue,
                              showVisualizer: _showVisualizer,
                              compact: compact,
                              onToggleQueue: () {
                                _registerActivity();
                                setState(() => _showQueue = !_showQueue);
                              },
                              onToggleVisualizer: () {
                                _registerActivity();
                                setState(
                                  () => _showVisualizer = !_showVisualizer,
                                );
                              },
                              onBack: handleBack,
                            ),
                          )
                        : const SizedBox(width: double.infinity, height: 0),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TvAudioSpecsBadge extends StatelessWidget {
  const _TvAudioSpecsBadge({
    required this.pb,
    required this.track,
    required this.accentColor,
  });

  final PlaybackState pb;
  final Track track;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final eq = pb.effectiveQuality;
    final format =
        eq != null && eq.effectiveFormat.isNotEmpty && eq.effectiveFormat != 'raw'
        ? eq.effectiveFormat.toUpperCase()
        : (track.suffix.isNotEmpty
              ? track.suffix.toUpperCase()
              : context.l10n.miscAudioUpper);
    final kbps = pb.measuredAudioBitrate != null && pb.measuredAudioBitrate! > 0
        ? pb.measuredAudioBitrate!.round()
        : (eq != null && eq.effectiveBitrate > 0
              ? eq.effectiveBitrate
              : track.bitRate);
    final label = pb.qualityChipLabel;

    final parts = <String>[
      label,
      if (format.isNotEmpty) format,
      if (kbps > 0) '$kbps kbps',
      if ((pb.playbackSpeed - 1.0).abs() > 0.01)
        '${pb.playbackSpeed.toStringAsFixed(2)}x',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accentColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.audioLines, size: 14, color: accentColor),
          const SizedBox(width: 8),
          Text(
            parts.join(' · '),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

class _TvProgressBar extends StatelessWidget {
  const _TvProgressBar({
    required this.position,
    required this.duration,
    required this.accentColor,
  });

  final Duration position;
  final Duration duration;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final totalMs = duration.inMilliseconds;
    final posMs = position.inMilliseconds.clamp(
      0,
      totalMs > 0 ? totalMs : 0,
    );
    final progress = totalMs > 0 ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 6,
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatDuration(position),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
            Text(
              formatDuration(duration),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: Colors.white.withValues(alpha: 0.62),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TvUpNextQueuePanel extends StatelessWidget {
  const _TvUpNextQueuePanel({
    super.key,
    required this.pb,
    required this.ctrl,
    required this.accentColor,
  });

  final PlaybackState pb;
  final PlaybackController ctrl;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = pb.queue.items;
    final currentIndex = pb.queue.currentIndex;

    if (items.isEmpty) {
      return Center(
        child: Text(
          l10n.miscQueueIsEmpty,
          style: TextStyle(
            fontSize: 20,
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
          child: Row(
            children: [
              Icon(LucideIcons.listMusic, size: 20, color: accentColor),
              const SizedBox(width: 10),
              Text(
                l10n.miscUpNextCount(items.length),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final item = items[idx];
              final isCurrent = idx == currentIndex;
              return TvFocusableTile(
                selected: isCurrent,
                accentColor: accentColor,
                onTap: () => unawaited(ctrl.jumpToQueueIndex(idx)),
                leading: CoverArtView(
                  coverIdOrUrl: trackCoverId(item.track),
                  size: 48,
                  radius: AppTokens.radiusSm,
                ),
                title: Text(
                  item.track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  item.track.formattedArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  item.track.formattedDuration,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TvTransportBar extends StatelessWidget {
  const _TvTransportBar({
    required this.pb,
    required this.ctrl,
    required this.accentColor,
    required this.playPauseFocus,
    required this.showQueue,
    required this.showVisualizer,
    required this.compact,
    required this.onToggleQueue,
    required this.onToggleVisualizer,
    required this.onBack,
  });

  final PlaybackState pb;
  final PlaybackController ctrl;
  final Color accentColor;
  final FocusNode playPauseFocus;
  final bool showQueue;
  final bool showVisualizer;
  final bool compact;
  final VoidCallback onToggleQueue;
  final VoidCallback onToggleVisualizer;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repeatMode = pb.queue.repeatMode;
    final repeatIcon = repeatMode == RepeatMode.one
        ? LucideIcons.repeat1
        : LucideIcons.repeat;
    final repeatTooltip = switch (repeatMode) {
      RepeatMode.off => l10n.playerRepeatOff,
      RepeatMode.all => l10n.playerRepeatAll,
      RepeatMode.one => l10n.playerRepeatOne,
    };
    final gap = compact ? AppTokens.spaceSm : AppTokens.spaceMd;
    final primarySize = compact ? 54.0 : 66.0;
    final skipSize = compact ? 46.0 : 56.0;
    final smallSize = compact ? 44.0 : 52.0;
    final pillPadding = compact
        ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
        : null;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TvFocusableButton(
          icon: LucideIcons.arrowLeft,
          label: l10n.commonBack,
          accentColor: accentColor,
          padding: pillPadding,
          onPressed: onBack,
        ),
        const Spacer(),
        TvFocusableButton(
          icon: LucideIcons.shuffle,
          tooltip: l10n.miscToggleShuffleLower,
          selected: pb.queue.shuffled,
          accentColor: accentColor,
          circular: true,
          size: smallSize,
          iconSize: compact ? 19 : 22,
          onPressed: () => unawaited(ctrl.toggleShuffle()),
        ),
        SizedBox(width: gap),
        TvFocusableButton(
          icon: LucideIcons.skipBack,
          tooltip: l10n.miscPreviousTrackLower,
          accentColor: accentColor,
          circular: true,
          size: skipSize,
          iconSize: compact ? 20 : 24,
          onPressed: () => unawaited(ctrl.previous()),
        ),
        SizedBox(width: gap),
        TvFocusableButton(
          focusNode: playPauseFocus,
          autofocus: true,
          icon: pb.playing ? LucideIcons.pause : LucideIcons.play,
          tooltip: pb.playing ? l10n.commonPause : l10n.commonPlay,
          isPrimary: true,
          circular: true,
          size: primarySize,
          iconSize: compact ? 24 : 28,
          accentColor: accentColor,
          onPressed: () => unawaited(ctrl.togglePlayPause()),
        ),
        SizedBox(width: gap),
        TvFocusableButton(
          icon: LucideIcons.skipForward,
          tooltip: l10n.miscNextTrackLower,
          accentColor: accentColor,
          circular: true,
          size: skipSize,
          iconSize: compact ? 20 : 24,
          onPressed: () => unawaited(ctrl.next()),
        ),
        SizedBox(width: gap),
        TvFocusableButton(
          icon: repeatIcon,
          tooltip: repeatTooltip,
          selected: repeatMode != RepeatMode.off,
          accentColor: accentColor,
          circular: true,
          size: smallSize,
          iconSize: compact ? 19 : 22,
          onPressed: () => unawaited(ctrl.cycleRepeatMode()),
        ),
        const Spacer(),
        TvFocusableButton(
          icon: showQueue ? LucideIcons.micVocal : LucideIcons.listMusic,
          label: showQueue ? l10n.playerLyrics : l10n.commonQueue,
          selected: showQueue,
          accentColor: accentColor,
          padding: pillPadding,
          onPressed: onToggleQueue,
        ),
        SizedBox(width: gap),
        TvFocusableButton(
          icon: LucideIcons.audioLines,
          label: l10n.miscVisualizer,
          selected: showVisualizer,
          accentColor: accentColor,
          padding: pillPadding,
          onPressed: onToggleVisualizer,
        ),
      ],
    );
  }
}

class _TvEmptyNowPlaying extends StatelessWidget {
  const _TvEmptyNowPlaying({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.disc3,
            size: 72,
            color: Colors.white.withValues(alpha: 0.35),
          ),
          const SizedBox(height: AppTokens.spaceLg),
          Text(
            l10n.miscNothingPlayingYet,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            l10n.miscNothingPlayingTvSubtitle,
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: AppTokens.spaceXl),
          TvFocusableButton(
            autofocus: true,
            isPrimary: true,
            icon: LucideIcons.arrowLeft,
            label: l10n.miscBrowseMusic,
            onPressed: onBack,
          ),
        ],
      ),
    );
  }
}
