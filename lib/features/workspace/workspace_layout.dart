import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';

/// KvSettings key for persisting per-aspect-ratio workspace layouts as JSON.
const String kWorkspaceLayoutsByAspectKey = 'workspace.layoutsByAspect';

/// Aspect-ratio buckets that determine grid dimensions and isolate saved
/// layouts between portrait phones, foldables/tablets, desktop, and ultrawide.
enum WorkspaceAspectBucket {
  portrait(
    id: 'portrait',
    label: 'Portrait',
    cols: 6,
    rows: 12,
  ),
  square(
    id: 'square',
    label: 'Tablet / Square',
    cols: 8,
    rows: 10,
  ),
  landscape(
    id: 'landscape',
    label: 'Landscape',
    cols: 12,
    rows: 8,
  ),
  ultrawide(
    id: 'ultrawide',
    label: 'Ultrawide',
    cols: 16,
    rows: 8,
  );

  const WorkspaceAspectBucket({
    required this.id,
    required this.label,
    required this.cols,
    required this.rows,
  });

  final String id;
  final String label;
  final int cols;
  final int rows;

  String get gridBadge => '$cols×$rows';

  /// Classifies canvas dimensions into one of the four aspect buckets.
  static WorkspaceAspectBucket fromSize(double width, double height) {
    if (!width.isFinite || !height.isFinite || height <= 0 || width <= 0) {
      return WorkspaceAspectBucket.landscape;
    }
    return fromAspectRatio(width / height);
  }

  static WorkspaceAspectBucket fromAspectRatio(double aspect) {
    if (!aspect.isFinite || aspect <= 0) {
      return WorkspaceAspectBucket.landscape;
    }
    if (aspect < 0.85) return WorkspaceAspectBucket.portrait;
    if (aspect < 1.35) return WorkspaceAspectBucket.square;
    if (aspect < 2.1) return WorkspaceAspectBucket.landscape;
    return WorkspaceAspectBucket.ultrawide;
  }

  static WorkspaceAspectBucket? fromId(String? id) {
    if (id == null) return null;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

/// Available live modules in the Modular Workspace.
enum WorkspaceModuleType {
  artwork(
    label: 'Album Artwork',
    icon: LucideIcons.disc3,
    defaultColSpan: 4,
    defaultRowSpan: 4,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  transport(
    label: 'Now Playing & Transport',
    icon: LucideIcons.play,
    defaultColSpan: 4,
    defaultRowSpan: 2,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  queue(
    label: 'Queue',
    icon: LucideIcons.listMusic,
    defaultColSpan: 4,
    defaultRowSpan: 4,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  lyrics(
    label: 'Synced Lyrics',
    icon: LucideIcons.micVocal,
    defaultColSpan: 4,
    defaultRowSpan: 4,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  visualizer(
    label: 'Audio Visualizer',
    icon: LucideIcons.audioWaveform,
    defaultColSpan: 4,
    defaultRowSpan: 2,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  equalizer(
    label: '10-Band Equalizer',
    icon: LucideIcons.slidersVertical,
    defaultColSpan: 6,
    defaultRowSpan: 3,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  audioSpecs(
    label: 'Audio Specs & Codec',
    icon: LucideIcons.activity,
    defaultColSpan: 4,
    defaultRowSpan: 2,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  sessions(
    label: 'Listening Sessions & Outputs',
    icon: LucideIcons.monitorSpeaker,
    defaultColSpan: 4,
    defaultRowSpan: 3,
    minColSpan: 2,
    minRowSpan: 2,
  ),
  library(
    label: 'Library & Search Browser',
    icon: LucideIcons.library,
    defaultColSpan: 4,
    defaultRowSpan: 6,
    minColSpan: 2,
    minRowSpan: 2,
  );

  const WorkspaceModuleType({
    required this.label,
    required this.icon,
    required this.defaultColSpan,
    required this.defaultRowSpan,
    required this.minColSpan,
    required this.minRowSpan,
  });

  final String label;
  final IconData icon;
  final int defaultColSpan;
  final int defaultRowSpan;
  final int minColSpan;
  final int minRowSpan;

  static WorkspaceModuleType? fromId(String? id) {
    if (id == null) return null;
    for (final value in values) {
      if (value.name == id) return value;
    }
    return null;
  }
}

/// Built-in workspace layout presets plus the user-customized state.
enum WorkspacePreset {
  foobarStudio('foobar_studio', 'Foobar Studio'),
  lyricsFocus('lyrics_focus', 'Lyrics Focus'),
  audioEngineer('audio_engineer', 'Audio Engineer'),
  minimal('minimal', 'Minimal'),
  custom('custom', 'Custom');

  const WorkspacePreset(this.id, this.label);

  final String id;
  final String label;

  static const List<WorkspacePreset> builtInPresets = <WorkspacePreset>[
    WorkspacePreset.foobarStudio,
    WorkspacePreset.lyricsFocus,
    WorkspacePreset.audioEngineer,
    WorkspacePreset.minimal,
  ];

  static WorkspacePreset fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspacePreset.foobarStudio;
  }
}

/// A single positioned module tile on a bucket's snapped grid.
@immutable
class WorkspaceTile {
  const WorkspaceTile({
    required this.id,
    required this.type,
    required this.col,
    required this.row,
    required this.colSpan,
    required this.rowSpan,
  });

  final String id;
  final WorkspaceModuleType type;
  final int col;
  final int row;
  final int colSpan;
  final int rowSpan;

  bool isWithinBounds({required int cols, required int rows}) =>
      col >= 0 &&
      row >= 0 &&
      colSpan >= type.minColSpan &&
      rowSpan >= type.minRowSpan &&
      col + colSpan <= cols &&
      row + rowSpan <= rows;

  /// Returns a copy guaranteed to fit inside [cols] × [rows] while respecting
  /// the module's minimum span.
  WorkspaceTile clamped({required int cols, required int rows}) {
    final minC = type.minColSpan > cols ? cols : type.minColSpan;
    final minR = type.minRowSpan > rows ? rows : type.minRowSpan;
    final safeColSpan = colSpan.clamp(minC, cols);
    final safeRowSpan = rowSpan.clamp(minR, rows);
    final safeCol = col.clamp(0, cols - safeColSpan);
    final safeRow = row.clamp(0, rows - safeRowSpan);
    return WorkspaceTile(
      id: id,
      type: type,
      col: safeCol,
      row: safeRow,
      colSpan: safeColSpan,
      rowSpan: safeRowSpan,
    );
  }

  /// Returns true if this tile intersects [other] in grid coordinates.
  bool overlaps(WorkspaceTile other) {
    return col < other.col + other.colSpan &&
        col + colSpan > other.col &&
        row < other.row + other.rowSpan &&
        row + rowSpan > other.row;
  }

  WorkspaceTile copyWith({
    String? id,
    WorkspaceModuleType? type,
    int? col,
    int? row,
    int? colSpan,
    int? rowSpan,
  }) => WorkspaceTile(
    id: id ?? this.id,
    type: type ?? this.type,
    col: col ?? this.col,
    row: row ?? this.row,
    colSpan: colSpan ?? this.colSpan,
    rowSpan: rowSpan ?? this.rowSpan,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type.name,
    'col': col,
    'row': row,
    'colSpan': colSpan,
    'rowSpan': rowSpan,
  };

  static WorkspaceTile? fromJson(
    Map<String, dynamic> json, {
    required int cols,
    required int rows,
  }) {
    final rawType = json['type'];
    final type = WorkspaceModuleType.fromId(rawType is String ? rawType : null);
    if (type == null) return null;
    final rawId = json['id'];
    final id = rawId is String && rawId.trim().isNotEmpty
        ? rawId.trim()
        : '${type.name}_${json['col']}_${json['row']}';
    final col = _asInt(json['col']);
    final row = _asInt(json['row']);
    final colSpan = _asInt(json['colSpan']) ?? type.defaultColSpan;
    final rowSpan = _asInt(json['rowSpan']) ?? type.defaultRowSpan;
    if (col == null || row == null) return null;
    return WorkspaceTile(
      id: id,
      type: type,
      col: col,
      row: row,
      colSpan: colSpan,
      rowSpan: rowSpan,
    ).clamped(cols: cols, rows: rows);
  }

  static int? _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkspaceTile &&
          other.id == id &&
          other.type == type &&
          other.col == col &&
          other.row == row &&
          other.colSpan == colSpan &&
          other.rowSpan == rowSpan;

  @override
  int get hashCode => Object.hash(id, type, col, row, colSpan, rowSpan);
}

/// Returns the tailored built-in tile list for [preset] in [bucket].
List<WorkspaceTile> presetTilesFor(
  WorkspacePreset preset,
  WorkspaceAspectBucket bucket,
) {
  final effectivePreset = preset == WorkspacePreset.custom
      ? WorkspacePreset.foobarStudio
      : preset;

  switch (bucket) {
    case WorkspaceAspectBucket.portrait:
      return _portraitPreset(effectivePreset);
    case WorkspaceAspectBucket.square:
      return _squarePreset(effectivePreset);
    case WorkspaceAspectBucket.landscape:
      return _landscapePreset(effectivePreset);
    case WorkspaceAspectBucket.ultrawide:
      return _ultrawidePreset(effectivePreset);
  }
}

List<WorkspaceTile> _portraitPreset(WorkspacePreset preset) {
  // 6 cols × 12 rows
  switch (preset) {
    case WorkspacePreset.foobarStudio:
    case WorkspacePreset.custom:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_foobar_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'p_foobar_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 3,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_foobar_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 0,
          row: 5,
          colSpan: 6,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'p_foobar_queue',
          type: WorkspaceModuleType.queue,
          col: 0,
          row: 9,
          colSpan: 6,
          rowSpan: 3,
        ),
      ];
    case WorkspacePreset.lyricsFocus:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_lyrics_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'p_lyrics_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 0,
          colSpan: 3,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'p_lyrics_main',
          type: WorkspaceModuleType.lyrics,
          col: 0,
          row: 3,
          colSpan: 6,
          rowSpan: 7,
        ),
        WorkspaceTile(
          id: 'p_lyrics_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 10,
          colSpan: 6,
          rowSpan: 2,
        ),
      ];
    case WorkspacePreset.audioEngineer:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_eng_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_eng_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 0,
          colSpan: 3,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_eng_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 2,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_eng_eq',
          type: WorkspaceModuleType.equalizer,
          col: 0,
          row: 4,
          colSpan: 6,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'p_eng_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 8,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_eng_sessions',
          type: WorkspaceModuleType.sessions,
          col: 0,
          row: 10,
          colSpan: 6,
          rowSpan: 2,
        ),
      ];
    case WorkspacePreset.minimal:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_min_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'p_min_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 5,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_min_queue',
          type: WorkspaceModuleType.queue,
          col: 0,
          row: 7,
          colSpan: 6,
          rowSpan: 5,
        ),
      ];
  }
}

List<WorkspaceTile> _squarePreset(WorkspacePreset preset) {
  // 8 cols × 10 rows
  switch (preset) {
    case WorkspacePreset.foobarStudio:
    case WorkspacePreset.custom:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_foobar_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 10,
        ),
        WorkspaceTile(
          id: 'sq_foobar_artwork',
          type: WorkspaceModuleType.artwork,
          col: 3,
          row: 0,
          colSpan: 5,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'sq_foobar_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 4,
          colSpan: 5,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'sq_foobar_queue',
          type: WorkspaceModuleType.queue,
          col: 3,
          row: 6,
          colSpan: 5,
          rowSpan: 4,
        ),
      ];
    case WorkspacePreset.lyricsFocus:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_lyrics_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'sq_lyrics_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 4,
          colSpan: 4,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'sq_lyrics_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 7,
          colSpan: 4,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'sq_lyrics_main',
          type: WorkspaceModuleType.lyrics,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'sq_lyrics_vis',
          type: WorkspaceModuleType.visualizer,
          col: 4,
          row: 8,
          colSpan: 4,
          rowSpan: 2,
        ),
      ];
    case WorkspacePreset.audioEngineer:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_eng_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'sq_eng_transport',
          type: WorkspaceModuleType.transport,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'sq_eng_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 3,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'sq_eng_eq',
          type: WorkspaceModuleType.equalizer,
          col: 0,
          row: 5,
          colSpan: 5,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'sq_eng_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 8,
          colSpan: 5,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'sq_eng_queue',
          type: WorkspaceModuleType.queue,
          col: 5,
          row: 5,
          colSpan: 3,
          rowSpan: 5,
        ),
      ];
    case WorkspacePreset.minimal:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_min_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 5,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'sq_min_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 5,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'sq_min_queue',
          type: WorkspaceModuleType.queue,
          col: 5,
          row: 0,
          colSpan: 3,
          rowSpan: 10,
        ),
      ];
  }
}

List<WorkspaceTile> _landscapePreset(WorkspacePreset preset) {
  // 12 cols × 8 rows
  switch (preset) {
    case WorkspacePreset.foobarStudio:
    case WorkspacePreset.custom:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_foobar_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'l_foobar_artwork',
          type: WorkspaceModuleType.artwork,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'l_foobar_transport',
          type: WorkspaceModuleType.transport,
          col: 4,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_foobar_vis',
          type: WorkspaceModuleType.visualizer,
          col: 4,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_foobar_queue',
          type: WorkspaceModuleType.queue,
          col: 8,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'l_foobar_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 8,
          row: 4,
          colSpan: 4,
          rowSpan: 4,
        ),
      ];
    case WorkspacePreset.lyricsFocus:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_lyrics_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'l_lyrics_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_lyrics_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_lyrics_main',
          type: WorkspaceModuleType.lyrics,
          col: 4,
          row: 0,
          colSpan: 8,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'l_lyrics_vis',
          type: WorkspaceModuleType.visualizer,
          col: 4,
          row: 6,
          colSpan: 8,
          rowSpan: 2,
        ),
      ];
    case WorkspacePreset.audioEngineer:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_eng_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_eng_transport',
          type: WorkspaceModuleType.transport,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_eng_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 2,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_eng_eq',
          type: WorkspaceModuleType.equalizer,
          col: 0,
          row: 4,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_eng_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 6,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_eng_queue',
          type: WorkspaceModuleType.queue,
          col: 8,
          row: 0,
          colSpan: 4,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'l_eng_sessions',
          type: WorkspaceModuleType.sessions,
          col: 8,
          row: 5,
          colSpan: 4,
          rowSpan: 3,
        ),
      ];
    case WorkspacePreset.minimal:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_min_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 7,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'l_min_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 5,
          colSpan: 7,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'l_min_queue',
          type: WorkspaceModuleType.queue,
          col: 7,
          row: 0,
          colSpan: 5,
          rowSpan: 8,
        ),
      ];
  }
}

List<WorkspaceTile> _ultrawidePreset(WorkspacePreset preset) {
  // 16 cols × 8 rows
  switch (preset) {
    case WorkspacePreset.foobarStudio:
    case WorkspacePreset.custom:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_foobar_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_foobar_artwork',
          type: WorkspaceModuleType.artwork,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'uw_foobar_transport',
          type: WorkspaceModuleType.transport,
          col: 4,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_foobar_vis',
          type: WorkspaceModuleType.visualizer,
          col: 4,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_foobar_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 8,
          row: 0,
          colSpan: 4,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_foobar_queue',
          type: WorkspaceModuleType.queue,
          col: 12,
          row: 0,
          colSpan: 4,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'uw_foobar_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 12,
          row: 5,
          colSpan: 4,
          rowSpan: 3,
        ),
      ];
    case WorkspacePreset.lyricsFocus:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_lyrics_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_lyrics_artwork',
          type: WorkspaceModuleType.artwork,
          col: 3,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'uw_lyrics_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_lyrics_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 3,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_lyrics_main',
          type: WorkspaceModuleType.lyrics,
          col: 7,
          row: 0,
          colSpan: 6,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'uw_lyrics_vis',
          type: WorkspaceModuleType.visualizer,
          col: 7,
          row: 6,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_lyrics_queue',
          type: WorkspaceModuleType.queue,
          col: 13,
          row: 0,
          colSpan: 3,
          rowSpan: 8,
        ),
      ];
    case WorkspacePreset.audioEngineer:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_eng_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_eng_artwork',
          type: WorkspaceModuleType.artwork,
          col: 3,
          row: 0,
          colSpan: 4,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'uw_eng_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 3,
          colSpan: 4,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'uw_eng_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 3,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_eng_eq',
          type: WorkspaceModuleType.equalizer,
          col: 7,
          row: 0,
          colSpan: 5,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'uw_eng_vis',
          type: WorkspaceModuleType.visualizer,
          col: 7,
          row: 5,
          colSpan: 5,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'uw_eng_queue',
          type: WorkspaceModuleType.queue,
          col: 12,
          row: 0,
          colSpan: 4,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'uw_eng_sessions',
          type: WorkspaceModuleType.sessions,
          col: 12,
          row: 5,
          colSpan: 4,
          rowSpan: 3,
        ),
      ];
    case WorkspacePreset.minimal:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_min_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'uw_min_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 5,
          colSpan: 6,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'uw_min_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 6,
          row: 0,
          colSpan: 5,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_min_queue',
          type: WorkspaceModuleType.queue,
          col: 11,
          row: 0,
          colSpan: 5,
          rowSpan: 8,
        ),
      ];
  }
}

/// Snaps [tile] to the nearest non-overlapping grid cell around
/// ([targetCol], [targetRow]) within [cols] × [rows]. If no free cell fits,
/// returns the clamped original [tile].
WorkspaceTile snapTilePosition(
  WorkspaceTile tile,
  List<WorkspaceTile> allTiles, {
  required int targetCol,
  required int targetRow,
  required int cols,
  required int rows,
}) {
  final others = allTiles.where((t) => t.id != tile.id).toList(growable: false);
  final desired = tile
      .copyWith(col: targetCol, row: targetRow)
      .clamped(cols: cols, rows: rows);
  if (!others.any(desired.overlaps)) {
    return desired;
  }

  WorkspaceTile? best;
  var bestDistSq = 1 << 30;
  final maxCol = cols - desired.colSpan;
  final maxRow = rows - desired.rowSpan;

  for (var r = 0; r <= maxRow; r++) {
    for (var c = 0; c <= maxCol; c++) {
      final candidate = desired.copyWith(col: c, row: r);
      if (others.any(candidate.overlaps)) continue;
      final dc = c - desired.col;
      final dr = r - desired.row;
      final distSq = dc * dc + dr * dr;
      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        best = candidate;
      }
    }
  }
  return best ?? tile.clamped(cols: cols, rows: rows);
}

/// Snaps [tile] resize to ([targetColSpan], [targetRowSpan]) within [cols] × [rows]
/// without overlapping any sibling tiles.
WorkspaceTile snapTileResize(
  WorkspaceTile tile,
  List<WorkspaceTile> allTiles, {
  required int targetColSpan,
  required int targetRowSpan,
  required int cols,
  required int rows,
}) {
  final others = allTiles.where((t) => t.id != tile.id).toList(growable: false);
  final maxColSpan = cols - tile.col;
  final maxRowSpan = rows - tile.row;
  final minC = tile.type.minColSpan > cols ? cols : tile.type.minColSpan;
  final minR = tile.type.minRowSpan > rows ? rows : tile.type.minRowSpan;
  final clampedColSpan = targetColSpan.clamp(
    minC,
    maxColSpan < minC ? minC : maxColSpan,
  );
  final clampedRowSpan = targetRowSpan.clamp(
    minR,
    maxRowSpan < minR ? minR : maxRowSpan,
  );

  final candidate = tile
      .copyWith(colSpan: clampedColSpan, rowSpan: clampedRowSpan)
      .clamped(cols: cols, rows: rows);
  if (!others.any(candidate.overlaps)) {
    return candidate;
  }

  final colOnly = tile
      .copyWith(colSpan: clampedColSpan, rowSpan: tile.rowSpan)
      .clamped(cols: cols, rows: rows);
  if (!others.any(colOnly.overlaps)) {
    return colOnly;
  }
  final rowOnly = tile
      .copyWith(colSpan: tile.colSpan, rowSpan: clampedRowSpan)
      .clamped(cols: cols, rows: rows);
  if (!others.any(rowOnly.overlaps)) {
    return rowOnly;
  }
  return tile.clamped(cols: cols, rows: rows);
}

/// Finds the first non-overlapping slot on the [cols] × [rows] grid for a newly
/// added [type], returning `null` if the grid has no free slot even at minimum span.
WorkspaceTile? tryFindFreeSlot(
  WorkspaceModuleType type,
  List<WorkspaceTile> existing, {
  required String id,
  required int cols,
  required int rows,
}) {
  final prefC = type.defaultColSpan.clamp(type.minColSpan, cols);
  final prefR = type.defaultRowSpan.clamp(type.minRowSpan, rows);
  final minC = type.minColSpan.clamp(1, cols);
  final minR = type.minRowSpan.clamp(1, rows);

  final preferredSizes = <(int, int)>[
    (prefC, prefR),
    (minC, minR),
  ];

  for (final (colSpan, rowSpan) in preferredSizes) {
    final maxRow = rows - rowSpan;
    final maxCol = cols - colSpan;
    for (var r = 0; r <= maxRow; r++) {
      for (var c = 0; c <= maxCol; c++) {
        final candidate = WorkspaceTile(
          id: id,
          type: type,
          col: c,
          row: r,
          colSpan: colSpan,
          rowSpan: rowSpan,
        );
        if (!existing.any(candidate.overlaps)) {
          return candidate;
        }
      }
    }
  }
  return null;
}

/// Finds the first non-overlapping slot on the [cols] × [rows] grid for a newly
/// added [type]. Falls back to minimum span if default span does not fit, and
/// to `(0, 0)` if the grid is completely full.
WorkspaceTile findFreeSlot(
  WorkspaceModuleType type,
  List<WorkspaceTile> existing, {
  required String id,
  required int cols,
  required int rows,
}) {
  final free = tryFindFreeSlot(
    type,
    existing,
    id: id,
    cols: cols,
    rows: rows,
  );
  if (free != null) return free;
  final minC = type.minColSpan.clamp(1, cols);
  final minR = type.minRowSpan.clamp(1, rows);
  return WorkspaceTile(
    id: id,
    type: type,
    col: 0,
    row: 0,
    colSpan: minC,
    rowSpan: minR,
  ).clamped(cols: cols, rows: rows);
}

/// A single bucket's active preset and tile arrangement.
@immutable
class WorkspaceBucketLayout {
  const WorkspaceBucketLayout({
    required this.preset,
    required this.tiles,
  });

  factory WorkspaceBucketLayout.preset(
    WorkspacePreset preset,
    WorkspaceAspectBucket bucket,
  ) => WorkspaceBucketLayout(
    preset: preset,
    tiles: List<WorkspaceTile>.unmodifiable(presetTilesFor(preset, bucket)),
  );

  final WorkspacePreset preset;
  final List<WorkspaceTile> tiles;

  WorkspaceBucketLayout copyWith({
    WorkspacePreset? preset,
    List<WorkspaceTile>? tiles,
  }) => WorkspaceBucketLayout(
    preset: preset ?? this.preset,
    tiles: tiles != null ? List<WorkspaceTile>.unmodifiable(tiles) : this.tiles,
  );

  Map<String, dynamic> toJson(WorkspaceAspectBucket bucket) => <String, dynamic>{
    'version': 2,
    'bucket': bucket.id,
    'cols': bucket.cols,
    'rows': bucket.rows,
    'preset': preset.id,
    'tiles': tiles.map((t) => t.toJson()).toList(growable: false),
  };

  static WorkspaceBucketLayout? fromJsonMap(
    Map<String, dynamic> decoded, {
    required WorkspaceAspectBucket bucket,
    bool allowEmpty = true,
  }) {
    final rawTiles = decoded['tiles'];
    if (rawTiles is! List) return null;

    final rawPreset = decoded['preset'];
    final preset = WorkspacePreset.fromId(
      rawPreset is String ? rawPreset : null,
    );

    if (rawTiles.isEmpty) {
      if (!allowEmpty) return null;
      return WorkspaceBucketLayout(
        preset: preset,
        tiles: const <WorkspaceTile>[],
      );
    }

    final parsed = <WorkspaceTile>[];
    final seenIds = <String>{};
    for (final entry in rawTiles) {
      if (entry is! Map<String, dynamic>) continue;
      final tile = WorkspaceTile.fromJson(
        entry,
        cols: bucket.cols,
        rows: bucket.rows,
      );
      if (tile == null) continue;
      var uniqueId = tile.id;
      var suffix = 1;
      while (!seenIds.add(uniqueId)) {
        uniqueId = '${tile.id}_${suffix++}';
      }
      parsed.add(uniqueId == tile.id ? tile : tile.copyWith(id: uniqueId));
    }
    if (parsed.isEmpty) return null;

    return WorkspaceBucketLayout(
      preset: preset,
      tiles: List<WorkspaceTile>.unmodifiable(parsed),
    );
  }
}

/// Immutable state holding per-aspect-bucket workspace layouts.
@immutable
class WorkspaceLayoutState {
  const WorkspaceLayoutState({
    required this.layoutsByBucket,
    this.loaded = false,
  });

  factory WorkspaceLayoutState.defaults({bool loaded = false}) =>
      WorkspaceLayoutState(
        layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
          <WorkspaceAspectBucket, WorkspaceBucketLayout>{
            for (final bucket in WorkspaceAspectBucket.values)
              bucket: WorkspaceBucketLayout.preset(
                WorkspacePreset.foobarStudio,
                bucket,
              ),
          },
        ),
        loaded: loaded,
      );

  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> layoutsByBucket;
  final bool loaded;

  WorkspaceBucketLayout layoutFor(WorkspaceAspectBucket bucket) =>
      layoutsByBucket[bucket] ??
      WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket);

  WorkspaceLayoutState withBucketLayout(
    WorkspaceAspectBucket bucket,
    WorkspaceBucketLayout layout, {
    bool? loaded,
  }) {
    final next = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      layoutsByBucket,
    );
    next[bucket] = layout;
    return WorkspaceLayoutState(
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        next,
      ),
      loaded: loaded ?? this.loaded,
    );
  }
}

/// Encodes a single bucket's layout as pretty-printed JSON for Export / Import.
String encodeLayoutJson(
  WorkspaceBucketLayout layout,
  WorkspaceAspectBucket bucket,
) => const JsonEncoder.withIndent('  ').convert(layout.toJson(bucket));

/// Decodes a single bucket's layout JSON string, clamping tiles to [bucket].
/// Returns `null` if malformed or containing no valid tiles.
WorkspaceBucketLayout? decodeLayoutJson(
  String raw, {
  required WorkspaceAspectBucket bucket,
}) {
  if (raw.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    return WorkspaceBucketLayout.fromJsonMap(
      decoded,
      bucket: bucket,
      allowEmpty: false,
    );
  } catch (_) {
    return null;
  }
}

/// Encodes the full per-aspect-bucket map for KvSettings persistence.
String encodeLayoutsByAspectJson(WorkspaceLayoutState state) {
  final map = <String, dynamic>{
    for (final bucket in WorkspaceAspectBucket.values)
      bucket.id: state.layoutFor(bucket).toJson(bucket),
  };
  return jsonEncode(map);
}

/// Decodes the full per-aspect-bucket map from KvSettings JSON.
WorkspaceLayoutState? decodeLayoutsByAspectJson(String raw) {
  if (raw.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    var state = WorkspaceLayoutState.defaults(loaded: true);
    var parsedAny = false;
    for (final bucket in WorkspaceAspectBucket.values) {
      final entry = decoded[bucket.id];
      if (entry is! Map<String, dynamic>) continue;
      final layout = WorkspaceBucketLayout.fromJsonMap(entry, bucket: bucket);
      if (layout != null) {
        state = state.withBucketLayout(bucket, layout, loaded: true);
        parsedAny = true;
      }
    }
    return parsedAny ? state : null;
  } catch (_) {
    return null;
  }
}

/// Riverpod notifier managing per-aspect-bucket Modular Workspace layouts and
/// persisting them to [KvSettings] scoped per user under
/// [kWorkspaceLayoutsByAspectKey].
class WorkspaceLayoutNotifier extends Notifier<WorkspaceLayoutState> {
  int _idCounter = 0;
  int _loadGeneration = 0;

  @override
  WorkspaceLayoutState build() {
    ref.listen<({String id, String username})?>(
      activeServerProvider.select(
        (s) => s == null || s.id.trim().isEmpty || s.username.trim().isEmpty
            ? null
            : (id: s.id.trim(), username: s.username.trim()),
      ),
      (prev, next) {
        if (prev != next) {
          unawaited(_loadFromDb());
        }
      },
    );
    final settingsNotifier = ref.read(settingsProvider.notifier);
    settingsNotifier.registerWorkspaceLayoutSync(_applySyncedJson);
    ref.onDispose(() {
      settingsNotifier.registerWorkspaceLayoutSync(null);
    });
    unawaited(_loadFromDb());
    return WorkspaceLayoutState.defaults(loaded: false);
  }

  void _applySyncedJson(String raw) {
    if (!ref.mounted || raw.isEmpty) return;
    final parsed = decodeLayoutsByAspectJson(raw);
    if (parsed != null) {
      state = parsed;
    }
  }

  Future<void> _loadFromDb() async {
    final gen = ++_loadGeneration;
    try {
      final srv = ref.read(activeServerProvider);
      final settings = await ref.read(appDatabaseProvider).loadAllSettings();
      if (!ref.mounted || gen != _loadGeneration) return;
      final scopedKey = scopedUserSettingKey(
        srv?.id,
        srv?.username,
        kWorkspaceLayoutsByAspectKey,
      );
      var raw = settings[scopedKey];
      if ((raw == null || raw.isEmpty) &&
          scopedKey != kWorkspaceLayoutsByAspectKey &&
          settings[kLegacyUserPrefsMigratedKey] != 'true') {
        raw = settings[kWorkspaceLayoutsByAspectKey];
      }
      if (raw != null && raw.isNotEmpty) {
        final parsed = decodeLayoutsByAspectJson(raw);
        if (parsed != null) {
          state = parsed;
          return;
        }
      }
    } catch (_) {
      // Fall back to default presets if DB is unavailable.
    }
    if (!ref.mounted || gen != _loadGeneration) return;
    state = WorkspaceLayoutState.defaults(loaded: true);
  }

  Future<void> _persist(WorkspaceLayoutState next) async {
    try {
      final srv = ref.read(activeServerProvider);
      final key = scopedUserSettingKey(
        srv?.id,
        srv?.username,
        kWorkspaceLayoutsByAspectKey,
      );
      await ref
          .read(appDatabaseProvider)
          .setSetting(key, encodeLayoutsByAspectJson(next));
      if (!ref.mounted) return;
      ref.read(settingsProvider.notifier).notifyUserPreferenceChanged();
    } catch (_) {
      // Ignore persistence failures on closed/ephemeral DBs.
    }
  }

  void selectPreset(WorkspaceAspectBucket bucket, WorkspacePreset preset) {
    if (preset == WorkspacePreset.custom) return;
    _loadGeneration++;
    final next = state.withBucketLayout(
      bucket,
      WorkspaceBucketLayout.preset(preset, bucket),
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
  }

  void resetPreset(WorkspaceAspectBucket bucket) {
    final current = state.layoutFor(bucket);
    final target = current.preset == WorkspacePreset.custom
        ? WorkspacePreset.foobarStudio
        : current.preset;
    selectPreset(bucket, target);
  }

  void moveTile(
    WorkspaceAspectBucket bucket,
    String tileId,
    int targetCol,
    int targetRow,
  ) {
    final currentLayout = state.layoutFor(bucket);
    final idx = currentLayout.tiles.indexWhere((t) => t.id == tileId);
    if (idx < 0) return;
    final current = currentLayout.tiles[idx];
    final snapped = snapTilePosition(
      current,
      currentLayout.tiles,
      targetCol: targetCol,
      targetRow: targetRow,
      cols: bucket.cols,
      rows: bucket.rows,
    );
    if (snapped == current) return;
    _loadGeneration++;
    final updated = List<WorkspaceTile>.of(currentLayout.tiles);
    updated[idx] = snapped;
    final next = state.withBucketLayout(
      bucket,
      WorkspaceBucketLayout(preset: WorkspacePreset.custom, tiles: updated),
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
  }

  void resizeTile(
    WorkspaceAspectBucket bucket,
    String tileId,
    int targetColSpan,
    int targetRowSpan,
  ) {
    final currentLayout = state.layoutFor(bucket);
    final idx = currentLayout.tiles.indexWhere((t) => t.id == tileId);
    if (idx < 0) return;
    final current = currentLayout.tiles[idx];
    final snapped = snapTileResize(
      current,
      currentLayout.tiles,
      targetColSpan: targetColSpan,
      targetRowSpan: targetRowSpan,
      cols: bucket.cols,
      rows: bucket.rows,
    );
    if (snapped == current) return;
    _loadGeneration++;
    final updated = List<WorkspaceTile>.of(currentLayout.tiles);
    updated[idx] = snapped;
    final next = state.withBucketLayout(
      bucket,
      WorkspaceBucketLayout(preset: WorkspacePreset.custom, tiles: updated),
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
  }

  bool addModule(
    WorkspaceAspectBucket bucket,
    WorkspaceModuleType type, {
    bool requireFreeSlot = false,
  }) {
    final currentLayout = state.layoutFor(bucket);
    final id =
        '${type.name}_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';
    final tile = requireFreeSlot
        ? tryFindFreeSlot(
            type,
            currentLayout.tiles,
            id: id,
            cols: bucket.cols,
            rows: bucket.rows,
          )
        : findFreeSlot(
            type,
            currentLayout.tiles,
            id: id,
            cols: bucket.cols,
            rows: bucket.rows,
          );
    if (tile == null) return false;
    _loadGeneration++;
    final updated = <WorkspaceTile>[...currentLayout.tiles, tile];
    final next = state.withBucketLayout(
      bucket,
      WorkspaceBucketLayout(preset: WorkspacePreset.custom, tiles: updated),
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
    return true;
  }

  void removeTile(WorkspaceAspectBucket bucket, String tileId) {
    final currentLayout = state.layoutFor(bucket);
    final updated = currentLayout.tiles.where((t) => t.id != tileId).toList();
    if (updated.length == currentLayout.tiles.length) return;
    _loadGeneration++;
    final next = state.withBucketLayout(
      bucket,
      WorkspaceBucketLayout(preset: WorkspacePreset.custom, tiles: updated),
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
  }

  bool importJson(WorkspaceAspectBucket bucket, String raw) {
    final decoded = decodeLayoutJson(raw, bucket: bucket);
    if (decoded == null) return false;
    _loadGeneration++;
    final next = state.withBucketLayout(
      bucket,
      decoded.copyWith(preset: WorkspacePreset.custom),
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
    return true;
  }
}

final workspaceLayoutProvider =
    NotifierProvider<WorkspaceLayoutNotifier, WorkspaceLayoutState>(
      WorkspaceLayoutNotifier.new,
    );
