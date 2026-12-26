import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/haptics.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../player/player_widgets.dart';
import '../workspace_layout.dart';
import 'workspace_tile_colors.dart';

/// Multi-action toolbar module supporting `icon_only`, `icon_with_label`,
/// `pills`, and `segmented` styles, horizontal/vertical axis, and per-action
/// icon & color overrides.
class WorkspaceActionBarModule extends ConsumerWidget {
  const WorkspaceActionBarModule({
    super.key,
    required this.tile,
    required this.tileColors,
    this.onSwitchLayout,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pb = ref.watch(playbackProvider);
    final eqEnabled = ref.watch(
      settingsProvider.select((s) => s.equalizerConfig.enabled),
    );
    final isStarred = pb.currentTrack?.starred.isNotEmpty == true;
    final castSupported = ref.watch(castProvider.select((s) => s.isSupported));
    final sessionsSupported = ref.watch(
      sharedSessionProvider.select((s) => s.supported),
    );
    final savedPresets = ref.watch(
      workspaceLayoutProvider.select((s) => s.savedPresets),
    );
    final items = tile.resolvedActionItems
        .where(
          (item) =>
              (item.actionId != 'cast' || castSupported) &&
              (item.actionId != 'devices' || sessionsSupported),
        )
        .toList(growable: false);
    final style = tile.actionBarStyle;
    final isVertical = tile.actionBarAxis == 'vertical';

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final scale = AppScale.of(context);
        final iconSize = (18.0 * scale).clamp(14.0, 24.0);
        final labelSize = (10.5 * scale).clamp(9.0, 13.0);

        Color resolveColor(WorkspaceActionItem item, bool active) {
          final custom = parseWorkspaceHexColor(item.color);
          if (custom != null) return custom;
          if (active) return tileColors.accent;
          return tileColors.hasExplicitIconColor
              ? tileColors.iconColor
              : tileColors.iconColor.withValues(alpha: 0.86);
        }

        IconData resolveIcon(WorkspaceActionItem item) {
          final custom = workspaceIconForKey(item.icon);
          if (custom != null) return custom;
          if (item.isLayoutBack) return LucideIcons.undo2;
          return workspaceActionDefaultIcon(
            item.actionId,
            pb,
            isStarred: isStarred,
          );
        }

        String resolveLabel(WorkspaceActionItem item) {
          if (item.label != null && item.label!.isNotEmpty) {
            if (item.actionId == 'layoutSwitch') {
              final targetId = item.targetLayoutId ?? tile.targetLayoutId;
              if (targetId == kQueueSubLayoutId && item.label == 'Queue') {
                return l10n.commonQueue;
              }
              if (targetId == kLyricsSubLayoutId && item.label == 'Lyrics') {
                return l10n.playerLyrics;
              }
            }
            return item.label!;
          }
          if (item.actionId == 'layoutSwitch') {
            final targetId = item.targetLayoutId ?? tile.targetLayoutId;
            if (targetId == kLayoutSwitchBackTarget) {
              final steps = item.backSteps ?? tile.backSteps;
              return steps <= 0
                  ? l10n.navHome
                  : steps == 1
                  ? l10n.commonBack
                  : l10n.wsBackSteps(steps);
            }
            final name = localizedPlayerLayoutLabel(
              l10n,
              targetId,
              savedPresets: savedPresets,
            );
            return name.startsWith('_') && name.length > 1
                ? name.substring(1)
                : name;
          }
          return workspaceActionShortLabel(item.actionId, pb, l10n: l10n);
        }

        String resolveTooltip(WorkspaceActionItem item, String label) {
          if (item.actionId == 'layoutSwitch') {
            final targetId = item.targetLayoutId ?? tile.targetLayoutId;
            if (targetId == kQueueSubLayoutId &&
                (item.label == null || item.label == 'Queue')) {
              return l10n.wsQueueWithCount(pb.queue.items.length);
            }
            return label;
          }
          return item.label ??
              WorkspaceActionId.fromId(item.actionId)?.localizedLabel(l10n) ??
              label;
        }

        void trigger(WorkspaceActionItem item, Offset? pos) {
          unawaited(
            executeWorkspaceAction(
              context: context,
              ref: ref,
              actionId: item.actionId,
              onSwitchLayout: onSwitchLayout,
              targetLayoutId: item.targetLayoutId ?? tile.targetLayoutId,
              backSteps: item.backSteps ?? tile.backSteps,
              globalTapPosition: pos,
            ),
          );
        }

        if (style == 'segmented') {
          final glassBg = tileColors.fg.withValues(alpha: 0.08);
          final borderCol = tileColors.fg.withValues(alpha: 0.14);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Center(
              child: Container(
                height: math.min(40.0, math.max(26.0, h - 8.0)),
                decoration: BoxDecoration(
                  color: glassBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderCol, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0)
                        Container(width: 1, color: borderCol),
                      Expanded(
                        child: Builder(
                          builder: (itemCtx) {
                            final item = items[i];
                            final active = workspaceActionIsActive(
                              item.actionId,
                              pb,
                              isStarred: isStarred,
                              eqEnabled: eqEnabled,
                            );
                            final col = resolveColor(item, active);
                            final label = resolveLabel(item);
                            final showIcon = w / math.max(1, items.length) >= 92;
                            return Material(
                              color: active
                                  ? tileColors.accent.withValues(alpha: 0.16)
                                  : Colors.transparent,
                              child: InkWell(
                                onTapUp: (d) =>
                                    trigger(item, d.globalPosition),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (showIcon) ...[
                                          Icon(
                                            resolveIcon(item),
                                            size: (iconSize * 0.82).clamp(
                                              12.0,
                                              18.0,
                                            ),
                                            color: col,
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        Flexible(
                                          child: Text(
                                            label.toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: labelSize,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.45,
                                              color: col,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }

        Widget buildActionItem(WorkspaceActionItem item) {
          final active = workspaceActionIsActive(
            item.actionId,
            pb,
            isStarred: isStarred,
            eqEnabled: eqEnabled,
          );
          final col = resolveColor(item, active);
          final icon = resolveIcon(item);
          final label = resolveLabel(item);
          final tooltip = resolveTooltip(item, label);

          if (style == 'pills') {
            return Tooltip(
              message: tooltip,
              child: Material(
                color: active
                    ? tileColors.accent.withValues(alpha: 0.20)
                    : tileColors.fg.withValues(alpha: 0.09),
                shape: StadiumBorder(
                  side: BorderSide(
                    color: active
                        ? tileColors.accent.withValues(alpha: 0.45)
                        : tileColors.fg.withValues(alpha: 0.14),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTapUp: (d) => trigger(item, d.globalPosition),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: (iconSize * 0.84).clamp(12.0, 18.0),
                          color: col,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: labelSize,
                            fontWeight: FontWeight.w600,
                            color: col,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          if (style == 'icon_with_label' && h >= 42) {
            return Tooltip(
              message: tooltip,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTapUp: (d) => trigger(item, d.globalPosition),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: iconSize, color: col),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: (labelSize * 0.92).clamp(8.5, 11.5),
                          fontWeight: FontWeight.w600,
                          color: active ? col : tileColors.dim,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          // Default: icon_only
          final hitSize = math.min(38.0, math.min(h, w / math.max(1, items.length)));
          return Tooltip(
            message: tooltip,
            child: InkResponse(
              radius: math.max(16.0, hitSize * 0.55),
              onTapUp: (d) => trigger(item, d.globalPosition),
              child: SizedBox(
                width: math.max(26.0, hitSize),
                height: math.max(26.0, hitSize),
                child: Center(
                  child: Icon(
                    icon,
                    size: iconSize.clamp(14.0, math.max(14.0, hitSize * 0.65)),
                    color: col,
                  ),
                ),
              ),
            ),
          );
        }

        if (style == 'pills') {
          return Center(
            child: SingleChildScrollView(
              scrollDirection: isVertical ? Axis.vertical : Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: isVertical
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const SizedBox(height: 6),
                          buildActionItem(items[i]),
                        ],
                      ],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          buildActionItem(items[i]),
                        ],
                      ],
                    ),
            ),
          );
        }

        if (isVertical) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (final actionId in items)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: buildActionItem(actionId),
                    ),
                  ),
              ],
            ),
          );
        }

        // Horizontal even distribution (like Old Immersive / Apple Music bottom bar).
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: w < 160 ? 4 : 8,
            vertical: 2,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (final actionId in items)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: buildActionItem(actionId),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Single rearrangeable button module for ANY [WorkspaceActionId] with full
/// style, icon, label, and live active-state support.
class WorkspaceActionButtonModule extends ConsumerWidget {
  const WorkspaceActionButtonModule({
    super.key,
    required this.tile,
    required this.tileColors,
    this.onSwitchLayout,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pb = ref.watch(playbackProvider);
    final eqEnabled = ref.watch(
      settingsProvider.select((s) => s.equalizerConfig.enabled),
    );
    final savedPresets = ref.watch(
      workspaceLayoutProvider.select((s) => s.savedPresets),
    );
    final actionId = tile.resolvedActionId;
    final targetLayoutId = tile.resolvedActionTargetLayoutId;
    final isStarred = pb.currentTrack?.starred.isNotEmpty == true;
    final active = workspaceActionIsActive(
      actionId,
      pb,
      isStarred: isStarred,
      eqEnabled: eqEnabled,
    );
    final icon =
        workspaceIconForKey(tile.resolvedActionIconKey) ??
        (actionId == 'layoutSwitch' && targetLayoutId == kLayoutSwitchBackTarget
            ? LucideIcons.undo2
            : workspaceActionDefaultIcon(actionId, pb, isStarred: isStarred));
    final String defaultLabel;
    if (actionId == 'layoutSwitch') {
      if (targetLayoutId == kLayoutSwitchBackTarget) {
        defaultLabel = tile.backSteps <= 0
            ? l10n.navHome
            : tile.backSteps == 1
            ? l10n.commonBack
            : l10n.wsBackSteps(tile.backSteps);
      } else {
        final rawName = localizedPlayerLayoutLabel(
          l10n,
          targetLayoutId,
          savedPresets: savedPresets,
        );
        defaultLabel = rawName.startsWith('_') && rawName.length > 1
            ? rawName.substring(1)
            : rawName;
      }
    } else {
      defaultLabel = workspaceActionShortLabel(actionId, pb, l10n: l10n);
    }
    final label = tile.resolvedActionLabel ?? defaultLabel;
    final tooltip = actionId == 'layoutSwitch'
        ? label
        : (WorkspaceActionId.fromId(actionId)?.localizedLabel(l10n) ?? label);
    final style = tile.actionButtonStyle;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final minDim = math.min(w, h);
        final diameter = (minDim - 6.0).clamp(24.0, 64.0);
        final iconSize = (diameter * 0.48).clamp(14.0, 28.0);
        final fontSize = (12.0 * AppScale.of(context)).clamp(10.5, 16.0);

        void onTapUp(TapUpDetails details) {
          unawaited(
            executeWorkspaceAction(
              context: context,
              ref: ref,
              actionId: actionId,
              onSwitchLayout: onSwitchLayout,
              targetLayoutId: targetLayoutId,
              backSteps: tile.backSteps,
              globalTapPosition: details.globalPosition,
            ),
          );
        }

        if (style == 'pill') {
          final showText = w >= 72;
          return Center(
            child: Tooltip(
              message: tooltip,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Material(
                  color: active
                      ? tileColors.accent.withValues(alpha: 0.22)
                      : tileColors.fg.withValues(alpha: 0.10),
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: active
                          ? tileColors.accent.withValues(alpha: 0.5)
                          : tileColors.fg.withValues(alpha: 0.16),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTapUp: onTapUp,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: iconSize.clamp(14.0, 20.0),
                            color: active
                                ? tileColors.accent
                                : tileColors.iconColor,
                          ),
                          if (showText) ...[
                            const SizedBox(width: 6),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: fontSize,
                                fontWeight: FontWeight.w600,
                                color: active
                                    ? tileColors.accent
                                    : tileColors.fg,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (style == 'icon_only') {
          return Center(
            child: Tooltip(
              message: tooltip,
              child: InkResponse(
                radius: diameter * 0.6,
                onTapUp: onTapUp,
                child: SizedBox(
                  width: diameter,
                  height: diameter,
                  child: Center(
                    child: Icon(
                      icon,
                      size: (diameter * 0.54).clamp(15.0, 30.0),
                      color: active ? tileColors.accent : tileColors.iconColor,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final BoxDecoration decoration;
        final Color fgColor;
        final BorderRadius radius;

        switch (style) {
          case 'white_circle':
            radius = BorderRadius.circular(diameter);
            decoration = const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            );
            fgColor = active ? tileColors.accent : const Color(0xFF0B0B0E);
          case 'squircle':
            radius = BorderRadius.circular(diameter * 0.28);
            decoration = BoxDecoration(
              color: active
                  ? tileColors.accent
                  : tileColors.fg.withValues(alpha: 0.12),
              borderRadius: radius,
            );
            fgColor = active ? tileColors.onAccent : tileColors.iconColor;
          case 'outlined':
            radius = BorderRadius.circular(diameter);
            decoration = BoxDecoration(
              color: Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: active
                    ? tileColors.accent
                    : tileColors.fg.withValues(alpha: 0.35),
                width: 1.6,
              ),
            );
            fgColor = active ? tileColors.accent : tileColors.iconColor;
          case 'filled_circle':
          default:
            radius = BorderRadius.circular(diameter);
            decoration = BoxDecoration(
              color: tileColors.accent,
              shape: BoxShape.circle,
            );
            fgColor = tileColors.onAccent;
        }

        return Center(
          child: Tooltip(
            message: tooltip,
            child: InkWell(
              borderRadius: radius,
              onTapUp: onTapUp,
              child: Container(
                width: diameter,
                height: diameter,
                decoration: decoration,
                alignment: Alignment.center,
                child: Icon(icon, size: iconSize, color: fgColor),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Horizontal scrollable row of frosted glass quick action chips.
class WorkspaceQuickChipsModule extends ConsumerWidget {
  const WorkspaceQuickChipsModule({
    super.key,
    required this.tileColors,
  });

  final WorkspaceTileColors tileColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pb = ref.watch(playbackProvider);
    final track = pb.currentTrack;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        track != null &&
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, track.id);
    final isStarred = track?.starred.isNotEmpty == true;
    final speedActive = (pb.playbackSpeed - 1.0).abs() > 0.01;
    final hasNavigableArtist =
        hasAccount && track.navigableArtists.any((a) => a.id.isNotEmpty);

    final chips =
        <({IconData icon, String label, bool active, VoidCallback? onTap})>[
          (
            icon: isStarred
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            label: isStarred ? l10n.wsQuickChipLiked : l10n.wsActionShortLike,
            active: isStarred,
            onTap: track == null
                ? null
                : () => unawaited(
                    toggleWorkspaceTrackFavorite(context, ref, track),
                  ),
          ),
          (
            icon: LucideIcons.listPlus,
            label: l10n.wsActionAddToPlaylist,
            active: false,
            onTap: track == null
                ? null
                : () => unawaited(
                    executeWorkspaceAction(
                      context: context,
                      ref: ref,
                      actionId: 'addToPlaylist',
                    ),
                  ),
          ),
          if (hasAccount && track.albumId.isNotEmpty)
            (
              icon: LucideIcons.disc3,
              label: l10n.librarySortAlbum,
              active: false,
              onTap: () {
                AppHaptics.selection();
                ref.read(playerSurfaceProvider.notifier).collapseToMini();
                unawaited(
                  context.push('/album/${Uri.encodeComponent(track.albumId)}'),
                );
              },
            ),
          if (hasNavigableArtist)
            (
              icon: LucideIcons.user,
              label: l10n.librarySortArtist,
              active: false,
              onTap: () {
                AppHaptics.selection();
                unawaited(
                  navigateToArtistOrPick(
                    context,
                    track.navigableArtists,
                    onBeforeNavigate: () => ref
                        .read(playerSurfaceProvider.notifier)
                        .collapseToMini(),
                  ),
                );
              },
            ),
          (
            icon: LucideIcons.share2,
            label: l10n.commonShare,
            active: false,
            onTap: track == null
                ? null
                : () => unawaited(
                    executeWorkspaceAction(
                      context: context,
                      ref: ref,
                      actionId: 'share',
                    ),
                  ),
          ),
          (
            icon: LucideIcons.timer,
            label: l10n.wsActionSleepTimer,
            active: false,
            onTap: () => unawaited(
              executeWorkspaceAction(
                context: context,
                ref: ref,
                actionId: 'sleepTimer',
              ),
            ),
          ),
          (
            icon: LucideIcons.gauge,
            label: speedActive
                ? '${pb.playbackSpeed.toStringAsFixed(2)}×'
                : l10n.wsSpeed,
            active: speedActive,
            onTap: () => unawaited(
              executeWorkspaceAction(
                context: context,
                ref: ref,
                actionId: 'speed',
              ),
            ),
          ),
        ];

    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 7),
              Material(
                color: chips[i].active
                    ? tileColors.accent.withValues(alpha: 0.20)
                    : tileColors.fg.withValues(alpha: 0.09),
                shape: StadiumBorder(
                  side: BorderSide(
                    color: chips[i].active
                        ? tileColors.accent.withValues(alpha: 0.45)
                        : tileColors.fg.withValues(alpha: 0.14),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: chips[i].onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          chips[i].icon,
                          size: 13.5,
                          color: chips[i].active
                              ? tileColors.accent
                              : tileColors.iconColor.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          chips[i].label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: chips[i].active
                                ? tileColors.accent
                                : tileColors.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Upgraded Layout Switch button supporting `pill`, `icon_only`, `text_tab`,
/// and `fab` styles, `tile.customIcon`, and per-tile `tileColors`.
class WorkspaceLayoutSwitchModule extends ConsumerWidget {
  const WorkspaceLayoutSwitchModule({
    super.key,
    required this.tile,
    required this.tileColors,
    this.onSwitchLayout,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final savedPresets = ref.watch(
      workspaceLayoutProvider.select((s) => s.savedPresets),
    );
    final targetId = tile.targetLayoutId;
    final defaultLabel = targetId == kLayoutSwitchBackTarget
        ? (tile.backSteps <= 0
              ? l10n.navHome
              : tile.backSteps == 1
              ? l10n.commonBack
              : l10n.wsBackSteps(tile.backSteps))
        : localizedPlayerLayoutLabel(
            l10n,
            targetId,
            savedPresets: savedPresets,
          );
    final label = tile.buttonLabel.isNotEmpty ? tile.buttonLabel : defaultLabel;
    final icon =
        workspaceIconForKey(tile.customIcon) ??
        workspaceIconForKey(tile.buttonIcon) ??
        LucideIcons.layers;
    final style = tile.switchStyle;
    final iconTint = tileColors.hasExplicitIconColor
        ? tileColors.iconColor
        : tileColors.accent;

    void handleTap() {
      if (onSwitchLayout == null) return;
      AppHaptics.selection();
      onSwitchLayout!(targetId, backSteps: tile.backSteps);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final pillScale = math
            .max(
              AppScale.of(context),
              math.min(w / 160.0, h / 48.0),
            )
            .clamp(0.85, 1.65);

        if (style == 'fab') {
          final diameter = math.min(w, h).clamp(28.0, 56.0) - 4.0;
          return Center(
            child: Tooltip(
              message: label,
              child: Material(
                color: tileColors.accent,
                shape: const CircleBorder(),
                elevation: 4,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onSwitchLayout == null ? null : handleTap,
                  child: SizedBox(
                    width: diameter,
                    height: diameter,
                    child: Center(
                      child: Icon(
                        icon,
                        size: (diameter * 0.48).clamp(14.0, 26.0),
                        color: tileColors.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (style == 'icon_only' || w < 72) {
          final iconSize = (18.0 * pillScale).clamp(15.0, 28.0);
          return Tooltip(
            message: label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onSwitchLayout == null ? null : handleTap,
                child: Center(
                  child: Icon(icon, size: iconSize, color: iconTint),
                ),
              ),
            ),
          );
        }

        if (style == 'text_tab') {
          final fontSize = (12.0 * pillScale).clamp(10.5, 17.0);
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onSwitchLayout == null ? null : handleTap,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: tileColors.fg,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: 22,
                          height: 2,
                          decoration: BoxDecoration(
                            color: tileColors.accent.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        // Default: 'pill'
        final iconSize = (16.0 * pillScale).clamp(14.0, 24.0);
        final fontSize = (12.5 * pillScale).clamp(11.0, 19.0);
        final gap = (6.0 * pillScale).clamp(4.0, 12.0);
        final padH = (8.0 * pillScale).clamp(6.0, 18.0);
        final padV = (4.0 * pillScale).clamp(2.0, 10.0);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onSwitchLayout == null ? null : handleTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: padH,
                    vertical: padV,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(24.0, w - padH * 2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: iconSize, color: iconTint),
                        SizedBox(width: gap),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: fontSize,
                              fontWeight: FontWeight.w600,
                              color: tileColors.fg,
                            ),
                          ),
                        ),
                      ],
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
