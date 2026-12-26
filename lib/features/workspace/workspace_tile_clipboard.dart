import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'workspace_layout.dart';

/// Tagged JSON envelope key used when syncing copied tiles with the system
/// clipboard for cross-window / cross-session paste.
const String kWorkspaceTileClipboardTag = 'kikiteWorkspaceTileV1';

/// Universal visual & framing config keys shared across all [WorkspaceModuleType]
/// tiles and copied by Paste Style (`Ctrl/Cmd+Shift+V`) even between different
/// module types.
const Set<String> kSharedTileStyleConfigKeys = <String>{
  'bgStyle',
  'bgColor',
  'showBorder',
  'showHeader',
  'bleed',
  'opacity',
  'radius',
  'shadow',
  'fgColor',
  'accentColor',
  'iconColor',
  'borderColor',
  'hideBgInFullscreen',
};

/// Structural, identity, and behavioral config keys that are preserved (never
/// overwritten) when applying Paste Style between tiles of the same type.
const Set<String> kStructuralTileConfigKeys = <String>{
  'targetLayout',
  'buttonLabel',
  'buttonIcon',
  'customIcon',
  'backSteps',
  'actionId',
  'actionItems',
  'quickChips',
  'actionIconOverrides',
  'headerSubtitle',
  'lyricsTapAction',
  'lyricsTapTarget',
  'stackGroup',
  'stackDirection',
  'stackGap',
  'expandWhenPanelHidden',
  'collapsiblePanel',
  'autoHideInactivity',
  'autoHideDelaySec',
  'autoHideWhenNoLyrics',
  'onlyShowNearEnd',
  'nearEndSeconds',
};

/// Recursively deep-copies a JSON-compatible tile config value so copied or
/// pasted tiles never alias nested maps/lists (such as `actionItems`).
Object? deepCopyTileConfigValue(Object? value) {
  if (value is Map) {
    final copy = <String, dynamic>{};
    for (final entry in value.entries) {
      copy[entry.key.toString()] = deepCopyTileConfigValue(entry.value);
    }
    return copy;
  }
  if (value is List) {
    return value.map(deepCopyTileConfigValue).toList(growable: false);
  }
  return value;
}

/// Returns a deep-copied mutable map of [config].
Map<String, dynamic> deepCopyTileConfig(Map<String, dynamic> config) {
  final out = <String, dynamic>{};
  for (final entry in config.entries) {
    if (entry.value != null) {
      out[entry.key] = deepCopyTileConfigValue(entry.value);
    }
  }
  return out;
}

/// Snapshot of a copied or cut [WorkspaceTile] stored in [WorkspaceTileClipboard].
@immutable
class WorkspaceTileClipboardEntry {
  WorkspaceTileClipboardEntry({
    required WorkspaceTile tile,
    required this.sourceBucket,
    this.sourcePresetId,
    int sourceGridScale = 1,
  }) : tile = tile.copyWith(
         config: Map<String, dynamic>.unmodifiable(
           deepCopyTileConfig(tile.config),
         ),
       ),
       sourceGridScale = sourceGridScale.clamp(1, 4);

  final WorkspaceTile tile;
  final WorkspaceAspectBucket sourceBucket;
  final String? sourcePresetId;
  final int sourceGridScale;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sourceBucket': sourceBucket.id,
    if (sourcePresetId != null && sourcePresetId!.isNotEmpty)
      'sourcePresetId': sourcePresetId,
    'sourceGridScale': sourceGridScale,
    'tile': tile.toJson(),
  };

  /// Serializes this entry as tagged JSON (`{"kikiteWorkspaceTileV1": {...}}`)
  /// suitable for the system clipboard.
  String toTaggedJsonString() => jsonEncode(<String, dynamic>{
    kWorkspaceTileClipboardTag: toJson(),
  });

  /// Parses a tagged JSON string from the system clipboard, returning `null`
  /// if [raw] is not a valid Kikite workspace tile payload.
  static WorkspaceTileClipboardEntry? tryFromTaggedJsonString(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;
      final payload = decoded[kWorkspaceTileClipboardTag];
      if (payload is! Map<String, dynamic>) return null;

      final rawBucket = payload['sourceBucket'];
      final sourceBucket = WorkspaceAspectBucket.values.firstWhere(
        (b) => b.id == rawBucket || b.name == rawBucket,
        orElse: () => WorkspaceAspectBucket.landscape,
      );

      final rawPresetId = payload['sourcePresetId'];
      final sourcePresetId =
          rawPresetId is String && rawPresetId.trim().isNotEmpty
          ? rawPresetId.trim()
          : null;

      final rawScale = payload['sourceGridScale'];
      final sourceGridScale = rawScale is num
          ? rawScale.round().clamp(1, 4)
          : 1;

      final rawTile = payload['tile'];
      if (rawTile is! Map<String, dynamic>) return null;
      final tile = WorkspaceTile.fromJson(
        rawTile,
        cols: sourceBucket.cols,
        rows: sourceBucket.rows,
      );
      if (tile == null) return null;

      return WorkspaceTileClipboardEntry(
        tile: tile,
        sourceBucket: sourceBucket,
        sourcePresetId: sourcePresetId,
        sourceGridScale: sourceGridScale,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkspaceTileClipboardEntry &&
          other.tile == tile &&
          other.sourceBucket == sourceBucket &&
          other.sourcePresetId == sourcePresetId &&
          other.sourceGridScale == sourceGridScale;

  @override
  int get hashCode =>
      Object.hash(tile, sourceBucket, sourcePresetId, sourceGridScale);
}

/// App-wide shared tile clipboard that persists across layout switches,
/// aspect-bucket switches, and closing/reopening the Layout Editor, with
/// best-effort tagged JSON sync to/from the system clipboard.
class WorkspaceTileClipboard {
  WorkspaceTileClipboard._();

  static final WorkspaceTileClipboard instance = WorkspaceTileClipboard._();

  /// Reactive clipboard entry listened to by editor toolbars and inspectors.
  final ValueNotifier<WorkspaceTileClipboardEntry?> current =
      ValueNotifier<WorkspaceTileClipboardEntry?>(null);

  WorkspaceTileClipboardEntry? get entry => current.value;
  bool get hasEntry => current.value != null;

  /// Copies [tile] (deep-copying its config) into the shared clipboard and
  /// performs a best-effort write to the system clipboard.
  WorkspaceTileClipboardEntry copy(
    WorkspaceTile tile, {
    required WorkspaceAspectBucket sourceBucket,
    String? sourcePresetId,
    int sourceGridScale = 1,
    bool writeSystemClipboard = true,
  }) {
    final next = WorkspaceTileClipboardEntry(
      tile: tile,
      sourceBucket: sourceBucket,
      sourcePresetId: sourcePresetId,
      sourceGridScale: sourceGridScale,
    );
    current.value = next;
    if (writeSystemClipboard) {
      unawaited(_writeSystemClipboardBestEffort(next.toTaggedJsonString()));
    }
    return next;
  }

  /// Resolves the clipboard entry to paste, preferring the in-app [current]
  /// entry and falling back to parsing tagged JSON from the system clipboard.
  Future<WorkspaceTileClipboardEntry?> resolveForPaste({
    bool allowSystemClipboardFallback = true,
  }) async {
    final inApp = current.value;
    if (inApp != null) return inApp;
    if (!allowSystemClipboardFallback) return null;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      return WorkspaceTileClipboardEntry.tryFromTaggedJsonString(data?.text);
    } catch (_) {
      return null;
    }
  }

  /// Clears the in-app clipboard entry (primarily used in tests).
  void clear() {
    current.value = null;
  }

  static Future<void> _writeSystemClipboardBestEffort(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // Ignore platform clipboard errors on headless/restricted environments.
    }
  }
}

int _pasteIdCounter = 0;

String _generateUniquePasteTileId(
  WorkspaceModuleType type,
  Set<String> existingIds,
) {
  final stamp = DateTime.now().microsecondsSinceEpoch;
  var candidate = '${type.name}_paste_${stamp}_${++_pasteIdCounter}';
  while (existingIds.contains(candidate)) {
    candidate = '${type.name}_paste_${stamp}_${++_pasteIdCounter}';
  }
  return candidate;
}

bool _occupiesExactPosition(
  WorkspaceTile candidate,
  List<WorkspaceTile> existing,
  WorkspaceAspectBucket bucket,
) {
  for (final t in existing) {
    if (candidate.hasNormRect) {
      final dx = (t.effectiveNormX(bucket) - candidate.normX!).abs();
      final dy = (t.effectiveNormY(bucket) - candidate.normY!).abs();
      final dw = (t.effectiveNormW(bucket) - candidate.normW!).abs();
      final dh = (t.effectiveNormH(bucket) - candidate.normH!).abs();
      if (dx < 0.002 && dy < 0.002 && dw < 0.002 && dh < 0.002) {
        return true;
      }
    } else if (!t.hasNormRect &&
        t.col == candidate.col &&
        t.row == candidate.row &&
        t.colSpan == candidate.colSpan &&
        t.rowSpan == candidate.rowSpan) {
      return true;
    }
  }
  return false;
}

/// Pure helper that pastes [entry] into [targetLayout] (in [targetBucket]),
/// returning the updated tile list and the fresh pasted tile ID, or `null`
/// only when the grid is completely full and no tile can be split.
({List<WorkspaceTile> tiles, String pastedTileId})?
pasteWorkspaceTileIntoLayout({
  required WorkspaceTileClipboardEntry entry,
  required WorkspaceBucketLayout targetLayout,
  required WorkspaceAspectBucket targetBucket,
  String? targetPresetId,
}) {
  final source = entry.tile;
  final existingTiles = targetLayout.tiles;
  final existingIds = existingTiles.map((t) => t.id).toSet();
  final newId = _generateUniquePasteTileId(source.type, existingIds);
  final copiedConfig = Map<String, dynamic>.unmodifiable(
    deepCopyTileConfig(source.config),
  );

  final sameLayoutAndBucket =
      entry.sourceBucket == targetBucket &&
      entry.sourcePresetId == targetPresetId;

  final maxZ = existingTiles.isEmpty
      ? 0
      : existingTiles.map((t) => t.zIndex).reduce(math.max);
  final targetZ = targetLayout.allowOverlap ? maxZ + 1 : source.zIndex;

  WorkspaceTile candidate;
  if (source.hasNormRect) {
    final nw = source.normW!.clamp(0.02, 1.0).toDouble();
    final nh = source.normH!.clamp(0.02, 1.0).toDouble();
    final nx = source.normX!.clamp(0.0, 1.0 - nw).toDouble();
    final ny = source.normY!.clamp(0.0, 1.0 - nh).toDouble();
    final minC = source.type.minColSpan.clamp(1, targetBucket.cols);
    final minR = source.type.minRowSpan.clamp(1, targetBucket.rows);
    final cSpan = (nw * targetBucket.cols).round().clamp(
      minC,
      targetBucket.cols,
    );
    final rSpan = (nh * targetBucket.rows).round().clamp(
      minR,
      targetBucket.rows,
    );
    final c = (nx * targetBucket.cols).round().clamp(
      0,
      targetBucket.cols - cSpan,
    );
    final r = (ny * targetBucket.rows).round().clamp(
      0,
      targetBucket.rows - rSpan,
    );
    candidate = WorkspaceTile(
      id: newId,
      type: source.type,
      col: c,
      row: r,
      colSpan: cSpan,
      rowSpan: rSpan,
      zIndex: targetZ,
      normX: double.parse(nx.toStringAsFixed(5)),
      normY: double.parse(ny.toStringAsFixed(5)),
      normW: double.parse(nw.toStringAsFixed(5)),
      normH: double.parse(nh.toStringAsFixed(5)),
      config: copiedConfig,
    ).clamped(cols: targetBucket.cols, rows: targetBucket.rows);
  } else {
    candidate = WorkspaceTile(
      id: newId,
      type: source.type,
      col: source.col,
      row: source.row,
      colSpan: source.colSpan,
      rowSpan: source.rowSpan,
      zIndex: targetZ,
      config: copiedConfig,
    ).clamped(cols: targetBucket.cols, rows: targetBucket.rows);
  }

  // Case 1: Overlapping tiles allowed — preserve exact geometry, shifting by
  // +1 cell when pasting into the same layout & bucket on top of an identical
  // rect so the pasted copy is immediately visible.
  if (targetLayout.allowOverlap) {
    if (sameLayoutAndBucket) {
      final maxSteps =
          targetLayout.effectiveCols(targetBucket) +
          targetLayout.effectiveRows(targetBucket);
      var steps = 0;
      while (steps < maxSteps &&
          _occupiesExactPosition(candidate, existingTiles, targetBucket)) {
        steps++;
        if (candidate.hasNormRect) {
          final stepX = 1.0 / targetLayout.effectiveCols(targetBucket);
          final stepY = 1.0 / targetLayout.effectiveRows(targetBucket);
          final maxX = math.max(0.0, 1.0 - candidate.normW!);
          final maxY = math.max(0.0, 1.0 - candidate.normH!);
          if (maxX <= 1e-4 && maxY <= 1e-4) break;
          var nextX = candidate.normX!;
          var nextY = candidate.normY!;
          if (maxX > 1e-4) {
            nextX = candidate.normX! + stepX;
            if (nextX > maxX + 1e-4) nextX = 0.0;
            nextX = nextX.clamp(0.0, maxX);
          }
          if (maxY > 1e-4) {
            nextY = candidate.normY! + stepY;
            if (nextY > maxY + 1e-4) nextY = 0.0;
            nextY = nextY.clamp(0.0, maxY);
          }
          candidate = candidate
              .withSnappedNormRect(
                x: nextX,
                y: nextY,
                w: candidate.normW!,
                h: candidate.normH!,
                bucket: targetBucket,
                gridScale: targetLayout.clampedGridScale,
              )
              .copyWith(id: newId, zIndex: targetZ, config: copiedConfig);
        } else {
          final maxCol = targetBucket.cols - candidate.colSpan;
          final maxRow = targetBucket.rows - candidate.rowSpan;
          if (maxCol <= 0 && maxRow <= 0) break;
          final nextCol = maxCol > 0
              ? (candidate.col + 1) % (maxCol + 1)
              : candidate.col;
          final nextRow = maxRow > 0
              ? (candidate.row + 1) % (maxRow + 1)
              : candidate.row;
          candidate = candidate.copyWith(col: nextCol, row: nextRow);
        }
      }
    }
    return (
      tiles: List<WorkspaceTile>.unmodifiable(<WorkspaceTile>[
        ...existingTiles,
        candidate,
      ]),
      pastedTileId: newId,
    );
  }

  // Case 2: Non-overlapping grid — place directly if the preferred rect is free.
  if (!existingTiles.any(candidate.overlaps)) {
    return (
      tiles: List<WorkspaceTile>.unmodifiable(<WorkspaceTile>[
        ...existingTiles,
        candidate,
      ]),
      pastedTileId: newId,
    );
  }

  // Case 3: Search for the nearest unoccupied slot of matching size.
  int? bestCol;
  int? bestRow;
  int bestDist = 1 << 30;
  final maxCol = targetBucket.cols - candidate.colSpan;
  final maxRow = targetBucket.rows - candidate.rowSpan;
  for (var r = 0; r <= maxRow; r++) {
    for (var c = 0; c <= maxCol; c++) {
      final probe = candidate.copyWith(col: c, row: r, clearNormRect: true);
      if (existingTiles.any(probe.overlaps)) continue;
      final dist = (c - candidate.col).abs() + (r - candidate.row).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestCol = c;
        bestRow = r;
      }
    }
  }
  if (bestCol != null && bestRow != null) {
    final placed = candidate
        .copyWith(col: bestCol, row: bestRow, clearNormRect: true)
        .clamped(cols: targetBucket.cols, rows: targetBucket.rows);
    return (
      tiles: List<WorkspaceTile>.unmodifiable(<WorkspaceTile>[
        ...existingTiles,
        placed,
      ]),
      pastedTileId: newId,
    );
  }

  // Case 4: Fall back to addModuleMakingRoom (splitting a donor tile) while
  // preserving the copied tile's exact config.
  final madeRoom = addModuleMakingRoom(
    existingTiles,
    source.type,
    targetBucket,
    allowOverlap: false,
  );
  if (madeRoom == null) return null;

  var replaced = false;
  final nextTiles = madeRoom
      .map((t) {
        if (!replaced && !existingIds.contains(t.id)) {
          replaced = true;
          return t.copyWith(
            id: newId,
            zIndex: source.zIndex,
            config: copiedConfig,
          );
        }
        return t;
      })
      .toList(growable: false);

  return (
    tiles: List<WorkspaceTile>.unmodifiable(nextTiles),
    pastedTileId: newId,
  );
}

/// Pure helper for Paste Style (`Ctrl/Cmd+Shift+V`).
///
/// - When [target] and [source] share the same [WorkspaceModuleType], copies
///   all visual and presentation config keys from [source] onto [target] while
///   preserving [target]'s structural/identity keys (such as `targetLayout`,
///   `actionId`, `actionItems`, `buttonLabel`, `stackGroup`, etc.).
/// - When they have different types, copies only shared universal visual keys
///   ([kSharedTileStyleConfigKeys]) from [source] onto [target].
Map<String, dynamic> mergePastedStyleConfig(
  WorkspaceTile target,
  WorkspaceTile source,
) {
  final next = deepCopyTileConfig(target.config);

  if (target.type == source.type) {
    next.removeWhere((key, _) => !kStructuralTileConfigKeys.contains(key));
    for (final entry in source.config.entries) {
      if (entry.value == null) continue;
      if (kStructuralTileConfigKeys.contains(entry.key)) continue;
      next[entry.key] = deepCopyTileConfigValue(entry.value);
    }
  } else {
    for (final key in kSharedTileStyleConfigKeys) {
      final raw = source.config[key];
      if (raw != null) {
        next[key] = deepCopyTileConfigValue(raw);
      } else {
        next.remove(key);
      }
    }
  }

  return Map<String, dynamic>.unmodifiable(next);
}
