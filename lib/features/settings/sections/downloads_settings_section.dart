import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/downloads/download_folder_service.dart';
import '../../../core/theme/tokens.dart';
import '../../downloads/downloads_screen.dart';
import '../settings_widgets.dart';

const List<int> _kOfflineStorageLimitOptionsBytes = <int>[
  0,
  1 * 1024 * 1024 * 1024,
  2 * 1024 * 1024 * 1024,
  5 * 1024 * 1024 * 1024,
  10 * 1024 * 1024 * 1024,
  25 * 1024 * 1024 * 1024,
];

String _formatOfflineStorageLimit(int bytes) {
  if (bytes <= 0) return 'Unlimited';
  const gb = 1024 * 1024 * 1024;
  if (bytes % gb == 0) return '${bytes ~/ gb} GB';
  return formatDownloadBytes(bytes);
}

class DownloadsSettingsSection extends ConsumerWidget {
  const DownloadsSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final dl = ref.watch(downloadsProvider);
    final options = <int>[..._kOfflineStorageLimitOptionsBytes];
    if (!options.contains(settings.offlineMaxStorageBytes)) {
      options.add(settings.offlineMaxStorageBytes);
      options.sort();
    }

    return SettingsEditorialList(
      children: [
        SettingsControlRow(
          title: 'Offline storage limit',
          subtitle:
              'Least-recently-played offline tracks are evicted automatically when the cap is exceeded.',
          trailingMeta: Text(
            '${formatDownloadBytes(dl.totalCompletedBytes)} used',
            style: TextStyle(
              color: c.dim,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          desktopControlWidth: 220,
          control: DropdownButtonFormField<int>(
            key: ValueKey('offline-limit-${settings.offlineMaxStorageBytes}'),
            initialValue: settings.offlineMaxStorageBytes,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: [
              for (final bytes in options)
                DropdownMenuItem<int>(
                  value: bytes,
                  child: Text(_formatOfflineStorageLimit(bytes)),
                ),
            ],
            onChanged: (bytes) {
              if (bytes != null) {
                unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setOfflineMaxStorageBytes(bytes),
                );
              }
            },
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.wifi,
          title: 'Wi-Fi only downloads',
          subtitle: dl.waitingForWifi
              ? 'Waiting for Wi-Fi connection before resuming downloads'
              : 'Defer offline downloads when on metered mobile data',
          subtitleColor: dl.waitingForWifi ? c.warn : c.dim,
          value: settings.wifiOnlyDownloads,
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setWifiOnlyDownloads(v),
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.heart,
          title: 'Auto-download starred tracks',
          subtitle: 'Automatically save favorited tracks for offline playback',
          value: settings.autoDownloadStarred,
          onChanged: (v) {
            final settingsNotifier = ref.read(settingsProvider.notifier);
            final client = v ? ref.read(subsonicClientProvider) : null;
            final downloadManager = v
                ? ref.read(downloadManagerProvider)
                : null;
            unawaited(() async {
              await settingsNotifier.setAutoDownloadStarred(v);
              if (!v || client == null || downloadManager == null) return;
              try {
                final starred = await client.getStarred2();
                if (starred.songs.isNotEmpty) {
                  await downloadManager.syncStarredDownloads(starred.songs);
                }
              } catch (_) {}
            }());
          },
        ),
        SettingsActionRow(
          icon: LucideIcons.hardDriveDownload,
          title: 'Offline storage & downloads',
          subtitle:
              '${formatDownloadBytes(dl.totalCompletedBytes)} used · ${dl.completedTracks.length} tracks',
          onTap: () => context.go('/downloads'),
        ),
        if (DownloadFolderService.isSupported &&
            !(!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS))
          _DownloadsFolderTile(settings: settings),
      ],
    );
  }
}

class _DownloadsFolderTile extends ConsumerStatefulWidget {
  const _DownloadsFolderTile({required this.settings});

  final SettingsState settings;

  @override
  ConsumerState<_DownloadsFolderTile> createState() =>
      _DownloadsFolderTileState();
}

class _DownloadsFolderTileState extends ConsumerState<_DownloadsFolderTile> {
  bool _picking = false;

  Future<void> _pickFolder() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await DownloadFolderService.pickFolder();
      if (!mounted || picked == null) return;
      await ref
          .read(settingsProvider.notifier)
          .setDownloadsCustomRoot(uri: picked.uri, label: picked.label);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not choose folder: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  Future<void> _resetToDefault() async {
    await ref.read(settingsProvider.notifier).clearDownloadsCustomRoot();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final customUri = widget.settings.downloadsCustomRootUri;
    final hasCustom = customUri != null && customUri.isNotEmpty;
    final displayLabel = hasCustom
        ? (widget.settings.downloadsCustomRootLabel?.isNotEmpty == true
              ? widget.settings.downloadsCustomRootLabel!
              : customUri)
        : 'Default app folder';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.folder, size: 18, color: c.dim),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Downloads folder',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayLabel,
                      key: const Key('settings-downloads-folder-label'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceXs,
            children: [
              OutlinedButton.icon(
                key: const Key('settings-choose-downloads-folder-btn'),
                onPressed: _picking ? null : _pickFolder,
                icon: const Icon(LucideIcons.folderOpen, size: 15),
                label: Text(_picking ? 'Opening…' : 'Choose folder…'),
              ),
              if (hasCustom)
                TextButton(
                  key: const Key('settings-reset-downloads-folder-btn'),
                  onPressed: _picking ? null : _resetToDefault,
                  child: const Text('Reset to default'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hasCustom
                ? 'New downloads are saved here; existing downloads keep their current location.'
                : 'Choose a custom folder to store newly downloaded offline tracks.',
            style: TextStyle(color: c.faint, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
