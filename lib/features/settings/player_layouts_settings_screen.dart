import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import '../workspace/modular_workspace_screen.dart';
import '../workspace/workspace_layout.dart';
import 'settings_widgets.dart';

/// Dedicated full-page submenu for managing Player Layouts, built-in and saved
/// presets, `_`-prefixed sub-layouts, base64 sharing, and the visual editor.
class PlayerLayoutsSettingsScreen extends ConsumerWidget {
  const PlayerLayoutsSettingsScreen({super.key});

  void _exit(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/settings');
    }
  }

  void _openEditor(
    BuildContext context,
    WidgetRef ref,
    String activeLayout,
  ) {
    final modPreset = WorkspacePreset.tryFromId(activeLayout);
    if (isSavedPlayerLayoutId(activeLayout)) {
      ref
          .read(workspaceLayoutProvider.notifier)
          .applySavedPreset(activeLayout);
    } else if (modPreset != null && modPreset != WorkspacePreset.custom) {
      ref
          .read(workspaceLayoutProvider.notifier)
          .selectPresetAllBuckets(modPreset);
    }
    context.push('/player-layout');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final wsState = ref.watch(workspaceLayoutProvider);
    final savedPresets = sortSavedPlayerLayoutPresets(wsState.savedPresets);
    final activeLayout = settings.expandedPlayerLayout;
    final isModular = isModularPlayerLayout(activeLayout);
    final validIds = <String>[
      ...kAllPlayerLayoutIds,
      for (final p in savedPresets) p.id,
    ];
    final dropdownValue =
        validIds.contains(activeLayout) ? activeLayout : 'immersive';

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back to Settings',
          onPressed: () => _exit(context),
          icon: const Icon(LucideIcons.chevronLeft, size: 22),
        ),
        title: Row(
          children: [
            Icon(LucideIcons.layoutGrid, size: 18, color: c.accent),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Player Layouts',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _openEditor(context, ref, activeLayout),
              icon: const Icon(LucideIcons.layoutGrid, size: 15),
              label: const Text('Edit Layout'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceLg,
                AppTokens.spaceMd,
                AppTokens.spaceLg,
                AppTokens.spaceXl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SettingsEditorialList(
                    subheading: 'Active Player Layout',
                    children: [
                      SettingsControlRow(
                        title: 'Active layout',
                        subtitle: playerLayoutDescription(
                          activeLayout,
                          savedPresets: savedPresets,
                        ),
                        desktopControlWidth: 260,
                        control: DropdownButtonFormField<String>(
                          initialValue: dropdownValue,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: [
                            for (final id in kAllPlayerLayoutIds)
                              DropdownMenuItem<String>(
                                value: id,
                                child: Text(playerLayoutLabel(id)),
                              ),
                            for (final saved in savedPresets)
                              DropdownMenuItem<String>(
                                value: saved.id,
                                child: Text(
                                  saved.name,
                                  style: isSubLayoutName(saved.name)
                                      ? TextStyle(color: c.dim)
                                      : null,
                                ),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            if (isSavedPlayerLayoutId(value)) {
                              ref
                                  .read(workspaceLayoutProvider.notifier)
                                  .applySavedPreset(value);
                            } else {
                              final modPreset =
                                  WorkspacePreset.tryFromId(value);
                              if (modPreset != null &&
                                  modPreset != WorkspacePreset.custom) {
                                ref
                                    .read(workspaceLayoutProvider.notifier)
                                    .selectPresetAllBuckets(modPreset);
                              }
                            }
                            unawaited(
                              ref
                                  .read(settingsProvider.notifier)
                                  .setExpandedPlayerLayout(value),
                            );
                          },
                        ),
                      ),
                      SettingsControlRow(
                        title: 'Customize & presets',
                        subtitle:
                            'Arrange modular player tiles, save named presets, or share via clipboard base64.',
                        desktopControlWidth: 360,
                        control: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () =>
                                  _openEditor(context, ref, activeLayout),
                              icon: const Icon(
                                LucideIcons.layoutGrid,
                                size: 15,
                              ),
                              label: const Text('Edit Layout'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final saved =
                                    await showSavePlayerLayoutPresetDialog(
                                  context,
                                  ref,
                                );
                                if (saved != null && context.mounted) {
                                  ScaffoldMessenger.maybeOf(context)
                                      ?.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Saved preset "${saved.name}"',
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(
                                LucideIcons.bookmarkPlus,
                                size: 15,
                              ),
                              label: const Text('Save'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => unawaited(
                                showImportExportPlayerLayoutDialog(
                                  context,
                                  ref,
                                ),
                              ),
                              icon: const Icon(
                                LucideIcons.clipboardCopy,
                                size: 15,
                              ),
                              label: const Text('Export / Import'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  SettingsEditorialList(
                    subheading: 'Saved Layouts',
                    children: [
                      if (savedPresets.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 14,
                          ),
                          child: Text(
                            'No saved layouts yet. Use "Save" or the layout editor to save named presets synced across your devices. Prefix a name with "_" to mark a sub-layout.',
                            style: TextStyle(color: c.dim, fontSize: 13),
                          ),
                        ),
                      for (final saved in savedPresets)
                        Opacity(
                          opacity: isSubLayoutName(saved.name) ? 0.68 : 1.0,
                          child: SettingsControlRow(
                            title: saved.name,
                            subtitle: activeLayout == saved.id
                                ? 'Active saved layout (synced to your account)'
                                : isSubLayoutName(saved.name)
                                ? 'Sub-layout (prefix "_" keeps it grouped at the bottom)'
                                : 'Saved layout (synced to your account)',
                            desktopControlWidth: 320,
                            control: Wrap(
                              spacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.end,
                              children: [
                                if (activeLayout != saved.id)
                                  TextButton(
                                    onPressed: () {
                                      ref
                                          .read(
                                            workspaceLayoutProvider.notifier,
                                          )
                                          .applySavedPreset(saved.id);
                                      unawaited(
                                        ref
                                            .read(settingsProvider.notifier)
                                            .setExpandedPlayerLayout(saved.id),
                                      );
                                    },
                                    child: const Text('Use'),
                                  ),
                                IconButton(
                                  tooltip: 'Edit layout',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    ref
                                        .read(workspaceLayoutProvider.notifier)
                                        .applySavedPreset(saved.id);
                                    unawaited(
                                      ref
                                          .read(settingsProvider.notifier)
                                          .setExpandedPlayerLayout(saved.id),
                                    );
                                    context.push('/player-layout');
                                  },
                                  icon: const Icon(
                                    LucideIcons.pencil,
                                    size: 15,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Rename layout',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    final ctrl = TextEditingController(
                                      text: saved.name,
                                    );
                                    final newName = await showDialog<String>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        backgroundColor: ctx.colors.elevated,
                                        title: const Text('Rename Layout'),
                                        content: TextField(
                                          controller: ctrl,
                                          autofocus: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Layout name',
                                            helperText:
                                                'Prefix with "_" to mark as a sub-layout',
                                          ),
                                          onSubmitted: (v) =>
                                              Navigator.of(ctx).pop(v.trim()),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(ctx).pop(),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.of(
                                              ctx,
                                            ).pop(ctrl.text.trim()),
                                            child: const Text('Rename'),
                                          ),
                                        ],
                                      ),
                                    );
                                    ctrl.dispose();
                                    if (newName != null && newName.isNotEmpty) {
                                      ref
                                          .read(
                                            workspaceLayoutProvider.notifier,
                                          )
                                          .renameSavedPreset(saved.id, newName);
                                    }
                                  },
                                  icon: const Icon(LucideIcons.type, size: 15),
                                ),
                                IconButton(
                                  tooltip: 'Duplicate layout',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    final dup = ref
                                        .read(workspaceLayoutProvider.notifier)
                                        .duplicateSavedPreset(saved.id);
                                    if (dup != null && context.mounted) {
                                      ScaffoldMessenger.maybeOf(context)
                                          ?.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Duplicated as "${dup.name}"',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(LucideIcons.files, size: 15),
                                ),
                                IconButton(
                                  tooltip: 'Copy Base64',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    final code = ref
                                        .read(workspaceLayoutProvider.notifier)
                                        .exportPresetBase64(
                                          savedPresetId: saved.id,
                                        );
                                    unawaited(
                                      Clipboard.setData(
                                        ClipboardData(text: code),
                                      ),
                                    );
                                    ScaffoldMessenger.maybeOf(context)
                                        ?.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Copied "${saved.name}" base64 to clipboard',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(LucideIcons.copy, size: 15),
                                ),
                                IconButton(
                                  tooltip: 'Delete layout',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    ref
                                        .read(workspaceLayoutProvider.notifier)
                                        .deleteSavedPreset(saved.id);
                                    if (activeLayout == saved.id) {
                                      unawaited(
                                        ref
                                            .read(settingsProvider.notifier)
                                            .setExpandedPlayerLayout(
                                              'immersive',
                                            ),
                                      );
                                    }
                                  },
                                  icon: Icon(
                                    LucideIcons.trash2,
                                    size: 15,
                                    color: c.err,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  SettingsEditorialList(
                    subheading: 'Player Display Options',
                    children: [
                      if (!isModular) ...[
                        SettingsControlRow(
                          title: 'Default side panel tab',
                          subtitle:
                              'Initial tab shown when opening the expanded player side panel',
                          desktopControlWidth: 240,
                          control: SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: 'lyrics',
                                label: Text('Lyrics'),
                              ),
                              ButtonSegment(
                                value: 'queue',
                                label: Text('Queue'),
                              ),
                            ],
                            selected: {
                              settings.expandedDefaultPanelTab == 'queue'
                                  ? 'queue'
                                  : 'lyrics',
                            },
                            onSelectionChanged: (sel) => unawaited(
                              ref
                                  .read(settingsProvider.notifier)
                                  .setExpandedDefaultPanelTab(sel.first),
                            ),
                          ),
                        ),
                        SettingsToggleRow(
                          icon: LucideIcons.audioLines,
                          title: 'Show inline audio specs',
                          subtitle:
                              'Display codec, sample rate, bit depth, and bitrate pills on the player',
                          value: settings.expandedShowAudioSpecs,
                          onChanged: (v) => unawaited(
                            ref
                                .read(settingsProvider.notifier)
                                .setExpandedShowAudioSpecs(v),
                          ),
                        ),
                        SettingsToggleRow(
                          icon: LucideIcons.slidersHorizontal,
                          title: 'Show persistent bottom bar',
                          subtitle:
                              'Keep the docked transport and scrubber bar visible at the bottom',
                          value: settings.expandedShowBottomBar,
                          onChanged: (v) => unawaited(
                            ref
                                .read(settingsProvider.notifier)
                                .setExpandedShowBottomBar(v),
                          ),
                        ),
                        SettingsToggleRow(
                          icon: LucideIcons.panelRightOpen,
                          title: 'Show side panel (Queue / Lyrics)',
                          subtitle:
                              'Open the side panel alongside artwork on wide screens',
                          value: settings.expandedShowSidePanel,
                          onChanged: (v) => unawaited(
                            ref
                                .read(settingsProvider.notifier)
                                .setExpandedShowSidePanel(v),
                          ),
                        ),
                      ],
                      SettingsToggleRow(
                        icon: LucideIcons.sparkles,
                        title: 'Show ambient visualizer',
                        subtitle:
                            'Render subtle audio-reactive ambience behind the expanded player',
                        value: settings.expandedShowVisualizer,
                        onChanged: (v) => unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setExpandedShowVisualizer(v),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
