import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../../app/providers.dart';
import '../../../core/audio/queue_engine.dart';
import '../../../core/theme/haptics.dart';
import '../../../core/theme/tokens.dart';
import '../workspace_layout.dart';
import 'workspace_tile_colors.dart';

/// Shared Play/Pause button renderer supporting all 5 `playButtonStyle` modes:
/// `filled_circle`, `white_circle`, `squircle`, `plain_icon`, and `outlined`.
class WorkspacePlayPauseButton extends StatelessWidget {
  const WorkspacePlayPauseButton({
    super.key,
    required this.playing,
    required this.style,
    required this.diameter,
    required this.accentColor,
    required this.onAccentColor,
    required this.iconColor,
    required this.onTap,
  });

  final bool playing;
  final String style;
  final double diameter;
  final Color accentColor;
  final Color onAccentColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final icon = playing ? LucideIcons.pause : LucideIcons.play;

    if (style == 'plain_icon') {
      return Semantics(
        label: playing ? l10n.commonPause : l10n.commonPlay,
        button: true,
        child: InkResponse(
          radius: diameter * 0.62,
          onTap: onTap,
          child: SizedBox(
            width: diameter,
            height: diameter,
            child: Center(
              child: Icon(
                icon,
                size: diameter * 0.62,
                color: iconColor,
              ),
            ),
          ),
        ),
      );
    }

    final BoxDecoration decoration;
    final Color fgColor;
    final BorderRadius borderRadius;

    switch (style) {
      case 'white_circle':
        borderRadius = BorderRadius.circular(diameter);
        decoration = const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        );
        fgColor = const Color(0xFF0B0B0E);
      case 'squircle':
        borderRadius = BorderRadius.circular(diameter * 0.28);
        decoration = BoxDecoration(
          color: accentColor,
          borderRadius: borderRadius,
        );
        fgColor = onAccentColor;
      case 'outlined':
        borderRadius = BorderRadius.circular(diameter);
        decoration = BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: accentColor, width: 2.0),
        );
        fgColor = accentColor;
      case 'filled_circle':
      default:
        borderRadius = BorderRadius.circular(diameter);
        decoration = BoxDecoration(
          color: accentColor,
          shape: BoxShape.circle,
        );
        fgColor = onAccentColor;
    }

    return Semantics(
      label: playing ? l10n.commonPause : l10n.commonPlay,
      button: true,
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        child: Container(
          width: diameter,
          height: diameter,
          decoration: decoration,
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: diameter * 0.48,
            color: fgColor,
          ),
        ),
      ),
    );
  }
}

/// Standalone atomic Playback Buttons module supporting `play_only`,
/// `prev_play_next`, `full_5`, and `with_skip15` sets, all 5 play button
/// styles, `spread`/`clustered` spacing, and responsive `buttonScale`.
class WorkspacePlaybackButtonsModule extends ConsumerWidget {
  const WorkspacePlaybackButtonsModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          playing: s.playing,
          shuffled: s.queue.shuffled,
          repeatMode: s.queue.repeatMode,
          position: s.position,
          duration: s.duration,
        ),
      ),
    );
    final ctrl = ref.read(playbackControllerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final scale = (tile.buttonScale * AppScale.of(context)).clamp(0.7, 1.8);

        final maxDiameter = math.min(h - 4.0, w * 0.45).clamp(24.0, 84.0);
        final playDiameter = (48.0 * scale).clamp(28.0, maxDiameter);
        final primaryIconSize = (22.0 * scale).clamp(15.0, playDiameter * 0.62);
        final secondaryIconSize = (18.0 * scale).clamp(13.0, playDiameter * 0.50);
        final btnSize = (36.0 * scale).clamp(24.0, math.min(54.0, h)).toDouble();
        final gap = (10.0 * scale).clamp(4.0, 22.0);

        final playBtn = WorkspacePlayPauseButton(
          playing: pb.playing,
          style: tile.playButtonStyle,
          diameter: playDiameter,
          accentColor: tileColors.accent,
          onAccentColor: tileColors.onAccent,
          iconColor: tileColors.iconColor,
          onTap: () {
            AppHaptics.light();
            unawaited(ctrl.togglePlayPause());
          },
        );

        Widget buildIconBtn({
          required String tooltip,
          required IconData icon,
          required double iconSize,
          required Color color,
          required VoidCallback onPressed,
        }) {
          return IconButton(
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
            constraints: BoxConstraints(minWidth: btnSize, minHeight: btnSize),
            padding: EdgeInsets.zero,
            onPressed: onPressed,
            icon: Icon(icon, size: iconSize, color: color),
          );
        }

        final buttons = <Widget>[];
        switch (tile.buttonSet) {
          case 'play_only':
            buttons.add(playBtn);
          case 'prev_play_next':
            buttons.addAll([
              buildIconBtn(
                tooltip: l10n.commonPrevious,
                icon: LucideIcons.skipBack,
                iconSize: primaryIconSize,
                color: tileColors.iconColor,
                onPressed: () {
                  AppHaptics.light();
                  unawaited(ctrl.previous());
                },
              ),
              playBtn,
              buildIconBtn(
                tooltip: l10n.commonNext,
                icon: LucideIcons.skipForward,
                iconSize: primaryIconSize,
                color: tileColors.iconColor,
                onPressed: () {
                  AppHaptics.light();
                  unawaited(ctrl.next());
                },
              ),
            ]);
          case 'with_skip15':
            buttons.addAll([
              buildIconBtn(
                tooltip: l10n.wsActionSkipBack15,
                icon: LucideIcons.rotateCcw,
                iconSize: secondaryIconSize,
                color: tileColors.iconDim,
                onPressed: () {
                  AppHaptics.light();
                  final nextMs = (pb.position.inMilliseconds - 15000).clamp(
                    0,
                    pb.duration.inMilliseconds > 0
                        ? pb.duration.inMilliseconds
                        : 0,
                  );
                  unawaited(ctrl.seek(Duration(milliseconds: nextMs)));
                },
              ),
              buildIconBtn(
                tooltip: l10n.commonPrevious,
                icon: LucideIcons.skipBack,
                iconSize: primaryIconSize,
                color: tileColors.iconColor,
                onPressed: () {
                  AppHaptics.light();
                  unawaited(ctrl.previous());
                },
              ),
              playBtn,
              buildIconBtn(
                tooltip: l10n.commonNext,
                icon: LucideIcons.skipForward,
                iconSize: primaryIconSize,
                color: tileColors.iconColor,
                onPressed: () {
                  AppHaptics.light();
                  unawaited(ctrl.next());
                },
              ),
              buildIconBtn(
                tooltip: l10n.wsActionSkipForward15,
                icon: LucideIcons.rotateCw,
                iconSize: secondaryIconSize,
                color: tileColors.iconDim,
                onPressed: () {
                  AppHaptics.light();
                  final maxMs = pb.duration.inMilliseconds > 0
                      ? pb.duration.inMilliseconds
                      : pb.position.inMilliseconds + 15000;
                  final nextMs = (pb.position.inMilliseconds + 15000).clamp(
                    0,
                    maxMs,
                  );
                  unawaited(ctrl.seek(Duration(milliseconds: nextMs)));
                },
              ),
            ]);
          case 'full_5':
          default:
            buttons.addAll([
              buildIconBtn(
                tooltip: l10n.commonShuffle,
                icon: LucideIcons.shuffle,
                iconSize: secondaryIconSize,
                color: pb.shuffled ? tileColors.accent : tileColors.iconDim,
                onPressed: () {
                  AppHaptics.selection();
                  unawaited(ctrl.toggleShuffle());
                },
              ),
              buildIconBtn(
                tooltip: l10n.commonPrevious,
                icon: LucideIcons.skipBack,
                iconSize: primaryIconSize,
                color: tileColors.iconColor,
                onPressed: () {
                  AppHaptics.light();
                  unawaited(ctrl.previous());
                },
              ),
              playBtn,
              buildIconBtn(
                tooltip: l10n.commonNext,
                icon: LucideIcons.skipForward,
                iconSize: primaryIconSize,
                color: tileColors.iconColor,
                onPressed: () {
                  AppHaptics.light();
                  unawaited(ctrl.next());
                },
              ),
              buildIconBtn(
                tooltip: switch (pb.repeatMode) {
                  RepeatMode.off => l10n.playerRepeatOff,
                  RepeatMode.all => l10n.playerRepeatAll,
                  RepeatMode.one => l10n.playerRepeatOne,
                },
                icon: pb.repeatMode == RepeatMode.one
                    ? LucideIcons.repeat1
                    : LucideIcons.repeat,
                iconSize: secondaryIconSize,
                color: pb.repeatMode == RepeatMode.off
                    ? tileColors.iconDim
                    : tileColors.accent,
                onPressed: () {
                  AppHaptics.selection();
                  unawaited(ctrl.cycleRepeatMode());
                },
              ),
            ]);
        }

        final isSpread = tile.buttonSpacing == 'spread' && buttons.length > 1;
        final hPad = w < 140 ? 4.0 : 10.0;

        if (isSpread && w >= buttons.length * 36.0) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: buttons,
              ),
            ),
          );
        }

        final spaced = <Widget>[];
        for (var i = 0; i < buttons.length; i++) {
          if (i > 0) spaced.add(SizedBox(width: gap));
          spaced.add(buttons[i]);
        }

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: spaced,
              ),
            ),
          ),
        );
      },
    );
  }
}
