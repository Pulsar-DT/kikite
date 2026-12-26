import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import 'workspace_layout.dart';
import 'workspace_tile_clipboard.dart';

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
  WorkspaceAspectBucket.portrait => 'Portrait',
  WorkspaceAspectBucket.landscape => 'Landscape',
};

/// Localized short name for each [WorkspaceAspectBucket] in the editor.
String editorBucketShortLocalizedLabel(
  AppLocalizations l10n,
  WorkspaceAspectBucket bucket,
) => bucket.localizedLabel(l10n);

/// Icon representing each [WorkspaceAspectBucket] in the editor.
IconData editorBucketIcon(WorkspaceAspectBucket bucket) => switch (bucket) {
  WorkspaceAspectBucket.portrait => LucideIcons.smartphone,
  WorkspaceAspectBucket.landscape => LucideIcons.monitor,
};

/// Canonical reference viewport size used when previewing a bucket whose aspect
/// ratio differs from the current window.
Size editorBucketReferenceSize(WorkspaceAspectBucket bucket) =>
    switch (bucket) {
      WorkspaceAspectBucket.portrait => const Size(390, 694),
      WorkspaceAspectBucket.landscape => const Size(1280, 720),
    };

/// Active tab in the desktop right-hand editor panel (`colors` renders the
/// Canvas & Theme tab).
enum LayoutEditorPanelTab { inspector, modules, colors }

/// Collapsible 300px desktop side panel switching between the live Tile
/// Inspector, the Add Module palette, and Canvas & Theme settings.
class LayoutEditorSidePanel extends StatelessWidget {
  const LayoutEditorSidePanel({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.onCollapse,
    required this.bucket,
    required this.currentBucketLayout,
    required this.selectedTile,
    required this.savedPresets,
    required this.style,
    required this.onUpdateStyle,
    required this.onUpdateBucketAspectRatio,
    this.onUpdateAllowOverlap,
    this.onUpdateGridScale,
    required this.onUpdateGeometry,
    this.onUpdateLayer,
    required this.onUpdateConfig,
    required this.onAddModule,
    this.onCopyTile,
    this.onCutTile,
    this.onPasteTile,
    this.onPasteStyle,
    required this.onDuplicateTile,
    required this.onDeleteTile,
  });

  final LayoutEditorPanelTab activeTab;
  final ValueChanged<LayoutEditorPanelTab> onSelectTab;
  final VoidCallback onCollapse;
  final WorkspaceAspectBucket bucket;
  final WorkspaceBucketLayout currentBucketLayout;
  final WorkspaceTile? selectedTile;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final WorkspaceStyleConfig style;
  final ValueChanged<WorkspaceStyleConfig> onUpdateStyle;
  final void Function(int? width, int? height) onUpdateBucketAspectRatio;
  final ValueChanged<bool>? onUpdateAllowOverlap;
  final ValueChanged<int>? onUpdateGridScale;
  final void Function({int? col, int? row, int? colSpan, int? rowSpan})
  onUpdateGeometry;
  final void Function({bool toFront, bool toBack, int delta})? onUpdateLayer;
  final ValueChanged<Map<String, dynamic>> onUpdateConfig;
  final ValueChanged<WorkspaceModuleType> onAddModule;
  final VoidCallback? onCopyTile;
  final VoidCallback? onCutTile;
  final VoidCallback? onPasteTile;
  final VoidCallback? onPasteStyle;
  final VoidCallback onDuplicateTile;
  final VoidCallback onDeleteTile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
                          label: l10n.wsTileTab,
                          icon: LucideIcons.slidersHorizontal,
                          selected: activeTab == LayoutEditorPanelTab.inspector,
                          onTap: () =>
                              onSelectTab(LayoutEditorPanelTab.inspector),
                        ),
                        _PanelTabPill(
                          label: l10n.commonAdd,
                          icon: LucideIcons.plus,
                          selected: activeTab == LayoutEditorPanelTab.modules,
                          onTap: () =>
                              onSelectTab(LayoutEditorPanelTab.modules),
                        ),
                        _PanelTabPill(
                          label: l10n.wsCanvasTab,
                          icon: LucideIcons.layoutGrid,
                          selected: activeTab == LayoutEditorPanelTab.colors,
                          onTap: () => onSelectTab(LayoutEditorPanelTab.colors),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: l10n.wsHidePanel,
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
            child: switch (activeTab) {
              LayoutEditorPanelTab.inspector =>
                selectedTile == null
                    ? _EmptyInspectorPlaceholder(
                        onBrowseModules: () =>
                            onSelectTab(LayoutEditorPanelTab.modules),
                        onPasteTile: onPasteTile,
                      )
                    : LayoutTileInspectorContent(
                        bucket: bucket,
                        currentBucketLayout: currentBucketLayout,
                        tile: selectedTile!,
                        savedPresets: savedPresets,
                        onUpdateGeometry: onUpdateGeometry,
                        onUpdateLayer: onUpdateLayer,
                        onUpdateConfig: onUpdateConfig,
                        onCopyTile: onCopyTile,
                        onCutTile: onCutTile,
                        onPasteTile: onPasteTile,
                        onPasteStyle: onPasteStyle,
                        onDuplicateTile: onDuplicateTile,
                        onDeleteTile: onDeleteTile,
                      ),
              LayoutEditorPanelTab.modules => LayoutModulePaletteContent(
                onAddModule: onAddModule,
              ),
              LayoutEditorPanelTab.colors => LayoutStyleInspectorContent(
                bucket: bucket,
                bucketLayout: currentBucketLayout,
                style: style,
                onUpdateStyle: onUpdateStyle,
                onUpdateBucketAspectRatio: onUpdateBucketAspectRatio,
                onUpdateAllowOverlap: onUpdateAllowOverlap,
                onUpdateGridScale: onUpdateGridScale,
              ),
            },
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
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: selected ? c.accent : c.dim),
                const SizedBox(width: 3),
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
  const _EmptyInspectorPlaceholder({
    required this.onBrowseModules,
    this.onPasteTile,
  });

  final VoidCallback onBrowseModules;
  final VoidCallback? onPasteTile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
              l10n.wsNoTileSelected,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.wsNoTileSelectedHint,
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
              label: Text(l10n.wsAddModule, style: const TextStyle(fontSize: 12)),
            ),
            if (onPasteTile != null)
              ValueListenableBuilder<WorkspaceTileClipboardEntry?>(
                valueListenable: WorkspaceTileClipboard.instance.current,
                builder: (ctx, clipEntry, _) {
                  if (clipEntry == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FilledButton.tonalIcon(
                      key: const Key('empty-inspector-paste-button'),
                      onPressed: onPasteTile,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(LucideIcons.clipboardPaste, size: 14),
                      label: Text(
                        l10n.wsPasteTileNamed(
                          clipEntry.tile.type.localizedLabel(l10n),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Scrollable, categorized module palette used in the desktop side panel and
/// mobile sheet.
class LayoutModulePaletteContent extends StatefulWidget {
  const LayoutModulePaletteContent({
    super.key,
    required this.onAddModule,
    this.scrollController,
  });

  final ValueChanged<WorkspaceModuleType> onAddModule;
  final ScrollController? scrollController;

  @override
  State<LayoutModulePaletteContent> createState() =>
      _LayoutModulePaletteContentState();
}

class _LayoutModulePaletteContentState
    extends State<LayoutModulePaletteContent> {
  final Set<WorkspaceModuleCategory> _collapsed = <WorkspaceModuleCategory>{};

  static String _categoryTitle(
    AppLocalizations l10n,
    WorkspaceModuleCategory category,
  ) => switch (category) {
    WorkspaceModuleCategory.media => l10n.wsPaletteMediaVisuals,
    WorkspaceModuleCategory.info => l10n.wsPaletteTrackInfoSpecs,
    WorkspaceModuleCategory.controls => l10n.wsPalettePlaybackControls,
    WorkspaceModuleCategory.actions => l10n.wsPaletteActionsButtons,
    WorkspaceModuleCategory.panels => l10n.wsCategoryPanels,
  };

  static IconData _categoryIcon(WorkspaceModuleCategory category) =>
      switch (category) {
        WorkspaceModuleCategory.media => LucideIcons.disc3,
        WorkspaceModuleCategory.info => LucideIcons.info,
        WorkspaceModuleCategory.controls => LucideIcons.play,
        WorkspaceModuleCategory.actions => LucideIcons.sparkles,
        WorkspaceModuleCategory.panels => LucideIcons.layoutPanelLeft,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
      children: [
        for (final category in WorkspaceModuleCategory.values) ...[
          Builder(
            builder: (context) {
              final items = WorkspaceModuleType.values
                  .where((t) => t.category == category)
                  .toList(growable: false);
              if (items.isEmpty) return const SizedBox.shrink();
              final isCollapsed = _collapsed.contains(category);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    key: Key('module-palette-category-${category.name}'),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    onTap: () {
                      AppHaptics.selection();
                      setState(() {
                        if (isCollapsed) {
                          _collapsed.remove(category);
                        } else {
                          _collapsed.add(category);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _categoryIcon(category),
                            size: 12,
                            color: c.accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _categoryTitle(l10n, category).toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: c.dim,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: c.bg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: c.line),
                            ),
                            child: Text(
                              '${items.length}',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: c.dim,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            isCollapsed
                                ? LucideIcons.chevronRight
                                : LucideIcons.chevronDown,
                            size: 13,
                            color: c.dim,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isCollapsed) ...[
                    const SizedBox(height: 2),
                    for (final type in items) ...[
                      Material(
                        color: c.elevated,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        child: InkWell(
                          key: Key('module-palette-item-${type.name}'),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                          onTap: () {
                            AppHaptics.light();
                            widget.onAddModule(type);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusSm,
                              ),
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
                                  child: Icon(
                                    type.icon,
                                    size: 15,
                                    color: c.accent,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        type.localizedLabel(l10n),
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
                                        l10n.wsModuleSizeSpec(
                                          type.defaultColSpan,
                                          type.defaultRowSpan,
                                          type.minColSpan,
                                          type.minRowSpan,
                                        ),
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: c.dim,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  LucideIcons.plus,
                                  size: 15,
                                  color: c.accent,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ],
                  const SizedBox(height: 6),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

/// Live tile property inspector used in both desktop side panel and mobile
/// non-blocking bottom sheet. Every change applies immediately to the draft.
class LayoutTileInspectorContent extends StatefulWidget {
  const LayoutTileInspectorContent({
    super.key,
    required this.bucket,
    required this.currentBucketLayout,
    required this.tile,
    required this.savedPresets,
    required this.onUpdateGeometry,
    this.onUpdateLayer,
    required this.onUpdateConfig,
    this.onCopyTile,
    this.onCutTile,
    this.onPasteTile,
    this.onPasteStyle,
    required this.onDuplicateTile,
    required this.onDeleteTile,
    this.scrollController,
  });

  final WorkspaceAspectBucket bucket;
  final WorkspaceBucketLayout currentBucketLayout;
  final WorkspaceTile tile;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final void Function({int? col, int? row, int? colSpan, int? rowSpan})
  onUpdateGeometry;
  final void Function({bool toFront, bool toBack, int delta})? onUpdateLayer;
  final ValueChanged<Map<String, dynamic>> onUpdateConfig;
  final VoidCallback? onCopyTile;
  final VoidCallback? onCutTile;
  final VoidCallback? onPasteTile;
  final VoidCallback? onPasteStyle;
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

  static const List<String> _fgSwatchHexes = <String>[
    '#F8F9FA',
    '#E2E8F0',
    '#FDE68A',
    '#A7F3D0',
    '#121318',
    '#94A3B8',
  ];

  static const List<String> _accentSwatchHexes = <String>[
    '#2DD4BF',
    '#60A5FA',
    '#A78BFA',
    '#F472B6',
    '#FB923C',
    '#4ADE80',
  ];

  static const List<String> _borderSwatchHexes = <String>[
    '#FFFFFF',
    '#2DD4BF',
    '#60A5FA',
    '#A78BFA',
    '#3F3F46',
    '#18181B',
  ];

  static const Set<WorkspaceModuleType> _headerModules = <WorkspaceModuleType>{
    WorkspaceModuleType.queue,
    WorkspaceModuleType.lyrics,
    WorkspaceModuleType.visualizer,
    WorkspaceModuleType.equalizer,
    WorkspaceModuleType.audioSpecs,
    WorkspaceModuleType.sessions,
    WorkspaceModuleType.albumTracklist,
    WorkspaceModuleType.signalPath,
  };

  static const Set<WorkspaceModuleType> _compactControlModules =
      <WorkspaceModuleType>{
        WorkspaceModuleType.transport,
        WorkspaceModuleType.playbackButtons,
        WorkspaceModuleType.equalizer,
        WorkspaceModuleType.actionBar,
      };

  static const Set<WorkspaceModuleType> _compactRowModules =
      <WorkspaceModuleType>{
        WorkspaceModuleType.audioSpecs,
        WorkspaceModuleType.library,
        WorkspaceModuleType.albumTracklist,
      };

  late final TextEditingController _hexController;
  late final TextEditingController _lyricsBgHexController;
  late final TextEditingController _buttonLabelController;
  late final TextEditingController _headerSubtitleController;
  bool _colorsExpanded = false;
  int? _editingActionIconIndex;
  bool _showAddActionPicker = false;

  @override
  void initState() {
    super.initState();
    _hexController = TextEditingController(
      text: widget.tile.customBgHex ?? '#1A1C22',
    );
    _lyricsBgHexController = TextEditingController(
      text: widget.tile.lyricsCustomBgHex ?? '#1A1C22',
    );
    _buttonLabelController = TextEditingController(
      text: widget.tile.buttonLabel,
    );
    _headerSubtitleController = TextEditingController(
      text: widget.tile.headerSubtitle,
    );
    _colorsExpanded = _hasAnyColorOverride(widget.tile);
  }

  static bool _hasAnyColorOverride(WorkspaceTile tile) =>
      tile.fgColorHex != null ||
      tile.accentColorHex != null ||
      tile.iconColorHex != null ||
      tile.borderColorHex != null;

  @override
  void didUpdateWidget(covariant LayoutTileInspectorContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tile.id != widget.tile.id) {
      _hexController.text = widget.tile.customBgHex ?? '#1A1C22';
      _lyricsBgHexController.text = widget.tile.lyricsCustomBgHex ?? '#1A1C22';
      _buttonLabelController.text = widget.tile.buttonLabel;
      _headerSubtitleController.text = widget.tile.headerSubtitle;
      _colorsExpanded = _hasAnyColorOverride(widget.tile);
      _editingActionIconIndex = null;
      _showAddActionPicker = false;
    } else if (oldWidget.tile.headerSubtitle != widget.tile.headerSubtitle &&
        _headerSubtitleController.text.trim() != widget.tile.headerSubtitle) {
      _headerSubtitleController.text = widget.tile.headerSubtitle;
    }
  }

  @override
  void dispose() {
    _hexController.dispose();
    _lyricsBgHexController.dispose();
    _buttonLabelController.dispose();
    _headerSubtitleController.dispose();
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
    final l10n = context.l10n;
    final c = context.colors;
    final tile = widget.tile;
    final bucket = widget.bucket;
    final currentBucketLayout = widget.currentBucketLayout;
    final sortedSaved = sortSavedPlayerLayoutPresets(widget.savedPresets);
    final matchingSaved = sortedSaved
        .where(
          (p) => p.layoutFor(bucket).hasSameAspectAs(
            currentBucketLayout,
            bucket,
          ),
        )
        .toList(growable: false);
    final rawBgStyle = tile.backgroundStyle;
    final effectiveBgStyle = rawBgStyle == 'translucent' ? 'blur' : rawBgStyle;
    final artFit = tile.config['artFit'] is String
        ? tile.config['artFit'] as String
        : 'contain';
    final lyricsStyle = tile.lyricsStyle;
    final lyricsAlign = tile.lyricsAlign;
    final karaokeEnabled = tile.karaoke;
    final lyricsScale = tile.lyricsScale;
    final lyricsEdgeFade = tile.lyricsEdgeFade;
    final lyricsTapAction = tile.lyricsTapAction;

    final validSwitchTargets = <String>[
      for (final p in matchingSaved) p.id,
    ];
    final isBackAction = tile.targetLayoutId == kLayoutSwitchBackTarget;
    final dropdownTarget = validSwitchTargets.contains(tile.targetLayoutId)
        ? tile.targetLayoutId
        : (validSwitchTargets.isNotEmpty ? validSwitchTargets.first : null);
    final currentTarget = isBackAction
        ? kLayoutSwitchBackTarget
        : (dropdownTarget ?? tile.targetLayoutId);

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
                    tile.type.localizedLabel(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  Text(
                    l10n.wsTileCoordsSummary(
                      tile.colSpan,
                      tile.rowSpan,
                      tile.col,
                      tile.row,
                    ),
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
        _SectionLabel(l10n.wsPositionAndSize),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _GridStepper(
                label: l10n.wsDimWidthShort,
                value: tile.colSpan,
                min: tile.type.minColSpan,
                max: bucket.cols - tile.col,
                onChanged: (v) => widget.onUpdateGeometry(colSpan: v),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GridStepper(
                label: l10n.wsDimHeightShort,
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
                label: l10n.wsDimColShort,
                value: tile.col,
                min: 0,
                max: bucket.cols - tile.colSpan,
                onChanged: (v) => widget.onUpdateGeometry(col: v),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GridStepper(
                label: l10n.wsDimRowShort,
                value: tile.row,
                min: 0,
                max: bucket.rows - tile.rowSpan,
                onChanged: (v) => widget.onUpdateGeometry(row: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Layer & Framing (Z-order, Full bleed, Opacity, Corner radius)
        _SectionLabel(l10n.wsLayerAndFraming),
        const SizedBox(height: 6),
        Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(color: c.line),
          ),
          child: Row(
            children: [
              Text(
                l10n.wsLayerLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: c.dim,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: c.elevated,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c.line),
                ),
                child: Text(
                  l10n.wsZIndexValue(tile.zIndex),
                  key: const Key('tile-z-index-readout'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: c.text,
                  ),
                ),
              ),
              const Spacer(),
              _LayerIconButton(
                key: const Key('tile-layer-back'),
                icon: LucideIcons.arrowDownToLine,
                tooltip: l10n.wsSendToBack,
                onTap: () => widget.onUpdateLayer?.call(toBack: true),
              ),
              _LayerIconButton(
                key: const Key('tile-layer-down'),
                icon: LucideIcons.arrowDown,
                tooltip: l10n.wsBackward,
                onTap: () => widget.onUpdateLayer?.call(delta: -1),
              ),
              _LayerIconButton(
                key: const Key('tile-layer-up'),
                icon: LucideIcons.arrowUp,
                tooltip: l10n.navForward,
                onTap: () => widget.onUpdateLayer?.call(delta: 1),
              ),
              _LayerIconButton(
                key: const Key('tile-layer-front'),
                icon: LucideIcons.arrowUpToLine,
                tooltip: l10n.wsBringToFront,
                onTap: () => widget.onUpdateLayer?.call(toFront: true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        _CompactSwitchRow(
          key: const Key('tile-bleed-switch'),
          label: l10n.wsFullBleed,
          subtitle: l10n.wsFullBleedSubtitle,
          value: tile.bleed,
          onChanged: (v) =>
              _patchConfig(<String, dynamic>{'bleed': v ? true : null}),
        ),
        const SizedBox(height: 4),
        _CompactSliderRow(
          sliderKey: const Key('tile-opacity-slider'),
          label: l10n.wsTileOpacity,
          valueLabel: '${(tile.tileOpacity * 100).round()}%',
          value: tile.tileOpacity.clamp(0.1, 1.0),
          min: 0.1,
          max: 1.0,
          divisions: 18,
          onChanged: (v) => _patchConfig(<String, dynamic>{
            'opacity': (v - 1.0).abs() < 0.005
                ? null
                : double.parse(v.toStringAsFixed(2)),
          }),
        ),
        if (!tile.bleed) ...[
          const SizedBox(height: 2),
          _CompactSliderRow(
            sliderKey: const Key('tile-radius-slider'),
            label: l10n.wsCornerRadius,
            valueLabel: tile.tileRadiusOverride == null
                ? l10n.eqPreset
                : l10n.wsPxValue('${tile.tileRadiusOverride!.round()}'),
            value: (tile.tileRadiusOverride ?? 0.0).clamp(0.0, 24.0),
            min: 0.0,
            max: 24.0,
            divisions: 12,
            trailingAction: tile.tileRadiusOverride != null
                ? InkWell(
                    key: const Key('tile-radius-reset'),
                    borderRadius: BorderRadius.circular(4),
                    onTap: () {
                      AppHaptics.selection();
                      _patchConfig(<String, dynamic>{'radius': null});
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      child: Text(
                        l10n.commonAuto,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                    ),
                  )
                : null,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'radius': double.parse(v.toStringAsFixed(1)),
            }),
          ),
        ],
        const SizedBox(height: 14),

        // Background style & border
        _SectionLabel(l10n.settingsCategoryAppearance),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final opt in [
              ('default', l10n.settingsTheme),
              ('transparent', l10n.wsStyleTransparent),
              ('blur', l10n.ambienceBlur),
              ('custom', l10n.wsPresetCustom),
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
              labelText: l10n.wsHexColorHint,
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
          label: l10n.wsShowBorder,
          value: tile.showBorder,
          onChanged: (v) =>
              _patchConfig(<String, dynamic>{'showBorder': v ? null : false}),
        ),

        // Universal per-tile color overrides (collapsible)
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(color: c.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: const Key('tile-colors-toggle'),
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                onTap: () {
                  AppHaptics.selection();
                  setState(() => _colorsExpanded = !_colorsExpanded);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.palette, size: 12, color: c.accent),
                      const SizedBox(width: 6),
                      Text(
                        l10n.wsColorsSection,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      const Spacer(),
                      for (final hex in [
                        tile.fgColorHex,
                        tile.accentColorHex,
                        tile.iconColorHex,
                        tile.borderColorHex,
                      ])
                        if (parseTileHexColor(hex) != null)
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: parseTileHexColor(hex),
                              shape: BoxShape.circle,
                              border: Border.all(color: c.line, width: 0.8),
                            ),
                          ),
                      Icon(
                        _colorsExpanded
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight,
                        size: 13,
                        color: c.dim,
                      ),
                    ],
                  ),
                ),
              ),
              if (_colorsExpanded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Divider(height: 1, color: c.line),
                      const SizedBox(height: 8),
                      _TileColorOverrideEditor(
                        fieldKey: const Key('tile-color-fg'),
                        label: l10n.wsColorForegroundText,
                        currentHex: tile.fgColorHex,
                        swatches: _fgSwatchHexes,
                        onChanged: (hex) =>
                            _patchConfig(<String, dynamic>{'fgColor': hex}),
                      ),
                      const SizedBox(height: 10),
                      _TileColorOverrideEditor(
                        fieldKey: const Key('tile-color-accent'),
                        label: l10n.wsColorAccent,
                        currentHex: tile.accentColorHex,
                        swatches: _accentSwatchHexes,
                        onChanged: (hex) =>
                            _patchConfig(<String, dynamic>{'accentColor': hex}),
                      ),
                      const SizedBox(height: 10),
                      _TileColorOverrideEditor(
                        fieldKey: const Key('tile-color-icon'),
                        label: l10n.wsColorIcon,
                        currentHex: tile.iconColorHex,
                        swatches: _fgSwatchHexes,
                        onChanged: (hex) =>
                            _patchConfig(<String, dynamic>{'iconColor': hex}),
                      ),
                      const SizedBox(height: 10),
                      _TileColorOverrideEditor(
                        fieldKey: const Key('tile-color-border'),
                        label: l10n.wsColorBorder,
                        currentHex: tile.borderColorHex,
                        swatches: _borderSwatchHexes,
                        onChanged: (hex) =>
                            _patchConfig(<String, dynamic>{'borderColor': hex}),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // Context-aware Display toggles
        if (_headerModules.contains(tile.type) ||
            _compactControlModules.contains(tile.type) ||
            _compactRowModules.contains(tile.type) ||
            tile.type == WorkspaceModuleType.queue ||
            tile.type == WorkspaceModuleType.upNextPreview) ...[
          const SizedBox(height: 10),
          _SectionLabel(l10n.wsDisplaySection),
          const SizedBox(height: 2),
          if (tile.type == WorkspaceModuleType.upNextPreview) ...[
            _CompactSwitchRow(
              key: const Key('tile-upnext-near-end-switch'),
              label: l10n.wsNearEndOnly,
              subtitle: l10n.wsNearEndOnlySubtitle,
              value: tile.onlyShowNearEnd,
              onChanged: (v) => _patchConfig(<String, dynamic>{
                'onlyShowNearEnd': v ? true : null,
              }),
            ),
            if (tile.onlyShowNearEnd) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.wsShowInLast,
                    style: TextStyle(fontSize: 11, color: c.dim),
                  ),
                  Text(
                    l10n.wsSecondsShort(tile.nearEndSeconds),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 12,
                  ),
                ),
                child: Slider(
                  key: const Key('tile-upnext-near-end-slider'),
                  value: tile.nearEndSeconds.clamp(5, 90).toDouble(),
                  min: 5,
                  max: 90,
                  divisions: 17,
                  onChanged: (v) => _patchConfig(<String, dynamic>{
                    'nearEndSeconds': v.round() == 30 ? null : v.round(),
                  }),
                ),
              ),
            ],
          ],
          if (_headerModules.contains(tile.type))
            _CompactSwitchRow(
              key: const Key('tile-show-header-switch'),
              label: l10n.wsShowHeader,
              value: tile.showHeader,
              onChanged: (v) => _patchConfig(<String, dynamic>{
                'showHeader': v ? null : false,
              }),
            ),
          if (_compactControlModules.contains(tile.type))
            _CompactSwitchRow(
              key: const Key('tile-compact-controls-switch'),
              label: l10n.wsCompactControls,
              value: tile.compactControls,
              onChanged: (v) => _patchConfig(<String, dynamic>{
                'compactControls': v ? true : null,
              }),
            ),
          if (_compactRowModules.contains(tile.type))
            _CompactSwitchRow(
              key: const Key('tile-compact-rows-switch'),
              label: l10n.wsCompactRows,
              value: tile.compactRows,
              onChanged: (v) => _patchConfig(<String, dynamic>{
                'compactRows': v ? true : null,
              }),
            ),
          if (tile.type == WorkspaceModuleType.queue) ...[
            const SizedBox(height: 6),
            Text(
              l10n.wsRowLayout,
              style: TextStyle(fontSize: 11, color: c.dim),
            ),
            const SizedBox(height: 5),
            SegmentedButton<String>(
              key: const Key('tile-queue-density-segmented'),
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 6),
                ),
                textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11)),
              ),
              segments: [
                ButtonSegment<String>(
                  value: 'expanded',
                  label: Text(l10n.wsRowLayoutExpanded),
                ),
                ButtonSegment<String>(
                  value: 'compact',
                  label: Text(l10n.wsRowLayoutCompact),
                ),
                ButtonSegment<String>(
                  value: 'minimal',
                  label: Text(l10n.wsPresetMinimal),
                ),
              ],
              selected: <String>{tile.queueDensity},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) {
                  AppHaptics.selection();
                  final next = sel.first;
                  _patchConfig(<String, dynamic>{
                    'queueDensity': next == 'expanded' ? null : next,
                    'compactRows': next == 'minimal' ? true : null,
                  });
                }
              },
            ),
            const SizedBox(height: 6),
            _CompactSwitchRow(
              key: const Key('tile-collapsible-panel-switch'),
              label: l10n.wsCollapsibleSidePanel,
              subtitle: l10n.wsCollapsibleSidePanelSubtitle,
              value: tile.collapsiblePanel,
              onChanged: (v) => _patchConfig(<String, dynamic>{
                'collapsiblePanel': v ? true : null,
              }),
            ),
          ],
        ],

        // Module-specific options
        if (tile.type == WorkspaceModuleType.artwork) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsArtworkSection),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('below', l10n.wsArtworkCoverTitle),
                ('overlay', l10n.wsArtworkTitleOverlay),
                ('hidden', l10n.wsArtworkCoverOnly),
                ('title_only', l10n.wsArtworkTitleOnly),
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
          _SectionLabel(l10n.wsArtworkFit),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('contain', l10n.wsArtworkFitContain),
                ('cover', l10n.wsArtworkFitFill),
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
          const SizedBox(height: 8),
          _SectionLabel(l10n.wsArtworkShape),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('rounded', l10n.wsShapeRounded),
                ('square', l10n.wsShapeSquare),
                ('circle', l10n.wsShapeCircle),
                ('vinyl', l10n.wsShapeVinyl),
              ])
                ChoiceChip(
                  key: Key('tile-art-shape-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.artShape == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'artShape': opt.$1 == 'rounded' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          _SectionLabel(l10n.wsEdgeFadeTitle),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('none', l10n.commonNone),
                ('bottom', l10n.wsEdgeFadeBottom),
                ('radial', l10n.wsEdgeFadeRadial),
              ])
                ChoiceChip(
                  key: Key('tile-art-fade-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.artEdgeFade == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'artEdgeFade': opt.$1 == 'none' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          _CompactSwitchRow(
            key: const Key('tile-art-shadow-switch'),
            label: l10n.wsElevatedShadow,
            subtitle: l10n.wsElevatedShadowSubtitle,
            value: tile.elevatedShadow,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'shadow': v ? true : null}),
          ),
        ],

        if (tile.type == WorkspaceModuleType.trackInfo) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleTrackInfo),
          const SizedBox(height: 6),
          Text(l10n.wsAlignment, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('left', l10n.wsAlignLeft),
                ('center', l10n.wsAlignCenter),
                ('right', l10n.wsAlignRight),
              ])
                ChoiceChip(
                  key: Key('tile-info-align-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.infoAlign == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'infoAlign': opt.$1 == 'left' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          _CompactSliderRow(
            sliderKey: const Key('tile-info-scale-slider'),
            label: l10n.wsTextScale,
            valueLabel: '${tile.infoScale.toStringAsFixed(2)}×',
            value: tile.infoScale.clamp(0.7, 1.6),
            min: 0.7,
            max: 1.6,
            divisions: 18,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'infoScale': (v - 1.0).abs() < 0.01
                  ? null
                  : double.parse(v.toStringAsFixed(2)),
            }),
          ),
          _CompactSwitchRow(
            label: l10n.wsShowArtist,
            value: tile.showArtist,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'showArtist': v ? null : false}),
          ),
          _CompactSwitchRow(
            label: l10n.wsShowAlbum,
            value: tile.showAlbum,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'showAlbum': v ? null : false}),
          ),
          _CompactSwitchRow(
            label: l10n.wsCombineArtistAlbum,
            subtitle: l10n.wsCombineArtistAlbumSubtitle,
            value: tile.combineArtistAlbum,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'combineArtistAlbum': v ? true : null,
            }),
          ),
          _CompactSwitchRow(
            label: l10n.wsAccentArtistName,
            value: tile.accentArtist,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'accentArtist': v ? true : null,
            }),
          ),
          _CompactSwitchRow(
            label: l10n.settingsShowInlineAudioSpecs,
            value: tile.showInlineSpecs,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'showInlineSpecs': v ? true : null,
            }),
          ),
          _CompactSwitchRow(
            label: l10n.wsShowTrailingActions,
            subtitle: l10n.wsShowTrailingActionsSubtitle,
            value: tile.showTrailingActions,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'showTrailingActions': v ? true : null,
            }),
          ),
          const SizedBox(height: 8),
          Text(l10n.wsHeaderSubtitle, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in [
                ('', l10n.commonNone),
                (l10n.wsHeaderNowPlaying, l10n.navNowPlaying),
                (l10n.wsHeaderPlayingFromAlbum, l10n.wsFromAlbum),
              ])
                ChoiceChip(
                  label: Text(preset.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.headerSubtitle == preset.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _headerSubtitleController.text = preset.$1;
                    _patchConfig(<String, dynamic>{
                      'headerSubtitle': preset.$1.isEmpty ? null : preset.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _headerSubtitleController,
            style: TextStyle(fontSize: 12, color: c.text),
            decoration: InputDecoration(
              labelText: l10n.wsCustomSubtitleHint,
              hintText: l10n.wsCustomSubtitleExample,
              isDense: true,
              filled: true,
              fillColor: c.bg,
              border: OutlineInputBorder(borderSide: BorderSide(color: c.line)),
            ),
            onChanged: (val) {
              final trimmed = val.trim();
              _patchConfig(<String, dynamic>{
                'headerSubtitle': trimmed.isEmpty ? null : trimmed,
              });
            },
          ),
        ],

        if (tile.type == WorkspaceModuleType.seekbar) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleSeekbar),
          const SizedBox(height: 6),
          Text(l10n.wsStyleLabel, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('slider', l10n.wsSeekbarSlider),
                ('thick_pill', l10n.wsSeekbarThickPill),
                ('waveform', l10n.wsSeekbarWaveform),
                ('minimal_line', l10n.wsSeekbarMinimalLine),
              ])
                ChoiceChip(
                  key: Key('tile-seekbar-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.seekbarStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'seekbarStyle': opt.$1 == 'slider' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.wsTimestampPosition,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('below', l10n.wsPosBelow),
                ('inline', l10n.wsPosInline),
                ('above', l10n.wsPosAbove),
                ('hidden', l10n.wsStyleHidden),
              ])
                ChoiceChip(
                  key: Key('tile-seekbar-ts-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.timestampPosition == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'timestampPosition': opt.$1 == 'below' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          _CompactSwitchRow(
            label: l10n.wsShowRemainingTime,
            subtitle: l10n.wsShowRemainingTimeSubtitle,
            value: tile.showRemainingTime,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'showRemainingTime': v ? true : null,
            }),
          ),
        ],

        if (tile.type == WorkspaceModuleType.playbackButtons) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModulePlaybackButtons),
          const SizedBox(height: 6),
          Text(l10n.wsButtonSet, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('play_only', l10n.wsButtonSetPlayOnly),
                ('prev_play_next', l10n.wsButtonSetTransport3),
                ('full_5', l10n.wsButtonSetFull5),
                ('with_skip15', l10n.wsButtonSetSkip15),
              ])
                ChoiceChip(
                  key: Key('tile-pb-set-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.buttonSet == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'buttonSet': opt.$1 == 'full_5' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.wsPlayButtonStyle,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('filled_circle', l10n.wsBtnStyleFilledCircle),
                ('white_circle', l10n.wsBtnStyleWhiteCircle),
                ('squircle', l10n.wsBtnStyleSquircle),
                ('plain_icon', l10n.wsBtnStylePlainIcon),
                ('outlined', l10n.wsBtnStyleOutlined),
              ])
                ChoiceChip(
                  key: Key('tile-pb-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.playButtonStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'playButtonStyle':
                          opt.$1 == 'filled_circle' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l10n.wsSpacing, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('spread', l10n.wsSpacingSpread),
                ('clustered', l10n.wsSpacingClustered),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.buttonSpacing == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'buttonSpacing': opt.$1 == 'spread' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          _CompactSliderRow(
            sliderKey: const Key('tile-pb-scale-slider'),
            label: l10n.wsButtonScale,
            valueLabel: '${tile.buttonScale.toStringAsFixed(2)}×',
            value: tile.buttonScale.clamp(0.7, 1.5),
            min: 0.7,
            max: 1.5,
            divisions: 16,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'buttonScale': (v - 1.0).abs() < 0.01
                  ? null
                  : double.parse(v.toStringAsFixed(2)),
            }),
          ),
        ],

        if (tile.type == WorkspaceModuleType.volumeSlider) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleVolumeSlider),
          const SizedBox(height: 6),
          Text(l10n.wsOrientation, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('horizontal', l10n.wsHorizontal),
                ('vertical', l10n.wsVertical),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.volumeOrientation == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'volumeOrientation':
                          opt.$1 == 'horizontal' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l10n.wsStyleLabel, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('slider', l10n.wsSeekbarSlider),
                ('thick_pill', l10n.wsSeekbarThickPill),
                ('compact', l10n.wsRowLayoutCompact),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.volumeStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'volumeStyle': opt.$1 == 'slider' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          _CompactSwitchRow(
            label: l10n.wsShowVolumeIcons,
            value: tile.showVolumeIcons,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'showVolumeIcons': v ? null : false,
            }),
          ),
        ],

        if (tile.type == WorkspaceModuleType.transport) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsTransportOverrides),
          const SizedBox(height: 6),
          _TriStateChips(
            label: l10n.wsShowSeekbar,
            value: tile.transportShowScrubber,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'showScrubber': v}),
          ),
          const SizedBox(height: 8),
          _TriStateChips(
            label: l10n.wsShowVolume,
            value: tile.transportShowVolume,
            onChanged: (v) => _patchConfig(<String, dynamic>{'showVolume': v}),
          ),
          const SizedBox(height: 8),
          _TriStateChips(
            label: l10n.wsShowShuffleRepeat,
            value: tile.transportShowShuffleRepeat,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'showShuffleRepeat': v}),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.wsTimestampPosition,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('below', l10n.wsPosBelow),
                ('inline', l10n.wsPosInline),
                ('above', l10n.wsPosAbove),
                ('hidden', l10n.wsStyleHidden),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.timestampPosition == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'timestampPosition': opt.$1 == 'below' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.wsPlayButtonStyle,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('filled_circle', l10n.wsBtnStyleFilledCircle),
                ('white_circle', l10n.wsBtnStyleWhiteCircle),
                ('squircle', l10n.wsBtnStyleSquircle),
                ('plain_icon', l10n.wsBtnStylePlainIcon),
                ('outlined', l10n.wsBtnStyleOutlined),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.playButtonStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'playButtonStyle':
                          opt.$1 == 'filled_circle' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
        ],

        if (tile.type == WorkspaceModuleType.actionBar) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleActionBar),
          const SizedBox(height: 6),
          Text(l10n.wsStyleLabel, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('icon_only', l10n.wsActionBarIcons),
                ('icon_with_label', l10n.wsActionBarIconLabel),
                ('pills', l10n.wsActionBarPills),
                ('segmented', l10n.wsActionBarSegmented),
              ])
                ChoiceChip(
                  key: Key('tile-actionbar-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.actionBarStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'actionBarStyle': opt.$1 == 'icon_only' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l10n.wsDirection, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('horizontal', l10n.wsHorizontal),
                ('vertical', l10n.wsVertical),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.actionBarAxis == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'actionBarAxis': opt.$1 == 'horizontal' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final items = List<WorkspaceActionItem>.of(
                tile.resolvedActionItems,
              );
              void saveItems(List<WorkspaceActionItem> next) {
                _patchConfig(<String, dynamic>{
                  'actionItems': next
                      .map((e) => e.toJson())
                      .toList(growable: false),
                  'actionIconOverrides': null,
                  'actionColorOverrides': null,
                });
              }

              String describeTarget(String? targetId, int? steps) {
                if (targetId == kLayoutSwitchBackTarget) {
                  final s = steps ?? 1;
                  return s <= 0 ? l10n.wsPrimaryLayout : l10n.wsBackSteps(s);
                }
                if (targetId == null || targetId.isEmpty) {
                  return l10n.wsSelectLayout;
                }
                return localizedPlayerLayoutLabel(
                  l10n,
                  targetId,
                  savedPresets: widget.savedPresets,
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _SectionLabel(l10n.wsActionItems),
                      const Spacer(),
                      Text(
                        '${items.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: c.dim,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < items.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final item = items[i];
                        final isExpanded = _editingActionIconIndex == i;
                        final hasCustom =
                            (item.icon != null && item.icon!.isNotEmpty) ||
                            (item.color != null && item.color!.isNotEmpty) ||
                            (item.label != null && item.label!.isNotEmpty);
                        final itemTarget = item.targetLayoutId;
                        final itemIsBack =
                            item.actionId == 'layoutBack' ||
                            (item.isLayoutSwitch &&
                                itemTarget == kLayoutSwitchBackTarget);
                        final effectiveDropdownTarget = itemIsBack
                            ? kLayoutSwitchBackTarget
                            : (itemTarget != null &&
                                      validSwitchTargets.contains(itemTarget)
                                  ? itemTarget
                                  : (validSwitchTargets.isNotEmpty
                                        ? validSwitchTargets.first
                                        : null));
                        final titleText =
                            (item.label != null && item.label!.isNotEmpty)
                            ? item.label!
                            : (item.isLayoutSwitch
                                  ? (itemIsBack
                                        ? l10n.wsActionBackLayout
                                        : describeTarget(
                                            itemTarget,
                                            item.backSteps,
                                          ))
                                  : (WorkspaceActionId.fromId(
                                          item.actionId,
                                        )?.localizedLabel(l10n) ??
                                        item.actionId));
                        final subtitleText = item.isLayoutSwitch
                            ? '→ ${describeTarget(itemTarget, item.backSteps)}'
                            : item.actionId == 'layoutBack'
                            ? '→ ${(item.backSteps ?? 1) <= 0 ? l10n.wsPrimaryLayout : l10n.wsBackSteps(item.backSteps ?? 1)}'
                            : null;
                        final customColor = parseWorkspaceHexColor(item.color);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 5),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: c.bg,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            border: Border.all(
                              color: isExpanded ? c.accent : c.line,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  InkWell(
                                    key: Key('tile-actionbar-item-edit-$i'),
                                    borderRadius: BorderRadius.circular(4),
                                    onTap: () {
                                      AppHaptics.selection();
                                      setState(() {
                                        _editingActionIconIndex = isExpanded
                                            ? null
                                            : i;
                                      });
                                    },
                                    child: Tooltip(
                                      message: l10n.wsConfigureAction,
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: c.elevated,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: hasCustom
                                                ? c.accent
                                                : c.line,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          workspaceIconForKey(item.icon) ??
                                              (itemIsBack
                                                  ? LucideIcons.undo2
                                                  : _defaultIconForAction(
                                                      item.actionId,
                                                    )),
                                          size: 13,
                                          color: customColor ?? c.text,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(4),
                                      onTap: () {
                                        AppHaptics.selection();
                                        setState(() {
                                          _editingActionIconIndex = isExpanded
                                              ? null
                                              : i;
                                        });
                                      },
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            titleText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: c.text,
                                            ),
                                          ),
                                          if (subtitleText != null)
                                            Text(
                                              subtitleText,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: c.dim,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  _LayerIconButton(
                                    icon: LucideIcons.chevronUp,
                                    tooltip: l10n.wsMoveUp,
                                    onTap: () {
                                      if (i == 0) return;
                                      final next =
                                          List<WorkspaceActionItem>.of(items);
                                      final moved = next.removeAt(i);
                                      next.insert(i - 1, moved);
                                      if (_editingActionIconIndex == i) {
                                        _editingActionIconIndex = i - 1;
                                      }
                                      saveItems(next);
                                    },
                                  ),
                                  _LayerIconButton(
                                    icon: LucideIcons.chevronDown,
                                    tooltip: l10n.wsMoveDown,
                                    onTap: () {
                                      if (i >= items.length - 1) return;
                                      final next =
                                          List<WorkspaceActionItem>.of(items);
                                      final moved = next.removeAt(i);
                                      next.insert(i + 1, moved);
                                      if (_editingActionIconIndex == i) {
                                        _editingActionIconIndex = i + 1;
                                      }
                                      saveItems(next);
                                    },
                                  ),
                                  if (items.length > 1)
                                    _LayerIconButton(
                                      icon: LucideIcons.x,
                                      tooltip: l10n.wsRemoveAction,
                                      onTap: () {
                                        final next =
                                            List<WorkspaceActionItem>.of(items)
                                              ..removeAt(i);
                                        if (_editingActionIconIndex == i) {
                                          setState(
                                            () =>
                                                _editingActionIconIndex = null,
                                          );
                                        } else if (_editingActionIconIndex !=
                                                null &&
                                            _editingActionIconIndex! > i) {
                                          setState(
                                            () => _editingActionIconIndex =
                                                _editingActionIconIndex! - 1,
                                          );
                                        }
                                        saveItems(next);
                                      },
                                    ),
                                ],
                              ),
                              if (isExpanded) ...[
                                const SizedBox(height: 6),
                                Divider(height: 1, color: c.line),
                                const SizedBox(height: 8),
                                if (item.isLayoutSwitch) ...[
                                  DropdownButtonFormField<String>(
                                    key: ValueKey(
                                      'actionbar_target_${tile.id}_${i}_$effectiveDropdownTarget',
                                    ),
                                    initialValue: effectiveDropdownTarget,
                                    isExpanded: true,
                                    dropdownColor: c.elevated,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.text,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: l10n.wsTargetLayout,
                                      isDense: true,
                                      filled: true,
                                      fillColor: c.elevated,
                                      border: OutlineInputBorder(
                                        borderSide: BorderSide(color: c.line),
                                      ),
                                    ),
                                    items: [
                                      DropdownMenuItem<String>(
                                        value: kLayoutSwitchBackTarget,
                                        child: Row(
                                          children: [
                                            Icon(
                                              LucideIcons.undo2,
                                              size: 12,
                                              color: c.dim,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                l10n.wsGoBackPreviousLayout,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      for (final saved in matchingSaved)
                                        DropdownMenuItem<String>(
                                          value: saved.id,
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  saved.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      isSubLayoutName(
                                                        saved.name,
                                                      )
                                                      ? TextStyle(color: c.dim)
                                                      : null,
                                                ),
                                              ),
                                              if (isSubLayoutName(saved.name))
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 4,
                                                        vertical: 1,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: c.bg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          3,
                                                        ),
                                                    border: Border.all(
                                                      color: c.line,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    l10n.wsSubBadge,
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      color: c.dim,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                    onChanged: (v) {
                                      if (v == null) return;
                                      final next =
                                          List<WorkspaceActionItem>.of(items);
                                      next[i] = item.copyWith(
                                        targetLayoutId: v,
                                        backSteps:
                                            v == kLayoutSwitchBackTarget
                                            ? (item.backSteps ?? 1)
                                            : null,
                                      );
                                      saveItems(next);
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                if (itemIsBack) ...[
                                  Text(
                                    l10n.wsBackStepsLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.dim,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 5,
                                    runSpacing: 5,
                                    children: [
                                      for (final opt in [
                                        (1, l10n.wsBackSteps(1)),
                                        (2, l10n.wsBackSteps(2)),
                                        (3, l10n.wsBackSteps(3)),
                                        (0, l10n.wsPrimaryLayout),
                                      ])
                                        ChoiceChip(
                                          label: Text(
                                            opt.$2,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                            ),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          selected:
                                              (item.backSteps ?? 1) == opt.$1,
                                          onSelected: (_) {
                                            AppHaptics.selection();
                                            final next =
                                                List<WorkspaceActionItem>.of(
                                                  items,
                                                );
                                            next[i] = item.copyWith(
                                              backSteps: opt.$1 == 1
                                                  ? null
                                                  : opt.$1,
                                            );
                                            saveItems(next);
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                TextFormField(
                                  key: ValueKey(
                                    'actionbar_label_${tile.id}_${i}_${item.actionId}',
                                  ),
                                  initialValue: item.label ?? '',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.text,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: l10n.wsLabelOptional,
                                    hintText: item.isLayoutSwitch
                                        ? describeTarget(
                                            itemTarget,
                                            item.backSteps,
                                          )
                                        : (WorkspaceActionId.fromId(
                                                item.actionId,
                                              )?.localizedLabel(l10n) ??
                                              item.actionId),
                                    isDense: true,
                                    filled: true,
                                    fillColor: c.elevated,
                                    border: OutlineInputBorder(
                                      borderSide: BorderSide(color: c.line),
                                    ),
                                  ),
                                  onChanged: (val) {
                                    final trimmed = val.trim();
                                    final next = List<WorkspaceActionItem>.of(
                                      items,
                                    );
                                    next[i] = item.copyWith(
                                      label: trimmed.isEmpty ? null : trimmed,
                                    );
                                    saveItems(next);
                                  },
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  l10n.wsColorIcon,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: c.dim,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                _CustomIconPickerGrid(
                                  selectedKey: item.icon,
                                  allowAuto: true,
                                  onSelected: (iconKey) {
                                    final next = List<WorkspaceActionItem>.of(
                                      items,
                                    );
                                    next[i] = item.copyWith(icon: iconKey);
                                    saveItems(next);
                                  },
                                ),
                                const SizedBox(height: 8),
                                _TileColorOverrideEditor(
                                  fieldKey: Key(
                                    'tile-actionbar-item-color-$i',
                                  ),
                                  label: l10n.wsItemColor,
                                  currentHex: item.color,
                                  swatches: _accentSwatchHexes,
                                  onChanged: (hex) {
                                    final next = List<WorkspaceActionItem>.of(
                                      items,
                                    );
                                    next[i] = item.copyWith(color: hex);
                                    saveItems(next);
                                  },
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    key: const Key('tile-actionbar-add-btn'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(color: c.line),
                      foregroundColor: c.text,
                    ),
                    onPressed: () {
                      AppHaptics.selection();
                      setState(
                        () => _showAddActionPicker = !_showAddActionPicker,
                      );
                    },
                    icon: Icon(
                      _showAddActionPicker ? LucideIcons.x : LucideIcons.plus,
                      size: 13,
                    ),
                    label: Text(
                      _showAddActionPicker
                          ? l10n.wsClosePicker
                          : l10n.wsAddAction,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  if (_showAddActionPicker) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: c.line),
                      ),
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          for (final id in kWorkspaceActionIds)
                            ActionChip(
                              key: Key('tile-actionbar-add-chip-$id'),
                              avatar: Icon(
                                _defaultIconForAction(id),
                                size: 12,
                                color: c.accent,
                              ),
                              label: Text(
                                WorkspaceActionId.fromId(
                                      id,
                                    )?.localizedLabel(l10n) ??
                                    id,
                                style: const TextStyle(fontSize: 10.5),
                              ),
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              onPressed: () {
                                AppHaptics.selection();
                                final newItem = id == 'layoutSwitch'
                                    ? WorkspaceActionItem(
                                        actionId: 'layoutSwitch',
                                        targetLayoutId:
                                            validSwitchTargets.isNotEmpty
                                            ? validSwitchTargets.first
                                            : kLyricsSubLayoutId,
                                      )
                                    : WorkspaceActionItem(actionId: id);
                                final next = <WorkspaceActionItem>[
                                  ...items,
                                  newItem,
                                ];
                                saveItems(next);
                                setState(() {
                                  _showAddActionPicker = false;
                                  if (id == 'layoutSwitch') {
                                    _editingActionIconIndex = next.length - 1;
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],

        if (tile.type == WorkspaceModuleType.quickChips) ...[
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final activeIds = List<String>.of(tile.quickChipIds);
              final availableToAdd = [
                for (final id in kQuickChipSelectableActionIds)
                  if (!activeIds.contains(id)) id,
              ];
              final isCustom = tile.config.containsKey('quickChips');

              void saveQuickChips(List<String> next) {
                _patchConfig(<String, dynamic>{
                  'quickChips': next,
                });
              }

              String chipLabel(String id) => switch (id) {
                'favorite' => l10n.wsActionFavorite,
                'startRadio' => l10n.actionStartRadio,
                'addToPlaylist' => l10n.wsActionAddToPlaylist,
                'goToAlbum' => l10n.librarySortAlbum,
                'goToArtist' => l10n.librarySortArtist,
                'share' => l10n.commonShare,
                'sleepTimer' => l10n.wsActionSleepTimer,
                'speed' => l10n.wsActionSpeed,
                'equalizer' => l10n.playerEqualizer,
                'quality' => l10n.wsActionQuality,
                'devices' => l10n.wsActionDevices,
                'cast' => l10n.playerCast,
                'queue' => l10n.commonQueue,
                'lyrics' => l10n.playerLyrics,
                'more' => l10n.wsActionMoreOptions,
                _ => WorkspaceActionId.fromId(id)?.localizedLabel(l10n) ?? id,
              };

              IconData chipIcon(String id) => switch (id) {
                'favorite' => Icons.favorite_border_rounded,
                'startRadio' => LucideIcons.radio,
                'addToPlaylist' => LucideIcons.listPlus,
                'goToAlbum' => LucideIcons.disc3,
                'goToArtist' => LucideIcons.user,
                'share' => LucideIcons.share2,
                'sleepTimer' => LucideIcons.timer,
                'speed' => LucideIcons.gauge,
                'equalizer' => LucideIcons.slidersVertical,
                'quality' => LucideIcons.sparkles,
                'devices' => LucideIcons.monitorSpeaker,
                'cast' => LucideIcons.cast,
                'queue' => LucideIcons.listMusic,
                'lyrics' => LucideIcons.micVocal,
                'more' => LucideIcons.ellipsisVertical,
                _ => LucideIcons.circleDot,
              };

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _SectionLabel(l10n.wsActionItems),
                      const Spacer(),
                      if (isCustom)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            AppHaptics.selection();
                            _patchConfig(<String, dynamic>{'quickChips': null});
                          },
                          child: Text(
                            l10n.commonReset,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        '${activeIds.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: c.dim,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < activeIds.length; i++) ...[
                    Container(
                      key: Key('quick-chip-item-${activeIds[i]}'),
                      margin: const EdgeInsets.only(bottom: 5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.elevated,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            chipIcon(activeIds[i]),
                            size: 14,
                            color: c.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              chipLabel(activeIds[i]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: c.text,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Move up',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            onPressed: i > 0
                                ? () {
                                    AppHaptics.selection();
                                    final next = List<String>.of(activeIds);
                                    final moved = next.removeAt(i);
                                    next.insert(i - 1, moved);
                                    saveQuickChips(next);
                                  }
                                : null,
                            icon: Icon(
                              LucideIcons.chevronUp,
                              size: 14,
                              color: i > 0 ? c.dim : c.faint.withValues(alpha: 0.4),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Move down',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            onPressed: i < activeIds.length - 1
                                ? () {
                                    AppHaptics.selection();
                                    final next = List<String>.of(activeIds);
                                    final moved = next.removeAt(i);
                                    next.insert(i + 1, moved);
                                    saveQuickChips(next);
                                  }
                                : null,
                            icon: Icon(
                              LucideIcons.chevronDown,
                              size: 14,
                              color: i < activeIds.length - 1
                                  ? c.dim
                                  : c.faint.withValues(alpha: 0.4),
                            ),
                          ),
                          IconButton(
                            key: Key('quick-chip-remove-${activeIds[i]}'),
                            tooltip: l10n.commonRemove,
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            onPressed: () {
                              AppHaptics.selection();
                              final next = List<String>.of(activeIds)
                                ..removeAt(i);
                              saveQuickChips(next);
                            },
                            icon: Icon(
                              LucideIcons.x,
                              size: 14,
                              color: c.err.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (availableToAdd.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.commonAdd,
                      style: TextStyle(fontSize: 11, color: c.dim),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final id in availableToAdd)
                          ActionChip(
                            key: Key('quick-chip-add-$id'),
                            visualDensity: VisualDensity.compact,
                            avatar: Icon(
                              chipIcon(id),
                              size: 13,
                              color: c.accent,
                            ),
                            label: Text(
                              chipLabel(id),
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () {
                              AppHaptics.selection();
                              saveQuickChips([...activeIds, id]);
                            },
                          ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ],

        if (tile.type == WorkspaceModuleType.actionButton) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleActionButton),
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final effectiveActionId = tile.resolvedActionId;
              final effectiveTarget = tile.resolvedActionTargetLayoutId;
              final effectiveIsBack =
                  effectiveActionId == 'layoutBack' ||
                  (effectiveActionId == 'layoutSwitch' &&
                      effectiveTarget == kLayoutSwitchBackTarget);
              final effectiveDropdownTarget = effectiveIsBack
                  ? kLayoutSwitchBackTarget
                  : (validSwitchTargets.contains(effectiveTarget)
                        ? effectiveTarget
                        : (validSwitchTargets.isNotEmpty
                              ? validSwitchTargets.first
                              : null));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey(
                      'action_id_${tile.id}_$effectiveActionId',
                    ),
                    initialValue:
                        kWorkspaceActionIds.contains(effectiveActionId)
                        ? effectiveActionId
                        : kWorkspaceActionIds.first,
                    isExpanded: true,
                    dropdownColor: c.elevated,
                    style: TextStyle(fontSize: 12, color: c.text),
                    decoration: InputDecoration(
                      labelText: l10n.wsActionLabel,
                      isDense: true,
                      filled: true,
                      fillColor: c.bg,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: c.line),
                      ),
                    ),
                    items: [
                      for (final id in kWorkspaceActionIds)
                        DropdownMenuItem<String>(
                          value: id,
                          child: Row(
                            children: [
                              Icon(
                                _defaultIconForAction(id),
                                size: 13,
                                color: c.dim,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  WorkspaceActionId.fromId(
                                        id,
                                      )?.localizedLabel(l10n) ??
                                      id,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        _patchConfig(<String, dynamic>{
                          'actionId': v == 'favorite' ? null : v,
                          if (v == 'layoutSwitch' &&
                              tile.config['targetLayout'] == null &&
                              validSwitchTargets.isNotEmpty)
                            'targetLayout': validSwitchTargets.first,
                        });
                      }
                    },
                  ),
                  if (effectiveActionId == 'layoutSwitch') ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'action_target_${tile.id}_${bucket.id}_${currentBucketLayout.aspectLabel(bucket)}_$effectiveDropdownTarget',
                      ),
                      initialValue: effectiveDropdownTarget,
                      isExpanded: true,
                      dropdownColor: c.elevated,
                      style: TextStyle(fontSize: 12, color: c.text),
                      decoration: InputDecoration(
                        labelText: l10n.wsTargetLayout,
                        isDense: true,
                        filled: true,
                        fillColor: c.bg,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: c.line),
                        ),
                      ),
                      items: [
                        DropdownMenuItem<String>(
                          value: kLayoutSwitchBackTarget,
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.undo2,
                                size: 12,
                                color: c.dim,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.wsGoBackPreviousLayout,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final saved in matchingSaved)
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
                                      l10n.wsSubBadge,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: c.dim,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          _patchConfig(<String, dynamic>{
                            'actionId': 'layoutSwitch',
                            'targetLayout': v,
                            if (v != kLayoutSwitchBackTarget) 'backSteps': null,
                          });
                        }
                      },
                    ),
                  ],
                  if (effectiveIsBack) ...[
                    const SizedBox(height: 8),
                    _SectionLabel(l10n.wsBackStepsTitle),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final opt in [
                          (1, l10n.wsBackSteps(1)),
                          (2, l10n.wsBackSteps(2)),
                          (3, l10n.wsBackSteps(3)),
                          (0, l10n.wsPrimaryLayout),
                        ])
                          ChoiceChip(
                            label: Text(
                              opt.$2,
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            selected: tile.backSteps == opt.$1,
                            onSelected: (_) {
                              AppHaptics.selection();
                              _patchConfig(<String, dynamic>{
                                'backSteps': opt.$1 == 1 ? null : opt.$1,
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text(l10n.wsButtonStyleLabel, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('icon_only', l10n.wsBtnStyleIconOnly),
                ('filled_circle', l10n.wsBtnStyleFilledCircle),
                ('white_circle', l10n.wsBtnStyleWhiteCircle),
                ('squircle', l10n.wsBtnStyleSquircle),
                ('pill', l10n.wsBtnStylePill),
                ('outlined', l10n.wsBtnStyleOutlined),
              ])
                ChoiceChip(
                  key: Key('tile-actionbtn-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.actionButtonStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'actionButtonStyle':
                          opt.$1 == 'icon_only' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          _SectionLabel(l10n.wsCustomIcon),
          const SizedBox(height: 6),
          _CustomIconPickerGrid(
            selectedKey: tile.resolvedActionIconKey,
            allowAuto: true,
            onSelected: (iconKey) => _patchConfig(<String, dynamic>{
              'customIcon': iconKey,
              'buttonIcon': null,
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _buttonLabelController,
            style: TextStyle(fontSize: 12, color: c.text),
            decoration: InputDecoration(
              labelText: l10n.wsButtonLabelOptional,
              hintText:
                  tile.resolvedActionLabel ??
                  WorkspaceActionId.fromId(
                    tile.resolvedActionId,
                  )?.localizedLabel(l10n) ??
                  tile.resolvedActionId,
              isDense: true,
              filled: true,
              fillColor: c.bg,
              border: OutlineInputBorder(borderSide: BorderSide(color: c.line)),
            ),
            onChanged: (val) {
              final trimmed = val.trim();
              _patchConfig(<String, dynamic>{
                'buttonLabel': trimmed.isEmpty ? null : trimmed,
              });
            },
          ),
        ],

        if (tile.type == WorkspaceModuleType.audioSpecs) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsAudioSpecsSection),
          const SizedBox(height: 6),
          Text(l10n.wsDisplayStyle, style: TextStyle(fontSize: 11, color: c.dim)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('auto', l10n.commonAuto),
                ('inline_line', l10n.wsSpecsInlineLine),
                ('badge_pill', l10n.wsSpecsBadgePill),
                ('pills', l10n.wsActionBarPills),
                ('table', l10n.wsSpecsTable),
              ])
                ChoiceChip(
                  key: Key('tile-specs-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.specsStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'specsStyle': opt.$1 == 'auto' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
        ],

        if (tile.type == WorkspaceModuleType.spacer) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleSpacer),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('empty', l10n.wsSpacerEmpty),
                ('divider_h', l10n.wsSpacerHorizontalDivider),
                ('divider_v', l10n.wsSpacerVerticalDivider),
                ('glass_card', l10n.wsSpacerGlassCard),
              ])
                ChoiceChip(
                  key: Key('tile-spacer-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.spacerStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'spacerStyle': opt.$1 == 'empty' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
        ],

        if (tile.type == WorkspaceModuleType.clock) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsModuleAmbientClock),
          const SizedBox(height: 4),
          _CompactSwitchRow(
            key: const Key('tile-clock-24h-switch'),
            label: l10n.wsClock24Hour,
            value: tile.clock24h,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'clock24h': v ? true : null}),
          ),
          _CompactSwitchRow(
            key: const Key('tile-clock-date-switch'),
            label: l10n.wsClockShowDate,
            value: tile.clockShowDate,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'clockShowDate': v ? true : null,
            }),
          ),
        ],

        if (tile.type == WorkspaceModuleType.lyrics) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.playerLyrics),
          const SizedBox(height: 6),
          Text(
            l10n.wsDisplayStyle,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          SegmentedButton<String>(
            key: const Key('tile-lyrics-style-segmented'),
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
              textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 11)),
            ),
            segments: [
              ButtonSegment<String>(
                value: 'scrolling',
                label: Text(l10n.wsLyricsScrolling),
              ),
              ButtonSegment<String>(
                value: 'spotlight',
                label: Text(l10n.wsLyricsSpotlight),
              ),
              ButtonSegment<String>(
                value: 'caption',
                label: Text(l10n.wsLyricsCaption),
              ),
            ],
            selected: <String>{lyricsStyle},
            onSelectionChanged: (sel) {
              if (sel.isNotEmpty) {
                AppHaptics.selection();
                final next = sel.first;
                _patchConfig(<String, dynamic>{
                  'lyricsStyle': next == 'scrolling' ? null : next,
                });
              }
            },
          ),
          const SizedBox(height: 8),
          _SectionLabel(l10n.wsAlignment),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('left', l10n.wsAlignLeft),
                ('center', l10n.wsAlignCenter),
                ('right', l10n.wsAlignRight),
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
          const SizedBox(height: 6),
          _CompactSliderRow(
            sliderKey: const Key('tile-lyrics-scale-slider'),
            label: l10n.wsTextSize,
            valueLabel: '${lyricsScale.toStringAsFixed(2)}×',
            value: lyricsScale.clamp(0.7, 1.5),
            min: 0.7,
            max: 1.5,
            divisions: 16,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'lyricsScale': (v - 1.0).abs() < 0.01
                  ? null
                  : double.parse(v.toStringAsFixed(2)),
            }),
          ),
          _CompactSwitchRow(
            key: const Key('tile-lyrics-karaoke-switch'),
            label: l10n.wsKaraokeWordHighlight,
            subtitle: l10n.wsKaraokeWordHighlightSubtitle,
            value: karaokeEnabled,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'karaoke': v ? null : false}),
          ),
          if (lyricsStyle == 'scrolling')
            _CompactSwitchRow(
              key: const Key('tile-lyrics-edge-fade-switch'),
              label: l10n.wsEdgeFadeLabel,
              subtitle: l10n.wsEdgeFadeSubtitle,
              value: lyricsEdgeFade,
              onChanged: (v) => _patchConfig(<String, dynamic>{
                'lyricsEdgeFade': v ? null : false,
              }),
            ),
          _CompactSwitchRow(
            label: l10n.wsLyricsOnlyMode,
            subtitle: l10n.wsHideProviderToolbar,
            value: tile.lyricsOnly,
            onChanged: (v) =>
                _patchConfig(<String, dynamic>{'lyricsOnly': v ? true : null}),
          ),
          _CompactSwitchRow(
            key: const Key('tile-lyrics-hide-bg-fullscreen-switch'),
            label: l10n.wsHideBgInFullscreen,
            subtitle: l10n.wsHideBgInFullscreenSubtitle,
            value: tile.hideBgInFullscreen,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'hideBgInFullscreen': v ? null : false,
            }),
          ),
          if (tile.showQueueTab) ...[
            const SizedBox(height: 8),
            _SectionLabel(l10n.wsLyricsTabBackground),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final opt in [
                  ('inherit', l10n.wsLyricsBgInherit),
                  ('transparent', l10n.wsStyleTransparent),
                  ('blur', l10n.wsLyricsBgFrostedBlur),
                  ('panel', l10n.wsLyricsBgPanel),
                  ('solid', l10n.ambienceSolid),
                  ('accent', l10n.wsColorAccent),
                  ('custom', l10n.wsPresetCustom),
                ])
                  ChoiceChip(
                    key: Key('tile-lyrics-bg-${opt.$1}'),
                    label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                    selected: tile.lyricsBackgroundStyle == opt.$1,
                    onSelected: (_) {
                      AppHaptics.selection();
                      if (opt.$1 == 'inherit') {
                        _patchConfig(<String, dynamic>{
                          'lyricsBackgroundStyle': null,
                          'lyricsCustomBgHex': null,
                        });
                      } else if (opt.$1 == 'custom') {
                        final parsed = parseTileHexColor(
                          _lyricsBgHexController.text,
                        );
                        _patchConfig(<String, dynamic>{
                          'lyricsBackgroundStyle': 'custom',
                          'lyricsCustomBgHex': parsed != null
                              ? _lyricsBgHexController.text.trim()
                              : '#1A1C22',
                        });
                      } else {
                        _patchConfig(<String, dynamic>{
                          'lyricsBackgroundStyle': opt.$1,
                          'lyricsCustomBgHex': null,
                        });
                      }
                    },
                  ),
              ],
            ),
            if (tile.lyricsBackgroundStyle == 'custom') ...[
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
                        _lyricsBgHexController.text = hex;
                        _patchConfig(<String, dynamic>{
                          'lyricsBackgroundStyle': 'custom',
                          'lyricsCustomBgHex': hex,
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
                                (tile.lyricsCustomBgHex ?? '').toUpperCase() ==
                                    hex.toUpperCase()
                                ? c.accent
                                : c.line,
                            width:
                                (tile.lyricsCustomBgHex ?? '').toUpperCase() ==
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
                key: const Key('tile-lyrics-bg-hex-field'),
                controller: _lyricsBgHexController,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: c.text,
                ),
                decoration: InputDecoration(
                  labelText: l10n.wsLyricsTabHexHint,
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
                      'lyricsBackgroundStyle': 'custom',
                      'lyricsCustomBgHex': val.trim(),
                    });
                  }
                },
              ),
            ],
          ],
          const SizedBox(height: 6),
          _SectionLabel(l10n.wsOnTap),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('seek', l10n.wsSeekLine),
                ('open_lyrics', l10n.wsOpenFullLyrics),
              ])
                ChoiceChip(
                  key: Key('tile-lyrics-tap-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: lyricsTapAction == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'lyricsTapAction': opt.$1 == 'seek' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          if (lyricsTapAction == 'open_lyrics' &&
              validSwitchTargets.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: ValueKey(
                'lyrics_tap_target_${tile.id}_${tile.lyricsTapTarget ?? ''}',
              ),
              initialValue:
                  tile.lyricsTapTarget != null &&
                      validSwitchTargets.contains(tile.lyricsTapTarget)
                  ? tile.lyricsTapTarget!
                  : '',
              isExpanded: true,
              dropdownColor: c.elevated,
              style: TextStyle(fontSize: 12, color: c.text),
              decoration: InputDecoration(
                labelText: l10n.wsFullLyricsLayoutTarget,
                isDense: true,
                filled: true,
                fillColor: c.bg,
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: c.line),
                ),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: '',
                  child: Text(l10n.wsAutoDefaultLyrics),
                ),
                for (final saved in matchingSaved)
                  DropdownMenuItem<String>(
                    value: saved.id,
                    child: Text(
                      saved.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: isSubLayoutName(saved.name)
                          ? TextStyle(color: c.dim)
                          : null,
                    ),
                  ),
              ],
              onChanged: (v) {
                _patchConfig(<String, dynamic>{
                  'lyricsTapTarget': (v == null || v.isEmpty) ? null : v,
                });
              },
            ),
          ],
          const SizedBox(height: 6),
          _CompactSwitchRow(
            key: const Key('tile-collapsible-panel-switch'),
            label: l10n.wsCollapsibleSidePanel,
            subtitle: l10n.wsCollapsibleSidePanelSubtitle,
            value: tile.collapsiblePanel,
            onChanged: (v) => _patchConfig(<String, dynamic>{
              'collapsiblePanel': v ? true : null,
            }),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.wsAutoHideNoLyrics,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          SegmentedButton<String>(
            key: const Key('tile-auto-hide-no-lyrics-segmented'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
              textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11)),
            ),
            segments: [
              ButtonSegment<String>(value: 'off', label: Text(l10n.ambienceOff)),
              ButtonSegment<String>(
                value: 'fullscreen',
                label: Text(l10n.wsFullscreen),
              ),
              ButtonSegment<String>(
                value: 'always',
                label: Text(l10n.wsStyleAlways),
              ),
            ],
            selected: <String>{tile.autoHideWhenNoLyrics},
            onSelectionChanged: (sel) {
              if (sel.isNotEmpty) {
                AppHaptics.selection();
                final next = sel.first;
                _patchConfig(<String, dynamic>{
                  'autoHideWhenNoLyrics': next == 'off' ? null : next,
                });
              }
            },
          ),
        ],

        if (tile.type == WorkspaceModuleType.visualizer) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsVisualizerSection),
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final vis = tile.visualizerConfig;
              final activeVisStyle = tile.config['style'] is String
                  ? (tile.config['style'] as String).trim().toLowerCase()
                  : vis.style;
              final barStopIndex = nearestVisualizerBarCountStopIndex(
                vis.barCount,
              );
              final smoothingPct = (vis.smoothing * 100).round();
              final isBarStyle =
                  activeVisStyle == kVisualizerStyleBars ||
                  activeVisStyle == kVisualizerStyleLed ||
                  activeVisStyle == kVisualizerStyleMirrored;
              final gapVal = vis.barGap;
              final gapLabel = l10n.wsPxValue(
                gapVal.toStringAsFixed(
                  (gapVal - gapVal.roundToDouble()).abs() < 0.05 ? 0 : 1,
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.wsStyleLabel,
                    style: TextStyle(fontSize: 11, color: c.dim),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final opt in [
                        (kVisualizerStyleBars, l10n.wsVisBars),
                        (kVisualizerStyleArea, l10n.wsVisArea),
                        (kVisualizerStyleLed, l10n.wsVisLed),
                        (kVisualizerStyleMirrored, l10n.wsVisMirrored),
                        (kVisualizerStyleLine, l10n.wsVisLine),
                        ('radial', l10n.wsVisRadial),
                        ('waveform', l10n.wsSeekbarWaveform),
                      ])
                        ChoiceChip(
                          key: Key('tile-vis-style-${opt.$1}'),
                          label: Text(
                            opt.$2,
                            style: const TextStyle(fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                          selected: activeVisStyle == opt.$1,
                          onSelected: (_) {
                            AppHaptics.selection();
                            _patchConfig(<String, dynamic>{'style': opt.$1});
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.wsColorMode,
                    style: TextStyle(fontSize: 11, color: c.dim),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final opt in [
                        (kVisualizerColorModeAccent, l10n.wsColorModeAmbience),
                        (
                          kVisualizerColorModeSpectrum,
                          l10n.wsColorModeSpectrum,
                        ),
                        (kVisualizerColorModeHeat, l10n.wsColorModeHeat),
                      ])
                        ChoiceChip(
                          key: Key('tile-vis-color-${opt.$1}'),
                          label: Text(
                            opt.$2,
                            style: const TextStyle(fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                          selected: vis.colorMode == opt.$1,
                          onSelected: (_) {
                            AppHaptics.selection();
                            _patchConfig(<String, dynamic>{
                              'colorMode': opt.$1,
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _CompactSliderRow(
                    sliderKey: const Key('tile-vis-bands-slider'),
                    label: l10n.wsVisBands,
                    valueLabel: '${vis.barCount}',
                    value: barStopIndex.toDouble(),
                    min: 0,
                    max: (kVisualizerBarCountStops.length - 1).toDouble(),
                    divisions: kVisualizerBarCountStops.length - 1,
                    onChanged: (v) {
                      final idx = v.round().clamp(
                        0,
                        kVisualizerBarCountStops.length - 1,
                      );
                      _patchConfig(<String, dynamic>{
                        'barCount': kVisualizerBarCountStops[idx],
                      });
                    },
                  ),
                  _CompactSliderRow(
                    sliderKey: const Key('tile-vis-sensitivity-slider'),
                    label: l10n.wsVisSensitivity,
                    valueLabel: '${vis.sensitivity.toStringAsFixed(2)}×',
                    value: vis.sensitivity.clamp(
                      kMinVisualizerSensitivity,
                      kMaxVisualizerSensitivity,
                    ),
                    min: kMinVisualizerSensitivity,
                    max: kMaxVisualizerSensitivity,
                    divisions: 30,
                    onChanged: (v) => _patchConfig(<String, dynamic>{
                      'sensitivity': double.parse(v.toStringAsFixed(2)),
                    }),
                  ),
                  _CompactSliderRow(
                    sliderKey: const Key('tile-vis-smoothing-slider'),
                    label: l10n.wsVisSmoothing,
                    valueLabel: '$smoothingPct%',
                    value: vis.smoothing.clamp(
                      kMinVisualizerSmoothing,
                      kMaxVisualizerSmoothing,
                    ),
                    min: kMinVisualizerSmoothing,
                    max: kMaxVisualizerSmoothing,
                    divisions: 20,
                    onChanged: (v) => _patchConfig(<String, dynamic>{
                      'smoothing': double.parse(v.toStringAsFixed(2)),
                    }),
                  ),
                  if (isBarStyle)
                    _CompactSliderRow(
                      sliderKey: const Key('tile-vis-gap-slider'),
                      label: l10n.wsVisBarGap,
                      valueLabel: gapLabel,
                      value: vis.barGap.clamp(
                        kMinVisualizerBarGap,
                        kMaxVisualizerBarGap,
                      ),
                      min: kMinVisualizerBarGap,
                      max: kMaxVisualizerBarGap,
                      divisions: 12,
                      onChanged: (v) => _patchConfig(<String, dynamic>{
                        'barGap': double.parse(v.toStringAsFixed(1)),
                      }),
                    ),
                  _CompactSwitchRow(
                    key: const Key('tile-vis-peak-hold-switch'),
                    label: l10n.wsVisPeakHold,
                    value: vis.peakHold,
                    onChanged: (v) =>
                        _patchConfig(<String, dynamic>{'peakHold': v}),
                  ),
                  _CompactSwitchRow(
                    key: const Key('tile-vis-reflection-switch'),
                    label: l10n.wsVisReflection,
                    value: vis.reflection,
                    onChanged: (v) =>
                        _patchConfig(<String, dynamic>{'reflection': v}),
                  ),
                ],
              );
            },
          ),
        ],

        if (tile.type == WorkspaceModuleType.layoutSwitch) ...[
          const SizedBox(height: 12),
          _SectionLabel(l10n.wsButtonAction),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(
                  l10n.wsActionSwitchLayout,
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: !isBackAction,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (isBackAction) {
                    final fallback = validSwitchTargets.isNotEmpty
                        ? validSwitchTargets.first
                        : 'lyrics_focus';
                    _patchConfig(<String, dynamic>{
                      'targetLayout': fallback,
                      'backSteps': null,
                    });
                  }
                },
              ),
              ChoiceChip(
                label: Text(l10n.wsGoBack, style: const TextStyle(fontSize: 11)),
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
            if (validSwitchTargets.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(
                  'target_${tile.id}_${bucket.id}_${currentBucketLayout.aspectLabel(bucket)}_$dropdownTarget',
                ),
                initialValue: dropdownTarget,
                isExpanded: true,
                dropdownColor: c.elevated,
                style: TextStyle(fontSize: 12, color: c.text),
                decoration: InputDecoration(
                  labelText: l10n.wsTargetLayout,
                  isDense: true,
                  filled: true,
                  fillColor: c.bg,
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: c.line),
                  ),
                ),
                items: [
                  for (final saved in matchingSaved)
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
                                l10n.wsSubBadge,
                                style: TextStyle(fontSize: 9, color: c.dim),
                              ),
                            ),
                        ],
                      ),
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
            const SizedBox(height: 6),
            Text(
              l10n.wsOnlyMatchingAspectHint(
                currentBucketLayout.aspectLabel(bucket),
              ),
              style: TextStyle(fontSize: 10.5, color: c.dim),
            ),
          ] else ...[
            _SectionLabel(l10n.wsBackStepsTitle),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final opt in [
                  (1, l10n.wsBackSteps(1)),
                  (2, l10n.wsBackSteps(2)),
                  (3, l10n.wsBackSteps(3)),
                  (0, l10n.wsPrimaryLayout),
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
          _SectionLabel(l10n.wsButtonStyleTitle),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in [
                ('pill', l10n.wsBtnStylePill),
                ('icon_only', l10n.wsBtnStyleIconOnly),
                ('text_tab', l10n.wsBtnStyleTextTab),
                ('fab', l10n.wsBtnStyleFab),
              ])
                ChoiceChip(
                  key: Key('tile-switch-style-${opt.$1}'),
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  selected: tile.switchStyle == opt.$1,
                  onSelected: (_) {
                    AppHaptics.selection();
                    _patchConfig(<String, dynamic>{
                      'switchStyle': opt.$1 == 'pill' ? null : opt.$1,
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          _SectionLabel(l10n.wsButtonIcon),
          const SizedBox(height: 6),
          _CustomIconPickerGrid(
            selectedKey: tile.customIcon ?? tile.buttonIcon,
            allowAuto: false,
            onSelected: (iconKey) {
              if (iconKey == null) return;
              _patchConfig(<String, dynamic>{
                'buttonIcon': iconKey == 'layers' ? null : iconKey,
                'customIcon': null,
              });
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _buttonLabelController,
            style: TextStyle(fontSize: 12, color: c.text),
            decoration: InputDecoration(
              labelText: l10n.wsButtonLabelOptional,
              hintText: isBackAction
                  ? (tile.backSteps <= 0
                        ? l10n.navHome
                        : tile.backSteps == 1
                        ? l10n.commonBack
                        : l10n.wsBackSteps(tile.backSteps))
                  : localizedPlayerLayoutLabel(
                      l10n,
                      currentTarget,
                      savedPresets: sortedSaved,
                    ),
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

        // Universal bidirectional stack group & panel-hide expansion
        const SizedBox(height: 12),
        _SectionLabel(l10n.wsStackGroup),
        const SizedBox(height: 6),
        Text(
          l10n.wsStackGroupSubtitle,
          style: TextStyle(fontSize: 11, color: c.dim),
        ),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          key: const Key('tile-stack-group-segmented'),
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 4),
            ),
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 10.5)),
          ),
          segments: [
            ButtonSegment<String>(
              value: 'none',
              label: Text(
                l10n.commonNone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<String>(
              value: 'a',
              label: Text(
                l10n.wsGroupA,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<String>(
              value: 'b',
              label: Text(
                l10n.wsGroupB,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<String>(
              value: 'c',
              label: Text(
                l10n.wsGroupC,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: <String>{
            const {'a', 'b', 'c'}.contains(tile.stackGroup)
                ? tile.stackGroup!
                : 'none',
          },
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) {
              AppHaptics.selection();
              final next = sel.first;
              _patchConfig(<String, dynamic>{
                'stackGroup': next == 'none' ? null : next,
              });
            }
          },
        ),
        if (tile.stackGroup != null) ...[
          const SizedBox(height: 8),
          Text(
            l10n.wsDirection,
            style: TextStyle(fontSize: 11, color: c.dim),
          ),
          const SizedBox(height: 5),
          SegmentedButton<String>(
            key: const Key('tile-stack-direction-segmented'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
              textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11)),
            ),
            segments: [
              ButtonSegment<String>(
                value: 'vertical',
                label: Text(l10n.wsVertical),
              ),
              ButtonSegment<String>(
                value: 'horizontal',
                label: Text(l10n.wsHorizontal),
              ),
            ],
            selected: <String>{tile.stackDirection},
            onSelectionChanged: (sel) {
              if (sel.isNotEmpty) {
                AppHaptics.selection();
                _patchConfig(<String, dynamic>{'stackDirection': sel.first});
              }
            },
          ),
          const SizedBox(height: 6),
          _CompactSliderRow(
            sliderKey: const Key('tile-stack-gap-slider'),
            label: l10n.wsStackGap,
            valueLabel: l10n.wsPxCompact(tile.stackGap.round()),
            value: tile.stackGap.clamp(0.0, 32.0),
            min: 0,
            max: 32,
            divisions: 32,
            onChanged: (v) {
              _patchConfig(<String, dynamic>{'stackGap': v.round()});
            },
          ),
        ],
        const SizedBox(height: 6),
        _CompactSwitchRow(
          key: const Key('tile-expand-when-panel-hidden-switch'),
          label: l10n.wsExpandWhenSidePanelHides,
          subtitle: l10n.wsExpandWhenSidePanelHidesSubtitle,
          value: tile.expandWhenPanelHidden,
          onChanged: (v) => _patchConfig(<String, dynamic>{
            'expandWhenPanelHidden': v ? true : null,
          }),
        ),

        // Universal auto-hide on pointer inactivity
        const SizedBox(height: 12),
        _SectionLabel(l10n.wsVisibilitySection),
        const SizedBox(height: 6),
        Text(
          l10n.wsAutoHideInactivity,
          style: TextStyle(fontSize: 11, color: c.dim),
        ),
        const SizedBox(height: 5),
        SegmentedButton<String>(
          key: const Key('tile-auto-hide-inactivity-segmented'),
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 6),
            ),
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11)),
          ),
          segments: [
            ButtonSegment<String>(value: 'off', label: Text(l10n.ambienceOff)),
            ButtonSegment<String>(
              value: 'fullscreen',
              label: Text(l10n.wsFullscreen),
            ),
            ButtonSegment<String>(
              value: 'always',
              label: Text(l10n.wsStyleAlways),
            ),
          ],
          selected: <String>{tile.autoHideInactivity},
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) {
              AppHaptics.selection();
              final next = sel.first;
              _patchConfig(<String, dynamic>{
                'autoHideInactivity': next == 'off' ? null : next,
              });
            }
          },
        ),
        if (tile.autoHideInactivity != 'off') ...[
          const SizedBox(height: 6),
          _CompactSliderRow(
            sliderKey: const Key('tile-auto-hide-delay-slider'),
            label: l10n.wsHideAfter,
            valueLabel: l10n.wsSecondsShort(tile.autoHideDelaySec),
            value: tile.autoHideDelaySec.clamp(1, 15).toDouble(),
            min: 1,
            max: 15,
            divisions: 14,
            onChanged: (v) {
              final sec = v.round().clamp(1, 15);
              _patchConfig(<String, dynamic>{
                'autoHideDelaySec': sec == 4 ? null : sec,
              });
            },
          ),
        ],

        // Tile actions
        const SizedBox(height: 16),
        Divider(height: 1, color: c.line),
        const SizedBox(height: 12),
        if (widget.onCopyTile != null ||
            widget.onCutTile != null ||
            widget.onPasteTile != null ||
            widget.onPasteStyle != null) ...[
          ValueListenableBuilder<WorkspaceTileClipboardEntry?>(
            valueListenable: WorkspaceTileClipboard.instance.current,
            builder: (ctx, clipEntry, _) {
              final canPaste = clipEntry != null && widget.onPasteTile != null;
              final canPasteStyle =
                  clipEntry != null && widget.onPasteStyle != null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (widget.onCopyTile != null)
                        Expanded(
                          child: Tooltip(
                            message: l10n.wsCopyTileTooltip,
                            child: OutlinedButton.icon(
                              key: const Key('tile-action-copy'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                side: BorderSide(color: c.line),
                                foregroundColor: c.text,
                              ),
                              onPressed: widget.onCopyTile,
                              icon: const Icon(LucideIcons.copy, size: 12),
                              label: Text(
                                l10n.commonCopy,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ),
                        ),
                      if (widget.onCutTile != null) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: Tooltip(
                            message: l10n.wsCutTileTooltip,
                            child: OutlinedButton.icon(
                              key: const Key('tile-action-cut'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                side: BorderSide(color: c.line),
                                foregroundColor: c.text,
                              ),
                              onPressed: widget.onCutTile,
                              icon: const Icon(LucideIcons.scissors, size: 12),
                              label: Text(
                                l10n.wsCut,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (widget.onPasteTile != null) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: Tooltip(
                            message: clipEntry != null
                                ? l10n.wsPasteTileWithShortcut(
                                    clipEntry.tile.type.localizedLabel(l10n),
                                  )
                                : l10n.wsPasteTileTooltip,
                            child: OutlinedButton.icon(
                              key: const Key('tile-action-paste'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                side: BorderSide(
                                  color: canPaste ? c.accentLine : c.line,
                                ),
                                foregroundColor: canPaste ? c.text : c.faint,
                              ),
                              onPressed: canPaste ? widget.onPasteTile : null,
                              icon: const Icon(
                                LucideIcons.clipboardPaste,
                                size: 12,
                              ),
                              label: Text(
                                l10n.wsPaste,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (widget.onPasteStyle != null) ...[
                    const SizedBox(height: 6),
                    Tooltip(
                      message: clipEntry != null
                          ? l10n.wsPasteStyleFromTooltip(
                              clipEntry.tile.type.localizedLabel(l10n),
                            )
                          : l10n.wsPasteStyleEmptyTooltip,
                      child: OutlinedButton.icon(
                        key: const Key('tile-action-paste-style'),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          side: BorderSide(
                            color: canPasteStyle ? c.accentLine : c.line,
                          ),
                          foregroundColor: canPasteStyle ? c.text : c.faint,
                        ),
                        onPressed: canPasteStyle ? widget.onPasteStyle : null,
                        icon: const Icon(LucideIcons.paintbrush, size: 12.5),
                        label: Text(
                          clipEntry != null
                              ? l10n.wsPasteStyleNamed(
                                  clipEntry.tile.type.localizedLabel(l10n),
                                )
                              : l10n.wsPasteStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 8),
        ],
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
                icon: const Icon(LucideIcons.copyPlus, size: 13),
                label: Text(
                  l10n.wsDuplicate,
                  style: const TextStyle(fontSize: 12),
                ),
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
                label: Text(
                  l10n.commonDelete,
                  style: const TextStyle(fontSize: 12),
                ),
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
  required WorkspaceBucketLayout currentBucketLayout,
  required List<SavedPlayerLayoutPreset> savedPresets,
  required void Function({int? col, int? row, int? colSpan, int? rowSpan})
  onUpdateGeometry,
  void Function({bool toFront, bool toBack, int delta})? onUpdateLayer,
  required ValueChanged<Map<String, dynamic>> onUpdateConfig,
  VoidCallback? onCopyTile,
  VoidCallback? onCutTile,
  VoidCallback? onPasteTile,
  VoidCallback? onPasteStyle,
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
                    ctx.l10n.wsTileRemoved,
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
                    currentBucketLayout: currentBucketLayout,
                    tile: tile,
                    savedPresets: savedPresets,
                    scrollController: scrollController,
                    onUpdateGeometry: onUpdateGeometry,
                    onUpdateLayer: onUpdateLayer,
                    onUpdateConfig: onUpdateConfig,
                    onCopyTile: onCopyTile,
                    onCutTile: onCutTile == null
                        ? null
                        : () {
                            onCutTile();
                            Navigator.of(sheetCtx).pop();
                          },
                    onPasteTile: onPasteTile,
                    onPasteStyle: onPasteStyle,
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
                    ctx.l10n.wsAddModuleTitle,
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

/// Live canvas settings (background, aspect ratio, grid density, overlap,
/// spacing) and theme/colors inspector used in both the desktop side panel
/// ("Canvas" tab) and mobile non-blocking bottom sheet.
class LayoutStyleInspectorContent extends StatefulWidget {
  const LayoutStyleInspectorContent({
    super.key,
    required this.bucket,
    required this.bucketLayout,
    required this.style,
    required this.onUpdateStyle,
    required this.onUpdateBucketAspectRatio,
    this.onUpdateAllowOverlap,
    this.onUpdateGridScale,
    this.scrollController,
  });

  final WorkspaceAspectBucket bucket;
  final WorkspaceBucketLayout bucketLayout;
  final WorkspaceStyleConfig style;
  final ValueChanged<WorkspaceStyleConfig> onUpdateStyle;
  final void Function(int? width, int? height) onUpdateBucketAspectRatio;
  final ValueChanged<bool>? onUpdateAllowOverlap;
  final ValueChanged<int>? onUpdateGridScale;
  final ScrollController? scrollController;

  @override
  State<LayoutStyleInspectorContent> createState() =>
      _LayoutStyleInspectorContentState();
}

class _LayoutStyleInspectorContentState
    extends State<LayoutStyleInspectorContent> {
  static const List<String> _bgSwatches = <String>[
    '#0E1016',
    '#141824',
    '#1C1326',
    '#0E201E',
    '#241612',
    '#000000',
    '#F4F5F8',
  ];

  static const List<String> _surfaceSwatches = <String>[
    '#181B24',
    '#212636',
    '#2A1E36',
    '#142B28',
    '#301F18',
    '#121212',
    '#FFFFFF',
  ];

  static const List<String> _accentSwatches = <String>[
    '#2DD4BF',
    '#60A5FA',
    '#A78BFA',
    '#F472B6',
    '#FB923C',
    '#FACC15',
    '#4ADE80',
  ];

  static const List<String> _fgSwatches = <String>[
    '#F8F9FA',
    '#E2E8F0',
    '#FDE68A',
    '#A7F3D0',
    '#121318',
    '#27272A',
  ];

  late final TextEditingController _bgHexCtrl;
  late final TextEditingController _surfaceHexCtrl;
  late final TextEditingController _accentHexCtrl;
  late final TextEditingController _fgHexCtrl;
  late final TextEditingController _drawerBgHexCtrl;
  late final TextEditingController _aspectWCtrl;
  late final TextEditingController _aspectHCtrl;

  @override
  void initState() {
    super.initState();
    _bgHexCtrl = TextEditingController(text: widget.style.bgHex ?? '#141824');
    _surfaceHexCtrl = TextEditingController(
      text: widget.style.surfaceHex ?? '#181B24',
    );
    _accentHexCtrl = TextEditingController(
      text: widget.style.accentHex ?? '#2DD4BF',
    );
    _fgHexCtrl = TextEditingController(
      text: widget.style.foregroundHex ?? '#F8F9FA',
    );
    _drawerBgHexCtrl = TextEditingController(
      text: widget.style.drawerBgHex ?? '#181B24',
    );
    _aspectWCtrl = TextEditingController(
      text: '${widget.bucketLayout.effectiveAspectWidth(widget.bucket)}',
    );
    _aspectHCtrl = TextEditingController(
      text: '${widget.bucketLayout.effectiveAspectHeight(widget.bucket)}',
    );
  }

  @override
  void didUpdateWidget(covariant LayoutStyleInspectorContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style.bgHex != widget.style.bgHex &&
        widget.style.bgHex != null &&
        _bgHexCtrl.text.trim() != widget.style.bgHex) {
      _bgHexCtrl.text = widget.style.bgHex!;
    }
    if (oldWidget.style.surfaceHex != widget.style.surfaceHex &&
        widget.style.surfaceHex != null &&
        _surfaceHexCtrl.text.trim() != widget.style.surfaceHex) {
      _surfaceHexCtrl.text = widget.style.surfaceHex!;
    }
    if (oldWidget.style.accentHex != widget.style.accentHex &&
        widget.style.accentHex != null &&
        _accentHexCtrl.text.trim() != widget.style.accentHex) {
      _accentHexCtrl.text = widget.style.accentHex!;
    }
    if (oldWidget.style.foregroundHex != widget.style.foregroundHex &&
        widget.style.foregroundHex != null &&
        _fgHexCtrl.text.trim() != widget.style.foregroundHex) {
      _fgHexCtrl.text = widget.style.foregroundHex!;
    }
    if (oldWidget.style.drawerBgHex != widget.style.drawerBgHex &&
        widget.style.drawerBgHex != null &&
        _drawerBgHexCtrl.text.trim() != widget.style.drawerBgHex) {
      _drawerBgHexCtrl.text = widget.style.drawerBgHex!;
    }
    final oldW = oldWidget.bucketLayout.effectiveAspectWidth(oldWidget.bucket);
    final oldH = oldWidget.bucketLayout.effectiveAspectHeight(oldWidget.bucket);
    final newW = widget.bucketLayout.effectiveAspectWidth(widget.bucket);
    final newH = widget.bucketLayout.effectiveAspectHeight(widget.bucket);
    if (oldWidget.bucket != widget.bucket || oldW != newW) {
      if (int.tryParse(_aspectWCtrl.text.trim()) != newW) {
        _aspectWCtrl.text = '$newW';
      }
    }
    if (oldWidget.bucket != widget.bucket || oldH != newH) {
      if (int.tryParse(_aspectHCtrl.text.trim()) != newH) {
        _aspectHCtrl.text = '$newH';
      }
    }
  }

  @override
  void dispose() {
    _bgHexCtrl.dispose();
    _surfaceHexCtrl.dispose();
    _accentHexCtrl.dispose();
    _fgHexCtrl.dispose();
    _drawerBgHexCtrl.dispose();
    _aspectWCtrl.dispose();
    _aspectHCtrl.dispose();
    super.dispose();
  }

  void _applyCustomAspect() {
    final w = int.tryParse(_aspectWCtrl.text.trim());
    final h = int.tryParse(_aspectHCtrl.text.trim());
    if (w != null && h != null && w > 0 && h > 0) {
      widget.onUpdateBucketAspectRatio(w.clamp(1, 64), h.clamp(1, 64));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final style = widget.style;
    final bucket = widget.bucket;
    final bucketLayout = widget.bucketLayout;
    final showScrimSlider =
        style.bgMode == WorkspaceBgMode.ambientBlur ||
        style.bgMode == WorkspaceBgMode.coverBlur ||
        style.bgMode == WorkspaceBgMode.ambientGradient ||
        style.bgMode == WorkspaceBgMode.coverDominant ||
        style.bgMode == WorkspaceBgMode.coverSecondary;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      children: [
        Row(
          children: [
            Icon(LucideIcons.layoutGrid, size: 15, color: c.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.wsCanvasAndTheme,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
            ),
            if (!style.isDefault)
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 26),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  AppHaptics.selection();
                  widget.onUpdateStyle(const WorkspaceStyleConfig());
                },
                child: Text(l10n.commonReset, style: const TextStyle(fontSize: 11)),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // 1. Background
        _SectionLabel(l10n.wsBackgroundSection),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceBgMode.values)
              ChoiceChip(
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.bgMode == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (mode == WorkspaceBgMode.staticColor) {
                    final hex =
                        parseWorkspaceHexColor(_bgHexCtrl.text) != null
                        ? _bgHexCtrl.text.trim()
                        : _bgSwatches.first;
                    widget.onUpdateStyle(
                      style.copyWith(bgMode: mode, bgHex: hex),
                    );
                  } else {
                    widget.onUpdateStyle(style.copyWith(bgMode: mode));
                  }
                },
              ),
          ],
        ),
        if (style.bgMode == WorkspaceBgMode.staticColor) ...[
          const SizedBox(height: 8),
          _StyleColorPickerBlock(
            swatches: _bgSwatches,
            currentHex: style.bgHex,
            controller: _bgHexCtrl,
            onPickHex: (hex) => widget.onUpdateStyle(
              style.copyWith(bgMode: WorkspaceBgMode.staticColor, bgHex: hex),
            ),
          ),
        ],
        if (style.bgMode == WorkspaceBgMode.coverBlur) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                l10n.wsBlurStrength,
                style: TextStyle(fontSize: 11, color: c.dim),
              ),
              const Spacer(),
              Text(
                '${style.effectiveBgBlur.round()}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: c.text,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              key: const Key('preset-bg-blur-slider'),
              min: WorkspaceStyleConfig.minBgBlur,
              max: WorkspaceStyleConfig.maxBgBlur,
              divisions: 48,
              value: style.effectiveBgBlur,
              onChanged: (v) =>
                  widget.onUpdateStyle(style.copyWith(bgBlur: v)),
            ),
          ),
        ],
        if (showScrimSlider) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                l10n.wsScrimIntensity,
                style: TextStyle(fontSize: 11, color: c.dim),
              ),
              const Spacer(),
              Text(
                '${(style.clampedBgScrim * 100).round()}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: c.text,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              min: WorkspaceStyleConfig.minBgScrim,
              max: WorkspaceStyleConfig.maxBgScrim,
              divisions: 18,
              value: style.clampedBgScrim,
              onChanged: (v) => widget.onUpdateStyle(style.copyWith(bgScrim: v)),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Divider(height: 1, color: c.line),
        const SizedBox(height: 12),

        // 2. Canvas & Grid (Aspect Ratio, Overlap, Grid Density, Padding, Gap, Radius)
        Row(
          children: [
            _SectionLabel(l10n.wsCanvasAndGrid),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.line),
              ),
              child: Text(
                bucketLayout.aspectLabel(bucket),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: bucketLayout.hasCustomAspect ? c.accent : c.text,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.wsBucketDefaultGrid(
            editorBucketShortLocalizedLabel(l10n, bucket),
            bucket.aspectRatioLabel,
            bucket.gridBadge,
          ),
          style: TextStyle(fontSize: 10.5, color: c.dim),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _aspectWCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: c.text,
                ),
                decoration: InputDecoration(
                  labelText: l10n.wsDimWidthShort,
                  isDense: true,
                  filled: true,
                  fillColor: c.bg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: c.line),
                  ),
                ),
                onChanged: (_) => _applyCustomAspect(),
                onSubmitted: (_) => _applyCustomAspect(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                ':',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.dim,
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: _aspectHCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: c.text,
                ),
                decoration: InputDecoration(
                  labelText: l10n.wsDimHeightShort,
                  isDense: true,
                  filled: true,
                  fillColor: c.bg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: c.line),
                  ),
                ),
                onChanged: (_) => _applyCustomAspect(),
                onSubmitted: (_) => _applyCustomAspect(),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                side: BorderSide(color: c.line),
                foregroundColor: bucketLayout.hasCustomAspect ? c.text : c.faint,
              ),
              onPressed: bucketLayout.hasCustomAspect
                  ? () {
                      AppHaptics.selection();
                      widget.onUpdateBucketAspectRatio(null, null);
                    }
                  : null,
              child: Text(l10n.commonReset, style: const TextStyle(fontSize: 11)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _CompactSwitchRow(
          key: const Key('layout-allow-overlap-switch'),
          label: l10n.wsAllowOverlappingTiles,
          subtitle: l10n.wsAllowOverlappingTilesSubtitle,
          value: bucketLayout.allowOverlap,
          onChanged: (v) => widget.onUpdateAllowOverlap?.call(v),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              l10n.wsSnapGridDensity,
              style: TextStyle(fontSize: 11, color: c.dim),
            ),
            const Spacer(),
            Text(
              bucketLayout.gridBadge(bucket),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: bucketLayout.clampedGridScale > 1 ? c.accent : c.text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          key: const Key('layout-grid-scale-segmented'),
          showSelectedIcon: false,
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 6),
            ),
            textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 11)),
          ),
          segments: const [
            ButtonSegment<int>(value: 1, label: Text('1×')),
            ButtonSegment<int>(value: 2, label: Text('2×')),
            ButtonSegment<int>(value: 3, label: Text('3×')),
            ButtonSegment<int>(value: 4, label: Text('4×')),
          ],
          selected: <int>{bucketLayout.clampedGridScale},
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) {
              AppHaptics.selection();
              widget.onUpdateGridScale?.call(sel.first);
            }
          },
        ),
        const SizedBox(height: 8),
        _CompactSliderRow(
          sliderKey: const Key('layout-canvas-padding-slider'),
          label: l10n.wsCanvasPadding,
          valueLabel: l10n.wsPxValue('${style.clampedCanvasPadding.round()}'),
          value: style.clampedCanvasPadding.clamp(0.0, 36.0),
          min: 0.0,
          max: 36.0,
          divisions: 18,
          onChanged: (v) =>
              widget.onUpdateStyle(style.copyWith(canvasPadding: v)),
        ),
        _CompactSliderRow(
          sliderKey: const Key('layout-tile-gap-slider'),
          label: l10n.wsTileGap,
          valueLabel: l10n.wsPxValue('${style.clampedTileGap.round()}'),
          value: style.clampedTileGap.clamp(0.0, 24.0),
          min: 0.0,
          max: 24.0,
          divisions: 12,
          onChanged: (v) => widget.onUpdateStyle(style.copyWith(tileGap: v)),
        ),
        _CompactSliderRow(
          sliderKey: const Key('layout-tile-radius-slider'),
          label: l10n.wsCornerRadius,
          valueLabel: l10n.wsPxValue('${style.clampedTileRadius.round()}'),
          value: style.clampedTileRadius.clamp(0.0, 24.0),
          min: 0.0,
          max: 24.0,
          divisions: 12,
          onChanged: (v) => widget.onUpdateStyle(style.copyWith(tileRadius: v)),
        ),

        // 3. Appearance & Colors (Surfaces, Accent, Text & Icons)
        const SizedBox(height: 16),
        Divider(height: 1, color: c.line),
        const SizedBox(height: 12),
        _SectionLabel(l10n.wsSurfacesAndPanels),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceSurfaceMode.values)
              ChoiceChip(
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.surfaceMode == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (mode == WorkspaceSurfaceMode.staticColor) {
                    final hex =
                        parseWorkspaceHexColor(_surfaceHexCtrl.text) != null
                        ? _surfaceHexCtrl.text.trim()
                        : _surfaceSwatches.first;
                    widget.onUpdateStyle(
                      style.copyWith(surfaceMode: mode, surfaceHex: hex),
                    );
                  } else {
                    widget.onUpdateStyle(style.copyWith(surfaceMode: mode));
                  }
                },
              ),
          ],
        ),
        if (style.surfaceMode == WorkspaceSurfaceMode.staticColor) ...[
          const SizedBox(height: 8),
          _StyleColorPickerBlock(
            swatches: _surfaceSwatches,
            currentHex: style.surfaceHex,
            controller: _surfaceHexCtrl,
            onPickHex: (hex) => widget.onUpdateStyle(
              style.copyWith(
                surfaceMode: WorkspaceSurfaceMode.staticColor,
                surfaceHex: hex,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Accent & Buttons
        _SectionLabel(l10n.wsAccentAndButtons),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceAccentMode.values)
              ChoiceChip(
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.accentMode == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (mode == WorkspaceAccentMode.staticColor) {
                    final hex =
                        parseWorkspaceHexColor(_accentHexCtrl.text) != null
                        ? _accentHexCtrl.text.trim()
                        : _accentSwatches.first;
                    widget.onUpdateStyle(
                      style.copyWith(accentMode: mode, accentHex: hex),
                    );
                  } else {
                    widget.onUpdateStyle(style.copyWith(accentMode: mode));
                  }
                },
              ),
          ],
        ),
        if (style.accentMode == WorkspaceAccentMode.staticColor) ...[
          const SizedBox(height: 8),
          _StyleColorPickerBlock(
            swatches: _accentSwatches,
            currentHex: style.accentHex,
            controller: _accentHexCtrl,
            onPickHex: (hex) => widget.onUpdateStyle(
              style.copyWith(
                accentMode: WorkspaceAccentMode.staticColor,
                accentHex: hex,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Text & Icons
        _SectionLabel(l10n.wsTextAndIcons),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceForegroundMode.values)
              ChoiceChip(
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.foregroundMode == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (mode == WorkspaceForegroundMode.staticColor) {
                    final hex =
                        parseWorkspaceHexColor(_fgHexCtrl.text) != null
                        ? _fgHexCtrl.text.trim()
                        : _fgSwatches.first;
                    widget.onUpdateStyle(
                      style.copyWith(foregroundMode: mode, foregroundHex: hex),
                    );
                  } else {
                    widget.onUpdateStyle(style.copyWith(foregroundMode: mode));
                  }
                },
              ),
          ],
        ),
        if (style.foregroundMode == WorkspaceForegroundMode.staticColor) ...[
          const SizedBox(height: 8),
          _StyleColorPickerBlock(
            swatches: _fgSwatches,
            currentHex: style.foregroundHex,
            controller: _fgHexCtrl,
            onPickHex: (hex) => widget.onUpdateStyle(
              style.copyWith(
                foregroundMode: WorkspaceForegroundMode.staticColor,
                foregroundHex: hex,
              ),
            ),
          ),
        ],

        // 4. Player Chrome
        const SizedBox(height: 16),
        Divider(height: 1, color: c.line),
        const SizedBox(height: 12),
        _SectionLabel(l10n.wsPlayerChrome),
        const SizedBox(height: 6),
        Text(l10n.wsHeaderStyle, style: TextStyle(fontSize: 11, color: c.dim)),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceHeaderStyle.values)
              ChoiceChip(
                key: Key('layout-header-style-${mode.id}'),
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.headerStyle == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  widget.onUpdateStyle(style.copyWith(headerStyle: mode));
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(l10n.wsBottomQueueBar, style: TextStyle(fontSize: 11, color: c.dim)),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceBottomDrawerMode.values)
              ChoiceChip(
                key: Key('layout-bottom-drawer-${mode.id}'),
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.bottomDrawerMode == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  widget.onUpdateStyle(style.copyWith(bottomDrawerMode: mode));
                },
              ),
          ],
        ),

        // 5. Pullout Drawer & Bar Styling
        const SizedBox(height: 16),
        Divider(height: 1, color: c.line),
        const SizedBox(height: 12),
        _SectionLabel(l10n.wsPulloutDrawerStyling),
        const SizedBox(height: 6),
        Text(
          l10n.wsDrawerBackground,
          style: TextStyle(fontSize: 11, color: c.dim),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mode in WorkspaceDrawerBgMode.values)
              ChoiceChip(
                key: Key('layout-drawer-bg-${mode.id}'),
                label: Text(
                  mode.localizedLabel(l10n),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                selected: style.drawerBgMode == mode,
                onSelected: (_) {
                  AppHaptics.selection();
                  if (mode == WorkspaceDrawerBgMode.staticColor) {
                    final hex =
                        parseWorkspaceHexColor(_drawerBgHexCtrl.text) != null
                        ? _drawerBgHexCtrl.text.trim()
                        : _surfaceSwatches.first;
                    widget.onUpdateStyle(
                      style.copyWith(drawerBgMode: mode, drawerBgHex: hex),
                    );
                  } else {
                    widget.onUpdateStyle(style.copyWith(drawerBgMode: mode));
                  }
                },
              ),
          ],
        ),
        if (style.drawerBgMode == WorkspaceDrawerBgMode.staticColor) ...[
          const SizedBox(height: 8),
          _StyleColorPickerBlock(
            swatches: _surfaceSwatches,
            currentHex: style.drawerBgHex,
            controller: _drawerBgHexCtrl,
            onPickHex: (hex) => widget.onUpdateStyle(
              style.copyWith(
                drawerBgMode: WorkspaceDrawerBgMode.staticColor,
                drawerBgHex: hex,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        _TileColorOverrideEditor(
          fieldKey: const Key('layout-drawer-fg'),
          label: l10n.wsDrawerTextColor,
          currentHex: style.drawerFgHex,
          swatches: _fgSwatches,
          onChanged: (hex) => widget.onUpdateStyle(
            hex == null
                ? style.copyWith(clearDrawerFgHex: true)
                : style.copyWith(drawerFgHex: hex),
          ),
        ),
        const SizedBox(height: 10),
        _TileColorOverrideEditor(
          fieldKey: const Key('layout-drawer-accent'),
          label: l10n.wsDrawerAccentColor,
          currentHex: style.drawerAccentHex,
          swatches: _accentSwatches,
          onChanged: (hex) => widget.onUpdateStyle(
            hex == null
                ? style.copyWith(clearDrawerAccentHex: true)
                : style.copyWith(drawerAccentHex: hex),
          ),
        ),
        const SizedBox(height: 8),
        _CompactSliderRow(
          sliderKey: const Key('layout-drawer-opacity-slider'),
          label: l10n.wsDrawerOpacity,
          valueLabel: '${(style.clampedDrawerOpacity * 100).round()}%',
          value: style.clampedDrawerOpacity,
          min: WorkspaceStyleConfig.minDrawerOpacity,
          max: WorkspaceStyleConfig.maxDrawerOpacity,
          divisions: 16,
          onChanged: (v) =>
              widget.onUpdateStyle(style.copyWith(drawerOpacity: v)),
        ),
        _CompactSliderRow(
          sliderKey: const Key('layout-drawer-radius-slider'),
          label: l10n.wsDrawerCornerRadius,
          valueLabel: l10n.wsPxValue('${style.clampedDrawerRadius.round()}'),
          value: style.clampedDrawerRadius,
          min: WorkspaceStyleConfig.minDrawerRadius,
          max: WorkspaceStyleConfig.maxDrawerRadius,
          divisions: 16,
          onChanged: (v) =>
              widget.onUpdateStyle(style.copyWith(drawerRadius: v)),
        ),
      ],
    );
  }
}

class _StyleColorPickerBlock extends StatelessWidget {
  const _StyleColorPickerBlock({
    required this.swatches,
    required this.currentHex,
    required this.controller,
    required this.onPickHex,
  });

  final List<String> swatches;
  final String? currentHex;
  final TextEditingController controller;
  final ValueChanged<String> onPickHex;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final hex in swatches)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  AppHaptics.selection();
                  controller.text = hex;
                  onPickHex(hex);
                },
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: parseWorkspaceHexColor(hex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          (currentHex ?? '').toUpperCase() == hex.toUpperCase()
                          ? c.accent
                          : c.line,
                      width:
                          (currentHex ?? '').toUpperCase() == hex.toUpperCase()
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
          controller: controller,
          style: TextStyle(
            fontSize: 12,
            fontFamily: 'monospace',
            color: c.text,
          ),
          decoration: InputDecoration(
            labelText: context.l10n.wsHexColorHint,
            isDense: true,
            filled: true,
            fillColor: c.bg,
            border: OutlineInputBorder(borderSide: BorderSide(color: c.line)),
          ),
          onChanged: (val) {
            if (parseWorkspaceHexColor(val) != null) {
              onPickHex(val.trim());
            }
          },
        ),
      ],
    );
  }
}

/// Non-blocking mobile bottom sheet for editing canvas & theme settings.
Future<void> showMobileStyleInspectorSheet({
  required BuildContext context,
  required WorkspaceAspectBucket bucket,
  required ValueListenable<WorkspaceStyleConfig> styleNotifier,
  required ValueListenable<WorkspaceBucketLayout> bucketLayoutNotifier,
  required ValueChanged<WorkspaceStyleConfig> onUpdateStyle,
  required void Function(int? width, int? height) onUpdateBucketAspectRatio,
  ValueChanged<bool>? onUpdateAllowOverlap,
  ValueChanged<int>? onUpdateGridScale,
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
      initialChildSize: 0.56,
      minChildSize: 0.34,
      maxChildSize: 0.88,
      builder: (ctx, scrollController) {
        final c = ctx.colors;
        return ValueListenableBuilder<WorkspaceStyleConfig>(
          valueListenable: styleNotifier,
          builder: (ctx, style, _) {
            return ValueListenableBuilder<WorkspaceBucketLayout>(
              valueListenable: bucketLayoutNotifier,
              builder: (ctx, bucketLayout, _) {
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
                      child: LayoutStyleInspectorContent(
                        bucket: bucket,
                        bucketLayout: bucketLayout,
                        style: style,
                        scrollController: scrollController,
                        onUpdateStyle: onUpdateStyle,
                        onUpdateBucketAspectRatio: onUpdateBucketAspectRatio,
                        onUpdateAllowOverlap: onUpdateAllowOverlap,
                        onUpdateGridScale: onUpdateGridScale,
                      ),
                    ),
                  ],
                );
              },
            );
          },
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
    super.key,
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

class _LayerIconButton extends StatelessWidget {
  const _LayerIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(icon, size: 14, color: c.text),
        ),
      ),
    );
  }
}

class _CompactSliderRow extends StatelessWidget {
  const _CompactSliderRow({
    required this.sliderKey,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.trailingAction,
  });

  final Key sliderKey;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: c.dim)),
            const Spacer(),
            if (trailingAction != null) ...[
              trailingAction!,
              const SizedBox(width: 4),
            ],
            Text(
              valueLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: c.text,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
          ),
          child: Slider(
            key: sliderKey,
            min: min,
            max: max,
            divisions: divisions,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _TileColorOverrideEditor extends StatefulWidget {
  const _TileColorOverrideEditor({
    required this.fieldKey,
    required this.label,
    required this.currentHex,
    required this.swatches,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final String? currentHex;
  final List<String> swatches;
  final ValueChanged<String?> onChanged;

  @override
  State<_TileColorOverrideEditor> createState() =>
      _TileColorOverrideEditorState();
}

class _TileColorOverrideEditorState extends State<_TileColorOverrideEditor> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentHex ?? '');
  }

  @override
  void didUpdateWidget(covariant _TileColorOverrideEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextText = widget.currentHex ?? '';
    if (oldWidget.currentHex != widget.currentHex &&
        _ctrl.text.trim() != nextText) {
      _ctrl.text = nextText;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final parsed = parseWorkspaceHexColor(widget.currentHex);
    final hasOverride = widget.currentHex != null && widget.currentHex!.isNotEmpty;

    return Column(
      key: widget.fieldKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (parsed != null)
              Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: parsed,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.line),
                ),
              ),
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(fontSize: 11, color: c.dim),
              ),
            ),
            if (hasOverride)
              InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  AppHaptics.selection();
                  _ctrl.clear();
                  widget.onChanged(null);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  child: Text(
                    l10n.commonAuto,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                ),
              )
            else
              Text(
                l10n.commonAuto,
                style: TextStyle(fontSize: 10, color: c.faint),
              ),
          ],
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final hex in widget.swatches)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  AppHaptics.selection();
                  _ctrl.text = hex;
                  widget.onChanged(hex);
                },
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: parseWorkspaceHexColor(hex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          (widget.currentHex ?? '').toUpperCase() ==
                              hex.toUpperCase()
                          ? c.accent
                          : c.line,
                      width:
                          (widget.currentHex ?? '').toUpperCase() ==
                              hex.toUpperCase()
                          ? 2
                          : 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _ctrl,
          style: TextStyle(
            fontSize: 11.5,
            fontFamily: 'monospace',
            color: c.text,
          ),
          decoration: InputDecoration(
            hintText: l10n.wsAutoHexHint,
            hintStyle: TextStyle(fontSize: 11, color: c.faint),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),
            filled: true,
            fillColor: c.elevated,
            border: OutlineInputBorder(borderSide: BorderSide(color: c.line)),
          ),
          onChanged: (val) {
            final trimmed = val.trim();
            if (trimmed.isEmpty) {
              widget.onChanged(null);
            } else if (parseWorkspaceHexColor(trimmed) != null) {
              widget.onChanged(trimmed);
            }
          },
        ),
      ],
    );
  }
}

class _CustomIconPickerGrid extends StatelessWidget {
  const _CustomIconPickerGrid({
    required this.selectedKey,
    required this.allowAuto,
    required this.onSelected,
  });

  final String? selectedKey;
  final bool allowAuto;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        if (allowAuto)
          ChoiceChip(
            label: Text(
              context.l10n.commonAuto,
              style: const TextStyle(fontSize: 10.5),
            ),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            selected: selectedKey == null || selectedKey!.isEmpty,
            onSelected: (_) {
              AppHaptics.selection();
              onSelected(null);
            },
          ),
        for (final entry in kWorkspaceCustomIcons.entries)
          Tooltip(
            message: entry.key,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                AppHaptics.selection();
                onSelected(entry.key);
              },
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: selectedKey == entry.key ? c.accent : c.bg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selectedKey == entry.key ? c.accent : c.line,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  entry.value,
                  size: 14,
                  color: selectedKey == entry.key ? c.onAccent : c.text,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TriStateChips extends StatelessWidget {
  const _TriStateChips({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool? value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: c.dim)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final opt in [
              (null, l10n.commonAuto),
              (true, l10n.wsTriShow),
              (false, l10n.wsTriHide),
            ])
              ChoiceChip(
                label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                selected: value == opt.$1,
                onSelected: (_) {
                  AppHaptics.selection();
                  onChanged(opt.$1);
                },
              ),
          ],
        ),
      ],
    );
  }
}

IconData _defaultIconForAction(String actionId) => switch (actionId) {
  'dismiss' => LucideIcons.chevronDown,
  'playPause' => LucideIcons.play,
  'previous' => LucideIcons.skipBack,
  'next' => LucideIcons.skipForward,
  'shuffle' => LucideIcons.shuffle,
  'repeat' => LucideIcons.repeat,
  'skipBack15' => LucideIcons.rotateCcw,
  'skipForward15' => LucideIcons.rotateCw,
  'favorite' => LucideIcons.heart,
  'more' => LucideIcons.ellipsisVertical,
  'queue' => LucideIcons.listMusic,
  'lyrics' => LucideIcons.micVocal,
  'devices' => LucideIcons.monitorSpeaker,
  'cast' => LucideIcons.cast,
  'speed' => LucideIcons.gauge,
  'sleepTimer' => LucideIcons.timer,
  'quality' => LucideIcons.sparkles,
  'equalizer' => LucideIcons.slidersVertical,
  'addToPlaylist' => LucideIcons.listPlus,
  'share' => LucideIcons.share2,
  'mute' => LucideIcons.volumeX,
  'layoutSwitch' => LucideIcons.layers,
  'layoutBack' => LucideIcons.undo2,
  'editLayout' => LucideIcons.pencil,
  _ => LucideIcons.mousePointerClick,
};
