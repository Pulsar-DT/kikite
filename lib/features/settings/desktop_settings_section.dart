import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/desktop/discord_rpc_service.dart';
import '../../core/desktop/update_service.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import 'settings_widgets.dart';

/// Shared dialog for editing a Discord Application / Client ID.
class DiscordClientIdDialog extends StatefulWidget {
  const DiscordClientIdDialog({
    super.key,
    required this.initialId,
    this.title,
  });

  final String initialId;
  final String? title;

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
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(widget.title ?? l10n.settingsDiscordClientId),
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
          child: Text(l10n.commonReset),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

/// Shows the interactive desktop keyboard shortcuts viewer & keybinding editor.
Future<void> showKeyboardShortcutsDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (dlgCtx) => const _KeyboardShortcutsEditorDialog(),
  );
}

class _KeyboardShortcutsEditorDialog extends ConsumerStatefulWidget {
  const _KeyboardShortcutsEditorDialog();

  @override
  ConsumerState<_KeyboardShortcutsEditorDialog> createState() =>
      _KeyboardShortcutsEditorDialogState();
}

class _KeyboardShortcutsEditorDialogState
    extends ConsumerState<_KeyboardShortcutsEditorDialog> {
  final FocusNode _captureFocusNode = FocusNode();
  ShortcutAction? _recordingAction;
  String? _statusMessage;

  @override
  void dispose() {
    _captureFocusNode.dispose();
    super.dispose();
  }

  void _startRecording(ShortcutAction action) {
    setState(() {
      _recordingAction = action;
      _statusMessage = 'Press any key combo for "${action.label}" (Esc to cancel)…';
    });
    _captureFocusNode.requestFocus();
  }

  void _cancelRecording() {
    if (_recordingAction == null) return;
    setState(() {
      _recordingAction = null;
      _statusMessage = null;
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final target = _recordingAction;
    if (target == null) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.handled;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _cancelRecording();
      return KeyEventResult.handled;
    }
    if (ShortcutKeyCombo.isModifierKey(key)) {
      return KeyEventResult.handled;
    }

    final hw = HardwareKeyboard.instance;
    final combo = ShortcutKeyCombo.fromLogicalKey(
      key,
      ctrlOrMeta: hw.isControlPressed || hw.isMetaPressed,
      shift: hw.isShiftPressed,
      alt: hw.isAltPressed,
    );
    if (combo == null) {
      setState(() {
        _statusMessage = 'Unsupported key — try a letter, number, arrow, or Space.';
      });
      return KeyEventResult.handled;
    }

    final currentBindings = ref.read(settingsProvider).shortcutBindings;
    ShortcutAction? conflict;
    for (final a in ShortcutAction.values) {
      if (a != target && currentBindings.comboFor(a) == combo) {
        conflict = a;
        break;
      }
    }

    unawaited(
      ref.read(settingsProvider.notifier).setShortcutBinding(target, combo),
    );
    setState(() {
      _recordingAction = null;
      _statusMessage = conflict != null
          ? 'Bound "${target.label}" to ${combo.displayLabel} (also used by "${conflict.label}").'
          : 'Bound "${target.label}" to ${combo.displayLabel}.';
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final bindings = ref.watch(
      settingsProvider.select((s) => s.shortcutBindings),
    );
    final notifier = ref.read(settingsProvider.notifier);

    return Focus(
      focusNode: _captureFocusNode,
      onKeyEvent: _handleKeyEvent,
      child: AlertDialog(
        backgroundColor: c.elevated,
        title: Row(
          children: [
            Icon(LucideIcons.keyboard, size: 18, color: c.accent),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.settingsKeyboardShortcuts)),
            if (bindings.hasCustomizations)
              TextButton.icon(
                key: const Key('shortcuts-reset-all-btn'),
                onPressed: () {
                  _cancelRecording();
                  unawaited(notifier.resetShortcutBindings());
                  setState(() {
                    _statusMessage = 'Restored all shortcuts to defaults.';
                  });
                },
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: const Text('Reset all'),
              ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _statusMessage ??
                    'Click any shortcut badge to remap it. Press Esc while recording to cancel.',
                style: TextStyle(
                  color: _recordingAction != null ? c.accent : c.dim,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final action in ShortcutAction.values) ...[
                        _ShortcutEditorRow(
                          action: action,
                          combo: bindings.comboFor(action),
                          isCustomized: bindings.isCustomized(action),
                          isRecording: _recordingAction == action,
                          onRecord: () => _startRecording(action),
                          onReset: () {
                            _cancelRecording();
                            unawaited(notifier.resetShortcutBinding(action));
                            setState(() {
                              _statusMessage =
                                  'Reset "${action.label}" to default.';
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (_recordingAction != null)
            TextButton(
              onPressed: _cancelRecording,
              child: const Text('Cancel capture'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ],
      ),
    );
  }
}

class _ShortcutEditorRow extends StatelessWidget {
  const _ShortcutEditorRow({
    required this.action,
    required this.combo,
    required this.isCustomized,
    required this.isRecording,
    required this.onRecord,
    required this.onReset,
  });

  final ShortcutAction action;
  final ShortcutKeyCombo combo;
  final bool isCustomized;
  final bool isRecording;
  final VoidCallback onRecord;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              action.label,
              style: TextStyle(color: c.text, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            key: Key('shortcut-bind-${action.id}'),
            borderRadius: BorderRadius.circular(6),
            onTap: onRecord,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isRecording
                    ? c.accent.withValues(alpha: 0.18)
                    : (isCustomized
                          ? c.accent.withValues(alpha: 0.1)
                          : c.bg),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isRecording
                      ? c.accent
                      : (isCustomized
                            ? c.accent.withValues(alpha: 0.5)
                            : c.line),
                ),
              ),
              child: Text(
                isRecording
                    ? 'Press key…'
                    : (action == ShortcutAction.playPause && !isCustomized
                          ? 'Space / K'
                          : combo.displayLabel),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isRecording || isCustomized ? c.accent : c.text,
                ),
              ),
            ),
          ),
          if (isCustomized)
            IconButton(
              key: Key('shortcut-reset-${action.id}'),
              tooltip: context.l10n.settingsResetToDefault,
              icon: Icon(LucideIcons.rotateCcw, size: 14, color: c.dim),
              visualDensity: VisualDensity.compact,
              onPressed: onReset,
            )
          else
            const SizedBox(width: 36),
        ],
      ),
    );
  }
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
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final updateState = ref.watch(desktopUpdateProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          SettingsMobileSectionHeader(title: l10n.settingsDesktopHeading),
        SettingsEditorialList(
          children: [
            SettingsToggleRow(
              icon: LucideIcons.coffee,
              title: l10n.settingsPreventSleep,
              subtitle: l10n.settingsPreventSleepSubtitle,
              value: settings.wakeLockEnabled,
              onChanged: (v) => unawaited(notifier.setWakeLockEnabled(v)),
            ),
            SettingsToggleRow(
              icon: LucideIcons.radio,
              iconColor: settings.discordRpcEnabled ? c.accent : c.dim,
              title: l10n.settingsCategoryDiscord,
              subtitle: l10n.settingsDiscordRpcSubtitle,
              value: settings.discordRpcEnabled,
              onChanged: (v) => unawaited(notifier.setDiscordRpcEnabled(v)),
            ),
            if (settings.discordRpcEnabled) ...[
              SettingsToggleRow(
                icon: LucideIcons.pause,
                title: l10n.settingsShowWhenPaused,
                subtitle: l10n.settingsShowWhenPausedSubtitle,
                value: settings.discordShowWhenPaused,
                onChanged: (v) =>
                    unawaited(notifier.setDiscordShowWhenPaused(v)),
              ),
              SettingsToggleRow(
                icon: LucideIcons.clock,
                title: l10n.settingsShowTimestamps,
                subtitle: l10n.settingsShowTimestampsSubtitle,
                value: settings.discordShowTimestamps,
                onChanged: (v) =>
                    unawaited(notifier.setDiscordShowTimestamps(v)),
              ),
              SettingsControlRow(
                title: l10n.settingsDiscordStatusDisplay,
                subtitle: l10n.settingsDiscordStatusDisplaySubtitle,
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
                title: l10n.settingsActivityType,
                subtitle: l10n.settingsActivityTypeSubtitle,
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
                title: l10n.settingsCoverArtSource,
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
                title: l10n.settingsDiscordClientId,
                subtitle: settings.discordClientId,
                trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
                onTap: () => unawaited(
                  _editDiscordClientId(context, ref, settings.discordClientId),
                ),
              ),
            ],
            SettingsActionRow(
              icon: LucideIcons.keyboard,
              title: l10n.settingsKeyboardShortcuts,
              subtitle: settings.shortcutBindings.hasCustomizations
                  ? '${settings.shortcutBindings.overrides.length} customized · View & remap global shortcuts'
                  : 'View & remap shortcuts (Space, H, Y, I, Ctrl/Cmd+F, …)',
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
