import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../shared/widgets/star_rating.dart';
import 'player_widgets.dart';

/// Clears everything after the currently playing track and shows an Undo
/// [SnackBar] that restores the removed tracks when tapped.
void clearQueueUpNextWithUndo(
  BuildContext context,
  PlaybackController ctrl,
  QueueState queue,
) {
  final removed = [for (final item in queue.upNext) item.track];
  if (removed.isEmpty) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  AppHaptics.selection();
  unawaited(ctrl.clearUpNext());
  final l10n = context.l10n;
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l10n.plrClearedUpNext(removed.length)),
        action: SnackBarAction(
          label: l10n.detailUndo,
          onPressed: () {
            unawaited(ctrl.addToQueue(removed));
          },
        ),
      ),
    );
}

/// Shared queue list widget used by both [QueuePanel] (expanded player / sheet)
/// and `_QueueModule` (modular workspace tile) so reorder, 1-tap remove,
/// swipe-to-dismiss, and context menu capabilities stay identical everywhere.
class SharedQueueList extends ConsumerWidget {
  const SharedQueueList({
    super.key,
    this.filteredEntries,
    this.scrollController,
    this.onBeforeNavigate,
    this.compact = false,
    this.dense = false,
    this.showArtwork = true,
    this.showDuration = false,
    this.showOverflowMenu = false,
    this.showPlayingIndicator = false,
    this.isTouchLayout = false,
    this.itemExtent,
    this.padding,
    this.keyPrefix = 'q',
    this.emptyState,
  });

  /// When non-null, renders a non-reorderable filtered view of these entries
  /// (mapping each entry back to its real queue index for tap, remove, swipe,
  /// and context-menu actions). When null, renders the full reorderable queue.
  final List<({int index, QueueItem item})>? filteredEntries;
  final ScrollController? scrollController;
  final VoidCallback? onBeforeNavigate;
  final bool compact;
  final bool dense;
  final bool showArtwork;
  final bool showDuration;
  final bool showOverflowMenu;
  final bool showPlayingIndicator;
  final bool isTouchLayout;
  final double? itemExtent;
  final EdgeInsets? padding;
  final String keyPrefix;
  final Widget? emptyState;

  Widget _buildProxyDecorator(
    BuildContext context,
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(animation.value);
        return Material(
          color: Color.lerp(c.card, c.elevated, t) ?? c.elevated,
          elevation: 6.0 * t,
          shadowColor: Colors.black.withValues(alpha: 0.45 * t),
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      },
      child: child,
    );
  }

  Widget _buildQueueRow({
    required BuildContext context,
    required WidgetRef ref,
    required QueueItem item,
    required int queueIndex,
    required int currentIndex,
    required bool isPlaying,
    required PlaybackController ctrl,
    required bool showDragHandle,
    required bool canEditQueue,
  }) {
    final c = context.colors;
    final isCurrent = queueIndex == currentIndex;
    final keyId = item.uid.isNotEmpty ? item.uid : '$queueIndex';
    final removeSize = compact ? 24.0 : 28.0;
    final removeIconSize = compact ? 13.0 : (dense ? 14.0 : 15.0);
    final gripIconSize = compact ? 14.0 : (dense ? 15.0 : 16.0);
    final artSize = dense ? 30.0 : 46.0;
    final artRadius = dense ? 4.0 : 7.0;

    final removeButton = IconButton(
      tooltip: context.l10n.plrRemoveFromQueue,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      constraints: BoxConstraints.tightFor(
        width: removeSize,
        height: removeSize,
      ),
      padding: EdgeInsets.zero,
      onPressed: () {
        AppHaptics.selection();
        unawaited(ctrl.removeQueueItem(queueIndex));
      },
      icon: Icon(
        LucideIcons.x,
        size: removeIconSize,
        color: dense ? c.faint : c.text.withValues(alpha: 0.68),
      ),
    );

    final dragHandle = showDragHandle
        ? ReorderableDragStartListener(
            index: queueIndex,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: SizedBox(
                width: dense
                    ? (compact ? 22.0 : 26.0)
                    : (isTouchLayout ? 36.0 : 24.0),
                height: dense ? removeSize : (isTouchLayout ? 40.0 : 32.0),
                child: ColoredBox(
                  color: Colors.transparent,
                  child: Center(
                    child: Icon(
                      LucideIcons.gripVertical,
                      size: gripIconSize,
                      color: dense
                          ? c.dim.withValues(alpha: 0.7)
                          : c.text.withValues(alpha: 0.68),
                    ),
                  ),
                ),
              ),
            ),
          )
        : null;

    final rowBody = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (d) => unawaited(
        showQueueItemContextMenu(
          context,
          ref,
          item.track,
          queueIndex,
          currentIndex,
          d.globalPosition,
          onBeforeNavigate: onBeforeNavigate,
        ),
      ),
      onLongPressStart: (d) => unawaited(
        showQueueItemContextMenu(
          context,
          ref,
          item.track,
          queueIndex,
          currentIndex,
          d.globalPosition,
          onBeforeNavigate: onBeforeNavigate,
        ),
      ),
      child: Material(
        color: isCurrent
            ? c.accentDim.withValues(alpha: 0.45)
            : Colors.transparent,
        child: dense
            ? InkWell(
                onTap: () => unawaited(ctrl.jumpToQueueIndex(queueIndex)),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 6 : 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: c.line.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (showArtwork && !compact) ...[
                        CoverArtView(
                          coverIdOrUrl: trackCoverId(item.track),
                          size: artSize,
                          radius: artRadius,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isCurrent
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: isCurrent ? c.accent : c.text,
                                    ),
                                  ),
                                ),
                                if (item.track.isExplicit) ...[
                                  const SizedBox(width: 5),
                                  const ExplicitBadge(compact: true),
                                ],
                              ],
                            ),
                            if (item.track.formattedArtist.isNotEmpty)
                              Text(
                                item.track.formattedArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: c.dim,
                                ),
                              ),
                          ],
                        ),
                      ),
                      removeButton,
                      ?dragHandle,
                    ],
                  ),
                ),
              )
            : InkWell(
                onTap: () => unawaited(ctrl.jumpToQueueIndex(queueIndex)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.spaceMd,
                    vertical: 6,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (showArtwork) ...[
                        SizedBox.square(
                          dimension: artSize,
                          child: CoverArtView(
                            coverIdOrUrl: trackCoverId(item.track),
                            size: artSize,
                            radius: artRadius,
                          ),
                        ),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                if (showPlayingIndicator && isCurrent) ...[
                                  PlayingIndicator(
                                    isPlaying: isPlaying,
                                    color: c.accent,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: Text(
                                    item.track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isCurrent
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isCurrent ? c.accent : c.text,
                                    ),
                                  ),
                                ),
                                if (item.track.isExplicit) ...[
                                  const SizedBox(width: 6),
                                  const ExplicitBadge(compact: true),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.track.formattedArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.text.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (showDuration) ...[
                            Text(
                              item.track.formattedDuration,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.text.withValues(alpha: 0.65),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          removeButton,
                          if (showOverflowMenu)
                            Builder(
                              builder: (btnCtx) => IconButton(
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                tooltip: context.l10n.plrQueueActions,
                                onPressed: () {
                                  final box =
                                      btnCtx.findRenderObject() as RenderBox?;
                                  if (box == null) return;
                                  final pos = box.localToGlobal(
                                    box.size.center(Offset.zero),
                                  );
                                  unawaited(
                                    showQueueItemContextMenu(
                                      context,
                                      ref,
                                      item.track,
                                      queueIndex,
                                      currentIndex,
                                      pos,
                                      onBeforeNavigate: onBeforeNavigate,
                                    ),
                                  );
                                },
                                icon: Icon(
                                  LucideIcons.moreVertical,
                                  size: 15,
                                  color: c.text.withValues(alpha: 0.68),
                                ),
                              ),
                            ),
                          ?dragHandle,
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );

    return Dismissible(
      key: ValueKey('$keyPrefix-$keyId'),
      direction: canEditQueue
          ? DismissDirection.endToStart
          : DismissDirection.none,
      background: Container(
        alignment: Alignment.centerRight,
        padding: EdgeInsets.only(right: dense ? 12 : 16),
        color: c.err.withValues(alpha: 0.22),
        child: Icon(
          LucideIcons.trash2,
          size: dense ? (compact ? 15 : 16) : 18,
          color: c.err,
        ),
      ),
      confirmDismiss: (_) async {
        if (!canEditQueue) return false;
        AppHaptics.selection();
        final prevLen = ctrl.state.queue.items.length;
        await ctrl.removeQueueItem(queueIndex);
        final after = ctrl.state.queue.items;
        final removed = item.uid.isNotEmpty
            ? !after.any((it) => it.uid == item.uid)
            : after.length < prevLen;
        return removed;
      },
      child: rowBody,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select((s) => (queue: s.queue, playing: s.playing)),
    );
    final canEditQueue = ref.watch(
      sharedSessionProvider.select((s) => s.canEditQueue),
    );
    final queue = pb.queue;
    final ctrl = ref.read(playbackControllerProvider);

    Widget wrapEmptyWithController(Widget child) {
      if (scrollController == null) return child;
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: constraints.maxWidth,
              minHeight: constraints.maxHeight,
            ),
            child: child,
          ),
        ),
      );
    }

    final filtered = filteredEntries;
    if (filtered != null) {
      if (filtered.isEmpty) {
        return wrapEmptyWithController(
          emptyState ??
              Center(
                child: Text(
                  context.l10n.plrNoMatchingTracksInQueue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: c.dim),
                ),
              ),
        );
      }
      return ListView.builder(
        controller: scrollController,
        padding: padding,
        itemExtent: itemExtent,
        itemCount: filtered.length,
        itemBuilder: (context, idx) {
          final entry = filtered[idx];
          return _buildQueueRow(
            context: context,
            ref: ref,
            item: entry.item,
            queueIndex: entry.index,
            currentIndex: queue.currentIndex,
            isPlaying: pb.playing,
            ctrl: ctrl,
            showDragHandle: false,
            canEditQueue: canEditQueue,
          );
        },
      );
    }

    if (queue.items.isEmpty) {
      return wrapEmptyWithController(
        emptyState ??
            Center(
              child: Text(
                context.l10n.plrQueueIsEmpty,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: dense ? 12 : 13, color: c.dim),
              ),
            ),
      );
    }

    return ReorderableListView.builder(
      scrollController: scrollController,
      buildDefaultDragHandles: false,
      itemExtent: itemExtent,
      padding: padding,
      itemCount: queue.items.length,
      onReorderStart: (_) => AppHaptics.medium(),
      onReorderEnd: (_) => AppHaptics.light(),
      onReorderItem: (oldIndex, newIndex) {
        AppHaptics.selection();
        unawaited(ctrl.reorderQueue(oldIndex, newIndex));
      },
      proxyDecorator: (child, index, animation) =>
          _buildProxyDecorator(context, child, index, animation),
      itemBuilder: (context, index) => _buildQueueRow(
        context: context,
        ref: ref,
        item: queue.items[index],
        queueIndex: index,
        currentIndex: queue.currentIndex,
        isPlaying: pb.playing,
        ctrl: ctrl,
        showDragHandle: true,
        canEditQueue: canEditQueue,
      ),
    );
  }
}
