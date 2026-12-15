import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/audio/visualizer_config.dart';
import '../../../core/theme/tokens.dart';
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
            _activatePreset(remaining.first);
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
                          style: preset.style,
                          isSubLayout: isSubLayoutName(preset.name),
                        );
                    if (isActive) {
                      _activatePreset(restored);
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
                title: 'Layouts',
                subtitle:
                    'Tap a layout to activate it, or edit for ${selectedBucket.aspectRatioLabel} (${selectedBucket.label}).',
              ),
              const SizedBox(height: AppTokens.spaceSm),
              if (primaryLayouts.isEmpty)
                _EmptyLayoutsCard(
                  message:
                      'No layouts yet. Create a new layout or restore the pre-installed defaults.',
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
                title: 'Sub-layouts (_)',
                subtitle:
                    'Triggered by Layout Buttons inside other layouts',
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
                  label: const Text('New sub-layout'),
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
                    'No sub-layouts yet. Prefix a layout name with "_" to create a helper view for Layout Buttons.',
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
        _VisualizerSettingsList(settings: settings),
      ],
    );
  }
}

class _VisualizerSettingsList extends ConsumerWidget {
  const _VisualizerSettingsList({required this.settings});

  final SettingsState settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final notifier = ref.read(settingsProvider.notifier);

    final barStopIndex = nearestVisualizerBarCountStopIndex(
      settings.visualizerBarCount,
    );
    final barCountLabel = '${settings.visualizerBarCount} bars';
    final sensitivityLabel =
        '${settings.visualizerSensitivity.toStringAsFixed(2)}×';
    final smoothingPct = (settings.visualizerSmoothing * 100).round();
    final smoothingLabel = smoothingPct <= 0
        ? 'Snappy (0%)'
        : smoothingPct >= 100
        ? 'Smooth (100%)'
        : '$smoothingPct%';
    final gapVal = settings.visualizerBarGap;
    final gapLabel =
        '${gapVal.toStringAsFixed((gapVal - gapVal.roundToDouble()).abs() < 0.05 ? 0 : 1)} px';

    Widget sliderRow({
      required Key sliderKey,
      required String title,
      required String valueLabel,
      required String subtitle,
      required double value,
      required double min,
      required double max,
      required int divisions,
      required ValueChanged<double> onChanged,
    }) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  valueLabel,
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Slider(
              key: sliderKey,
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              label: valueLabel,
              onChanged: onChanged,
            ),
            Text(subtitle, style: TextStyle(color: c.dim, fontSize: 12)),
          ],
        ),
      );
    }

    return SettingsEditorialList(
      subheading: 'Audio Visualizer',
      children: [
        sliderRow(
          sliderKey: const Key('visualizer-bar-count-slider'),
          title: 'Bar count',
          valueLabel: barCountLabel,
          subtitle:
              'Logarithmic resolution from 12 coarse bars up to 1024 fine spectrum bars',
          value: barStopIndex.toDouble(),
          min: 0,
          max: (kVisualizerBarCountStops.length - 1).toDouble(),
          divisions: kVisualizerBarCountStops.length - 1,
          onChanged: (v) {
            final idx = v.round().clamp(0, kVisualizerBarCountStops.length - 1);
            unawaited(
              notifier.setVisualizerBarCount(kVisualizerBarCountStops[idx]),
            );
          },
        ),
        sliderRow(
          sliderKey: const Key('visualizer-sensitivity-slider'),
          title: 'Sensitivity',
          valueLabel: sensitivityLabel,
          subtitle: 'Input gain multiplier (0.5× to 2.0×) for quieter or louder tracks',
          value: settings.visualizerSensitivity,
          min: kMinVisualizerSensitivity,
          max: kMaxVisualizerSensitivity,
          divisions: 30,
          onChanged: (v) => unawaited(notifier.setVisualizerSensitivity(v)),
        ),
        sliderRow(
          sliderKey: const Key('visualizer-smoothing-slider'),
          title: 'Smoothing',
          valueLabel: smoothingLabel,
          subtitle: 'Snappy (0%) transient response to silky smooth (100%) motion',
          value: settings.visualizerSmoothing,
          min: kMinVisualizerSmoothing,
          max: kMaxVisualizerSmoothing,
          divisions: 20,
          onChanged: (v) => unawaited(notifier.setVisualizerSmoothing(v)),
        ),
        sliderRow(
          sliderKey: const Key('visualizer-bar-gap-slider'),
          title: 'Bar spacing',
          valueLabel: gapLabel,
          subtitle:
              'Gap between adjacent bars (0 px to 6 px; auto-scales at high bar counts)',
          value: settings.visualizerBarGap,
          min: kMinVisualizerBarGap,
          max: kMaxVisualizerBarGap,
          divisions: 12,
          onChanged: (v) => unawaited(notifier.setVisualizerBarGap(v)),
        ),
        SettingsControlRow(
          title: 'Style',
          subtitle: 'Bars grow upward from the baseline or mirror symmetrically from center',
          desktopControlWidth: 220,
          control: SegmentedButton<String>(
            key: const Key('visualizer-style-segmented'),
            segments: const [
              ButtonSegment<String>(
                value: kVisualizerStyleBars,
                label: Text('Bars'),
              ),
              ButtonSegment<String>(
                value: kVisualizerStyleMirrored,
                label: Text('Mirrored'),
              ),
            ],
            selected: {settings.visualizerStyle},
            onSelectionChanged: (sel) {
              if (sel.isNotEmpty) {
                unawaited(notifier.setVisualizerStyle(sel.first));
              }
            },
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.trendingUp,
          title: 'Peak hold',
          subtitle: 'Show subtle gravity-falling peak caps above each bar',
          value: settings.visualizerPeakHold,
          onChanged: (v) => unawaited(notifier.setVisualizerPeakHold(v)),
        ),
        SettingsActionRow(
          icon: LucideIcons.rotateCcw,
          title: 'Reset visualizer defaults',
          subtitle: 'Restore 24 bars, 1.0× sensitivity, 50% smoothing, 3 px gap, Bars style',
          showChevron: false,
          onTap: () => unawaited(notifier.resetVisualizerDefaults()),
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
              return Tooltip(
                message:
                    '${bucket.aspectRatioLabel} ${bucket.label}${isDevice ? ' (Current)' : ''}',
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
                            bucket.label,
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
          label: const Text('New'),
        ),
        OutlinedButton.icon(
          style: compactStyle,
          onPressed: onImportExport,
          icon: const Icon(LucideIcons.clipboardCopy, size: 14),
          label: const Text('Import / Export'),
        ),
        TextButton.icon(
          style: compactStyle,
          onPressed: onRestoreDefaults,
          icon: const Icon(LucideIcons.rotateCcw, size: 14),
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
            label: const Text('Restore defaults'),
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
    required this.onEditRow,
    required this.onAction,
  });

  final List<SavedPlayerLayoutPreset> presets;
  final WorkspaceAspectBucket bucket;
  final bool isSubLayoutSection;
  final bool Function(SavedPlayerLayoutPreset) isActiveCheck;
  final ValueChanged<SavedPlayerLayoutPreset> onTapRow;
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
                            '$tileCount ${tileCount == 1 ? 'tile' : 'tiles'} · ${bucketLayout.aspectLabel(bucket)} · ${preset.style.summaryLabel}',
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
                tooltip: 'Edit layout',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: const EdgeInsets.all(6),
                onPressed: onEdit,
                icon: Icon(LucideIcons.pencil, size: 15, color: c.dim),
              ),
              PopupMenuButton<_LayoutCardAction>(
                tooltip: 'Layout options',
                icon: Icon(LucideIcons.ellipsis, size: 15, color: c.dim),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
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
