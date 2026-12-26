import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/haptics.dart';
import '../../../core/theme/tokens.dart';
import '../workspace_layout.dart';
import 'workspace_tile_colors.dart';

/// A [RoundedRectSliderTrackShape] that spans the full horizontal width of its
/// parent without default overlay/thumb inset, so the progress track aligns
/// flush with timestamps placed above or below it.
class EdgeToEdgeSliderTrackShape extends RoundedRectSliderTrackShape {
  const EdgeToEdgeSliderTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final trackHeight = sliderTheme.trackHeight ?? 2.0;
    final trackTop = offset.dy + (parentBox.size.height - trackHeight) / 2;
    return Rect.fromLTWH(
      offset.dx,
      trackTop,
      parentBox.size.width,
      trackHeight,
    );
  }
}

/// Standalone atomic Seekbar module supporting `slider`, `thick_pill`,
/// `waveform`, and `minimal_line` styles with configurable timestamp placement
/// (`below`, `inline`, `above`, `hidden`) and remaining-time display.
class WorkspaceSeekbarModule extends ConsumerStatefulWidget {
  const WorkspaceSeekbarModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  ConsumerState<WorkspaceSeekbarModule> createState() =>
      _WorkspaceSeekbarModuleState();
}

class _WorkspaceSeekbarModuleState
    extends ConsumerState<WorkspaceSeekbarModule> {
  double? _scrubMs;
  bool _dragging = false;
  bool _hovering = false;
  String _lastTrackId = '';

  void _cancelScrub() {
    if (!_dragging && _scrubMs == null) return;
    setState(() {
      _scrubMs = null;
      _dragging = false;
    });
  }

  void _commitSeek(double ms) {
    setState(() {
      _scrubMs = null;
      _dragging = false;
    });
    unawaited(
      ref
          .read(playbackControllerProvider)
          .seek(Duration(milliseconds: ms.round())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          position: s.position,
          duration: s.duration,
          buffer: s.buffer,
          trackId: s.currentTrack?.id ?? '',
        ),
      ),
    );
    if (_lastTrackId != pb.trackId) {
      _lastTrackId = pb.trackId;
      _scrubMs = null;
      _dragging = false;
    }
    final durationMs = math.max(1.0, pb.duration.inMilliseconds.toDouble());
    final posMs = (_scrubMs ?? pb.position.inMilliseconds.toDouble()).clamp(
      0.0,
      durationMs,
    );
    final bufMs = pb.buffer.inMilliseconds.toDouble().clamp(0.0, durationMs);
    final progress = (posMs / durationMs).clamp(0.0, 1.0);
    final bufferProgress = (bufMs / durationMs).clamp(0.0, 1.0);

    final style = widget.tile.seekbarStyle;
    final tsPos = widget.tile.timestampPosition;
    final remainingMs = math.max(0.0, durationMs - posMs);

    final leftTime = formatWorkspaceDuration(
      Duration(milliseconds: posMs.round()),
    );
    final rightTime = widget.tile.showRemainingTime
        ? formatWorkspaceDuration(
            Duration(milliseconds: remainingMs.round()),
            negative: true,
          )
        : formatWorkspaceDuration(pb.duration);

    final accent = widget.tileColors.accent;
    final bufferedColor = accent.withValues(alpha: 0.44);
    final inactive = accent.withValues(alpha: 0.20);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final scale = AppScale.of(context);
        final timeFontSize = (11.0 * scale).clamp(9.5, 14.0);
        final canShowStackedTs = h >= 34 && tsPos != 'hidden';
        final canShowInlineTs = w >= 120 && tsPos == 'inline';

        Widget buildTimestampRow() => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              leftTime,
              maxLines: 1,
              style: TextStyle(
                fontSize: timeFontSize,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: widget.tileColors.dim,
              ),
            ),
            Text(
              rightTime,
              maxLines: 1,
              style: TextStyle(
                fontSize: timeFontSize,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: widget.tileColors.dim,
              ),
            ),
          ],
        );

        Widget buildBar(double availableHeight) {
          switch (style) {
            case 'thick_pill':
              return _InteractivePillSeekbar(
                progress: progress,
                bufferProgress: bufferProgress,
                activeColor: accent,
                bufferedColor: bufferedColor,
                inactiveColor: inactive,
                dragging: _dragging,
                barHeight: _dragging
                    ? math.min(11.0, availableHeight * 0.55).clamp(6.0, 11.0)
                    : math.min(6.5, availableHeight * 0.38).clamp(4.5, 7.0),
                onDragStart: (frac) {
                  AppHaptics.selection();
                  setState(() {
                    _dragging = true;
                    _scrubMs = frac * durationMs;
                  });
                },
                onDragUpdate: (frac) =>
                    setState(() => _scrubMs = frac * durationMs),
                onDragEnd: (frac) => _commitSeek(frac * durationMs),
                onDragCancel: _cancelScrub,
              );

            case 'waveform':
              return _InteractiveWaveformSeekbar(
                seedKey: pb.trackId,
                progress: progress,
                bufferProgress: bufferProgress,
                activeColor: accent,
                bufferedColor: bufferedColor,
                inactiveColor: inactive,
                maxHeight: math.min(36.0, availableHeight).clamp(14.0, 36.0),
                onDragStart: (frac) {
                  AppHaptics.selection();
                  setState(() {
                    _dragging = true;
                    _scrubMs = frac * durationMs;
                  });
                },
                onDragUpdate: (frac) =>
                    setState(() => _scrubMs = frac * durationMs),
                onDragEnd: (frac) => _commitSeek(frac * durationMs),
                onDragCancel: _cancelScrub,
              );

            case 'minimal_line':
              return MouseRegion(
                onEnter: (_) => setState(() => _hovering = true),
                onExit: (_) => setState(() => _hovering = false),
                child: _InteractivePillSeekbar(
                  progress: progress,
                  bufferProgress: bufferProgress,
                  activeColor: accent,
                  bufferedColor: bufferedColor,
                  inactiveColor: inactive,
                  dragging: _dragging,
                  barHeight: (_dragging || _hovering) ? 4.0 : 2.5,
                  showThumb: _dragging || _hovering,
                  edgeToEdge: true,
                  onDragStart: (frac) {
                    setState(() {
                      _dragging = true;
                      _scrubMs = frac * durationMs;
                    });
                  },
                  onDragUpdate: (frac) =>
                      setState(() => _scrubMs = frac * durationMs),
                  onDragEnd: (frac) => _commitSeek(frac * durationMs),
                  onDragCancel: _cancelScrub,
                ),
              );

            case 'slider':
            default:
              final trackH = (3.2 * scale).clamp(2.5, 5.0);
              final thumbR = (5.2 * scale).clamp(4.5, 8.0);
              final overlayR = (10.5 * scale).clamp(8.0, 15.0);
              return SizedBox(
                height: math.min(28.0, availableHeight).clamp(12.0, 28.0),
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: trackH,
                    trackShape: const EdgeToEdgeSliderTrackShape(),
                    thumbShape: RoundSliderThumbShape(
                      enabledThumbRadius: thumbR,
                    ),
                    overlayShape: RoundSliderOverlayShape(
                      overlayRadius: overlayR,
                    ),
                    padding: EdgeInsets.zero,
                    activeTrackColor: accent,
                    secondaryActiveTrackColor: bufferedColor,
                    inactiveTrackColor: inactive,
                    thumbColor: accent,
                  ),
                  child: Slider(
                    padding: EdgeInsets.zero,
                    value: posMs,
                    secondaryTrackValue: bufMs > posMs ? bufMs : null,
                    min: 0,
                    max: durationMs,
                    onChanged: (v) => setState(() {
                      _dragging = true;
                      _scrubMs = v;
                    }),
                    onChangeEnd: _commitSeek,
                  ),
                ),
              );
          }
        }

        final hPad = style == 'minimal_line' ? 0.0 : (w < 140 ? 6.0 : 12.0);

        if (canShowInlineTs) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
            child: Center(
              child: Row(
                children: [
                  Text(
                    leftTime,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: timeFontSize,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: widget.tileColors.dim,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: buildBar(math.max(16.0, h - 4))),
                  const SizedBox(width: 8),
                  Text(
                    rightTime,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: timeFontSize,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: widget.tileColors.dim,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final tsBlockH = (timeFontSize * 1.45) + 3.0;
        final barMaxH = canShowStackedTs
            ? math.max(12.0, h - tsBlockH - 6.0)
            : math.max(12.0, h - 4.0);

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canShowStackedTs && tsPos == 'above') ...[
                buildTimestampRow(),
                const SizedBox(height: 3),
              ],
              buildBar(barMaxH),
              if (canShowStackedTs && tsPos == 'below') ...[
                const SizedBox(height: 3),
                buildTimestampRow(),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _InteractivePillSeekbar extends StatelessWidget {
  const _InteractivePillSeekbar({
    required this.progress,
    this.bufferProgress = 0.0,
    required this.activeColor,
    required this.bufferedColor,
    required this.inactiveColor,
    required this.dragging,
    required this.barHeight,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    this.onDragCancel,
    this.showThumb = false,
    this.edgeToEdge = false,
  });

  final double progress;
  final double bufferProgress;
  final Color activeColor;
  final Color bufferedColor;
  final Color inactiveColor;
  final bool dragging;
  final double barHeight;
  final bool showThumb;
  final bool edgeToEdge;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;
  final ValueChanged<double> onDragEnd;
  final VoidCallback? onDragCancel;

  double _fracFromDx(double dx, double width) =>
      width <= 0 ? 0.0 : (dx / width).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final radius = edgeToEdge ? 0.0 : barHeight * 0.5;
        final safeProgress = progress.clamp(0.0, 1.0);
        final safeBuffer = bufferProgress.clamp(0.0, 1.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => onDragStart(_fracFromDx(d.localPosition.dx, w)),
          onTapUp: (d) => onDragEnd(_fracFromDx(d.localPosition.dx, w)),
          onTapCancel: onDragCancel,
          onHorizontalDragStart: (d) =>
              onDragStart(_fracFromDx(d.localPosition.dx, w)),
          onHorizontalDragUpdate: (d) =>
              onDragUpdate(_fracFromDx(d.localPosition.dx, w)),
          onHorizontalDragEnd: (_) => onDragEnd(progress),
          onHorizontalDragCancel: onDragCancel,
          child: SizedBox(
            height: math.max(18.0, barHeight + 10.0),
            width: double.infinity,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  height: barHeight,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: inactiveColor,
                    borderRadius: BorderRadius.circular(radius),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (safeBuffer > safeProgress)
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: safeBuffer,
                          child: Container(
                            decoration: BoxDecoration(
                              color: bufferedColor,
                              borderRadius: BorderRadius.circular(radius),
                            ),
                          ),
                        ),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: safeProgress,
                        child: Container(
                          decoration: BoxDecoration(
                            color: activeColor,
                            borderRadius: BorderRadius.circular(radius),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (showThumb)
                  Positioned(
                    left: (w * progress - 5.0).clamp(0.0, math.max(0.0, w - 10.0)),
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: activeColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InteractiveWaveformSeekbar extends StatelessWidget {
  const _InteractiveWaveformSeekbar({
    required this.seedKey,
    required this.progress,
    this.bufferProgress = 0.0,
    required this.activeColor,
    required this.bufferedColor,
    required this.inactiveColor,
    required this.maxHeight,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    this.onDragCancel,
  });

  final String seedKey;
  final double progress;
  final double bufferProgress;
  final Color activeColor;
  final Color bufferedColor;
  final Color inactiveColor;
  final double maxHeight;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;
  final ValueChanged<double> onDragEnd;
  final VoidCallback? onDragCancel;

  double _fracFromDx(double dx, double width) =>
      width <= 0 ? 0.0 : (dx / width).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final barCount = (w / 4.8).floor().clamp(16, 96);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => onDragStart(_fracFromDx(d.localPosition.dx, w)),
          onTapUp: (d) => onDragEnd(_fracFromDx(d.localPosition.dx, w)),
          onTapCancel: onDragCancel,
          onHorizontalDragStart: (d) =>
              onDragStart(_fracFromDx(d.localPosition.dx, w)),
          onHorizontalDragUpdate: (d) =>
              onDragUpdate(_fracFromDx(d.localPosition.dx, w)),
          onHorizontalDragEnd: (_) => onDragEnd(progress),
          onHorizontalDragCancel: onDragCancel,
          child: SizedBox(
            height: maxHeight,
            width: double.infinity,
            child: CustomPaint(
              painter: _DeterministicWaveformPainter(
                seed: seedKey.isEmpty ? 42 : seedKey.hashCode,
                barCount: barCount,
                progress: progress,
                bufferProgress: bufferProgress,
                activeColor: activeColor,
                bufferedColor: bufferedColor,
                inactiveColor: inactiveColor,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DeterministicWaveformPainter extends CustomPainter {
  const _DeterministicWaveformPainter({
    required this.seed,
    required this.barCount,
    required this.progress,
    this.bufferProgress = 0.0,
    required this.activeColor,
    required this.bufferedColor,
    required this.inactiveColor,
  });

  final int seed;
  final int barCount;
  final double progress;
  final double bufferProgress;
  final Color activeColor;
  final Color bufferedColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || barCount <= 0) return;
    final rng = math.Random(seed);
    final gap = 2.0;
    final barW = math.max(1.4, (size.width - gap * (barCount - 1)) / barCount);
    final centerY = size.height * 0.5;
    final activePaint = Paint()..color = activeColor;
    final bufferedPaint = Paint()..color = bufferedColor;
    final inactivePaint = Paint()..color = inactiveColor;

    var prev = 0.45;
    for (var i = 0; i < barCount; i++) {
      final t = i / math.max(1, barCount - 1);
      final envelope = 0.45 + 0.55 * math.sin(t * math.pi);
      final raw = (prev * 0.45 + rng.nextDouble() * 0.55) * envelope;
      prev = raw;
      final amp = raw.clamp(0.16, 1.0);
      final h = math.max(3.0, size.height * amp);
      final left = i * (barW + gap);
      final rect = Rect.fromLTWH(left, centerY - h * 0.5, barW, h);
      final frac = (i + 0.5) / barCount;
      final Paint paint;
      if (frac <= progress) {
        paint = activePaint;
      } else if (frac <= bufferProgress) {
        paint = bufferedPaint;
      } else {
        paint = inactivePaint;
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(barW * 0.5)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DeterministicWaveformPainter oldDelegate) =>
      oldDelegate.seed != seed ||
      oldDelegate.barCount != barCount ||
      (oldDelegate.progress - progress).abs() > 0.002 ||
      (oldDelegate.bufferProgress - bufferProgress).abs() > 0.002 ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.bufferedColor != bufferedColor ||
      oldDelegate.inactiveColor != inactiveColor;
}
