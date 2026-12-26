import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'mutation_queue.dart';

/// Opens [MutationOutboxSheet] inside a modal bottom sheet.
Future<void> showMutationOutboxSheet(
  BuildContext context, {
  required OfflineMutationQueue queue,
  String? serverId,
  Future<void> Function()? onFlushNow,
  Future<void> Function()? onRetryFailed,
  Future<void> Function()? onClearFailed,
  Map<String, String> serverNames = const <String, String>{},
}) {
  final colors = Theme.of(context).extension<AppColors>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors?.card ?? Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.radiusXl),
      ),
    ),
    builder: (sheetContext) => DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollController) => MutationOutboxSheet(
        queue: queue,
        serverId: serverId,
        onFlushNow: onFlushNow,
        onRetryFailed: onRetryFailed,
        onClearFailed: onClearFailed,
        serverNames: serverNames,
        scrollController: scrollController,
      ),
    ),
  );
}

/// Compact pill showing pending / failed offline mutation counts.
///
/// Renders [SizedBox.shrink] when there are no pending or failed mutations
/// unless [showWhenEmpty] is `true`.
class MutationOutboxPill extends StatelessWidget {
  const MutationOutboxPill({
    super.key,
    required this.queue,
    this.serverId,
    this.onTap,
    this.showWhenEmpty = false,
  });

  final OfflineMutationQueue queue;
  final String? serverId;
  final VoidCallback? onTap;
  final bool showWhenEmpty;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: queue,
      builder: (context, _) {
        final pending = serverId != null
            ? queue.pendingCountForServer(serverId!)
            : queue.pendingCount;
        final failed = serverId != null
            ? queue.failedCountForServer(serverId!)
            : queue.failedCount;

        if (!showWhenEmpty && pending == 0 && failed == 0) {
          return const SizedBox.shrink();
        }

        final palette = _OutboxPalette.of(context);
        final hasFailed = failed > 0;
        final accent = hasFailed
            ? palette.err
            : (pending > 0 ? palette.warn : palette.ok);
        final label = _buildPillLabel(pending: pending, failed: failed);

        return Material(
          color: accent.withValues(alpha: 0.14),
          shape: StadiumBorder(
            side: BorderSide(color: accent.withValues(alpha: 0.45)),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceMd,
                vertical: AppTokens.spaceXs + 2,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    hasFailed
                        ? LucideIcons.circleAlert
                        : (queue.isFlushing
                              ? LucideIcons.refreshCw
                              : LucideIcons.cloudUpload),
                    size: 14,
                    color: accent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _buildPillLabel({required int pending, required int failed}) {
    if (failed > 0 && pending > 0) {
      return '$pending pending · $failed failed';
    }
    if (failed > 0) {
      return '$failed failed';
    }
    if (pending > 0) {
      return '$pending pending';
    }
    return 'Synced';
  }
}

/// Reusable Outbox sheet displaying pending and dead-lettered (failed) offline
/// mutations with "Flush Now", "Retry Failed", and "Clear Failed" actions.
class MutationOutboxSheet extends StatefulWidget {
  const MutationOutboxSheet({
    super.key,
    required this.queue,
    this.serverId,
    this.onFlushNow,
    this.onRetryFailed,
    this.onClearFailed,
    this.serverNames = const <String, String>{},
    this.scrollController,
    this.clock,
  });

  final OfflineMutationQueue queue;
  final String? serverId;
  final Future<void> Function()? onFlushNow;
  final Future<void> Function()? onRetryFailed;
  final Future<void> Function()? onClearFailed;
  final Map<String, String> serverNames;
  final ScrollController? scrollController;
  final DateTime Function()? clock;

  @override
  State<MutationOutboxSheet> createState() => _MutationOutboxSheetState();
}

class _MutationOutboxSheetState extends State<MutationOutboxSheet> {
  bool _actionBusy = false;

  Future<void> _handleFlushNow() async {
    final callback = widget.onFlushNow;
    if (callback == null || _actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await callback();
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _handleRetryFailed() async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final callback = widget.onRetryFailed;
      if (callback != null) {
        await callback();
      } else {
        await widget.queue.retryFailed(serverId: widget.serverId);
        final flushCallback = widget.onFlushNow;
        if (flushCallback != null) {
          await flushCallback();
        }
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _handleClearFailed() async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final callback = widget.onClearFailed;
      if (callback != null) {
        await callback();
      } else {
        await widget.queue.clearFailed(serverId: widget.serverId);
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _handleRetrySingle(OfflineMutation mutation) async {
    if (_actionBusy) return;
    await widget.queue.retryMutation(mutation.id);
  }

  Future<void> _handleRemoveSingle(OfflineMutation mutation) async {
    if (_actionBusy) return;
    await widget.queue.removeMutation(mutation.id);
  }

  @override
  Widget build(BuildContext context) {
    final palette = _OutboxPalette.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.queue,
      builder: (context, _) {
        final serverId = widget.serverId;
        final pending = serverId != null
            ? widget.queue.pendingForServer(serverId)
            : widget.queue.pending;
        final failed = serverId != null
            ? widget.queue.failedForServer(serverId)
            : widget.queue.failed;
        final isFlushing = serverId != null
            ? widget.queue.isFlushingServer(serverId)
            : widget.queue.isFlushing;
        final busy = _actionBusy || isFlushing;
        final now = (widget.clock ?? () => DateTime.now().toUtc())();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: AppTokens.spaceSm),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceLg,
                AppTokens.spaceMd,
                AppTokens.spaceSm,
                AppTokens.spaceSm,
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    LucideIcons.cloudUpload,
                    size: 20,
                    color: palette.accent,
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Offline Outbox',
                          style: textTheme.titleMedium?.copyWith(
                            color: palette.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${pending.length} pending · ${failed.length} failed',
                          style: textTheme.bodySmall?.copyWith(
                            color: palette.dim,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (Navigator.canPop(context))
                    IconButton(
                      tooltip: 'Close',
                      icon: Icon(LucideIcons.x, size: 18, color: palette.dim),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
            ),
            // Action buttons
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceLg,
                vertical: AppTokens.spaceXs,
              ),
              child: Wrap(
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceSm,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed:
                        (!busy &&
                            pending.isNotEmpty &&
                            widget.onFlushNow != null)
                        ? _handleFlushNow
                        : null,
                    icon: busy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.refreshCw, size: 15),
                    label: const Text('Flush Now'),
                  ),
                  OutlinedButton.icon(
                    onPressed: (!busy && failed.isNotEmpty)
                        ? _handleRetryFailed
                        : null,
                    icon: const Icon(LucideIcons.rotateCcw, size: 15),
                    label: const Text('Retry Failed'),
                  ),
                  TextButton.icon(
                    onPressed: (!busy && failed.isNotEmpty)
                        ? _handleClearFailed
                        : null,
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 15,
                      color: (!busy && failed.isNotEmpty)
                          ? palette.err
                          : palette.faint,
                    ),
                    label: Text(
                      'Clear Failed',
                      style: TextStyle(
                        color: (!busy && failed.isNotEmpty)
                            ? palette.err
                            : palette.faint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.line),
            // Body list
            Expanded(
              child: (pending.isEmpty && failed.isEmpty)
                  ? _EmptyOutboxState(palette: palette)
                  : ListView(
                      controller: widget.scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceLg,
                        vertical: AppTokens.spaceMd,
                      ),
                      children: <Widget>[
                        if (pending.isNotEmpty) ...<Widget>[
                          _SectionHeader(
                            title: 'Pending (${pending.length})',
                            color: palette.warn,
                          ),
                          const SizedBox(height: AppTokens.spaceSm),
                          for (final item in pending)
                            _MutationTile(
                              mutation: item,
                              palette: palette,
                              now: now,
                              serverLabel: serverId == null
                                  ? (widget.serverNames[item.serverId] ??
                                        item.serverId)
                                  : null,
                              onRemove: () => _handleRemoveSingle(item),
                            ),
                          if (failed.isNotEmpty)
                            const SizedBox(height: AppTokens.spaceLg),
                        ],
                        if (failed.isNotEmpty) ...<Widget>[
                          _SectionHeader(
                            title: 'Failed (${failed.length})',
                            color: palette.err,
                          ),
                          const SizedBox(height: AppTokens.spaceSm),
                          for (final item in failed)
                            _MutationTile(
                              mutation: item,
                              palette: palette,
                              now: now,
                              serverLabel: serverId == null
                                  ? (widget.serverNames[item.serverId] ??
                                        item.serverId)
                                  : null,
                              onRetry: () => _handleRetrySingle(item),
                              onRemove: () => _handleRemoveSingle(item),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _EmptyOutboxState extends StatelessWidget {
  const _EmptyOutboxState({required this.palette});

  final _OutboxPalette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(LucideIcons.circleCheck, size: 36, color: palette.ok),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              'All offline changes synced',
              style: textTheme.titleSmall?.copyWith(
                color: palette.text,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTokens.spaceXs),
            Text(
              'Actions performed while offline will queue here and replay automatically on reconnect.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: palette.dim),
            ),
          ],
        ),
      ),
    );
  }
}

class _MutationTile extends StatelessWidget {
  const _MutationTile({
    required this.mutation,
    required this.palette,
    required this.now,
    this.serverLabel,
    this.onRetry,
    this.onRemove,
  });

  final OfflineMutation mutation;
  final _OutboxPalette palette;
  final DateTime now;
  final String? serverLabel;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isFailed = mutation.status == MutationStatus.failed;
    final iconColor = isFailed ? palette.err : palette.accent;
    final subtitle = _buildSubtitle();

    return Container(
      margin: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(
          color: isFailed ? palette.err.withValues(alpha: 0.4) : palette.line,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(
              _iconForType(mutation.type),
              size: 16,
              color: iconColor,
            ),
          ),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  mutation.displaySummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: palette.text,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: isFailed ? palette.err : palette.dim,
                    ),
                  ),
                ],
                if (serverLabel != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    'Server: $serverLabel',
                    style: textTheme.labelSmall?.copyWith(color: palette.faint),
                  ),
                ],
              ],
            ),
          ),
          if (onRetry != null)
            IconButton(
              tooltip: 'Retry',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                LucideIcons.rotateCcw,
                size: 16,
                color: palette.accent,
              ),
              onPressed: onRetry,
            ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.x, size: 16, color: palette.dim),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }

  String _buildSubtitle() {
    if (mutation.status == MutationStatus.failed) {
      final parts = <String>[];
      if (mutation.isPermanentFailure) {
        parts.add(
          mutation.lastStatusCode != null
              ? 'Permanent (${mutation.lastStatusCode})'
              : 'Permanent error',
        );
      } else {
        parts.add('Failed after ${mutation.retryCount} retries');
      }
      final err = mutation.lastError;
      if (err != null && err.isNotEmpty) {
        parts.add(err);
      }
      return parts.join(' · ');
    }

    final parts = <String>[];
    if (mutation.retryCount > 0) {
      parts.add('Retry #${mutation.retryCount}');
    }
    final nextRetry = mutation.nextRetryAt;
    if (nextRetry != null && nextRetry.isAfter(now)) {
      final remaining = nextRetry.difference(now);
      parts.add('Next try in ${_formatDuration(remaining)}');
    } else {
      parts.add('Waiting to sync');
    }
    return parts.join(' · ');
  }

  static String _formatDuration(Duration duration) {
    if (duration.inSeconds < 60) {
      return '${duration.inSeconds.clamp(1, 59)}s';
    }
    final mins = duration.inMinutes;
    final secs = duration.inSeconds % 60;
    return secs == 0 ? '${mins}m' : '${mins}m ${secs}s';
  }

  static IconData _iconForType(MutationType type) => switch (type) {
    MutationType.star => LucideIcons.heart,
    MutationType.unstar => LucideIcons.heartOff,
    MutationType.setRating => LucideIcons.star,
    MutationType.scrobble => LucideIcons.disc3,
    MutationType.playlistAdd => LucideIcons.listPlus,
    MutationType.playlistRemove => LucideIcons.listMinus,
    MutationType.playlistCreate => LucideIcons.listMusic,
    MutationType.savePlayQueue => LucideIcons.listOrdered,
    MutationType.savePreference => LucideIcons.slidersHorizontal,
  };
}

class _OutboxPalette {
  const _OutboxPalette({
    required this.elevated,
    required this.line,
    required this.text,
    required this.dim,
    required this.faint,
    required this.accent,
    required this.ok,
    required this.warn,
    required this.err,
  });

  final Color elevated;
  final Color line;
  final Color text;
  final Color dim;
  final Color faint;
  final Color accent;
  final Color ok;
  final Color warn;
  final Color err;

  factory _OutboxPalette.of(BuildContext context) {
    final ext = Theme.of(context).extension<AppColors>();
    if (ext != null) {
      return _OutboxPalette(
        elevated: ext.elevated,
        line: ext.line,
        text: ext.text,
        dim: ext.dim,
        faint: ext.faint,
        accent: ext.accent,
        ok: ext.ok,
        warn: ext.warn,
        err: ext.err,
      );
    }
    final cs = Theme.of(context).colorScheme;
    final isLight = cs.brightness == Brightness.light;
    return _OutboxPalette(
      elevated: cs.surfaceContainerHighest,
      line: cs.outlineVariant,
      text: cs.onSurface,
      dim: cs.onSurfaceVariant,
      faint: cs.onSurfaceVariant.withValues(alpha: 0.7),
      accent: cs.primary,
      ok: isLight ? AppColors.semanticOkLight : AppColors.semanticOk,
      warn: isLight ? AppColors.semanticWarnLight : AppColors.semanticWarn,
      err: isLight ? AppColors.semanticErrLight : AppColors.semanticErr,
    );
  }
}
