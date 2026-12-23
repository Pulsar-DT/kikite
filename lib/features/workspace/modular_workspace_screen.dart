import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/equalizer.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/desktop/window_controls.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../shared/desktop_window_chrome.dart';
import '../../shared/widgets/star_rating.dart';
import '../player/ambient_visualizer.dart';
import '../player/expanded_player_screen.dart';
import '../player/lyrics_view.dart';
import '../player/player_widgets.dart';
import '../sessions/sessions_sheet.dart';
import 'layout_editor_inspector.dart';
import 'modules/action_modules.dart';
import 'modules/artwork_module.dart';
import 'modules/info_and_utility_modules.dart';
import 'modules/playback_buttons_module.dart';
import 'modules/seekbar_module.dart';
import 'modules/track_info_module.dart';
import 'modules/volume_slider_module.dart';
import 'modules/workspace_tile_colors.dart';
import 'workspace_layout.dart';
import 'workspace_tile_clipboard.dart';

/// Wraps a [SingleActivator] with a live guard predicate so `CallbackShortcuts`
/// returns `KeyEventResult.ignored` whenever the shortcut is disallowed (for
/// example while a `TextField` has focus), preventing printable keys (`P`,
/// `[`, `]`, `Tab`, etc.) from being swallowed during text entry.
class _GuardedShortcutActivator extends ShortcutActivator {
  const _GuardedShortcutActivator(this.inner, this.isAllowed);

  final SingleActivator inner;
  final bool Function() isAllowed;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      isAllowed() && inner.accepts(event, state);

  @override
  Iterable<LogicalKeyboardKey>? get triggers => inner.triggers;

  @override
  String debugDescribeKeys() => inner.debugDescribeKeys();
}

class _WorkspaceDraftSnapshot {
  const _WorkspaceDraftSnapshot({
    required this.buckets,
    required this.style,
  });

  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> buckets;
  final WorkspaceStyleConfig style;
}

/// Player Layout Editor & embedded modular player renderer — aspect-ratio-aware
/// snapped grid with live Kikite modules and full drag/resize/preset/JSON
/// customization.
class ModularWorkspaceScreen extends ConsumerStatefulWidget {
  const ModularWorkspaceScreen({
    super.key,
    this.embeddedInPlayer = false,
    this.hasExternalTitleBar = false,
    this.paintOwnBackdrop = true,
    this.fullscreen = false,
    this.controlsVisible = true,
    this.showSidePanel = true,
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

  /// When `false`, skips painting the workspace background because an outer
  /// shell (such as `ExpandedPlayerOverlay`) already paints the full-bleed
  /// [WorkspaceStyleBackdrop] behind the header and canvas without seams.
  final bool paintOwnBackdrop;

  /// Whether the enclosing player is currently in fullscreen presentation mode.
  final bool fullscreen;

  /// Whether interactive player chrome/controls are currently visible (used in
  /// fullscreen mode to auto-hide lyrics toolbars and tab bars when idle).
  final bool controlsVisible;

  /// Whether collapsible side panels (tiles with `collapsiblePanel: true`) are
  /// currently shown. When `false`, collapsible panels hide and remaining
  /// visible tiles smoothly center horizontally on the canvas.
  final bool showSidePanel;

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
  WorkspaceStyleConfig _draftStyle = const WorkspaceStyleConfig();

  // Local draft & undo/redo state for direct layout editing (non-embedded).
  String? _editingPresetId;
  String _editingPresetName = '';
  bool _draftInitialized = false;
  bool _draftLoadedFromDb = false;
  Map<WorkspaceAspectBucket, WorkspaceBucketLayout> _draftBuckets =
      <WorkspaceAspectBucket, WorkspaceBucketLayout>{};
  String _savedHash = '';
  final List<_WorkspaceDraftSnapshot> _undoStack =
      <_WorkspaceDraftSnapshot>[];
  final List<_WorkspaceDraftSnapshot> _redoStack =
      <_WorkspaceDraftSnapshot>[];
  bool _isDirty = false;

  // Selection & inspector panel state.
  final FocusNode _editorFocusNode = FocusNode(
    debugLabel: 'layoutEditorCanvas',
  );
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

  // Per-tile pointer inactivity auto-hide state (only active when not editing
  // and at least one tile opts into autoHideInactivity).
  Timer? _pointerIdleTimer;
  int _pointerIdleSec = 0;
  int _maxAutoHideDelaySec = 0;

  // Per-tile active tab (0 = Queue, 1 = Lyrics) for tabbed Queue | Lyrics
  // panels, used by autoHideWhenNoLyrics.
  final Map<String, int> _tabbedTileTabs = <String, int>{};

  @override
  void dispose() {
    _pointerIdleTimer?.cancel();
    _editorFocusNode.dispose();
    _selectedTileNotifier.dispose();
    _styleNotifier.dispose();
    _bucketLayoutNotifier.dispose();
    super.dispose();
  }

  void _reclaimEditorFocus({bool forcePrimary = false}) {
    if (!mounted || !_editMode) return;
    if (forcePrimary || (!_isTextInputFocused() && !_editorFocusNode.hasFocus)) {
      _editorFocusNode.requestFocus();
    }
  }

  bool _pointerIdleFor(int delaySec) => _pointerIdleSec >= delaySec;

  void _startPointerIdleTimer() {
    _pointerIdleTimer?.cancel();
    if (_maxAutoHideDelaySec <= 0 || _pointerIdleSec >= _maxAutoHideDelaySec) {
      _pointerIdleTimer = null;
      return;
    }
    _pointerIdleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _pointerIdleSec++;
      if (_pointerIdleSec >= _maxAutoHideDelaySec) {
        _pointerIdleTimer?.cancel();
        _pointerIdleTimer = null;
      }
      if (mounted) {
        setState(() {});
      }
    });
  }

  void _syncAutoHideTimer(int maxDelaySec) {
    if (maxDelaySec <= 0) {
      if (_pointerIdleTimer != null) {
        _pointerIdleTimer!.cancel();
        _pointerIdleTimer = null;
      }
      _pointerIdleSec = 0;
      _maxAutoHideDelaySec = 0;
      return;
    }
    _maxAutoHideDelaySec = maxDelaySec;
    if (_pointerIdleSec < _maxAutoHideDelaySec &&
        (_pointerIdleTimer == null || !_pointerIdleTimer!.isActive)) {
      _startPointerIdleTimer();
    }
  }

  void _onPointerActivity() {
    if (_maxAutoHideDelaySec <= 0) return;
    if (_pointerIdleSec != 0) {
      setState(() => _pointerIdleSec = 0);
    }
    _startPointerIdleTimer();
  }

  void _handleTabbedTileTabChanged(String tileId, int tab) {
    if (_tabbedTileTabs[tileId] == tab) return;
    setState(() => _tabbedTileTabs[tileId] = tab);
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
    AppLocalizations l10n,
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
    _draftStyle = resolved?.style ?? const WorkspaceStyleConfig();
    _editingPresetId = resolved?.id;
    _editingPresetName =
        resolved?.name ??
        localizedPlayerLayoutLabel(
          l10n,
          activePlayerLayoutId,
          savedPresets: layoutState.savedPresets,
        );
    _savedHash = _currentDraftHash();
    _undoStack.clear();
    _redoStack.clear();
    _isDirty = false;
    _draftInitialized = true;
    _draftLoadedFromDb = layoutState.loaded;
    _styleNotifier.value = _draftStyle;
  }

  String _currentDraftHash() =>
      layoutBucketsContentHash(_draftBuckets, style: _draftStyle);

  void _pushUndoSnapshot() {
    final snapshot = _WorkspaceDraftSnapshot(
      buckets: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
        _draftBuckets,
      ),
      style: _draftStyle,
    );
    _undoStack.add(snapshot);
    if (_undoStack.length > _maxUndoEntries) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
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
    _pushUndoSnapshot();

    final nextMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    );
    nextMap[bucket] = current.copyWith(
      tiles: List<WorkspaceTile>.unmodifiable(nextTiles),
    );

    setState(() {
      _draftBuckets = nextMap;
      _isDirty = _currentDraftHash() != _savedHash;
      if (clearSelection) {
        _selectedTileId = null;
        _desktopPanelTab = LayoutEditorPanelTab.modules;
      } else if (selectTileId != null) {
        _selectedTileId = selectTileId;
        _desktopPanelTab = LayoutEditorPanelTab.inspector;
      }
    });
    _bucketLayoutNotifier.value = _draftLayoutFor(bucket);
    _syncSelectedNotifier(bucket);
  }

  void _applyDraftSnapshot(
    WorkspaceAspectBucket bucket,
    _WorkspaceDraftSnapshot target,
  ) {
    setState(() {
      _clearInteraction();
      _draftBuckets = target.buckets;
      _draftStyle = target.style;
      _isDirty = _currentDraftHash() != _savedHash;
      if (_selectedTileId != null &&
          !_draftLayoutFor(bucket).tiles.any((t) => t.id == _selectedTileId)) {
        _selectedTileId = null;
        _desktopPanelTab = LayoutEditorPanelTab.modules;
      }
    });
    _styleNotifier.value = _draftStyle;
    _bucketLayoutNotifier.value = _draftLayoutFor(bucket);
    _syncSelectedNotifier(bucket);
  }

  void _undo(WorkspaceAspectBucket bucket) {
    if (_undoStack.isEmpty) return;
    AppHaptics.selection();
    final current = _WorkspaceDraftSnapshot(
      buckets: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
        _draftBuckets,
      ),
      style: _draftStyle,
    );
    final previous = _undoStack.removeLast();
    _redoStack.add(current);
    _applyDraftSnapshot(bucket, previous);
  }

  void _redo(WorkspaceAspectBucket bucket) {
    if (_redoStack.isEmpty) return;
    AppHaptics.selection();
    final current = _WorkspaceDraftSnapshot(
      buckets: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
        _draftBuckets,
      ),
      style: _draftStyle,
    );
    final next = _redoStack.removeLast();
    _undoStack.add(current);
    _applyDraftSnapshot(bucket, next);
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
          SnackBar(
            content: Text(context.l10n.wsNoRoomToAddModule),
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
          SnackBar(
            content: Text(context.l10n.wsNoRoomToDuplicateTile),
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

  void _showEditorToast(BuildContext context, String message) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  void _copyTile(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile tile,
  ) {
    AppHaptics.selection();
    final currentLayout = _draftLayoutFor(bucket);
    WorkspaceTileClipboard.instance.copy(
      tile,
      sourceBucket: bucket,
      sourcePresetId: _editingPresetId,
      sourceGridScale: currentLayout.clampedGridScale,
    );
    _reclaimEditorFocus(forcePrimary: true);
    final l10n = context.l10n;
    _showEditorToast(context, l10n.wsCopiedTile(tile.type.localizedLabel(l10n)));
  }

  void _cutTile(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile tile,
  ) {
    final currentLayout = _draftLayoutFor(bucket);
    WorkspaceTileClipboard.instance.copy(
      tile,
      sourceBucket: bucket,
      sourcePresetId: _editingPresetId,
      sourceGridScale: currentLayout.clampedGridScale,
    );
    _deleteTile(bucket, tile.id);
    _reclaimEditorFocus(forcePrimary: true);
    final l10n = context.l10n;
    _showEditorToast(context, l10n.wsCutTile(tile.type.localizedLabel(l10n)));
  }

  void _pasteTile(BuildContext context, WorkspaceAspectBucket bucket) {
    final inApp = WorkspaceTileClipboard.instance.entry;
    if (inApp != null) {
      _applyPasteTileEntry(context, bucket, inApp);
      return;
    }
    unawaited(_pasteTileFromSystemClipboard(context, bucket));
  }

  Future<void> _pasteTileFromSystemClipboard(
    BuildContext context,
    WorkspaceAspectBucket bucket,
  ) async {
    final resolved = await WorkspaceTileClipboard.instance.resolveForPaste();
    if (resolved == null || !mounted || !context.mounted) return;
    _applyPasteTileEntry(context, bucket, resolved);
  }

  void _applyPasteTileEntry(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTileClipboardEntry entry,
  ) {
    final currentLayout = _draftLayoutFor(bucket);
    final result = pasteWorkspaceTileIntoLayout(
      entry: entry,
      targetLayout: currentLayout,
      targetBucket: bucket,
      targetPresetId: _editingPresetId,
    );
    final l10n = context.l10n;
    if (result == null) {
      _showEditorToast(context, l10n.wsNoRoomToPasteTile);
      return;
    }
    AppHaptics.light();
    _commitDraftTiles(
      bucket,
      result.tiles,
      selectTileId: result.pastedTileId,
    );
    _reclaimEditorFocus(forcePrimary: true);
    _showEditorToast(
      context,
      l10n.wsPastedTile(entry.tile.type.localizedLabel(l10n)),
    );
  }

  void _pasteStyleOntoTile(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile targetTile,
  ) {
    final inApp = WorkspaceTileClipboard.instance.entry;
    if (inApp != null) {
      _applyPasteStyleEntry(context, bucket, targetTile, inApp);
      return;
    }
    unawaited(_pasteStyleFromSystemClipboard(context, bucket, targetTile));
  }

  Future<void> _pasteStyleFromSystemClipboard(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile targetTile,
  ) async {
    final resolved = await WorkspaceTileClipboard.instance.resolveForPaste();
    if (resolved == null || !mounted || !context.mounted) return;
    _applyPasteStyleEntry(context, bucket, targetTile, resolved);
  }

  void _applyPasteStyleEntry(
    BuildContext context,
    WorkspaceAspectBucket bucket,
    WorkspaceTile targetTile,
    WorkspaceTileClipboardEntry entry,
  ) {
    AppHaptics.selection();
    final mergedConfig = mergePastedStyleConfig(targetTile, entry.tile);
    _updateTileConfig(bucket, targetTile.id, mergedConfig);
    _reclaimEditorFocus(forcePrimary: true);
    final l10n = context.l10n;
    _showEditorToast(
      context,
      l10n.wsPastedStyleOnto(targetTile.type.localizedLabel(l10n)),
    );
  }

  void _cycleTileSelection(
    WorkspaceAspectBucket bucket, {
    required bool reverse,
  }) {
    final tiles = _draftLayoutFor(bucket).tiles;
    if (tiles.isEmpty) return;
    AppHaptics.selection();
    final String nextId;
    if (_selectedTileId == null) {
      nextId = reverse ? tiles.last.id : tiles.first.id;
    } else {
      final idx = tiles.indexWhere((t) => t.id == _selectedTileId);
      if (idx < 0) {
        nextId = reverse ? tiles.last.id : tiles.first.id;
      } else {
        final nextIdx = reverse
            ? (idx - 1 + tiles.length) % tiles.length
            : (idx + 1) % tiles.length;
        nextId = tiles[nextIdx].id;
      }
    }
    _selectTile(bucket, nextId);
    _reclaimEditorFocus(forcePrimary: true);
  }

  void _toggleLivePreview() {
    AppHaptics.selection();
    setState(() {
      _livePreview = !_livePreview;
      _clearInteraction();
    });
    _reclaimEditorFocus(forcePrimary: true);
  }

  Future<void> _showKeyboardShortcutsDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        final l10n = ctx.l10n;
        Widget section(String title, List<(String, String)> rows) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: c.dim,
                ),
              ),
              const SizedBox(height: 6),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.$2,
                          style: TextStyle(fontSize: 12, color: c.text),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: c.line),
                        ),
                        child: Text(
                          row.$1,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }

        return AlertDialog(
          backgroundColor: c.elevated,
          title: Row(
            children: [
              Icon(LucideIcons.keyboard, size: 17, color: c.accent),
              const SizedBox(width: 8),
              Text(
                l10n.wsShortcutsTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  section(l10n.wsShortcutsClipboardEditing, [
                    ('Ctrl/Cmd + C', l10n.wsShortcutCopyTile),
                    ('Ctrl/Cmd + X', l10n.wsShortcutCutTile),
                    ('Ctrl/Cmd + V', l10n.wsShortcutPasteTile),
                    ('Ctrl/Cmd + Shift + V', l10n.wsShortcutPasteStyle),
                    ('Ctrl/Cmd + D', l10n.wsShortcutDuplicateTile),
                    (
                      l10n.wsShortcutKeyDeleteBackspace,
                      l10n.wsShortcutDeleteTile,
                    ),
                  ]),
                  const SizedBox(height: 10),
                  section(l10n.wsShortcutsPositionSizeLayers, [
                    (l10n.wsShortcutKeyArrowKeys, l10n.wsShortcutNudgeTile),
                    (l10n.wsShortcutKeyShiftArrows, l10n.wsShortcutResizeTile),
                    (']  /  [', l10n.wsShortcutLayerStep),
                    ('Ctrl/Cmd + ] / [', l10n.wsShortcutLayerExtreme),
                    ('Tab / Shift + Tab', l10n.wsShortcutCycleTile),
                  ]),
                  const SizedBox(height: 10),
                  section(l10n.wsShortcutsEditorHistory, [
                    ('Ctrl/Cmd + Z', l10n.detailUndo),
                    ('Ctrl/Cmd + Shift + Z', l10n.wsShortcutRedo),
                    ('Ctrl/Cmd + S', l10n.wsShortcutSaveLayout),
                    ('P', l10n.wsShortcutTogglePreview),
                    ('Esc', l10n.wsShortcutExitPreview),
                  ]),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.commonClose),
            ),
          ],
        );
      },
    );
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _reclaimEditorFocus(forcePrimary: true),
      );
    }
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
    final prevTile = tiles[idx];
    final cleaned = <String, dynamic>{};
    for (final entry in nextConfig.entries) {
      if (entry.value != null) cleaned[entry.key] = entry.value;
    }
    var updated = prevTile.copyWith(
      config: Map<String, dynamic>.unmodifiable(cleaned),
    );
    if (updated == prevTile) return;
    final next = List<WorkspaceTile>.of(tiles);

    final group = updated.stackGroup;
    if (group != null) {
      if (prevTile.stackGroup != group) {
        // Joining an existing group: inherit its direction & gap if siblings exist.
        final existingSibling = tiles
            .where((t) => t.id != tileId && t.stackGroup == group)
            .firstOrNull;
        if (existingSibling != null) {
          final merged = Map<String, dynamic>.of(cleaned);
          merged['stackDirection'] = existingSibling.stackDirection;
          merged['stackGap'] = existingSibling.stackGap;
          updated = updated.copyWith(
            config: Map<String, dynamic>.unmodifiable(merged),
          );
        }
      } else if (updated.stackDirection != prevTile.stackDirection ||
          updated.stackGap != prevTile.stackGap) {
        // Sync direction & gap across sibling tiles in the same stack group.
        for (var i = 0; i < next.length; i++) {
          if (i == idx) continue;
          final sibling = next[i];
          if (sibling.stackGroup != group) continue;
          final sibCfg = Map<String, dynamic>.of(sibling.config);
          sibCfg['stackDirection'] = updated.stackDirection;
          sibCfg['stackGap'] = updated.stackGap;
          next[i] = sibling.copyWith(
            config: Map<String, dynamic>.unmodifiable(sibCfg),
          );
        }
      }
    }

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
    final ctx = focus?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _nudgeSelectedTile(
    WorkspaceAspectBucket bucket,
    WorkspaceTile tile,
    int dCol,
    int dRow,
  ) {
    final layout = _draftLayoutFor(bucket);
    if (layout.clampedGridScale > 1 && layout.allowOverlap) {
      final effCols = layout.effectiveCols(bucket);
      final effRows = layout.effectiveRows(bucket);
      final snapped = tile.withSnappedNormRect(
        x: tile.effectiveNormX(bucket) + dCol / effCols,
        y: tile.effectiveNormY(bucket) + dRow / effRows,
        w: tile.effectiveNormW(bucket),
        h: tile.effectiveNormH(bucket),
        bucket: bucket,
        gridScale: layout.clampedGridScale,
      );
      if (snapped != tile) {
        final next = layout.tiles
            .map((t) => t.id == tile.id ? snapped : t)
            .toList(growable: false);
        _commitDraftTiles(bucket, next, selectTileId: tile.id);
      }
      return;
    }
    _updateTileGeometry(
      bucket,
      tile.id,
      col: tile.col + dCol,
      row: tile.row + dRow,
    );
  }

  void _resizeSelectedTile(
    WorkspaceAspectBucket bucket,
    WorkspaceTile tile,
    int dColSpan,
    int dRowSpan,
  ) {
    final layout = _draftLayoutFor(bucket);
    if (layout.clampedGridScale > 1 && layout.allowOverlap) {
      final effCols = layout.effectiveCols(bucket);
      final effRows = layout.effectiveRows(bucket);
      final snapped = tile.withSnappedNormRect(
        x: tile.effectiveNormX(bucket),
        y: tile.effectiveNormY(bucket),
        w: tile.effectiveNormW(bucket) + dColSpan / effCols,
        h: tile.effectiveNormH(bucket) + dRowSpan / effRows,
        bucket: bucket,
        gridScale: layout.clampedGridScale,
      );
      if (snapped != tile) {
        final next = layout.tiles
            .map((t) => t.id == tile.id ? snapped : t)
            .toList(growable: false);
        _commitDraftTiles(bucket, next, selectTileId: tile.id);
      }
      return;
    }
    _updateTileGeometry(
      bucket,
      tile.id,
      colSpan: tile.colSpan + dColSpan,
      rowSpan: tile.rowSpan + dRowSpan,
    );
  }

  Future<bool> _saveInPlace(BuildContext context) async {
    if (_editingPresetId != null) {
      final ok = ref
          .read(workspaceLayoutProvider.notifier)
          .updateSavedPreset(
            _editingPresetId!,
            buckets: _draftBuckets,
            style: _draftStyle,
          );
      if (ok) {
        AppHaptics.selection();
        setState(() {
          _savedHash = _currentDraftHash();
          _isDirty = false;
        });
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(context.l10n.wsSavedName(_editingPresetName))),
          );
        }
        return true;
      }
    }
    return _showSaveAsDialog(context);
  }

  Future<bool> _showSaveAsDialog(BuildContext context) async {
    final l10n = context.l10n;
    final result = await showDialog<({String name, bool isSubLayout})>(
      context: context,
      builder: (_) => _SaveLayoutAsDialog(
        initialName: _editingPresetName.isEmpty
            ? l10n.wsMyLayout
            : l10n.wsNameCopy(_editingPresetName),
        initialIsSubLayout: isSubLayoutName(_editingPresetName),
      ),
    );
    if (result == null) return false;

    final created = ref
        .read(workspaceLayoutProvider.notifier)
        .createLayoutPreset(
          name: result.name,
          buckets: _draftBuckets,
          style: _draftStyle,
          isSubLayout: result.isSubLayout,
        );

    if (mounted) {
      setState(() {
        _editingPresetId = created.id;
        _editingPresetName = created.name;
        _savedHash = _currentDraftHash();
        _isDirty = false;
      });
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.l10n.wsSavedName(created.name))),
        );
      }
    }
    return true;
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
      _draftStyle = target.style;
      _savedHash = _currentDraftHash();
      _undoStack.clear();
      _redoStack.clear();
      _isDirty = false;
    });
    _styleNotifier.value = _draftStyle;
    _selectedTileNotifier.value = null;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _reclaimEditorFocus(forcePrimary: true),
    );
  }

  /// Returns `true` to save first, `false` to discard, `null` to cancel.
  Future<bool?> _promptUnsavedChanges(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        final l10n = ctx.l10n;
        return AlertDialog(
          backgroundColor: c.elevated,
          title: Text(
            l10n.wsUnsavedChangesTitle,
            style: const TextStyle(fontSize: 16),
          ),
          content: Text(
            l10n.wsUnsavedChangesBody(_editingPresetName),
            style: TextStyle(fontSize: 13, color: c.dim),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: c.err),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.wsDiscard),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.commonSave),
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
      draftStyle: _draftStyle,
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
        _draftStyle = imported.style;
        _savedHash = _currentDraftHash();
        _undoStack.clear();
        _redoStack.clear();
        _isDirty = false;
      });
      _styleNotifier.value = _draftStyle;
      _selectedTileNotifier.value = null;
    }
  }

  void _updatePresetStyle(WorkspaceStyleConfig nextStyle) {
    if (nextStyle == _draftStyle) return;
    _pushUndoSnapshot();
    setState(() {
      _draftStyle = nextStyle;
      _isDirty = _currentDraftHash() != _savedHash;
    });
    _styleNotifier.value = nextStyle;
  }

  void _commitDraftBucketLayout(
    WorkspaceAspectBucket bucket,
    WorkspaceBucketLayout updated,
  ) {
    final current = _draftLayoutFor(bucket);
    if (updated == current) return;
    _pushUndoSnapshot();
    final nextMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      _draftBuckets,
    )..[bucket] = updated;
    setState(() {
      _draftBuckets = nextMap;
      _isDirty = _currentDraftHash() != _savedHash;
    });
    _bucketLayoutNotifier.value = updated;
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
    _commitDraftBucketLayout(bucket, updated);
  }

  void _updateBucketAllowOverlap(
    WorkspaceAspectBucket bucket,
    bool allowOverlap,
  ) {
    final current = _draftLayoutFor(bucket);
    final updated = current.copyWith(allowOverlap: allowOverlap);
    _commitDraftBucketLayout(bucket, updated);
  }

  void _updateBucketGridScale(WorkspaceAspectBucket bucket, int gridScale) {
    final safeScale = gridScale.clamp(1, 4);
    final current = _draftLayoutFor(bucket);
    final updated = current.withGridScale(safeScale);
    _commitDraftBucketLayout(bucket, updated);
  }

  Color _resolveTileBackground(
    WorkspaceTile tile,
    AppColors c,
    WorkspaceSurfaceMode surfaceMode,
  ) => resolveWorkspaceTileBackgroundColor(
    bgStyle: tile.backgroundStyle,
    customBgHex: tile.customBgHex,
    colors: c,
    surfaceMode: surfaceMode,
    embeddedInPlayer: widget.embeddedInPlayer,
  );

  Widget _wrapWorkspaceCanvasThemeAndBackdrop({
    required BuildContext context,
    required AppColors baseColors,
    required WorkspaceStyleConfig activeStyle,
    required ResolvedWorkspaceTheme resolvedTheme,
    required AmbiencePalette? palette,
    required ImageProvider<Object>? coverImageProvider,
    required bool isDesktopLayout,
    AmbienceStyle? fallbackAmbienceStyle,
    required Widget child,
  }) {
    final Widget content = widget.paintOwnBackdrop
        ? WorkspaceStyleBackdrop(
            baseColors: baseColors,
            style: activeStyle,
            resolvedTheme: resolvedTheme,
            palette: palette,
            coverImageProvider: coverImageProvider,
            isDesktopLayout: isDesktopLayout,
            fallbackAmbienceStyle: fallbackAmbienceStyle,
            paintThemeSolidBackground: !widget.embeddedInPlayer,
            child: child,
          )
        : child;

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
    final playerAmbienceStyle = ref.watch(
      settingsProvider.select((s) => s.ambienceStyle),
    );
    final customTitleBar =
        DesktopWindow.isSupported &&
        ref.watch(
          settingsProvider.select((s) => s.effectiveDesktopCustomTitleBar),
        );
    final activePlayerLayoutId =
        widget.layoutIdOverride ?? watchedPlayerLayoutId;
    final palette = ref.watch(playerAmbiencePaletteProvider).asData?.value;
    final coverImageProvider =
        ref.watch(playerCoverImageProvider).asData?.value ??
        palette?.coverImageProvider;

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
            coverImageProvider: coverImageProvider,
            isDesktopLayout: isDesktopLayout,
            fallbackAmbienceStyle: playerAmbienceStyle,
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

    _syncDraftFromState(layoutState, activePlayerLayoutId, context.l10n);

    final activeStyle = _draftStyle;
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
                    coverImageProvider: coverImageProvider,
                    isDesktopLayout: bucket == WorkspaceAspectBucket.landscape,
                    fallbackAmbienceStyle: playerAmbienceStyle,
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
                            '${editorBucketShortLocalizedLabel(context.l10n, bucket)} · ${bucketLayout.aspectLabel(bucket)} · ${bucket.gridBadge}',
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
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _reclaimEditorFocus(forcePrimary: true),
                  );
                },
                onUndo: () {
                  _undo(bucket);
                  _reclaimEditorFocus(forcePrimary: true);
                },
                onRedo: () {
                  _redo(bucket);
                  _reclaimEditorFocus(forcePrimary: true);
                },
                onPasteTile: () => _pasteTile(context, bucket),
                onShowShortcuts: () =>
                    unawaited(_showKeyboardShortcutsDialog(context)),
                onTogglePreview: _toggleLivePreview,
                onEnterEditMode: () {
                  AppHaptics.selection();
                  setState(() => _editMode = true);
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _reclaimEditorFocus(forcePrimary: true),
                  );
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
                          onCopyTile: () {
                            if (selectedTile != null) {
                              _copyTile(context, bucket, selectedTile);
                            }
                          },
                          onCutTile: () {
                            if (selectedTile != null) {
                              _cutTile(context, bucket, selectedTile);
                            }
                          },
                          onPasteTile: () => _pasteTile(context, bucket),
                          onPasteStyle: () {
                            if (selectedTile != null) {
                              _pasteStyleOntoTile(
                                context,
                                bucket,
                                selectedTile,
                              );
                            }
                          },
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
                                onTap: _toggleLivePreview,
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
                                        context.l10n.wsExitPreview,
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
                onPasteTile: () => _pasteTile(context, bucket),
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

        bool canRunEditShortcut() => !_isTextInputFocused() && _editMode;
        bool canRunCanvasShortcut() =>
            !_isTextInputFocused() && isEditingCanvas;
        bool canRunTileShortcut() =>
            !_isTextInputFocused() && isEditingCanvas && selectedTile != null;

        ShortcutActivator guard(
          SingleActivator inner,
          bool Function() allowed,
        ) => _GuardedShortcutActivator(inner, allowed);

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            // History & Save
            guard(
              const SingleActivator(LogicalKeyboardKey.keyZ, control: true),
              canRunEditShortcut,
            ): () => _undo(bucket),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyZ, meta: true),
              canRunEditShortcut,
            ): () => _undo(bucket),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.keyZ,
                control: true,
                shift: true,
              ),
              canRunEditShortcut,
            ): () => _redo(bucket),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.keyZ,
                meta: true,
                shift: true,
              ),
              canRunEditShortcut,
            ): () => _redo(bucket),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyY, control: true),
              canRunEditShortcut,
            ): () => _redo(bucket),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyS, control: true),
              canRunEditShortcut,
            ): () => unawaited(_saveInPlace(context)),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyS, meta: true),
              canRunEditShortcut,
            ): () => unawaited(_saveInPlace(context)),

            // Cross-layout Clipboard: Copy, Cut, Paste, Paste Style
            guard(
              const SingleActivator(LogicalKeyboardKey.keyC, control: true),
              canRunTileShortcut,
            ): () => _copyTile(context, bucket, selectedTile!),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyC, meta: true),
              canRunTileShortcut,
            ): () => _copyTile(context, bucket, selectedTile!),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyX, control: true),
              canRunTileShortcut,
            ): () => _cutTile(context, bucket, selectedTile!),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyX, meta: true),
              canRunTileShortcut,
            ): () => _cutTile(context, bucket, selectedTile!),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyV, control: true),
              canRunCanvasShortcut,
            ): () => _pasteTile(context, bucket),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyV, meta: true),
              canRunCanvasShortcut,
            ): () => _pasteTile(context, bucket),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.keyV,
                control: true,
                shift: true,
              ),
              canRunTileShortcut,
            ): () => _pasteStyleOntoTile(context, bucket, selectedTile!),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.keyV,
                meta: true,
                shift: true,
              ),
              canRunTileShortcut,
            ): () => _pasteStyleOntoTile(context, bucket, selectedTile!),

            // Duplicate
            guard(
              const SingleActivator(LogicalKeyboardKey.keyD, control: true),
              canRunTileShortcut,
            ): () => _duplicateTile(context, bucket, selectedTile!),
            guard(
              const SingleActivator(LogicalKeyboardKey.keyD, meta: true),
              canRunTileShortcut,
            ): () => _duplicateTile(context, bucket, selectedTile!),

            // Layer ordering: ] / [ (step), Ctrl/Cmd+] / [ (front / back)
            guard(
              const SingleActivator(LogicalKeyboardKey.bracketRight),
              canRunTileShortcut,
            ): () => _updateTileLayer(bucket, selectedTile!.id, delta: 1),
            guard(
              const SingleActivator(LogicalKeyboardKey.bracketLeft),
              canRunTileShortcut,
            ): () => _updateTileLayer(bucket, selectedTile!.id, delta: -1),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.bracketRight,
                control: true,
              ),
              canRunTileShortcut,
            ): () => _updateTileLayer(bucket, selectedTile!.id, toFront: true),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.bracketRight,
                meta: true,
              ),
              canRunTileShortcut,
            ): () => _updateTileLayer(bucket, selectedTile!.id, toFront: true),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.bracketLeft,
                control: true,
              ),
              canRunTileShortcut,
            ): () => _updateTileLayer(bucket, selectedTile!.id, toBack: true),
            guard(
              const SingleActivator(
                LogicalKeyboardKey.bracketLeft,
                meta: true,
              ),
              canRunTileShortcut,
            ): () => _updateTileLayer(bucket, selectedTile!.id, toBack: true),

            // Selection cycling: Tab / Shift+Tab
            guard(
              const SingleActivator(LogicalKeyboardKey.tab),
              canRunCanvasShortcut,
            ): () => _cycleTileSelection(bucket, reverse: false),
            guard(
              const SingleActivator(LogicalKeyboardKey.tab, shift: true),
              canRunCanvasShortcut,
            ): () => _cycleTileSelection(bucket, reverse: true),

            // Live Preview toggle: P
            guard(
              const SingleActivator(LogicalKeyboardKey.keyP),
              canRunEditShortcut,
            ): _toggleLivePreview,

            // Nudge & Resize
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowLeft),
              canRunTileShortcut,
            ): () => _nudgeSelectedTile(bucket, selectedTile!, -1, 0),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowRight),
              canRunTileShortcut,
            ): () => _nudgeSelectedTile(bucket, selectedTile!, 1, 0),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowUp),
              canRunTileShortcut,
            ): () => _nudgeSelectedTile(bucket, selectedTile!, 0, -1),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowDown),
              canRunTileShortcut,
            ): () => _nudgeSelectedTile(bucket, selectedTile!, 0, 1),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true),
              canRunTileShortcut,
            ): () => _resizeSelectedTile(bucket, selectedTile!, -1, 0),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true),
              canRunTileShortcut,
            ): () => _resizeSelectedTile(bucket, selectedTile!, 1, 0),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true),
              canRunTileShortcut,
            ): () => _resizeSelectedTile(bucket, selectedTile!, 0, -1),
            guard(
              const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true),
              canRunTileShortcut,
            ): () => _resizeSelectedTile(bucket, selectedTile!, 0, 1),

            // Delete
            guard(
              const SingleActivator(LogicalKeyboardKey.delete),
              canRunTileShortcut,
            ): () => _deleteTile(bucket, selectedTile!.id),
            guard(
              const SingleActivator(LogicalKeyboardKey.backspace),
              canRunTileShortcut,
            ): () => _deleteTile(bucket, selectedTile!.id),

            // Escape
            guard(
              const SingleActivator(LogicalKeyboardKey.escape),
              () => !_isTextInputFocused(),
            ): () {
              if (_livePreview) {
                setState(() => _livePreview = false);
                _reclaimEditorFocus(forcePrimary: true);
              } else if (_selectedTileId != null) {
                _selectTile(bucket, null);
                _reclaimEditorFocus(forcePrimary: true);
              }
            },
          },
          child: Focus(
            focusNode: _editorFocusNode,
            autofocus: true,
            child: mainWorkspace,
          ),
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
      onCopyTile: () {
        final tile = _selectedTileNotifier.value;
        if (tile != null) _copyTile(context, bucket, tile);
      },
      onCutTile: () {
        final tile = _selectedTileNotifier.value;
        if (tile != null) _cutTile(context, bucket, tile);
      },
      onPasteTile: () => _pasteTile(context, bucket),
      onPasteStyle: () {
        final tile = _selectedTileNotifier.value;
        if (tile != null) _pasteStyleOntoTile(context, bucket, tile);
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

    // --- Per-tile pointer inactivity auto-hide ---
    var maxActiveAutoHideDelay = 0;
    if (!isEditingCanvas) {
      for (final tile in orderedTiles) {
        final active =
            tile.autoHideInactivity == 'always' ||
            (tile.autoHideInactivity == 'fullscreen' && widget.fullscreen);
        if (active && tile.autoHideDelaySec > maxActiveAutoHideDelay) {
          maxActiveAutoHideDelay = tile.autoHideDelaySec;
        }
      }
    }
    _syncAutoHideTimer(maxActiveAutoHideDelay);
    final hasAutoHideTiles = maxActiveAutoHideDelay > 0;

    // --- Collapsible side panel & auto-hide when no lyrics ---
    final hasAutoHideNoLyricsTiles =
        !isEditingCanvas &&
        orderedTiles.any((t) => t.autoHideWhenNoLyrics != 'off');
    final anyTileCanCollapse =
        !isEditingCanvas &&
        orderedTiles.any(
          (t) => t.collapsiblePanel || t.autoHideWhenNoLyrics != 'off',
        );

    var noLyricsLoaded = false;
    var defaultPanelTabIsLyrics = false;
    if (hasAutoHideNoLyricsTiles) {
      defaultPanelTabIsLyrics = ref.watch(
        settingsProvider.select((s) => s.expandedDefaultPanelTab == 'lyrics'),
      );
      final currentTrackId = ref.watch(
        playbackProvider.select((s) => s.currentTrack?.id),
      );
      if (currentTrackId != null) {
        final lyricsAsync = ref.watch(trackLyricsProvider(currentTrackId));
        final entries = lyricsAsync.asData?.value;
        final preferredEntry = entries == null
            ? null
            : selectPreferredLyrics(entries);
        noLyricsLoaded =
            !lyricsAsync.isLoading &&
            (entries == null ||
                entries.isEmpty ||
                preferredEntry == null ||
                prepareLyrics(preferredEntry).mode == LyricsMode.none);
      }
    }

    final collapsedTileIds = <String>{};
    if (anyTileCanCollapse) {
      for (final tile in orderedTiles) {
        var collapsed = tile.collapsiblePanel && !widget.showSidePanel;
        if (!collapsed && tile.autoHideWhenNoLyrics != 'off' && noLyricsLoaded) {
          final bool isOnLyrics;
          if (tile.type == WorkspaceModuleType.lyrics) {
            if (tile.showQueueTab) {
              final tab =
                  _tabbedTileTabs[tile.id] ??
                  (defaultPanelTabIsLyrics ? 1 : 0);
              isOnLyrics = tab == 1;
            } else {
              isOnLyrics = true;
            }
          } else {
            isOnLyrics = false;
          }
          if (isOnLyrics) {
            if (tile.autoHideWhenNoLyrics == 'always') {
              collapsed = true;
            } else if (tile.autoHideWhenNoLyrics == 'fullscreen' &&
                widget.fullscreen &&
                !widget.controlsVisible) {
              collapsed = true;
            }
          }
        }
        if (collapsed) {
          collapsedTileIds.add(tile.id);
        }
      }
    }

    var centerOffsetX = 0.0;
    if (collapsedTileIds.isNotEmpty && !isEditingCanvas) {
      var minLeft = double.infinity;
      var maxRight = double.negativeInfinity;
      for (final tile in orderedTiles) {
        if (collapsedTileIds.contains(tile.id)) continue;
        final rect = _computeTileRect(
          tile: tile,
          bucket: bucket,
          width: width,
          height: height,
          canvasPad: canvasPad,
          tileGap: tileGap,
        );
        if (rect.left < minLeft) minLeft = rect.left;
        if (rect.right > maxRight) maxRight = rect.right;
      }
      if (minLeft.isFinite && maxRight.isFinite && maxRight > minLeft) {
        centerOffsetX = (width / 2.0) - ((minLeft + maxRight) / 2.0);
      }
    }

    // Partition live-mode tiles into stack groups vs ungrouped/collapsed tiles.
    final hasCollapsedPanel = collapsedTileIds.isNotEmpty;
    final stackGroupMembers = <String, List<WorkspaceTile>>{};
    if (!isEditingCanvas) {
      for (final tile in orderedTiles) {
        final group = tile.stackGroup;
        if (group != null && !collapsedTileIds.contains(tile.id)) {
          stackGroupMembers
              .putIfAbsent(group, () => <WorkspaceTile>[])
              .add(tile);
        }
      }
    }
    final emittedStackGroups = <String>{};
    final canvasChildren = <Widget>[];
    for (final tile in orderedTiles) {
      if (!isEditingCanvas &&
          tile.stackGroup != null &&
          !collapsedTileIds.contains(tile.id)) {
        final groupId = tile.stackGroup!;
        if (emittedStackGroups.add(groupId)) {
          final members = stackGroupMembers[groupId]!;
          canvasChildren.add(
            _buildStackGroup(
              context: context,
              groupId: groupId,
              members: members,
              bucket: bucket,
              canvasWidth: width,
              canvasHeight: height,
              canvasPad: canvasPad,
              tileGap: tileGap,
              innerW: innerW,
              innerH: innerH,
              activeStyle: activeStyle,
              resolvedColors: resolvedColors,
              hasCollapsedPanel: hasCollapsedPanel,
              centerOffsetX: centerOffsetX,
              animatePosition: anyTileCanCollapse,
            ),
          );
        }
        continue;
      }
      canvasChildren.add(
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
          isCollapsed: collapsedTileIds.contains(tile.id),
          hasCollapsedPanel: hasCollapsedPanel,
          centerOffsetX: centerOffsetX,
          animatePosition: anyTileCanCollapse,
        ),
      );
    }

    Widget canvas = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: isEditingCanvas
          ? () {
              _selectTile(bucket, null);
              _reclaimEditorFocus(forcePrimary: true);
            }
          : null,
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
                      context.l10n.wsEmptyPlayerLayout,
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
                        label: Text(context.l10n.wsAddModules),
                      ),
                  ],
                ),
              ),
            ...canvasChildren,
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

    if (hasAutoHideTiles) {
      canvas = Listener(
        key: const Key('workspace-inactivity-listener'),
        behavior: HitTestBehavior.translucent,
        onPointerHover: (_) => _onPointerActivity(),
        onPointerMove: (_) => _onPointerActivity(),
        onPointerDown: (_) => _onPointerActivity(),
        child: canvas,
      );
    }

    return canvas;
  }

  static bool _isVerticalExpandingModule(WorkspaceModuleType type) =>
      switch (type) {
        WorkspaceModuleType.lyrics ||
        WorkspaceModuleType.queue ||
        WorkspaceModuleType.library ||
        WorkspaceModuleType.albumTracklist ||
        WorkspaceModuleType.equalizer ||
        WorkspaceModuleType.sessions => true,
        _ => false,
      };

  static double _naturalVerticalStackHeight(
    WorkspaceTile tile,
    double scale,
  ) {
    return switch (tile.type) {
      WorkspaceModuleType.trackInfo =>
        ((tile.showInlineSpecs || tile.headerSubtitle.isNotEmpty)
                ? 84.0
                : 64.0) *
            scale *
            tile.infoScale.clamp(0.85, 1.25),
      WorkspaceModuleType.seekbar =>
        (tile.timestampPosition == 'hidden' ||
                tile.timestampPosition == 'inline'
            ? 32.0
            : 44.0) *
            scale,
      WorkspaceModuleType.playbackButtons =>
        60.0 * scale * tile.buttonScale.clamp(0.85, 1.25),
      WorkspaceModuleType.volumeSlider => 36.0 * scale,
      WorkspaceModuleType.transport => 116.0 * scale,
      WorkspaceModuleType.audioSpecs ||
      WorkspaceModuleType.signalPath => 56.0 * scale,
      WorkspaceModuleType.actionBar ||
      WorkspaceModuleType.quickChips ||
      WorkspaceModuleType.rating ||
      WorkspaceModuleType.upNextPreview => 44.0 * scale,
      WorkspaceModuleType.actionButton ||
      WorkspaceModuleType.layoutSwitch ||
      WorkspaceModuleType.clock => 42.0 * scale,
      WorkspaceModuleType.visualizer => 96.0 * scale,
      WorkspaceModuleType.spacer => 16.0 * scale,
      _ => 56.0 * scale,
    };
  }

  Widget _buildTileSurface({
    required BuildContext context,
    required WorkspaceTile tile,
    required bool isEditingCanvas,
    required WorkspaceStyleConfig activeStyle,
    required AppColors resolvedColors,
  }) {
    final c = resolvedColors;
    final effectiveRadius = tile.bleed
        ? 0.0
        : (tile.tileRadiusOverride ?? activeStyle.clampedTileRadius);

    final defaultBorderColor = widget.embeddedInPlayer
        ? c.line.withValues(alpha: 0.35)
        : c.line;
    final tileColors = WorkspaceTileColors.resolve(
      base: c,
      tile: tile,
      defaultBorderColor: defaultBorderColor,
    );
    final borderColor = tileColors.borderColor;

    final isFullscreenActive = !isEditingCanvas && widget.fullscreen;
    final isControlsVisible = isEditingCanvas || widget.controlsVisible;
    final panelOwnsSurface =
        tile.type == WorkspaceModuleType.lyrics && tile.showQueueTab;
    final hideSurfaceForFullscreen =
        isFullscreenActive &&
        tile.type == WorkspaceModuleType.lyrics &&
        !tile.showQueueTab &&
        tile.hideBgInFullscreen;

    Widget moduleBody = _WorkspaceModuleBody(
      key: ValueKey('body_${tile.id}'),
      tile: tile,
      tileColors: tileColors,
      fullscreen: isFullscreenActive,
      controlsVisible: isControlsVisible,
      surfaceMode: activeStyle.surfaceMode,
      embeddedInPlayer: widget.embeddedInPlayer,
      effectiveRadius: effectiveRadius,
      borderColor: borderColor,
      onSwitchLayout: widget.onSwitchLayout,
      onTabbedTabChanged: (tab) => _handleTabbedTileTabChanged(tile.id, tab),
    );
    if (tileColors.hasThemeOverride) {
      moduleBody = Theme(
        data: Theme.of(context).copyWith(
          extensions: [tileColors.applyToAppColors(c)],
        ),
        child: moduleBody,
      );
    }
    final tileBg = _resolveTileBackground(tile, c, activeStyle.surfaceMode);
    final isBlurBg = tile.backgroundStyle == 'blur';
    final hideOuterSurface = panelOwnsSurface || hideSurfaceForFullscreen;
    final effectiveTileBg = hideOuterSurface ? Colors.transparent : tileBg;
    final effectiveIsBlurBg = !hideOuterSurface && isBlurBg;
    final showOuterBorder = !hideOuterSurface && tile.showBorder;

    Widget tileSurface = Container(
      decoration: BoxDecoration(
        color: effectiveIsBlurBg ? Colors.transparent : effectiveTileBg,
        borderRadius: effectiveRadius > 0
            ? BorderRadius.circular(effectiveRadius)
            : null,
        border: showOuterBorder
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
          if (effectiveIsBlurBg)
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: ColoredBox(color: effectiveTileBg),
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

    if (!isEditingCanvas &&
        tile.type == WorkspaceModuleType.upNextPreview &&
        tile.onlyShowNearEnd) {
      tileSurface = _UpNextNearEndGate(
        key: ValueKey('upnext_near_end_${tile.id}'),
        nearEndSeconds: tile.nearEndSeconds,
        child: tileSurface,
      );
    }

    if (!isEditingCanvas && tile.autoHideInactivity != 'off') {
      final shouldAutoHide =
          (tile.autoHideInactivity == 'always' ||
              (tile.autoHideInactivity == 'fullscreen' && widget.fullscreen)) &&
          _pointerIdleFor(tile.autoHideDelaySec);
      tileSurface = IgnorePointer(
        ignoring: shouldAutoHide,
        child: AnimatedOpacity(
          key: ValueKey('autohide_${tile.id}'),
          opacity: shouldAutoHide ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: tileSurface,
        ),
      );
    }

    return tileSurface;
  }

  Widget _buildStackGroup({
    required BuildContext context,
    required String groupId,
    required List<WorkspaceTile> members,
    required WorkspaceAspectBucket bucket,
    required double canvasWidth,
    required double canvasHeight,
    required double canvasPad,
    required double tileGap,
    required double innerW,
    required double innerH,
    required WorkspaceStyleConfig activeStyle,
    required AppColors resolvedColors,
    required bool hasCollapsedPanel,
    required double centerOffsetX,
    required bool animatePosition,
  }) {
    final direction = members.first.stackDirection;
    final stackGap = members.first.stackGap;
    final isHorizontal = direction == 'horizontal';

    final sorted = List<WorkspaceTile>.of(members);
    sorted.sort((a, b) {
      if (isHorizontal) {
        final xCmp = a.effectiveNormX(bucket).compareTo(b.effectiveNormX(bucket));
        if (xCmp != 0) return xCmp;
        return a.effectiveNormY(bucket).compareTo(b.effectiveNormY(bucket));
      } else {
        final yCmp = a.effectiveNormY(bucket).compareTo(b.effectiveNormY(bucket));
        if (yCmp != 0) return yCmp;
        return a.effectiveNormX(bucket).compareTo(b.effectiveNormX(bucket));
      }
    });

    var minLeft = double.infinity;
    var minTop = double.infinity;
    var maxRight = double.negativeInfinity;
    var maxBottom = double.negativeInfinity;
    for (final m in sorted) {
      final rect = _computeTileRect(
        tile: m,
        bucket: bucket,
        width: canvasWidth,
        height: canvasHeight,
        canvasPad: canvasPad,
        tileGap: tileGap,
      );
      if (rect.left < minLeft) minLeft = rect.left;
      if (rect.top < minTop) minTop = rect.top;
      if (rect.right > maxRight) maxRight = rect.right;
      if (rect.bottom > maxBottom) maxBottom = rect.bottom;
    }

    final groupExpands =
        sorted.any((t) => t.expandWhenPanelHidden) && hasCollapsedPanel;

    final double groupLeft;
    final double groupTop;
    final double groupWidth;
    final double groupHeight;
    if (groupExpands) {
      groupLeft = canvasPad;
      groupTop = canvasPad;
      groupWidth = innerW;
      groupHeight = innerH;
    } else {
      groupLeft = hasCollapsedPanel ? minLeft + centerOffsetX : minLeft;
      groupTop = minTop;
      groupWidth = math.max(1.0, maxRight - minLeft);
      groupHeight = math.max(1.0, maxBottom - minTop);
    }

    final content = isHorizontal
        ? _buildHorizontalStackGroupContent(
            context: context,
            groupId: groupId,
            members: sorted,
            bucket: bucket,
            stackGap: stackGap,
            activeStyle: activeStyle,
            resolvedColors: resolvedColors,
          )
        : _buildVerticalStackGroupContent(
            context: context,
            groupId: groupId,
            members: sorted,
            bucket: bucket,
            stackGap: stackGap,
            activeStyle: activeStyle,
            resolvedColors: resolvedColors,
          );

    if (animatePosition) {
      return AnimatedPositioned(
        key: ValueKey('stack_group_$groupId'),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        left: groupLeft,
        top: groupTop,
        width: groupWidth,
        height: groupHeight,
        child: content,
      );
    }

    return Positioned(
      key: ValueKey('stack_group_$groupId'),
      left: groupLeft,
      top: groupTop,
      width: groupWidth,
      height: groupHeight,
      child: content,
    );
  }

  Widget _buildVerticalStackGroupContent({
    required BuildContext context,
    required String groupId,
    required List<WorkspaceTile> members,
    required WorkspaceAspectBucket bucket,
    required double stackGap,
    required WorkspaceStyleConfig activeStyle,
    required AppColors resolvedColors,
  }) {
    return LayoutBuilder(
      builder: (context, box) {
        final s = AppScale.of(context);
        final maxColWidth = box.maxWidth > 320.0
            ? math.min(
                box.maxWidth * 0.92,
                (widget.fullscreen ? 560.0 : 500.0) * s,
              )
            : box.maxWidth;
        final gapCount = math.max(0, members.length - 1);
        final effectiveGap = gapCount == 0
            ? 0.0
            : math.min(stackGap, math.max(0.0, (box.maxHeight * 0.25) / gapCount));
        final totalGaps = effectiveGap * gapCount;

        // Compute natural heights for compact tiles and scale down cleanly if
        // the viewport is unusually short to prevent any RenderFlex overflow.
        var hasFlexible = false;
        var totalFixed = 0.0;
        final fixedHeights = <String, double>{};
        for (final tile in members) {
          if (tile.type == WorkspaceModuleType.artwork ||
              _isVerticalExpandingModule(tile.type)) {
            hasFlexible = true;
          } else {
            final h = _naturalVerticalStackHeight(tile, s);
            fixedHeights[tile.id] = h;
            totalFixed += h;
          }
        }
        final maxFixedBudget = math.max(
          0.0,
          (hasFlexible ? box.maxHeight * 0.72 : box.maxHeight) - totalGaps,
        );
        final fixedScale = (totalFixed > 0 && totalFixed > maxFixedBudget)
            ? (maxFixedBudget / totalFixed).clamp(0.25, 1.0)
            : 1.0;

        final children = <Widget>[];
        for (var i = 0; i < members.length; i++) {
          final tile = members[i];
          final surface = _buildTileSurface(
            context: context,
            tile: tile,
            isEditingCanvas: false,
            activeStyle: activeStyle,
            resolvedColors: resolvedColors,
          );

          if (tile.type == WorkspaceModuleType.artwork) {
            children.add(
              Flexible(
                flex: 10,
                child: LayoutBuilder(
                  builder: (context, coverBox) {
                    final maxCover = math.min(
                      maxColWidth,
                      math.min(
                        box.maxWidth * 0.84,
                        (widget.fullscreen ? 580.0 : 500.0) * s,
                      ),
                    );
                    final availH = coverBox.maxHeight.isFinite
                        ? coverBox.maxHeight
                        : maxCover;
                    final rawSide = math.min(availH, maxCover);
                    final side = rawSide <= 0
                        ? 0.0
                        : (rawSide < 110.0
                              ? rawSide
                              : rawSide
                                    .clamp(110.0, math.max(110.0, maxCover))
                                    .toDouble());
                    return Center(
                      child: SizedBox(
                        key: ValueKey('stack_tile_${tile.id}'),
                        width: side,
                        height: side,
                        child: surface,
                      ),
                    );
                  },
                ),
              ),
            );
          } else if (_isVerticalExpandingModule(tile.type)) {
            children.add(
              Flexible(
                flex: (tile.effectiveNormH(bucket) * 1000).round().clamp(1, 1000),
                child: SizedBox(
                  key: ValueKey('stack_tile_${tile.id}'),
                  width: double.infinity,
                  child: surface,
                ),
              ),
            );
          } else {
            final itemH = (fixedHeights[tile.id] ?? 48.0 * s) * fixedScale;
            children.add(
              SizedBox(
                key: ValueKey('stack_tile_${tile.id}'),
                width: double.infinity,
                height: math.max(1.0, itemH),
                child: surface,
              ),
            );
          }

          if (i < members.length - 1 && effectiveGap > 0) {
            children.add(SizedBox(height: effectiveGap));
          }
        }

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxColWidth,
              maxHeight: box.maxHeight,
            ),
            child: Column(
              key: ValueKey('stack_group_col_$groupId'),
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        );
      },
    );
  }

  Widget _buildHorizontalStackGroupContent({
    required BuildContext context,
    required String groupId,
    required List<WorkspaceTile> members,
    required WorkspaceAspectBucket bucket,
    required double stackGap,
    required WorkspaceStyleConfig activeStyle,
    required AppColors resolvedColors,
  }) {
    return LayoutBuilder(
      builder: (context, box) {
        final gapCount = math.max(0, members.length - 1);
        final effectiveGap = gapCount == 0
            ? 0.0
            : math.min(
                stackGap,
                math.max(0.0, (box.maxWidth - 40.0) / gapCount),
              );

        final children = <Widget>[];
        for (var i = 0; i < members.length; i++) {
          final tile = members[i];
          final surface = _buildTileSurface(
            context: context,
            tile: tile,
            isEditingCanvas: false,
            activeStyle: activeStyle,
            resolvedColors: resolvedColors,
          );

          if (tile.type == WorkspaceModuleType.artwork) {
            children.add(
              ConstrainedBox(
                key: ValueKey('stack_tile_${tile.id}'),
                constraints: BoxConstraints(
                  maxWidth: math.max(1.0, box.maxWidth * 0.45),
                  maxHeight: math.max(1.0, box.maxHeight),
                ),
                child: AspectRatio(aspectRatio: 1.0, child: surface),
              ),
            );
          } else {
            children.add(
              Expanded(
                flex: (tile.effectiveNormW(bucket) * 1000)
                    .round()
                    .clamp(1, 1000),
                child: SizedBox(
                  key: ValueKey('stack_tile_${tile.id}'),
                  height: box.maxHeight,
                  child: surface,
                ),
              ),
            );
          }

          if (i < members.length - 1 && effectiveGap > 0) {
            children.add(SizedBox(width: effectiveGap));
          }
        }

        return Center(
          child: SizedBox(
            width: box.maxWidth,
            height: box.maxHeight,
            child: Row(
              key: ValueKey('stack_group_row_$groupId'),
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: children,
            ),
          ),
        );
      },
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
    bool isCollapsed = false,
    bool hasCollapsedPanel = false,
    double centerOffsetX = 0.0,
    bool animatePosition = false,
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

    Widget tileSurface = _buildTileSurface(
      context: context,
      tile: tile,
      isEditingCanvas: isEditingCanvas,
      activeStyle: activeStyle,
      resolvedColors: resolvedColors,
    );

    if (!isEditingCanvas &&
        (tile.collapsiblePanel || tile.autoHideWhenNoLyrics != 'off')) {
      tileSurface = IgnorePointer(
        ignoring: isCollapsed,
        child: AnimatedOpacity(
          key: ValueKey('collapse_${tile.id}'),
          opacity: isCollapsed ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: tileSurface,
        ),
      );
    }

    if (isEditingCanvas) {
      final showBorderOutline = isSelected || isInteracting;
      tileSurface = GestureDetector(
        key: ValueKey('drag_${tile.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AppHaptics.selection();
          _selectTile(bucket, tile.id);
          _reclaimEditorFocus(forcePrimary: true);
        },
        onPanStart: (_) {
          AppHaptics.selection();
          _reclaimEditorFocus(forcePrimary: true);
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
                                tooltip: context.l10n.wsInspect,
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
                                tooltip: context.l10n.wsDuplicate,
                                color: c.text,
                                onTap: () =>
                                    _duplicateTile(context, bucket, tile),
                              ),
                              _TilePillAction(
                                key: ValueKey('remove_${tile.id}'),
                                icon: LucideIcons.trash2,
                                tooltip: context.l10n.commonDelete,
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
              // Subtle stack group pill badge in edit mode when tile belongs to a group.
              if (!isInteracting && tile.stackGroup != null)
                Positioned(
                  top: 6,
                  left: 6,
                  child: IgnorePointer(
                    child: Container(
                      key: ValueKey('stack_badge_${tile.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.elevated.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: c.accent.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '${tile.stackGroup!.toUpperCase()} · ${tile.stackDirection == 'horizontal' ? context.l10n.wsDimRowShort : context.l10n.wsDimColShort}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: c.accent,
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

    final expandsNow =
        !isEditingCanvas &&
        !isCollapsed &&
        tile.expandWhenPanelHidden &&
        hasCollapsedPanel;
    final canvasPad = activeStyle.clampedCanvasPadding;
    final effectiveLeft = expandsNow
        ? canvasPad
        : ((!isEditingCanvas && !isCollapsed) ? left + centerOffsetX : left);
    final effectiveTop = expandsNow ? canvasPad : top;
    final effectiveW = expandsNow ? innerW : tileW;
    final effectiveH = expandsNow ? innerH : tileH;

    if (!isEditingCanvas && animatePosition) {
      return AnimatedPositioned(
        key: ValueKey('tile_${tile.id}'),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        left: effectiveLeft,
        top: effectiveTop,
        width: effectiveW,
        height: effectiveH,
        child: tileSurface,
      );
    }

    return Positioned(
      key: ValueKey('tile_${tile.id}'),
      left: effectiveLeft,
      top: effectiveTop,
      width: effectiveW,
      height: effectiveH,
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
    this.onPasteTile,
    this.onShowShortcuts,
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
  final VoidCallback? onPasteTile;
  final VoidCallback? onShowShortcuts;
  final VoidCallback onTogglePreview;
  final VoidCallback onEnterEditMode;
  final VoidCallback onSave;
  final VoidCallback onSaveAs;
  final VoidCallback onImportExport;
  final VoidCallback onToggleDesktopPanel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
        tooltip: l10n.wsSwitchEditedLayout,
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

    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: DesktopWindowDragArea(
        enabled: customTitleBar,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 10 : 6,
            0,
            customTitleBar ? 0 : (isDesktop ? 10 : 6),
            0,
          ),
          child: Row(
        children: [
          IconButton(
            tooltip: l10n.commonBack,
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
              label: Text(
                l10n.settingsEditLayout,
                style: const TextStyle(fontSize: 12),
              ),
            )
          else ...[
            IconButton(
              tooltip: l10n.wsUndoTooltip,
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
              tooltip: l10n.wsRedoTooltip,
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
            if (onPasteTile != null)
              ValueListenableBuilder<WorkspaceTileClipboardEntry?>(
                valueListenable: WorkspaceTileClipboard.instance.current,
                builder: (ctx, clipEntry, _) {
                  if (clipEntry == null) return const SizedBox.shrink();
                  final tip = l10n.wsPasteTileWithShortcut(
                    clipEntry.tile.type.localizedLabel(l10n),
                  );
                  if (isDesktop) {
                    return Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Tooltip(
                        message: tip,
                        child: OutlinedButton.icon(
                          key: const Key('editor-toolbar-paste-button'),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            side: BorderSide(color: c.accentLine),
                            foregroundColor: c.text,
                          ),
                          onPressed: onPasteTile,
                          icon: Icon(
                            LucideIcons.clipboardPaste,
                            size: 13,
                            color: c.accent,
                          ),
                          label: Text(
                            l10n.wsPaste,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    );
                  }
                  return IconButton(
                    key: const Key('editor-toolbar-paste-button'),
                    tooltip: tip,
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onPasteTile,
                    icon: Icon(
                      LucideIcons.clipboardPaste,
                      size: 15,
                      color: c.accent,
                    ),
                  );
                },
              ),
            if (isDesktop && onShowShortcuts != null)
              IconButton(
                key: const Key('editor-toolbar-shortcuts-button'),
                tooltip: l10n.settingsKeyboardShortcuts,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                onPressed: onShowShortcuts,
                icon: Icon(LucideIcons.circleHelp, size: 15, color: c.dim),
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
                label: Text(
                  l10n.wsPreview,
                  style: const TextStyle(fontSize: 12),
                ),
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
                child: Text(
                  l10n.commonSave,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ] else ...[
              IconButton(
                tooltip: l10n.wsLivePreview,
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
                child: Text(
                  l10n.commonSave,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            PopupMenuButton<String>(
              tooltip: l10n.wsMoreOptionsLower,
              color: c.elevated,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 160),
              onSelected: (val) {
                switch (val) {
                  case 'save_as':
                    onSaveAs();
                  case 'import_export':
                    onImportExport();
                  case 'shortcuts':
                    onShowShortcuts?.call();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  value: 'save_as',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.bookmarkPlus, size: 14),
                      const SizedBox(width: 8),
                      Text(
                        l10n.wsSaveAsEllipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'import_export',
                  child: Row(
                    children: [
                      const Icon(LucideIcons.arrowLeftRight, size: 14),
                      const SizedBox(width: 8),
                      Text(
                        l10n.wsExportImport,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (onShowShortcuts != null)
                  PopupMenuItem<String>(
                    value: 'shortcuts',
                    child: Row(
                      children: [
                        const Icon(LucideIcons.keyboard, size: 14),
                        const SizedBox(width: 8),
                        Text(
                          l10n.settingsKeyboardShortcuts,
                          style: const TextStyle(fontSize: 12),
                        ),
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
                tooltip: l10n.wsShowInspectorPanel,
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
                      editorBucketShortLocalizedLabel(context.l10n, b),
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
    final l10n = context.l10n;
    final selectedAspect =
        draftBuckets[selected]?.aspectLabel(selected) ??
        selected.aspectRatioLabel;
    return PopupMenuButton<WorkspaceAspectBucket>(
      tooltip: l10n.wsSwitchScreenBucket,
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
                  '${editorBucketShortLocalizedLabel(l10n, b)} · ${draftBuckets[b]?.aspectLabel(b) ?? b.aspectRatioLabel}',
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
    this.onPasteTile,
    required this.onInspectSelected,
    required this.onDeleteSelected,
  });

  final WorkspaceTile? selectedTile;
  final VoidCallback onAddModule;
  final VoidCallback onOpenColors;
  final VoidCallback? onPasteTile;
  final VoidCallback? onInspectSelected;
  final VoidCallback? onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
            label: Text(l10n.commonAdd, style: const TextStyle(fontSize: 12)),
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
            icon: Icon(LucideIcons.layoutGrid, size: 14, color: c.accent),
            label: Text(l10n.wsCanvasTab, style: const TextStyle(fontSize: 12)),
          ),
          if (onPasteTile != null)
            ValueListenableBuilder<WorkspaceTileClipboardEntry?>(
              valueListenable: WorkspaceTileClipboard.instance.current,
              builder: (ctx, clipEntry, _) {
                if (clipEntry == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: IconButton(
                    key: const Key('mobile-editor-paste-button'),
                    tooltip: l10n.wsPasteTileQuoted(
                      clipEntry.tile.type.localizedLabel(l10n),
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onPasteTile,
                    icon: Icon(
                      LucideIcons.clipboardPaste,
                      size: 16,
                      color: c.accent,
                    ),
                  ),
                );
              },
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
                    ? selectedTile!.type.localizedLabel(l10n)
                    : l10n.wsInspectTile,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          if (onDeleteSelected != null) ...[
            const SizedBox(width: 2),
            IconButton(
              tooltip: l10n.wsShortcutDeleteTile,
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

/// Resolves a workspace tile (or tabbed lyrics panel) background color from its
/// configured [bgStyle], optional [customBgHex], active [colors], and preset
/// [surfaceMode].
Color resolveWorkspaceTileBackgroundColor({
  required String bgStyle,
  required String? customBgHex,
  required AppColors colors,
  required WorkspaceSurfaceMode surfaceMode,
  required bool embeddedInPlayer,
}) {
  switch (bgStyle) {
    case 'transparent':
      return Colors.transparent;
    case 'blur':
    case 'translucent':
      return colors.elevated.withValues(alpha: 0.46);
    case 'solid':
      return colors.elevated;
    case 'panel':
      return colors.bg.withValues(alpha: 0.74);
    case 'accent':
      return colors.accent.withValues(alpha: 0.14);
    case 'custom':
      return parseTileHexColor(customBgHex) ??
          (embeddedInPlayer ? colors.bg.withValues(alpha: 0.42) : colors.bg);
    default:
      switch (surfaceMode) {
        case WorkspaceSurfaceMode.transparent:
          return Colors.transparent;
        case WorkspaceSurfaceMode.coverTinted:
        case WorkspaceSurfaceMode.staticColor:
          return colors.card;
        case WorkspaceSurfaceMode.theme:
          return embeddedInPlayer
              ? colors.bg.withValues(alpha: 0.42)
              : colors.bg;
      }
  }
}

class _WorkspaceModuleBody extends StatelessWidget {
  const _WorkspaceModuleBody({
    super.key,
    required this.tile,
    required this.tileColors,
    this.fullscreen = false,
    this.controlsVisible = true,
    this.surfaceMode = WorkspaceSurfaceMode.theme,
    this.embeddedInPlayer = false,
    this.effectiveRadius = 0.0,
    this.borderColor = Colors.transparent,
    this.onSwitchLayout,
    this.onTabbedTabChanged,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;
  final bool fullscreen;
  final bool controlsVisible;
  final WorkspaceSurfaceMode surfaceMode;
  final bool embeddedInPlayer;
  final double effectiveRadius;
  final Color borderColor;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;
  final ValueChanged<int>? onTabbedTabChanged;

  @override
  Widget build(BuildContext context) {
    switch (tile.type) {
      case WorkspaceModuleType.artwork:
        return WorkspaceArtworkModule(
          titleStyle: tile.titleStyle,
          artFit: tile.artFit,
          artShape: tile.artShape,
          artEdgeFade: tile.artEdgeFade,
          elevatedShadow: tile.elevatedShadow,
          tileRadiusOverride: tile.tileRadiusOverride,
        );
      case WorkspaceModuleType.transport:
        return _TransportModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.queue:
        return _QueueModule(
          showHeader: tile.showHeader,
          queueDensity: tile.queueDensity,
        );
      case WorkspaceModuleType.lyrics:
        return _LyricsModule(
          lyricsOnly: tile.lyricsOnly,
          lyricsStyle: tile.lyricsStyle,
          lyricsAlign: tile.lyricsAlign,
          karaoke: tile.karaoke,
          lyricsScale: tile.lyricsScale,
          lyricsEdgeFade: tile.lyricsEdgeFade,
          showQueueTab: tile.showQueueTab,
          fullscreen: fullscreen,
          controlsVisible: controlsVisible,
          hideBgInFullscreen: tile.hideBgInFullscreen,
          tileBackgroundStyle: tile.backgroundStyle,
          tileCustomBgHex: tile.customBgHex,
          lyricsBackgroundStyle: tile.lyricsBackgroundStyle,
          lyricsCustomBgHex: tile.lyricsCustomBgHex,
          showBorder: tile.showBorder,
          effectiveRadius: effectiveRadius,
          borderColor: borderColor,
          surfaceMode: surfaceMode,
          embeddedInPlayer: embeddedInPlayer,
          onTabbedTabChanged: onTabbedTabChanged,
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
          specsStyle: tile.specsStyle,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.sessions:
        return _SessionsModule(showHeader: tile.showHeader);
      case WorkspaceModuleType.library:
        return _LibraryModule(compactRows: tile.compactRows);
      case WorkspaceModuleType.layoutSwitch:
        return WorkspaceLayoutSwitchModule(
          tile: tile,
          tileColors: tileColors,
          onSwitchLayout: onSwitchLayout,
        );
      case WorkspaceModuleType.trackInfo:
        return WorkspaceTrackInfoModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.seekbar:
        return WorkspaceSeekbarModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.playbackButtons:
        return WorkspacePlaybackButtonsModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.volumeSlider:
        return WorkspaceVolumeSliderModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.actionBar:
        return WorkspaceActionBarModule(
          tile: tile,
          tileColors: tileColors,
          onSwitchLayout: onSwitchLayout,
        );
      case WorkspaceModuleType.actionButton:
        return WorkspaceActionButtonModule(
          tile: tile,
          tileColors: tileColors,
          onSwitchLayout: onSwitchLayout,
        );
      case WorkspaceModuleType.upNextPreview:
        return WorkspaceUpNextPreviewModule(
          tileColors: tileColors,
          onSwitchLayout: onSwitchLayout,
        );
      case WorkspaceModuleType.signalPath:
        return WorkspaceSignalPathModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.rating:
        return WorkspaceRatingModule(tileColors: tileColors);
      case WorkspaceModuleType.quickChips:
        return WorkspaceQuickChipsModule(tileColors: tileColors);
      case WorkspaceModuleType.albumTracklist:
        return WorkspaceAlbumTracklistModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.clock:
        return WorkspaceClockModule(
          tile: tile,
          tileColors: tileColors,
        );
      case WorkspaceModuleType.spacer:
        return WorkspaceSpacerModule(
          tile: tile,
          tileColors: tileColors,
        );
    }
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
// 2. Transport Module (resize-aware: single-row / stacked / full with volume)
// ---------------------------------------------------------------------------

class _TransportModule extends ConsumerStatefulWidget {
  const _TransportModule({
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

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
    final l10n = context.l10n;
    final pb = ref.watch(playbackProvider);
    final ctrl = ref.read(playbackControllerProvider);
    final durationMs = math.max(1.0, pb.duration.inMilliseconds.toDouble());
    final posMs = (_scrubMs ?? pb.position.inMilliseconds.toDouble()).clamp(
      0.0,
      durationMs,
    );
    final tile = widget.tile;
    final tileColors = widget.tileColors;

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

        final showShuffleRepeat =
            tile.transportShowShuffleRepeat ??
            (!tile.compactControls && w >= 220);
        final showScrubber =
            (tile.transportShowScrubber ?? (h >= 100)) && h >= 68;
        final showVolume =
            (tile.transportShowVolume ??
                (!tile.compactControls &&
                    h >= math.max(175.0, 145.0 * tileScale) &&
                    w >= 180)) &&
            h >= 110;
        final effectiveTsPos = tile.config.containsKey('timestampPosition')
            ? tile.timestampPosition
            : 'inline';

        Widget playButton() => WorkspacePlayPauseButton(
          playing: pb.playing,
          style: tile.playButtonStyle,
          diameter: playDiameter,
          accentColor: tileColors.accent,
          onAccentColor: tileColors.onAccent,
          iconColor: tileColors.iconColor,
          onTap: () {
            AppHaptics.light();
            unawaited(ctrl.togglePlayPause());
          },
        );

        Widget controlsRow() => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showShuffleRepeat) ...[
              IconButton(
                tooltip: l10n.commonShuffle,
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
                  color: pb.queue.shuffled
                      ? tileColors.accent
                      : tileColors.iconDim,
                ),
              ),
              SizedBox(width: sideGap),
            ],
            IconButton(
              tooltip: l10n.commonPrevious,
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
                color: tileColors.iconColor,
              ),
            ),
            SizedBox(width: playGap),
            playButton(),
            SizedBox(width: playGap),
            IconButton(
              tooltip: l10n.commonNext,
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
                color: tileColors.iconColor,
              ),
            ),
            if (showShuffleRepeat) ...[
              SizedBox(width: sideGap),
              IconButton(
                tooltip: switch (pb.queue.repeatMode) {
                  RepeatMode.off => l10n.playerRepeatOff,
                  RepeatMode.all => l10n.playerRepeatAll,
                  RepeatMode.one => l10n.playerRepeatOne,
                },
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
                      ? tileColors.iconDim
                      : tileColors.accent,
                ),
              ),
            ],
          ],
        );

        Widget buildSeekSlider({bool edgeToEdge = false}) => SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: seekTrackH,
            trackShape: edgeToEdge ? const EdgeToEdgeSliderTrackShape() : null,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: seekThumbR),
            overlayShape: RoundSliderOverlayShape(overlayRadius: seekOverlayR),
            padding: edgeToEdge ? EdgeInsets.zero : null,
          ),
          child: Slider(
            padding: edgeToEdge ? EdgeInsets.zero : null,
            value: posMs,
            min: 0,
            max: durationMs,
            activeColor: tileColors.accent,
            inactiveColor: c.line,
            onChanged: (v) => setState(() => _scrubMs = v),
            onChangeEnd: (v) {
              setState(() => _scrubMs = null);
              unawaited(ctrl.seek(Duration(milliseconds: v.round())));
            },
          ),
        );

        Widget buildScrubberBlock() {
          final leftTs = Text(
            _fmt(Duration(milliseconds: posMs.round())),
            style: TextStyle(
              fontSize: timeFontSize,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: tileColors.dim,
            ),
          );
          final rightTs = Text(
            _fmt(pb.duration),
            style: TextStyle(
              fontSize: timeFontSize,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: tileColors.dim,
            ),
          );

          if (effectiveTsPos == 'below') {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: seekRowH * 0.72,
                  child: buildSeekSlider(edgeToEdge: true),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [leftTs, rightTs],
                ),
              ],
            );
          }

          if (effectiveTsPos == 'hidden') {
            return SizedBox(
              height: seekRowH * 0.78,
              child: buildSeekSlider(edgeToEdge: true),
            );
          }

          return SizedBox(
            height: seekRowH,
            child: Row(
              children: [
                leftTs,
                Expanded(child: buildSeekSlider()),
                rightTs,
              ],
            ),
          );
        }

        if (!showScrubber && !showVolume) {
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
            vertical: 4,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: math.max(
                  120.0,
                  w - (10.0 * tileScale).clamp(8.0, 20.0) * 2,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showScrubber) buildScrubberBlock(),
                    FittedBox(fit: BoxFit.scaleDown, child: controlsRow()),
                    if (showVolume) ...[
                      SizedBox(height: (2.0 * tileScale).clamp(2.0, 6.0)),
                      SizedBox(
                        height: volRowH,
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: pb.volume <= 0.01
                                  ? l10n.playerUnmute
                                  : l10n.playerMute,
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
                                color: tileColors.iconDim,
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
                                  activeColor: tileColors.accent,
                                  inactiveColor: c.line,
                                  onChanged: (v) =>
                                      unawaited(ctrl.setVolume(v)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

// ---------------------------------------------------------------------------
// 3. Queue Module (always scrollable, compact-safe, reorderable & swipeable)
// ---------------------------------------------------------------------------

@visibleForTesting
Widget buildWorkspaceQueueModuleForTest({
  bool showHeader = true,
  bool compactRows = false,
  String? queueDensity,
}) => _QueueModule(
  showHeader: showHeader,
  queueDensity: queueDensity ?? (compactRows ? 'minimal' : 'expanded'),
);

class _QueueModule extends StatelessWidget {
  const _QueueModule({
    this.showHeader = true,
    this.queueDensity = 'expanded',
  });

  final bool showHeader;
  final String queueDensity;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveShowHeader = showHeader && constraints.maxHeight >= 76;
        final isNarrow = constraints.maxWidth < 210;
        final bool dense;
        final bool compactRows;
        switch (queueDensity) {
          case 'compact':
            dense = true;
            compactRows = isNarrow;
          case 'minimal':
            dense = true;
            compactRows = true;
          case 'expanded':
          default:
            dense = false;
            compactRows = isNarrow;
        }

        return QueuePanel(
          showHeader: effectiveShowHeader,
          compactRows: compactRows,
          dense: dense,
          keyPrefix: 'mod-q',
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
    this.showQueueTab = false,
    this.fullscreen = false,
    this.controlsVisible = true,
    this.hideBgInFullscreen = true,
    this.tileBackgroundStyle = 'default',
    this.tileCustomBgHex,
    this.lyricsBackgroundStyle = 'inherit',
    this.lyricsCustomBgHex,
    this.showBorder = true,
    this.effectiveRadius = 0.0,
    this.borderColor = Colors.transparent,
    this.surfaceMode = WorkspaceSurfaceMode.theme,
    this.embeddedInPlayer = false,
    this.onTabbedTabChanged,
    this.onTap,
  });

  final bool lyricsOnly;
  final String lyricsStyle;
  final String lyricsAlign;
  final bool karaoke;
  final double lyricsScale;
  final bool lyricsEdgeFade;
  final bool showQueueTab;
  final bool fullscreen;
  final bool controlsVisible;
  final bool hideBgInFullscreen;
  final String tileBackgroundStyle;
  final String? tileCustomBgHex;
  final String lyricsBackgroundStyle;
  final String? lyricsCustomBgHex;
  final bool showBorder;
  final double effectiveRadius;
  final Color borderColor;
  final WorkspaceSurfaceMode surfaceMode;
  final bool embeddedInPlayer;
  final ValueChanged<int>? onTabbedTabChanged;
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
    if (showQueueTab) {
      return _TabbedQueueLyricsPanel(
        displayStyle: displayStyle,
        textAlign: textAlign,
        karaoke: karaoke,
        fontScale: lyricsScale,
        edgeFade: lyricsEdgeFade,
        fullscreen: fullscreen,
        controlsVisible: controlsVisible,
        hideBgInFullscreen: hideBgInFullscreen,
        tileBackgroundStyle: tileBackgroundStyle,
        tileCustomBgHex: tileCustomBgHex,
        lyricsBackgroundStyle: lyricsBackgroundStyle,
        lyricsCustomBgHex: lyricsCustomBgHex,
        showBorder: showBorder,
        effectiveRadius: effectiveRadius,
        borderColor: borderColor,
        surfaceMode: surfaceMode,
        embeddedInPlayer: embeddedInPlayer,
        onTabChanged: onTabbedTabChanged,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            lyricsOnly ||
            constraints.maxHeight < 140 ||
            constraints.maxWidth < 260;
        return ClipRect(
          child: LyricsView(
            fullscreen: fullscreen,
            hideToolbar: compact || (fullscreen && !controlsVisible),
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

class _TabbedQueueLyricsPanel extends ConsumerStatefulWidget {
  const _TabbedQueueLyricsPanel({
    required this.displayStyle,
    required this.textAlign,
    required this.karaoke,
    required this.fontScale,
    required this.edgeFade,
    this.fullscreen = false,
    this.controlsVisible = true,
    this.hideBgInFullscreen = true,
    this.tileBackgroundStyle = 'default',
    this.tileCustomBgHex,
    this.lyricsBackgroundStyle = 'inherit',
    this.lyricsCustomBgHex,
    this.showBorder = true,
    this.effectiveRadius = 0.0,
    this.borderColor = Colors.transparent,
    this.surfaceMode = WorkspaceSurfaceMode.theme,
    this.embeddedInPlayer = false,
    this.onTabChanged,
  });

  final LyricsDisplayStyle displayStyle;
  final TextAlign textAlign;
  final bool karaoke;
  final double fontScale;
  final bool edgeFade;
  final bool fullscreen;
  final bool controlsVisible;
  final bool hideBgInFullscreen;
  final String tileBackgroundStyle;
  final String? tileCustomBgHex;
  final String lyricsBackgroundStyle;
  final String? lyricsCustomBgHex;
  final bool showBorder;
  final double effectiveRadius;
  final Color borderColor;
  final WorkspaceSurfaceMode surfaceMode;
  final bool embeddedInPlayer;
  final ValueChanged<int>? onTabChanged;

  @override
  ConsumerState<_TabbedQueueLyricsPanel> createState() =>
      _TabbedQueueLyricsPanelState();
}

class _TabbedQueueLyricsPanelState
    extends ConsumerState<_TabbedQueueLyricsPanel> {
  late int _tab; // 0 = Queue, 1 = Lyrics

  @override
  void initState() {
    super.initState();
    final defaultTab = ref.read(settingsProvider).expandedDefaultPanelTab;
    _tab = defaultTab == 'lyrics' ? 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    ref.listen<String>(
      settingsProvider.select((s) => s.expandedDefaultPanelTab),
      (prev, next) {
        if (prev != next) {
          final nextTab = next == 'lyrics' ? 1 : 0;
          setState(() => _tab = nextTab);
          widget.onTabChanged?.call(nextTab);
        }
      },
    );

    final isLyricsTab = _tab == 1;
    final isFullscreenLyrics =
        widget.fullscreen && isLyricsTab && widget.hideBgInFullscreen;
    final useCustomLyricsBg =
        isLyricsTab && widget.lyricsBackgroundStyle != 'inherit';
    final effectiveBgStyle = useCustomLyricsBg
        ? widget.lyricsBackgroundStyle
        : widget.tileBackgroundStyle;
    final effectiveCustomHex = useCustomLyricsBg
        ? widget.lyricsCustomBgHex
        : widget.tileCustomBgHex;
    final bgColor = isFullscreenLyrics
        ? Colors.transparent
        : resolveWorkspaceTileBackgroundColor(
            bgStyle: effectiveBgStyle,
            customBgHex: effectiveCustomHex,
            colors: c,
            surfaceMode: widget.surfaceMode,
            embeddedInPlayer: widget.embeddedInPlayer,
          );
    final isBlurBg = !isFullscreenLyrics && effectiveBgStyle == 'blur';
    final showPanelBorder = !isFullscreenLyrics && widget.showBorder;

    Widget buildTabButton({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Material(
        color: selected
            ? c.accent.withValues(alpha: 0.18)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            AppHaptics.selection();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? c.accent : c.dim,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      key: const Key('tabbed-queue-lyrics-surface'),
      decoration: BoxDecoration(
        color: isBlurBg ? Colors.transparent : bgColor,
        borderRadius: widget.effectiveRadius > 0
            ? BorderRadius.circular(widget.effectiveRadius)
            : null,
        border: showPanelBorder
            ? (widget.effectiveRadius > 0
                  ? Border.all(color: widget.borderColor, width: 1)
                  : Border(
                      right: BorderSide(color: widget.borderColor, width: 1),
                      bottom: BorderSide(color: widget.borderColor, width: 1),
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
                child: ColoredBox(color: bgColor),
              ),
            ),
          Column(
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child: (isFullscreenLyrics && !widget.controlsVisible)
                    ? const SizedBox.shrink()
                    : AnimatedOpacity(
                        opacity: (widget.fullscreen && !widget.controlsVisible)
                            ? 0.0
                            : 1.0,
                        duration: const Duration(milliseconds: 420),
                        child: IgnorePointer(
                          ignoring:
                              widget.fullscreen && !widget.controlsVisible,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppTokens.spaceLg,
                                  AppTokens.spaceMd,
                                  AppTokens.spaceLg,
                                  0,
                                ),
                                child: Row(
                                  children: [
                                    buildTabButton(
                                      label: context.l10n.wsQueueWithCount(
                                        queueCount,
                                      ),
                                      selected: _tab == 0,
                                      onTap: () {
                                        setState(() => _tab = 0);
                                        widget.onTabChanged?.call(0);
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    buildTabButton(
                                      label: context.l10n.playerLyrics,
                                      selected: _tab == 1,
                                      onTap: () {
                                        setState(() => _tab = 1);
                                        widget.onTabChanged?.call(1);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppTokens.spaceSm),
                              if (!isFullscreenLyrics)
                                Divider(color: c.line, height: 1),
                            ],
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: ClipRect(
                  child: _tab == 0
                      ? const QueuePanel(keyPrefix: 'mod-tab-q')
                      : LyricsView(
                          fullscreen: widget.fullscreen,
                          hideToolbar:
                              isFullscreenLyrics && !widget.controlsVisible,
                          displayStyle: widget.displayStyle,
                          textAlign: widget.textAlign,
                          karaoke: widget.karaoke,
                          fontScale: widget.fontScale,
                          edgeFade: widget.edgeFade,
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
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
              title: context.l10n.wsSpectrumUpper,
              icon: LucideIcons.audioWaveform,
              trailing: Text(
                supported
                    ? (playing
                        ? context.l10n.radioLiveBadge
                        : context.l10n.wsIdleUpper)
                    : context.l10n.wsStandbyUpper,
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
                title: context.l10n.wsEq10BandUpper,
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
                                child: Text(
                                  localizedEqualizerPresetName(
                                    context.l10n,
                                    name,
                                  ),
                                ),
                              ),
                            if (!EqualizerPresets.names.contains(eq.presetName))
                              DropdownMenuItem<String>(
                                value: EqualizerPresets.custom,
                                child: Text(
                                  localizedEqualizerPresetName(
                                    context.l10n,
                                    EqualizerPresets.custom,
                                  ),
                                ),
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
    this.specsStyle = 'auto',
    required this.tileColors,
  });

  final bool showHeader;
  final bool compactRows;
  final String specsStyle;
  final WorkspaceTileColors tileColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pbFull = ref.watch(playbackProvider);
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          replayGainMode: s.replayGainMode,
          audioQuality: s.audioQuality,
          replayGainPreAmpDb: s.replayGainPreAmpDb,
        ),
      ),
    );
    final track = pbFull.currentTrack;

    final effSpecs = resolveEffectiveAudioSpecs(
      track,
      pbFull,
      fallbackCodec: '—',
    );
    final sourceCodec = (track?.suffix.isNotEmpty == true
            ? track!.suffix
            : '—')
        .toUpperCase();
    final codec = effSpecs.codec;
    final srcBitrate = track != null && track.bitRate > 0
        ? '${track.bitRate} kbps'
        : '—';
    final streamBitrate = effSpecs.bitrate > 0
        ? '${effSpecs.bitrate} kbps'
        : pbFull.qualityChipLabel;
    final pillBitrate = effSpecs.bitrate > 0 ? '${effSpecs.bitrate} kbps' : srcBitrate;
    final rgTrack = track?.replayGain.trackGain;
    final rgSummary = rgTrack != null
        ? '${settings.replayGainMode.label} (${rgTrack >= 0 ? '+' : ''}${rgTrack.toStringAsFixed(1)} dB)'
        : settings.replayGainMode.label;

    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;

        if (specsStyle == 'inline_line') {
          final line = formatInlineAudioSpecs(track, pbFull);
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.audioWaveform,
                    size: 13,
                    color: tileColors.iconDim,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                        color: tileColors.dim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (specsStyle == 'badge_pill') {
          final badge = formatBadgeAudioSpecs(track, pbFull);
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tileColors.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: tileColors.accent.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.sparkles,
                        size: 11.5,
                        color: tileColors.accent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        badge,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: tileColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final renderPills =
            specsStyle == 'pills' ||
            (specsStyle == 'auto' && (compactRows || h < 105));

        if (renderPills) {
          final l10n = context.l10n;
          return Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SpecPill(label: codec, highlight: true),
                  const SizedBox(width: 6),
                  _SpecPill(label: pillBitrate),
                  const SizedBox(width: 6),
                  _SpecPill(label: pbFull.qualityChipLabel),
                  const SizedBox(width: 6),
                  _SpecPill(
                    label: l10n.wsRgPill(settings.replayGainMode.label),
                  ),
                ],
              ),
            ),
          );
        }

        final l10n = context.l10n;
        final rows = <(String, String)>[
          (
            l10n.wsSpecCodecFormat,
            effSpecs.isTranscoding && sourceCodec != '—' && sourceCodec != codec
                ? '$codec ($sourceCodec)'
                : codec,
          ),
          (l10n.wsSpecSourceBitrate, srcBitrate),
          (l10n.wsSpecStreamOutput, streamBitrate),
          (l10n.wsSpecQualityPreset, settings.audioQuality.label),
          (l10n.settingsReplayGain, rgSummary),
          if (settings.replayGainPreAmpDb.abs() >= 0.05)
            (
              l10n.wsSpecRgPreAmp,
              '${settings.replayGainPreAmpDb >= 0 ? '+' : ''}${settings.replayGainPreAmpDb.toStringAsFixed(1)} dB',
            ),
          if (pbFull.playbackSpeed != 1.0)
            (l10n.wsSpeed, '${pbFull.playbackSpeed.toStringAsFixed(2)}×'),
          if (track != null && track.size > 0)
            (
              l10n.trackInfoFileSize,
              '${(track.size / (1024 * 1024)).toStringAsFixed(1)} MB',
            ),
          if (track != null && track.genre.isNotEmpty)
            (l10n.tagEditorGenre, track.genre),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHeader)
              _PanelHeader(
                title: l10n.wsAudioSpecsUpper,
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
    final l10n = context.l10n;
    final session = ref.watch(sharedSessionProvider);
    final cast = ref.watch(castProvider);
    final ctrl = ref.read(sharedSessionControllerProvider);

    final inSession = session.isInSession;
    final deviceCount = session.session?.devices.length ?? 0;
    final statusHeadline = cast.isConnected
        ? l10n.wsCastingToDevice(
            cast.connectedDevice?.name ?? l10n.wsChromecast,
          )
        : session.isRemoteControlling
        ? l10n.wsControllingDevice(
            session.primaryRemoteOutputDevice?.name ?? l10n.wsDeviceFallback,
          )
        : inSession
        ? l10n.wsSessionActiveDevices(deviceCount)
        : l10n.wsLocalOutputSolo;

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
                  child: Text(
                    l10n.wsOutputs,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHeader)
              _PanelHeader(
                title: l10n.wsSessionsOutputsUpper,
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
                        l10n.wsJoinCodeLabel(session.session!.joinCode),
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
                          label: Text(
                            l10n.wsManageSessions,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        if (inSession)
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: c.err,
                            ),
                            onPressed: () => unawaited(ctrl.leaveSession()),
                            child: Text(
                              l10n.sessionLeave,
                              style: const TextStyle(fontSize: 11),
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
    final l10n = context.l10n;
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
                  hintText: l10n.wsSearchLibraryHint,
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
                    _tabButton(c, _LibraryTab.albums, l10n.navAlbums),
                    _tabButton(c, _LibraryTab.artists, l10n.navArtists),
                    _tabButton(c, _LibraryTab.tracks, l10n.wsTracksTab),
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
                          l10n.wsLibraryUnavailable,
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
    final l10n = context.l10n;

    switch (_tab) {
      case _LibraryTab.albums:
        if (albums.isEmpty) {
          return Center(
            child: Text(
              l10n.wsNoAlbums,
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
          );
        }
        return ListView.builder(
          itemCount: albums.length,
          itemBuilder: (context, i) {
            final album = albums[i];
            void collapseToMini() =>
                ref.read(playerSurfaceProvider.notifier).collapseToMini();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onSecondaryTapDown: (d) => unawaited(
                showAlbumContextMenu(
                  context,
                  ref,
                  album,
                  d.globalPosition,
                  onNavigateAway: collapseToMini,
                ),
              ),
              onLongPressStart: (d) => unawaited(
                showAlbumContextMenu(
                  context,
                  ref,
                  album,
                  d.globalPosition,
                  onNavigateAway: collapseToMini,
                ),
              ),
              child: InkWell(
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
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  album.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: c.text),
                                ),
                              ),
                              if (album.isExplicit) ...[
                                const SizedBox(width: 5),
                                const ExplicitBadge(compact: true),
                              ],
                            ],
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
                        tooltip: l10n.wsOpenAlbum,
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
            ),
            );
          },
        );

      case _LibraryTab.artists:
        if (artists.isEmpty) {
          return Center(
            child: Text(
              l10n.wsNoArtists,
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
          );
        }
        return ListView.builder(
          itemCount: artists.length,
          itemBuilder: (context, i) {
            final artist = artists[i];
            void collapseToMini() =>
                ref.read(playerSurfaceProvider.notifier).collapseToMini();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onSecondaryTapDown: (d) => unawaited(
                showArtistContextMenu(
                  context,
                  ref,
                  artist,
                  d.globalPosition,
                  onNavigateAway: collapseToMini,
                ),
              ),
              onLongPressStart: (d) => unawaited(
                showArtistContextMenu(
                  context,
                  ref,
                  artist,
                  d.globalPosition,
                  onNavigateAway: collapseToMini,
                ),
              ),
              child: InkWell(
                onTap: () {
                  collapseToMini();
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
            ),
            );
          },
        );

      case _LibraryTab.tracks:
        if (tracks.isEmpty) {
          return Center(
            child: Text(
              _query.isEmpty
                  ? l10n.wsNoStarredTracks
                  : l10n.wsNoMatchingTracks,
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
          );
        }
        return ListView.builder(
          itemCount: tracks.length,
          itemBuilder: (context, i) {
            final track = tracks[i];
            void collapseToMini() =>
                ref.read(playerSurfaceProvider.notifier).collapseToMini();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onSecondaryTapDown: (d) => unawaited(
                showTrackContextMenuAt(
                  context: context,
                  ref: ref,
                  track: track,
                  globalPos: d.globalPosition,
                  trackList: tracks,
                  listIndex: i,
                  includeAlbumAction: true,
                  onNavigateAway: collapseToMini,
                ),
              ),
              onLongPressStart: (d) => unawaited(
                showTrackContextMenuAt(
                  context: context,
                  ref: ref,
                  track: track,
                  globalPos: d.globalPosition,
                  trackList: tracks,
                  listIndex: i,
                  includeAlbumAction: true,
                  onNavigateAway: collapseToMini,
                ),
              ),
              child: InkWell(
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
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: c.text),
                                ),
                              ),
                              if (track.isExplicit) ...[
                                const SizedBox(width: 5),
                                const ExplicitBadge(compact: true),
                              ],
                            ],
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
                        tooltip: l10n.actionAddToQueue,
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
        final l10n = ctx.l10n;
        return AlertDialog(
          backgroundColor: c.elevated,
          title: Row(
            children: [
              Icon(LucideIcons.bookmarkPlus, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Text(
                l10n.wsSaveLayoutPresetTitle,
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.wsSaveLayoutPresetDesc,
                  style: TextStyle(fontSize: 12, color: c.dim),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.wsPresetNameLabel,
                    hintText: l10n.wsPresetNameHint,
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
                      setDialogState(() => errorText = l10n.wsEnterPresetName);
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
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final name = controller.text.trim();
                if (name.isEmpty) {
                  setDialogState(() => errorText = l10n.wsEnterPresetName);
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
              child: Text(l10n.commonSave),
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
  WorkspaceStyleConfig? draftStyle,
}) async {
  final l10n = context.l10n;
  final layoutState = ref.read(workspaceLayoutProvider);
  final notifier = ref.read(workspaceLayoutProvider.notifier);
  final activeId = ref.read(settingsProvider).expandedPlayerLayout;
  final effectiveSavedId =
      savedPresetId ?? (isSavedPlayerLayoutId(activeId) ? activeId : null);
  final effectiveName =
      exportName ??
      (effectiveSavedId != null
          ? layoutState.savedPresetById(effectiveSavedId)?.name
          : localizedPlayerLayoutLabel(l10n, activeId)) ??
      l10n.wsCustomLayout;

  final String exportedBase64;
  if (draftBuckets != null && draftBuckets.isNotEmpty) {
    exportedBase64 = encodePlayerLayoutPresetBase64(
      name: effectiveName,
      layoutsByBucket: draftBuckets,
      style: draftStyle ?? const WorkspaceStyleConfig(),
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
        final dl10n = ctx.l10n;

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
            importError = bundle == null ? dl10n.wsInvalidLayoutCode : null;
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
                    '${editorBucketShortLocalizedLabel(dl10n, b)}: ${preset.layoutFor(b).tiles.length}',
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
              Expanded(
                child: Text(
                  dl10n.wsExportImportLayoutTitle,
                  style: const TextStyle(fontSize: 16),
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
                      for (final tab in [
                        (0, dl10n.wsExportTab, LucideIcons.upload),
                        (1, dl10n.playlistImport, LucideIcons.download),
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
                                  dl10n.wsSubLayoutCountBadge(
                                    exportBundle!.dependencies.length,
                                  ),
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
                          dl10n.wsPasteLayoutCodePrompt,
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
                              () => importError = dl10n.wsClipboardEmpty,
                            );
                            return;
                          }
                          importController.text = text;
                          updateImportText(text);
                        },
                        icon: const Icon(LucideIcons.clipboardPaste, size: 14),
                        label: Text(
                          dl10n.wsPaste,
                          style: const TextStyle(fontSize: 12),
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
                                    dl10n.wsBundledSubLayoutCountBadge(
                                      decodedPreview!.dependencies.length,
                                    ),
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
              child: Text(dl10n.commonClose),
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
                    SnackBar(
                      content: Text(dl10n.wsLayoutBase64Copied),
                    ),
                  );
                },
                icon: Icon(
                  copied ? LucideIcons.check : LucideIcons.copy,
                  size: 15,
                ),
                label: Text(copied ? dl10n.commonCopied : dl10n.wsCopyBase64),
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
                              content: Text(dl10n.wsImportedName(saved.name)),
                            ),
                          );
                        } else {
                          setDialogState(() {
                            importError = dl10n.wsFailedToImportLayout;
                          });
                        }
                      },
                icon: const Icon(LucideIcons.download, size: 15),
                label: Text(dl10n.wsConfirmImport),
              ),
          ],
        );
      },
    ),
  );
  importController.dispose();
  return imported;
}

/// Smoothly reveals an `upNextPreview` tile only when the current track is
/// within [nearEndSeconds] of finishing (and there is an upcoming track).
class _UpNextNearEndGate extends ConsumerWidget {
  const _UpNextNearEndGate({
    super.key,
    required this.nearEndSeconds,
    required this.child,
  });

  final int nearEndSeconds;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(
      playbackProvider.select((s) {
        if (s.queue.upNext.isEmpty) return false;
        if (s.duration <= Duration.zero) return false;
        final remainingMs =
            s.duration.inMilliseconds - s.position.inMilliseconds;
        return remainingMs >= 0 && remainingMs <= nearEndSeconds * 1000;
      }),
    );
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        child: child,
      ),
    );
  }
}

class _SaveLayoutAsDialog extends StatefulWidget {
  const _SaveLayoutAsDialog({
    required this.initialName,
    required this.initialIsSubLayout,
  });

  final String initialName;
  final bool initialIsSubLayout;

  @override
  State<_SaveLayoutAsDialog> createState() => _SaveLayoutAsDialogState();
}

class _SaveLayoutAsDialogState extends State<_SaveLayoutAsDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  late bool _isSubLayout = widget.initialIsSubLayout;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = context.l10n.wsEnterLayoutName);
      return;
    }
    Navigator.of(context).pop((name: name, isSubLayout: _isSubLayout));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Row(
        children: [
          Icon(LucideIcons.bookmarkPlus, size: 18, color: c.accent),
          const SizedBox(width: 8),
          Text(l10n.wsSaveLayoutAsTitle, style: const TextStyle(fontSize: 16)),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.wsSaveLayoutAsDesc,
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.settingsLayoutName,
                hintText: _isSubLayout
                    ? l10n.wsSubLayoutHintExample
                    : l10n.wsLayoutHintExample,
                filled: true,
                fillColor: c.bg,
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: c.line),
                ),
                errorText: _errorText,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                l10n.wsSubLayoutToggle,
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: Text(
                l10n.wsSubLayoutToggleSubtitle,
                style: TextStyle(fontSize: 11, color: c.dim),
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
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.wsSaveAsButton),
        ),
      ],
    );
  }
}
