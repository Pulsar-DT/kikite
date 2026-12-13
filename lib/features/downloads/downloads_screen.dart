import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../player/player_widgets.dart';

const List<int> kDownloadCapPresetsMb = [512, 1024, 2048, 4096, 8192, 16384, 0];

String formatDownloadBytes(int bytes) => formatBytes(bytes);

String formatDownloadCapLabel(int capMb) {
  if (capMb <= 0) return 'Unlimited';
  if (capMb >= 1024 && capMb % 1024 == 0) return '${capMb ~/ 1024} GB';
  return '$capMb MB';
}

enum _DownloadsTab { albums, playlists, tracks }

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  _DownloadsTab _tab = _DownloadsTab.albums;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dl = ref.watch(downloadsProvider);
    final settings = ref.watch(settingsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = AppLayoutClass.fromWidth(width).isDesktopShell;
    final horizontalPad = width >= AppLayoutClass.compactMax
        ? AppTokens.spaceXl
        : AppTokens.spaceMd;

    final usedBytes = dl.totalBytes;
    final capBytes = settings.downloadCapMb > 0
        ? settings.downloadCapMb * 1024 * 1024
        : 0;
    final meterProgress = capBytes > 0
        ? (usedBytes / capBytes).clamp(0.0, 1.0)
        : 0.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        AppTokens.spaceLg,
        horizontalPad,
        AppTokens.spaceXl,
      ),
      children: [
        if (isDesktop || dl.completedTracks.isNotEmpty) ...[
          Row(
            children: [
              if (isDesktop)
                Expanded(
                  child: Text(
                    'Downloads',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                )
              else
                const Spacer(),
              if (dl.completedTracks.isNotEmpty)
                FilledButton.icon(
                  onPressed: () {
                    AppHaptics.light();
                    final list = [for (final e in dl.completedTracks) e.track];
                    unawaited(
                      ref.read(playbackControllerProvider).playTracks(list),
                    );
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Play all'),
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        if (!DownloadStorage.isSupported)
          Container(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: c.line),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.hardDrive, size: 18, color: c.dim),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: Text(
                    'Offline file downloads are available on native desktop and mobile apps.',
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else ...[
          _StorageSummaryCard(
            usedBytes: usedBytes,
            capMb: settings.downloadCapMb,
            progress: meterProgress,
            trackCount: dl.completedTracks.length,
            missingLyricsCount: dl.missingLyricsCount,
            backfillingLyrics: dl.backfillingLyrics,
            hasAnyDownloads: dl.allList.isNotEmpty || dl.containers.isNotEmpty,
            onCapChanged: (mb) =>
                unawaited(ref.read(settingsProvider.notifier).setDownloadCapMb(mb)),
            onBackfillLyrics: () async {
              final updated = await ref
                  .read(downloadManagerProvider)
                  .backfillMissingLyrics();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    updated > 0
                        ? 'Cached offline lyrics for $updated tracks.'
                        : 'No new lyrics available for offline tracks.',
                  ),
                ),
              );
            },
            onClearAll: () => _confirmClearAll(context),
          ),
          if (dl.activeTransfers.isNotEmpty) ...[
            const SizedBox(height: AppTokens.spaceLg),
            Text(
              'Queue & transfers (${dl.activeTransfers.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppTokens.spaceSm),
            for (final entry in dl.activeTransfers)
              _TransferTile(
                entry: entry,
                onRetry: () => unawaited(
                  ref.read(downloadManagerProvider).retryDownload(entry.track.id),
                ),
                onRemove: () => unawaited(
                  ref
                      .read(downloadManagerProvider)
                      .removeTrackDownload(entry.track.id),
                ),
              ),
          ],
          const SizedBox(height: AppTokens.spaceLg),
          SegmentedButton<_DownloadsTab>(
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
            segments: [
              ButtonSegment(
                value: _DownloadsTab.albums,
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Albums (${dl.albums.length})', maxLines: 1),
                ),
              ),
              ButtonSegment(
                value: _DownloadsTab.playlists,
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Playlists (${dl.playlists.length})', maxLines: 1),
                ),
              ),
              ButtonSegment(
                value: _DownloadsTab.tracks,
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Tracks (${dl.completedTracks.length})',
                    maxLines: 1,
                  ),
                ),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (sel) {
              AppHaptics.selection();
              setState(() => _tab = sel.first);
            },
          ),
          const SizedBox(height: AppTokens.spaceMd),
          switch (_tab) {
            _DownloadsTab.albums => _ContainerList(
                emptyLabel: 'No downloaded albums yet.',
                containers: dl.albums,
                allTracks: dl.tracks,
                fallbackIcon: LucideIcons.disc3,
                onPlay: (tracks) =>
                    ref.read(playbackControllerProvider).playTracks(tracks),
                onShuffle: (tracks) => ref
                    .read(playbackControllerProvider)
                    .playTracks(tracks, shuffle: true, pickRandomStart: true),
                onDelete: (container) =>
                    unawaited(_confirmRemoveContainer(context, container)),
              ),
            _DownloadsTab.playlists => _ContainerList(
                emptyLabel: 'No downloaded playlists yet.',
                containers: dl.playlists,
                allTracks: dl.tracks,
                fallbackIcon: LucideIcons.listMusic,
                onPlay: (tracks) =>
                    ref.read(playbackControllerProvider).playTracks(tracks),
                onShuffle: (tracks) => ref
                    .read(playbackControllerProvider)
                    .playTracks(tracks, shuffle: true, pickRandomStart: true),
                onDelete: (container) =>
                    unawaited(_confirmRemoveContainer(context, container)),
              ),
            _DownloadsTab.tracks => _OfflineTracksList(entries: dl.completedTracks),
          },
        ],
      ],
    );
  }

  Future<void> _confirmRemoveContainer(
    BuildContext context,
    OfflineContainerEntry container,
  ) async {
    final c = context.colors;
    final kindLabel = container.type == 'playlist' ? 'playlist' : 'album';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.elevated,
        title: Text('Remove downloaded $kindLabel?'),
        content: Text(
          'Remove offline downloads for "${container.title}" from this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.err,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(downloadManagerProvider)
          .removeContainerDownload(container.type, container.id);
    }
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all downloads?'),
        content: const Text(
          'Removes all downloaded audio, offline covers, and cached lyrics from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(downloadManagerProvider).clearAllDownloads();
    }
  }
}

class _StorageSummaryCard extends StatelessWidget {
  const _StorageSummaryCard({
    required this.usedBytes,
    required this.capMb,
    required this.progress,
    required this.trackCount,
    required this.missingLyricsCount,
    required this.backfillingLyrics,
    required this.hasAnyDownloads,
    required this.onCapChanged,
    required this.onBackfillLyrics,
    required this.onClearAll,
  });

  final int usedBytes;
  final int capMb;
  final double progress;
  final int trackCount;
  final int missingLyricsCount;
  final bool backfillingLyrics;
  final bool hasAnyDownloads;
  final void Function(int mb) onCapChanged;
  final VoidCallback onBackfillLyrics;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.hardDriveDownload, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${formatDownloadBytes(usedBytes)} used · $trackCount offline tracks',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
              DropdownButton<int>(
                value: kDownloadCapPresetsMb.contains(capMb) ? capMb : 4096,
                underline: const SizedBox.shrink(),
                isDense: true,
                items: [
                  for (final preset in kDownloadCapPresetsMb)
                    DropdownMenuItem(
                      value: preset,
                      child: Text(
                        preset == 0
                            ? 'Cap: Unlimited'
                            : 'Cap: ${formatDownloadCapLabel(preset)}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                ],
                onChanged: (val) {
                  if (val != null) onCapChanged(val);
                },
              ),
            ],
          ),
          if (capMb > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: c.elevated,
              ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceSm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (missingLyricsCount > 0 || backfillingLyrics)
                OutlinedButton.icon(
                  onPressed: backfillingLyrics ? null : onBackfillLyrics,
                  icon: backfillingLyrics
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.micVocal, size: 15),
                  label: Text(
                    backfillingLyrics
                        ? 'Caching lyrics…'
                        : 'Cache lyrics ($missingLyricsCount)',
                  ),
                ),
              if (hasAnyDownloads)
                OutlinedButton.icon(
                  onPressed: onClearAll,
                  icon: Icon(LucideIcons.trash2, size: 15, color: c.err),
                  label: Text('Clear all', style: TextStyle(color: c.err)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TransferTile extends StatelessWidget {
  const _TransferTile({
    required this.entry,
    required this.onRetry,
    required this.onRemove,
  });

  final OfflineTrackEntry entry;
  final VoidCallback onRetry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final statusLabel = switch (entry.status) {
      DownloadTaskStatus.queued => 'Queued',
      DownloadTaskStatus.downloading => entry.totalBytes > 0
          ? 'Downloading · ${formatDownloadBytes(entry.bytesReceived)} / ${formatDownloadBytes(entry.totalBytes)}'
          : 'Downloading…',
      DownloadTaskStatus.failed => entry.errorMessage ?? 'Download failed',
      DownloadTaskStatus.completed => 'Completed',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          CoverArtView(
            coverIdOrUrl: trackCoverId(entry.track),
            size: 42,
            radius: AppTokens.radiusSm,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: entry.status == DownloadTaskStatus.failed
                        ? c.err
                        : c.dim,
                    fontSize: 11.5,
                  ),
                ),
                if (entry.status == DownloadTaskStatus.downloading) ...[
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: entry.totalBytes > 0 ? entry.progress : null,
                    minHeight: 3,
                  ),
                ],
              ],
            ),
          ),
          if (entry.status == DownloadTaskStatus.failed)
            IconButton(
              tooltip: 'Retry',
              onPressed: onRetry,
              icon: const Icon(LucideIcons.rotateCw, size: 16),
            ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: const Icon(LucideIcons.x, size: 16),
          ),
        ],
      ),
    );
  }
}

class _ContainerList extends StatelessWidget {
  const _ContainerList({
    required this.emptyLabel,
    required this.containers,
    required this.allTracks,
    required this.fallbackIcon,
    required this.onPlay,
    required this.onShuffle,
    required this.onDelete,
  });

  final String emptyLabel;
  final List<OfflineContainerEntry> containers;
  final Map<String, OfflineTrackEntry> allTracks;
  final IconData fallbackIcon;
  final void Function(List<Track> tracks) onPlay;
  final void Function(List<Track> tracks) onShuffle;
  final void Function(OfflineContainerEntry container) onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (containers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
        child: Center(
          child: Text(emptyLabel, style: TextStyle(color: c.dim)),
        ),
      );
    }

    return Column(
      children: [
        for (final item in containers)
          _ContainerCard(
            entry: item,
            allTracks: allTracks,
            fallbackIcon: fallbackIcon,
            onPlay: onPlay,
            onShuffle: onShuffle,
            onDelete: () => onDelete(item),
          ),
      ],
    );
  }
}

class _ContainerCard extends StatelessWidget {
  const _ContainerCard({
    required this.entry,
    required this.allTracks,
    required this.fallbackIcon,
    required this.onPlay,
    required this.onShuffle,
    required this.onDelete,
  });

  final OfflineContainerEntry entry;
  final Map<String, OfflineTrackEntry> allTracks;
  final IconData fallbackIcon;
  final void Function(List<Track> tracks) onPlay;
  final void Function(List<Track> tracks) onShuffle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolvedTracks = <Track>[];
    var doneCount = 0;
    var bytes = 0;
    for (final tid in entry.trackIds) {
      final row = allTracks[tid];
      if (row != null && row.isCompleted) {
        resolvedTracks.add(row.track);
        doneCount++;
        bytes += row.fileBytes;
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          CoverArtView(
            coverIdOrUrl: entry.coverId,
            size: 52,
            radius: AppTokens.radiusSm,
            fallbackIcon: fallbackIcon,
          ),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.subtitle.isNotEmpty ? '${entry.subtitle} · ' : ''}'
                  '$doneCount/${entry.trackIds.length} offline · ${formatDownloadBytes(bytes)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Play',
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: resolvedTracks.isEmpty ? null : () => onPlay(resolvedTracks),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Shuffle',
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed:
                resolvedTracks.isEmpty ? null : () => onShuffle(resolvedTracks),
            icon: const Icon(LucideIcons.shuffle, size: 17),
          ),
          IconButton(
            tooltip: 'Remove download',
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(LucideIcons.trash2, size: 17, color: c.err),
          ),
        ],
      ),
    );
  }
}

class _OfflineTracksList extends ConsumerWidget {
  const _OfflineTracksList({required this.entries});

  final List<OfflineTrackEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
        child: Center(
          child: Text(
            'No downloaded tracks yet.',
            style: TextStyle(color: c.dim),
          ),
        ),
      );
    }
    final tracks = [for (final e in entries) e.track];
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        return Column(
          children: [
            for (var i = 0; i < entries.length; i++)
              Row(
                children: [
                  Expanded(
                    child: buildPlayableTrackRow(
                      context: context,
                      ref: ref,
                      track: entries[i].track,
                      trackList: tracks,
                      listIndex: i,
                      displayIndex: compact ? null : i + 1,
                      showCover: true,
                      includeAlbumAction: true,
                    ),
                  ),
                  if (!compact)
                    Text(
                      formatDownloadBytes(entries[i].fileBytes),
                      style: TextStyle(color: c.faint, fontSize: 11.5),
                    ),
                  IconButton(
                    tooltip: 'Remove download',
                    constraints: compact
                        ? const BoxConstraints.tightFor(width: 34, height: 34)
                        : null,
                    padding: compact ? EdgeInsets.zero : null,
                    visualDensity: compact ? VisualDensity.compact : null,
                    onPressed: () => unawaited(
                      ref
                          .read(downloadManagerProvider)
                          .removeTrackDownload(entries[i].track.id),
                    ),
                    icon: Icon(LucideIcons.trash2, size: 15, color: c.dim),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}
