import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/audio/playback_quality.dart';
import '../../../core/downloads/download_folder_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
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

const List<int> _kCoverCacheLimitOptionsBytes = <int>[
  150 * 1024 * 1024,
  300 * 1024 * 1024,
  500 * 1024 * 1024,
  1 * 1024 * 1024 * 1024,
  2 * 1024 * 1024 * 1024,
];

const List<int> _kAudioCacheLimitOptionsBytes = <int>[
  250 * 1024 * 1024,
  500 * 1024 * 1024,
  1 * 1024 * 1024 * 1024,
  2 * 1024 * 1024 * 1024,
  4 * 1024 * 1024 * 1024,
];

String _formatCacheLimit(int bytes) {
  const gb = 1024 * 1024 * 1024;
  const mb = 1024 * 1024;
  if (bytes >= gb && bytes % gb == 0) return '${bytes ~/ gb} GB';
  if (bytes >= mb && bytes % mb == 0) return '${bytes ~/ mb} MB';
  return formatDownloadBytes(bytes);
}

String _formatOfflineStorageLimit(AppLocalizations l10n, int bytes) {
  if (bytes <= 0) return l10n.setBUnlimited;
  const gb = 1024 * 1024 * 1024;
  if (bytes % gb == 0) return '${bytes ~/ gb} GB';
  return formatDownloadBytes(bytes);
}

class DownloadsSettingsSection extends ConsumerWidget {
  const DownloadsSettingsSection({super.key});

  Widget _buildDownloadFormatDropdown({
    required AppLocalizations l10n,
    required DownloadFormatPreset preset,
    required TranscodeProfileSelection? serverProfile,
    required List<OnzokuTranscodeProfileItem> onzokuProfiles,
    required ValueChanged<DownloadFormatPreset> onPresetSelected,
    required ValueChanged<TranscodeProfileSelection> onProfileSelected,
  }) {
    final items = <DropdownMenuItem<String>>[];
    final seenValues = <String>{};
    final profileById = <String, OnzokuTranscodeProfileItem>{};

    void addPreset(DownloadFormatPreset p) {
      final val = 'preset:${p.id}';
      if (!seenValues.add(val)) return;
      items.add(
        DropdownMenuItem(value: val, child: Text(p.localizedLabel(l10n))),
      );
    }

    addPreset(DownloadFormatPreset.sameAsStreaming);
    addPreset(DownloadFormatPreset.original);

    for (final p in onzokuProfiles) {
      final val = 'profile:${p.id}';
      if (!seenValues.add(val)) continue;
      profileById[p.id] = p;
      final label = p.bitRate > 0
          ? l10n.setBFormatBitrateServer(p.format.toUpperCase(), p.bitRate)
          : l10n.setBFormatLosslessServer(p.format.toUpperCase());
      items.add(DropdownMenuItem(value: val, child: Text(label)));
    }

    for (final p in DownloadFormatPreset.values) {
      addPreset(p);
    }

    final currentValue = serverProfile != null
        ? 'profile:${serverProfile.id}'
        : 'preset:${preset.id}';
    if (!seenValues.contains(currentValue)) {
      items.add(
        DropdownMenuItem(
          value: currentValue,
          child: Text(
            serverProfile?.localizedLabel(l10n) ?? preset.localizedLabel(l10n),
          ),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      key: ValueKey('download_format_$currentValue'),
      initialValue: currentValue,
      isExpanded: true,
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: items,
      onChanged: (value) {
        if (value == null) return;
        if (value.startsWith('preset:')) {
          final presetId = value.substring('preset:'.length);
          onPresetSelected(DownloadFormatPreset.fromId(presetId));
        } else if (value.startsWith('profile:')) {
          final profileId = value.substring('profile:'.length);
          final matched = profileById[profileId];
          if (matched != null) {
            onProfileSelected(
              TranscodeProfileSelection(
                id: matched.id,
                format: matched.format,
                bitRate: matched.bitRate,
              ),
            );
          } else if (serverProfile != null && serverProfile.id == profileId) {
            onProfileSelected(serverProfile);
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final dl = ref.watch(downloadsProvider);
    final onzokuProfiles =
        ref.watch(onzokuTranscodeProfilesProvider).asData?.value ?? const [];
    final options = <int>[..._kOfflineStorageLimitOptionsBytes];
    if (!options.contains(settings.offlineMaxStorageBytes)) {
      options.add(settings.offlineMaxStorageBytes);
      options.sort();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          children: [
            SettingsControlRow(
              title: l10n.settingsDownloadFormat,
              subtitle: l10n.setBDownloadFormatAppliesNew(
                settings.downloadServerTranscodeProfile
                        ?.localizedSubtitle(l10n) ??
                    settings.downloadFormat.localizedSubtitle(l10n),
              ),
              desktopControlWidth: 280,
              control: _buildDownloadFormatDropdown(
                l10n: l10n,
                preset: settings.downloadFormat,
                serverProfile: settings.downloadServerTranscodeProfile,
                onzokuProfiles: onzokuProfiles,
                onPresetSelected: (preset) => unawaited(
                  ref.read(settingsProvider.notifier).setDownloadFormat(preset),
                ),
                onProfileSelected: (profile) => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setDownloadServerTranscodeProfile(profile),
                ),
              ),
            ),
            SettingsControlRow(
              title: l10n.settingsOfflineStorageLimit,
              subtitle: l10n.settingsOfflineStorageLimitSubtitle,
              trailingMeta: Text(
                l10n.setBStorageUsed(
                  formatDownloadBytes(dl.totalCompletedBytes),
                ),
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
                      child: Text(_formatOfflineStorageLimit(l10n, bytes)),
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
              key: const Key('settings-offline-mode-toggle'),
              icon: LucideIcons.cloudOff,
              title: l10n.downloadsOfflineMode,
              subtitle: settings.offlineMode
                  ? l10n.setBOfflineModeActiveSubtitle
                  : l10n.setBOfflineModeInactiveSubtitle,
              subtitleColor: settings.offlineMode ? c.warn : c.dim,
              value: settings.offlineMode,
              onChanged: (v) => unawaited(
                ref.read(settingsProvider.notifier).setOfflineMode(v),
              ),
            ),
            SettingsToggleRow(
              icon: LucideIcons.wifi,
              title: l10n.downloadsWifiOnly,
              subtitle: dl.waitingForWifi
                  ? l10n.setBWifiOnlyWaitingSubtitle
                  : l10n.setBWifiOnlyDefaultSubtitle,
              subtitleColor: dl.waitingForWifi ? c.warn : c.dim,
              value: settings.wifiOnlyDownloads,
              onChanged: (v) => unawaited(
                ref.read(settingsProvider.notifier).setWifiOnlyDownloads(v),
              ),
            ),
            SettingsToggleRow(
              key: const Key('settings-auto-sync-downloads-toggle'),
              icon: LucideIcons.refreshCw,
              title: l10n.settingsAutoSyncCollections,
              subtitle: l10n.settingsAutoSyncCollectionsSubtitle,
              value: settings.autoSyncDownloads,
              onChanged: (v) => unawaited(
                ref.read(settingsProvider.notifier).setAutoSyncDownloads(v),
              ),
            ),
            SettingsToggleRow(
              icon: LucideIcons.heart,
              title: l10n.settingsAutoDownloadStarred,
              subtitle: l10n.settingsAutoDownloadStarredSubtitle,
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
              title: l10n.settingsOfflineStorageAndDownloads,
              subtitle: l10n.setBStorageUsedTracks(
                formatDownloadBytes(dl.totalCompletedBytes),
                dl.completedTracks.length,
              ),
              onTap: () => context.go('/downloads'),
            ),
            if (DownloadFolderService.isSupported &&
                !(!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS))
              _DownloadsFolderTile(settings: settings),
          ],
        ),
        const _CacheStorageSubsection(),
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
        SnackBar(content: Text(context.l10n.setBCouldNotChooseFolder('$e'))),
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
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final customUri = widget.settings.downloadsCustomRootUri;
    final hasCustom = customUri != null && customUri.isNotEmpty;
    final displayLabel = hasCustom
        ? (widget.settings.downloadsCustomRootLabel?.isNotEmpty == true
              ? widget.settings.downloadsCustomRootLabel!
              : customUri)
        : l10n.setBDefaultAppFolder;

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
                      l10n.settingsDownloadsFolder,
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
                label: Text(
                  _picking ? l10n.setBOpening : l10n.setBChooseFolder,
                ),
              ),
              if (hasCustom)
                TextButton(
                  key: const Key('settings-reset-downloads-folder-btn'),
                  onPressed: _picking ? null : _resetToDefault,
                  child: Text(l10n.settingsResetToDefault),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hasCustom
                ? l10n.setBDownloadsFolderCustomHint
                : l10n.setBDownloadsFolderDefaultHint,
            style: TextStyle(color: c.faint, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _CacheStorageSubsection extends ConsumerStatefulWidget {
  const _CacheStorageSubsection();

  @override
  ConsumerState<_CacheStorageSubsection> createState() =>
      _CacheStorageSubsectionState();
}

class _CacheStorageSubsectionState
    extends ConsumerState<_CacheStorageSubsection> {
  int? _coverCacheBytes;
  int? _audioCacheBytes;
  int? _audioCacheEntries;
  int? _uiCacheEntries;
  int? _uiCacheBytes;
  bool _clearingCover = false;
  bool _clearingAudio = false;
  bool _clearingMeta = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshStats());
  }

  Future<void> _refreshStats() async {
    if (!mounted) return;
    final coverCache = ref.read(coverDiskCacheProvider);
    final audioCache = ref.read(audioStreamCacheProvider);
    final db = ref.read(appDatabaseProvider);
    try {
      final results = await (
        coverCache.currentSizeBytes().catchError((_) => 0),
        audioCache.currentSizeBytes().catchError((_) => 0),
        audioCache.entryCount().catchError((_) => 0),
        db.countUiCacheEntries().catchError((_) => 0),
        db.estimateUiCacheBytes().catchError((_) => 0),
      ).wait;
      if (!mounted) return;
      setState(() {
        _coverCacheBytes = results.$1;
        _audioCacheBytes = results.$2;
        _audioCacheEntries = results.$3;
        _uiCacheEntries = results.$4;
        _uiCacheBytes = results.$5;
      });
    } catch (_) {
      // Ignore stats fetch errors during teardown.
    }
  }

  Future<void> _clearCoverCache() async {
    if (_clearingCover) return;
    setState(() => _clearingCover = true);
    try {
      await ref.read(coverDiskCacheProvider).clear();
      await _refreshStats();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setBCoverArtCacheCleared)),
      );
    } finally {
      if (mounted) setState(() => _clearingCover = false);
    }
  }

  Future<void> _clearAudioCache() async {
    if (_clearingAudio) return;
    setState(() => _clearingAudio = true);
    try {
      await ref.read(audioStreamCacheProvider).clear();
      await _refreshStats();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setBAudioStreamCacheCleared)),
      );
    } finally {
      if (mounted) setState(() => _clearingAudio = false);
    }
  }

  Future<void> _clearMetadataCache() async {
    if (_clearingMeta) return;
    setState(() => _clearingMeta = true);
    try {
      await ref.read(appDatabaseProvider).clearAllUiCache();
      if (!mounted) return;
      ref.read(serverCacheProvider).clear();
      await _refreshStats();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setBMetadataLyricsCacheCleared)),
      );
    } finally {
      if (mounted) setState(() => _clearingMeta = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final settings = ref.watch(settingsProvider);
    final coverOptions = <int>[..._kCoverCacheLimitOptionsBytes];
    if (!coverOptions.contains(settings.coverCacheMaxBytes)) {
      coverOptions.add(settings.coverCacheMaxBytes);
      coverOptions.sort();
    }
    final audioOptions = <int>[..._kAudioCacheLimitOptionsBytes];
    if (!audioOptions.contains(settings.audioCacheMaxBytes)) {
      audioOptions.add(settings.audioCacheMaxBytes);
      audioOptions.sort();
    }

    final coverSizeLabel = _coverCacheBytes == null
        ? l10n.setBCalculating
        : l10n.setBStorageUsed(formatDownloadBytes(_coverCacheBytes!));
    final audioStatsLabel =
        (_audioCacheBytes == null || _audioCacheEntries == null)
        ? l10n.setBCalculating
        : l10n.setBAudioCacheStats(
            formatDownloadBytes(_audioCacheBytes!),
            l10n.trackCountLabel(_audioCacheEntries!),
          );
    final metaStatsLabel = (_uiCacheEntries == null || _uiCacheBytes == null)
        ? l10n.setBCalculating
        : l10n.setBMetadataCacheStats(
            _uiCacheEntries!,
            formatDownloadBytes(_uiCacheBytes!),
          );

    return SettingsEditorialList(
      subheading: l10n.settingsCacheAndStorage,
      children: [
        SettingsControlRow(
          title: l10n.settingsAudioStreamCache,
          subtitle: l10n.settingsAudioStreamCacheSubtitle,
          trailingMeta: Text(
            audioStatsLabel,
            key: const Key('settings-audio-cache-size'),
            style: TextStyle(
              color: c.dim,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          desktopControlWidth: 220,
          control: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey('audio-cache-cap-${settings.audioCacheMaxBytes}'),
                  initialValue: settings.audioCacheMaxBytes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    for (final bytes in audioOptions)
                      DropdownMenuItem<int>(
                        value: bytes,
                        child: Text(_formatCacheLimit(bytes)),
                      ),
                  ],
                  onChanged: (bytes) {
                    if (bytes != null) {
                      unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setAudioCacheMaxBytes(bytes)
                            .then((_) {
                              if (mounted) unawaited(_refreshStats());
                            }),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              OutlinedButton(
                key: const Key('settings-clear-audio-cache-btn'),
                onPressed: _clearingAudio ? null : _clearAudioCache,
                child: Text(
                  _clearingAudio ? l10n.setBClearing : l10n.commonClear,
                ),
              ),
            ],
          ),
        ),
        SettingsControlRow(
          title: l10n.settingsCoverArtCache,
          subtitle: l10n.settingsCoverArtCacheSubtitle,
          trailingMeta: Text(
            coverSizeLabel,
            key: const Key('settings-cover-cache-size'),
            style: TextStyle(
              color: c.dim,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          desktopControlWidth: 220,
          control: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey('cover-cache-cap-${settings.coverCacheMaxBytes}'),
                  initialValue: settings.coverCacheMaxBytes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    for (final bytes in coverOptions)
                      DropdownMenuItem<int>(
                        value: bytes,
                        child: Text(_formatCacheLimit(bytes)),
                      ),
                  ],
                  onChanged: (bytes) {
                    if (bytes != null) {
                      unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setCoverCacheMaxBytes(bytes)
                            .then((_) {
                              if (mounted) unawaited(_refreshStats());
                            }),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              OutlinedButton(
                key: const Key('settings-clear-cover-cache-btn'),
                onPressed: _clearingCover ? null : _clearCoverCache,
                child: Text(
                  _clearingCover ? l10n.setBClearing : l10n.commonClear,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
          child: Row(
            children: [
              Icon(LucideIcons.database, size: 18, color: c.dim),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settingsMetadataLyricsCache,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaStatsLabel,
                      key: const Key('settings-metadata-cache-stats'),
                      style: TextStyle(
                        color: c.dim,
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              OutlinedButton(
                key: const Key('settings-clear-metadata-cache-btn'),
                onPressed: _clearingMeta ? null : _clearMetadataCache,
                child: Text(
                  _clearingMeta ? l10n.setBClearing : l10n.commonClear,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
