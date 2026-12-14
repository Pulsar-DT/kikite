import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/equalizer.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../player/lyrics_view.dart';
import '../player/player_widgets.dart';
import '../sessions/sessions_sheet.dart';
import 'workspace_layout.dart';

/// Player Layout Editor & embedded modular player renderer — aspect-ratio-aware
/// snapped grid with live Kikite modules and full drag/resize/preset/JSON
/// customization.
class ModularWorkspaceScreen extends ConsumerStatefulWidget {
  const ModularWorkspaceScreen({
    super.key,
    this.embeddedInPlayer = false,
    this.initialEditMode = false,
    this.layoutIdOverride,
    this.onSwitchLayout,
  });

  /// When `true`, renders cleanly inside [ExpandedPlayerScreen] without the
  /// layout editor toolbar and with translucent tiles over the ambience backdrop.
  final bool embeddedInPlayer;

  /// When `true`, opens directly in interactive drag/resize edit mode (used
  /// when launched from Settings → Player Layout → Customize Layout).
  final bool initialEditMode;

  /// Optional layout ID override used when [embeddedInPlayer] is true (e.g.
  /// when a Layout Button swapped to another preset).
  final String? layoutIdOverride;

  /// Invoked when a [WorkspaceModuleType.layoutSwitch] tile is tapped in the
  /// player.
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  ConsumerState<ModularWorkspaceScreen> createState() =>
      _ModularWorkspaceScreenState();
}

class _ModularWorkspaceScreenState
    extends ConsumerState<ModularWorkspaceScreen> {
  late bool _editMode = widget.initialEditMode && !widget.embeddedInPlayer;
  WorkspaceAspectBucket? _previewBucketOverride;

  // Active drag or resize preview state.
  String? _activeTileId;
  WorkspaceTile? _previewTile;
  Offset _dragAccum = Offset.zero;
  WorkspaceTile? _dragOriginTile;
  WorkspaceAspectBucket? _interactionBucket;
  bool _isResizing = false;

  void _toggleEditMode() {
    AppHaptics.selection();
    setState(() {
      _editMode = !_editMode;
      _clearInteraction();
    });
  }

  void _clearInteraction() {
    _activeTileId = null;
    _previewTile = null;
    _dragAccum = Offset.zero;
    _dragOriginTile = null;
    _interactionBucket = null;
    _isResizing = false;
  }

  Future<void> _showSavePresetDialog(BuildContext context) async {
    final saved = await showSavePlayerLayoutPresetDialog(context, ref);
    if (saved != null && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Saved preset "${saved.name}"')),
      );
    }
  }

  Future<void> _showShareImportDialog(BuildContext context) async {
    await showImportExportPlayerLayoutDialog(context, ref);
  }

  static Color? _parseHexColor(String? raw) {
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

  Color _resolveTileBackground(WorkspaceTile tile, AppColors c) {
    switch (tile.backgroundStyle) {
      case 'transparent':
        return Colors.transparent;
      case 'translucent':
        return c.elevated.withValues(alpha: 0.52);
      case 'solid':
        return c.elevated;
      case 'accent':
        return c.accent.withValues(alpha: 0.14);
      case 'custom':
        return _parseHexColor(tile.customBgHex) ??
            (widget.embeddedInPlayer ? c.bg.withValues(alpha: 0.42) : c.bg);
      default:
        return widget.embeddedInPlayer ? c.bg.withValues(alpha: 0.42) : c.bg;
    }
  }

  Future<void> _showTileSettingsDialog(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile tile,
  ) async {
    var bgStyle = tile.backgroundStyle;
    var showBorder = tile.showBorder;
    var titleStyle = tile.titleStyle;
    var lyricsOnly = tile.lyricsOnly;
    var targetLayout = tile.targetLayoutId;
    var backSteps = tile.backSteps;
    var buttonIcon = tile.buttonIcon;
    final buttonLabelController = TextEditingController(text: tile.buttonLabel);
    final hexController = TextEditingController(
      text: tile.customBgHex ?? '#1A1C22',
    );
    final savedPresets = sortSavedPlayerLayoutPresets(
      ref.read(workspaceLayoutProvider).savedPresets,
    );
    final validTargetIds = <String>[
      kLayoutSwitchBackTarget,
      ...kAllPlayerLayoutIds,
      for (final p in savedPresets) p.id,
    ];
    if (!validTargetIds.contains(targetLayout)) {
      targetLayout = 'lyrics_focus';
    }
    const swatchHexes = <String>[
      '#121418',
      '#1E2230',
      '#24182B',
      '#122624',
      '#2B1C14',
      '#000000',
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final c = ctx.colors;
          return AlertDialog(
            backgroundColor: c.elevated,
            title: Row(
              children: [
                Icon(tile.type.icon, size: 18, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${tile.type.label} Options',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Background',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.dim,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final opt in const [
                          ('default', 'Default'),
                          ('transparent', 'Transparent'),
                          ('translucent', 'Frosted'),
                          ('solid', 'Solid'),
                          ('accent', 'Accent'),
                          ('custom', 'Custom Color'),
                        ])
                          ChoiceChip(
                            label: Text(
                              opt.$2,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: bgStyle == opt.$1,
                            onSelected: (_) =>
                                setDialogState(() => bgStyle = opt.$1),
                          ),
                      ],
                    ),
                    if (bgStyle == 'custom') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final hex in swatchHexes)
                            InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => setDialogState(
                                () => hexController.text = hex,
                              ),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: _parseHexColor(hex),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        hexController.text.toUpperCase() == hex
                                        ? c.accent
                                        : c.line,
                                    width:
                                        hexController.text.toUpperCase() == hex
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
                        controller: hexController,
                        decoration: InputDecoration(
                          labelText: 'Hex color (#RRGGBB or #AARRGGBB)',
                          isDense: true,
                          filled: true,
                          fillColor: c.bg,
                          border: OutlineInputBorder(
                            borderSide: BorderSide(color: c.line),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text(
                        'Show tile border',
                        style: TextStyle(fontSize: 13),
                      ),
                      value: showBorder,
                      onChanged: (v) => setDialogState(() => showBorder = v),
                    ),
                    if (tile.type == WorkspaceModuleType.artwork) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Title & cover display',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.dim,
                        ),
                      ),
                      const SizedBox(height: 8),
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
                              label: Text(
                                opt.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: titleStyle == opt.$1,
                              onSelected: (_) =>
                                  setDialogState(() => titleStyle = opt.$1),
                            ),
                        ],
                      ),
                    ],
                    if (tile.type == WorkspaceModuleType.lyrics) ...[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Lyrics-only mode',
                          style: TextStyle(fontSize: 13),
                        ),
                        subtitle: Text(
                          'Hide provider header & controls for pure lyrics',
                          style: TextStyle(fontSize: 11, color: c.dim),
                        ),
                        value: lyricsOnly,
                        onChanged: (v) => setDialogState(() => lyricsOnly = v),
                      ),
                    ],
                    if (tile.type == WorkspaceModuleType.layoutSwitch) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Target layout preset',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.dim,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: targetLayout,
                        isExpanded: true,
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: c.bg,
                          border: OutlineInputBorder(
                            borderSide: BorderSide(color: c.line),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: kLayoutSwitchBackTarget,
                            child: Text('Go Back (pop layouts)'),
                          ),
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
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() {
                              targetLayout = v;
                              if (v == kLayoutSwitchBackTarget &&
                                  buttonIcon == 'layers') {
                                buttonIcon = 'back';
                              }
                            });
                          }
                        },
                      ),
                      if (targetLayout == kLayoutSwitchBackTarget) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Back steps',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.dim,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final opt in const [
                              (1, 'Back 1'),
                              (2, 'Back 2'),
                              (3, 'Back 3'),
                              (0, 'Primary (All)'),
                            ])
                              ChoiceChip(
                                label: Text(
                                  opt.$2,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                selected: backSteps == opt.$1,
                                onSelected: (_) =>
                                    setDialogState(() => backSteps = opt.$1),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        'Button icon',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.dim,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final iconKey in _layoutButtonIcons.keys)
                            ChoiceChip(
                              label: Icon(
                                _layoutButtonIcons[iconKey],
                                size: 15,
                                color: buttonIcon == iconKey
                                    ? c.onAccent
                                    : c.text,
                              ),
                              selected: buttonIcon == iconKey,
                              onSelected: (_) =>
                                  setDialogState(() => buttonIcon = iconKey),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: buttonLabelController,
                        decoration: InputDecoration(
                          labelText: 'Custom label (optional)',
                          hintText: targetLayout == kLayoutSwitchBackTarget
                              ? (backSteps <= 0
                                    ? 'Home'
                                    : backSteps == 1
                                    ? 'Back'
                                    : 'Back $backSteps')
                              : playerLayoutLabel(
                                  targetLayout,
                                  savedPresets: savedPresets,
                                ),
                          isDense: true,
                          filled: true,
                          fillColor: c.bg,
                          border: OutlineInputBorder(
                            borderSide: BorderSide(color: c.line),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final nextConfig = <String, dynamic>{
                    if (bgStyle != 'default') 'bgStyle': bgStyle,
                    if (bgStyle == 'custom' &&
                        _parseHexColor(hexController.text) != null)
                      'bgColor': hexController.text.trim(),
                    if (!showBorder) 'showBorder': false,
                    if (tile.type == WorkspaceModuleType.artwork &&
                        titleStyle != 'below')
                      'titleStyle': titleStyle,
                    if (tile.type == WorkspaceModuleType.lyrics && lyricsOnly)
                      'lyricsOnly': true,
                    if (tile.type == WorkspaceModuleType.layoutSwitch) ...{
                      'targetLayout': targetLayout,
                      if (targetLayout == kLayoutSwitchBackTarget &&
                          backSteps != 1)
                        'backSteps': backSteps,
                      if (buttonIcon != 'layers') 'buttonIcon': buttonIcon,
                      if (buttonLabelController.text.trim().isNotEmpty)
                        'buttonLabel': buttonLabelController.text.trim(),
                    },
                  };
                  ref
                      .read(workspaceLayoutProvider.notifier)
                      .updateTileConfig(bucket, tile.id, nextConfig);
                  unawaited(
                    ref
                        .read(settingsProvider.notifier)
                        .setExpandedPlayerLayout(WorkspacePreset.custom.id),
                  );
                  Navigator.of(ctx).pop();
                },
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );
    hexController.dispose();
    buttonLabelController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final layoutState = ref.watch(workspaceLayoutProvider);
    final watchedPlayerLayoutId = ref.watch(
      settingsProvider.select((s) => s.expandedPlayerLayout),
    );
    final activePlayerLayoutId =
        widget.layoutIdOverride ?? watchedPlayerLayoutId;

    final content = LayoutBuilder(
      builder: (context, outerConstraints) {
        final toolbarHeight = widget.embeddedInPlayer ? 0.0 : 46.0;
        final availHeight = math.max(
          1.0,
          outerConstraints.maxHeight - toolbarHeight,
        );
        final availWidth = math.max(1.0, outerConstraints.maxWidth);
        final autoBucket = WorkspaceAspectBucket.fromSize(
          availWidth,
          availHeight,
        );
        final bucket = (!widget.embeddedInPlayer && _previewBucketOverride != null)
            ? _previewBucketOverride!
            : autoBucket;
        final double canvasWidth;
        final double canvasHeight;
        if (!widget.embeddedInPlayer && _previewBucketOverride != null) {
          // Use canonical logical-dp reference viewports so phone/tablet
          // previews match real high-DPI device proportions on desktop.
          final refSize = switch (_previewBucketOverride!) {
            WorkspaceAspectBucket.portrait => const Size(390, 694),
            WorkspaceAspectBucket.square => const Size(760, 760),
            WorkspaceAspectBucket.landscape => const Size(1280, 720),
            WorkspaceAspectBucket.ultrawide => const Size(1680, 720),
          };
          canvasWidth = refSize.width;
          canvasHeight = refSize.height;
        } else {
          canvasWidth = availWidth;
          canvasHeight = availHeight;
        }
        final activeSavedPreset = isSavedPlayerLayoutId(activePlayerLayoutId)
            ? layoutState.savedPresetById(activePlayerLayoutId)
            : null;
        final activePreset = WorkspacePreset.tryFromId(activePlayerLayoutId);
        final WorkspaceBucketLayout bucketLayout;
        if (widget.embeddedInPlayer && activeSavedPreset != null) {
          bucketLayout = activeSavedPreset.layoutFor(bucket);
        } else if (widget.embeddedInPlayer &&
            activePreset != null &&
            activePreset != WorkspacePreset.custom) {
          bucketLayout = WorkspaceBucketLayout(
            preset: activePreset,
            tiles: presetTilesFor(activePreset, bucket),
          );
        } else {
          bucketLayout = layoutState.layoutFor(bucket);
        }

        // Clear stale drag/resize preview state if the aspect bucket,
        // edit mode, or active tile layout changed mid-interaction.
        if (_activeTileId != null || _previewTile != null) {
          final bucketChanged =
              _interactionBucket != null && _interactionBucket != bucket;
          final matchingTile = _activeTileId == null
              ? null
              : bucketLayout.tiles
                    .where((t) => t.id == _activeTileId)
                    .firstOrNull;
          final tileChanged =
              matchingTile == null ||
              (_dragOriginTile != null && matchingTile != _dragOriginTile);
          if (!_editMode || bucketChanged || tileChanged) {
            _clearInteraction();
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.embeddedInPlayer)
              _WorkspaceToolbar(
                bucket: bucket,
                previewBucketOverride: _previewBucketOverride,
                onSelectPreviewBucket: (next) {
                  AppHaptics.selection();
                  setState(() {
                    _previewBucketOverride = next;
                    _clearInteraction();
                  });
                },
                layout: bucketLayout,
                activeLayoutId: activePlayerLayoutId,
                savedPresets: layoutState.savedPresets,
                editMode: _editMode,
                onBack: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    context.go('/settings');
                  }
                },
                onSelectPresetId: (id) {
                  AppHaptics.selection();
                  if (_activeTileId != null || _previewTile != null) {
                    setState(_clearInteraction);
                  }
                  if (isSavedPlayerLayoutId(id)) {
                    ref
                        .read(workspaceLayoutProvider.notifier)
                        .applySavedPreset(id);
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setExpandedPlayerLayout(id),
                    );
                    return;
                  }
                  final preset = WorkspacePreset.tryFromId(id);
                  if (preset != null && preset != WorkspacePreset.custom) {
                    ref
                        .read(workspaceLayoutProvider.notifier)
                        .selectPreset(bucket, preset);
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setExpandedPlayerLayout(preset.id),
                    );
                  }
                },
                onToggleEditMode: _toggleEditMode,
                onAddModule: (type) {
                  AppHaptics.light();
                  if (_activeTileId != null || _previewTile != null) {
                    setState(_clearInteraction);
                  }
                  final added = ref
                      .read(workspaceLayoutProvider.notifier)
                      .addModule(bucket, type, requireFreeSlot: true);
                  if (added) {
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setExpandedPlayerLayout(WorkspacePreset.custom.id),
                    );
                  } else if (context.mounted) {
                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'No free space on this grid. Remove or resize a module first.',
                        ),
                      ),
                    );
                  }
                },
                onSavePreset: () => unawaited(_showSavePresetDialog(context)),
                onOpenShareImportDialog: () =>
                    unawaited(_showShareImportDialog(context)),
                onResetPreset: () {
                  AppHaptics.light();
                  if (_activeTileId != null || _previewTile != null) {
                    setState(_clearInteraction);
                  }
                  ref
                      .read(workspaceLayoutProvider.notifier)
                      .resetPreset(bucket);
                },
              ),
            Expanded(
              child: (!widget.embeddedInPlayer && _previewBucketOverride != null)
                  ? ColoredBox(
                      color: c.shellSurface,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: Container(
                              width: canvasWidth,
                              height: canvasHeight,
                              decoration: BoxDecoration(
                                color: c.bg,
                                border: Border.all(
                                  color: c.accentLine,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: _buildGridCanvas(
                                context: context,
                                bucket: bucket,
                                layout: bucketLayout,
                                width: canvasWidth,
                                height: canvasHeight,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : _buildGridCanvas(
                      context: context,
                      bucket: bucket,
                      layout: bucketLayout,
                      width: canvasWidth,
                      height: canvasHeight,
                    ),
            ),
          ],
        );
      },
    );

    if (widget.embeddedInPlayer) {
      return content;
    }
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(child: content),
    );
  }

  Widget _buildGridCanvas({
    required BuildContext context,
    required WorkspaceAspectBucket bucket,
    required WorkspaceBucketLayout layout,
    required double width,
    required double height,
  }) {
    final c = context.colors;
    final cellW = width / bucket.cols;
    final cellH = height / bucket.rows;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_editMode)
            IgnorePointer(
              child: CustomPaint(
                painter: _SnapGridPainter(
                  cols: bucket.cols,
                  rows: bucket.rows,
                  lineColor: c.line.withValues(alpha: 0.45),
                ),
              ),
            ),
          if (layout.tiles.isEmpty)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.layoutGrid, size: 32, color: c.faint),
                  const SizedBox(height: 10),
                  Text(
                    'Empty player layout',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.dim,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _editMode = true);
                    },
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Add modules'),
                  ),
                ],
              ),
            ),
          for (final tile in layout.tiles)
            _buildPositionedTile(
              context: context,
              bucket: bucket,
              layout: layout,
              tile: tile,
              cellW: cellW,
              cellH: cellH,
            ),
          if (_editMode && _previewTile != null)
            Positioned(
              left: _previewTile!.col * cellW,
              top: _previewTile!.row * cellH,
              width: _previewTile!.colSpan * cellW,
              height: _previewTile!.rowSpan * cellH,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: c.accentDim.withValues(alpha: 0.35),
                    border: Border.all(color: c.accent, width: 1.5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPositionedTile({
    required BuildContext context,
    required WorkspaceAspectBucket bucket,
    required WorkspaceBucketLayout layout,
    required WorkspaceTile tile,
    required double cellW,
    required double cellH,
  }) {
    final c = context.colors;
    final isInteracting = _activeTileId == tile.id;
    final displayTile = (isInteracting && _previewTile != null)
        ? _previewTile!
        : tile;

    final left = displayTile.col * cellW;
    final top = displayTile.row * cellH;
    final tileW = displayTile.colSpan * cellW;
    final tileH = displayTile.rowSpan * cellH;

    final moduleBody = _WorkspaceModuleBody(
      key: ValueKey('body_${tile.id}'),
      tile: tile,
      onSwitchLayout: widget.onSwitchLayout,
    );
    final tileBg = _resolveTileBackground(tile, c);
    final borderColor = widget.embeddedInPlayer
        ? c.line.withValues(alpha: 0.35)
        : c.line;

    return Positioned(
      key: ValueKey('tile_${tile.id}'),
      left: left,
      top: top,
      width: tileW,
      height: tileH,
      child: Padding(
        padding: _editMode ? const EdgeInsets.all(2) : EdgeInsets.zero,
        child: Container(
          decoration: _editMode
              ? BoxDecoration(
                  color: tileBg == Colors.transparent ? c.bg : tileBg,
                  border: Border.all(
                    color: isInteracting ? c.accent : c.accentLine,
                    width: isInteracting ? 1.5 : 1,
                  ),
                )
              : BoxDecoration(
                  color: tileBg,
                  border: tile.showBorder
                      ? Border(
                          right: BorderSide(color: borderColor, width: 1),
                          bottom: BorderSide(color: borderColor, width: 1),
                        )
                      : null,
                ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_editMode)
                    GestureDetector(
                      key: ValueKey('drag_${tile.id}'),
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (_) {
                        setState(() {
                          _activeTileId = tile.id;
                          _dragOriginTile = tile;
                          _previewTile = tile;
                          _dragAccum = Offset.zero;
                          _interactionBucket = bucket;
                          _isResizing = false;
                        });
                      },
                      onPanUpdate: (details) {
                        if (_dragOriginTile == null || _isResizing) return;
                        _dragAccum += details.delta;
                        final dCol = (_dragAccum.dx / cellW).round();
                        final dRow = (_dragAccum.dy / cellH).round();
                        final snapped = snapTilePosition(
                          _dragOriginTile!,
                          layout.tiles,
                          targetCol: _dragOriginTile!.col + dCol,
                          targetRow: _dragOriginTile!.row + dRow,
                          cols: bucket.cols,
                          rows: bucket.rows,
                        );
                        if (snapped != _previewTile) {
                          setState(() => _previewTile = snapped);
                        }
                      },
                      onPanEnd: (_) {
                        final target = _previewTile;
                        final id = tile.id;
                        setState(_clearInteraction);
                        if (target != null && target != tile) {
                          ref
                              .read(workspaceLayoutProvider.notifier)
                              .moveTile(bucket, id, target.col, target.row);
                          unawaited(
                            ref
                                .read(settingsProvider.notifier)
                                .setExpandedPlayerLayout(
                                  WorkspacePreset.custom.id,
                                ),
                          );
                        }
                      },
                      onPanCancel: () => setState(_clearInteraction),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Container(
                          height: 26,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: c.elevated,
                            border: Border(bottom: BorderSide(color: c.line)),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.gripVertical,
                                size: 13,
                                color: c.dim,
                              ),
                              const SizedBox(width: 4),
                              Icon(tile.type.icon, size: 12, color: c.accent),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  tile.type.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.text,
                                  ),
                                ),
                              ),
                              InkWell(
                                key: ValueKey('config_${tile.id}'),
                                onTap: () {
                                  AppHaptics.selection();
                                  unawaited(
                                    _showTileSettingsDialog(
                                      context,
                                      bucket,
                                      tile,
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: Icon(
                                    LucideIcons.settings2,
                                    size: 13,
                                    color: tile.config.isNotEmpty
                                        ? c.accent
                                        : c.dim,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              InkWell(
                                key: ValueKey('remove_${tile.id}'),
                                onTap: () {
                                  AppHaptics.light();
                                  ref
                                      .read(workspaceLayoutProvider.notifier)
                                      .removeTile(bucket, tile.id);
                                  unawaited(
                                    ref
                                        .read(settingsProvider.notifier)
                                        .setExpandedPlayerLayout(
                                          WorkspacePreset.custom.id,
                                        ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: Icon(
                                    LucideIcons.x,
                                    size: 13,
                                    color: c.dim,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    key: ValueKey('body_slot_${tile.id}'),
                    child: IgnorePointer(
                      ignoring: _editMode,
                      child: Opacity(
                        opacity: _editMode ? 0.72 : 1.0,
                        child: ClipRect(child: moduleBody),
                      ),
                    ),
                  ),
                ],
              ),
              if (_editMode)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (_) {
                      setState(() {
                        _activeTileId = tile.id;
                        _dragOriginTile = tile;
                        _previewTile = tile;
                        _dragAccum = Offset.zero;
                        _interactionBucket = bucket;
                        _isResizing = true;
                      });
                    },
                    onPanUpdate: (details) {
                      if (_dragOriginTile == null || !_isResizing) return;
                      _dragAccum += details.delta;
                      final dColSpan = (_dragAccum.dx / cellW).round();
                      final dRowSpan = (_dragAccum.dy / cellH).round();
                      final snapped = snapTileResize(
                        _dragOriginTile!,
                        layout.tiles,
                        targetColSpan: _dragOriginTile!.colSpan + dColSpan,
                        targetRowSpan: _dragOriginTile!.rowSpan + dRowSpan,
                        cols: bucket.cols,
                        rows: bucket.rows,
                      );
                      if (snapped != _previewTile) {
                        setState(() => _previewTile = snapped);
                      }
                    },
                    onPanEnd: (_) {
                      final target = _previewTile;
                      final id = tile.id;
                      setState(_clearInteraction);
                      if (target != null && target != tile) {
                        ref
                            .read(workspaceLayoutProvider.notifier)
                            .resizeTile(
                              bucket,
                              id,
                              target.colSpan,
                              target.rowSpan,
                            );
                        unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setExpandedPlayerLayout(
                                WorkspacePreset.custom.id,
                              ),
                        );
                      }
                    },
                    onPanCancel: () => setState(_clearInteraction),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeDownRight,
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.bottomRight,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: c.elevated.withValues(alpha: 0.9),
                          border: Border(
                            top: BorderSide(color: c.accentLine),
                            left: BorderSide(color: c.accentLine),
                          ),
                        ),
                        child: Icon(
                          LucideIcons.moveDiagonal2,
                          size: 12,
                          color: c.accent,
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

class _WorkspaceToolbar extends StatelessWidget {
  const _WorkspaceToolbar({
    required this.bucket,
    required this.previewBucketOverride,
    required this.onSelectPreviewBucket,
    required this.layout,
    required this.activeLayoutId,
    required this.savedPresets,
    required this.editMode,
    required this.onBack,
    required this.onSelectPresetId,
    required this.onToggleEditMode,
    required this.onAddModule,
    required this.onSavePreset,
    required this.onOpenShareImportDialog,
    required this.onResetPreset,
  });

  final WorkspaceAspectBucket bucket;
  final WorkspaceAspectBucket? previewBucketOverride;
  final ValueChanged<WorkspaceAspectBucket?> onSelectPreviewBucket;
  final WorkspaceBucketLayout layout;
  final String activeLayoutId;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final bool editMode;
  final VoidCallback? onBack;
  final ValueChanged<String> onSelectPresetId;
  final VoidCallback onToggleEditMode;
  final ValueChanged<WorkspaceModuleType> onAddModule;
  final VoidCallback onSavePreset;
  final VoidCallback onOpenShareImportDialog;
  final VoidCallback onResetPreset;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sortedSavedPresets = sortSavedPlayerLayoutPresets(savedPresets);
    final dropdownIds = <String>[
      for (final preset in WorkspacePreset.builtInPresets) preset.id,
      for (final saved in sortedSavedPresets) saved.id,
      if (layout.preset == WorkspacePreset.custom ||
          !WorkspacePreset.builtInPresets.any((p) => p.id == activeLayoutId) &&
              !sortedSavedPresets.any((p) => p.id == activeLayoutId))
        WorkspacePreset.custom.id,
    ];
    final selectedId = dropdownIds.contains(activeLayoutId)
        ? activeLayoutId
        : (dropdownIds.contains(layout.preset.id)
              ? layout.preset.id
              : WorkspacePreset.foobarStudio.id);

    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 900;
          return Row(
            children: [
              if (onBack != null) ...[
                IconButton(
                  tooltip: 'Back to Settings',
                  visualDensity: VisualDensity.compact,
                  onPressed: onBack,
                  icon: Icon(LucideIcons.arrowLeft, size: 16, color: c.text),
                ),
                const SizedBox(width: 4),
              ],
              if (!compact) ...[
                Icon(LucideIcons.layoutGrid, size: 15, color: c.accent),
                const SizedBox(width: 8),
                Text(
                  'Player Layout',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  tooltip: 'Switch screen shape to edit (e.g. Phone on Desktop)',
                  color: c.elevated,
                  onSelected: (val) {
                    if (val == 'auto') {
                      onSelectPreviewBucket(null);
                    } else {
                      final target = WorkspaceAspectBucket.values.firstWhere(
                        (b) => b.id == val,
                        orElse: () => bucket,
                      );
                      onSelectPreviewBucket(target);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      value: 'auto',
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.monitorSmartphone,
                            size: 14,
                            color: previewBucketOverride == null
                                ? c.accent
                                : c.dim,
                          ),
                          const SizedBox(width: 8),
                          const Text('Auto (This Window)'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    for (final b in WorkspaceAspectBucket.values)
                      PopupMenuItem<String>(
                        value: b.id,
                        child: Row(
                          children: [
                            Icon(
                              switch (b) {
                                WorkspaceAspectBucket.portrait =>
                                  LucideIcons.smartphone,
                                WorkspaceAspectBucket.square =>
                                  LucideIcons.tablet,
                                WorkspaceAspectBucket.landscape =>
                                  LucideIcons.monitor,
                                WorkspaceAspectBucket.ultrawide =>
                                  LucideIcons.tv,
                              },
                              size: 14,
                              color: previewBucketOverride == b
                                  ? c.accent
                                  : c.dim,
                            ),
                            const SizedBox(width: 8),
                            Text('${b.label} (${b.gridBadge})'),
                          ],
                        ),
                      ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: previewBucketOverride != null
                            ? c.accent
                            : c.line,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          previewBucketOverride == null
                              ? '${bucket.label} ${bucket.gridBadge}'
                              : 'Preview: ${bucket.label} ${bucket.gridBadge}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: previewBucketOverride != null
                                ? c.accent
                                : c.dim,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(LucideIcons.chevronDown, size: 11, color: c.dim),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const ValueKey('workspace_preset_dropdown'),
                  value: selectedId,
                  isDense: true,
                  dropdownColor: c.elevated,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: c.text,
                  ),
                  items: [
                    for (final preset in WorkspacePreset.builtInPresets)
                      DropdownMenuItem<String>(
                        value: preset.id,
                        child: Text(preset.label),
                      ),
                    for (final saved in sortedSavedPresets)
                      DropdownMenuItem<String>(
                        value: saved.id,
                        child: Text(
                          saved.name,
                          style: isSubLayoutName(saved.name)
                              ? TextStyle(color: c.dim)
                              : null,
                        ),
                      ),
                    if (dropdownIds.contains(WorkspacePreset.custom.id))
                      const DropdownMenuItem<String>(
                        value: 'custom',
                        child: Text('Custom'),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null && value != WorkspacePreset.custom.id) {
                      onSelectPresetId(value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!editMode)
                          OutlinedButton.icon(
                            key: const ValueKey('workspace_edit_button'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              side: BorderSide(color: c.line),
                              foregroundColor: c.text,
                            ),
                            onPressed: onToggleEditMode,
                            icon: const Icon(
                              LucideIcons.slidersHorizontal,
                              size: 14,
                            ),
                            label: const Text(
                              'Edit layout',
                              style: TextStyle(fontSize: 12),
                            ),
                          )
                        else ...[
                          PopupMenuButton<WorkspaceModuleType>(
                            key: const ValueKey('workspace_add_module_button'),
                            tooltip: 'Add module',
                            color: c.elevated,
                            onSelected: onAddModule,
                            itemBuilder: (_) => [
                              for (final type in WorkspaceModuleType.values)
                                PopupMenuItem<WorkspaceModuleType>(
                                  value: type,
                                  child: Row(
                                    children: [
                                      Icon(
                                        type.icon,
                                        size: 15,
                                        color: c.accent,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          type.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: c.text,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: c.line),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.plus, size: 13, color: c.text),
                                const SizedBox(width: 4),
                                Text(
                                  compact ? 'Add' : 'Add module',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: c.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (!compact) ...[
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: c.dim,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: onSavePreset,
                            icon: const Icon(LucideIcons.bookmarkPlus, size: 13),
                            label: const Text(
                              'Save',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: c.dim,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: onOpenShareImportDialog,
                            icon: const Icon(LucideIcons.clipboardCopy, size: 13),
                            label: const Text(
                              'Share',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: c.dim,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: onResetPreset,
                            icon: const Icon(LucideIcons.rotateCcw, size: 13),
                            label: const Text(
                              'Reset',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ] else ...[
                          IconButton(
                            tooltip: 'Save preset',
                            visualDensity: VisualDensity.compact,
                            onPressed: onSavePreset,
                            icon: Icon(
                              LucideIcons.bookmarkPlus,
                              size: 15,
                              color: c.dim,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Export / Import Base64',
                            visualDensity: VisualDensity.compact,
                            onPressed: onOpenShareImportDialog,
                            icon: Icon(
                              LucideIcons.clipboardCopy,
                              size: 15,
                              color: c.dim,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Reset preset',
                            visualDensity: VisualDensity.compact,
                            onPressed: onResetPreset,
                            icon: Icon(
                              LucideIcons.rotateCcw,
                              size: 15,
                              color: c.dim,
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        FilledButton(
                          key: const ValueKey('workspace_done_button'),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            backgroundColor: c.accent,
                            foregroundColor: c.onAccent,
                          ),
                          onPressed: onToggleEditMode,
                          child: const Text(
                            'Done',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SnapGridPainter extends CustomPainter {
  const _SnapGridPainter({
    required this.cols,
    required this.rows,
    required this.lineColor,
  });

  final int cols;
  final int rows;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    final cellW = size.width / cols;
    final cellH = size.height / rows;
    for (var c = 1; c < cols; c++) {
      final x = c * cellW;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var r = 1; r < rows; r++) {
      final y = r * cellH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnapGridPainter oldDelegate) =>
      oldDelegate.cols != cols ||
      oldDelegate.rows != rows ||
      oldDelegate.lineColor != lineColor;
}

class _WorkspaceModuleBody extends StatelessWidget {
  const _WorkspaceModuleBody({
    super.key,
    required this.tile,
    this.onSwitchLayout,
  });

  final WorkspaceTile tile;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  Widget build(BuildContext context) {
    switch (tile.type) {
      case WorkspaceModuleType.artwork:
        return _ArtworkModule(titleStyle: tile.titleStyle);
      case WorkspaceModuleType.transport:
        return const _TransportModule();
      case WorkspaceModuleType.queue:
        return const _QueueModule();
      case WorkspaceModuleType.lyrics:
        return _LyricsModule(lyricsOnly: tile.lyricsOnly);
      case WorkspaceModuleType.visualizer:
        return const _VisualizerModule();
      case WorkspaceModuleType.equalizer:
        return const _EqualizerModule();
      case WorkspaceModuleType.audioSpecs:
        return const _AudioSpecsModule();
      case WorkspaceModuleType.sessions:
        return const _SessionsModule();
      case WorkspaceModuleType.library:
        return const _LibraryModule();
      case WorkspaceModuleType.layoutSwitch:
        return _LayoutSwitchModule(
          tile: tile,
          onSwitchLayout: onSwitchLayout,
        );
    }
  }
}

const Map<String, IconData> _layoutButtonIcons = <String, IconData>{
  'layers': LucideIcons.layers,
  'back': LucideIcons.undo2,
  'mic': LucideIcons.micVocal,
  'sliders': LucideIcons.slidersVertical,
  'disc': LucideIcons.disc3,
  'list': LucideIcons.listMusic,
  'wave': LucideIcons.audioWaveform,
  'grid': LucideIcons.layoutGrid,
};

class _LayoutSwitchModule extends ConsumerWidget {
  const _LayoutSwitchModule({
    required this.tile,
    this.onSwitchLayout,
  });

  final WorkspaceTile tile;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final savedPresets = ref.watch(
      workspaceLayoutProvider.select((s) => s.savedPresets),
    );
    final targetId = tile.targetLayoutId;
    final defaultLabel = targetId == kLayoutSwitchBackTarget
        ? (tile.backSteps <= 0
              ? 'Home'
              : tile.backSteps == 1
              ? 'Back'
              : 'Back ${tile.backSteps}')
        : playerLayoutLabel(targetId, savedPresets: savedPresets);
    final label = tile.buttonLabel.isNotEmpty ? tile.buttonLabel : defaultLabel;
    final icon = _layoutButtonIcons[tile.buttonIcon] ?? LucideIcons.layers;

    return LayoutBuilder(
      builder: (context, constraints) {
        final iconOnly = constraints.maxWidth < 90;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onSwitchLayout == null
                ? null
                : () {
                    AppHaptics.selection();
                    onSwitchLayout!(targetId, backSteps: tile.backSteps);
                  },
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: iconOnly
                    ? Icon(icon, size: 18, color: c.accent)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 16, color: c.accent),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shared flat hairline section header for workspace panels.
class _PanelHeader extends StatelessWidget {
  const _PanelHeader({
    required this.title,
    this.icon,
    this.trailing,
  });

  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c.dim),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: c.dim,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Artwork Module (resize-aware: cover-only / horizontal / vertical)
// ---------------------------------------------------------------------------

class _ArtworkModule extends ConsumerWidget {
  const _ArtworkModule({this.titleStyle = 'below'});

  final String titleStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final track = ref.watch(playbackProvider.select((p) => p.currentTrack));

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        if (track == null) {
          if (titleStyle == 'title_only') return const SizedBox.shrink();
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.disc3,
                    size: math.min(36.0, math.min(w, h) * 0.4).clamp(16.0, 36.0),
                    color: c.faint,
                  ),
                  if (h >= 72) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Nothing playing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.dim),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        // Cover-only mode (either configured or tiny tile).
        if (titleStyle == 'hidden' || h < 76 || w < 110) {
          final artSize = math.max(24.0, math.min(w, h) - 12);
          return Center(
            child: CoverArtView(
              coverIdOrUrl: track.coverArt,
              size: artSize,
              radius: AppTokens.radiusSm,
            ),
          );
        }

        final artistNav = track.navigableArtists.isNotEmpty
            ? track.navigableArtists.first
            : null;

        // Title-only typography mode.
        if (titleStyle == 'title_only') {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: h >= 110 ? 18 : 14,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                if (track.formattedArtist.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    track.formattedArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.dim),
                  ),
                ],
                if (h >= 96 && track.album.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    track.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.faint),
                  ),
                ],
              ],
            ),
          );
        }

        // Title overlay mode: full cover art with bottom gradient scrim.
        if (titleStyle == 'overlay') {
          final artSize = math.max(44.0, math.min(w, h) - 12);
          return Center(
            child: SizedBox(
              width: artSize,
              height: artSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverArtView(
                      coverIdOrUrl: track.coverArt,
                      size: artSize,
                      radius: AppTokens.radiusMd,
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 24, 10, 8),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xCC000000)],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            if (track.formattedArtist.isNotEmpty)
                              Text(
                                track.formattedArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Horizontal mode when wide & short.
        if (w > h * 1.25 && h < 190) {
          final artSize = math.max(40.0, h - 20).clamp(40.0, 140.0);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                CoverArtView(
                  coverIdOrUrl: track.coverArt,
                  size: artSize,
                  radius: AppTokens.radiusMd,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      if (track.formattedArtist.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: artistNav != null && artistNav.id.isNotEmpty
                              ? () {
                                  ref
                                      .read(playerSurfaceProvider.notifier)
                                      .collapseToMini();
                                  unawaited(
                                    context.push('/artist/${artistNav.id}'),
                                  );
                                }
                              : null,
                          child: Text(
                            track.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: c.dim),
                          ),
                        ),
                      ],
                      if (h >= 110 && track.album.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: track.albumId.isNotEmpty
                              ? () {
                                  ref
                                      .read(playerSurfaceProvider.notifier)
                                      .collapseToMini();
                                  unawaited(
                                    context.push('/album/${track.albumId}'),
                                  );
                                }
                              : null,
                          child: Text(
                            track.album,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: c.faint),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Vertical mode for tall or balanced tiles.
        final showAlbum = h >= 210 && track.album.isNotEmpty;
        final textBlockH = showAlbum ? 62.0 : 44.0;
        final artSize = math
            .min(w - 24, h - textBlockH - 24)
            .clamp(44.0, 340.0);

        return Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: CoverArtView(
                  coverIdOrUrl: track.coverArt,
                  size: artSize,
                  radius: AppTokens.radiusMd,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
              if (track.formattedArtist.isNotEmpty)
                GestureDetector(
                  onTap: artistNav != null && artistNav.id.isNotEmpty
                      ? () {
                          ref
                              .read(playerSurfaceProvider.notifier)
                              .collapseToMini();
                          unawaited(context.push('/artist/${artistNav.id}'));
                        }
                      : null,
                  child: Text(
                    track.formattedArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
                ),
              if (showAlbum)
                GestureDetector(
                  onTap: track.albumId.isNotEmpty
                      ? () {
                          ref
                              .read(playerSurfaceProvider.notifier)
                              .collapseToMini();
                          unawaited(context.push('/album/${track.albumId}'));
                        }
                      : null,
                  child: Text(
                    track.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: c.faint),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Transport Module (resize-aware: single-row / stacked / full with volume)
// ---------------------------------------------------------------------------

class _TransportModule extends ConsumerStatefulWidget {
  const _TransportModule();

  @override
  ConsumerState<_TransportModule> createState() => _TransportModuleState();
}

class _TransportModuleState extends ConsumerState<_TransportModule> {
  double? _scrubMs;

  String _fmt(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pb = ref.watch(playbackProvider);
    final ctrl = ref.read(playbackControllerProvider);
    final durationMs = math.max(1.0, pb.duration.inMilliseconds.toDouble());
    final posMs = (_scrubMs ?? pb.position.inMilliseconds.toDouble()).clamp(
      0.0,
      durationMs,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final showShuffleRepeat = w >= 220;
        final showScrubber = h >= 100;
        final showVolume = h >= 175 && w >= 180;

        Widget playButton({double size = 36}) => InkWell(
          borderRadius: BorderRadius.circular(size),
          onTap: () {
            AppHaptics.light();
            unawaited(ctrl.togglePlayPause());
          },
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: c.accent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              pb.playing ? LucideIcons.pause : LucideIcons.play,
              size: size * 0.48,
              color: c.onAccent,
            ),
          ),
        );

        Widget controlsRow() => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showShuffleRepeat)
              IconButton(
                tooltip: 'Shuffle',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                onPressed: () => unawaited(ctrl.toggleShuffle()),
                icon: Icon(
                  LucideIcons.shuffle,
                  size: 15,
                  color: pb.queue.shuffled ? c.accent : c.dim,
                ),
              ),
            IconButton(
              tooltip: 'Previous',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: () => unawaited(ctrl.previous()),
              icon: Icon(LucideIcons.skipBack, size: 17, color: c.text),
            ),
            const SizedBox(width: 4),
            playButton(size: h < 88 ? 32 : 36),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Next',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: () => unawaited(ctrl.next()),
              icon: Icon(LucideIcons.skipForward, size: 17, color: c.text),
            ),
            if (showShuffleRepeat)
              IconButton(
                tooltip: pb.queue.repeatMode.label,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                onPressed: () => unawaited(ctrl.cycleRepeatMode()),
                icon: Icon(
                  pb.queue.repeatMode == RepeatMode.one
                      ? LucideIcons.repeat1
                      : LucideIcons.repeat,
                  size: 15,
                  color: pb.queue.repeatMode == RepeatMode.off
                      ? c.dim
                      : c.accent,
                ),
              ),
          ],
        );

        if (!showScrubber) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(fit: BoxFit.scaleDown, child: controlsRow()),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Text(
                    _fmt(Duration(milliseconds: posMs.round())),
                    style: TextStyle(
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: c.dim,
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 5,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 10,
                        ),
                      ),
                      child: Slider(
                        value: posMs,
                        min: 0,
                        max: durationMs,
                        activeColor: c.accent,
                        inactiveColor: c.line,
                        onChanged: (v) => setState(() => _scrubMs = v),
                        onChangeEnd: (v) {
                          setState(() => _scrubMs = null);
                          unawaited(
                            ctrl.seek(Duration(milliseconds: v.round())),
                          );
                        },
                      ),
                    ),
                  ),
                  Text(
                    _fmt(pb.duration),
                    style: TextStyle(
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: c.dim,
                    ),
                  ),
                ],
              ),
              FittedBox(fit: BoxFit.scaleDown, child: controlsRow()),
              if (showVolume) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    IconButton(
                      tooltip: pb.volume <= 0.01 ? 'Unmute' : 'Mute',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => unawaited(
                        ctrl.setVolume(pb.volume <= 0.01 ? 0.8 : 0.0),
                      ),
                      icon: Icon(
                        pb.volume <= 0.01
                            ? LucideIcons.volumeX
                            : pb.volume < 0.5
                            ? LucideIcons.volume1
                            : LucideIcons.volume2,
                        size: 14,
                        color: c.dim,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2.5,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 4.5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 9,
                          ),
                        ),
                        child: Slider(
                          value: pb.volume.clamp(0.0, 1.0),
                          activeColor: c.accent,
                          inactiveColor: c.line,
                          onChanged: (v) => unawaited(ctrl.setVolume(v)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Queue Module (always scrollable, compact-safe)
// ---------------------------------------------------------------------------

class _QueueModule extends ConsumerWidget {
  const _QueueModule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final queue = ref.watch(playbackProvider.select((p) => p.queue));
    final ctrl = ref.read(playbackControllerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final showHeader = constraints.maxHeight >= 76;
        final compactRow = constraints.maxWidth < 210;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHeader)
              _PanelHeader(
                title: 'QUEUE (${queue.items.length})',
                icon: LucideIcons.listMusic,
                trailing: queue.hasUpNext
                    ? TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 24),
                          foregroundColor: c.dim,
                        ),
                        onPressed: () => unawaited(ctrl.clearUpNext()),
                        child: const Text(
                          'Clear',
                          style: TextStyle(fontSize: 11),
                        ),
                      )
                    : null,
              ),
            Expanded(
              child: queue.items.isEmpty
                  ? Center(
                      child: Text(
                        'Queue is empty',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.dim),
                      ),
                    )
                  : ListView.builder(
                      itemCount: queue.items.length,
                      itemBuilder: (context, index) {
                        final item = queue.items[index];
                        final active = index == queue.currentIndex;
                        return InkWell(
                          onTap: () => unawaited(ctrl.jumpToQueueIndex(index)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? c.accentDim.withValues(alpha: 0.45)
                                  : null,
                              border: Border(
                                bottom: BorderSide(
                                  color: c.line.withValues(alpha: 0.5),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                if (!compactRow) ...[
                                  CoverArtView(
                                    coverIdOrUrl: item.track.coverArt,
                                    size: 30,
                                    radius: 4,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        item.track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: active
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: active ? c.accent : c.text,
                                        ),
                                      ),
                                      if (item.track.formattedArtist.isNotEmpty)
                                        Text(
                                          item.track.formattedArtist,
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
                                if (!compactRow)
                                  IconButton(
                                    tooltip: 'Remove',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 24,
                                      minHeight: 24,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed: () =>
                                        unawaited(ctrl.removeQueueItem(index)),
                                    icon: Icon(
                                      LucideIcons.x,
                                      size: 12,
                                      color: c.faint,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Lyrics Module (live synced LyricsView, clip-safe at any size)
// ---------------------------------------------------------------------------

class _LyricsModule extends StatelessWidget {
  const _LyricsModule({this.lyricsOnly = false});

  final bool lyricsOnly;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            lyricsOnly ||
            constraints.maxHeight < 140 ||
            constraints.maxWidth < 260;
        return ClipRect(child: LyricsView(hideToolbar: compact));
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Visualizer Module (live real-time spectrum bound to visualizerBandsStream)
// ---------------------------------------------------------------------------

class _VisualizerModule extends ConsumerStatefulWidget {
  const _VisualizerModule();

  @override
  ConsumerState<_VisualizerModule> createState() => _VisualizerModuleState();
}

class _VisualizerModuleState extends ConsumerState<_VisualizerModule>
    with SingleTickerProviderStateMixin {
  static const double _attackRatePerSec = 42.0;
  static const double _decayRatePerSec = 10.0;
  static const int _bandCount = 32;

  late final AnimationController _ticker;
  final Stopwatch _clock = Stopwatch();
  int _lastTickUs = 0;

  PlaybackController? _boundController;
  StreamSubscription<List<double>>? _sub;
  bool _acquiredVisualizer = false;
  final List<double> _targetBands = List<double>.filled(_bandCount, 0.0);
  final List<double> _displayBands = List<double>.filled(_bandCount, 0.0);
  bool _playing = false;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _bind(ref.read(playbackControllerProvider));
    _syncPlaying(ref.read(playbackProvider).playing);
  }

  void _bind(PlaybackController ctrl) {
    if (identical(_boundController, ctrl)) {
      if (ctrl.supportsRealVisualizer && !_acquiredVisualizer) {
        _acquiredVisualizer = true;
        unawaited(ctrl.acquireVisualizer());
        _sub = ctrl.visualizerBandsStream.listen(_onBands);
      } else if (!ctrl.supportsRealVisualizer && _acquiredVisualizer) {
        _unbind();
      }
      return;
    }
    _unbind();
    _boundController = ctrl;
    if (!ctrl.supportsRealVisualizer) return;
    _acquiredVisualizer = true;
    unawaited(ctrl.acquireVisualizer());
    _sub = ctrl.visualizerBandsStream.listen(_onBands);
  }

  void _unbind() {
    final hadAcquired = _acquiredVisualizer;
    _acquiredVisualizer = false;
    unawaited(_sub?.cancel());
    _sub = null;
    final ctrl = _boundController;
    _boundController = null;
    if (ctrl != null && hadAcquired) {
      unawaited(ctrl.releaseVisualizer());
    }
  }

  void _onBands(List<double> incoming) {
    if (!mounted) return;
    if (incoming.isEmpty) {
      for (var i = 0; i < _bandCount; i++) {
        _targetBands[i] = 0.0;
      }
    } else if (incoming.length == _bandCount) {
      for (var i = 0; i < _bandCount; i++) {
        _targetBands[i] = incoming[i].clamp(0.0, 1.0);
      }
    } else {
      for (var i = 0; i < _bandCount; i++) {
        final pos = (i * (incoming.length - 1)) / math.max(1, _bandCount - 1);
        final lo = pos.floor().clamp(0, incoming.length - 1);
        final hi = pos.ceil().clamp(0, incoming.length - 1);
        final frac = pos - lo;
        final v = incoming[lo] * (1.0 - frac) + incoming[hi] * frac;
        _targetBands[i] = v.clamp(0.0, 1.0);
      }
    }
    if (_playing && !_disableAnimations && !_ticker.isAnimating) {
      _clock
        ..reset()
        ..start();
      _lastTickUs = 0;
      unawaited(_ticker.repeat());
    }
  }

  void _syncPlaying(bool playing) {
    _playing = playing;
    if (!playing) {
      for (var i = 0; i < _bandCount; i++) {
        _targetBands[i] = 0.0;
      }
    }
    if (_disableAnimations) {
      if (_ticker.isAnimating) _ticker.stop();
      for (var i = 0; i < _bandCount; i++) {
        _displayBands[i] = 0.0;
      }
      return;
    }
    if (playing && !_ticker.isAnimating) {
      _clock
        ..reset()
        ..start();
      _lastTickUs = 0;
      unawaited(_ticker.repeat());
    }
  }

  void _onTick() {
    final nowUs = _clock.elapsedMicroseconds;
    final dtSec = _lastTickUs == 0
        ? (1.0 / 60.0)
        : ((nowUs - _lastTickUs) / 1000000.0).clamp(0.0005, 0.1);
    _lastTickUs = nowUs;

    final attackAlpha = 1.0 - math.exp(-_attackRatePerSec * dtSec);
    final decayAlpha = 1.0 - math.exp(-_decayRatePerSec * dtSec);

    var anyActive = false;
    final active = _playing && !_disableAnimations;
    for (var i = 0; i < _bandCount; i++) {
      final target = active ? _targetBands[i] : 0.0;
      final current = _displayBands[i];
      var next = target > current
          ? current + (target - current) * attackAlpha
          : current + (target - current) * decayAlpha;
      if (next < 0.004) next = 0.0;
      _displayBands[i] = next;
      if (next > 0.0) anyActive = true;
    }
    if (!active && !anyActive && _ticker.isAnimating) {
      _clock.stop();
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _unbind();
    _clock.stop();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final playing = ref.watch(playbackProvider.select((p) => p.playing));
    if (playing != _playing) {
      _syncPlaying(playing);
    }
    final supported =
        ref.read(playbackControllerProvider).supportsRealVisualizer;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showHeader = constraints.maxHeight >= 80;
        final barsToDraw = (constraints.maxWidth / 10).floor().clamp(8, 32);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHeader)
              _PanelHeader(
                title: 'SPECTRUM',
                icon: LucideIcons.audioWaveform,
                trailing: Text(
                  supported ? (playing ? 'LIVE' : 'IDLE') : 'STANDBY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: supported && playing ? c.accent : c.faint,
                  ),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                child: AnimatedBuilder(
                  animation: _ticker,
                  builder: (context, _) => CustomPaint(
                    painter: _SpectrumPainter(
                      bands: _displayBands,
                      barCount: barsToDraw,
                      primary: c.accent,
                      secondary: c.secondary,
                      baselineColor: c.line,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpectrumPainter extends CustomPainter {
  const _SpectrumPainter({
    required this.bands,
    required this.barCount,
    required this.primary,
    required this.secondary,
    required this.baselineColor,
  });

  final List<double> bands;
  final int barCount;
  final Color primary;
  final Color secondary;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || barCount <= 0) return;

    final basePaint = Paint()
      ..color = baselineColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      basePaint,
    );

    final gap = size.width / barCount > 8 ? 3.0 : 1.5;
    final barW = math.max(1.5, (size.width - gap * (barCount - 1)) / barCount);

    for (var i = 0; i < barCount; i++) {
      final srcIdx = ((i * bands.length) / barCount).floor().clamp(
        0,
        bands.length - 1,
      );
      final v = bands[srcIdx].clamp(0.0, 1.0);
      final barH = math.max(2.0, v * (size.height - 2));
      final left = i * (barW + gap);
      final rect = Rect.fromLTWH(left, size.height - barH, barW, barH);
      final t = i / math.max(1, barCount - 1);
      final color = Color.lerp(primary, secondary, t) ?? primary;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
        Paint()..color = v > 0.004 ? color : baselineColor.withValues(alpha: 0.4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpectrumPainter oldDelegate) => true;
}

// ---------------------------------------------------------------------------
// 6. Equalizer Module (resize-aware: hides labels/preset bar when short)
// ---------------------------------------------------------------------------

class _EqualizerModule extends ConsumerWidget {
  const _EqualizerModule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final eq = ref.watch(settingsProvider.select((s) => s.equalizerConfig));
    final notifier = ref.read(settingsProvider.notifier);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final showPresetBar = h >= 115;
        final showFreqLabels = h >= 135;
        final showGainLabels = h >= 185 && w >= 280;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showPresetBar)
              _PanelHeader(
                title: '10-BAND EQ',
                icon: LucideIcons.slidersVertical,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (w >= 260)
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: EqualizerPresets.names.contains(eq.presetName)
                              ? eq.presetName
                              : EqualizerPresets.custom,
                          isDense: true,
                          dropdownColor: c.elevated,
                          style: TextStyle(fontSize: 11, color: c.text),
                          items: [
                            for (final name in EqualizerPresets.names)
                              DropdownMenuItem<String>(
                                value: name,
                                child: Text(name),
                              ),
                            if (!EqualizerPresets.names.contains(eq.presetName))
                              const DropdownMenuItem<String>(
                                value: EqualizerPresets.custom,
                                child: Text(EqualizerPresets.custom),
                              ),
                          ],
                          onChanged: (name) {
                            if (name != null &&
                                name != EqualizerPresets.custom) {
                              unawaited(
                                notifier.setEqualizerConfig(
                                  EqualizerConfig.fromPreset(
                                    name,
                                    enabled: eq.enabled,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    const SizedBox(width: 4),
                    Transform.scale(
                      scale: 0.72,
                      child: Switch(
                        value: eq.enabled,
                        onChanged: (v) => unawaited(
                          notifier.setEqualizerConfig(eq.copyWith(enabled: v)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < kEqualizerBandCount; i++)
                      Expanded(
                        child: Column(
                          children: [
                            if (showGainLabels)
                              Text(
                                '${eq.bandGainsDb[i] >= 0 ? '+' : ''}${eq.bandGainsDb[i].toStringAsFixed(0)}',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: eq.enabled ? c.dim : c.faint,
                                ),
                              ),
                            Expanded(
                              child: RotatedBox(
                                quarterTurns: 3,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2.5,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 4.5,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 8,
                                    ),
                                  ),
                                  child: Slider(
                                    value: eq.bandGainsDb[i].clamp(
                                      kEqualizerMinGainDb,
                                      kEqualizerMaxGainDb,
                                    ),
                                    min: kEqualizerMinGainDb,
                                    max: kEqualizerMaxGainDb,
                                    activeColor:
                                        eq.enabled ? c.accent : c.faint,
                                    inactiveColor: c.line,
                                    onChanged: (v) => unawaited(
                                      notifier.setEqualizerConfig(
                                        eq.withBandGain(i, v).copyWith(
                                          enabled: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (showFreqLabels)
                              Text(
                                kEqualizerBandLabels[i],
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: c.dim,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 7. Audio Specs Module (resize-aware: compact wrap vs full key-value rows)
// ---------------------------------------------------------------------------

class _AudioSpecsModule extends ConsumerWidget {
  const _AudioSpecsModule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          currentTrack: s.currentTrack,
          effectiveQuality: s.effectiveQuality,
          measuredAudioBitrate: s.measuredAudioBitrate,
          qualityChipLabel: s.qualityChipLabel,
          playbackSpeed: s.playbackSpeed,
        ),
      ),
    );
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          replayGainMode: s.replayGainMode,
          audioQuality: s.audioQuality,
          replayGainPreAmpDb: s.replayGainPreAmpDb,
        ),
      ),
    );
    final track = pb.currentTrack;

    final codec = (track?.suffix.isNotEmpty == true
            ? track!.suffix
            : pb.effectiveQuality?.effectiveFormat ?? '—')
        .toUpperCase();
    final srcBitrate = track != null && track.bitRate > 0
        ? '${track.bitRate} kbps'
        : '—';
    final streamBitrate = pb.measuredAudioBitrate != null &&
            pb.measuredAudioBitrate! > 0
        ? '${pb.measuredAudioBitrate!.round()} kbps'
        : pb.effectiveQuality != null &&
              pb.effectiveQuality!.effectiveBitrate > 0
        ? '${pb.effectiveQuality!.effectiveBitrate} kbps'
        : pb.qualityChipLabel;
    final rgTrack = track?.replayGain.trackGain;
    final rgSummary = rgTrack != null
        ? '${settings.replayGainMode.label} (${rgTrack >= 0 ? '+' : ''}${rgTrack.toStringAsFixed(1)} dB)'
        : settings.replayGainMode.label;

    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;

        if (h < 105) {
          return Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SpecPill(label: codec, highlight: true),
                  const SizedBox(width: 6),
                  _SpecPill(label: srcBitrate),
                  const SizedBox(width: 6),
                  _SpecPill(label: pb.qualityChipLabel),
                  const SizedBox(width: 6),
                  _SpecPill(label: 'RG: ${settings.replayGainMode.label}'),
                ],
              ),
            ),
          );
        }

        final rows = <(String, String)>[
          ('Codec / Format', codec),
          ('Source Bitrate', srcBitrate),
          ('Stream Output', streamBitrate),
          ('Quality Preset', settings.audioQuality.label),
          ('ReplayGain', rgSummary),
          if (settings.replayGainPreAmpDb.abs() >= 0.05)
            (
              'RG Pre-Amp',
              '${settings.replayGainPreAmpDb >= 0 ? '+' : ''}${settings.replayGainPreAmpDb.toStringAsFixed(1)} dB',
            ),
          if (pb.playbackSpeed != 1.0)
            ('Speed', '${pb.playbackSpeed.toStringAsFixed(2)}×'),
          if (track != null && track.size > 0)
            ('File Size', '${(track.size / (1024 * 1024)).toStringAsFixed(1)} MB'),
          if (track != null && track.genre.isNotEmpty) ('Genre', track.genre),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _PanelHeader(
              title: 'AUDIO SPECS',
              icon: LucideIcons.activity,
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                itemCount: rows.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: c.line.withValues(alpha: 0.5)),
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: c.dim),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          rows[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpecPill extends StatelessWidget {
  const _SpecPill({required this.label, this.highlight = false});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: highlight ? c.accentDim : c.elevated,
        border: Border.all(color: highlight ? c.accentLine : c.line),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: highlight ? c.accent : c.text,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 8. Sessions & Outputs Module
// ---------------------------------------------------------------------------

class _SessionsModule extends ConsumerWidget {
  const _SessionsModule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final session = ref.watch(sharedSessionProvider);
    final cast = ref.watch(castProvider);
    final ctrl = ref.read(sharedSessionControllerProvider);

    final inSession = session.isInSession;
    final deviceCount = session.session?.devices.length ?? 0;
    final statusHeadline = cast.isConnected
        ? 'Casting to ${cast.connectedDevice?.name ?? 'Chromecast'}'
        : session.isRemoteControlling
        ? 'Controlling ${session.primaryRemoteOutputDevice?.name ?? 'device'}'
        : inSession
        ? 'Session active ($deviceCount devices)'
        : 'Local output · Solo listening';

    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;

        if (h < 95) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(
                  LucideIcons.monitorSpeaker,
                  size: 15,
                  color: inSession || cast.isConnected ? c.accent : c.dim,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    statusHeadline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.text,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => unawaited(showSessionsSheet(context, ref)),
                  child: const Text('Outputs', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _PanelHeader(
              title: 'SESSIONS & OUTPUTS',
              icon: LucideIcons.monitorSpeaker,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          inSession
                              ? LucideIcons.users
                              : LucideIcons.monitorSpeaker,
                          size: 15,
                          color: inSession || cast.isConnected ? c.accent : c.dim,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            statusHeadline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: c.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (session.session?.joinCode.isNotEmpty == true) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Join code: ${session.session!.joinCode}',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: c.dim,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            side: BorderSide(color: c.line),
                            foregroundColor: c.text,
                          ),
                          onPressed: () =>
                              unawaited(showSessionsSheet(context, ref)),
                          icon: const Icon(
                            LucideIcons.monitorSpeaker,
                            size: 13,
                          ),
                          label: const Text(
                            'Manage sessions',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        if (inSession)
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: c.err,
                            ),
                            onPressed: () => unawaited(ctrl.leaveSession()),
                            child: const Text(
                              'Leave',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 9. Library & Search Browser Module (live search + Albums / Artists / Tracks)
// ---------------------------------------------------------------------------

enum _LibraryTab { albums, artists, tracks }

class _LibraryModule extends ConsumerStatefulWidget {
  const _LibraryModule();

  @override
  ConsumerState<_LibraryModule> createState() => _LibraryModuleState();
}

class _LibraryModuleState extends ConsumerState<_LibraryModule> {
  final TextEditingController _searchCtrl = TextEditingController();
  _LibraryTab _tab = _LibraryTab.albums;
  String _query = '';
  Future<SearchResult>? _remoteSearchFuture;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final trimmed = value.trim();
    setState(() {
      _query = trimmed;
      if (trimmed.isEmpty) {
        _remoteSearchFuture = null;
      } else {
        final client = ref.read(subsonicClientProvider);
        _remoteSearchFuture = client?.search3(trimmed);
      }
    });
  }

  Future<void> _playAlbum(Album album) async {
    try {
      final bundle = await ref.read(albumDetailProvider(album.id).future);
      if (bundle.album.songs.isNotEmpty) {
        await ref
            .read(playbackControllerProvider)
            .playTracks(bundle.album.songs);
      }
    } catch (_) {
      // Ignore fetch errors in quick play.
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final overviewAsync = ref.watch(libraryOverviewProvider);
    final ctrl = ref.read(playbackControllerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final showTabs = constraints.maxHeight >= 115;
        final compactRow = constraints.maxWidth < 210;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onQueryChanged,
                style: TextStyle(fontSize: 12, color: c.text),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  hintText: 'Search library…',
                  hintStyle: TextStyle(fontSize: 12, color: c.faint),
                  prefixIcon: Icon(LucideIcons.search, size: 13, color: c.dim),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 24,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 24,
                            minHeight: 24,
                          ),
                          icon: Icon(LucideIcons.x, size: 12, color: c.dim),
                          onPressed: () {
                            _searchCtrl.clear();
                            _onQueryChanged('');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                ),
              ),
            ),
            if (showTabs)
              Container(
                height: 30,
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Row(
                  children: [
                    _tabButton(c, _LibraryTab.albums, 'Albums'),
                    _tabButton(c, _LibraryTab.artists, 'Artists'),
                    _tabButton(c, _LibraryTab.tracks, 'Tracks'),
                  ],
                ),
              ),
            Expanded(
              child: _query.isNotEmpty && _remoteSearchFuture != null
                  ? FutureBuilder<SearchResult>(
                      future: _remoteSearchFuture,
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          );
                        }
                        final res = snap.data ?? const SearchResult();
                        return _buildTabList(
                          context: context,
                          albums: res.albums,
                          artists: res.artists,
                          tracks: res.songs,
                          compactRow: compactRow,
                          ctrl: ctrl,
                        );
                      },
                    )
                  : overviewAsync.when(
                      loading: () => const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      error: (_, _) => Center(
                        child: Text(
                          'Library unavailable',
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                      ),
                      data: (overview) => _buildTabList(
                        context: context,
                        albums: overview.albums,
                        artists: overview.artists,
                        tracks: overview.starred.songs,
                        compactRow: compactRow,
                        ctrl: ctrl,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _tabButton(AppColors c, _LibraryTab tab, String label) {
    final selected = _tab == tab;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = tab),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? c.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? c.accent : c.dim,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabList({
    required BuildContext context,
    required List<Album> albums,
    required List<Artist> artists,
    required List<Track> tracks,
    required bool compactRow,
    required PlaybackController ctrl,
  }) {
    final c = context.colors;

    switch (_tab) {
      case _LibraryTab.albums:
        if (albums.isEmpty) {
          return Center(
            child: Text(
              'No albums',
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
          );
        }
        return ListView.builder(
          itemCount: albums.length,
          itemBuilder: (context, i) {
            final album = albums[i];
            return InkWell(
              onTap: () => unawaited(_playAlbum(album)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: c.line.withValues(alpha: 0.4)),
                  ),
                ),
                child: Row(
                  children: [
                    if (!compactRow) ...[
                      CoverArtView(
                        coverIdOrUrl: album.coverArt,
                        size: 32,
                        radius: 4,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            album.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: c.text),
                          ),
                          if (album.artist.isNotEmpty)
                            Text(
                              album.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10, color: c.dim),
                            ),
                        ],
                      ),
                    ),
                    if (!compactRow)
                      IconButton(
                        tooltip: 'Open album',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          ref
                              .read(playerSurfaceProvider.notifier)
                              .collapseToMini();
                          unawaited(context.push('/album/${album.id}'));
                        },
                        icon: Icon(
                          LucideIcons.chevronRight,
                          size: 13,
                          color: c.faint,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );

      case _LibraryTab.artists:
        if (artists.isEmpty) {
          return Center(
            child: Text(
              'No artists',
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
          );
        }
        return ListView.builder(
          itemCount: artists.length,
          itemBuilder: (context, i) {
            final artist = artists[i];
            return InkWell(
              onTap: () {
                ref.read(playerSurfaceProvider.notifier).collapseToMini();
                unawaited(context.push('/artist/${artist.id}'));
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: c.line.withValues(alpha: 0.4)),
                  ),
                ),
                child: Row(
                  children: [
                    if (!compactRow) ...[
                      CoverArtView(
                        coverIdOrUrl: artist.coverArt,
                        size: 28,
                        isCircular: true,
                        fallbackIcon: LucideIcons.user,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.text),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );

      case _LibraryTab.tracks:
        if (tracks.isEmpty) {
          return Center(
            child: Text(
              _query.isEmpty ? 'No starred tracks' : 'No matching tracks',
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
          );
        }
        return ListView.builder(
          itemCount: tracks.length,
          itemBuilder: (context, i) {
            final track = tracks[i];
            return InkWell(
              onTap: () => unawaited(ctrl.playTrack(track)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: c.line.withValues(alpha: 0.4)),
                  ),
                ),
                child: Row(
                  children: [
                    if (!compactRow) ...[
                      CoverArtView(
                        coverIdOrUrl: track.coverArt,
                        size: 30,
                        radius: 4,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: c.text),
                          ),
                          if (track.formattedArtist.isNotEmpty)
                            Text(
                              track.formattedArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10, color: c.dim),
                            ),
                        ],
                      ),
                    ),
                    if (!compactRow)
                      IconButton(
                        tooltip: 'Add to queue',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => unawaited(ctrl.addToQueue([track])),
                        icon: Icon(LucideIcons.plus, size: 13, color: c.dim),
                      ),
                  ],
                ),
              ),
            );
      },
        );
    }
  }
}

/// Dialog to save the current modular player layout as a named, reusable preset.
Future<SavedPlayerLayoutPreset?> showSavePlayerLayoutPresetDialog(
  BuildContext context,
  WidgetRef ref, {
  String initialName = '',
}) async {
  final controller = TextEditingController(text: initialName);
  String? errorText;
  SavedPlayerLayoutPreset? result;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final c = ctx.colors;
        return AlertDialog(
          backgroundColor: c.elevated,
          title: Row(
            children: [
              Icon(LucideIcons.bookmarkPlus, size: 18, color: c.accent),
              const SizedBox(width: 8),
              const Text('Save Layout Preset', style: TextStyle(fontSize: 16)),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Save your current layout across all screen sizes so you can switch to it anytime or export it.',
                  style: TextStyle(fontSize: 12, color: c.dim),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Preset name',
                    hintText: 'e.g. Desk Lyrics, Compact Studio',
                    filled: true,
                    fillColor: c.bg,
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: c.line),
                    ),
                    errorText: errorText,
                  ),
                  onSubmitted: (_) {
                    final name = controller.text.trim();
                    if (name.isEmpty) {
                      setDialogState(() => errorText = 'Enter a preset name.');
                      return;
                    }
                    result = ref
                        .read(workspaceLayoutProvider.notifier)
                        .saveCurrentAsPreset(name);
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setExpandedPlayerLayout(result!.id),
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = controller.text.trim();
                if (name.isEmpty) {
                  setDialogState(() => errorText = 'Enter a preset name.');
                  return;
                }
                result = ref
                    .read(workspaceLayoutProvider.notifier)
                    .saveCurrentAsPreset(name);
                unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setExpandedPlayerLayout(result!.id),
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    ),
  );
  controller.dispose();
  return result;
}

/// Dialog to export the active (or specified) player layout as a clipboard-safe
/// base64 string, or import a base64 / JSON preset from the clipboard.
Future<SavedPlayerLayoutPreset?> showImportExportPlayerLayoutDialog(
  BuildContext context,
  WidgetRef ref, {
  String? savedPresetId,
  String? exportName,
}) async {
  final notifier = ref.read(workspaceLayoutProvider.notifier);
  final activeId = ref.read(settingsProvider).expandedPlayerLayout;
  final effectiveSavedId =
      savedPresetId ?? (isSavedPlayerLayoutId(activeId) ? activeId : null);
  final effectiveName = exportName ??
      (effectiveSavedId != null
          ? ref
                .read(workspaceLayoutProvider)
                .savedPresetById(effectiveSavedId)
                ?.name
          : playerLayoutLabel(activeId));
  final exportedBase64 = notifier.exportPresetBase64(
    savedPresetId: effectiveSavedId,
    name: effectiveName,
  );

  final controller = TextEditingController(text: exportedBase64);
  String? errorText;
  SavedPlayerLayoutPreset? imported;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final c = ctx.colors;
        return AlertDialog(
          backgroundColor: c.elevated,
          title: Row(
            children: [
              Icon(LucideIcons.clipboardCopy, size: 18, color: c.accent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Export / Import Player Layout',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Copy the base64 code below to share or back up this layout, or paste a base64 layout code from your clipboard to import it as a preset.',
                  style: TextStyle(fontSize: 12, color: c.dim),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controller,
                  maxLines: 6,
                  minLines: 4,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: c.text,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: c.bg,
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: c.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: c.line),
                    ),
                    errorText: errorText,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                unawaited(
                  Clipboard.setData(ClipboardData(text: exportedBase64)),
                );
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text('Layout base64 copied to clipboard'),
                  ),
                );
              },
              icon: const Icon(LucideIcons.copy, size: 15),
              label: const Text('Copy Base64'),
            ),
            TextButton.icon(
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (!ctx.mounted) return;
                final text = data?.text?.trim() ?? '';
                if (text.isEmpty) {
                  setDialogState(() => errorText = 'Clipboard is empty.');
                  return;
                }
                controller.text = text;
                setDialogState(() => errorText = null);
              },
              icon: const Icon(LucideIcons.clipboardPaste, size: 15),
              label: const Text('Paste'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final saved = ref
                    .read(workspaceLayoutProvider.notifier)
                    .importPresetBase64(controller.text);
                if (saved != null) {
                  imported = saved;
                  unawaited(
                    ref
                        .read(settingsProvider.notifier)
                        .setExpandedPlayerLayout(saved.id),
                  );
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(content: Text('Imported preset "${saved.name}"')),
                  );
                } else {
                  setDialogState(() {
                    errorText =
                        'Invalid layout code — paste a valid base64 or JSON layout.';
                  });
                }
              },
              child: const Text('Import'),
            ),
          ],
        );
      },
    ),
  );
  controller.dispose();
  return imported;
}
