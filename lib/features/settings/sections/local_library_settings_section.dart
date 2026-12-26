import 'dart:async';
import 'dart:io' show FileSystemEntity, FileSystemEntityType, Platform;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/providers.dart';
import '../../../core/downloads/download_folder_service.dart';
import '../../../core/local_library/local_library_client.dart';
import '../../../core/persistence/app_database.dart' show LocalFolder;
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../playlists/playlist_dialogs.dart' show invalidatePlaylistCaches;
import '../settings_widgets.dart';

String _formatLastScanned(AppLocalizations l10n, DateTime? dt) {
  if (dt == null) return l10n.setBNeverScanned;
  final local = dt.toLocal();
  final diff = DateTime.now().difference(local);
  if (diff.inSeconds < 60) return l10n.setBScannedJustNow;
  if (diff.inMinutes < 60) return l10n.setBScannedMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.setBScannedHoursAgo(diff.inHours);
  if (diff.inDays < 7) return l10n.setBScannedDaysAgo(diff.inDays);
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return l10n.setBScannedOnDate('$y-$m-$d');
}

class LocalLibrarySettingsSection extends ConsumerStatefulWidget {
  const LocalLibrarySettingsSection({super.key});

  @override
  ConsumerState<LocalLibrarySettingsSection> createState() =>
      _LocalLibrarySettingsSectionState();
}

class _LocalLibrarySettingsSectionState
    extends ConsumerState<LocalLibrarySettingsSection> {
  bool _isDragging = false;
  bool _busyAction = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(localLibraryIndexProvider.notifier).reload());
    });
  }

  bool get _isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows);

  bool get _isIOS => !kIsWeb && Platform.isIOS;

  Future<void> _pickAndAddFolder() async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final picked = await DownloadFolderService.pickFolder();
      if (picked == null || !mounted) return;
      final scanner = ref.read(localLibraryScannerProvider);
      final folder = await scanner.addFolder(picked.uri, name: picked.label);
      unawaited(scanner.scanAll());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.setBAddedFolderScanning(folder.name)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.setBCouldNotAddFolder('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _addIosDocumentsFolder() async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final dir = await getApplicationDocumentsDirectory();
      if (!mounted) return;
      final scanner = ref.read(localLibraryScannerProvider);
      await scanner.addFolder(dir.path, name: 'Kikite Documents');
      unawaited(scanner.scanAll());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.setBAddedIosDocumentsScanning),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.setBCouldNotAddIosDocuments('$e')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _handleDroppedItems(List<XFile> files) async {
    if (files.isEmpty || !mounted) return;
    final dirPaths = <String>[];
    for (final file in files) {
      final path = file.path.trim();
      if (path.isEmpty) continue;
      try {
        final type = await FileSystemEntity.type(path);
        if (type == FileSystemEntityType.directory) {
          dirPaths.add(path);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    if (dirPaths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.setBDropFoldersHint),
        ),
      );
      return;
    }
    final scanner = ref.read(localLibraryScannerProvider);
    for (final dirPath in dirPaths) {
      await scanner.addFolder(dirPath);
    }
    unawaited(scanner.scanAll());
    if (mounted) {
      final count = dirPaths.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.setBAddedFoldersCountScanning(count),
          ),
        ),
      );
    }
  }

  Future<void> _importM3uPlaylist() async {
    final client = ref.read(subsonicClientProvider);
    if (client is! LocalLibraryClient || _busyAction) return;
    final m3uLabel = context.l10n.setBM3uPlaylistsFileType;
    setState(() => _busyAction = true);
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(label: m3uLabel, extensions: const ['m3u', 'm3u8']),
        ],
      );
      if (file == null || file.path.trim().isEmpty || !mounted) return;
      final playlist = await client.importM3uFile(file.path);
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: playlist.id);
      final l10n = context.l10n;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.setBImportedM3uPlaylist(
              playlist.name,
              l10n.trackCountLabel(playlist.songCount),
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.setBFailedImportM3u('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _confirmRemoveFolder(LocalFolder folder) async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: c.elevated,
        title: Text(dialogCtx.l10n.setBRemoveLocalFolderTitle),
        content: Text(
          dialogCtx.l10n.setBRemoveLocalFolderBody(folder.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(dialogCtx.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.err,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(dialogCtx.l10n.commonRemove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(localLibraryScannerProvider).removeFolder(folder.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.setBRemovedFolderFromLocal(folder.name)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final index = ref.watch(localLibraryIndexProvider);
    final scanProgress = ref.watch(localLibraryScanProgressProvider);
    final activeServer = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    final isLocalActive = activeServer?.isLocal == true;
    final canImportM3u = isLocalActive && client is LocalLibraryClient;
    final scanner = ref.read(localLibraryScannerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 12),
          child: Container(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            decoration: BoxDecoration(
              color: c.elevated,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(
                color: isLocalActive ? c.accentLine : c.line,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isLocalActive ? c.accentDim : c.card,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      ),
                      child: Icon(
                        LucideIcons.folderOpen,
                        size: 19,
                        color: isLocalActive ? c.accent : c.dim,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.settingsCategoryLocalLibrary,
                                  style: TextStyle(
                                    color: c.text,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (isLocalActive) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.accentDim,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    l10n.setBActiveBadge,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            index.folderCount > index.enabledFolderCount
                                ? l10n.setBLocalFoldersEnabledTotalSummary(
                                    l10n.trackCountLabel(index.trackCount),
                                    l10n.folderCountLabel(
                                      index.enabledFolderCount,
                                    ),
                                    index.folderCount,
                                  )
                                : l10n.setBLocalFoldersEnabledSummary(
                                    l10n.trackCountLabel(index.trackCount),
                                    l10n.folderCountLabel(
                                      index.enabledFolderCount,
                                    ),
                                  ),
                            style: TextStyle(color: c.dim, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    if (!isLocalActive)
                      FilledButton.icon(
                        key: const Key('local-library-switch-mode-button'),
                        onPressed: () async {
                          await ref
                              .read(serversProvider.notifier)
                              .enableLocalLibraryMode();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.l10n.setBSwitchedToLocalMusic,
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(LucideIcons.folderOpen, size: 15),
                        label: Text(l10n.setBSwitchToLocalMusic),
                      ),
                  ],
                ),
                if (scanProgress.scanning) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: scanProgress.totalFiles > 0
                          ? scanProgress.fraction
                          : null,
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          scanProgress.currentFolder.isNotEmpty
                              ? l10n.setBScanningFolderNamed(
                                  scanProgress.currentFolder,
                                )
                              : l10n.setBDiscoveringAudioFiles,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                      ),
                      if (scanProgress.totalFiles > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${scanProgress.processedFiles} / ${scanProgress.totalFiles}',
                          style: TextStyle(
                            color: c.text,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (scanProgress.error != null &&
                    scanProgress.error!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    scanProgress.error!,
                    style: TextStyle(color: c.err, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('local-library-add-folder-button'),
                      onPressed: _busyAction
                          ? null
                          : () => unawaited(_pickAndAddFolder()),
                      icon: const Icon(LucideIcons.folderPlus, size: 15),
                      label: Text(l10n.onboardingAddFolder),
                    ),
                    OutlinedButton.icon(
                      key: const Key('local-library-rescan-button'),
                      onPressed:
                          scanProgress.scanning ||
                              index.enabledFolderCount == 0
                          ? null
                          : () => unawaited(scanner.scanAll()),
                      icon: const Icon(LucideIcons.refreshCw, size: 15),
                      label: Text(
                        scanProgress.scanning
                            ? l10n.setBScanning
                            : l10n.setBRescan,
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('local-library-full-rescan-button'),
                      onPressed:
                          scanProgress.scanning ||
                              index.enabledFolderCount == 0
                          ? null
                          : () =>
                                unawaited(scanner.scanAll(forceRescan: true)),
                      icon: const Icon(LucideIcons.rotateCw, size: 15),
                      label: Text(l10n.setBFullRescan),
                    ),
                    if (canImportM3u)
                      OutlinedButton.icon(
                        key: const Key('local-library-import-m3u-button'),
                        onPressed: _busyAction
                            ? null
                            : () => unawaited(_importM3uPlaylist()),
                        icon: const Icon(LucideIcons.upload, size: 15),
                        label: Text(l10n.settingsImportM3u),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_isDesktop)
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
            child: DropTarget(
              onDragEntered: (_) {
                if (mounted && !_isDragging) {
                  setState(() => _isDragging = true);
                }
              },
              onDragExited: (_) {
                if (mounted && _isDragging) {
                  setState(() => _isDragging = false);
                }
              },
              onDragDone: (details) {
                if (mounted && _isDragging) {
                  setState(() => _isDragging = false);
                }
                unawaited(_handleDroppedItems(details.files));
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.spaceMd,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: _isDragging
                      ? c.accentDim
                      : c.elevated.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(
                    color: _isDragging ? c.accent : c.line,
                    width: _isDragging ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.folderPlus,
                      size: 18,
                      color: _isDragging ? c.accent : c.dim,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _isDragging
                            ? l10n.setBDropMusicFoldersActive
                            : l10n.setBDragDropMusicFolders,
                        style: TextStyle(
                          color: _isDragging ? c.accent : c.dim,
                          fontSize: 13,
                          fontWeight: _isDragging
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_isIOS)
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
            child: Container(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.smartphone, size: 16, color: c.accent),
                      const SizedBox(width: 8),
                      Text(
                        l10n.setBIosFilesAppFolderTitle,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.setBIosFilesAppFolderBody,
                    style: TextStyle(color: c.dim, fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _busyAction
                        ? null
                        : () => unawaited(_addIosDocumentsFolder()),
                    icon: const Icon(LucideIcons.folderPlus, size: 15),
                    label: Text(l10n.setBAddIosDocumentsFolder),
                  ),
                ],
              ),
            ),
          ),
        SettingsEditorialList(
          subheading: l10n.settingsMusicFolders,
          topPadding: 8,
          children: [
            if (index.folders.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settingsNoFoldersAdded,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.setBNoLocalFoldersDescription,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              )
            else
              for (final folder in index.folders)
                _LocalFolderRow(
                  folder: folder,
                  scanning: scanProgress.scanning,
                  onToggleEnabled: (v) =>
                      unawaited(scanner.setFolderEnabled(folder.id, v)),
                  onRescan: () => unawaited(scanner.scanFolder(folder)),
                  onDelete: () => unawaited(_confirmRemoveFolder(folder)),
                ),
          ],
        ),
      ],
    );
  }
}

class _LocalFolderRow extends StatelessWidget {
  const _LocalFolderRow({
    required this.folder,
    required this.scanning,
    required this.onToggleEnabled,
    required this.onRescan,
    required this.onDelete,
  });

  final LocalFolder folder;
  final bool scanning;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onRescan;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            folder.enabled ? LucideIcons.folderOpen : LucideIcons.folder,
            size: 18,
            color: folder.enabled ? c.accent : c.faint,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  folder.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: folder.enabled ? c.text : c.dim,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  folder.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.faint, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Text(
                  '${l10n.trackCountLabel(folder.trackCount)} · ${_formatLastScanned(l10n, folder.lastScannedAt)}',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: folder.enabled, onChanged: onToggleEnabled),
          IconButton(
            tooltip: l10n.settingsRescanFolder,
            visualDensity: VisualDensity.compact,
            onPressed: scanning || !folder.enabled ? null : onRescan,
            icon: Icon(
              LucideIcons.refreshCw,
              size: 16,
              color: scanning || !folder.enabled ? c.faint : c.dim,
            ),
          ),
          IconButton(
            tooltip: l10n.settingsRemoveFolder,
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(LucideIcons.trash2, size: 16, color: c.err),
          ),
        ],
      ),
    );
  }
}
