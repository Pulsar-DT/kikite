import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/desktop/discord_rpc_service.dart';
import '../../core/desktop/update_service.dart';
import '../../core/theme/tokens.dart';
import 'settings_widgets.dart';

/// Shared dialog for editing a Discord Application / Client ID.
class DiscordClientIdDialog extends StatefulWidget {
  const DiscordClientIdDialog({
    super.key,
    required this.initialId,
    this.title = 'Discord Client ID',
  });

  final String initialId;
  final String title;

  @override
  State<DiscordClientIdDialog> createState() => _DiscordClientIdDialogState();
}

class _DiscordClientIdDialogState extends State<DiscordClientIdDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialId);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Default: ${DiscordRpcConfig.defaultClientId}',
            style: TextStyle(color: c.dim, fontSize: 12),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          TextField(
            controller: _ctrl,
            decoration: const InputDecoration(
              labelText: 'Application Client ID',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(DiscordRpcConfig.defaultClientId),
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Shows the desktop keyboard shortcuts reference dialog.
Future<void> showKeyboardShortcutsDialog(BuildContext context) async {
  final c = context.colors;
  await showDialog<void>(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('Keyboard shortcuts'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in desktopShortcutReference)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: c.line),
                        ),
                        child: Text(
                          item.keys,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.action,
                          style: TextStyle(color: c.dim, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dlgCtx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class DesktopSettingsSection extends ConsumerWidget {
  const DesktopSettingsSection({
    super.key,
    this.showHeader = false,
  });

  /// When rendered standalone (outside SettingsScreen's category header),
  /// shows an uppercase section header above the flat editorial list.
  final bool showHeader;

  Future<void> _editDiscordClientId(
    BuildContext context,
    WidgetRef ref,
    String currentId,
  ) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => DiscordClientIdDialog(initialId: currentId),
    );
    if (saved != null && context.mounted) {
      await ref.read(settingsProvider.notifier).setDiscordClientId(saved);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final updateState = ref.watch(desktopUpdateProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader) const SettingsMobileSectionHeader(title: 'Desktop'),
        SettingsEditorialList(
          children: [
            SettingsToggleRow(
              icon: LucideIcons.coffee,
              title: 'Prevent sleep while playing',
              subtitle: 'Prevents system sleep during playback',
              value: settings.wakeLockEnabled,
              onChanged: (v) => unawaited(notifier.setWakeLockEnabled(v)),
            ),
            SettingsToggleRow(
              icon: LucideIcons.radio,
              iconColor: settings.discordRpcEnabled ? c.accent : c.dim,
              title: 'Discord Rich Presence',
              subtitle:
                  'Broadcast current track to the local Discord client over IPC',
              value: settings.discordRpcEnabled,
              onChanged: (v) => unawaited(notifier.setDiscordRpcEnabled(v)),
            ),
            if (settings.discordRpcEnabled) ...[
              SettingsToggleRow(
                icon: LucideIcons.pause,
                title: 'Show when paused',
                subtitle: 'Keep presence visible while playback is paused',
                value: settings.discordShowWhenPaused,
                onChanged: (v) =>
                    unawaited(notifier.setDiscordShowWhenPaused(v)),
              ),
              SettingsToggleRow(
                icon: LucideIcons.clock,
                title: 'Show timestamps',
                subtitle: 'Display elapsed/remaining progress bar in Discord',
                value: settings.discordShowTimestamps,
                onChanged: (v) =>
                    unawaited(notifier.setDiscordShowTimestamps(v)),
              ),
              SettingsControlRow(
                title: 'Discord status display',
                subtitle: 'Choose what appears as the primary status line',
                desktopControlWidth: 240,
                control: DropdownButtonFormField<int>(
                  initialValue: settings.discordDisplayType,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('App name')),
                    DropdownMenuItem(value: 2, child: Text('Song title')),
                    DropdownMenuItem(value: 1, child: Text('Artist name')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      unawaited(notifier.setDiscordDisplayType(v));
                    }
                  },
                ),
              ),
              SettingsControlRow(
                title: 'Activity type',
                subtitle: 'Verb shown next to Kikite in your Discord profile',
                desktopControlWidth: 240,
                control: DropdownButtonFormField<int>(
                  initialValue: settings.discordActivityType,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: 2, child: Text('Listening')),
                    DropdownMenuItem(value: 0, child: Text('Playing')),
                    DropdownMenuItem(value: 3, child: Text('Watching')),
                    DropdownMenuItem(value: 5, child: Text('Competing')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      unawaited(notifier.setDiscordActivityType(v));
                    }
                  },
                ),
              ),
              SettingsControlRow(
                title: 'Cover art source',
                subtitle: switch (settings.discordImagePriority) {
                  DiscordImagePriority.server =>
                    'Uses public server art first; local/LAN servers fall back to MusicBrainz + CAA.',
                  DiscordImagePriority.musicbrainz =>
                    'Looks up MusicBrainz + Cover Art Archive first, falling back to public server art.',
                  DiscordImagePriority.none =>
                    'Disable cover art in Discord and show the default Kikite icon.',
                },
                desktopControlWidth: 240,
                control: DropdownButtonFormField<DiscordImagePriority>(
                  initialValue: settings.discordImagePriority,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    for (final p in DiscordImagePriority.values)
                      DropdownMenuItem(value: p, child: Text(p.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      unawaited(notifier.setDiscordImagePriority(v));
                    }
                  },
                ),
              ),
              SettingsActionRow(
                icon: LucideIcons.keyRound,
                title: 'Discord Client ID',
                subtitle: settings.discordClientId,
                trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
                onTap: () => unawaited(
                  _editDiscordClientId(context, ref, settings.discordClientId),
                ),
              ),
            ],
            SettingsActionRow(
              icon: LucideIcons.keyboard,
              title: 'Keyboard shortcuts',
              subtitle:
                  'Space/K play-pause, arrows seek & volume, Shift+arrows skip',
              onTap: () => unawaited(showKeyboardShortcutsDialog(context)),
            ),
            DesktopUpdaterTile(updateState: updateState),
          ],
        ),
      ],
    );
  }
}

class DesktopUpdaterTile extends ConsumerWidget {
  const DesktopUpdaterTile({super.key, required this.updateState});

  final DesktopUpdateUiState updateState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final res = updateState.checkResult;
    final release = res.release;
    final installMethod = ref.watch(installMethodProvider);

    final statusText = switch (res.status) {
      DesktopUpdateStatus.idle =>
        'Current v${res.currentVersion} · GitHub Releases',
      DesktopUpdateStatus.checking => 'Checking GitHub Releases...',
      DesktopUpdateStatus.upToDate => 'Up to date (v${res.currentVersion})',
      DesktopUpdateStatus.updateAvailable =>
        'Update available: ${release?.tagName ?? ''}',
      DesktopUpdateStatus.noReleases =>
        'Current v${res.currentVersion} · No GitHub releases published yet',
      DesktopUpdateStatus.error =>
        res.errorMessage ?? 'Failed to check for updates',
    };

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final showPrimaryUpdateAction =
                  res.status == DesktopUpdateStatus.updateAvailable &&
                  !updateState.downloading &&
                  (installMethod.supportsDownload ||
                      (release != null && release.htmlUrl.isNotEmpty));
              final actions = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (release != null &&
                      release.htmlUrl.isNotEmpty &&
                      !(showPrimaryUpdateAction &&
                          !installMethod.supportsDownload))
                    TextButton(
                      onPressed: () => unawaited(
                        DesktopUpdateService.openReleasePage(release.htmlUrl),
                      ),
                      child: const Text('Open release'),
                    ),
                  if (showPrimaryUpdateAction)
                    FilledButton.tonal(
                      onPressed: () {
                        if (installMethod.supportsDownload) {
                          unawaited(
                            ref
                                .read(desktopUpdateProvider.notifier)
                                .downloadUpdate(),
                          );
                        } else if (release != null &&
                            release.htmlUrl.isNotEmpty) {
                          unawaited(
                            DesktopUpdateService.openReleasePage(
                              release.htmlUrl,
                            ),
                          );
                        }
                      },
                      child: Text(installMethod.updateActionLabel),
                    ),
                  OutlinedButton(
                    onPressed: res.status == DesktopUpdateStatus.checking
                        ? null
                        : () => unawaited(
                            ref
                                .read(desktopUpdateProvider.notifier)
                                .checkForUpdates(),
                          ),
                    child: const Text('Check'),
                  ),
                ],
              );

              final infoRow = Row(
                children: [
                  Icon(LucideIcons.download, size: 18, color: c.dim),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'App updates',
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          statusText,
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              if (constraints.maxWidth >= 520) {
                return Row(
                  children: [
                    Expanded(child: infoRow),
                    const SizedBox(width: 16),
                    actions,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  infoRow,
                  const SizedBox(height: 10),
                  actions,
                ],
              );
            },
          ),
          if (updateState.downloading) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: updateState.downloadProgress > 0
                  ? updateState.downloadProgress
                  : null,
            ),
          ],
          if (updateState.downloadedFilePath != null) ...[
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final path = updateState.downloadedFilePath!;
                final filename = p.basename(path);
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Tooltip(
                      message: path,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.circleCheck,
                            size: 14,
                            color: c.ok,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Ready: $filename',
                            style: TextStyle(
                              color: c.text,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => unawaited(
                        DesktopUpdateService.openDownloadedFile(path),
                      ),
                      icon: const Icon(LucideIcons.externalLink, size: 14),
                      label: const Text('Open download'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => unawaited(
                        DesktopUpdateService.revealInFolder(path),
                      ),
                      icon: const Icon(LucideIcons.folderOpen, size: 14),
                      label: const Text('Show in folder'),
                    ),
                  ],
                );
              },
            ),
          ],
          if (updateState.downloadError != null) ...[
            const SizedBox(height: 8),
            Text(
              updateState.downloadError!,
              style: TextStyle(color: c.err, fontSize: 12),
            ),
          ],
          if (release != null &&
              res.status == DesktopUpdateStatus.updateAvailable &&
              release.releaseNotes.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              release.releaseNotes.trim(),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
