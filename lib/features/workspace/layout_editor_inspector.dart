import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import 'workspace_layout.dart';

/// Shared icon map for [WorkspaceModuleType.layoutSwitch] buttons.
const Map<String, IconData> kLayoutButtonIcons = <String, IconData>{
  'layers': LucideIcons.layers,
  'back': LucideIcons.undo2,
  'mic': LucideIcons.micVocal,
  'sliders': LucideIcons.slidersVertical,
  'disc': LucideIcons.disc3,
  'list': LucideIcons.listMusic,
  'wave': LucideIcons.audioWaveform,
  'grid': LucideIcons.layoutGrid,
};

/// Parses `#RRGGBB` or `#AARRGGBB` hex strings into a [Color].
Color? parseTileHexColor(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final v = int.tryParse('FF$cleaned', radix: 16);
    return v == null ? null : Color(v);
  }
  if (cleaned.length == 8) {
    final v = int.tryParse(cleaned, radix: 16);
    return v == null ? null : Color(v);
  }
  return null;
}

/// Short human-friendly name for each [WorkspaceAspectBucket] in the editor.
String editorBucketShortLabel(WorkspaceAspectBucket bucket) => switch (bucket) {
  WorkspaceAspectBucket.portrait => 'Phone',
  WorkspaceAspectBucket.square => 'Tablet',
  WorkspaceAspectBucket.landscape => 'Desktop',
  WorkspaceAspectBucket.ultrawide => 'Wide',
};

/// Icon representing each [WorkspaceAspectBucket] in the editor.
IconData editorBucketIcon(WorkspaceAspectBucket bucket) => switch (bucket) {
  WorkspaceAspectBucket.portrait => LucideIcons.smartphone,
  WorkspaceAspectBucket.square => LucideIcons.tablet,
  WorkspaceAspectBucket.landscape => LucideIcons.monitor,
  WorkspaceAspectBucket.ultrawide => LucideIcons.tv,
};

/// Canonical reference viewport size used when previewing a bucket whose aspect
/// ratio differs from the current window.
Size editorBucketReferenceSize(WorkspaceAspectBucket bucket) =>
    switch (bucket) {
      WorkspaceAspectBucket.portrait => const Size(390, 694),
      WorkspaceAspectBucket.square => const Size(760, 760),
      WorkspaceAspectBucket.landscape => const Size(1280, 720),
      WorkspaceAspectBucket.ultrawide => const Size(1680, 720),
    };

/// Active tab in the desktop right-hand editor panel.
enum LayoutEditorPanelTab { inspector, modules }

/// Collapsible 300px desktop side panel switching between the live Tile
/// Inspector and the Add Module palette.
class LayoutEditorSidePanel extends StatelessWidget {
  const LayoutEditorSidePanel({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.onCollapse,
    required this.bucket,
    required this.selectedTile,
    required this.savedPresets,
    required this.onUpdateGeometry,
    required this.onUpdateConfig,
    required this.onAddModule,
    required this.onDuplicateTile,
    required this.onDeleteTile,
  });

  final LayoutEditorPanelTab activeTab;
  final ValueChanged<LayoutEditorPanelTab> onSelectTab;
  final VoidCallback onCollapse;
  final WorkspaceAspectBucket bucket;
  final WorkspaceTile? selectedTile;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final void Function({int? col, int? row, int? colSpan, int? rowSpan})
  onUpdateGeometry;
  final ValueChanged<Map<String, dynamic>> onUpdateConfig;
  final ValueChanged<WorkspaceModuleType> onAddModule;
  final VoidCallback onDuplicateTile;
  final VoidCallback onDeleteTile;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(left: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(color: c.line),
                    ),
                    child: Row(
                      children: [
                        _PanelTabPill(
                          label: 'Inspector',
                          icon: LucideIcons.slidersHorizontal,
                          selected: activeTab == LayoutEditorPanelTab.inspector,
                          onTap: () =>
                              onSelectTab(LayoutEditorPanelTab.inspector),
                        ),
                        _PanelTabPill(
                          label: 'Modules',
                          icon: LucideIcons.plus,
                          selected: activeTab == LayoutEditorPanelTab.modules,
                          onTap: () =>
                              onSelectTab(LayoutEditorPanelTab.modules),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Hide panel',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onCollapse,
                  icon: Icon(LucideIcons.panelRightClose, size: 15, color: c.dim),
                ),
              ],
            ),
          ),
          Expanded(
            child: activeTab == LayoutEditorPanelTab.inspector
                ? (selectedTile == null
                      ? _EmptyInspectorPlaceholder(
                          onBrowseModules: () =>
                              onSelectTab(LayoutEditorPanelTab.modules),
                        )
                      : LayoutTileInspectorContent(
                          bucket: bucket,
                          tile: selectedTile!,
                          savedPresets: savedPresets,
                          onUpdateGeometry: onUpdateGeometry,
                          onUpdateConfig: onUpdateConfig,
                          onDuplicateTile: onDuplicateTile,
                          onDeleteTile: onDeleteTile,
                        ))
                : LayoutModulePaletteContent(onAddModule: onAddModule),
          ),
        ],
      ),
    );
  }
}

class _PanelTabPill extends StatelessWidget {
  const _PanelTabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm - 2),
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.elevated : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm - 2),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: selected ? c.accent : c.dim),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? c.text : c.dim,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyInspectorPlaceholder extends StatelessWidget {
  const _EmptyInspectorPlaceholder({required this.onBrowseModules});

  final VoidCallback onBrowseModules;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.mousePointerClick, size: 28, color: c.faint),
            const SizedBox(height: 10),
            Text(
              'No tile selected',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tap any tile on the canvas to adjust its size, background, and module options.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onBrowseModules,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: c.line),
                foregroundColor: c.text,
              ),
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('Add module', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scrollable module palette used in the desktop side panel and mobile sheet.
class LayoutModulePaletteContent extends StatelessWidget {
  const LayoutModulePaletteContent({
    super.key,
    required this.onAddModule,
    this.scrollController,
  });

  final ValueChanged<WorkspaceModuleType> onAddModule;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.all(10),
      itemCount: WorkspaceModuleType.values.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final type = WorkspaceModuleType.values[index];
        return Material(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            onTap: () {
              AppHaptics.light();
              onAddModule(type);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                border: Border.all(color: c.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: c.accentDim.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Icon(type.icon, size: 15, color: c.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          type.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Default ${type.defaultColSpan}×${type.defaultRowSpan} · Min ${type.minColSpan}×${type.minRowSpan}',
                          style: TextStyle(fontSize: 10, color: c.dim),
                        ),
                      ],
                    ),
                  ),
                  Icon(LucideIcons.plus, size: 15, color: c.accent),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Live tile property inspector used in both desktop side panel and mobile
/// non-blocking bottom sheet. Every change applies immediately to the draft.
class LayoutTileInspectorContent extends StatefulWidget {
  const LayoutTileInspectorContent({
    super.key,
    required this.bucket,
    required this.tile,
    required this.savedPresets,
    required this.onUpdateGeometry,
    required this.onUpdateConfig,
    required this.onDuplicateTile,
    required this.onDeleteTile,
    this.scrollController,
  });

  final WorkspaceAspectBucket bucket;
  final WorkspaceTile tile;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final void Function({int? col, int? row, int? colSpan, int? rowSpan})
  onUpdateGeometry;
  final ValueChanged<Map<String, dynamic>> onUpdateConfig;
  final VoidCallback onDuplicateTile;
  final VoidCallback onDeleteTile;
  final ScrollController? scrollController;

  @override
  State<LayoutTileInspectorContent> createState() =>
      _LayoutTileInspectorContentState();
}

class _LayoutTileInspectorContentState
    extends State<LayoutTileInspectorContent> {
  static const List<String> _swatchHexes = <String>[
    '#121418',
    '#1E2230',
    '#24182B',
    '#122624',
    '#2B1C14',
    '#000000',
  ];

  late final TextEditingController _hexController;
  late final TextEditingController _buttonLabelController;

  @override
  void initState() {
    super.initState();
    _hexController = TextEditingController(
      text: widget.tile.customBgHex ?? '#1A1C22',
    );
    _buttonLabelController = TextEditingController(
      text: widget.tile.buttonLabel,
    );
  }

  @override
  void didUpdateWidget(covariant LayoutTileInspectorContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tile.id != widget.tile.id) {
      _hexController.text = widget.tile.customBgHex ?? '#1A1C22';
      _buttonLabelController.text = widget.tile.buttonLabel;
    }
  }

  @override
  void dispose() {
    _hexController.dispose();
    _buttonLabelController.dispose();
    super.dispose();
  }

  void _patchConfig(Map<String, dynamic> patch) {
    final next = Map<String, dynamic>.of(widget.tile.config);
    for (final entry in patch.entries) {
      if (entry.value == null) {
        next.remove(entry.key);
      } else {
        next[entry.key] = entry.value;
      }
    }
    widget.onUpdateConfig(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tile = widget.tile;
    final bucket = widget.bucket;
    final sortedSaved = sortSavedPlayerLayoutPresets(widget.savedPresets);
    final rawBgStyle = tile.backgroundStyle;
    final effectiveBgStyle = rawBgStyle == 'translucent' ? 'blur' : rawBgStyle;
    final artFit = tile.config['artFit'] is String
        ? tile.config['artFit'] as String
        : 'contain';
    final lyricsAlign = tile.config['lyricsAlign'] is String
        ? tile.config['lyricsAlign'] as String
        : 'left';
    final karaokeEnabled = tile.config['karaoke'] != false;

    final validTargetIds = <String>[
      kLayoutSwitchBackTarget,
      ...kAllPlayerLayoutIds,
      for (final p in sortedSaved) p.id,
    ];
    final currentTarget = validTargetIds.contains(tile.targetLayoutId)
        ? tile.targetLayoutId
        : 'lyrics_focus';
    final isBackAction = currentTarget == kLayoutSwitchBackTarget;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
      children: [
        // Tile header
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: c.accentDim.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: Icon(tile.type.icon, size: 15, color: c.accent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tile.type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  Text(
                    '${tile.colSpan}×${tile.rowSpan} at (${tile.col}, ${tile.row})',
                    style: TextStyle(
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: c.dim,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Position & Size steppers
        _SectionLabel('Position & Size'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _GridStepper(
                label: 'W',
                value: tile.colSpan,
                min: tile.type.minColSpan,
                max: bucket.cols - tile.col,
                onChanged: (v) => widget.onUpdateGeometry(colSpan: v),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GridStepper(
                label: 'H',
                value: tile.rowSpan,
                min: tile.type.minRowSpan,
                max: bucket.rows - tile.row,
                onChanged: (v) => widget.onUpdateGeometry(rowSpan: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _GridStepper(
                label: 'Col',
                value: tile.col,
                min: 0,
                max: bucket.cols - tile.colSpan,
                onChanged: (v) => widget.onUpdateGeometry(col: v),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GridStepper(
                label: 'Row',
                value: tile.row,
                min: 0,
                max: bucket.rows - tile.rowSpan,
                onChanged: (v) => widget.onUpdateGeometry(row: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Background style & border
        _SectionLabel('Appearance'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final opt in const [
              ('default', 'Theme'),
              ('transparent', 'Transparent'),
              ('blur', 'Blur'),
              ('custom', 'Custom'),
            ])
              ChoiceChip(
                label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                selected: effectiveBgStyle == opt.$1,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (opt.$1 == 'default') {
                    _patchConfig(<String, dynamic>{
                      'bgStyle': null,
                      'bgColor': null,
                    });
                  } else if (opt.$1 == 'custom') {
                    final parsed = parseTileHexColor(_hexController.text);
                    _patchConfig(<String, dynamic>{
                      'bgStyle': 'custom',
                      'bgColor': parsed != null
                          ? _hexController.text.trim()
                          : '#1A1C22',
                    });
                  } else {
                    _patchConfig(<String, dynamic>{
                      'bgStyle': opt.$1,
                      'bgColor': null,
                    });
                  }
                },
              ),
          ],
        ),
        if (effectiveBgStyle == 'custom') ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hex in _swatchHexes)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    AppHaptics.selection();
                    _hexController.text = hex;
                    _patchConfig(<String, dynamic>{
                      'bgStyle': 'custom',
                      'bgColor': hex,
                    });
                  },
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: parseTileHexColor(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            (tile.customBgHex ?? '').toUpperCase() ==
                                hex.toUpperCase()
                            ? c.accent
                            : c.line,
                        width:
                            (tile.customBgHex ?? '').toUpperCase() ==
                                hex.toUpperCase()
                            ? 2
                            : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _hexController,
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              color: c.text,
            ),
            decoration: InputDecoration(
              labelText: 'Hex color (#RRGGBB)',
              isDense: true,
              filled: true,
              fillColor: c.bg,
              border: OutlineInputBorder(
                borderSide: BorderSide(color: c.line),
              ),
            ),
            onChanged: (val) {
              if (parseTileHexColor(val) != null) {
                _patchConfig(<String, dynamic>{
                  'bgStyle': 'custom',
                  'bgColor': val.trim(),
                });
              }
            },
          ),
        ],
        const SizedBox(height: 6),
        _CompactSwitchRow(
          label: 'Show border',
          value: tile.showBorder,
          onChanged: (v) =>
              _patchConfig(<String, dynamic>{'showBorder': v ? null : false}),
        ),

        // Display toggles
        const SizedBox(height: 10),
        _SectionLabel('Display'),
        const SizedBox(height: 2),
        _CompactSwitchRow(
          label: 'Show header',
          value: tile.showHeader,
          onChanged: (v) =>
              _patchConfig(<String, dynamic>{'showHeader': v ? null : false}),
        ),
        _CompactSwitchRow(
          label: 'Compact controls',
          value: tile.compactControls,
          onChanged: (v) => _patchConfig(<String, dynamic>{
            'compactControls': v ? true : null,
          }),
        ),
        _CompactSwitchRow(
          label: 'Compact rows',
          value: tile.compactRows,
          onChanged: (v) =>
              _patchConfig(<String, dynamic>{'compactRows': v ? true : null}),
        ),

        // Module-specific options
        if (tile.type == WorkspaceModuleType.artwork) ...[
          const SizedBox(height: 12),
          _SectionLabel('Artwork'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in const [
                ('below', 'Cover + Title'),
                ('overlay', 'Title Overlay'),
                ('hidden', 'Cover Only'),
                ('title_only', 'Title Only'),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.titleStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'titleStyle': opt.$1 == 'below' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          _SectionLabel('Artwork Fit'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in const [
                ('contain', 'Fit'),
                ('cover', 'Fill Tile'),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: artFit == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'artFit': opt.$1 == 'contain' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
        ],

        if (tile.type == WorkspaceModuleType.lyrics) ...[
          const SizedBox(height: 12),
          _SectionLabel('Lyrics'),
          const SizedBox(height: 2),
          _CompactSwitchRow(
            label: 'Lyrics-only mode',
            subtitle: 'Hide provider toolbar',
            value: tile.lyricsOnly,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'lyricsOnly': v ? true : null}),
          ),
          _CompactSwitchRow(
            label: 'Karaoke highlight',
            subtitle: 'Emphasize active line progression',
            value: karaokeEnabled,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'karaoke': v ? null : false}),
          ),
          const SizedBox(height: 6),
          _SectionLabel('Alignment'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in const [
                ('left', 'Left'),
                ('center', 'Center'),
                ('right', 'Right'),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: lyricsAlign == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'lyricsAlign': opt.$1 == 'left' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
        ],

        if (tile.type == WorkspaceModuleType.layoutSwitch) ...[
          const SizedBox(height: 12),
          _SectionLabel('Button Action'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text(
                  'Switch Layout',
                  style: TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: !isBackAction,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (isBackAction) {
                    final fallback = sortedSaved.isNotEmpty
                        ? sortedSaved.first.id
                        : 'lyrics_focus';
                    _patchConfig(<String, dynamic>{
                      'targetLayout': fallback,
                      'backSteps': null,
                    });
                  }
                },
              ),
              ChoiceChip(
                label: const Text('Go Back', style: TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                selected: isBackAction,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (!isBackAction) {
                    _patchConfig(<String, dynamic>{
                      'targetLayout': kLayoutSwitchBackTarget,
                      if (tile.buttonIcon == 'layers') 'buttonIcon': 'back',
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!isBackAction) ...[
            DropdownButtonFormField<String>(
              initialValue: currentTarget,
              isExpanded: true,
              dropdownColor: c.elevated,
              style: TextStyle(fontSize: 12, color: c.text),
              decoration: InputDecoration(
                labelText: 'Target layout',
                isDense: true,
                filled: true,
                fillColor: c.bg,
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: c.line),
                ),
              ),
              items: [
                for (final saved in sortedSaved)
                  DropdownMenuItem<String>(
                    value: saved.id,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            saved.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: isSubLayoutName(saved.name)
                                ? TextStyle(color: c.dim)
                                : null,
                          ),
                        ),
                        if (isSubLayoutName(saved.name))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: c.bg,
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: c.line),
                            ),
                            child: Text(
                              'SUB',
                              style: TextStyle(fontSize: 9, color: c.dim),
                            ),
                          ),
                      ],
                    ),
                  ),
                for (final id in kAllPlayerLayoutIds)
                  if (id != WorkspacePreset.custom.id)
                    DropdownMenuItem<String>(
                      value: id,
                      child: Text(playerLayoutLabel(id)),
                    ),
              ],
              onChanged: (v) {
                if (v != null) {
                  _patchConfig(<String, dynamic>{
                    'targetLayout': v,
                    'backSteps': null,
                  });
                }
              },
            ),
          ] else ...[
            _SectionLabel('Back Steps'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final opt in const [
                  (1, 'Back 1'),
                  (2, 'Back 2'),
                  (3, 'Back 3'),
                  (0, 'Primary'),
                ])
                  ChoiceChip(
                    label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                    selected: tile.backSteps == opt.$1,
                    onSelected: (_) {
                      AppHaptics.selection();
                      _patchConfig(<String, dynamic>{
                        'targetLayout': kLayoutSwitchBackTarget,
                        'backSteps': opt.$1 == 1 ? null : opt.$1,
                      });
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          _SectionLabel('Button Icon'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in kLayoutButtonIcons.entries)
                ChoiceChip(
                  label: Icon(
                    entry.value,
                    size: 14,
                    color: tile.buttonIcon == entry.key ? c.onAccent : c.text,
                  ),
                  visualDensity: VisualDensity.compact,
                  selected: tile.buttonIcon == entry.key,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'buttonIcon': entry.key == 'layers' ? null : entry.key,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _buttonLabelController,
            style: TextStyle(fontSize: 12, color: c.text),
            decoration: InputDecoration(
              labelText: 'Button label (optional)',
              hintText: isBackAction
                  ? (tile.backSteps <= 0
                        ? 'Home'
                        : tile.backSteps == 1
                        ? 'Back'
                        : 'Back ${tile.backSteps}')
                  : playerLayoutLabel(currentTarget, savedPresets: sortedSaved),
              isDense: true,
              filled: true,
              fillColor: c.bg,
              border: OutlineInputBorder(
                borderSide: BorderSide(color: c.line),
              ),
            ),
            onChanged: (val) {
              final trimmed = val.trim();
              _patchConfig(<String, dynamic>{
                'buttonLabel': trimmed.isEmpty ? null : trimmed,
              });
            },
          ),
        ],

        // Tile actions
        const SizedBox(height: 16),
        Divider(height: 1, color: c.line),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: c.line),
                  foregroundColor: c.text,
                ),
                onPressed: widget.onDuplicateTile,
                icon: const Icon(LucideIcons.copy, size: 13),
                label: const Text('Duplicate', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: c.err.withValues(alpha: 0.5)),
                  foregroundColor: c.err,
                ),
                onPressed: widget.onDeleteTile,
                icon: const Icon(LucideIcons.trash2, size: 13),
                label: const Text('Delete', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Non-blocking mobile bottom sheet for inspecting the selected tile live while
/// keeping the layout canvas visible above.
Future<void> showMobileTileInspectorSheet({
  required BuildContext context,
  required ValueNotifier<WorkspaceTile?> tileNotifier,
  required WorkspaceAspectBucket bucket,
  required List<SavedPlayerLayoutPreset> savedPresets,
  required void Function({int? col, int? row, int? colSpan, int? rowSpan})
  onUpdateGeometry,
  required ValueChanged<Map<String, dynamic>> onUpdateConfig,
  required VoidCallback onDuplicateTile,
  required VoidCallback onDeleteTile,
}) {
  return showModalBottomSheet<void>(
    context: context,
    barrierColor: Colors.black26,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.elevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
    ),
    builder: (sheetCtx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.85,
      builder: (ctx, scrollController) {
        final c = ctx.colors;
        return ValueListenableBuilder<WorkspaceTile?>(
          valueListenable: tileNotifier,
          builder: (ctx, tile, _) {
            if (tile == null) {
              return SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    'Tile removed',
                    style: TextStyle(fontSize: 13, color: c.dim),
                  ),
                ),
              );
            }
            return Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: LayoutTileInspectorContent(
                    bucket: bucket,
                    tile: tile,
                    savedPresets: savedPresets,
                    scrollController: scrollController,
                    onUpdateGeometry: onUpdateGeometry,
                    onUpdateConfig: onUpdateConfig,
                    onDuplicateTile: onDuplicateTile,
                    onDeleteTile: () {
                      onDeleteTile();
                      Navigator.of(sheetCtx).pop();
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}

/// Non-blocking mobile bottom sheet for adding modules to the current bucket.
Future<void> showMobileModulePaletteSheet({
  required BuildContext context,
  required ValueChanged<WorkspaceModuleType> onAddModule,
}) {
  return showModalBottomSheet<void>(
    context: context,
    barrierColor: Colors.black26,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.elevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
    ),
    builder: (sheetCtx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.52,
      minChildSize: 0.32,
      maxChildSize: 0.82,
      builder: (ctx, scrollController) {
        final c = ctx.colors;
        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: c.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Row(
                children: [
                  Icon(LucideIcons.layoutGrid, size: 15, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Add Module',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutModulePaletteContent(
                scrollController: scrollController,
                onAddModule: (type) {
                  onAddModule(type);
                  Navigator.of(sheetCtx).pop();
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: context.colors.dim,
      ),
    );
  }
}

class _GridStepper extends StatelessWidget {
  const _GridStepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canDec = value > min;
    final canInc = value < max;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: c.dim,
            ),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: canDec
                ? () {
                    AppHaptics.selection();
                    onChanged(value - 1);
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                LucideIcons.minus,
                size: 13,
                color: canDec ? c.text : c.faint,
              ),
            ),
          ),
          SizedBox(
            width: 24,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: c.text,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: canInc
                ? () {
                    AppHaptics.selection();
                    onChanged(value + 1);
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                LucideIcons.plus,
                size: 13,
                color: canInc ? c.text : c.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactSwitchRow extends StatelessWidget {
  const _CompactSwitchRow({
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        AppHaptics.selection();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 12, color: c.text),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: 10, color: c.dim),
                    ),
                ],
              ),
            ),
            Transform.scale(
              scale: 0.78,
              alignment: Alignment.centerRight,
              child: Switch(
                value: value,
                onChanged: (v) {
                  AppHaptics.selection();
                  onChanged(v);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
