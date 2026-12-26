import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/haptics.dart';
import '../../../core/theme/tokens.dart';
import '../workspace_layout.dart';
import 'workspace_tile_colors.dart';

/// Standalone atomic Volume Slider module supporting horizontal and vertical
/// orientations, `slider` / `thick_pill` / `compact` styles, and optional
/// speaker icons.
class WorkspaceVolumeSliderModule extends ConsumerStatefulWidget {
  const WorkspaceVolumeSliderModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  ConsumerState<WorkspaceVolumeSliderModule> createState() =>
      _WorkspaceVolumeSliderModuleState();
}

class _WorkspaceVolumeSliderModuleState
    extends ConsumerState<WorkspaceVolumeSliderModule> {
  double _lastNonZeroVolume = 0.8;
  bool _dragging = false;

  void _setVol(double v) {
    final clamped = v.clamp(0.0, 1.0);
    if (clamped > 0.02) {
      _lastNonZeroVolume = clamped;
    }
    unawaited(ref.read(playbackControllerProvider).setVolume(clamped));
  }

  void _toggleMute(double currentVol) {
    AppHaptics.selection();
    if (currentVol <= 0.01) {
      _setVol(_lastNonZeroVolume.clamp(0.2, 1.0));
    } else {
      _lastNonZeroVolume = currentVol;
      _setVol(0.0);
    }
  }

  IconData _volumeIcon(double vol) {
    if (vol <= 0.01) return LucideIcons.volumeX;
    if (vol < 0.5) return LucideIcons.volume1;
    return LucideIcons.volume2;
  }

  @override
  Widget build(BuildContext context) {
    final volume = ref
        .watch(playbackProvider.select((s) => s.volume))
        .clamp(0.0, 1.0);
    final isVertical = widget.tile.volumeOrientation == 'vertical';
    final style = widget.tile.volumeStyle;
    final showIcons = widget.tile.showVolumeIcons;
    final accent = widget.tileColors.accent;
    final inactive = accent.withValues(alpha: 0.22);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final scale = AppScale.of(context);
        final iconSize = (15.0 * scale).clamp(13.0, 22.0);
        final btnSize = (28.0 * scale).clamp(22.0, 38.0);

        Widget buildTrack(bool vertical) {
          if (style == 'thick_pill') {
            return _ThickPillVolumeTrack(
              value: volume,
              vertical: vertical,
              dragging: _dragging,
              activeColor: accent,
              inactiveColor: inactive,
              onDragStart: (v) {
                setState(() => _dragging = true);
                _setVol(v);
              },
              onDragUpdate: _setVol,
              onDragEnd: () => setState(() => _dragging = false),
            );
          }

          final slider = SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: style == 'compact' ? 2.5 : 3.2,
              thumbShape: RoundSliderThumbShape(
                enabledThumbRadius: style == 'compact' ? 4.5 : 5.5,
              ),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
              activeTrackColor: accent,
              inactiveTrackColor: inactive,
              thumbColor: accent,
            ),
            child: Slider(
              value: volume,
              min: 0.0,
              max: 1.0,
              onChanged: _setVol,
            ),
          );

          if (vertical) {
            return RotatedBox(quarterTurns: 3, child: slider);
          }
          return slider;
        }

        if (isVertical) {
          final canShowEnds = showIcons && h >= 88;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (canShowEnds)
                  Icon(
                    LucideIcons.volume2,
                    size: iconSize,
                    color: widget.tileColors.iconDim,
                  ),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: math.min(w, 32.0),
                      child: buildTrack(true),
                    ),
                  ),
                ),
                if (showIcons && h >= 56)
                  SizedBox(
                    width: btnSize,
                    height: btnSize,
                    child: IconButton(
                      tooltip: volume <= 0.01
                          ? context.l10n.playerUnmute
                          : context.l10n.playerMute,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _toggleMute(volume),
                      icon: Icon(
                        _volumeIcon(volume),
                        size: iconSize,
                        color: volume <= 0.01
                            ? accent
                            : widget.tileColors.iconDim,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        // Horizontal orientation.
        final canShowMute = showIcons && w >= 64;
        final canShowHighIcon =
            showIcons && style == 'thick_pill' && w >= 120;

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: w < 120 ? 6 : 12,
            vertical: 2,
          ),
          child: Center(
            child: Row(
              children: [
                if (canShowMute) ...[
                  SizedBox(
                    width: btnSize,
                    height: btnSize,
                    child: IconButton(
                      tooltip: volume <= 0.01
                          ? context.l10n.playerUnmute
                          : context.l10n.playerMute,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _toggleMute(volume),
                      icon: Icon(
                        style == 'thick_pill' && volume > 0.01
                            ? LucideIcons.volume1
                            : _volumeIcon(volume),
                        size: iconSize,
                        color: volume <= 0.01
                            ? accent
                            : widget.tileColors.iconDim,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(child: buildTrack(false)),
                if (canShowHighIcon) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      AppHaptics.selection();
                      _setVol((volume + 0.1).clamp(0.0, 1.0));
                    },
                    child: Icon(
                      LucideIcons.volume2,
                      size: iconSize,
                      color: widget.tileColors.iconDim,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ThickPillVolumeTrack extends StatelessWidget {
  const _ThickPillVolumeTrack({
    required this.value,
    required this.vertical,
    required this.dragging,
    required this.activeColor,
    required this.inactiveColor,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final double value;
  final bool vertical;
  final bool dragging;
  final Color activeColor;
  final Color inactiveColor;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final thickness = dragging ? 10.0 : 6.5;
        if (vertical) {
          final h = constraints.maxHeight;
          double valFromDy(double dy) =>
              h <= 0 ? 0.0 : (1.0 - (dy / h)).clamp(0.0, 1.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => onDragStart(valFromDy(d.localPosition.dy)),
            onTapUp: (_) => onDragEnd(),
            onTapCancel: onDragEnd,
            onVerticalDragStart: (d) =>
                onDragStart(valFromDy(d.localPosition.dy)),
            onVerticalDragUpdate: (d) =>
                onDragUpdate(valFromDy(d.localPosition.dy)),
            onVerticalDragEnd: (_) => onDragEnd(),
            onVerticalDragCancel: onDragEnd,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: thickness,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: inactiveColor,
                  borderRadius: BorderRadius.circular(thickness * 0.5),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.bottomCenter,
                  heightFactor: value.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: BorderRadius.circular(thickness * 0.5),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final w = constraints.maxWidth;
        double valFromDx(double dx) => w <= 0 ? 0.0 : (dx / w).clamp(0.0, 1.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => onDragStart(valFromDx(d.localPosition.dx)),
          onTapUp: (_) => onDragEnd(),
          onTapCancel: onDragEnd,
          onHorizontalDragStart: (d) =>
              onDragStart(valFromDx(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) =>
              onDragUpdate(valFromDx(d.localPosition.dx)),
          onHorizontalDragEnd: (_) => onDragEnd(),
          onHorizontalDragCancel: onDragEnd,
          child: SizedBox(
            height: 22,
            width: double.infinity,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                height: thickness,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: inactiveColor,
                  borderRadius: BorderRadius.circular(thickness * 0.5),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: BorderRadius.circular(thickness * 0.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
