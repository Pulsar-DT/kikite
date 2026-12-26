import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../../l10n/l10n.dart';
import '../player/player_widgets.dart';

const List<int> kDownloadCapPresetsMb = [512, 1024, 2048, 4096, 8192, 16384, 0];

String formatDownloadBytes(int bytes) => formatBytes(bytes);

String formatDownloadCapLabel(int capMb) {
  if (capMb <= 0) return 'Unlimited';
  if (capMb >= 1024 && capMb % 1024 == 0) return '${capMb ~/ 1024} GB';
  return '$capMb MB';
}

String formatOfflineQualityTag(OfflineTrackEntry entry) {
  final fmt = (entry.format.isNotEmpty && entry.format != 'raw')
      ? entry.format.toUpperCase()
      : (entry.track.suffix.isNotEmpty
            ? entry.track.suffix.toUpperCase()
            : 'RAW');
  if (entry.bitRate > 0) return '$fmt · ${entry.bitRate}k';
  return fmt;
}

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  OfflineFilterKind _filter = OfflineFilterKind.all;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _retryAllFailed(BuildContext context) async {
    final dm = ref.read(downloadManagerProvider);
    final count = await dm.retryAllFailed();
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? 'Re-queued $count failed download${count == 1 ? '' : 's'}'
              : 'No failed downloads to retry',
        ),
      ),
    );
  }

  Future<void> _verifyAndRepair(BuildContext context) async {
    final dm = ref.read(downloadManagerProvider);
    final result = await dm.verifyAndRepairDownloads();
    if (!context.mounted) return;
    final msg = !result.hasIssues
        ? 'Verified ${result.checkedCount} offline track${result.checkedCount == 1 ? '' : 's'} — all healthy'
        : 'Verified ${result.checkedCount} track${result.checkedCount == 1 ? '' : 's'}: '
              '${result.requeuedCount} re-queued, ${result.removedOrphanCount} orphan${result.removedOrphanCount == 1 ? '' : 's'} cleaned';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _toggleKeepSynced(
    BuildContext context,
    OfflineContainerEntry container,
    bool keepSynced,
  ) async {
    final dm = ref.read(downloadManagerProvider);
    await dm.setCollectionKeepSynced(
      type: container.type,
      id: container.id,
      keepSynced: keepSynced,
      title: container.title,
      subtitle: container.subtitle,
      coverId: container.coverId,
      trackIds: container.trackIds,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          keepSynced
              ? 'Keeping "${container.title}" synced offline'
              : 'Stopped auto-syncing "${container.title}"',
        ),
      ),
    );
  }

  Future<void> _syncAllCollections(BuildContext context) async {
    final dm = ref.read(downloadManagerProvider);
    final added = await dm.syncAllDownloadedCollections();
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          added > 0
              ? context.l10n.brwSyncedDownloadsQueued(added)
              : context.l10n.brwAllDownloadsUpToDate,
        ),
      ),
    );
  }

  Future<void> _syncSingleContainer(
    BuildContext context,
    OfflineContainerEntry container,
  ) async {
    final dm = ref.read(downloadManagerProvider);
    final added = await dm.syncDownloadedCollection(container);
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          added > 0
              ? context.l10n.brwSyncedCollectionQueued(container.title, added)
              : context.l10n.brwCollectionUpToDate(container.title),
        ),
      ),
    );
  }

  Future<void> _redownloadContainer(
    BuildContext context,
    OfflineContainerEntry container,
  ) async {
    final dm = ref.read(downloadManagerProvider);
    final count = await dm.redownloadContainerAtCurrentQuality(
      container.type,
      container.id,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? context.l10n.brwRedownloadingCollection(count, container.title)
              : context.l10n.brwNoTracksToRedownload(container.title),
        ),
      ),
    );
  }

  Future<void> _redownloadTrack(
    BuildContext context,
    OfflineTrackEntry entry,
  ) async {
    final dm = ref.read(downloadManagerProvider);
    final ok = await dm.redownloadTrackAtCurrentQuality(entry.track.id);
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? context.l10n.brwRedownloadingTrack(entry.track.title)
              : context.l10n.brwUnableToRedownloadTrack(entry.track.title),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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

    final filteredAlbums = filterOfflineContainers(
      dl.albums,
      dl.tracks,
      query: _searchQuery,
    );
    final filteredPlaylists = filterOfflineContainers(
      dl.playlists,
      dl.tracks,
      query: _searchQuery,
    );
    final filteredCompletedTracks = filterOfflineTracks(
      dl.completedTracks,
      query: _searchQuery,
    );
    final filteredActiveTransfers = filterOfflineTracks(
      dl.inProgressTransfers,
      query: _searchQuery,
    );
    final filteredFailedTransfers = filterOfflineTracks(
      dl.failedTransfers,
      query: _searchQuery,
    );
    final filteredAllTransfers = filterOfflineTracks(
      dl.activeTransfers,
      query: _searchQuery,
    );

    ref.listen<int>(searchFocusRequestProvider, (_, _) {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });

    final hasTransfersOrPaused =
        dl.inProgressTransfers.isNotEmpty || dl.isPaused;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        AppTokens.spaceLg,
        horizontalPad,
        AppTokens.spaceXl,
      ),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (isDesktop)
              Text(
                l10n.downloadsTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              )
            else
              const SizedBox.shrink(),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _DownloadsPillToggle(
                  key: const Key('downloads-offline-mode-chip'),
                  icon: settings.offlineMode
                      ? LucideIcons.cloudOff
                      : LucideIcons.cloud,
                  iconColor: settings.offlineMode ? c.warn : c.dim,
                  label: settings.offlineMode
                      ? l10n.brwOfflineModeOn
                      : l10n.downloadsOfflineMode,
                  selected: settings.offlineMode,
                  accentColor: c.warn,
                  onTap: () {
                    AppHaptics.selection();
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setOfflineMode(!settings.offlineMode),
                    );
                  },
                ),
                if (DownloadStorage.isSupported &&
                    dl.failedTransfers.isNotEmpty)
                  OutlinedButton.icon(
                    key: const Key('downloads-retry-all-failed-btn'),
                    onPressed: () {
                      AppHaptics.light();
                      unawaited(_retryAllFailed(context));
                    },
                    icon: const Icon(LucideIcons.rotateCw, size: 15),
                    label: Text(
                      'Retry All Failed (${dl.failedTransfers.length})',
                    ),
                  ),
                if (DownloadStorage.isSupported && hasTransfersOrPaused)
                  OutlinedButton.icon(
                    key: const Key('downloads-pause-resume-all-btn'),
                    onPressed: () {
                      AppHaptics.light();
                      final dm = ref.read(downloadManagerProvider);
                      unawaited(dl.isPaused ? dm.resumeAll() : dm.pauseAll());
                    },
                    icon: Icon(
                      dl.isPaused ? LucideIcons.play : LucideIcons.pause,
                      size: 15,
                    ),
                    label: Text(
                      dl.isPaused
                          ? l10n.downloadsResumeAll
                          : l10n.downloadsPauseAll,
                    ),
                  ),
                if (DownloadStorage.isSupported &&
                    dl.containers.isNotEmpty &&
                    !settings.offlineMode)
                  OutlinedButton.icon(
                    key: const Key('downloads-sync-now-btn'),
                    onPressed: dl.syncingCollections
                        ? null
                        : () => unawaited(_syncAllCollections(context)),
                    icon: dl.syncingCollections
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.refreshCw, size: 15),
                    label: Text(
                      dl.syncingCollections ? l10n.brwSyncing : l10n.brwSyncNow,
                    ),
                  ),
                if (dl.completedTracks.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () {
                      AppHaptics.light();
                      final source = filteredCompletedTracks.isNotEmpty
                          ? filteredCompletedTracks
                          : dl.completedTracks;
                      final list = [for (final e in source) e.track];
                      unawaited(
                        ref.read(playbackControllerProvider).playTracks(list),
                      );
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(l10n.commonPlayAll),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceMd),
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
                    l10n.brwOfflineDownloadsNativeOnly,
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
            isPaused: dl.isPaused,
            hasAnyDownloads: dl.allList.isNotEmpty || dl.containers.isNotEmpty,
            maxConcurrent: dl.maxConcurrent,
            syncedCollectionCount: dl.syncedCollections.length,
            syncingCollections: dl.syncingCollections,
            offlineMode: settings.offlineMode,
            onCapChanged: (mb) => unawaited(
              ref.read(settingsProvider.notifier).setDownloadCapMb(mb),
            ),
            onMaxConcurrentChanged: (concurrency) => unawaited(
              ref.read(downloadManagerProvider).setMaxConcurrent(concurrency),
            ),
            onVerifyRepair: () => unawaited(_verifyAndRepair(context)),
            onSyncNow: () => unawaited(_syncAllCollections(context)),
            onBackfillLyrics: () async {
              final updated = await ref
                  .read(downloadManagerProvider)
                  .backfillMissingLyrics();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    updated > 0
                        ? context.l10n.brwCachedOfflineLyrics(updated)
                        : context.l10n.brwNoNewOfflineLyrics,
                  ),
                ),
              );
            },
            onClearAll: () => _confirmClearAll(context),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: c.line),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.search, size: 16, color: c.dim),
                const SizedBox(width: 8),
                Expanded(
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      if (_searchQuery.isEmpty)
                        IgnorePointer(
                          child: Text(
                            l10n.brwDownloadsFilterHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.faint, fontSize: 13.5),
                          ),
                        ),
                      TextField(
                        key: const Key('downloads-search-field'),
                        controller: _searchCtrl,
                        focusNode: _searchFocusNode,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: TextStyle(color: c.text, fontSize: 13.5),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    tooltip: l10n.brwClearSearch,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.x, size: 15),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final kind in OfflineFilterKind.values) ...[
                  _DownloadsPillToggle(
                    key: Key('downloads-filter-${kind.name}'),
                    label: _chipLabel(l10n, kind, dl),
                    selected: _filter == kind,
                    accentColor: c.accent,
                    onTap: () {
                      AppHaptics.selection();
                      setState(() => _filter = kind);
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          ..._buildFilteredBody(
            context: context,
            dl: dl,
            offlineMode: settings.offlineMode,
            filteredAlbums: filteredAlbums,
            filteredPlaylists: filteredPlaylists,
            filteredCompletedTracks: filteredCompletedTracks,
            filteredActiveTransfers: filteredActiveTransfers,
            filteredFailedTransfers: filteredFailedTransfers,
            filteredAllTransfers: filteredAllTransfers,
          ),
        ],
      ],
    );
  }

  String _chipLabel(
    AppLocalizations l10n,
    OfflineFilterKind kind,
    DownloadsState dl,
  ) => switch (kind) {
    OfflineFilterKind.all => l10n.commonAll,
    OfflineFilterKind.albums => l10n.libraryAlbums,
    OfflineFilterKind.playlists => l10n.libraryPlaylists,
    OfflineFilterKind.tracks => l10n.librarySongs,
    OfflineFilterKind.active =>
      dl.inProgressTransfers.isNotEmpty
          ? '${l10n.downloadsActive} · ${dl.inProgressTransfers.length}'
          : l10n.downloadsActive,
    OfflineFilterKind.failed =>
      dl.failedTransfers.isNotEmpty
          ? '${l10n.downloadsFailed} · ${dl.failedTransfers.length}'
          : l10n.downloadsFailed,
  };

  List<Widget> _buildFilteredBody({
    required BuildContext context,
    required DownloadsState dl,
    required bool offlineMode,
    required List<OfflineContainerEntry> filteredAlbums,
    required List<OfflineContainerEntry> filteredPlaylists,
    required List<OfflineTrackEntry> filteredCompletedTracks,
    required List<OfflineTrackEntry> filteredActiveTransfers,
    required List<OfflineTrackEntry> filteredFailedTransfers,
    required List<OfflineTrackEntry> filteredAllTransfers,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final hasQuery = _searchQuery.trim().isNotEmpty;

    Widget buildTransferSection(
      String title,
      List<OfflineTrackEntry> items,
      String emptyMsg,
    ) {
      if (items.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
          child: Center(child: Text(emptyMsg, style: TextStyle(color: c.dim))),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppTokens.spaceSm),
          for (final entry in items)
            _TransferTile(
              entry: entry,
              isPaused: dl.isPaused,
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
      );
    }

    switch (_filter) {
      case OfflineFilterKind.active:
        return [
          buildTransferSection(
            l10n.brwActiveAndQueuedCount(filteredActiveTransfers.length),
            filteredActiveTransfers,
            hasQuery
                ? l10n.brwNoMatchingActiveDownloads
                : l10n.brwNoActiveDownloads,
          ),
        ];
      case OfflineFilterKind.failed:
        return [
          buildTransferSection(
            l10n.brwFailedDownloadsCount(filteredFailedTransfers.length),
            filteredFailedTransfers,
            hasQuery
                ? l10n.brwNoMatchingFailedDownloads
                : l10n.brwNoFailedDownloads,
          ),
        ];
      case OfflineFilterKind.albums:
        return [
          _ContainerList(
            emptyLabel: hasQuery
                ? l10n.brwNoMatchingDownloadedAlbums
                : l10n.brwNoDownloadedAlbums,
            containers: filteredAlbums,
            allTracks: dl.tracks,
            fallbackIcon: LucideIcons.disc3,
            offlineMode: offlineMode,
            onPlay: (tracks) =>
                ref.read(playbackControllerProvider).playTracks(tracks),
            onShuffle: (tracks) => ref
                .read(playbackControllerProvider)
                .playTracks(tracks, shuffle: true, pickRandomStart: true),
            onSync: (container) =>
                unawaited(_syncSingleContainer(context, container)),
            isSynced: (container) =>
                dl.isCollectionSynced(container.type, container.id),
            onToggleKeepSynced: (container, keepSynced) =>
                unawaited(_toggleKeepSynced(context, container, keepSynced)),
            onRedownload: (container) =>
                unawaited(_redownloadContainer(context, container)),
            onDelete: (container) =>
                unawaited(_confirmRemoveContainer(context, container)),
          ),
        ];
      case OfflineFilterKind.playlists:
        return [
          _ContainerList(
            emptyLabel: hasQuery
                ? l10n.brwNoMatchingDownloadedPlaylists
                : l10n.brwNoDownloadedPlaylists,
            containers: filteredPlaylists,
            allTracks: dl.tracks,
            fallbackIcon: LucideIcons.listMusic,
            offlineMode: offlineMode,
            onPlay: (tracks) =>
                ref.read(playbackControllerProvider).playTracks(tracks),
            onShuffle: (tracks) => ref
                .read(playbackControllerProvider)
                .playTracks(tracks, shuffle: true, pickRandomStart: true),
            onSync: (container) =>
                unawaited(_syncSingleContainer(context, container)),
            isSynced: (container) =>
                dl.isCollectionSynced(container.type, container.id),
            onToggleKeepSynced: (container, keepSynced) =>
                unawaited(_toggleKeepSynced(context, container, keepSynced)),
            onRedownload: (container) =>
                unawaited(_redownloadContainer(context, container)),
            onDelete: (container) =>
                unawaited(_confirmRemoveContainer(context, container)),
          ),
        ];
      case OfflineFilterKind.tracks:
        return [
          _OfflineTracksList(
            entries: filteredCompletedTracks,
            emptyLabel: hasQuery
                ? l10n.brwNoMatchingDownloadedTracks
                : l10n.downloadsEmptyTitle,
            offlineMode: offlineMode,
            onRedownload: (entry) => unawaited(_redownloadTrack(context, entry)),
          ),
        ];
      case OfflineFilterKind.all:
        final sections = <Widget>[];
        if (filteredAllTransfers.isNotEmpty) {
          sections.add(
            buildTransferSection(
              l10n.brwQueueAndTransfersCount(filteredAllTransfers.length),
              filteredAllTransfers,
              '',
            ),
          );
          sections.add(const SizedBox(height: AppTokens.spaceLg));
        }
        if (filteredAlbums.isNotEmpty) {
          sections.add(
            Text(
              '${l10n.libraryAlbums} (${filteredAlbums.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          );
          sections.add(const SizedBox(height: AppTokens.spaceSm));
          sections.add(
            _ContainerList(
              emptyLabel: '',
              containers: filteredAlbums,
              allTracks: dl.tracks,
              fallbackIcon: LucideIcons.disc3,
              offlineMode: offlineMode,
              onPlay: (tracks) =>
                  ref.read(playbackControllerProvider).playTracks(tracks),
              onShuffle: (tracks) => ref
                  .read(playbackControllerProvider)
                  .playTracks(tracks, shuffle: true, pickRandomStart: true),
              onSync: (container) =>
                  unawaited(_syncSingleContainer(context, container)),
              isSynced: (container) =>
                  dl.isCollectionSynced(container.type, container.id),
              onToggleKeepSynced: (container, keepSynced) =>
                  unawaited(_toggleKeepSynced(context, container, keepSynced)),
              onRedownload: (container) =>
                  unawaited(_redownloadContainer(context, container)),
              onDelete: (container) =>
                  unawaited(_confirmRemoveContainer(context, container)),
            ),
          );
          sections.add(const SizedBox(height: AppTokens.spaceLg));
        }
        if (filteredPlaylists.isNotEmpty) {
          sections.add(
            Text(
              '${l10n.libraryPlaylists} (${filteredPlaylists.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          );
          sections.add(const SizedBox(height: AppTokens.spaceSm));
          sections.add(
            _ContainerList(
              emptyLabel: '',
              containers: filteredPlaylists,
              allTracks: dl.tracks,
              fallbackIcon: LucideIcons.listMusic,
              offlineMode: offlineMode,
              onPlay: (tracks) =>
                  ref.read(playbackControllerProvider).playTracks(tracks),
              onShuffle: (tracks) => ref
                  .read(playbackControllerProvider)
                  .playTracks(tracks, shuffle: true, pickRandomStart: true),
              onSync: (container) =>
                  unawaited(_syncSingleContainer(context, container)),
              isSynced: (container) =>
                  dl.isCollectionSynced(container.type, container.id),
              onToggleKeepSynced: (container, keepSynced) =>
                  unawaited(_toggleKeepSynced(context, container, keepSynced)),
              onRedownload: (container) =>
                  unawaited(_redownloadContainer(context, container)),
              onDelete: (container) =>
                  unawaited(_confirmRemoveContainer(context, container)),
            ),
          );
          sections.add(const SizedBox(height: AppTokens.spaceLg));
        }
        if (filteredCompletedTracks.isNotEmpty) {
          sections.add(
            Text(
              '${l10n.librarySongs} (${filteredCompletedTracks.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          );
          sections.add(const SizedBox(height: AppTokens.spaceSm));
          sections.add(
            _OfflineTracksList(
              entries: filteredCompletedTracks,
              emptyLabel: '',
              offlineMode: offlineMode,
              onRedownload: (entry) =>
                  unawaited(_redownloadTrack(context, entry)),
            ),
          );
        }
        if (sections.isEmpty) {
          sections.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
              child: Center(
                child: hasQuery
                    ? Text(
                        l10n.brwNoDownloadedItemsMatch(_searchQuery),
                        style: TextStyle(color: c.dim),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.downloadsEmptyTitle,
                            style: TextStyle(
                              color: c.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.downloadsEmptySubtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: c.dim, fontSize: 13),
                          ),
                        ],
                      ),
              ),
            ),
          );
        }
        return sections;
    }
  }

  Future<void> _confirmRemoveContainer(
    BuildContext context,
    OfflineContainerEntry container,
  ) async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.elevated,
        title: Text(
          container.type == 'playlist'
              ? ctx.l10n.brwRemoveDownloadedPlaylistTitle
              : ctx.l10n.brwRemoveDownloadedAlbumTitle,
        ),
        content: Text(ctx.l10n.brwRemoveOfflineDownloadsBody(container.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.err,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.l10n.commonRemove),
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
        title: Text(ctx.l10n.brwClearAllDownloadsTitle),
        content: Text(ctx.l10n.brwClearAllDownloadsBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.l10n.downloadsClearAll),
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
    required this.isPaused,
    required this.hasAnyDownloads,
    required this.maxConcurrent,
    required this.syncedCollectionCount,
    required this.syncingCollections,
    required this.offlineMode,
    required this.onCapChanged,
    required this.onMaxConcurrentChanged,
    required this.onVerifyRepair,
    required this.onSyncNow,
    required this.onBackfillLyrics,
    required this.onClearAll,
  });

  final int usedBytes;
  final int capMb;
  final double progress;
  final int trackCount;
  final int missingLyricsCount;
  final bool backfillingLyrics;
  final bool isPaused;
  final bool hasAnyDownloads;
  final int maxConcurrent;
  final int syncedCollectionCount;
  final bool syncingCollections;
  final bool offlineMode;
  final void Function(int mb) onCapChanged;
  final void Function(int concurrency) onMaxConcurrentChanged;
  final VoidCallback onVerifyRepair;
  final VoidCallback onSyncNow;
  final VoidCallback onBackfillLyrics;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
                  isPaused
                      ? l10n.brwStorageUsedOfflineTracksPaused(
                          formatDownloadBytes(usedBytes),
                          trackCount,
                        )
                      : l10n.brwStorageUsedOfflineTracks(
                          formatDownloadBytes(usedBytes),
                          trackCount,
                        ),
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
                            ? l10n.brwCapUnlimited
                            : l10n.brwCapLabel(formatDownloadCapLabel(preset)),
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
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: c.elevated,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: c.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.layers, size: 14, color: c.dim),
                    const SizedBox(width: 6),
                    DropdownButton<int>(
                      key: const Key('downloads-concurrency-dropdown'),
                      value: maxConcurrent.clamp(
                        kMinDownloadConcurrency,
                        kMaxDownloadConcurrency,
                      ),
                      underline: const SizedBox.shrink(),
                      isDense: true,
                      items: [
                        for (
                          var n = kMinDownloadConcurrency;
                          n <= kMaxDownloadConcurrency;
                          n++
                        )
                          DropdownMenuItem(
                            value: n,
                            child: Text(
                              'Concurrency: ${n}x',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) onMaxConcurrentChanged(val);
                      },
                    ),
                  ],
                ),
              ),
              if (syncedCollectionCount > 0)
                OutlinedButton.icon(
                  key: const Key('downloads-synced-summary-btn'),
                  onPressed: (offlineMode || syncingCollections)
                      ? null
                      : onSyncNow,
                  icon: syncingCollections
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(LucideIcons.refreshCw, size: 14, color: c.accent),
                  label: Text(
                    '$syncedCollectionCount Synced · Sync Now',
                  ),
                ),
              if (hasAnyDownloads)
                OutlinedButton.icon(
                  key: const Key('downloads-verify-repair-btn'),
                  onPressed: onVerifyRepair,
                  icon: const Icon(LucideIcons.shieldCheck, size: 15),
                  label: const Text('Verify & Repair'),
                ),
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
                        ? l10n.brwCachingLyrics
                        : l10n.brwCacheLyricsCount(missingLyricsCount),
                  ),
                ),
              if (hasAnyDownloads)
                OutlinedButton.icon(
                  onPressed: onClearAll,
                  icon: Icon(LucideIcons.trash2, size: 15, color: c.err),
                  label: Text(
                    context.l10n.downloadsClearAll,
                    style: TextStyle(color: c.err),
                  ),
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
    required this.isPaused,
    required this.onRetry,
    required this.onRemove,
  });

  final OfflineTrackEntry entry;
  final bool isPaused;
  final VoidCallback onRetry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final statusLabel = switch (entry.status) {
      DownloadTaskStatus.queued =>
        isPaused ? l10n.brwPaused : l10n.downloadsQueued,
      DownloadTaskStatus.downloading =>
        entry.totalBytes > 0
            ? '${l10n.commonDownloading} · ${formatDownloadBytes(entry.bytesReceived)} / ${formatDownloadBytes(entry.totalBytes)}'
            : '${l10n.commonDownloading}…',
      DownloadTaskStatus.failed => entry.errorMessage ?? l10n.brwDownloadFailed,
      DownloadTaskStatus.completed => l10n.downloadsCompleted,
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
                        : (isPaused && entry.status == DownloadTaskStatus.queued
                              ? c.warn
                              : c.dim),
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
              tooltip: l10n.commonRetry,
              onPressed: onRetry,
              icon: const Icon(LucideIcons.rotateCw, size: 16),
            ),
          IconButton(
            tooltip: l10n.commonRemove,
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
    required this.offlineMode,
    required this.onPlay,
    required this.onShuffle,
    required this.onSync,
    required this.isSynced,
    required this.onToggleKeepSynced,
    required this.onRedownload,
    required this.onDelete,
  });

  final String emptyLabel;
  final List<OfflineContainerEntry> containers;
  final Map<String, OfflineTrackEntry> allTracks;
  final IconData fallbackIcon;
  final bool offlineMode;
  final void Function(List<Track> tracks) onPlay;
  final void Function(List<Track> tracks) onShuffle;
  final void Function(OfflineContainerEntry container) onSync;
  final bool Function(OfflineContainerEntry container) isSynced;
  final void Function(OfflineContainerEntry container, bool keepSynced)
  onToggleKeepSynced;
  final void Function(OfflineContainerEntry container) onRedownload;
  final void Function(OfflineContainerEntry container) onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (containers.isEmpty) {
      if (emptyLabel.isEmpty) return const SizedBox.shrink();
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
            offlineMode: offlineMode,
            isSynced: isSynced(item),
            onPlay: onPlay,
            onShuffle: onShuffle,
            onSync: () => onSync(item),
            onToggleKeepSynced: (v) => onToggleKeepSynced(item, v),
            onRedownload: () => onRedownload(item),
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
    required this.offlineMode,
    required this.isSynced,
    required this.onPlay,
    required this.onShuffle,
    required this.onSync,
    required this.onToggleKeepSynced,
    required this.onRedownload,
    required this.onDelete,
  });

  final OfflineContainerEntry entry;
  final Map<String, OfflineTrackEntry> allTracks;
  final IconData fallbackIcon;
  final bool offlineMode;
  final bool isSynced;
  final void Function(List<Track> tracks) onPlay;
  final void Function(List<Track> tracks) onShuffle;
  final VoidCallback onSync;
  final void Function(bool keepSynced) onToggleKeepSynced;
  final VoidCallback onRedownload;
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    if (isSynced) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: c.accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          'Synced',
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.subtitle.isNotEmpty ? '${entry.subtitle} · ' : ''}'
                  '${context.l10n.brwOfflineProgressSize(doneCount, entry.trackIds.length, formatDownloadBytes(bytes))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('downloads-keep-synced-${entry.type}-${entry.id}'),
            tooltip: isSynced
                ? 'Keep Synced Offline (On)'
                : 'Keep Synced Offline (Off)',
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: () {
              AppHaptics.selection();
              onToggleKeepSynced(!isSynced);
            },
            icon: Icon(
              isSynced ? LucideIcons.folderSync : LucideIcons.refreshCwOff,
              size: 16,
              color: isSynced ? c.accent : c.dim,
            ),
          ),
          IconButton(
            tooltip: context.l10n.commonPlay,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: resolvedTracks.isEmpty
                ? null
                : () => onPlay(resolvedTracks),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
          ),
          IconButton(
            tooltip: context.l10n.commonShuffle,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            onPressed: resolvedTracks.isEmpty
                ? null
                : () => onShuffle(resolvedTracks),
            icon: const Icon(LucideIcons.shuffle, size: 17),
          ),
          PopupMenuButton<String>(
            tooltip: context.l10n.brwMoreActions,
            icon: Icon(LucideIcons.ellipsisVertical, size: 17, color: c.dim),
            itemBuilder: (menuCtx) => [
              PopupMenuItem(
                value: 'toggle_sync',
                child: Row(
                  children: [
                    Icon(
                      isSynced
                          ? LucideIcons.folderSync
                          : LucideIcons.refreshCwOff,
                      size: 15,
                      color: isSynced ? c.accent : null,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isSynced
                          ? 'Disable Keep Synced Offline'
                          : 'Keep Synced Offline',
                    ),
                  ],
                ),
              ),
              if (!offlineMode)
                PopupMenuItem(
                  value: 'sync',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.refreshCw, size: 15),
                      const SizedBox(width: 8),
                      Text(menuCtx.l10n.brwSyncCollection),
                    ],
                  ),
                ),
              if (!offlineMode)
                PopupMenuItem(
                  value: 'redownload',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.arrowUpCircle, size: 15),
                      const SizedBox(width: 8),
                      Text(menuCtx.l10n.brwRedownloadAtCurrentQuality),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(LucideIcons.trash2, size: 15, color: c.err),
                    const SizedBox(width: 8),
                    Text(
                      menuCtx.l10n.brwRemoveDownload,
                      style: TextStyle(color: c.err),
                    ),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              switch (value) {
                case 'toggle_sync':
                  onToggleKeepSynced(!isSynced);
                case 'sync':
                  onSync();
                case 'redownload':
                  onRedownload();
                case 'delete':
                  onDelete();
              }
            },
          ),
        ],
      ),
    );
  }
}

class _OfflineTracksList extends ConsumerWidget {
  const _OfflineTracksList({
    required this.entries,
    required this.emptyLabel,
    required this.offlineMode,
    required this.onRedownload,
  });

  final List<OfflineTrackEntry> entries;
  final String emptyLabel;
  final bool offlineMode;
  final void Function(OfflineTrackEntry entry) onRedownload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    if (entries.isEmpty) {
      if (emptyLabel.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
        child: Center(
          child: Text(emptyLabel, style: TextStyle(color: c.dim)),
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
                  if (!compact) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.elevated,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: c.line),
                      ),
                      child: Text(
                        formatOfflineQualityTag(entries[i]),
                        style: TextStyle(color: c.dim, fontSize: 10.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatDownloadBytes(entries[i].fileBytes),
                      style: TextStyle(color: c.faint, fontSize: 11.5),
                    ),
                  ],
                  if (!offlineMode)
                    IconButton(
                      tooltip: context.l10n.brwRedownloadAtCurrentQuality,
                      constraints: compact
                          ? const BoxConstraints.tightFor(width: 34, height: 34)
                          : null,
                      padding: compact ? EdgeInsets.zero : null,
                      visualDensity: compact ? VisualDensity.compact : null,
                      onPressed: () => onRedownload(entries[i]),
                      icon: Icon(
                        LucideIcons.arrowUpCircle,
                        size: 15,
                        color: c.dim,
                      ),
                    ),
                  IconButton(
                    tooltip: context.l10n.brwRemoveDownload,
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

class _DownloadsPillToggle extends StatelessWidget {
  const _DownloadsPillToggle({
    super.key,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? accentColor.withValues(alpha: 0.16) : c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected ? accentColor.withValues(alpha: 0.65) : c.line,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: iconColor ?? accentColor),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? accentColor : c.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
