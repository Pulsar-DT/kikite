import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/desktop/window_controls.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../../l10n/l10n.dart';
import '../../shared/desktop_window_chrome.dart';

/// Dedicated compact desktop mini-player surface (~340x480, responsive down to
/// ~300x180 without overflow), shown by [AppShell] when
/// [DesktopWindow.miniPlayerModeNotifier] is active.
class MiniPlayerSurface extends ConsumerStatefulWidget {
  const MiniPlayerSurface({super.key});

  @override
  ConsumerState<MiniPlayerSurface> createState() => _MiniPlayerSurfaceState();
}

class _MiniPlayerSurfaceState extends ConsumerState<MiniPlayerSurface> {
  bool _showUpNext = false;

  void _toggleUpNext() {
    AppHaptics.selection();
    setState(() => _showUpNext = !_showUpNext);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final palette = ref.watch(ambiencePaletteProvider);
    final ambienceStyle = ref.watch(
      settingsProvider.select((s) => s.ambienceStyle),
    );
    final effectiveAmbience = ambienceStyle == AmbienceStyle.none
        ? AmbienceStyle.coverBlur
        : ambienceStyle;

    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    final buffering = ref.watch(playbackProvider.select((s) => s.buffering));
    final hasNext = ref.watch(playbackProvider.select((s) => s.queue.hasNext));
    final shuffled = ref.watch(
      playbackProvider.select((s) => s.queue.shuffled),
    );
    final repeatMode = ref.watch(
      playbackProvider.select((s) => s.queue.repeatMode),
    );
    final upNextCount = ref.watch(
      playbackProvider.select((s) => s.queue.upNext.length),
    );
    final queueLength = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final currentIndex = ref.watch(
      playbackProvider.select((s) => s.queue.currentIndex),
    );
    final volume = ref.watch(playbackProvider.select((s) => s.volume));

    return Material(
      key: const ValueKey('mini_player_surface'),
      color: c.bg,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: c.line.withValues(alpha: 0.45)),
        ),
        child: AmbienceBackdrop(
          style: effectiveAmbience,
          palette: palette,
          coverImageProvider: palette?.coverImageProvider,
          isDesktop: true,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalH = constraints.maxHeight;
                final totalW = constraints.maxWidth;
                final headerHeight = totalH < 230 ? 30.0 : 36.0;
                final bodyHeight = math.max(0.0, totalH - headerHeight);
                final isUltraCompact = bodyHeight < 220;

                return Column(
                  children: [
                    _MiniPlayerHeader(
                      height: headerHeight,
                      showUpNext: _showUpNext,
                      queueLabel: queueLength > 0 && currentIndex >= 0
                          ? '${currentIndex + 1}/$queueLength'
                          : null,
                      onToggleUpNext: _toggleUpNext,
                    ),
                    Expanded(
                      child: _showUpNext
                          ? _MiniPlayerUpNextDrawer(
                              track: track,
                              playing: playing,
                              bodyHeight: bodyHeight,
                              onClose: _toggleUpNext,
                            )
                          : isUltraCompact
                              ? _UltraCompactBody(
                                  track: track,
                                  playing: playing,
                                  buffering: buffering,
                                  hasNext: hasNext,
                                  volume: volume,
                                  availWidth: totalW,
                                  availHeight: bodyHeight,
                                )
                              : _PortraitBody(
                                  track: track,
                                  playing: playing,
                                  buffering: buffering,
                                  hasNext: hasNext,
                                  shuffled: shuffled,
                                  repeatMode: repeatMode,
                                  volume: volume,
                                  upNextCount: upNextCount,
                                  availWidth: totalW,
                                  availHeight: bodyHeight,
                                  onToggleUpNext: _toggleUpNext,
                                ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniPlayerHeader extends StatelessWidget {
  const _MiniPlayerHeader({
    required this.height,
    required this.showUpNext,
    required this.queueLabel,
    required this.onToggleUpNext,
  });

  final double height;
  final bool showUpNext;
  final String? queueLabel;
  final VoidCallback onToggleUpNext;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.shellSurface.withValues(alpha: 0.72),
        border: Border(bottom: BorderSide(color: c.line.withValues(alpha: 0.5))),
      ),
      child: DesktopWindowDragArea(
        enabled: DesktopWindow.isSupported,
        onDoubleTap: () => unawaited(DesktopWindow.setMiniPlayerMode(false)),
        child: Row(
          children: [
            const SizedBox(width: 10),
            const KikiteLogo(size: 14),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      showUpNext ? l10n.playerUpNext : l10n.navNowPlaying,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.text.withValues(alpha: 0.86),
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                  if (queueLabel != null && !showUpNext) ...[
                    const SizedBox(width: 6),
                    Text(
                      queueLabel!,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: c.dim,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: DesktopWindow.alwaysOnTopNotifier,
              builder: (context, pinned, _) {
                return _HeaderIconButton(
                  key: const ValueKey('mini_player_pin_button'),
                  tooltip: pinned
                      ? 'Unpin from top'
                      : 'Pin always on top',
                  icon: pinned ? LucideIcons.pin : LucideIcons.pinOff,
                  color: pinned ? c.accent : c.dim,
                  onTap: () {
                    AppHaptics.selection();
                    unawaited(DesktopWindow.toggleAlwaysOnTop());
                  },
                );
              },
            ),
            _HeaderIconButton(
              key: const ValueKey('mini_player_queue_button'),
              tooltip: l10n.playerUpNext,
              icon: LucideIcons.listMusic,
              color: showUpNext ? c.accent : c.dim,
              onTap: onToggleUpNext,
            ),
            _HeaderIconButton(
              key: const ValueKey('mini_player_exit_button'),
              tooltip: l10n.miscExitMiniPlayer,
              icon: LucideIcons.maximize2,
              color: c.dim,
              onTap: () {
                AppHaptics.selection();
                unawaited(DesktopWindow.setMiniPlayerMode(false));
              },
            ),
            _HeaderIconButton(
              key: const ValueKey('mini_player_close_button'),
              tooltip: l10n.commonClose,
              icon: LucideIcons.x,
              color: c.dim,
              isClose: true,
              onTap: () => unawaited(DesktopWindow.close()),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatefulWidget {
  const _HeaderIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
    this.isClose = false,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool isClose;

  @override
  State<_HeaderIconButton> createState() => _HeaderIconButtonState();
}

class _HeaderIconButtonState extends State<_HeaderIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = _hovered
        ? (widget.isClose
            ? c.err.withValues(alpha: 0.9)
            : c.text.withValues(alpha: 0.12))
        : Colors.transparent;
    final fg = _hovered
        ? (widget.isClose ? Colors.white : c.text)
        : widget.color;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        label: widget.tooltip,
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              width: 30,
              height: double.infinity,
              color: bg,
              alignment: Alignment.center,
              child: Icon(widget.icon, size: 13.5, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

class _PortraitBody extends ConsumerWidget {
  const _PortraitBody({
    required this.track,
    required this.playing,
    required this.buffering,
    required this.hasNext,
    required this.shuffled,
    required this.repeatMode,
    required this.volume,
    required this.upNextCount,
    required this.availWidth,
    required this.availHeight,
    required this.onToggleUpNext,
  });

  final Track? track;
  final bool playing;
  final bool buffering;
  final bool hasNext;
  final bool shuffled;
  final RepeatMode repeatMode;
  final double volume;
  final int upNextCount;
  final double availWidth;
  final double availHeight;
  final VoidCallback onToggleUpNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final ctrl = ref.read(playbackControllerProvider);
    final showUtilityRow = availHeight >= 315;
    final showSecondaryTransport = availWidth >= 285;
    final maxArtSize = math.min(availWidth - 40.0, 224.0).clamp(64.0, 224.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxArtSize,
                  maxHeight: maxArtSize,
                ),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, artConstraints) {
                      final side = math.min(
                        artConstraints.maxWidth,
                        artConstraints.maxHeight,
                      );
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusLg,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.34),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: CoverArtView(
                          coverIdOrUrl: track?.coverArt ?? '',
                          size: side,
                          radius: AppTokens.radiusLg,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MarqueeText(
                      track?.title ?? l10n.playerNothingPlaying,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track?.artist.isNotEmpty == true
                          ? track!.artist
                          : (track?.album ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.dim,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              _MiniSurfaceStarButton(track: track),
            ],
          ),
          const SizedBox(height: 8),
          _MiniSurfaceSeekBar(track: track, showTimestamps: true),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (showSecondaryTransport)
                IconButton(
                  tooltip: shuffled
                      ? l10n.playerShuffleOn
                      : l10n.playerShuffleOff,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: track != null ? ctrl.toggleShuffle : null,
                  icon: Icon(
                    LucideIcons.shuffle,
                    size: 15,
                    color: shuffled ? c.accent : c.dim,
                  ),
                ),
              IconButton(
                key: const ValueKey('mini_player_prev_button'),
                tooltip: l10n.commonPrevious,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 38,
                  height: 38,
                ),
                padding: EdgeInsets.zero,
                onPressed: track != null ? ctrl.previous : null,
                icon: Icon(
                  LucideIcons.skipBack,
                  size: 19,
                  color: track != null ? c.text : c.faint,
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: playing ? l10n.commonPause : l10n.commonPlay,
                button: true,
                child: Tooltip(
                  message: playing ? l10n.commonPause : l10n.commonPlay,
                  excludeFromSemantics: true,
                  child: FilledButton(
                    key: const ValueKey('mini_player_play_pause_button'),
                    onPressed: track != null ? ctrl.togglePlayPause : null,
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: buffering && track != null
                        ? SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onAccent,
                            ),
                          )
                        : Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 24,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('mini_player_next_button'),
                tooltip: l10n.commonNext,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 38,
                  height: 38,
                ),
                padding: EdgeInsets.zero,
                onPressed: track != null && hasNext ? () => ctrl.next() : null,
                icon: Icon(
                  LucideIcons.skipForward,
                  size: 19,
                  color: track != null && hasNext ? c.text : c.faint,
                ),
              ),
              if (showSecondaryTransport)
                IconButton(
                  tooltip: repeatMode == RepeatMode.one
                      ? l10n.playerRepeatOne
                      : (repeatMode == RepeatMode.all
                            ? l10n.playerRepeatAll
                            : l10n.playerRepeatOff),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: track != null ? ctrl.cycleRepeatMode : null,
                  icon: Icon(
                    repeatMode == RepeatMode.one
                        ? LucideIcons.repeat1
                        : LucideIcons.repeat,
                    size: 15,
                    color: repeatMode != RepeatMode.off ? c.accent : c.dim,
                  ),
                ),
            ],
          ),
          if (showUtilityRow) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  key: const ValueKey('mini_player_mute_button'),
                  tooltip: volume > 0 ? l10n.playerMute : l10n.playerUnmute,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    final target = volume > 0 ? 0.0 : 1.0;
                    unawaited(ctrl.setVolume(target));
                    unawaited(
                      ref.read(settingsProvider.notifier).setVolume(target),
                    );
                  },
                  icon: Icon(
                    volume == 0
                        ? LucideIcons.volumeX
                        : (volume < 0.5
                              ? LucideIcons.volume1
                              : LucideIcons.volume2),
                    size: 15,
                    color: c.dim,
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: _miniSliderTheme(context),
                    child: Semantics(
                      label: l10n.playerVolume,
                      child: Slider(
                        value: volume.clamp(0.0, 1.0),
                        semanticFormatterCallback: (v) =>
                            '${(v * 100).round()}%',
                        onChanged: ctrl.setVolume,
                        onChangeEnd: (v) =>
                            ref.read(settingsProvider.notifier).setVolume(v),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: onToggleUpNext,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.card.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.line.withValues(alpha: 0.65)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.listMusic, size: 12, color: c.dim),
                        const SizedBox(width: 4),
                        Text(
                          upNextCount > 0
                              ? '${l10n.playerUpNext} · $upNextCount'
                              : l10n.playerUpNext,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: c.text.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _UltraCompactBody extends ConsumerWidget {
  const _UltraCompactBody({
    required this.track,
    required this.playing,
    required this.buffering,
    required this.hasNext,
    required this.volume,
    required this.availWidth,
    required this.availHeight,
  });

  final Track? track;
  final bool playing;
  final bool buffering;
  final bool hasNext;
  final double volume;
  final double availWidth;
  final double availHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final ctrl = ref.read(playbackControllerProvider);
    final artSize = math.min(54.0, availHeight * 0.34).clamp(34.0, 54.0);
    final showTimestamps = availHeight >= 158;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              CoverArtView(
                coverIdOrUrl: track?.coverArt ?? '',
                size: artSize,
                radius: AppTokens.radiusSm,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MarqueeText(
                      track?.title ?? l10n.playerNothingPlaying,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      track?.artist.isNotEmpty == true
                          ? track!.artist
                          : (track?.album ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.dim),
                    ),
                  ],
                ),
              ),
              _MiniSurfaceStarButton(track: track, compact: true),
            ],
          ),
          _MiniSurfaceSeekBar(track: track, showTimestamps: showTimestamps),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const ValueKey('mini_player_prev_button'),
                tooltip: l10n.commonPrevious,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                padding: EdgeInsets.zero,
                onPressed: track != null ? ctrl.previous : null,
                icon: Icon(
                  LucideIcons.skipBack,
                  size: 17,
                  color: track != null ? c.text : c.faint,
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: playing ? l10n.commonPause : l10n.commonPlay,
                button: true,
                child: FilledButton(
                  key: const ValueKey('mini_player_play_pause_button'),
                  onPressed: track != null ? ctrl.togglePlayPause : null,
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(36, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: buffering && track != null
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.onAccent,
                          ),
                        )
                      : Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('mini_player_next_button'),
                tooltip: l10n.commonNext,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                padding: EdgeInsets.zero,
                onPressed: track != null && hasNext ? () => ctrl.next() : null,
                icon: Icon(
                  LucideIcons.skipForward,
                  size: 17,
                  color: track != null && hasNext ? c.text : c.faint,
                ),
              ),
              if (availWidth >= 270) ...[
                const SizedBox(width: 8),
                IconButton(
                  key: const ValueKey('mini_player_mute_button'),
                  tooltip: volume > 0 ? l10n.playerMute : l10n.playerUnmute,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    final target = volume > 0 ? 0.0 : 1.0;
                    unawaited(ctrl.setVolume(target));
                    unawaited(
                      ref.read(settingsProvider.notifier).setVolume(target),
                    );
                  },
                  icon: Icon(
                    volume == 0
                        ? LucideIcons.volumeX
                        : (volume < 0.5
                              ? LucideIcons.volume1
                              : LucideIcons.volume2),
                    size: 15,
                    color: c.dim,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniPlayerUpNextDrawer extends ConsumerWidget {
  const _MiniPlayerUpNextDrawer({
    required this.track,
    required this.playing,
    required this.bodyHeight,
    required this.onClose,
  });

  final Track? track;
  final bool playing;
  final double bodyHeight;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final ctrl = ref.read(playbackControllerProvider);
    final queue = ref.watch(playbackProvider.select((s) => s.queue));
    final upNext = queue.upNext;
    final startIdx = queue.currentIndex >= 0 ? queue.currentIndex + 1 : 0;

    return Column(
      key: const ValueKey('mini_player_up_next_drawer'),
      children: [
        if (track != null && bodyHeight >= 145)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: c.card.withValues(alpha: 0.55),
              border: Border(
                bottom: BorderSide(color: c.line.withValues(alpha: 0.5)),
              ),
            ),
            child: Row(
              children: [
                CoverArtView(
                  coverIdOrUrl: track!.coverArt,
                  size: 32,
                  radius: AppTokens.radiusSm,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track!.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                      Text(
                        track!.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.dim),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: playing ? l10n.commonPause : l10n.commonPlay,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: ctrl.togglePlayPause,
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 18,
                    color: c.accent,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: upNext.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.playerNothingPlaying,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: c.dim),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: upNext.length,
                  itemExtent: 46,
                  itemBuilder: (context, idx) {
                    final item = upNext[idx];
                    final realIndex = startIdx + idx;
                    return InkWell(
                      onTap: () {
                        AppHaptics.selection();
                        unawaited(ctrl.jumpToQueueIndex(realIndex));
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            CoverArtView(
                              coverIdOrUrl: item.track.coverArt,
                              size: 30,
                              radius: 4,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: c.text,
                                    ),
                                  ),
                                  Text(
                                    item.track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.plrRemoveFromQueue,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 26,
                                height: 26,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                AppHaptics.selection();
                                unawaited(ctrl.removeQueueItem(realIndex));
                              },
                              icon: Icon(
                                LucideIcons.x,
                                size: 13,
                                color: c.faint,
                              ),
                            ),
                          ],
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

class _MiniSurfaceSeekBar extends ConsumerStatefulWidget {
  const _MiniSurfaceSeekBar({
    required this.track,
    required this.showTimestamps,
  });

  final Track? track;
  final bool showTimestamps;

  @override
  ConsumerState<_MiniSurfaceSeekBar> createState() =>
      _MiniSurfaceSeekBarState();
}

class _MiniSurfaceSeekBarState extends ConsumerState<_MiniSurfaceSeekBar> {
  double? _dragFraction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ctrl = ref.read(playbackControllerProvider);
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final track = widget.track;
    final totalMs = dur.inMilliseconds > 0
        ? dur.inMilliseconds
        : (track != null && track.duration > 0 ? track.duration * 1000 : 0);
    final liveFraction = totalMs > 0
        ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    final value = (_dragFraction ?? liveFraction).clamp(0.0, 1.0);
    final displayPos = _dragFraction != null && totalMs > 0
        ? Duration(milliseconds: (_dragFraction! * totalMs).round())
        : pos;
    final totalDur = Duration(milliseconds: totalMs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: _miniSliderTheme(context),
          child: Slider(
            key: const ValueKey('mini_player_seek_slider'),
            value: value,
            onChanged: track != null && totalMs > 0
                ? (v) => setState(() => _dragFraction = v)
                : null,
            onChangeEnd: track != null && totalMs > 0
                ? (v) {
                    setState(() => _dragFraction = null);
                    unawaited(
                      ctrl.seek(Duration(milliseconds: (v * totalMs).round())),
                    );
                  }
                : null,
          ),
        ),
        if (widget.showTimestamps)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatDuration(displayPos),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: c.dim,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  formatDuration(totalDur),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: c.dim,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MiniSurfaceStarButton extends ConsumerStatefulWidget {
  const _MiniSurfaceStarButton({
    required this.track,
    this.compact = false,
  });

  final Track? track;
  final bool compact;

  @override
  ConsumerState<_MiniSurfaceStarButton> createState() =>
      _MiniSurfaceStarButtonState();
}

class _MiniSurfaceStarButtonState
    extends ConsumerState<_MiniSurfaceStarButton> {
  bool? _starredOverride;
  bool _pending = false;

  @override
  void didUpdateWidget(covariant _MiniSurfaceStarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track?.id != widget.track?.id ||
        oldWidget.track?.starred != widget.track?.starred) {
      _starredOverride = null;
    }
  }

  Future<void> _toggle() async {
    final track = widget.track;
    if (track == null || _pending) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final ctrl = ref.read(playbackControllerProvider);
    AppHaptics.medium();
    final current = _starredOverride ?? track.starred.isNotEmpty;
    final next = !current;
    setState(() {
      _starredOverride = next;
      _pending = true;
    });
    ctrl.updateTrackStarred(track.id, next);
    try {
      if (next) {
        await client.star(id: track.id);
      } else {
        await client.unstar(id: track.id);
      }
      if (!mounted) return;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        final cache = ref.read(serverCacheProvider);
        cache.invalidate(srv.id, 'starred');
        cache.invalidate(srv.id, 'libraryOverview');
      }
      ref.invalidate(starredProvider);
      ref.invalidate(libraryOverviewProvider);
    } catch (e) {
      ctrl.updateTrackStarred(track.id, current);
      if (!mounted) return;
      if (widget.track?.id == track.id) {
        setState(() => _starredOverride = current);
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.plrCouldNotUpdateFavorite('$e')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _pending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final track = widget.track;
    final hasClient = ref.watch(subsonicClientProvider) != null;
    final enabled = track != null && hasClient;
    final isStarred =
        track != null && (_starredOverride ?? track.starred.isNotEmpty);
    final size = widget.compact ? 28.0 : 32.0;

    return IconButton(
      key: const ValueKey('mini_player_favorite_button'),
      tooltip: isStarred
          ? context.l10n.plrRemoveFavorite
          : context.l10n.plrFavoriteTrack,
      visualDensity: VisualDensity.compact,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      padding: EdgeInsets.zero,
      onPressed: enabled ? _toggle : null,
      icon: Icon(
        isStarred ? Icons.favorite_rounded : LucideIcons.heart,
        size: widget.compact ? 15 : 17,
        color: isStarred ? c.accent : (enabled ? c.dim : c.faint),
      ),
    );
  }
}

SliderThemeData _miniSliderTheme(BuildContext context) {
  final c = context.colors;
  return SliderTheme.of(context).copyWith(
    trackHeight: 3,
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
    overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
    activeTrackColor: c.accent,
    inactiveTrackColor: c.text.withValues(alpha: 0.16),
    thumbColor: c.accent,
    overlayColor: c.accent.withValues(alpha: 0.2),
  );
}
