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

class DesktopSettingsSection extends ConsumerWidget {
  const DesktopSettingsSection({super.key});

  Future<void> _editDiscordClientId(
    BuildContext context,
    WidgetRef ref,
    String currentId,
  ) async {
    final c = context.colors;
    final ctrl = TextEditingController(text: currentId);
    final saved = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.elevated,
        title: const Text('Discord Client ID'),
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
              controller: ctrl,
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
                Navigator.of(dlgCtx).pop(DiscordRpcConfig.defaultClientId),
            child: const Text('Reset'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null) {
      await ref.read(settingsProvider.notifier).setDiscordClientId(saved);
    }
  }

  Future<void> _showShortcutsDialog(BuildContext context) async {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final updateState = ref.watch(desktopUpdateProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Material(
      color: c.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceMd,
              AppTokens.spaceMd,
              AppTokens.spaceMd,
              AppTokens.spaceXs,
            ),
            child: Text(
              'DESKTOP',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          SwitchListTile(
            secondary: const Icon(LucideIcons.coffee, size: 18),
            title: const Text('Prevent sleep while playing'),
            subtitle: Text(
              'Hold OS wake lock during active desktop playback (systemd-inhibit)',
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
            value: settings.wakeLockEnabled,
            onChanged: (v) => unawaited(notifier.setWakeLockEnabled(v)),
          ),
          SwitchListTile(
            secondary: const Icon(LucideIcons.appWindow, size: 18),
            title: const Text('Custom window titlebar (frameless)'),
            subtitle: Text(
              'Hide the OS window frame and use the top bar to drag, minimize, maximize, and close the window.',
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
            value: settings.desktopCustomTitleBar,
            onChanged: (v) =>
                unawaited(notifier.setDesktopCustomTitleBar(v)),
          ),
          SwitchListTile(
            secondary: const Icon(LucideIcons.radio, size: 18),
            title: const Text('Discord Rich Presence'),
            subtitle: Text(
              'Broadcast current track to the local Discord client over IPC',
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
            value: settings.discordRpcEnabled,
            onChanged: (v) => unawaited(notifier.setDiscordRpcEnabled(v)),
          ),
          if (settings.discordRpcEnabled) ...[
            SwitchListTile(
              secondary: Icon(LucideIcons.pause, size: 18, color: c.dim),
              title: const Text('Show when paused'),
              subtitle: Text(
                'Keep presence visible while playback is paused',
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
              value: settings.discordShowWhenPaused,
              onChanged: (v) =>
                  unawaited(notifier.setDiscordShowWhenPaused(v)),
            ),
            SwitchListTile(
              secondary: Icon(LucideIcons.clock, size: 18, color: c.dim),
              title: const Text('Show timestamps'),
              subtitle: Text(
                'Display elapsed/remaining progress bar in Discord',
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
              value: settings.discordShowTimestamps,
              onChanged: (v) =>
                  unawaited(notifier.setDiscordShowTimestamps(v)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceMd,
                vertical: AppTokens.spaceXs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: settings.discordDisplayType,
                      decoration: const InputDecoration(
                        labelText: 'Discord status display',
                        border: OutlineInputBorder(),
                        isDense: true,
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
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: settings.discordActivityType,
                      decoration: const InputDecoration(
                        labelText: 'Activity type',
                        border: OutlineInputBorder(),
                        isDense: true,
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
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                AppTokens.spaceSm,
                AppTokens.spaceMd,
                AppTokens.spaceXs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Cover art priority',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<DiscordImagePriority>(
                    showSelectedIcon: false,
                    segments: [
                      for (final p in DiscordImagePriority.values)
                        ButtonSegment(value: p, label: Text(p.label)),
                    ],
                    selected: {settings.discordImagePriority},
                    onSelectionChanged: (sel) => unawaited(
                      notifier.setDiscordImagePriority(sel.first),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    settings.discordImagePriority == DiscordImagePriority.server
                        ? 'Uses public server art first; local/LAN servers fall back to MusicBrainz + CAA.'
                        : 'Looks up MusicBrainz + Cover Art Archive first, falling back to public server art.',
                    style: TextStyle(color: c.dim, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(LucideIcons.keyRound, size: 18, color: c.dim),
              title: const Text('Discord Client ID'),
              subtitle: Text(
                settings.discordClientId,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
              trailing: const Icon(LucideIcons.pencil, size: 16),
              onTap: () => unawaited(
                _editDiscordClientId(context, ref, settings.discordClientId),
              ),
            ),
          ],
          ListTile(
            leading: const Icon(LucideIcons.keyboard, size: 18),
            title: const Text('Keyboard shortcuts'),
            subtitle: Text(
              'Space/K play-pause, arrows seek & volume, Shift+arrows skip',
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
            trailing: const Icon(LucideIcons.chevronRight, size: 16),
            onTap: () => unawaited(_showShortcutsDialog(context)),
          ),
          _DesktopUpdaterTile(updateState: updateState),
        ],
      ),
    );
  }
}

class _DesktopUpdaterTile extends ConsumerWidget {
  const _DesktopUpdaterTile({required this.updateState});

  final DesktopUpdateUiState updateState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final res = updateState.checkResult;
    final release = res.release;

    final statusText = switch (res.status) {
      DesktopUpdateStatus.idle =>
        'Current v${res.currentVersion} · GitHub Releases',
      DesktopUpdateStatus.checking => 'Checking GitHub Releases...',
      DesktopUpdateStatus.upToDate =>
        'Up to date (v${res.currentVersion})',
      DesktopUpdateStatus.updateAvailable =>
        'Update available: ${release?.tagName ?? ''}',
      DesktopUpdateStatus.noReleases =>
        'Current v${res.currentVersion} · No GitHub releases published yet',
      DesktopUpdateStatus.error =>
        res.errorMessage ?? 'Failed to check for updates',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(LucideIcons.download, size: 18),
            title: const Text('App updates'),
            subtitle: Text(
              statusText,
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
            trailing: Wrap(
              spacing: 8,
              children: [
                if (release != null && release.htmlUrl.isNotEmpty)
                  TextButton(
                    onPressed: () => unawaited(
                      DesktopUpdateService.openReleasePage(release.htmlUrl),
                    ),
                    child: const Text('Open release'),
                  ),
                if (res.status == DesktopUpdateStatus.updateAvailable &&
                    !updateState.downloading)
                  FilledButton.tonal(
                    onPressed: () => unawaited(
                      ref.read(desktopUpdateProvider.notifier).downloadUpdate(),
                    ),
                    child: const Text('Download'),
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
            ),
          ),
          if (updateState.downloading)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceMd,
                vertical: AppTokens.spaceXs,
              ),
              child: LinearProgressIndicator(
                value: updateState.downloadProgress > 0
                    ? updateState.downloadProgress
                    : null,
              ),
            ),
          if (updateState.downloadedFilePath != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                0,
                AppTokens.spaceMd,
                AppTokens.spaceSm,
              ),
              child: Builder(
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
            ),
          if (updateState.downloadError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                0,
                AppTokens.spaceMd,
                AppTokens.spaceXs,
              ),
              child: Text(
                updateState.downloadError!,
                style: TextStyle(color: c.err, fontSize: 12),
              ),
            ),
          if (release != null &&
              res.status == DesktopUpdateStatus.updateAvailable &&
              release.releaseNotes.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                0,
                AppTokens.spaceMd,
                AppTokens.spaceSm,
              ),
              child: Text(
                release.releaseNotes.trim(),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
