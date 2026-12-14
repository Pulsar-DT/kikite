import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import '../workspace/layout_wireframe_preview.dart';
import '../workspace/modular_workspace_screen.dart';
import '../workspace/workspace_layout.dart';
import 'settings_widgets.dart';

enum _LayoutCardAction { rename, duplicate, exportShare, delete }

/// Dedicated full-page submenu for managing Player Layouts, `_`-prefixed
/// sub-layouts, base64 sharing, and launching the visual layout editor.
class PlayerLayoutsSettingsScreen extends ConsumerWidget {
  const PlayerLayoutsSettingsScreen({super.key});

  void _exit(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/settings');
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  void _openEditorForPreset(BuildContext context, String presetId) {
    final route = '/player-layout?id=${Uri.encodeComponent(presetId)}';
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(route));
    }
  }

  void _activatePreset(WidgetRef ref, SavedPlayerLayoutPreset preset) {
    ref.read(workspaceLayoutProvider.notifier).applySavedPreset(preset.id);
    unawaited(
      ref.read(settingsProvider.notifier).setExpandedPlayerLayout(preset.id),
    );
  }

  bool _isPresetActive(
    SavedPlayerLayoutPreset preset,
    String activeLayoutId,
  ) =>
      preset.id == activeLayoutId ||
      preset.id == 'saved:preset_$activeLayoutId';

  Future<void> _showNewLayoutDialog(
    BuildContext context,
    WidgetRef ref, {
    bool initialIsSubLayout = false,
  }) async {
    final result = await showDialog<_NewLayoutResult>(
      context: context,
      builder: (_) => _NewLayoutDialog(initialIsSubLayout: initialIsSubLayout),
    );
    if (result == null || !context.mounted) return;

    final wsState = ref.read(workspaceLayoutProvider);
    final created = ref
        .read(workspaceLayoutProvider.notifier)
        .createLayoutPreset(
          name: result.name,
          isSubLayout: result.isSubLayout,
          buckets: result.copyCurrent ? wsState.layoutsByBucket : null,
        );
    _openEditorForPreset(context, created.id);
  }

  void _restoreDefaults(BuildContext context, WidgetRef ref) {
    final restored = ref
        .read(workspaceLayoutProvider.notifier)
        .restoreDefaultPresets();
    final message = restored > 0
        ? 'Restored $restored default layout${restored == 1 ? '' : 's'}'
        : 'All default layouts are already present';
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleCardAction(
    BuildContext context,
    WidgetRef ref,
    SavedPlayerLayoutPreset preset,
    _LayoutCardAction action, {
    required bool isActive,
  }) async {
    final notifier = ref.read(workspaceLayoutProvider.notifier);
    switch (action) {
      case _LayoutCardAction.rename:
        final renamed = await showDialog<String>(
          context: context,
          builder: (_) => _RenameLayoutDialog(initialName: preset.name),
        );
        if (renamed != null && renamed.isNotEmpty && context.mounted) {
          notifier.renameSavedPreset(preset.id, renamed);
        }
      case _LayoutCardAction.duplicate:
        final dup = notifier.duplicateSavedPreset(preset.id);
        if (dup != null && context.mounted) {
          ScaffoldMessenger.maybeOf(context)
            ?..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text('Duplicated as "${dup.name}"')),
            );
        }
      case _LayoutCardAction.exportShare:
        await showImportExportPlayerLayoutDialog(
          context,
          ref,
          savedPresetId: preset.id,
          exportName: preset.name,
        );
      case _LayoutCardAction.delete:
        notifier.deleteSavedPreset(preset.id);
        if (isActive) {
          final remaining = ref
              .read(workspaceLayoutProvider)
              .savedPresets
              .where((p) => !isSubLayoutName(p.name));
          if (remaining.isNotEmpty) {
            _activatePreset(ref, remaining.first);
          }
        }
        if (context.mounted) {
          final messenger = ScaffoldMessenger.maybeOf(context);
          messenger
            ?..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Deleted "${preset.name}"'),
                action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () {
                    final restored = ref
                        .read(workspaceLayoutProvider.notifier)
                        .createLayoutPreset(
                          name: preset.name,
                          buckets: preset.layoutsByBucket,
                          isSubLayout: isSubLayoutName(preset.name),
                        );
                    if (isActive) {
                      _activatePreset(ref, restored);
                    }
                  },
                ),
              ),
            );
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final wsState = ref.watch(workspaceLayoutProvider);
    final allPresets = sortSavedPlayerLayoutPresets(wsState.savedPresets);
    final primaryLayouts = allPresets
        .where((p) => !isSubLayoutName(p.name))
        .toList(growable: false);
    final subLayouts = allPresets
        .where((p) => isSubLayoutName(p.name))
        .toList(growable: false);
    final activeLayoutId = settings.expandedPlayerLayout;
    final screenSize = MediaQuery.sizeOf(context);
    final currentBucket = WorkspaceAspectBucket.fromSize(
      screenSize.width,
      screenSize.height,
    );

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
                  _TopActionBar(
                    onNewLayout: () => unawaited(
                      _showNewLayoutDialog(context, ref),
                    ),
                    onImportExport: () => unawaited(
                      showImportExportPlayerLayoutDialog(context, ref),
                    ),
                    onRestoreDefaults: () => _restoreDefaults(context, ref),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  _SectionHeader(
                    title: 'Layouts',
                    subtitle:
                        'Tap a layout to activate it, or open it in the visual editor (${currentBucket.label} preview).',
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (primaryLayouts.isEmpty)
                    _EmptyLayoutsCard(
                      message:
                          'No layouts yet. Create a new layout or restore the pre-installed defaults.',
                      onRestore: () => _restoreDefaults(context, ref),
                    )
                  else
                    _LayoutCardGrid(
                      presets: primaryLayouts,
                      bucket: currentBucket,
                      isSubLayoutSection: false,
                      isActiveCheck: (preset) =>
                          _isPresetActive(preset, activeLayoutId),
                      onTapCard: (preset) => _activatePreset(ref, preset),
                      onEditCard: (preset) =>
                          _openEditorForPreset(context, preset.id),
                      onAction: (preset, action) => unawaited(
                        _handleCardAction(
                          context,
                          ref,
                          preset,
                          action,
                          isActive: _isPresetActive(preset, activeLayoutId),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppTokens.spaceXl),
                  _SectionHeader(
                    title: 'Sub-layouts (_)',
                    subtitle:
                        'Triggered by Layout Buttons inside other layouts',
                    trailing: TextButton.icon(
                      onPressed: () => unawaited(
                        _showNewLayoutDialog(
                          context,
                          ref,
                          initialIsSubLayout: true,
                        ),
                      ),
                      icon: const Icon(LucideIcons.plus, size: 15),
                      label: const Text('New sub-layout'),
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (subLayouts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      child: Text(
                        'No sub-layouts yet. Prefix a layout name with "_" to create a helper view for Layout Buttons.',
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                    )
                  else
                    _LayoutCardGrid(
                      presets: subLayouts,
                      bucket: currentBucket,
                      isSubLayoutSection: true,
                      isActiveCheck: (_) => false,
                      onTapCard: (preset) =>
                          _openEditorForPreset(context, preset.id),
                      onEditCard: (preset) =>
                          _openEditorForPreset(context, preset.id),
                      onAction: (preset, action) => unawaited(
                        _handleCardAction(
                          context,
                          ref,
                          preset,
                          action,
                          isActive: false,
                        ),
                      ),
                    ),
                  const SizedBox(height: AppTokens.spaceXl),
                  SettingsEditorialList(
                    subheading: 'Player Display Options',
                    children: [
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

class _TopActionBar extends StatelessWidget {
  const _TopActionBar({
    required this.onNewLayout,
    required this.onImportExport,
    required this.onRestoreDefaults,
  });

  final VoidCallback onNewLayout;
  final VoidCallback onImportExport;
  final VoidCallback onRestoreDefaults;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppTokens.spaceSm,
      runSpacing: AppTokens.spaceSm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: onNewLayout,
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text('New layout'),
        ),
        OutlinedButton.icon(
          onPressed: onImportExport,
          icon: const Icon(LucideIcons.clipboardCopy, size: 15),
          label: const Text('Import / Export'),
        ),
        TextButton.icon(
          onPressed: onRestoreDefaults,
          icon: const Icon(LucideIcons.rotateCcw, size: 15),
          label: const Text('Restore defaults'),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: c.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppTokens.spaceSm),
          trailing!,
        ],
      ],
    );
  }
}

class _EmptyLayoutsCard extends StatelessWidget {
  const _EmptyLayoutsCard({
    required this.message,
    required this.onRestore,
  });

  final String message;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: TextStyle(color: c.dim, fontSize: 13)),
          const SizedBox(height: AppTokens.spaceMd),
          OutlinedButton.icon(
            onPressed: onRestore,
            icon: const Icon(LucideIcons.rotateCcw, size: 15),
            label: const Text('Restore defaults'),
          ),
        ],
      ),
    );
  }
}

class _LayoutCardGrid extends StatelessWidget {
  const _LayoutCardGrid({
    required this.presets,
    required this.bucket,
    required this.isSubLayoutSection,
    required this.isActiveCheck,
    required this.onTapCard,
    required this.onEditCard,
    required this.onAction,
  });

  final List<SavedPlayerLayoutPreset> presets;
  final WorkspaceAspectBucket bucket;
  final bool isSubLayoutSection;
  final bool Function(SavedPlayerLayoutPreset) isActiveCheck;
  final ValueChanged<SavedPlayerLayoutPreset> onTapCard;
  final ValueChanged<SavedPlayerLayoutPreset> onEditCard;
  final void Function(SavedPlayerLayoutPreset, _LayoutCardAction) onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final cols = maxW >= 520 ? 2 : 1;
        const spacing = AppTokens.spaceMd;
        final cardWidth = cols == 1 ? maxW : (maxW - spacing * (cols - 1)) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final preset in presets)
              SizedBox(
                width: cardWidth,
                child: _LayoutGalleryCard(
                  preset: preset,
                  bucket: bucket,
                  isActive: isActiveCheck(preset),
                  isSubLayout: isSubLayoutSection,
                  onTap: () => onTapCard(preset),
                  onEdit: () => onEditCard(preset),
                  onAction: (action) => onAction(preset, action),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LayoutGalleryCard extends StatelessWidget {
  const _LayoutGalleryCard({
    required this.preset,
    required this.bucket,
    required this.isActive,
    required this.isSubLayout,
    required this.onTap,
    required this.onEdit,
    required this.onAction,
  });

  final SavedPlayerLayoutPreset preset;
  final WorkspaceAspectBucket bucket;
  final bool isActive;
  final bool isSubLayout;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final ValueChanged<_LayoutCardAction> onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bucketLayout = preset.layoutFor(bucket);
    final tileCount = bucketLayout.tiles.length;

    final card = Material(
      color: isActive
          ? Color.lerp(c.card, c.accent, c.isLight ? 0.06 : 0.08)
          : c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: BorderSide(
          color: isActive ? c.accent : c.line,
          width: isActive ? 1.5 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutWireframePreview(
                layout: bucketLayout,
                bucket: bucket,
                isActive: isActive,
                aspectRatio: 16 / 10,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                preset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (isActive) ...[
                              const SizedBox(width: 6),
                              _StatusBadge(
                                label: 'Active',
                                background: c.accentDim,
                                foreground: c.accent,
                                border: c.accentLine,
                              ),
                            ] else if (isSubLayout) ...[
                              const SizedBox(width: 6),
                              _StatusBadge(
                                label: '_',
                                background: c.elevated,
                                foreground: c.dim,
                                border: c.line,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$tileCount ${tileCount == 1 ? 'tile' : 'tiles'}',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit layout',
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                    icon: const Icon(LucideIcons.pencil, size: 16),
                  ),
                  PopupMenuButton<_LayoutCardAction>(
                    tooltip: 'Layout options',
                    icon: const Icon(LucideIcons.ellipsis, size: 16),
                    padding: EdgeInsets.zero,
                    color: c.elevated,
                    onSelected: onAction,
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: _LayoutCardAction.rename,
                        child: Row(
                          children: [
                            Icon(LucideIcons.type, size: 15),
                            SizedBox(width: 8),
                            Text('Rename'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: _LayoutCardAction.duplicate,
                        child: Row(
                          children: [
                            Icon(LucideIcons.files, size: 15),
                            SizedBox(width: 8),
                            Text('Duplicate'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: _LayoutCardAction.exportShare,
                        child: Row(
                          children: [
                            Icon(LucideIcons.share2, size: 15),
                            SizedBox(width: 8),
                            Text('Export / Share'),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: _LayoutCardAction.delete,
                        child: Row(
                          children: [
                            Icon(LucideIcons.trash2, size: 15, color: c.err),
                            const SizedBox(width: 8),
                            Text('Delete', style: TextStyle(color: c.err)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (isSubLayout) {
      return Opacity(opacity: 0.78, child: card);
    }
    return card;
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.background,
    required this.foreground,
    required this.border,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _NewLayoutResult {
  const _NewLayoutResult({
    required this.name,
    required this.isSubLayout,
    required this.copyCurrent,
  });

  final String name;
  final bool isSubLayout;
  final bool copyCurrent;
}

class _NewLayoutDialog extends StatefulWidget {
  const _NewLayoutDialog({this.initialIsSubLayout = false});

  final bool initialIsSubLayout;

  @override
  State<_NewLayoutDialog> createState() => _NewLayoutDialogState();
}

class _NewLayoutDialogState extends State<_NewLayoutDialog> {
  final TextEditingController _ctrl = TextEditingController();
  late bool _isSubLayout;
  bool _copyCurrent = false;

  @override
  void initState() {
    super.initState();
    _isSubLayout = widget.initialIsSubLayout;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _ctrl.text.trim();
    final isSub = _isSubLayout || isSubLayoutName(raw);
    Navigator.of(context).pop(
      _NewLayoutResult(
        name: raw.isEmpty ? (isSub ? '_New Layout' : 'New Layout') : raw,
        isSubLayout: isSub,
        copyCurrent: _copyCurrent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(_isSubLayout ? 'New Sub-layout' : 'New Layout'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _ctrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Layout name',
                hintText: _isSubLayout ? 'Lyrics View' : 'My Studio',
                prefixText: _isSubLayout ? '_' : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sub-layout (_)'),
              subtitle: const Text(
                'Triggered by Layout Buttons inside other layouts',
              ),
              value: _isSubLayout,
              onChanged: (v) => setState(() => _isSubLayout = v),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              'Start from',
              style: TextStyle(
                color: c.dim,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Blank')),
                ButtonSegment(value: true, label: Text('Copy current')),
              ],
              selected: {_copyCurrent},
              onSelectionChanged: (sel) =>
                  setState(() => _copyCurrent = sel.first),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _RenameLayoutDialog extends StatefulWidget {
  const _RenameLayoutDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameLayoutDialog> createState() => _RenameLayoutDialogState();
}

class _RenameLayoutDialogState extends State<_RenameLayoutDialog> {
  late final TextEditingController _ctrl;
  late bool _isSubLayout;

  @override
  void initState() {
    super.initState();
    _isSubLayout = isSubLayoutName(widget.initialName);
    final stripped = _isSubLayout
        ? widget.initialName.trimLeft().substring(1)
        : widget.initialName;
    _ctrl = TextEditingController(text: stripped);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    var base = _ctrl.text.trim();
    if (base.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    if (_isSubLayout) {
      if (!isSubLayoutName(base)) base = '_$base';
    } else if (isSubLayoutName(base)) {
      base = base.replaceFirst(RegExp(r'^_+'), '').trim();
    }
    if (base.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop(base);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.colors.elevated,
      title: const Text('Rename Layout'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _ctrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Layout name',
                prefixText: _isSubLayout ? '_' : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sub-layout (_)'),
              subtitle: const Text(
                'Group under Sub-layouts for Layout Buttons',
              ),
              value: _isSubLayout,
              onChanged: (v) => setState(() => _isSubLayout = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Rename'),
        ),
      ],
    );
  }
}
