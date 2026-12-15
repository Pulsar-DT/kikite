import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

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
import '../../core/desktop/window_controls.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../shared/desktop_window_chrome.dart';
import '../player/ambient_visualizer.dart';
import '../player/lyrics_view.dart';
import '../player/player_widgets.dart';
import '../sessions/sessions_sheet.dart';
import 'layout_editor_inspector.dart';
import 'workspace_layout.dart';

/// Player Layout Editor & embedded modular player renderer — aspect-ratio-aware
/// snapped grid with live Kikite modules and full drag/resize/preset/JSON
/// customization.
class ModularWorkspaceScreen extends ConsumerStatefulWidget {
  const ModularWorkspaceScreen({
    super.key,
    this.embeddedInPlayer = false,
    this.hasExternalTitleBar = false,
    this.initialEditMode = false,
    this.layoutIdOverride,
    this.editingPresetId,
    this.initialBucket,
    this.onSwitchLayout,
  });

  /// When `true`, renders cleanly inside [ExpandedPlayerScreen] without the
  /// layout editor toolbar and with translucent tiles over the ambience backdrop.
  final bool embeddedInPlayer;

  /// When `true`, an outer chrome (such as `_PlayerHeader`) already provides the
  /// desktop frameless titlebar drag area and window control buttons.
  final bool hasExternalTitleBar;

  /// When `true`, opens directly in interactive drag/resize edit mode (used
  /// when launched from Settings → Player Layout → Customize Layout).
  final bool initialEditMode;

  /// Optional layout ID override used when [embeddedInPlayer] is true (e.g.
  /// when a Layout Button swapped to another preset).
  final String? layoutIdOverride;

  /// Optional saved preset ID to edit directly in the layout editor (e.g. from
  /// `/player-layout?id=saved:...`).
  final String? editingPresetId;

  /// Optional initial aspect-ratio bucket to open in the layout editor (e.g.
  /// from `/player-layout?bucket=portrait`).
  final WorkspaceAspectBucket? initialBucket;

  /// Invoked when a [WorkspaceModuleType.layoutSwitch] tile is tapped in the
  /// player.
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  ConsumerState<ModularWorkspaceScreen> createState() =>
      _ModularWorkspaceScreenState();
}

class _ModularWorkspaceScreenState
    extends ConsumerState<ModularWorkspaceScreen> {
  static const int _maxUndoEntries = 50;

  late bool _editMode = widget.initialEditMode && !widget.embeddedInPlayer;
  bool _livePreview = false;
  late WorkspaceAspectBucket? _selectedBucket = widget.initialBucket;
  WorkspaceStyleConfig _fallbackDraftStyle = const WorkspaceStyleConfig();

  // Local draft & undo/redo state for direct layout editing (non-embedded).
  String? _editingPresetId;
  String _editingPresetName = 'Layout';
  bool _draftInitialized = false;
  bool _draftLoadedFromDb = false;
  Map<WorkspaceAspectBucket, WorkspaceBucketLayout> _draftBuckets =
      <WorkspaceAspectBucket, WorkspaceBucketLayout>{};
  String _savedHash = '';
  final List<Map<WorkspaceAspectBucket, WorkspaceBucketLayout>> _undoStack =
      <Map<WorkspaceAspectBucket, WorkspaceBucketLayout>>[];
  final List<Map<WorkspaceAspectBucket, WorkspaceBucketLayout>> _redoStack =
      <Map<WorkspaceAspectBucket, WorkspaceBucketLayout>>[];
  bool _isDirty = false;

  // Selection & inspector panel state.
  String? _selectedTileId;
  final ValueNotifier<WorkspaceTile?> _selectedTileNotifier =
      ValueNotifier<WorkspaceTile?>(null);
  final ValueNotifier<WorkspaceStyleConfig> _styleNotifier =
      ValueNotifier<WorkspaceStyleConfig>(const WorkspaceStyleConfig());
  final ValueNotifier<WorkspaceBucketLayout> _bucketLayoutNotifier =
      ValueNotifier<WorkspaceBucketLayout>(
        WorkspaceBucketLayout.preset(
          WorkspacePreset.foobarStudio,
          WorkspaceAspectBucket.landscape,
        ),
      );
  bool _desktopPanelOpen = true;
  LayoutEditorPanelTab _desktopPanelTab = LayoutEditorPanelTab.modules;

  // Active drag or resize preview state.
  String? _activeTileId;
  WorkspaceTile? _previewTile;
  List<WorkspaceTile>? _previewDragTiles;
  Offset _dragAccum = Offset.zero;
  WorkspaceTile? _dragOriginTile;
  WorkspaceAspectBucket? _interactionBucket;
  bool _isResizing = false;

  @override
  void dispose() {
    _selectedTileNotifier.dispose();
    _styleNotifier.dispose();
    _bucketLayoutNotifier.dispose();
    super.dispose();
  }

  void _clearInteraction() {
    _activeTileId = null;
    _previewTile = null;
    _previewDragTiles = null;
    _dragAccum = Offset.zero;
    _dragOriginTile = null;
    _interactionBucket = null;
    _isResizing = false;
  }

  void _syncDraftFromState(
    WorkspaceLayoutState layoutState,
    String activePlayerLayoutId,
  ) {
    if (widget.embeddedInPlayer) return;
    final shouldInit =
        !_draftInitialized ||
        (!_draftLoadedFromDb && layoutState.loaded && !_isDirty);
    if (!shouldInit) return;

    SavedPlayerLayoutPreset? resolved;
    if (widget.editingPresetId != null) {
      resolved = layoutState.savedPresetById(widget.editingPresetId);
    }
    resolved ??= isSavedPlayerLayoutId(activePlayerLayoutId)
        ? layoutState.savedPresetById(activePlayerLayoutId)
        : null;
    if (resolved == null && layoutState.savedPresets.isNotEmpty) {
      resolved = layoutState.savedPresets.first;
    }

    final sourceBuckets = resolved != null
        ? resolved.layoutsByBucket
        : layoutState.layoutsByBucket;
    _draftBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final b in WorkspaceAspectBucket.values)
        b:
            sourceBuckets[b] ??
            WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, b),
    };
    _editingPresetId = resolved?.id;
    _editingPresetName =
        resolved?.name ??
        playerLayoutLabel(
          activePlayerLayoutId,
          savedPresets: layoutState.savedPresets,
        );
    _savedHash = layoutBucketsContentHash(_draftBuckets);
    _undoStack.clear();
    _redoStack.clear();
    _isDirty = false;
    _draftInitialized = true;
    _draftLoadedFromDb = layoutState.loaded;
  }

  WorkspaceBucketLayout _draftLayoutFor(WorkspaceAspectBucket bucket) =>
      _draftBuckets[bucket] ??
      WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket);

  void _syncSelectedNotifier(WorkspaceAspectBucket bucket) {
    if (_selectedTileId == null) {
      if (_selectedTileNotifier.value != null) {
        _selectedTileNotifier.value = null;
      }
      return;
    }
    final tiles = _draftLayoutFor(bucket).tiles;
    final found = tiles.where((t) => t.id == _selectedTileId).firstOrNull;
    if (_selectedTileNotifier.value != found) {
      _selectedTileNotifier.value = found;
    }
  }

  void _selectTile(WorkspaceAspectBucket bucket, String? tileId) {
    if (_selectedTileId == tileId) return;
    setState(() {
      _selectedTileId = tileId;
      if (tileId != null) {
        _desktopPanelTab = LayoutEditorPanelTab.inspector;
      } else {
        _desktopPanelTab = LayoutEditorPanelTab.modules;
      }
    });
    _syncSelectedNotifier(bucket);
  }

  void _commitDraftTiles(
    WorkspaceAspectBucket bucket,
    List<WorkspaceTile> nextTiles, {
    String? selectTileId,
    bool clearSelection = false,
  }) {
    final current = _draftLayoutFor(bucket);
    final snapshot = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    );
    _undoStack.add(snapshot);
    if (_undoStack.length > _maxUndoEntries) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();

    final nextMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    );
    nextMap[bucket] = current.copyWith(
      tiles: List<WorkspaceTile>.unmodifiable(nextTiles),
    );

    setState(() {
      _draftBuckets = nextMap;
      _isDirty = layoutBucketsContentHash(_draftBuckets) != _savedHash;
      if (clearSelection) {
        _selectedTileId = null;
        _desktopPanelTab = LayoutEditorPanelTab.modules;
      } else if (selectTileId != null) {
        _selectedTileId = selectTileId;
        _desktopPanelTab = LayoutEditorPanelTab.inspector;
      }
    });
    _syncSelectedNotifier(bucket);
  }

  void _undo(WorkspaceAspectBucket bucket) {
    if (_undoStack.isEmpty) return;
    AppHaptics.selection();
    final current = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    );
    final previous = _undoStack.removeLast();
    _redoStack.add(current);
    setState(() {
      _clearInteraction();
      _draftBuckets = previous;
      _isDirty = layoutBucketsContentHash(_draftBuckets) != _savedHash;
      if (_selectedTileId != null &&
          !_draftLayoutFor(bucket).tiles.any((t) => t.id == _selectedTileId)) {
        _selectedTileId = null;
        _desktopPanelTab = LayoutEditorPanelTab.modules;
      }
    });
    _syncSelectedNotifier(bucket);
  }

  void _redo(WorkspaceAspectBucket bucket) {
    if (_redoStack.isEmpty) return;
    AppHaptics.selection();
    final current = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    );
    final next = _redoStack.removeLast();
    _undoStack.add(current);
    setState(() {
      _clearInteraction();
      _draftBuckets = next;
      _isDirty = layoutBucketsContentHash(_draftBuckets) != _savedHash;
      if (_selectedTileId != null &&
          !_draftLayoutFor(bucket).tiles.any((t) => t.id == _selectedTileId)) {
        _selectedTileId = null;
        _desktopPanelTab = LayoutEditorPanelTab.modules;
      }
    });
    _syncSelectedNotifier(bucket);
  }

  void _addModule(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceModuleType type,
  ) {
    AppHaptics.light();
    final currentLayout = _draftLayoutFor(bucket);
    final currentTiles = currentLayout.tiles;
    final prevIds = currentTiles.map((t) => t.id).toSet();
    final nextTiles = addModuleMakingRoom(
      currentTiles,
      type,
      bucket,
      replaceTileId: null,
      allowOverlap: currentLayout.allowOverlap,
    );
    if (nextTiles == null) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('No room to add module on this grid.'),
          ),
        );
      }
      return;
    }
    final added = nextTiles.where((t) => !prevIds.contains(t.id)).lastOrNull;
    _commitDraftTiles(bucket, nextTiles, selectTileId: added?.id);
  }

  void _duplicateTile(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile tile,
  ) {
    AppHaptics.light();
    final currentLayout = _draftLayoutFor(bucket);
    final currentTiles = currentLayout.tiles;
    final prevIds = currentTiles.map((t) => t.id).toSet();
    final addedTiles = addModuleMakingRoom(
      currentTiles,
      tile.type,
      bucket,
      replaceTileId: null,
      allowOverlap: currentLayout.allowOverlap,
    );
    if (addedTiles == null) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('No room to duplicate tile on this grid.'),
          ),
        );
      }
      return;
    }
    String? newId;
    final nextTiles = addedTiles.map((t) {
      if (!prevIds.contains(t.id)) {
        newId = t.id;
        return t.copyWith(config: Map<String, dynamic>.unmodifiable(tile.config));
      }
      return t;
    }).toList(growable: false);
    _commitDraftTiles(bucket, nextTiles, selectTileId: newId);
  }

  void _deleteTile(WorkspaceAspectBucket bucket, String tileId) {
    AppHaptics.light();
    final currentTiles = _draftLayoutFor(bucket).tiles;
    final nextTiles = currentTiles.where((t) => t.id != tileId).toList();
    if (nextTiles.length == currentTiles.length) return;
    _commitDraftTiles(
      bucket,
      nextTiles,
      clearSelection: _selectedTileId == tileId,
    );
  }

  void _updateTileGeometry(
    WorkspaceAspectBucket bucket,
    String tileId, {
    int? col,
    int? row,
    int? colSpan,
    int? rowSpan,
  }) {
    final currentLayout = _draftLayoutFor(bucket);
    final tiles = currentLayout.tiles;
    final idx = tiles.indexWhere((t) => t.id == tileId);
    if (idx < 0) return;
    final tile = tiles[idx];

    if (col != null || row != null) {
      final moved = swapOrMoveTile(
        tiles,
        tileId,
        col ?? tile.col,
        row ?? tile.row,
        bucket,
        allowOverlap: currentLayout.allowOverlap,
      );
      if (!_tileListsEqual(moved, tiles)) {
        _commitDraftTiles(bucket, moved, selectTileId: tileId);
      }
      return;
    }

    if (colSpan != null || rowSpan != null) {
      final resized = snapTileResize(
        tile,
        tiles,
        targetColSpan: colSpan ?? tile.colSpan,
        targetRowSpan: rowSpan ?? tile.rowSpan,
        cols: bucket.cols,
        rows: bucket.rows,
        allowOverlap: currentLayout.allowOverlap,
      );
      if (resized != tile) {
        final next = List<WorkspaceTile>.of(tiles);
        next[idx] = resized;
        _commitDraftTiles(bucket, next, selectTileId: tileId);
      }
    }
  }

  void _updateTileLayer(
    WorkspaceAspectBucket bucket,
    String tileId, {
    bool toFront = false,
    bool toBack = false,
    int delta = 0,
  }) {
    final tiles = _draftLayoutFor(bucket).tiles;
    final List<WorkspaceTile> next;
    if (toFront) {
      next = bringTileToFront(tiles, tileId);
    } else if (toBack) {
      next = sendTileToBack(tiles, tileId);
    } else if (delta != 0) {
      next = moveTileLayer(tiles, tileId, delta);
    } else {
      return;
    }
    if (!_tileListsEqual(next, tiles)) {
      _commitDraftTiles(bucket, next, selectTileId: tileId);
    }
  }

  void _updateTileConfig(
    WorkspaceAspectBucket bucket,
    String tileId,
    Map<String, dynamic> nextConfig,
  ) {
    final tiles = _draftLayoutFor(bucket).tiles;
    final idx = tiles.indexWhere((t) => t.id == tileId);
    if (idx < 0) return;
    final cleaned = <String, dynamic>{};
    for (final entry in nextConfig.entries) {
      if (entry.value != null) cleaned[entry.key] = entry.value;
    }
    final updated = tiles[idx].copyWith(
      config: Map<String, dynamic>.unmodifiable(cleaned),
    );
    if (updated == tiles[idx]) return;
    final next = List<WorkspaceTile>.of(tiles);
    next[idx] = updated;
    _commitDraftTiles(bucket, next, selectTileId: tileId);
  }

  static bool _tileListsEqual(List<WorkspaceTile> a, List<WorkspaceTile> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _isTextInputFocused() {
    final focus = FocusManager.instance.primaryFocus;
    return focus?.context?.widget is EditableText;
  }

  Future<bool> _saveInPlace(BuildContext context) async {
    if (_editingPresetId != null) {
      final ok = ref
          .read(workspaceLayoutProvider.notifier)
          .updateSavedPreset(_editingPresetId!, buckets: _draftBuckets);
      if (ok) {
        AppHaptics.selection();
        setState(() {
          _savedHash = layoutBucketsContentHash(_draftBuckets);
          _isDirty = false;
        });
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text('Saved "$_editingPresetName"')),
          );
        }
        return true;
      }
    }
    return _showSaveAsDialog(context);
  }

  Future<bool> _showSaveAsDialog(BuildContext context) async {
    final controller = TextEditingController(
      text: _editingPresetName.isEmpty ? 'My Layout' : '$_editingPresetName Copy',
    );
    var isSubLayout = isSubLayoutName(_editingPresetName);
    String? errorText;
    SavedPlayerLayoutPreset? created;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final c = ctx.colors;
          void submit() {
            final name = controller.text.trim();
            if (name.isEmpty) {
              setDialogState(() => errorText = 'Enter a layout name.');
              return;
            }
            final activeStyle = _editingPresetId != null
                ? (ref
                          .read(workspaceLayoutProvider)
                          .savedPresetById(_editingPresetId)
                          ?.style ??
                      const WorkspaceStyleConfig())
                : _fallbackDraftStyle;
            created = ref
                .read(workspaceLayoutProvider.notifier)
                .createLayoutPreset(
                  name: name,
                  buckets: _draftBuckets,
                  style: activeStyle,
                  isSubLayout: isSubLayout,
                );
            Navigator.of(ctx).pop();
          }

          return AlertDialog(
            backgroundColor: c.elevated,
            title: Row(
              children: [
                Icon(LucideIcons.bookmarkPlus, size: 18, color: c.accent),
                const SizedBox(width: 8),
                const Text('Save Layout As', style: TextStyle(fontSize: 16)),
              ],
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Create a new saved layout from this draft without changing the original.',
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Layout name',
                      hintText: isSubLayout
                          ? 'e.g. _Lyrics Drawer'
                          : 'e.g. Desk Studio',
                      filled: true,
                      fillColor: c.bg,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: c.line),
                      ),
                      errorText: errorText,
                    ),
                    onSubmitted: (_) => submit(),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text(
                      'Sub-layout (_)',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      'Prefix with "_" to group as a helper layout for Layout Buttons',
                      style: TextStyle(fontSize: 11, color: c.dim),
                    ),
                    value: isSubLayout,
                    onChanged: (v) => setDialogState(() => isSubLayout = v),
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
                onPressed: submit,
                child: const Text('Save As'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();

    if (created != null) {
      setState(() {
        _editingPresetId = created!.id;
        _editingPresetName = created!.name;
        _savedHash = layoutBucketsContentHash(_draftBuckets);
        _isDirty = false;
      });
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Saved "${created!.name}"')),
        );
      }
      return true;
    }
    return false;
  }

  Future<void> _switchEditingPreset(
    BuildContext context,
    SavedPlayerLayoutPreset target,
  ) async {
    if (target.id == _editingPresetId) return;
    if (_isDirty) {
      final decision = await _promptUnsavedChanges(context);
      if (decision == null || !context.mounted) return;
      if (decision == true) {
        final saved = await _saveInPlace(context);
        if (!saved) return;
      }
    }
    AppHaptics.selection();
    setState(() {
      _clearInteraction();
      _selectedTileId = null;
      _desktopPanelTab = LayoutEditorPanelTab.modules;
      _editingPresetId = target.id;
      _editingPresetName = target.name;
      _draftBuckets = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
        target.layoutsByBucket,
      );
      _savedHash = layoutBucketsContentHash(_draftBuckets);
      _undoStack.clear();
      _redoStack.clear();
      _isDirty = false;
    });
    _selectedTileNotifier.value = null;
  }

  /// Returns `true` to save first, `false` to discard, `null` to cancel.
  Future<bool?> _promptUnsavedChanges(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        return AlertDialog(
          backgroundColor: c.elevated,
          title: const Text(
            'Unsaved changes',
            style: TextStyle(fontSize: 16),
          ),
          content: Text(
            'Save your edits to "$_editingPresetName" before leaving?',
            style: TextStyle(fontSize: 13, color: c.dim),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: c.err),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Discard'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleBack(BuildContext context) async {
    if (_isDirty) {
      final decision = await _promptUnsavedChanges(context);
      if (decision == null || !context.mounted) return;
      if (decision == true) {
        final saved = await _saveInPlace(context);
        if (!saved || !context.mounted) return;
      }
    }
    if (!context.mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/settings');
    }
  }

  Future<void> _openImportExport(BuildContext context) async {
    final imported = await showImportExportPlayerLayoutDialog(
      context,
      ref,
      savedPresetId: _editingPresetId,
      exportName: _editingPresetName,
      draftBuckets: _draftBuckets,
    );
    if (imported != null && context.mounted) {
      setState(() {
        _clearInteraction();
        _selectedTileId = null;
        _editingPresetId = imported.id;
        _editingPresetName = imported.name;
        _draftBuckets = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
          imported.layoutsByBucket,
        );
        _savedHash = layoutBucketsContentHash(_draftBuckets);
        _undoStack.clear();
        _redoStack.clear();
        _isDirty = false;
      });
      _selectedTileNotifier.value = null;
    }
  }

  void _updatePresetStyle(WorkspaceStyleConfig nextStyle) {
    if (_editingPresetId != null) {
      ref
          .read(workspaceLayoutProvider.notifier)
          .updateSavedPresetStyle(_editingPresetId!, nextStyle);
    } else {
      setState(() => _fallbackDraftStyle = nextStyle);
    }
    _styleNotifier.value = nextStyle;
  }

  void _updateBucketAspectRatio(
    WorkspaceAspectBucket bucket,
    int? width,
    int? height,
  ) {
    final valid = width != null && height != null && width > 0 && height > 0;
    final current = _draftLayoutFor(bucket);
    final updated = valid
        ? current.copyWith(
            customAspectWidth: width.clamp(1, 64),
            customAspectHeight: height.clamp(1, 64),
          )
        : current.copyWith(clearCustomAspect: true);
    final nextMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    )..[bucket] = updated;
    final wasDirty = _isDirty;
    setState(() {
      _draftBuckets = nextMap;
      if (!wasDirty) {
        _savedHash = layoutBucketsContentHash(_draftBuckets);
        _isDirty = false;
      } else {
        _isDirty = layoutBucketsContentHash(_draftBuckets) != _savedHash;
      }
    });
    _bucketLayoutNotifier.value = updated;
    ref
        .read(workspaceLayoutProvider.notifier)
        .updateBucketAspectRatio(
          bucket,
          width,
          height,
          presetId: _editingPresetId,
        );
  }

  void _updateBucketAllowOverlap(
    WorkspaceAspectBucket bucket,
    bool allowOverlap,
  ) {
    final current = _draftLayoutFor(bucket);
    final updated = current.copyWith(allowOverlap: allowOverlap);
    final nextMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    )..[bucket] = updated;
    final wasDirty = _isDirty;
    setState(() {
      _draftBuckets = nextMap;
      if (!wasDirty) {
        _savedHash = layoutBucketsContentHash(_draftBuckets);
        _isDirty = false;
      } else {
        _isDirty = layoutBucketsContentHash(_draftBuckets) != _savedHash;
      }
    });
    _bucketLayoutNotifier.value = updated;
    ref
        .read(workspaceLayoutProvider.notifier)
        .updateBucketAllowOverlap(
          bucket,
          allowOverlap,
          presetId: _editingPresetId,
        );
  }

  void _updateBucketGridScale(WorkspaceAspectBucket bucket, int gridScale) {
    final safeScale = gridScale.clamp(1, 4);
    final current = _draftLayoutFor(bucket);
    final updated = current.withGridScale(safeScale);
    final nextMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    )..[bucket] = updated;
    final wasDirty = _isDirty;
    setState(() {
      _draftBuckets = nextMap;
      if (!wasDirty) {
        _savedHash = layoutBucketsContentHash(_draftBuckets);
        _isDirty = false;
      } else {
        _isDirty = layoutBucketsContentHash(_draftBuckets) != _savedHash;
      }
    });
    _bucketLayoutNotifier.value = updated;
    ref
        .read(workspaceLayoutProvider.notifier)
        .updateBucketGridScale(bucket, safeScale, presetId: _editingPresetId);
  }

  Color _resolveTileBackground(
    WorkspaceTile tile,
    AppColors c,
    WorkspaceSurfaceMode surfaceMode,
  ) {
    switch (tile.backgroundStyle) {
      case 'transparent':
        return Colors.transparent;
      case 'blur':
      case 'translucent':
        return c.elevated.withValues(alpha: 0.46);
      case 'solid':
        return c.elevated;
      case 'accent':
        return c.accent.withValues(alpha: 0.14);
      case 'custom':
        return parseTileHexColor(tile.customBgHex) ??
            (widget.embeddedInPlayer ? c.bg.withValues(alpha: 0.42) : c.bg);
      default:
        switch (surfaceMode) {
          case WorkspaceSurfaceMode.transparent:
            return Colors.transparent;
          case WorkspaceSurfaceMode.coverTinted:
          case WorkspaceSurfaceMode.staticColor:
            return c.card;
          case WorkspaceSurfaceMode.theme:
            return widget.embeddedInPlayer
                ? c.bg.withValues(alpha: 0.42)
                : c.bg;
        }
    }
  }

  Widget _wrapWorkspaceCanvasThemeAndBackdrop({
    required BuildContext context,
    required AppColors baseColors,
    required WorkspaceStyleConfig activeStyle,
    required ResolvedWorkspaceTheme resolvedTheme,
    required AmbiencePalette? palette,
    required bool isDesktopLayout,
    required Widget child,
  }) {
    Widget content = child;
    if (resolvedTheme.ambienceStyle != null) {
      content = AmbienceBackdrop(
        style: resolvedTheme.ambienceStyle!,
        palette:
            palette ?? AmbiencePalette(baseColors.accent, baseColors.elevated),
        isDesktop: isDesktopLayout,
        fullBleed: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (resolvedTheme.scrimOpacity > 0)
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(
                    alpha: resolvedTheme.scrimOpacity,
                  ),
                ),
              ),
            content,
          ],
        ),
      );
    } else if (resolvedTheme.solidBackgroundColor != null &&
        (!widget.embeddedInPlayer ||
            activeStyle.bgMode != WorkspaceBgMode.theme)) {
      content = ColoredBox(
        color: resolvedTheme.solidBackgroundColor!,
        child: content,
      );
    }

    return Theme(
      data: Theme.of(context).copyWith(extensions: [resolvedTheme.colors]),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final layoutState = ref.watch(workspaceLayoutProvider);
    final watchedPlayerLayoutId = ref.watch(
      settingsProvider.select((s) => s.expandedPlayerLayout),
    );
    final customTitleBar =
        DesktopWindow.isSupported &&
        ref.watch(
          settingsProvider.select((s) => s.effectiveDesktopCustomTitleBar),
        );
    final activePlayerLayoutId =
        widget.layoutIdOverride ?? watchedPlayerLayoutId;
    final palette = ref.watch(playerAmbiencePaletteProvider).asData?.value;

    // Fast path for embedded player mode.
    if (widget.embeddedInPlayer) {
      final activeStyle = layoutState.activeStyleFor(activePlayerLayoutId);
      final resolvedTheme = resolveWorkspaceTheme(
        base: c,
        style: activeStyle,
        palette: palette,
      );
      return LayoutBuilder(
        builder: (context, constraints) {
          final w = math.max(1.0, constraints.maxWidth);
          final h = math.max(1.0, constraints.maxHeight);
          final bucket = WorkspaceAspectBucket.fromSize(w, h);
          final activeSavedPreset = isSavedPlayerLayoutId(activePlayerLayoutId)
              ? layoutState.savedPresetById(activePlayerLayoutId)
              : null;
          final activePreset = WorkspacePreset.tryFromId(activePlayerLayoutId);
          final WorkspaceBucketLayout bucketLayout;
          if (activeSavedPreset != null) {
            bucketLayout = activeSavedPreset.layoutFor(bucket);
          } else if (activePreset != null &&
              activePreset != WorkspacePreset.custom) {
            bucketLayout = WorkspaceBucketLayout(
              preset: activePreset,
              tiles: presetTilesFor(activePreset, bucket),
            );
          } else {
            bucketLayout = layoutState.layoutFor(bucket);
          }
          final isDesktopLayout = w >= 900;
          final gridCanvas = _buildGridCanvas(
            context: context,
            bucket: bucket,
            layout: bucketLayout,
            width: w,
            height: h,
            isEditingCanvas: false,
            isDesktopLayout: isDesktopLayout,
            savedPresets: layoutState.savedPresets,
            activeStyle: activeStyle,
            resolvedColors: resolvedTheme.colors,
          );
          final needsTopDragStrip =
              !widget.hasExternalTitleBar && customTitleBar;
          return _wrapWorkspaceCanvasThemeAndBackdrop(
            context: context,
            baseColors: c,
            activeStyle: activeStyle,
            resolvedTheme: resolvedTheme,
            palette: palette,
            isDesktopLayout: isDesktopLayout,
            child: needsTopDragStrip
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      gridCanvas,
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 36,
                        child: DesktopWindowDragArea(
                          enabled: true,
                          translucentOverlay: true,
                          child: SizedBox.expand(),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        height: 36,
                        child: DesktopWindowButtons(
                          showLeadingDivider: false,
                          iconColor: resolvedTheme.colors.text.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  )
                : gridCanvas,
          );
        },
      );
    }

    _syncDraftFromState(layoutState, activePlayerLayoutId);

    final activeStyle = _editingPresetId != null
        ? (layoutState.savedPresetById(_editingPresetId)?.style ??
              const WorkspaceStyleConfig())
        : _fallbackDraftStyle;
    final resolvedTheme = resolveWorkspaceTheme(
      base: c,
      style: activeStyle,
      palette: palette,
    );
    if (_styleNotifier.value != activeStyle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _styleNotifier.value = activeStyle;
      });
    }

    final editorBody = LayoutBuilder(
      builder: (context, outerConstraints) {
        final isDesktop = outerConstraints.maxWidth >= 900;
        final isEditingCanvas = _editMode && !_livePreview;
        final topBarH = _livePreview ? 0.0 : 48.0;
        final bottomBarH = (!isDesktop && isEditingCanvas) ? 52.0 : 0.0;
        final sidePanelW =
            (isDesktop && isEditingCanvas && _desktopPanelOpen) ? 300.0 : 0.0;

        final availW = math.max(1.0, outerConstraints.maxWidth - sidePanelW);
        final availH = math.max(
          1.0,
          outerConstraints.maxHeight - topBarH - bottomBarH,
        );
        final autoBucket = WorkspaceAspectBucket.fromSize(availW, availH);
        final bucket = _selectedBucket ?? autoBucket;

        final bucketLayout = _draftLayoutFor(bucket);
        final targetAspect = bucketLayout.effectiveAspectRatio(bucket);
        if (_bucketLayoutNotifier.value != bucketLayout) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _bucketLayoutNotifier.value = bucketLayout;
          });
        }
        final selectedTile = _selectedTileId == null
            ? null
            : bucketLayout.tiles
                  .where((t) => t.id == _selectedTileId)
                  .firstOrNull;
        if (_selectedTileNotifier.value != selectedTile) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _selectedTileNotifier.value = selectedTile;
          });
        }

        // Clear stale drag/resize preview if bucket or edit mode changed.
        if (_activeTileId != null || _previewTile != null) {
          final bucketChanged =
              _interactionBucket != null && _interactionBucket != bucket;
          final matchingTile = _activeTileId == null
              ? null
              : bucketLayout.tiles
                    .where((t) => t.id == _activeTileId)
                    .firstOrNull;
          if (!isEditingCanvas || bucketChanged || matchingTile == null) {
            _clearInteraction();
          }
        }

        final framedCanvas = Center(
          child: AspectRatio(
            aspectRatio: targetAspect,
            child: Container(
              decoration: BoxDecoration(
                color: c.bg,
                border: Border.all(
                  color: _livePreview ? c.line : c.accentLine,
                  width: _livePreview ? 1 : 2,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, canvasConstraints) {
                  final cw = math.max(1.0, canvasConstraints.maxWidth);
                  final ch = math.max(1.0, canvasConstraints.maxHeight);
                  return _wrapWorkspaceCanvasThemeAndBackdrop(
                    context: context,
                    baseColors: c,
                    activeStyle: activeStyle,
                    resolvedTheme: resolvedTheme,
                    palette: palette,
                    isDesktopLayout: isDesktop,
                    child: _buildGridCanvas(
                      context: context,
                      bucket: bucket,
                      layout: bucketLayout,
                      width: cw,
                      height: ch,
                      isEditingCanvas: isEditingCanvas,
                      isDesktopLayout: isDesktop,
                      savedPresets: layoutState.savedPresets,
                      activeStyle: activeStyle,
                      resolvedColors: resolvedTheme.colors,
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final Widget canvasWidget = ColoredBox(
          color: c.shellSurface,
          child: Padding(
            padding: EdgeInsets.all(_livePreview ? 8 : 14),
            child: Column(
              children: [
                if (!_livePreview)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.elevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            editorBucketIcon(bucket),
                            size: 12,
                            color: c.accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${editorBucketShortLabel(bucket)} · ${bucketLayout.aspectLabel(bucket)} · ${bucket.gridBadge}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: c.dim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(child: framedCanvas),
              ],
            ),
          ),
        );

        final mainWorkspace = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_livePreview)
              _EditorTopBar(
                isDesktop: isDesktop,
                customTitleBar: customTitleBar,
                editMode: _editMode,
                presetName: _editingPresetName,
                editingPresetId: _editingPresetId,
                savedPresets: layoutState.savedPresets,
                draftBuckets: _draftBuckets,
                isDirty: _isDirty,
                bucket: bucket,
                canUndo: _undoStack.isNotEmpty,
                canRedo: _redoStack.isNotEmpty,
                desktopPanelOpen: _desktopPanelOpen,
                onBack: () => unawaited(_handleBack(context)),
                onSelectPreset: (preset) =>
                    unawaited(_switchEditingPreset(context, preset)),
                onSelectBucket: (next) {
                  AppHaptics.selection();
                  setState(() {
                    _selectedBucket = next;
                    _clearInteraction();
                    _selectedTileId = null;
                  });
                  _selectedTileNotifier.value = null;
                },
                onUndo: () => _undo(bucket),
                onRedo: () => _redo(bucket),
                onTogglePreview: () {
                  AppHaptics.selection();
                  setState(() {
                    _livePreview = !_livePreview;
                    _clearInteraction();
                  });
                },
                onEnterEditMode: () {
                  AppHaptics.selection();
                  setState(() => _editMode = true);
                },
                onSave: () => unawaited(_saveInPlace(context)),
                onSaveAs: () => unawaited(_showSaveAsDialog(context)),
                onImportExport: () => unawaited(_openImportExport(context)),
                onToggleDesktopPanel: () {
                  AppHaptics.selection();
                  setState(() => _desktopPanelOpen = !_desktopPanelOpen);
                },
              ),
            Expanded(
              child: Stack(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: canvasWidget),
                      if (isDesktop && isEditingCanvas && _desktopPanelOpen)
                        LayoutEditorSidePanel(
                          activeTab: _desktopPanelTab,
                          onSelectTab: (tab) =>
                              setState(() => _desktopPanelTab = tab),
                          onCollapse: () =>
                              setState(() => _desktopPanelOpen = false),
                          bucket: bucket,
                          currentBucketLayout: bucketLayout,
                          selectedTile: selectedTile,
                          savedPresets: layoutState.savedPresets,
                          style: activeStyle,
                          onUpdateStyle: _updatePresetStyle,
                          onUpdateBucketAspectRatio: (w, h) =>
                              _updateBucketAspectRatio(bucket, w, h),
                          onUpdateAllowOverlap: (allow) =>
                              _updateBucketAllowOverlap(bucket, allow),
                          onUpdateGridScale: (scale) =>
                              _updateBucketGridScale(bucket, scale),
                          onUpdateGeometry: ({col, row, colSpan, rowSpan}) {
                            if (selectedTile != null) {
                              _updateTileGeometry(
                                bucket,
                                selectedTile.id,
                                col: col,
                                row: row,
                                colSpan: colSpan,
                                rowSpan: rowSpan,
                              );
                            }
                          },
                          onUpdateLayer: ({
                            toFront = false,
                            toBack = false,
                            delta = 0,
                          }) {
                            if (selectedTile != null) {
                              _updateTileLayer(
                                bucket,
                                selectedTile.id,
                                toFront: toFront,
                                toBack: toBack,
                                delta: delta,
                              );
                            }
                          },
                          onUpdateConfig: (cfg) {
                            if (selectedTile != null) {
                              _updateTileConfig(bucket, selectedTile.id, cfg);
                            }
                          },
                          onAddModule: (type) =>
                              _addModule(context, bucket, type),
                          onDuplicateTile: () {
                            if (selectedTile != null) {
                              _duplicateTile(context, bucket, selectedTile);
                            }
                          },
                          onDeleteTile: () {
                            if (selectedTile != null) {
                              _deleteTile(bucket, selectedTile.id);
                            }
                          },
                        ),
                    ],
                  ),
                  if (_livePreview && customTitleBar)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 40,
                      child: DesktopWindowDragArea(
                        enabled: true,
                        translucentOverlay: true,
                        child: SizedBox.expand(),
                      ),
                    ),
                  if (_livePreview)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(
                              top: 8,
                              right: customTitleBar ? 8 : 12,
                            ),
                            child: Material(
                              color: c.elevated.withValues(alpha: 0.92),
                              elevation: 4,
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  AppHaptics.selection();
                                  setState(() => _livePreview = false);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: c.accentLine),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.eyeOff,
                                        size: 14,
                                        color: c.accent,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Exit Preview',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: c.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (customTitleBar)
                            SizedBox(
                              height: 40,
                              child: Material(
                                color: c.elevated.withValues(alpha: 0.92),
                                elevation: 4,
                                borderRadius: BorderRadius.zero,
                                child: const DesktopWindowButtons(
                                  showLeadingDivider: false,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (!isDesktop && isEditingCanvas)
              _MobileEditorBottomBar(
                selectedTile: selectedTile,
                onAddModule: () => unawaited(
                  showMobileModulePaletteSheet(
                    context: context,
                    onAddModule: (type) => _addModule(context, bucket, type),
                  ),
                ),
                onOpenColors: () {
                  _styleNotifier.value = activeStyle;
                  _bucketLayoutNotifier.value = bucketLayout;
                  unawaited(
                    showMobileStyleInspectorSheet(
                      context: context,
                      bucket: bucket,
                      styleNotifier: _styleNotifier,
                      bucketLayoutNotifier: _bucketLayoutNotifier,
                      onUpdateStyle: _updatePresetStyle,
                      onUpdateBucketAspectRatio: (w, h) =>
                          _updateBucketAspectRatio(bucket, w, h),
                      onUpdateAllowOverlap: (allow) =>
                          _updateBucketAllowOverlap(bucket, allow),
                      onUpdateGridScale: (scale) =>
                          _updateBucketGridScale(bucket, scale),
                    ),
                  );
                },
                onInspectSelected: selectedTile == null
                    ? null
                    : () => unawaited(
                        _openMobileInspector(
                          context,
                          bucket,
                          bucketLayout,
                          layoutState.savedPresets,
                        ),
                      ),
                onDeleteSelected: selectedTile == null
                    ? null
                    : () => _deleteTile(bucket, selectedTile.id),
              ),
          ],
        );

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
              if (!_isTextInputFocused()) _undo(bucket);
            },
            const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () {
              if (!_isTextInputFocused()) _undo(bucket);
            },
            const SingleActivator(
              LogicalKeyboardKey.keyZ,
              control: true,
              shift: true,
            ): () {
              if (!_isTextInputFocused()) _redo(bucket);
            },
            const SingleActivator(
              LogicalKeyboardKey.keyZ,
              meta: true,
              shift: true,
            ): () {
              if (!_isTextInputFocused()) _redo(bucket);
            },
            const SingleActivator(LogicalKeyboardKey.keyY, control: true): () {
              if (!_isTextInputFocused()) _redo(bucket);
            },
            const SingleActivator(LogicalKeyboardKey.delete): () {
              if (!_isTextInputFocused() &&
                  isEditingCanvas &&
                  _selectedTileId != null) {
                _deleteTile(bucket, _selectedTileId!);
              }
            },
            const SingleActivator(LogicalKeyboardKey.backspace): () {
              if (!_isTextInputFocused() &&
                  isEditingCanvas &&
                  _selectedTileId != null) {
                _deleteTile(bucket, _selectedTileId!);
              }
            },
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_livePreview) {
                setState(() => _livePreview = false);
              } else if (_selectedTileId != null) {
                _selectTile(bucket, null);
              }
            },
          },
          child: Focus(autofocus: true, child: mainWorkspace),
        );
      },
    );

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBack(context));
        }
      },
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(child: editorBody),
      ),
    );
  }

  Future<void> _openMobileInspector(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceBucketLayout currentBucketLayout,
    List<SavedPlayerLayoutPreset> savedPresets,
  ) async {
    _syncSelectedNotifier(bucket);
    if (_selectedTileNotifier.value == null) return;
    await showMobileTileInspectorSheet(
      context: context,
      tileNotifier: _selectedTileNotifier,
      bucket: bucket,
      currentBucketLayout: currentBucketLayout,
      savedPresets: savedPresets,
      onUpdateGeometry: ({col, row, colSpan, rowSpan}) {
        final id = _selectedTileId;
        if (id != null) {
          _updateTileGeometry(
            bucket,
            id,
            col: col,
            row: row,
            colSpan: colSpan,
            rowSpan: rowSpan,
          );
        }
      },
      onUpdateLayer: ({toFront = false, toBack = false, delta = 0}) {
        final id = _selectedTileId;
        if (id != null) {
          _updateTileLayer(
            bucket,
            id,
            toFront: toFront,
            toBack: toBack,
            delta: delta,
          );
        }
      },
      onUpdateConfig: (cfg) {
        final id = _selectedTileId;
        if (id != null) _updateTileConfig(bucket, id, cfg);
      },
      onDuplicateTile: () {
        final tile = _selectedTileNotifier.value;
        if (tile != null) _duplicateTile(context, bucket, tile);
      },
      onDeleteTile: () {
        final id = _selectedTileId;
        if (id != null) _deleteTile(bucket, id);
      },
    );
  }

  Rect _computeTileRect({
    required WorkspaceTile tile,
    required WorkspaceAspectBucket bucket,
    required double width,
    required double height,
    required double canvasPad,
    required double tileGap,
  }) {
    final innerW = math.max(1.0, width - canvasPad * 2);
    final innerH = math.max(1.0, height - canvasPad * 2);
    final nx = tile.effectiveNormX(bucket);
    final ny = tile.effectiveNormY(bucket);
    final nw = tile.effectiveNormW(bucket);
    final nh = tile.effectiveNormH(bucket);

    final rawLeft = canvasPad + nx * innerW;
    final rawTop = canvasPad + ny * innerH;
    final rawRight = canvasPad + (nx + nw) * innerW;
    final rawBottom = canvasPad + (ny + nh) * innerH;

    final double left;
    final double top;
    final double right;
    final double bottom;
    if (tile.bleed) {
      left = nx <= 0.001 ? 0.0 : rawLeft;
      top = ny <= 0.001 ? 0.0 : rawTop;
      right = (nx + nw) >= 0.999 ? width : rawRight;
      bottom = (ny + nh) >= 0.999 ? height : rawBottom;
    } else {
      final halfGap = tileGap / 2.0;
      left = rawLeft + halfGap;
      top = rawTop + halfGap;
      right = rawRight - halfGap;
      bottom = rawBottom - halfGap;
    }

    return Rect.fromLTRB(
      left,
      top,
      math.max(left + 1.0, right),
      math.max(top + 1.0, bottom),
    );
  }

  Widget _buildGridCanvas({
    required BuildContext context,
    required WorkspaceAspectBucket bucket,
    required WorkspaceBucketLayout layout,
    required double width,
    required double height,
    required bool isEditingCanvas,
    required bool isDesktopLayout,
    required List<SavedPlayerLayoutPreset> savedPresets,
    required WorkspaceStyleConfig activeStyle,
    required AppColors resolvedColors,
  }) {
    final c = resolvedColors;
    final canvasPad = activeStyle.clampedCanvasPadding;
    final tileGap = activeStyle.clampedTileGap;
    final innerW = math.max(1.0, width - canvasPad * 2);
    final innerH = math.max(1.0, height - canvasPad * 2);
    final cellW = innerW / bucket.cols;
    final cellH = innerH / bucket.rows;
    final displayTiles =
        (isEditingCanvas && !_isResizing && _previewDragTiles != null)
        ? _previewDragTiles!
        : layout.tiles;

    // Sort by zIndex (tie-breaking by list order); keep actively dragged/resized
    // tile on top only while interacting.
    final indexById = <String, int>{
      for (var i = 0; i < displayTiles.length; i++) displayTiles[i].id: i,
    };
    final orderedTiles = List<WorkspaceTile>.of(displayTiles);
    orderedTiles.sort((a, b) {
      final aDragging = a.id == _activeTileId ? 1 : 0;
      final bDragging = b.id == _activeTileId ? 1 : 0;
      if (aDragging != bDragging) return aDragging.compareTo(bDragging);
      final zCmp = a.zIndex.compareTo(b.zIndex);
      if (zCmp != 0) return zCmp;
      return (indexById[a.id] ?? 0).compareTo(indexById[b.id] ?? 0);
    });

    final resizePreviewRect =
        (isEditingCanvas && _isResizing && _previewTile != null)
        ? _computeTileRect(
            tile: _previewTile!,
            bucket: bucket,
            width: width,
            height: height,
            canvasPad: canvasPad,
            tileGap: tileGap,
          )
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: isEditingCanvas ? () => _selectTile(bucket, null) : null,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isEditingCanvas)
              IgnorePointer(
                child: CustomPaint(
                  painter: _SnapGridPainter(
                    cols: bucket.cols,
                    rows: bucket.rows,
                    gridScale: layout.clampedGridScale,
                    canvasPadding: canvasPad,
                    lineColor: c.line.withValues(alpha: 0.42),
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
                    if (!widget.embeddedInPlayer)
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _editMode = true;
                            _livePreview = false;
                            _desktopPanelOpen = true;
                            _desktopPanelTab = LayoutEditorPanelTab.modules;
                          });
                          if (!isDesktopLayout) {
                            unawaited(
                              showMobileModulePaletteSheet(
                                context: context,
                                onAddModule: (type) =>
                                    _addModule(context, bucket, type),
                              ),
                            );
                          }
                        },
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('Add modules'),
                      ),
                  ],
                ),
              ),
            for (final tile in orderedTiles)
              _buildPositionedTile(
                context: context,
                bucket: bucket,
                layout: layout,
                tile: tile,
                canvasWidth: width,
                canvasHeight: height,
                innerW: innerW,
                innerH: innerH,
                cellW: cellW,
                cellH: cellH,
                isEditingCanvas: isEditingCanvas,
                isDesktopLayout: isDesktopLayout,
                savedPresets: savedPresets,
                activeStyle: activeStyle,
                resolvedColors: resolvedColors,
              ),
            if (resizePreviewRect != null)
              Positioned(
                left: resizePreviewRect.left,
                top: resizePreviewRect.top,
                width: resizePreviewRect.width,
                height: resizePreviewRect.height,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.accentDim.withValues(alpha: 0.28),
                      border: Border.all(color: c.accent, width: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionedTile({
    required BuildContext context,
    required WorkspaceAspectBucket bucket,
    required WorkspaceBucketLayout layout,
    required WorkspaceTile tile,
    required double canvasWidth,
    required double canvasHeight,
    required double innerW,
    required double innerH,
    required double cellW,
    required double cellH,
    required bool isEditingCanvas,
    required bool isDesktopLayout,
    required List<SavedPlayerLayoutPreset> savedPresets,
    required WorkspaceStyleConfig activeStyle,
    required AppColors resolvedColors,
  }) {
    final c = resolvedColors;
    final isInteracting = _activeTileId == tile.id;
    final isSelected = isEditingCanvas && _selectedTileId == tile.id;
    final displayTile = (isInteracting && _isResizing && _previewTile != null)
        ? _previewTile!
        : tile;

    final tileRect = _computeTileRect(
      tile: displayTile,
      bucket: bucket,
      width: canvasWidth,
      height: canvasHeight,
      canvasPad: activeStyle.clampedCanvasPadding,
      tileGap: activeStyle.clampedTileGap,
    );
    final left = tileRect.left;
    final top = tileRect.top;
    final tileW = tileRect.width;
    final tileH = tileRect.height;

    final effectiveRadius = tile.bleed
        ? 0.0
        : (tile.tileRadiusOverride ?? activeStyle.clampedTileRadius);

    final moduleBody = _WorkspaceModuleBody(
      key: ValueKey('body_${tile.id}'),
      tile: tile,
      onSwitchLayout: widget.onSwitchLayout,
    );
    final tileBg = _resolveTileBackground(tile, c, activeStyle.surfaceMode);
    final isBlurBg = tile.backgroundStyle == 'blur';
    final borderColor = widget.embeddedInPlayer
        ? c.line.withValues(alpha: 0.35)
        : c.line;

    // Exact live module surface (WYSIWYG: no 26px header bar!).
    Widget tileSurface = Container(
      decoration: BoxDecoration(
        color: isBlurBg ? Colors.transparent : tileBg,
        borderRadius: effectiveRadius > 0
            ? BorderRadius.circular(effectiveRadius)
            : null,
        border: tile.showBorder
            ? (effectiveRadius > 0
                  ? Border.all(color: borderColor, width: 1)
                  : Border(
                      right: BorderSide(color: borderColor, width: 1),
                      bottom: BorderSide(color: borderColor, width: 1),
                    ))
            : null,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isBlurBg)
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: ColoredBox(color: tileBg),
              ),
            ),
          IgnorePointer(
            ignoring: isEditingCanvas,
            child: ClipRect(child: moduleBody),
          ),
        ],
      ),
    );

    if (effectiveRadius > 0) {
      tileSurface = ClipRRect(
        borderRadius: BorderRadius.circular(effectiveRadius),
        child: tileSurface,
      );
    }

    if (tile.tileOpacity < 0.999) {
      tileSurface = Opacity(opacity: tile.tileOpacity, child: tileSurface);
    }

    if (isEditingCanvas) {
      final showBorderOutline = isSelected || isInteracting;
      tileSurface = GestureDetector(
        key: ValueKey('drag_${tile.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AppHaptics.selection();
          _selectTile(bucket, tile.id);
        },
        onPanStart: (_) {
          AppHaptics.selection();
          final origin = layout.tiles
              .where((t) => t.id == tile.id)
              .firstOrNull;
          if (origin == null) return;
          setState(() {
            _selectedTileId = tile.id;
            _desktopPanelTab = LayoutEditorPanelTab.inspector;
            _activeTileId = tile.id;
            _dragOriginTile = origin;
            _previewTile = origin;
            _previewDragTiles = layout.tiles;
            _dragAccum = Offset.zero;
            _interactionBucket = bucket;
            _isResizing = false;
          });
          _syncSelectedNotifier(bucket);
        },
        onPanUpdate: (details) {
          if (_dragOriginTile == null || _isResizing) return;
          _dragAccum += details.delta;
          final origin = _dragOriginTile!;
          final List<WorkspaceTile> nextTiles;
          if (layout.clampedGridScale > 1 && layout.allowOverlap) {
            final snapped = origin.withSnappedNormRect(
              x: origin.effectiveNormX(bucket) + _dragAccum.dx / innerW,
              y: origin.effectiveNormY(bucket) + _dragAccum.dy / innerH,
              w: origin.effectiveNormW(bucket),
              h: origin.effectiveNormH(bucket),
              bucket: bucket,
              gridScale: layout.clampedGridScale,
            );
            nextTiles = List<WorkspaceTile>.unmodifiable(
              layout.tiles.map((t) => t.id == origin.id ? snapped : t),
            );
          } else {
            final dCol = (_dragAccum.dx / cellW).round();
            final dRow = (_dragAccum.dy / cellH).round();
            nextTiles = swapOrMoveTile(
              layout.tiles,
              origin.id,
              origin.col + dCol,
              origin.row + dRow,
              bucket,
              allowOverlap: layout.allowOverlap,
            );
          }
          final movedSelf = nextTiles
              .where((t) => t.id == origin.id)
              .firstOrNull;
          if (movedSelf != null &&
              (_previewDragTiles == null ||
                  !_tileListsEqual(nextTiles, _previewDragTiles!))) {
            setState(() {
              _previewTile = movedSelf;
              _previewDragTiles = nextTiles;
            });
          }
        },
        onPanEnd: (_) {
          final committed = _previewDragTiles;
          final tileId = tile.id;
          setState(_clearInteraction);
          if (committed != null && !_tileListsEqual(committed, layout.tiles)) {
            _commitDraftTiles(bucket, committed, selectTileId: tileId);
          }
        },
        onPanCancel: () => setState(_clearInteraction),
        child: MouseRegion(
          cursor: isInteracting
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab,
          child: Stack(
            fit: StackFit.expand,
            children: [
              tileSurface,
              // Subtle scrim + crisp 2px accent border when selected.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: effectiveRadius > 0
                        ? BorderRadius.circular(effectiveRadius)
                        : null,
                    color: showBorderOutline
                        ? c.accent.withValues(alpha: 0.06)
                        : Colors.transparent,
                    border: Border.all(
                      color: showBorderOutline
                          ? c.accent
                          : c.line.withValues(alpha: 0.55),
                      width: showBorderOutline ? 2 : 1,
                    ),
                  ),
                ),
              ),
              // Floating compact action pill on selected tile (when not actively dragging).
              if (isSelected && !isInteracting)
                Positioned(
                  top: 6,
                  right: 6,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(40.0, tileW - 12),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topRight,
                      child: Material(
                        color: c.elevated.withValues(alpha: 0.94),
                        elevation: 3,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.accentLine),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _TilePillAction(
                                key: ValueKey('config_${tile.id}'),
                                icon: LucideIcons.slidersHorizontal,
                                tooltip: 'Inspect',
                                color: c.accent,
                                onTap: () {
                                  AppHaptics.selection();
                                  if (isDesktopLayout) {
                                    setState(() {
                                      _desktopPanelOpen = true;
                                      _desktopPanelTab =
                                          LayoutEditorPanelTab.inspector;
                                    });
                                  } else {
                                    unawaited(
                                      _openMobileInspector(
                                        context,
                                        bucket,
                                        layout,
                                        savedPresets,
                                      ),
                                    );
                                  }
                                },
                              ),
                              _TilePillAction(
                                icon: LucideIcons.copy,
                                tooltip: 'Duplicate',
                                color: c.text,
                                onTap: () =>
                                    _duplicateTile(context, bucket, tile),
                              ),
                              _TilePillAction(
                                key: ValueKey('remove_${tile.id}'),
                                icon: LucideIcons.trash2,
                                tooltip: 'Delete',
                                color: c.err,
                                onTap: () => _deleteTile(bucket, tile.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // Live colSpan×rowSpan readout badge while dragging or resizing.
              if (isInteracting)
                Positioned(
                  top: 6,
                  left: 6,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${displayTile.colSpan}×${displayTile.rowSpan}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: c.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              // Touch-friendly bottom-right corner resize handle (28x28 visual, 40x40 hit target).
              if (isSelected)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (_) {
                      AppHaptics.selection();
                      setState(() {
                        _activeTileId = tile.id;
                        _dragOriginTile = tile;
                        _previewTile = tile;
                        _previewDragTiles = null;
                        _dragAccum = Offset.zero;
                        _interactionBucket = bucket;
                        _isResizing = true;
                      });
                    },
                    onPanUpdate: (details) {
                      if (_dragOriginTile == null || !_isResizing) return;
                      _dragAccum += details.delta;
                      final origin = _dragOriginTile!;
                      final WorkspaceTile snapped;
                      if (layout.clampedGridScale > 1 && layout.allowOverlap) {
                        snapped = origin.withSnappedNormRect(
                          x: origin.effectiveNormX(bucket),
                          y: origin.effectiveNormY(bucket),
                          w: origin.effectiveNormW(bucket) + _dragAccum.dx / innerW,
                          h: origin.effectiveNormH(bucket) + _dragAccum.dy / innerH,
                          bucket: bucket,
                          gridScale: layout.clampedGridScale,
                        );
                      } else {
                        final dColSpan = (_dragAccum.dx / cellW).round();
                        final dRowSpan = (_dragAccum.dy / cellH).round();
                        snapped = snapTileResize(
                          origin,
                          layout.tiles,
                          targetColSpan: origin.colSpan + dColSpan,
                          targetRowSpan: origin.rowSpan + dRowSpan,
                          cols: bucket.cols,
                          rows: bucket.rows,
                          allowOverlap: layout.allowOverlap,
                        );
                      }
                      if (snapped != _previewTile) {
                        setState(() => _previewTile = snapped);
                      }
                    },
                    onPanEnd: (_) {
                      final target = _previewTile;
                      final id = tile.id;
                      setState(_clearInteraction);
                      if (target != null && target != tile) {
                        if (target.hasNormRect) {
                          final next = layout.tiles
                              .map((t) => t.id == id ? target : t)
                              .toList(growable: false);
                          _commitDraftTiles(bucket, next, selectTileId: id);
                        } else {
                          _updateTileGeometry(
                            bucket,
                            id,
                            colSpan: target.colSpan,
                            rowSpan: target.rowSpan,
                          );
                        }
                      }
                    },
                    onPanCancel: () => setState(_clearInteraction),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeDownRight,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(8),
                              ),
                            ),
                            child: Icon(
                              LucideIcons.moveDiagonal2,
                              size: 14,
                              color: c.onAccent,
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
      );
    }

    return Positioned(
      key: ValueKey('tile_${tile.id}'),
      left: left,
      top: top,
      width: tileW,
      height: tileH,
      child: tileSurface,
    );
  }
}

class _TilePillAction extends StatelessWidget {
  const _TilePillAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Icon(icon, size: 13, color: color),
        ),
      ),
    );
  }
}

class _EditorTopBar extends StatelessWidget {
  const _EditorTopBar({
    required this.isDesktop,
    this.customTitleBar = false,
    required this.editMode,
    required this.presetName,
    required this.editingPresetId,
    required this.savedPresets,
    required this.draftBuckets,
    required this.isDirty,
    required this.bucket,
    required this.canUndo,
    required this.canRedo,
    required this.desktopPanelOpen,
    required this.onBack,
    required this.onSelectPreset,
    required this.onSelectBucket,
    required this.onUndo,
    required this.onRedo,
    required this.onTogglePreview,
    required this.onEnterEditMode,
    required this.onSave,
    required this.onSaveAs,
    required this.onImportExport,
    required this.onToggleDesktopPanel,
  });

  final bool isDesktop;
  final bool customTitleBar;
  final bool editMode;
  final String presetName;
  final String? editingPresetId;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> draftBuckets;
  final bool isDirty;
  final WorkspaceAspectBucket bucket;
  final bool canUndo;
  final bool canRedo;
  final bool desktopPanelOpen;
  final VoidCallback onBack;
  final ValueChanged<SavedPlayerLayoutPreset> onSelectPreset;
  final ValueChanged<WorkspaceAspectBucket> onSelectBucket;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onTogglePreview;
  final VoidCallback onEnterEditMode;
  final VoidCallback onSave;
  final VoidCallback onSaveAs;
  final VoidCallback onImportExport;
  final VoidCallback onToggleDesktopPanel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sortedPresets = sortSavedPlayerLayoutPresets(savedPresets);

    Widget titleChip = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            presetName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.text,
            ),
          ),
        ),
        if (isDirty) ...[
          const SizedBox(width: 5),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: c.accent,
              shape: BoxShape.circle,
            ),
          ),
        ],
        if (sortedPresets.length > 1) ...[
          const SizedBox(width: 3),
          Icon(LucideIcons.chevronDown, size: 12, color: c.dim),
        ],
      ],
    );

    if (sortedPresets.length > 1) {
      titleChip = PopupMenuButton<String>(
        tooltip: 'Switch layout being edited',
        color: c.elevated,
        onSelected: (id) {
          final target = sortedPresets.where((p) => p.id == id).firstOrNull;
          if (target != null) onSelectPreset(target);
        },
        itemBuilder: (_) => [
          for (final p in sortedPresets)
            PopupMenuItem<String>(
              value: p.id,
              child: Row(
                children: [
                  Icon(
                    p.id == editingPresetId
                        ? LucideIcons.check
                        : LucideIcons.layoutGrid,
                    size: 13,
                    color: p.id == editingPresetId ? c.accent : c.dim,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: isSubLayoutName(p.name)
                          ? TextStyle(fontSize: 12, color: c.dim)
                          : TextStyle(fontSize: 12, color: c.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: titleChip,
        ),
      );
    }

    return DesktopWindowDragArea(
      enabled: customTitleBar,
      child: Container(
        height: 48,
        padding: EdgeInsets.fromLTRB(
          isDesktop ? 10 : 6,
          0,
          customTitleBar ? 0 : (isDesktop ? 10 : 6),
          0,
        ),
        decoration: BoxDecoration(
          color: c.shellSurface,
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            padding: EdgeInsets.zero,
            onPressed: onBack,
            icon: Icon(LucideIcons.arrowLeft, size: 17, color: c.text),
          ),
          const SizedBox(width: 4),
          if (isDesktop)
            Flexible(flex: 0, child: titleChip)
          else
            Expanded(child: titleChip),
          const SizedBox(width: 6),
          if (isDesktop) ...[
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _DesktopBucketSegmented(
                    selected: bucket,
                    draftBuckets: draftBuckets,
                    onSelect: onSelectBucket,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ] else ...[
            _MobileBucketPill(
              selected: bucket,
              draftBuckets: draftBuckets,
              onSelect: onSelectBucket,
            ),
            const SizedBox(width: 2),
          ],
          if (!editMode)
            FilledButton.tonalIcon(
              key: const ValueKey('workspace_edit_button'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: onEnterEditMode,
              icon: const Icon(LucideIcons.slidersHorizontal, size: 14),
              label: const Text('Edit layout', style: TextStyle(fontSize: 12)),
            )
          else ...[
            IconButton(
              tooltip: 'Undo (Ctrl+Z)',
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              padding: EdgeInsets.zero,
              onPressed: canUndo ? onUndo : null,
              icon: Icon(
                LucideIcons.undo2,
                size: 15,
                color: canUndo ? c.text : c.faint,
              ),
            ),
            IconButton(
              tooltip: 'Redo (Ctrl+Shift+Z)',
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              padding: EdgeInsets.zero,
              onPressed: canRedo ? onRedo : null,
              icon: Icon(
                LucideIcons.redo2,
                size: 15,
                color: canRedo ? c.text : c.faint,
              ),
            ),
            if (isDesktop) ...[
              const SizedBox(width: 4),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  side: BorderSide(color: c.line),
                  foregroundColor: c.text,
                ),
                onPressed: onTogglePreview,
                icon: const Icon(LucideIcons.eye, size: 13),
                label: const Text('Preview', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 6),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: isDirty ? c.accent : c.elevated,
                  foregroundColor: isDirty ? c.onAccent : c.text,
                ),
                onPressed: onSave,
                child: const Text(
                  'Save',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ] else ...[
              IconButton(
                tooltip: 'Live Preview',
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                onPressed: onTogglePreview,
                icon: Icon(LucideIcons.eye, size: 15, color: c.text),
              ),
              const SizedBox(width: 2),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  minimumSize: const Size(0, 28),
                  backgroundColor: isDirty ? c.accent : c.elevated,
                  foregroundColor: isDirty ? c.onAccent : c.text,
                ),
                onPressed: onSave,
                child: const Text(
                  'Save',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            PopupMenuButton<String>(
              tooltip: 'More options',
              color: c.elevated,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 160),
              onSelected: (val) {
                switch (val) {
                  case 'save_as':
                    onSaveAs();
                  case 'import_export':
                    onImportExport();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem<String>(
                  value: 'save_as',
                  child: Row(
                    children: [
                      Icon(LucideIcons.bookmarkPlus, size: 14),
                      SizedBox(width: 8),
                      Text('Save As…', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'import_export',
                  child: Row(
                    children: [
                      Icon(LucideIcons.arrowLeftRight, size: 14),
                      SizedBox(width: 8),
                      Text('Export / Import', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                child: Icon(LucideIcons.ellipsisVertical, size: 16, color: c.dim),
              ),
            ),
            if (isDesktop && !desktopPanelOpen)
              IconButton(
                tooltip: 'Show inspector panel',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: EdgeInsets.zero,
                onPressed: onToggleDesktopPanel,
                icon: Icon(LucideIcons.panelRightOpen, size: 15, color: c.dim),
              ),
          ],
          if (customTitleBar) const DesktopWindowButtons(),
        ],
      ),
      ),
    );
  }
}

class _DesktopBucketSegmented extends StatelessWidget {
  const _DesktopBucketSegmented({
    required this.selected,
    required this.draftBuckets,
    required this.onSelect,
  });

  final WorkspaceAspectBucket selected;
  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> draftBuckets;
  final ValueChanged<WorkspaceAspectBucket> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 32,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in WorkspaceAspectBucket.values)
            InkWell(
              borderRadius: BorderRadius.circular(AppTokens.radiusSm - 2),
              onTap: () => onSelect(b),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected == b ? c.elevated : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm - 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      editorBucketIcon(b),
                      size: 13,
                      color: selected == b ? c.accent : c.dim,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      editorBucketShortLabel(b),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected == b
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected == b ? c.text : c.dim,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      draftBuckets[b]?.aspectLabel(b) ?? b.aspectRatioLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: selected == b
                            ? c.accent.withValues(alpha: 0.9)
                            : c.faint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MobileBucketPill extends StatelessWidget {
  const _MobileBucketPill({
    required this.selected,
    required this.draftBuckets,
    required this.onSelect,
  });

  final WorkspaceAspectBucket selected;
  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> draftBuckets;
  final ValueChanged<WorkspaceAspectBucket> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selectedAspect =
        draftBuckets[selected]?.aspectLabel(selected) ??
        selected.aspectRatioLabel;
    return PopupMenuButton<WorkspaceAspectBucket>(
      tooltip: 'Switch screen size bucket',
      color: c.elevated,
      onSelected: onSelect,
      itemBuilder: (_) => [
        for (final b in WorkspaceAspectBucket.values)
          PopupMenuItem<WorkspaceAspectBucket>(
            value: b,
            child: Row(
              children: [
                Icon(
                  editorBucketIcon(b),
                  size: 14,
                  color: selected == b ? c.accent : c.dim,
                ),
                const SizedBox(width: 8),
                Text(
                  '${editorBucketShortLabel(b)} · ${draftBuckets[b]?.aspectLabel(b) ?? b.aspectRatioLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected == b
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: selected == b ? c.accent : c.text,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(editorBucketIcon(selected), size: 12, color: c.accent),
            const SizedBox(width: 4),
            Text(
              selectedAspect,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: c.text,
              ),
            ),
            const SizedBox(width: 2),
            Icon(LucideIcons.chevronDown, size: 11, color: c.dim),
          ],
        ),
      ),
    );
  }
}

class _MobileEditorBottomBar extends StatelessWidget {
  const _MobileEditorBottomBar({
    required this.selectedTile,
    required this.onAddModule,
    required this.onOpenColors,
    required this.onInspectSelected,
    required this.onDeleteSelected,
  });

  final WorkspaceTile? selectedTile;
  final VoidCallback onAddModule;
  final VoidCallback onOpenColors;
  final VoidCallback? onInspectSelected;
  final VoidCallback? onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: onAddModule,
            icon: const Icon(LucideIcons.plus, size: 14),
            label: const Text('Add', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 6),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              side: BorderSide(color: c.line),
              foregroundColor: c.text,
            ),
            onPressed: onOpenColors,
            icon: Icon(LucideIcons.palette, size: 14, color: c.accent),
            label: const Text('Colors', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                side: BorderSide(
                  color: selectedTile != null ? c.accentLine : c.line,
                ),
                foregroundColor: selectedTile != null ? c.text : c.faint,
              ),
              onPressed: onInspectSelected,
              icon: Icon(
                selectedTile?.type.icon ?? LucideIcons.slidersHorizontal,
                size: 14,
                color: selectedTile != null ? c.accent : c.faint,
              ),
              label: Text(
                selectedTile != null
                    ? selectedTile!.type.label
                    : 'Inspect tile',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          if (onDeleteSelected != null) ...[
            const SizedBox(width: 2),
            IconButton(
              tooltip: 'Delete selected tile',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: onDeleteSelected,
              icon: Icon(LucideIcons.trash2, size: 16, color: c.err),
            ),
          ],
        ],
      ),
    );
  }
}

class _SnapGridPainter extends CustomPainter {
  const _SnapGridPainter({
    required this.cols,
    required this.rows,
    required this.lineColor,
    this.gridScale = 1,
    this.canvasPadding = 0.0,
  });

  final int cols;
  final int rows;
  final Color lineColor;
  final int gridScale;
  final double canvasPadding;

  @override
  void paint(Canvas canvas, Size size) {
    final pad = canvasPadding.clamp(0.0, math.min(size.width, size.height) / 4);
    final innerW = math.max(1.0, size.width - pad * 2);
    final innerH = math.max(1.0, size.height - pad * 2);
    final scale = gridScale.clamp(1, 4);
    final totalCols = cols * scale;
    final totalRows = rows * scale;
    final majorPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    final minorPaint = Paint()
      ..color = lineColor.withValues(alpha: lineColor.a * 0.45)
      ..strokeWidth = 0.75;

    final stepW = innerW / totalCols;
    final stepH = innerH / totalRows;
    for (var c = 1; c < totalCols; c++) {
      final x = pad + c * stepW;
      final isMajor = c % scale == 0;
      canvas.drawLine(
        Offset(x, pad),
        Offset(x, pad + innerH),
        isMajor ? majorPaint : minorPaint,
      );
    }
    for (var r = 1; r < totalRows; r++) {
      final y = pad + r * stepH;
      final isMajor = r % scale == 0;
      canvas.drawLine(
        Offset(pad, y),
        Offset(pad + innerW, y),
        isMajor ? majorPaint : minorPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SnapGridPainter oldDelegate) =>
      oldDelegate.cols != cols ||
      oldDelegate.rows != rows ||
      oldDelegate.gridScale != gridScale ||
      oldDelegate.canvasPadding != canvasPadding ||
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
    final artFit = tile.config['artFit'] is String
        ? tile.config['artFit'] as String
        : 'contain';
    switch (tile.type) {
      case WorkspaceModuleType.artwork:
        return _ArtworkModule(
          titleStyle: tile.titleStyle,
          artFit: artFit,
          elevatedShadow: tile.elevatedShadow,
        );
      case WorkspaceModuleType.transport:
        return _TransportModule(compactControls: tile.compactControls);
      case WorkspaceModuleType.queue:
        return _QueueModule(
          showHeader: tile.showHeader,
          compactRows: tile.compactRows,
        );
      case WorkspaceModuleType.lyrics:
        return _LyricsModule(
          lyricsOnly: tile.lyricsOnly,
          lyricsStyle: tile.lyricsStyle,
          lyricsAlign: tile.lyricsAlign,
          karaoke: tile.karaoke,
          lyricsScale: tile.lyricsScale,
          lyricsEdgeFade: tile.lyricsEdgeFade,
          onTap: tile.lyricsTapAction == 'open_lyrics'
              ? () => onSwitchLayout?.call(
                  tile.lyricsTapTarget ?? 'saved:preset_sub_lyrics',
                )
              : null,
        );
      case WorkspaceModuleType.visualizer:
        return _VisualizerModule(
          config: tile.visualizerConfig,
          showHeader: tile.showHeader,
        );
      case WorkspaceModuleType.equalizer:
        return _EqualizerModule(
          showHeader: tile.showHeader,
          compactControls: tile.compactControls,
        );
      case WorkspaceModuleType.audioSpecs:
        return _AudioSpecsModule(
          showHeader: tile.showHeader,
          compactRows: tile.compactRows,
        );
      case WorkspaceModuleType.sessions:
        return _SessionsModule(showHeader: tile.showHeader);
      case WorkspaceModuleType.library:
        return _LibraryModule(compactRows: tile.compactRows);
      case WorkspaceModuleType.layoutSwitch:
        return _LayoutSwitchModule(
          tile: tile,
          onSwitchLayout: onSwitchLayout,
        );
    }
  }
}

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
    final icon = kLayoutButtonIcons[tile.buttonIcon] ?? LucideIcons.layers;

    return LayoutBuilder(
      builder: (context, constraints) {
        final iconOnly = constraints.maxWidth < 90;
        final pillScale = math
            .max(
              AppScale.of(context),
              math.min(
                constraints.maxWidth / 160.0,
                constraints.maxHeight / 48.0,
              ),
            )
            .clamp(0.9, 1.7);
        final iconSize = iconOnly
            ? (18.0 * pillScale).clamp(16.0, 30.0)
            : (16.0 * pillScale).clamp(14.0, 26.0);
        final fontSize = (12.5 * pillScale).clamp(11.5, 20.0);
        final gap = (6.0 * pillScale).clamp(4.0, 12.0);
        final padH = (8.0 * pillScale).clamp(6.0, 18.0);
        final padV = (4.0 * pillScale).clamp(2.0, 10.0);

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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: padH,
                    vertical: padV,
                  ),
                  child: iconOnly
                      ? Icon(icon, size: iconSize, color: c.accent)
                      : ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.max(
                              24.0,
                              constraints.maxWidth - padH * 2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: iconSize, color: c.accent),
                              SizedBox(width: gap),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: fontSize,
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
  const _ArtworkModule({
    this.titleStyle = 'below',
    this.artFit = 'contain',
    this.elevatedShadow = false,
  });

  final String titleStyle;
  final String artFit;
  final bool elevatedShadow;

  Widget _wrapArtworkShadow(Widget child, double radius) {
    if (!elevatedShadow) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.44),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final track = ref.watch(playbackProvider.select((p) => p.currentTrack));

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final uiScale = AppScale.of(context);
        final textScale = math
            .max(uiScale, (w / 340.0).clamp(1.0, 1.45))
            .clamp(1.0, 1.55);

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
                    size: math.min(36.0 * uiScale, math.min(w, h) * 0.4).clamp(
                      16.0,
                      54.0,
                    ),
                    color: c.faint,
                  ),
                  if (h >= 72) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Nothing playing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: (12.0 * textScale).clamp(12.0, 18.0),
                        color: c.dim,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        // Cover-only mode (either configured or tiny tile).
        if (titleStyle == 'hidden' || h < 76 || w < 110) {
          if (artFit == 'cover') {
            final artSize = math.max(w, h);
            return ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: CoverArtView(
                  coverIdOrUrl: track.coverArt,
                  size: artSize,
                  radius: 0,
                ),
              ),
            );
          }
          final artSize = math.max(24.0, math.min(w, h) - 12);
          return Center(
            child: _wrapArtworkShadow(
              CoverArtView(
                coverIdOrUrl: track.coverArt,
                size: artSize,
                radius: AppTokens.radiusSm,
              ),
              AppTokens.radiusSm,
            ),
          );
        }

        final artistNav = track.navigableArtists.isNotEmpty
            ? track.navigableArtists.first
            : null;

        // Title-only typography mode.
        if (titleStyle == 'title_only') {
          final titleOnlyScale = math.min(
            textScale,
            (h / 80.0).clamp(1.0, 1.55),
          );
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
                    fontSize: ((h >= 110 ? 18.0 : 14.0) * titleOnlyScale).clamp(
                      14.0,
                      28.0,
                    ),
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
                    style: TextStyle(
                      fontSize: (13.0 * titleOnlyScale).clamp(13.0, 20.0),
                      color: c.dim,
                    ),
                  ),
                ],
                if (h >= 96 && track.album.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    track.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: (11.0 * titleOnlyScale).clamp(11.0, 17.0),
                      color: c.faint,
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        // Title overlay mode: full cover art with bottom gradient scrim.
        if (titleStyle == 'overlay') {
          final artSize = math.max(44.0, math.min(w, h) - 12);
          final overlayScale = math.min(
            textScale,
            (artSize / 160.0).clamp(1.0, 1.55),
          );
          return Center(
            child: _wrapArtworkShadow(
              SizedBox(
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
                              style: TextStyle(
                                fontSize: (13.0 * overlayScale).clamp(
                                  13.0,
                                  21.0,
                                ),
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
                                  fontSize: (11.0 * overlayScale).clamp(
                                    11.0,
                                    17.0,
                                  ),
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
            AppTokens.radiusMd,
          ),
        );
        }

        // Horizontal mode when wide & short.
        if (w > h * 1.25 && h < 190) {
          final artSize = math.max(40.0, h - 20).clamp(40.0, 140.0);
          final hTextScale = math.min(textScale, (h / 90.0).clamp(1.0, 1.55));
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _wrapArtworkShadow(
                  CoverArtView(
                    coverIdOrUrl: track.coverArt,
                    size: artSize,
                    radius: AppTokens.radiusMd,
                  ),
                  AppTokens.radiusMd,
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
                          fontSize: (14.0 * hTextScale).clamp(14.0, 22.0),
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
                            style: TextStyle(
                              fontSize: (12.0 * hTextScale).clamp(12.0, 18.0),
                              color: c.dim,
                            ),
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
                            style: TextStyle(
                              fontSize: (11.0 * hTextScale).clamp(11.0, 16.0),
                              color: c.faint,
                            ),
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
        final vTextScale = math.min(textScale, (h / 160.0).clamp(1.0, 1.55));
        final textBlockH = (showAlbum ? 62.0 : 44.0) * vTextScale;
        final artSize = math
            .min(w - 24, h - textBlockH - 24)
            .clamp(44.0, 340.0 * uiScale);

        return Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: _wrapArtworkShadow(
                  CoverArtView(
                    coverIdOrUrl: track.coverArt,
                    size: artSize,
                    radius: AppTokens.radiusMd,
                  ),
                  AppTokens.radiusMd,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: (14.0 * vTextScale).clamp(14.0, 22.0),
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
                    style: TextStyle(
                      fontSize: (12.0 * vTextScale).clamp(12.0, 18.0),
                      color: c.dim,
                    ),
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
                    style: TextStyle(
                      fontSize: (11.0 * vTextScale).clamp(11.0, 16.0),
                      color: c.faint,
                    ),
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
  const _TransportModule({this.compactControls = false});

  final bool compactControls;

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
        final s = AppScale.of(context);
        final fitScale = math.min(w / 320.0, h / 145.0);
        final maxScaleForHeight = h < 95
            ? (h / 72.0).clamp(0.72, 1.15)
            : (h / 92.0).clamp(0.85, 1.85);
        final tileScale = math
            .min(math.max(s, fitScale), maxScaleForHeight)
            .clamp(h < 95 ? 0.72 : 0.85, 1.85);

        final playDiameter = (44.0 * tileScale).clamp(32.0, 76.0);
        final prevNextBtnSize = (36.0 * tileScale).clamp(30.0, 56.0);
        final prevNextIconSize = (19.0 * tileScale).clamp(16.0, 30.0);
        final shuffleRepeatBtnSize = (34.0 * tileScale).clamp(28.0, 52.0);
        final shuffleRepeatIconSize = (17.0 * tileScale).clamp(14.0, 26.0);
        final playGap = (6.0 * tileScale).clamp(4.0, 14.0);
        final sideGap = (4.0 * tileScale).clamp(2.0, 10.0);

        final seekTrackH = (3.5 * tileScale).clamp(3.0, 6.0);
        final seekThumbR = (5.5 * tileScale).clamp(5.0, 9.5);
        final seekOverlayR = (11.0 * tileScale).clamp(10.0, 18.0);
        final timeFontSize = (11.0 * tileScale).clamp(10.0, 16.0);
        final seekRowH = (32.0 * tileScale).clamp(26.0, 48.0);

        final muteBtnSize = (30.0 * tileScale).clamp(26.0, 46.0);
        final muteIconSize = (15.0 * tileScale).clamp(14.0, 24.0);
        final volTrackH = (3.0 * tileScale).clamp(2.5, 5.0);
        final volThumbR = (5.0 * tileScale).clamp(4.5, 8.5);
        final volOverlayR = (9.5 * tileScale).clamp(8.5, 16.0);
        final volRowH = (30.0 * tileScale).clamp(26.0, 46.0);

        final showShuffleRepeat = !widget.compactControls && w >= 220;
        final showScrubber = h >= 100;
        final showVolume =
            !widget.compactControls &&
            h >= math.max(175.0, 145.0 * tileScale) &&
            w >= 180;

        Widget playButton() => Semantics(
          label: pb.playing ? 'Pause' : 'Play',
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(playDiameter),
            onTap: () {
              AppHaptics.light();
              unawaited(ctrl.togglePlayPause());
            },
            child: Container(
              width: playDiameter,
              height: playDiameter,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                pb.playing ? LucideIcons.pause : LucideIcons.play,
                size: playDiameter * 0.48,
                color: c.onAccent,
              ),
            ),
          ),
        );

        Widget controlsRow() => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showShuffleRepeat) ...[
              IconButton(
                tooltip: 'Shuffle',
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints(
                  minWidth: shuffleRepeatBtnSize,
                  minHeight: shuffleRepeatBtnSize,
                ),
                padding: EdgeInsets.zero,
                onPressed: () => unawaited(ctrl.toggleShuffle()),
                icon: Icon(
                  LucideIcons.shuffle,
                  size: shuffleRepeatIconSize,
                  color: pb.queue.shuffled ? c.accent : c.dim,
                ),
              ),
              SizedBox(width: sideGap),
            ],
            IconButton(
              tooltip: 'Previous',
              visualDensity: VisualDensity.compact,
              constraints: BoxConstraints(
                minWidth: prevNextBtnSize,
                minHeight: prevNextBtnSize,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => unawaited(ctrl.previous()),
              icon: Icon(
                LucideIcons.skipBack,
                size: prevNextIconSize,
                color: c.text,
              ),
            ),
            SizedBox(width: playGap),
            playButton(),
            SizedBox(width: playGap),
            IconButton(
              tooltip: 'Next',
              visualDensity: VisualDensity.compact,
              constraints: BoxConstraints(
                minWidth: prevNextBtnSize,
                minHeight: prevNextBtnSize,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => unawaited(ctrl.next()),
              icon: Icon(
                LucideIcons.skipForward,
                size: prevNextIconSize,
                color: c.text,
              ),
            ),
            if (showShuffleRepeat) ...[
              SizedBox(width: sideGap),
              IconButton(
                tooltip: pb.queue.repeatMode.label,
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints(
                  minWidth: shuffleRepeatBtnSize,
                  minHeight: shuffleRepeatBtnSize,
                ),
                padding: EdgeInsets.zero,
                onPressed: () => unawaited(ctrl.cycleRepeatMode()),
                icon: Icon(
                  pb.queue.repeatMode == RepeatMode.one
                      ? LucideIcons.repeat1
                      : LucideIcons.repeat,
                  size: shuffleRepeatIconSize,
                  color: pb.queue.repeatMode == RepeatMode.off
                      ? c.dim
                      : c.accent,
                ),
              ),
            ],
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
          padding: EdgeInsets.symmetric(
            horizontal: (10.0 * tileScale).clamp(8.0, 20.0),
            vertical: 6,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: seekRowH,
                child: Row(
                  children: [
                    Text(
                      _fmt(Duration(milliseconds: posMs.round())),
                      style: TextStyle(
                        fontSize: timeFontSize,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: c.dim,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: seekTrackH,
                          thumbShape: RoundSliderThumbShape(
                            enabledThumbRadius: seekThumbR,
                          ),
                          overlayShape: RoundSliderOverlayShape(
                            overlayRadius: seekOverlayR,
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
                        fontSize: timeFontSize,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: c.dim,
                      ),
                    ),
                  ],
                ),
              ),
              FittedBox(fit: BoxFit.scaleDown, child: controlsRow()),
              if (showVolume) ...[
                SizedBox(height: (2.0 * tileScale).clamp(2.0, 6.0)),
                SizedBox(
                  height: volRowH,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: pb.volume <= 0.01 ? 'Unmute' : 'Mute',
                        visualDensity: VisualDensity.compact,
                        constraints: BoxConstraints(
                          minWidth: muteBtnSize,
                          minHeight: muteBtnSize,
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
                          size: muteIconSize,
                          color: c.dim,
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: volTrackH,
                            thumbShape: RoundSliderThumbShape(
                              enabledThumbRadius: volThumbR,
                            ),
                            overlayShape: RoundSliderOverlayShape(
                              overlayRadius: volOverlayR,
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
  const _QueueModule({
    this.showHeader = true,
    this.compactRows = false,
  });

  final bool showHeader;
  final bool compactRows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final queue = ref.watch(playbackProvider.select((p) => p.queue));
    final ctrl = ref.read(playbackControllerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveShowHeader = showHeader && constraints.maxHeight >= 76;
        final compactRow = compactRows || constraints.maxWidth < 210;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (effectiveShowHeader)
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
  const _LyricsModule({
    this.lyricsOnly = false,
    this.lyricsStyle = 'scrolling',
    this.lyricsAlign = 'left',
    this.karaoke = true,
    this.lyricsScale = 1.0,
    this.lyricsEdgeFade = true,
    this.onTap,
  });

  final bool lyricsOnly;
  final String lyricsStyle;
  final String lyricsAlign;
  final bool karaoke;
  final double lyricsScale;
  final bool lyricsEdgeFade;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final displayStyle = switch (lyricsStyle) {
      'spotlight' => LyricsDisplayStyle.spotlight,
      'caption' => LyricsDisplayStyle.caption,
      _ => LyricsDisplayStyle.scrolling,
    };
    final textAlign = switch (lyricsAlign) {
      'center' => TextAlign.center,
      'right' => TextAlign.right,
      _ => TextAlign.left,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            lyricsOnly ||
            constraints.maxHeight < 140 ||
            constraints.maxWidth < 260;
        return ClipRect(
          child: LyricsView(
            hideToolbar: compact,
            displayStyle: displayStyle,
            textAlign: textAlign,
            karaoke: karaoke,
            fontScale: lyricsScale,
            edgeFade: lyricsEdgeFade,
            onTap: onTap,
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Visualizer Module (live real-time spectrum bound to visualizerBandsStream)
// ---------------------------------------------------------------------------

class _VisualizerModule extends ConsumerWidget {
  const _VisualizerModule({
    required this.config,
    this.showHeader = true,
  });

  final VisualizerConfig config;
  final bool showHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final playing = ref.watch(playbackProvider.select((p) => p.playing));
    final supported =
        ref.read(playbackControllerProvider).supportsRealVisualizer;

    return LayoutBuilder(
      builder: (context, constraints) {
        final renderHeader = showHeader && constraints.maxHeight >= 80;
        final visualizer = AmbientVisualizerBar(
          accentColor: c.accent,
          secondaryColor: c.secondary,
          baselineColor: c.line,
          configOverride: config,
          fillAvailableHeight: true,
        );

        if (!renderHeader) {
          return visualizer;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: visualizer,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 6. Equalizer Module (resize-aware: hides labels/preset bar when short)
// ---------------------------------------------------------------------------

class _EqualizerModule extends ConsumerWidget {
  const _EqualizerModule({
    this.showHeader = true,
    this.compactControls = false,
  });

  final bool showHeader;
  final bool compactControls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final eq = ref.watch(settingsProvider.select((s) => s.equalizerConfig));
    final notifier = ref.read(settingsProvider.notifier);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final showPresetBar = showHeader && h >= 115;
        final showFreqLabels = !compactControls && h >= 135;
        final showGainLabels = !compactControls && h >= 185 && w >= 280;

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
  const _AudioSpecsModule({
    this.showHeader = true,
    this.compactRows = false,
  });

  final bool showHeader;
  final bool compactRows;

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

        if (compactRows || h < 105) {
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
            if (showHeader)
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
  const _SessionsModule({this.showHeader = true});

  final bool showHeader;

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
            if (showHeader)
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
  const _LibraryModule({this.compactRows = false});

  final bool compactRows;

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
        final compactRow = widget.compactRows || constraints.maxWidth < 210;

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

/// 2-tab dialog to export the active (or specified) player layout as a
/// clipboard-safe base64 bundle, or import a base64 / JSON layout with live
/// decoded preview.
Future<SavedPlayerLayoutPreset?> showImportExportPlayerLayoutDialog(
  BuildContext context,
  WidgetRef ref, {
  String? savedPresetId,
  String? exportName,
  Map<WorkspaceAspectBucket, WorkspaceBucketLayout>? draftBuckets,
}) async {
  final layoutState = ref.read(workspaceLayoutProvider);
  final notifier = ref.read(workspaceLayoutProvider.notifier);
  final activeId = ref.read(settingsProvider).expandedPlayerLayout;
  final effectiveSavedId =
      savedPresetId ?? (isSavedPlayerLayoutId(activeId) ? activeId : null);
  final effectiveName =
      exportName ??
      (effectiveSavedId != null
          ? layoutState.savedPresetById(effectiveSavedId)?.name
          : playerLayoutLabel(activeId)) ??
      'Custom Layout';

  final String exportedBase64;
  if (draftBuckets != null && draftBuckets.isNotEmpty) {
    exportedBase64 = encodePlayerLayoutPresetBase64(
      name: effectiveName,
      layoutsByBucket: draftBuckets,
      rootPresetId: effectiveSavedId,
      allSavedPresets: layoutState.savedPresets,
    );
  } else {
    exportedBase64 = notifier.exportPresetBase64(
      savedPresetId: effectiveSavedId,
      name: effectiveName,
    );
  }
  final exportBundle = decodePlayerLayoutPresetBundleBase64(exportedBase64);

  final importController = TextEditingController();
  var activeTab = 0; // 0 = Export, 1 = Import
  var copied = false;
  String? importError;
  DecodedPlayerLayoutBundle? decodedPreview;
  SavedPlayerLayoutPreset? imported;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final c = ctx.colors;

        void updateImportText(String raw) {
          final trimmed = raw.trim();
          if (trimmed.isEmpty) {
            setDialogState(() {
              decodedPreview = null;
              importError = null;
            });
            return;
          }
          final bundle = decodePlayerLayoutPresetBundleBase64(trimmed);
          setDialogState(() {
            decodedPreview = bundle;
            importError = bundle == null
                ? 'Invalid layout code — paste a valid base64 or JSON layout.'
                : null;
          });
        }

        Widget bucketSummaryRow(SavedPlayerLayoutPreset preset) {
          return Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final b in WorkspaceAspectBucket.values)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: c.line),
                  ),
                  child: Text(
                    '${editorBucketShortLabel(b)}: ${preset.layoutFor(b).tiles.length}',
                    style: TextStyle(fontSize: 10, color: c.dim),
                  ),
                ),
            ],
          );
        }

        return AlertDialog(
          backgroundColor: c.elevated,
          title: Row(
            children: [
              Icon(LucideIcons.arrowLeftRight, size: 18, color: c.accent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Export / Import Layout',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 2-tab segmented switcher
                Container(
                  height: 34,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    children: [
                      for (final tab in const [
                        (0, 'Export', LucideIcons.upload),
                        (1, 'Import', LucideIcons.download),
                      ])
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm - 2,
                            ),
                            onTap: () =>
                                setDialogState(() => activeTab = tab.$1),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: activeTab == tab.$1
                                    ? c.elevated
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusSm - 2,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    tab.$3,
                                    size: 13,
                                    color: activeTab == tab.$1
                                        ? c.accent
                                        : c.dim,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    tab.$2,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: activeTab == tab.$1
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: activeTab == tab.$1
                                          ? c.text
                                          : c.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (activeTab == 0) ...[
                  // Export tab
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(color: c.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.layoutGrid,
                              size: 14,
                              color: c.accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                effectiveName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                            ),
                            if ((exportBundle?.dependencies.length ?? 0) > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: c.accentDim.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '+${exportBundle!.dependencies.length} sub-layout${exportBundle.dependencies.length == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (exportBundle != null) ...[
                          const SizedBox(height: 8),
                          bucketSummaryRow(exportBundle.primary),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    constraints: const BoxConstraints(maxHeight: 110),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(color: c.line),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        exportedBase64,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                          color: c.dim,
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  // Import tab
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Paste a Kikite base64 or JSON layout code below.',
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          if (!ctx.mounted) return;
                          final text = data?.text?.trim() ?? '';
                          if (text.isEmpty) {
                            setDialogState(
                              () => importError = 'Clipboard is empty.',
                            );
                            return;
                          }
                          importController.text = text;
                          updateImportText(text);
                        },
                        icon: const Icon(LucideIcons.clipboardPaste, size: 14),
                        label: const Text(
                          'Paste',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: importController,
                    maxLines: 4,
                    minLines: 3,
                    onChanged: updateImportText,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: c.text,
                    ),
                    decoration: InputDecoration(
                      hintText: '$kPlayerLayoutBase64Prefix...',
                      filled: true,
                      fillColor: c.bg,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: c.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: c.line),
                      ),
                      errorText: importError,
                    ),
                  ),
                  if (decodedPreview != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.accentDim.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: c.accentLine),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.circleCheck,
                                size: 15,
                                color: c.accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  decodedPreview!.primary.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.text,
                                  ),
                                ),
                              ),
                              if (decodedPreview!.dependencies.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.elevated,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: c.accentLine),
                                  ),
                                  child: Text(
                                    '+${decodedPreview!.dependencies.length} bundled sub-layout${decodedPreview!.dependencies.length == 1 ? '' : 's'}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          bucketSummaryRow(decodedPreview!.primary),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            if (activeTab == 0)
              FilledButton.icon(
                onPressed: () {
                  AppHaptics.selection();
                  unawaited(
                    Clipboard.setData(ClipboardData(text: exportedBase64)),
                  );
                  setDialogState(() => copied = true);
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(
                      content: Text('Layout base64 copied to clipboard'),
                    ),
                  );
                },
                icon: Icon(
                  copied ? LucideIcons.check : LucideIcons.copy,
                  size: 15,
                ),
                label: Text(copied ? 'Copied' : 'Copy Base64'),
              )
            else
              FilledButton.icon(
                onPressed: decodedPreview == null
                    ? null
                    : () {
                        final saved = ref
                            .read(workspaceLayoutProvider.notifier)
                            .importPresetBase64(importController.text);
                        if (saved != null) {
                          imported = saved;
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              content: Text('Imported "${saved.name}"'),
                            ),
                          );
                        } else {
                          setDialogState(() {
                            importError =
                                'Failed to import layout. Check the code and try again.';
                          });
                        }
                      },
                icon: const Icon(LucideIcons.download, size: 15),
                label: const Text('Confirm Import'),
              ),
          ],
        );
      },
    ),
  );
  importController.dispose();
  return imported;
}
