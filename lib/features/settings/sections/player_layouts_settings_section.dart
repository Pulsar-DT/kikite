import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../workspace/layout_wireframe_preview.dart';
import '../../workspace/modular_workspace_screen.dart';
import '../../workspace/workspace_layout.dart';
import '../settings_widgets.dart';

enum _LayoutCardAction { rename, duplicate, exportShare, delete }

/// Compact, scannable Settings section for managing Player Layouts, `_`-prefixed
/// sub-layouts, aspect-ratio previews, base64 sharing, and player display options.
class PlayerLayoutsSettingsSection extends ConsumerStatefulWidget {
  const PlayerLayoutsSettingsSection({super.key});

  @override
  ConsumerState<PlayerLayoutsSettingsSection> createState() =>
      _PlayerLayoutsSettingsSectionState();
}

class _PlayerLayoutsSettingsSectionState
    extends ConsumerState<PlayerLayoutsSettingsSection> {
  WorkspaceAspectBucket? _selectedBucket;

  void _openEditorForPreset(
    BuildContext context,
    String presetId,
    WorkspaceAspectBucket bucket,
  ) {
    final route =
        '/player-layout?id=${Uri.encodeComponent(presetId)}&bucket=${Uri.encodeComponent(bucket.id)}';
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(route));
    }
  }

  void _activatePreset(SavedPlayerLayoutPreset preset) {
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

  Future<void> _showLayoutPreviewDialog(
    BuildContext context, {
    required List<SavedPlayerLayoutPreset> presets,
    required SavedPlayerLayoutPreset initialPreset,
  }) async {
    final initialIndex = presets.indexWhere((p) => p.id == initialPreset.id);
    if (initialIndex < 0) return;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.l10n.setBDismissLayoutPreview,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (dialogContext, _, _) => _LayoutLivePreviewOverlay(
        presets: presets,
        initialIndex: initialIndex,
        isPresetActive: _isPresetActive,
        onApplyPreset: _activatePreset,
      ),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ),
        child: child,
      ),
    );
  }

  Future<void> _showNewLayoutDialog(
    BuildContext context,
    WorkspaceAspectBucket bucket, {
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
    _openEditorForPreset(context, created.id, bucket);
  }

  void _restoreDefaults(BuildContext context) {
    final l10n = context.l10n;
    final restored = ref
        .read(workspaceLayoutProvider.notifier)
        .restoreDefaultPresets();
    final message = restored > 0
        ? l10n.setBRestoredDefaultLayouts(restored)
        : l10n.setBAllDefaultLayoutsPresent;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleCardAction(
    BuildContext context,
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
              SnackBar(content: Text(context.l10n.setBDuplicatedAs(dup.name))),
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
        final wsNotifier = ref.read(workspaceLayoutProvider.notifier);
        final settingsNotifier = ref.read(settingsProvider.notifier);
        wsNotifier.deleteSavedPreset(preset.id);
        if (isActive) {
          final remaining = ref
              .read(workspaceLayoutProvider)
              .savedPresets
              .where((p) => !isSubLayoutName(p.name));
          if (remaining.isNotEmpty) {
            _activatePreset(remaining.first);
          }
        }
        if (context.mounted) {
          final l10n = context.l10n;
          final messenger = ScaffoldMessenger.maybeOf(context);
          messenger
            ?..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(l10n.setBDeletedPreset(preset.name)),
                action: SnackBarAction(
                  label: l10n.detailUndo,
                  onPressed: () {
                    final restored = wsNotifier.createLayoutPreset(
                      name: preset.name,
                      buckets: preset.layoutsByBucket,
                      style: preset.style,
                      isSubLayout: isSubLayoutName(preset.name),
                    );
                    if (isActive) {
                      wsNotifier.applySavedPreset(restored.id);
                      unawaited(
                        settingsNotifier.setExpandedPlayerLayout(restored.id),
                      );
                    }
                  },
                ),
              ),
            );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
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
    final deviceBucket = WorkspaceAspectBucket.fromSize(
      screenSize.width,
      screenSize.height,
    );
    final selectedBucket = _selectedBucket ?? deviceBucket;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            hPad,
            AppTokens.spaceMd,
            hPad,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AspectRatioSwitcherBar(
                selectedBucket: selectedBucket,
                deviceBucket: deviceBucket,
                onSelect: (bucket) => setState(() => _selectedBucket = bucket),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              _TopActionBar(
                onNewLayout: () => unawaited(
                  _showNewLayoutDialog(context, selectedBucket),
                ),
                onImportExport: () => unawaited(
                  showImportExportPlayerLayoutDialog(context, ref),
                ),
                onRestoreDefaults: () => _restoreDefaults(context),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              _SectionHeader(
                title: l10n.settingsLayoutsTitle,
                subtitle: l10n.setBLayoutsSectionSubtitle(
                  selectedBucket.aspectRatioLabel,
                  selectedBucket.localizedLabel(l10n),
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              if (primaryLayouts.isEmpty)
                _EmptyLayoutsCard(
                  message: l10n.setBNoLayoutsEmpty,
                  onRestore: () => _restoreDefaults(context),
                )
              else
                _LayoutRowGrid(
                  presets: primaryLayouts,
                  bucket: selectedBucket,
                  isSubLayoutSection: false,
                  isActiveCheck: (preset) =>
                      _isPresetActive(preset, activeLayoutId),
                  onTapRow: _activatePreset,
                  onPreviewRow: (preset) => unawaited(
                    _showLayoutPreviewDialog(
                      context,
                      presets: primaryLayouts,
                      initialPreset: preset,
                    ),
                  ),
                  onEditRow: (preset) =>
                      _openEditorForPreset(context, preset.id, selectedBucket),
                  onAction: (preset, action) => unawaited(
                    _handleCardAction(
                      context,
                      preset,
                      action,
                      isActive: _isPresetActive(preset, activeLayoutId),
                    ),
                  ),
                ),
              const SizedBox(height: AppTokens.spaceLg),
              _SectionHeader(
                title: l10n.settingsSubLayoutsTitle,
                subtitle: l10n.settingsSubLayoutsSubtitle,
                trailing: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  onPressed: () => unawaited(
                    _showNewLayoutDialog(
                      context,
                      selectedBucket,
                      initialIsSubLayout: true,
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: Text(l10n.setBNewSubLayoutButton),
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              if (subLayouts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Text(
                    l10n.setBNoSubLayoutsEmpty,
                    style: TextStyle(color: c.dim, fontSize: 12.5),
                  ),
                )
              else
                _LayoutRowGrid(
                  presets: subLayouts,
                  bucket: selectedBucket,
                  isSubLayoutSection: true,
                  isActiveCheck: (_) => false,
                  onTapRow: (preset) =>
                      _openEditorForPreset(context, preset.id, selectedBucket),
                  onPreviewRow: (preset) => unawaited(
                    _showLayoutPreviewDialog(
                      context,
                      presets: subLayouts,
                      initialPreset: preset,
                    ),
                  ),
                  onEditRow: (preset) =>
                      _openEditorForPreset(context, preset.id, selectedBucket),
                  onAction: (preset, action) => unawaited(
                    _handleCardAction(
                      context,
                      preset,
                      action,
                      isActive: false,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        SettingsEditorialList(
          subheading: l10n.settingsPlayerDisplayOptions,
          children: [
            SettingsControlRow(
              title: l10n.settingsDefaultSidePanelTab,
              subtitle: l10n.settingsDefaultSidePanelTabSubtitle,
              desktopControlWidth: 240,
              control: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: 'lyrics',
                    label: Text(l10n.navLyrics),
                  ),
                  ButtonSegment(
                    value: 'queue',
                    label: Text(l10n.navQueue),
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
              title: l10n.settingsShowInlineAudioSpecs,
              subtitle: l10n.settingsShowInlineAudioSpecsSubtitle,
              value: settings.expandedShowAudioSpecs,
              onChanged: (v) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .setExpandedShowAudioSpecs(v),
              ),
            ),
            SettingsToggleRow(
              icon: LucideIcons.slidersHorizontal,
              title: l10n.settingsShowPersistentBottomBar,
              subtitle: l10n.settingsShowPersistentBottomBarSubtitle,
              value: settings.expandedShowBottomBar,
              onChanged: (v) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .setExpandedShowBottomBar(v),
              ),
            ),
            SettingsToggleRow(
              icon: LucideIcons.panelRightOpen,
              title: l10n.settingsShowSidePanel,
              subtitle: l10n.settingsShowSidePanelSubtitle,
              value: settings.expandedShowSidePanel,
              onChanged: (v) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .setExpandedShowSidePanel(v),
              ),
            ),
            SettingsToggleRow(
              icon: LucideIcons.sparkles,
              title: l10n.settingsShowAmbientVisualizer,
              subtitle: l10n.settingsShowAmbientVisualizerSubtitle,
              value: settings.expandedShowVisualizer,
              onChanged: (v) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .setExpandedShowVisualizer(v),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      LucideIcons.audioWaveform,
                      size: 14,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.setBVisualizerPerLayoutHint,
                      style: TextStyle(color: c.dim, fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AspectRatioSwitcherBar extends StatelessWidget {
  const _AspectRatioSwitcherBar({
    required this.selectedBucket,
    required this.deviceBucket,
    required this.onSelect,
  });

  final WorkspaceAspectBucket selectedBucket;
  final WorkspaceAspectBucket deviceBucket;
  final ValueChanged<WorkspaceAspectBucket> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final bucket in WorkspaceAspectBucket.values)
          Builder(
            builder: (context) {
              final selected = bucket == selectedBucket;
              final isDevice = bucket == deviceBucket;
              final bucketLabel = bucket.localizedLabel(context.l10n);
              return Tooltip(
                message: isDevice
                    ? context.l10n.setBAspectRatioCurrentTooltip(
                        bucket.aspectRatioLabel,
                        bucketLabel,
                      )
                    : '${bucket.aspectRatioLabel} $bucketLabel',
                child: Material(
                  key: Key('layout-aspect-pill-${bucket.id}'),
                  color: selected ? c.accentDim : c.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    side: BorderSide(
                      color: selected ? c.accent : c.line,
                      width: selected ? 1.2 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelect(bucket),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDevice) ...[
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: selected ? c.accent : c.dim,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            bucket.aspectRatioLabel,
                            style: TextStyle(
                              color: selected ? c.accent : c.text,
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            bucketLabel,
                            style: TextStyle(
                              color: selected
                                  ? c.accent.withValues(alpha: 0.85)
                                  : c.dim,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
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
    final l10n = context.l10n;
    final compactStyle = ButtonStyle(
      visualDensity: VisualDensity.compact,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          style: compactStyle,
          onPressed: onNewLayout,
          icon: const Icon(LucideIcons.plus, size: 15),
          label: Text(l10n.setBLayoutNew),
        ),
        OutlinedButton.icon(
          style: compactStyle,
          onPressed: onImportExport,
          icon: const Icon(LucideIcons.clipboardCopy, size: 14),
          label: Text(l10n.setBImportExport),
        ),
        TextButton.icon(
          style: compactStyle,
          onPressed: onRestoreDefaults,
          icon: const Icon(LucideIcons.rotateCcw, size: 14),
          label: Text(l10n.setBRestoreDefaults),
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
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: TextStyle(color: c.dim, fontSize: 12),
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
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: TextStyle(color: c.dim, fontSize: 13)),
          const SizedBox(height: AppTokens.spaceSm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onRestore,
            icon: const Icon(LucideIcons.rotateCcw, size: 14),
            label: Text(context.l10n.setBRestoreDefaults),
          ),
        ],
      ),
    );
  }
}

class _LayoutRowGrid extends StatelessWidget {
  const _LayoutRowGrid({
    required this.presets,
    required this.bucket,
    required this.isSubLayoutSection,
    required this.isActiveCheck,
    required this.onTapRow,
    required this.onPreviewRow,
    required this.onEditRow,
    required this.onAction,
  });

  final List<SavedPlayerLayoutPreset> presets;
  final WorkspaceAspectBucket bucket;
  final bool isSubLayoutSection;
  final bool Function(SavedPlayerLayoutPreset) isActiveCheck;
  final ValueChanged<SavedPlayerLayoutPreset> onTapRow;
  final ValueChanged<SavedPlayerLayoutPreset> onPreviewRow;
  final ValueChanged<SavedPlayerLayoutPreset> onEditRow;
  final void Function(SavedPlayerLayoutPreset, _LayoutCardAction) onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isWide = maxW >= 720;
        final cols = isWide ? 2 : 1;
        final spacing = isWide ? 10.0 : 8.0;
        final rowWidth =
            cols == 1 ? maxW : (maxW - spacing * (cols - 1)) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final preset in presets)
              SizedBox(
                width: rowWidth,
                child: _CompactLayoutRow(
                  preset: preset,
                  bucket: bucket,
                  isActive: isActiveCheck(preset),
                  isSubLayout: isSubLayoutSection,
                  onTap: () => onTapRow(preset),
                  onPreview: () => onPreviewRow(preset),
                  onEdit: () => onEditRow(preset),
                  onAction: (action) => onAction(preset, action),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CompactLayoutRow extends StatelessWidget {
  const _CompactLayoutRow({
    required this.preset,
    required this.bucket,
    required this.isActive,
    required this.isSubLayout,
    required this.onTap,
    required this.onPreview,
    required this.onEdit,
    required this.onAction,
  });

  final SavedPlayerLayoutPreset preset;
  final WorkspaceAspectBucket bucket;
  final bool isActive;
  final bool isSubLayout;
  final VoidCallback onTap;
  final VoidCallback onPreview;
  final VoidCallback onEdit;
  final ValueChanged<_LayoutCardAction> onAction;

  Color _styleDotColor(AppColors c) {
    final style = preset.style;
    if (style.bgMode == WorkspaceBgMode.staticColor) {
      return parseWorkspaceHexColor(style.bgHex) ?? c.accent;
    }
    if (style.bgMode == WorkspaceBgMode.coverSecondary) {
      return c.secondary;
    }
    return c.accent;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final bucketLayout = preset.layoutFor(bucket);
    final tileCount = bucketLayout.tiles.length;
    final clampedAspect = bucketLayout
        .effectiveAspectRatio(bucket)
        .clamp(0.5, 2.4)
        .toDouble();
    final hasCustomBgStyle = preset.style.bgMode != WorkspaceBgMode.theme;

    final row = Material(
      color: isActive
          ? Color.lerp(c.card, c.accent, c.isLight ? 0.06 : 0.08)
          : c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: BorderSide(
          color: isActive ? c.accent : c.line,
          width: isActive ? 1.4 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              SizedBox(
                width: 60,
                height: 44,
                child: Center(
                  child: LayoutWireframePreview(
                    layout: bucketLayout,
                    bucket: bucket,
                    isActive: isActive,
                    aspectRatio: clampedAspect,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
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
                            label: l10n.setBActiveBadge,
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
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (hasCustomBgStyle) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: _styleDotColor(c),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            '${l10n.setBLayoutTileCount(tileCount)} · ${bucketLayout.aspectLabel(bucket)} · ${preset.style.localizedSummaryLabel(l10n)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.dim, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: Key('layout-preview-btn-${preset.id}'),
                tooltip: l10n.settingsPreviewLayout,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: const EdgeInsets.all(6),
                onPressed: onPreview,
                icon: Icon(LucideIcons.eye, size: 15, color: c.dim),
              ),
              IconButton(
                tooltip: l10n.settingsEditLayout,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: const EdgeInsets.all(6),
                onPressed: onEdit,
                icon: Icon(LucideIcons.pencil, size: 15, color: c.dim),
              ),
              PopupMenuButton<_LayoutCardAction>(
                tooltip: l10n.settingsLayoutOptions,
                icon: Icon(LucideIcons.ellipsis, size: 15, color: c.dim),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                color: c.elevated,
                onSelected: onAction,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _LayoutCardAction.rename,
                    child: Row(
                      children: [
                        const Icon(LucideIcons.type, size: 15),
                        const SizedBox(width: 8),
                        Text(l10n.setBRename),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _LayoutCardAction.duplicate,
                    child: Row(
                      children: [
                        const Icon(LucideIcons.files, size: 15),
                        const SizedBox(width: 8),
                        Text(l10n.setBDuplicate),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _LayoutCardAction.exportShare,
                    child: Row(
                      children: [
                        const Icon(LucideIcons.share2, size: 15),
                        const SizedBox(width: 8),
                        Text(l10n.setBExportShare),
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
                        Text(l10n.commonDelete, style: TextStyle(color: c.err)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (isSubLayout) {
      return Opacity(opacity: 0.82, child: row);
    }
    return row;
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
    final l10n = context.l10n;
    final raw = _ctrl.text.trim();
    final isSub = _isSubLayout || isSubLayoutName(raw);
    Navigator.of(context).pop(
      _NewLayoutResult(
        name: raw.isEmpty
            ? (isSub ? '_${l10n.setBNewLayoutTitle}' : l10n.setBNewLayoutTitle)
            : raw,
        isSubLayout: isSub,
        copyCurrent: _copyCurrent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(
        _isSubLayout ? l10n.setBNewSubLayoutTitle : l10n.setBNewLayoutTitle,
      ),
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
                labelText: l10n.settingsLayoutName,
                hintText: _isSubLayout
                    ? l10n.setBLayoutHintLyricsView
                    : l10n.setBLayoutHintMyStudio,
                prefixText: _isSubLayout ? '_' : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.setBSubLayoutToggleTitle),
              subtitle: Text(l10n.settingsSubLayoutsSubtitle),
              value: _isSubLayout,
              onChanged: (v) => setState(() => _isSubLayout = v),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              l10n.setBStartFrom,
              style: TextStyle(
                color: c.dim,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.setBLayoutStartBlank),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.setBLayoutStartCopyCurrent),
                ),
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
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.commonCreate),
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
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: context.colors.elevated,
      title: Text(l10n.setBRenameLayoutTitle),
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
                labelText: l10n.settingsLayoutName,
                prefixText: _isSubLayout ? '_' : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.setBSubLayoutToggleTitle),
              subtitle: Text(l10n.setBRenameSubLayoutSubtitle),
              value: _isSubLayout,
              onChanged: (v) => setState(() => _isSubLayout = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.setBRename),
        ),
      ],
    );
  }
}

class _LayoutLivePreviewOverlay extends ConsumerStatefulWidget {
  const _LayoutLivePreviewOverlay({
    required this.presets,
    required this.initialIndex,
    required this.isPresetActive,
    required this.onApplyPreset,
  });

  final List<SavedPlayerLayoutPreset> presets;
  final int initialIndex;
  final bool Function(SavedPlayerLayoutPreset preset, String activeLayoutId)
      isPresetActive;
  final ValueChanged<SavedPlayerLayoutPreset> onApplyPreset;

  @override
  ConsumerState<_LayoutLivePreviewOverlay> createState() =>
      _LayoutLivePreviewOverlayState();
}

class _LayoutLivePreviewOverlayState
    extends ConsumerState<_LayoutLivePreviewOverlay> {
  static const int _maxPreviewStackDepth = 16;

  late int _currentIndex;
  final List<String> _previewStack = <String>[];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.presets.length - 1);
  }

  SavedPlayerLayoutPreset get _currentPreset => widget.presets[_currentIndex];

  String get _effectiveLayoutId =>
      _previewStack.isEmpty ? _currentPreset.id : _previewStack.last;

  void _stepPreset(int delta) {
    if (widget.presets.length <= 1) return;
    setState(() {
      _currentIndex =
          (_currentIndex + delta + widget.presets.length) %
          widget.presets.length;
      _previewStack.clear();
    });
  }

  void _handleSwitchLayout(String targetId, {int backSteps = 1}) {
    setState(() {
      if (targetId == kLayoutSwitchBackTarget) {
        if (backSteps <= 0 || backSteps >= _previewStack.length) {
          _previewStack.clear();
        } else {
          _previewStack.removeRange(
            _previewStack.length - backSteps,
            _previewStack.length,
          );
        }
        return;
      }
      if (targetId == _currentPreset.id) {
        _previewStack.clear();
        return;
      }
      if (_previewStack.isNotEmpty && _previewStack.last == targetId) {
        _previewStack.removeLast();
        return;
      }
      _previewStack.add(targetId);
      while (_previewStack.length > _maxPreviewStackDepth) {
        _previewStack.removeAt(0);
      }
    });
  }

  void _popSubLayout() {
    if (_previewStack.isEmpty) return;
    setState(() => _previewStack.removeLast());
  }

  void _applyCurrentPreset() {
    widget.onApplyPreset(_currentPreset);
    Navigator.of(context).pop();
  }

  void _close() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final activeLayoutId = ref.watch(
      settingsProvider.select((s) => s.expandedPlayerLayout),
    );
    final wsState = ref.watch(workspaceLayoutProvider);
    final currentPreset = _currentPreset;
    final effectiveLayoutId = _effectiveLayoutId;
    final inSubLayout = _previewStack.isNotEmpty;
    final isSubLayoutPreset = isSubLayoutName(currentPreset.name);
    final isActive =
        !isSubLayoutPreset &&
        widget.isPresetActive(currentPreset, activeLayoutId);

    final displayName = inSubLayout
        ? (wsState.savedPresetById(effectiveLayoutId)?.name ??
              WorkspacePreset.tryFromId(effectiveLayoutId)
                  ?.localizedLabel(l10n) ??
              currentPreset.name)
        : currentPreset.name;

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.escape): _close,
      if (widget.presets.length > 1) ...{
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _stepPreset(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _stepPreset(1),
      },
    };

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          key: const Key('layout-live-preview-overlay'),
          backgroundColor: c.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: SafeArea(
                  child: ModularWorkspaceScreen(
                    key: ValueKey('preview-modular-$effectiveLayoutId'),
                    embeddedInPlayer: true,
                    hasExternalTitleBar: true,
                    layoutIdOverride: effectiveLayoutId,
                    onSwitchLayout: _handleSwitchLayout,
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: Material(
                              key: const Key('layout-preview-pill'),
                              color: c.elevated.withValues(alpha: 0.84),
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: c.line.withValues(alpha: 0.75),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (widget.presets.length > 1) ...[
                                      IconButton(
                                        key: const Key('layout-preview-prev'),
                                        tooltip: l10n.settingsPreviousPreset,
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        onPressed: () => _stepPreset(-1),
                                        icon: Icon(
                                          LucideIcons.chevronLeft,
                                          size: 16,
                                          color: c.text,
                                        ),
                                      ),
                                      IconButton(
                                        key: const Key('layout-preview-next'),
                                        tooltip: l10n.settingsNextPreset,
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        onPressed: () => _stepPreset(1),
                                        icon: Icon(
                                          LucideIcons.chevronRight,
                                          size: 16,
                                          color: c.text,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    if (inSubLayout) ...[
                                      InkWell(
                                        key: const Key('layout-preview-back'),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        onTap: _popSubLayout,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.accentDim,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: c.accentLine,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.arrowLeft,
                                                size: 12,
                                                color: c.accent,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                l10n.commonBack,
                                                style: TextStyle(
                                                  color: c.accent,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Flexible(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: Text(
                                          l10n.setBPreviewName(displayName),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: c.text,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (!isSubLayoutPreset) ...[
                                      if (isActive)
                                        Container(
                                          key: const Key(
                                            'layout-preview-active-badge',
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.accentDim,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: c.accentLine,
                                            ),
                                          ),
                                          child: Text(
                                            l10n.setBActiveBadge,
                                            style: TextStyle(
                                              color: c.accent,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      else
                                        FilledButton(
                                          key: const Key('layout-preview-use'),
                                          style: FilledButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                            minimumSize: const Size(0, 28),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 4,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          onPressed: _applyCurrentPreset,
                                          child: Text(l10n.setBUseLayout),
                                        ),
                                      const SizedBox(width: 4),
                                    ],
                                    IconButton(
                                      key: const Key('layout-preview-close'),
                                      tooltip: l10n.settingsClosePreview,
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      onPressed: _close,
                                      icon: Icon(
                                        LucideIcons.x,
                                        size: 16,
                                        color: c.dim,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
