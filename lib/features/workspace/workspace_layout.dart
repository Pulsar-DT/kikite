import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/audio/visualizer_config.dart';
import 'workspace_style.dart';

export '../../core/audio/visualizer_config.dart';
export 'workspace_style.dart';

/// KvSettings key for persisting per-aspect-ratio workspace layouts as JSON.
const String kWorkspaceLayoutsByAspectKey = 'workspace.layoutsByAspect';

/// Current schema version for pre-installed default layout preset seeding.
const int kCurrentSeededDefaultsVersion = 7;

/// Aspect-ratio buckets that determine grid dimensions and isolate saved
/// layouts between portrait and landscape orientations.
enum WorkspaceAspectBucket {
  portrait(
    id: 'portrait',
    label: 'Portrait',
    cols: 6,
    rows: 12,
    defaultAspectWidth: 9,
    defaultAspectHeight: 16,
  ),
  landscape(
    id: 'landscape',
    label: 'Landscape',
    cols: 12,
    rows: 8,
    defaultAspectWidth: 16,
    defaultAspectHeight: 9,
  );

  const WorkspaceAspectBucket({
    required this.id,
    required this.label,
    required this.cols,
    required this.rows,
    required this.defaultAspectWidth,
    required this.defaultAspectHeight,
  });

  final String id;
  final String label;
  final int cols;
  final int rows;
  final int defaultAspectWidth;
  final int defaultAspectHeight;

  String get gridBadge => '$cols×$rows';
  String get aspectRatioLabel => '$defaultAspectWidth:$defaultAspectHeight';
  double get defaultAspectRatio => defaultAspectWidth / defaultAspectHeight;

  /// Classifies canvas dimensions into portrait (`height > width`) or
  /// landscape (`width >= height`).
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
    return aspect < 1.0
        ? WorkspaceAspectBucket.portrait
        : WorkspaceAspectBucket.landscape;
  }

  static WorkspaceAspectBucket? fromId(String? id) {
    if (id == null) return null;
    for (final value in values) {
      if (value.id == id) return value;
    }
    // Backward compatibility for legacy 4-bucket IDs.
    if (id == 'square' || id == 'ultrawide') {
      return WorkspaceAspectBucket.landscape;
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
  ),
  layoutSwitch(
    label: 'Layout Button',
    icon: LucideIcons.layers,
    defaultColSpan: 2,
    defaultRowSpan: 1,
    minColSpan: 1,
    minRowSpan: 1,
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

/// Built-in modular player layout presets plus the user-customized state.
enum WorkspacePreset {
  foobarStudio('foobar_studio', 'Studio'),
  streamline('streamline', 'Streamline'),
  pocket('pocket', 'Pocket'),
  deck('deck', 'Deck'),
  lyricsFocus('lyrics_focus', 'Lyrics Focus'),
  audioEngineer('audio_engineer', 'Audio Engineer'),
  minimal('minimal', 'Minimal'),
  custom('custom', 'Custom');

  const WorkspacePreset(this.id, this.label);

  final String id;
  final String label;

  static const List<WorkspacePreset> builtInPresets = <WorkspacePreset>[
    WorkspacePreset.foobarStudio,
    WorkspacePreset.streamline,
    WorkspacePreset.pocket,
    WorkspacePreset.deck,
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

  static WorkspacePreset? tryFromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

/// Prefix for user-saved custom player layout presets.
const String kSavedPlayerLayoutPrefix = 'saved:';

/// Prefix for clipboard-friendly base64-encoded layout presets.
const String kPlayerLayoutBase64Prefix = 'kikite-layout:v1:';

/// Special `layoutSwitch` target ID that pops `backSteps` layouts off the
/// swap history stack (or returns to the primary layout when `backSteps == 0`).
const String kLayoutSwitchBackTarget = '__back__';

/// Valid built-in `expandedPlayerLayout` setting IDs across standard and
/// modular presets.
const List<String> kAllPlayerLayoutIds = <String>[
  'immersive',
  'docked_specs',
  'streamline',
  'pocket',
  'deck',
  'foobar_studio',
  'lyrics_focus',
  'audio_engineer',
  'minimal',
  'custom',
];

/// Whether [name] starts with `_`, marking it as a helper/sub-layout (sorted
/// to the bottom of preset pickers and styled slightly muted).
bool isSubLayoutName(String name) => name.trimLeft().startsWith('_');

/// Returns [presets] ordered with normal presets first and `_`-prefixed
/// sub-layouts grouped at the bottom, preserving relative order within each
/// group.
List<SavedPlayerLayoutPreset> sortSavedPlayerLayoutPresets(
  Iterable<SavedPlayerLayoutPreset> presets,
) {
  final primary = <SavedPlayerLayoutPreset>[];
  final sub = <SavedPlayerLayoutPreset>[];
  for (final p in presets) {
    if (isSubLayoutName(p.name)) {
      sub.add(p);
    } else {
      primary.add(p);
    }
  }
  return List<SavedPlayerLayoutPreset>.unmodifiable(<SavedPlayerLayoutPreset>[
    ...primary,
    ...sub,
  ]);
}

/// Whether [layoutId] refers to a user-saved custom player layout preset.
bool isSavedPlayerLayoutId(String? layoutId) {
  if (layoutId == null) return false;
  final trimmed = layoutId.trim();
  return trimmed.startsWith(kSavedPlayerLayoutPrefix) &&
      trimmed.length > kSavedPlayerLayoutPrefix.length;
}

/// Normalizes a stored `expandedPlayerLayout` value to a known layout ID.
String normalizeExpandedPlayerLayout(String? raw) {
  final id = (raw ?? '').trim();
  if (kAllPlayerLayoutIds.contains(id) || isSavedPlayerLayoutId(id)) return id;
  return 'immersive';
}

/// Normalizes an optional secondary layout ID (`''` disables the quick toggle).
String normalizeSecondaryPlayerLayout(String? raw) {
  final id = (raw ?? '').trim();
  if (id.isEmpty || id == 'none') return '';
  if (kAllPlayerLayoutIds.contains(id) || isSavedPlayerLayoutId(id)) return id;
  return '';
}

/// Whether [layoutId] renders the modular tile grid inside the Now Playing view.
bool isModularPlayerLayout(String layoutId) =>
    WorkspacePreset.tryFromId(layoutId) != null ||
    isSavedPlayerLayoutId(layoutId);

/// Human-readable label for any [expandedPlayerLayout] preset ID.
String playerLayoutLabel(
  String layoutId, {
  List<SavedPlayerLayoutPreset> savedPresets = const [],
}) {
  if (isSavedPlayerLayoutId(layoutId)) {
    for (final p in savedPresets) {
      if (p.id == layoutId) return p.name;
    }
    return 'Saved Layout';
  }
  return switch (layoutId) {
    'immersive' => 'Immersive',
    'docked_specs' => 'Docked + Specs',
    'streamline' => 'Streamline',
    'pocket' => 'Pocket',
    'deck' => 'Deck',
    'foobar_studio' => 'Studio',
    'lyrics_focus' => 'Lyrics Focus',
    'audio_engineer' => 'Audio Engineer',
    'minimal' => 'Minimal',
    'custom' => 'Custom',
    _ => 'Immersive',
  };
}

/// Concise description for any [expandedPlayerLayout] preset ID.
String playerLayoutDescription(
  String layoutId, {
  List<SavedPlayerLayoutPreset> savedPresets = const [],
}) {
  if (isSavedPlayerLayoutId(layoutId)) {
    for (final p in savedPresets) {
      if (p.id == layoutId) {
        return 'Saved custom player layout "${p.name}".';
      }
    }
    return 'Saved custom modular player layout.';
  }
  return switch (layoutId) {
    'immersive' =>
      'Large centered artwork with spacious immersive playback controls.',
    'docked_specs' =>
      'Compact artwork paired with inline audio specs and docked controls.',
    'streamline' =>
      'Familiar streaming-style layout with big cover art, quick Lyrics button, and docked controls.',
    'pocket' =>
      'Clean mobile-first layout with bold cover art, crisp typography, and quick layout buttons.',
    'deck' =>
      'Audiophile desktop deck with library sidebar, overlaid artwork, spectrum visualizer, and queue.',
    'foobar_studio' =>
      'Multi-pane studio grid with cover, queue, lyrics, specs, and visualizer.',
    'lyrics_focus' =>
      'Lyrics-first modular layout with compact controls and artwork.',
    'audio_engineer' =>
      'Visualizer, equalizer, and audio specs front and center.',
    'minimal' =>
      'Clean modular artwork and transport controls without extra panels.',
    'custom' => 'Your custom modular player layout from the layout editor.',
    _ => 'Large centered artwork with spacious immersive playback controls.',
  };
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
    this.zIndex = 0,
    this.normX,
    this.normY,
    this.normW,
    this.normH,
    this.config = const <String, dynamic>{},
  });

  final String id;
  final WorkspaceModuleType type;
  final int col;
  final int row;
  final int colSpan;
  final int rowSpan;

  /// Layering order on the canvas stack (higher renders in front of lower).
  final int zIndex;

  /// Optional normalized relative coordinates (`0.0..1.0`) for sub-grid
  /// precision across editor snap densities (`1×`..`4×`). When `null`,
  /// positioning falls back seamlessly to `col / bucket.cols`, etc.
  final double? normX;
  final double? normY;
  final double? normW;
  final double? normH;

  bool get hasNormRect =>
      normX != null && normY != null && normW != null && normH != null;

  double effectiveNormX(WorkspaceAspectBucket bucket) =>
      (normX ?? (col / bucket.cols)).clamp(0.0, 1.0).toDouble();
  double effectiveNormY(WorkspaceAspectBucket bucket) =>
      (normY ?? (row / bucket.rows)).clamp(0.0, 1.0).toDouble();
  double effectiveNormW(WorkspaceAspectBucket bucket) =>
      (normW ?? (colSpan / bucket.cols)).clamp(0.02, 1.0).toDouble();
  double effectiveNormH(WorkspaceAspectBucket bucket) =>
      (normH ?? (rowSpan / bucket.rows)).clamp(0.02, 1.0).toDouble();

  /// Optional per-tile customization map (background style, custom color,
  /// border visibility, title display mode, lyrics-only mode, bleed, opacity,
  /// corner radius override, visualizer settings, etc.).
  final Map<String, dynamic> config;

  String get backgroundStyle =>
      (config['bgStyle'] is String ? config['bgStyle'] as String : 'default');
  String? get customBgHex =>
      config['bgColor'] is String && (config['bgColor'] as String).isNotEmpty
      ? config['bgColor'] as String
      : null;
  bool get showBorder => config['showBorder'] != false;
  bool get showHeader => config['showHeader'] != false;
  bool get bleed => config['bleed'] == true;
  double get tileOpacity {
    final raw = config['opacity'];
    if (raw is num && raw.isFinite) {
      return raw.toDouble().clamp(0.05, 1.0);
    }
    return 1.0;
  }

  double? get tileRadiusOverride {
    final raw = config['radius'];
    if (raw is num && raw.isFinite) {
      return raw.toDouble().clamp(0.0, WorkspaceStyleConfig.maxTileRadius);
    }
    return null;
  }

  bool get elevatedShadow => config['shadow'] == true;
  VisualizerConfig get visualizerConfig => VisualizerConfig.fromMap(config);
  String get titleStyle =>
      (config['titleStyle'] is String ? config['titleStyle'] as String : 'below');
  bool get lyricsOnly => config['lyricsOnly'] == true;
  String get lyricsStyle {
    final raw = config['lyricsStyle'];
    if (raw is String &&
        (raw == 'scrolling' || raw == 'spotlight' || raw == 'caption')) {
      return raw;
    }
    return 'scrolling';
  }

  String get lyricsAlign {
    final raw = config['lyricsAlign'];
    if (raw is String &&
        (raw == 'left' || raw == 'center' || raw == 'right')) {
      return raw;
    }
    return 'left';
  }

  bool get karaoke =>
      config['karaoke'] is bool ? config['karaoke'] as bool : true;

  double get lyricsScale {
    final raw = config['lyricsScale'];
    if (raw is num && raw.isFinite) {
      return raw.toDouble().clamp(0.7, 1.5);
    }
    return 1.0;
  }

  bool get lyricsEdgeFade => config['lyricsEdgeFade'] is bool
      ? config['lyricsEdgeFade'] as bool
      : true;

  String get lyricsTapAction {
    final raw = config['lyricsTapAction'];
    if (raw is String && (raw == 'seek' || raw == 'open_lyrics')) {
      return raw;
    }
    return 'seek';
  }

  String? get lyricsTapTarget {
    final raw = config['lyricsTapTarget'];
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    return null;
  }
  bool get compactControls => config['compactControls'] == true;
  bool get compactRows => config['compactRows'] == true;
  String get targetLayoutId =>
      config['targetLayout'] is String &&
          (config['targetLayout'] as String).trim().isNotEmpty
      ? (config['targetLayout'] as String).trim()
      : 'lyrics_focus';
  String get buttonLabel =>
      config['buttonLabel'] is String ? (config['buttonLabel'] as String).trim() : '';
  String get buttonIcon =>
      config['buttonIcon'] is String &&
          (config['buttonIcon'] as String).trim().isNotEmpty
      ? (config['buttonIcon'] as String).trim()
      : 'layers';
  int get backSteps {
    final raw = config['backSteps'];
    if (raw is int) return raw.clamp(0, 10);
    if (raw is num) return raw.round().clamp(0, 10);
    return 1;
  }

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

    double? safeNormX = normX;
    double? safeNormY = normY;
    double? safeNormW = normW;
    double? safeNormH = normH;
    if (safeNormX != null &&
        safeNormY != null &&
        safeNormW != null &&
        safeNormH != null) {
      safeNormW = safeNormW.clamp(0.02, 1.0).toDouble();
      safeNormH = safeNormH.clamp(0.02, 1.0).toDouble();
      safeNormX = safeNormX.clamp(0.0, 1.0 - safeNormW).toDouble();
      safeNormY = safeNormY.clamp(0.0, 1.0 - safeNormH).toDouble();
    } else {
      safeNormX = null;
      safeNormY = null;
      safeNormW = null;
      safeNormH = null;
    }

    return WorkspaceTile(
      id: id,
      type: type,
      col: safeCol,
      row: safeRow,
      colSpan: safeColSpan,
      rowSpan: safeRowSpan,
      zIndex: zIndex,
      normX: safeNormX,
      normY: safeNormY,
      normW: safeNormW,
      normH: safeNormH,
      config: config,
    );
  }

  /// Snaps a normalized rectangle ([x], [y], [w], [h]) to the editor grid
  /// defined by [bucket] × [gridScale] (`1..4`), storing exact `normX/Y/W/H`
  /// alongside backward-compatible integer `col/row/colSpan/rowSpan`.
  WorkspaceTile withSnappedNormRect({
    required double x,
    required double y,
    required double w,
    required double h,
    required WorkspaceAspectBucket bucket,
    required int gridScale,
  }) {
    final scale = gridScale.clamp(1, 4);
    final snapCols = bucket.cols * scale;
    final snapRows = bucket.rows * scale;
    final minSubW = scale == 1 ? type.minColSpan : 1;
    final minSubH = scale == 1 ? type.minRowSpan : 1;

    final snappedSubW = (w * snapCols).round().clamp(minSubW, snapCols);
    final snappedSubH = (h * snapRows).round().clamp(minSubH, snapRows);
    final snappedSubX = (x * snapCols).round().clamp(0, snapCols - snappedSubW);
    final snappedSubY = (y * snapRows).round().clamp(0, snapRows - snappedSubH);

    final nextNormX = snappedSubX / snapCols;
    final nextNormY = snappedSubY / snapRows;
    final nextNormW = snappedSubW / snapCols;
    final nextNormH = snappedSubH / snapRows;

    final intColSpan = (nextNormW * bucket.cols).round().clamp(
      type.minColSpan.clamp(1, bucket.cols),
      bucket.cols,
    );
    final intRowSpan = (nextNormH * bucket.rows).round().clamp(
      type.minRowSpan.clamp(1, bucket.rows),
      bucket.rows,
    );
    final intCol = (nextNormX * bucket.cols).round().clamp(
      0,
      bucket.cols - intColSpan,
    );
    final intRow = (nextNormY * bucket.rows).round().clamp(
      0,
      bucket.rows - intRowSpan,
    );

    return WorkspaceTile(
      id: id,
      type: type,
      col: intCol,
      row: intRow,
      colSpan: intColSpan,
      rowSpan: intRowSpan,
      zIndex: zIndex,
      normX: double.parse(nextNormX.toStringAsFixed(5)),
      normY: double.parse(nextNormY.toStringAsFixed(5)),
      normW: double.parse(nextNormW.toStringAsFixed(5)),
      normH: double.parse(nextNormH.toStringAsFixed(5)),
      config: config,
    ).clamped(cols: bucket.cols, rows: bucket.rows);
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
    int? zIndex,
    double? normX,
    double? normY,
    double? normW,
    double? normH,
    bool clearNormRect = false,
    Map<String, dynamic>? config,
  }) => WorkspaceTile(
    id: id ?? this.id,
    type: type ?? this.type,
    col: col ?? this.col,
    row: row ?? this.row,
    colSpan: colSpan ?? this.colSpan,
    rowSpan: rowSpan ?? this.rowSpan,
    zIndex: zIndex ?? this.zIndex,
    normX: clearNormRect ? null : (normX ?? this.normX),
    normY: clearNormRect ? null : (normY ?? this.normY),
    normW: clearNormRect ? null : (normW ?? this.normW),
    normH: clearNormRect ? null : (normH ?? this.normH),
    config: config ?? this.config,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type.name,
    'col': col,
    'row': row,
    'colSpan': colSpan,
    'rowSpan': rowSpan,
    if (zIndex != 0) 'zIndex': zIndex,
    if (hasNormRect) ...<String, dynamic>{
      'normX': double.parse(normX!.toStringAsFixed(5)),
      'normY': double.parse(normY!.toStringAsFixed(5)),
      'normW': double.parse(normW!.toStringAsFixed(5)),
      'normH': double.parse(normH!.toStringAsFixed(5)),
    },
    if (config.isNotEmpty) 'config': config,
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
    final zIndex = _asInt(json['zIndex']) ?? 0;
    if (col == null || row == null) return null;
    final normX = _asDouble(json['normX']);
    final normY = _asDouble(json['normY']);
    final normW = _asDouble(json['normW']);
    final normH = _asDouble(json['normH']);
    final rawConfig = json['config'];
    final parsedConfig = rawConfig is Map<String, dynamic>
        ? Map<String, dynamic>.unmodifiable(rawConfig)
        : const <String, dynamic>{};
    return WorkspaceTile(
      id: id,
      type: type,
      col: col,
      row: row,
      colSpan: colSpan,
      rowSpan: rowSpan,
      zIndex: zIndex,
      normX: normX,
      normY: normY,
      normW: normW,
      normH: normH,
      config: parsedConfig,
    ).clamped(cols: cols, rows: rows);
  }

  static int? _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static double? _asDouble(Object? raw) {
    if (raw is double && raw.isFinite) return raw;
    if (raw is num && raw.isFinite) return raw.toDouble();
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return null;
  }

  static bool _optDoubleEq(double? a, double? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return (a - b).abs() < 0.0001;
  }

  static int _optDoubleHash(double? v) => v == null ? 0 : (v * 10000).round();

  static bool _configEquals(Map<String, dynamic> a, Map<String, dynamic> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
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
          other.rowSpan == rowSpan &&
          other.zIndex == zIndex &&
          _optDoubleEq(other.normX, normX) &&
          _optDoubleEq(other.normY, normY) &&
          _optDoubleEq(other.normW, normW) &&
          _optDoubleEq(other.normH, normH) &&
          _configEquals(other.config, config);

  @override
  int get hashCode => Object.hash(
    id,
    type,
    col,
    row,
    colSpan,
    rowSpan,
    zIndex,
    _optDoubleHash(normX),
    _optDoubleHash(normY),
    _optDoubleHash(normW),
    _optDoubleHash(normH),
    Object.hashAllUnordered(
      config.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}

/// Normalizes a default preset's tile list so every tile inherits the preset's
/// transparent surface mode cleanly and renders borderless.
List<WorkspaceTile> _transparentBorderlessTiles(List<WorkspaceTile> tiles) {
  return List<WorkspaceTile>.unmodifiable(
    tiles.map((tile) {
      final nextCfg = Map<String, dynamic>.of(tile.config)
        ..remove('bgStyle')
        ..['showBorder'] = false;
      return tile.copyWith(
        config: Map<String, dynamic>.unmodifiable(nextCfg),
      );
    }),
  );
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
      return _transparentBorderlessTiles(_portraitPreset(effectivePreset));
    case WorkspaceAspectBucket.landscape:
      return _transparentBorderlessTiles(_landscapePreset(effectivePreset));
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
          id: 'p_lyrics_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 9,
          colSpan: 6,
          rowSpan: 3,
          zIndex: -1,
          config: <String, dynamic>{
            'bleed': true,
            'opacity': 0.4,
            'style': kVisualizerStyleArea,
            'barCount': 48,
            'smoothing': 0.72,
            'reflection': false,
            'showHeader': false,
          },
        ),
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
          rowSpan: 9,
          zIndex: 1,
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
          config: <String, dynamic>{
            'style': kVisualizerStyleLed,
            'barCount': 64,
            'colorMode': kVisualizerColorModeHeat,
            'peakHold': true,
            'reflection': true,
          },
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
          id: 'p_min_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 8,
          colSpan: 6,
          rowSpan: 4,
          zIndex: -1,
          config: <String, dynamic>{
            'bleed': true,
            'opacity': 0.45,
            'style': kVisualizerStyleLine,
            'barCount': 64,
            'smoothing': 0.75,
            'reflection': false,
            'showHeader': false,
          },
        ),
        WorkspaceTile(
          id: 'p_min_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'p_min_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 6,
          rowSpan: 3,
          zIndex: 1,
        ),
        WorkspaceTile(
          id: 'p_min_queue',
          type: WorkspaceModuleType.queue,
          col: 0,
          row: 9,
          colSpan: 6,
          rowSpan: 3,
          zIndex: 1,
        ),
      ];
    case WorkspacePreset.streamline:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_stream_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 6,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'p_stream_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 6,
          rowSpan: 3,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'p_stream_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 9,
          colSpan: 3,
          rowSpan: 1,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'showBorder': false,
            'targetLayout': 'lyrics_focus',
            'buttonIcon': 'mic',
            'buttonLabel': 'Lyrics',
          },
        ),
        WorkspaceTile(
          id: 'p_stream_btn_audio',
          type: WorkspaceModuleType.layoutSwitch,
          col: 3,
          row: 9,
          colSpan: 3,
          rowSpan: 1,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'showBorder': false,
            'targetLayout': 'audio_engineer',
            'buttonIcon': 'sliders',
            'buttonLabel': 'Audio',
          },
        ),
        WorkspaceTile(
          id: 'p_stream_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 10,
          colSpan: 6,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
      ];
    case WorkspacePreset.pocket:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_pocket_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 7,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'p_pocket_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 7,
          colSpan: 6,
          rowSpan: 3,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'p_pocket_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 10,
          colSpan: 3,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'showBorder': false,
            'targetLayout': 'lyrics_focus',
            'buttonIcon': 'mic',
            'buttonLabel': 'Lyrics',
          },
        ),
        WorkspaceTile(
          id: 'p_pocket_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 3,
          row: 10,
          colSpan: 3,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'showBorder': false,
          },
        ),
      ];
    case WorkspacePreset.deck:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_deck_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 4,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
            'titleStyle': 'overlay',
          },
        ),
        WorkspaceTile(
          id: 'p_deck_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 4,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_deck_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_deck_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 8,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_deck_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 10,
          colSpan: 3,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'targetLayout': 'lyrics_focus',
            'buttonIcon': 'mic',
            'buttonLabel': 'Lyrics',
          },
        ),
        WorkspaceTile(
          id: 'p_deck_btn_eq',
          type: WorkspaceModuleType.layoutSwitch,
          col: 3,
          row: 10,
          colSpan: 3,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'targetLayout': 'audio_engineer',
            'buttonIcon': 'sliders',
            'buttonLabel': 'EQ',
          },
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
          id: 'l_lyrics_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 5,
          colSpan: 12,
          rowSpan: 3,
          zIndex: -1,
          config: <String, dynamic>{
            'bleed': true,
            'opacity': 0.4,
            'style': kVisualizerStyleArea,
            'barCount': 64,
            'smoothing': 0.72,
            'reflection': false,
            'showHeader': false,
          },
        ),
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
          zIndex: 1,
        ),
        WorkspaceTile(
          id: 'l_lyrics_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
          zIndex: 1,
        ),
        WorkspaceTile(
          id: 'l_lyrics_main',
          type: WorkspaceModuleType.lyrics,
          col: 4,
          row: 0,
          colSpan: 8,
          rowSpan: 8,
          zIndex: 1,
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
          config: <String, dynamic>{
            'style': kVisualizerStyleLed,
            'barCount': 64,
            'colorMode': kVisualizerColorModeHeat,
            'peakHold': true,
            'reflection': true,
          },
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
          id: 'l_min_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 5,
          colSpan: 12,
          rowSpan: 3,
          zIndex: -1,
          config: <String, dynamic>{
            'bleed': true,
            'opacity': 0.45,
            'style': kVisualizerStyleLine,
            'barCount': 64,
            'smoothing': 0.75,
            'reflection': false,
            'showHeader': false,
          },
        ),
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
          zIndex: 1,
        ),
        WorkspaceTile(
          id: 'l_min_queue',
          type: WorkspaceModuleType.queue,
          col: 7,
          row: 0,
          colSpan: 5,
          rowSpan: 8,
          zIndex: 1,
        ),
      ];
    case WorkspacePreset.streamline:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_stream_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 7,
          rowSpan: 6,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'l_stream_queue',
          type: WorkspaceModuleType.queue,
          col: 7,
          row: 0,
          colSpan: 5,
          rowSpan: 6,
          config: <String, dynamic>{'bgStyle': 'translucent'},
        ),
        WorkspaceTile(
          id: 'l_stream_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 10,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_stream_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 10,
          row: 6,
          colSpan: 2,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'targetLayout': 'lyrics_focus',
            'buttonIcon': 'mic',
            'buttonLabel': 'Lyrics',
          },
        ),
      ];
    case WorkspacePreset.pocket:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_pocket_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 5,
          rowSpan: 5,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'l_pocket_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 5,
          colSpan: 5,
          rowSpan: 3,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'l_pocket_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 5,
          row: 0,
          colSpan: 7,
          rowSpan: 6,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'lyricsOnly': true,
          },
        ),
        WorkspaceTile(
          id: 'l_pocket_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 5,
          row: 6,
          colSpan: 5,
          rowSpan: 2,
          config: <String, dynamic>{'bgStyle': 'translucent'},
        ),
        WorkspaceTile(
          id: 'l_pocket_btn_eq',
          type: WorkspaceModuleType.layoutSwitch,
          col: 10,
          row: 6,
          colSpan: 2,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'targetLayout': 'audio_engineer',
            'buttonIcon': 'sliders',
            'buttonLabel': 'Audio',
          },
        ),
      ];
    case WorkspacePreset.deck:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_deck_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'l_deck_artwork',
          type: WorkspaceModuleType.artwork,
          col: 3,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
          config: <String, dynamic>{'titleStyle': 'overlay'},
        ),
        WorkspaceTile(
          id: 'l_deck_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_deck_vis',
          type: WorkspaceModuleType.visualizer,
          col: 3,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
          config: <String, dynamic>{
            'style': kVisualizerStyleMirrored,
            'barCount': 48,
            'reflection': false,
            'showHeader': false,
          },
        ),
        WorkspaceTile(
          id: 'l_deck_queue',
          type: WorkspaceModuleType.queue,
          col: 7,
          row: 0,
          colSpan: 5,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'l_deck_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 7,
          row: 5,
          colSpan: 5,
          rowSpan: 3,
        ),
      ];
  }
}

bool _presetAllowsOverlap(WorkspacePreset preset) =>
    preset == WorkspacePreset.minimal || preset == WorkspacePreset.lyricsFocus;

Map<WorkspaceAspectBucket, WorkspaceBucketLayout> _blankStarterBuckets() {
  return Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
    <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      WorkspaceAspectBucket.portrait: const WorkspaceBucketLayout(
        preset: WorkspacePreset.custom,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'p_starter_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            config: <String, dynamic>{'showBorder': false},
          ),
          WorkspaceTile(
            id: 'p_starter_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 3,
            config: <String, dynamic>{'showBorder': false},
          ),
        ],
      ),
      WorkspaceAspectBucket.landscape: const WorkspaceBucketLayout(
        preset: WorkspacePreset.custom,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'l_starter_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 8,
            config: <String, dynamic>{'showBorder': false},
          ),
          WorkspaceTile(
            id: 'l_starter_transport',
            type: WorkspaceModuleType.transport,
            col: 6,
            row: 2,
            colSpan: 6,
            rowSpan: 4,
            config: <String, dynamic>{'showBorder': false},
          ),
        ],
      ),
    },
  );
}

SavedPlayerLayoutPreset _seededPreset({
  required String id,
  required String name,
  required WorkspaceStyleConfig style,
  required WorkspaceBucketLayout landscape,
  required WorkspaceBucketLayout portrait,
}) => SavedPlayerLayoutPreset(
  id: id,
  name: name,
  style: style,
  layoutsByBucket:
      Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        <WorkspaceAspectBucket, WorkspaceBucketLayout>{
          WorkspaceAspectBucket.landscape: landscape,
          WorkspaceAspectBucket.portrait: portrait,
        },
      ),
);

WorkspaceBucketLayout _seededBucket({
  required List<WorkspaceTile> tiles,
  bool allowOverlap = true,
  int gridScale = 2,
}) => WorkspaceBucketLayout(
  preset: WorkspacePreset.custom,
  tiles: List<WorkspaceTile>.unmodifiable(tiles),
  allowOverlap: allowOverlap,
  gridScale: gridScale,
);

/// Returns the pre-installed starter layouts seeded as ordinary editable
/// [SavedPlayerLayoutPreset]s with stable `saved:preset_*` IDs across
/// landscape and portrait buckets, including shared `_Lyrics`/`_Queue`
/// sub-layouts and bespoke per-preset sub-layouts.
List<SavedPlayerLayoutPreset> defaultSeededPlayerLayoutPresets() {
  return List<SavedPlayerLayoutPreset>.unmodifiable(<SavedPlayerLayoutPreset>[
    _seededPreset(
      id: 'saved:preset_immersive',
      name: 'Lumina',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        bgScrim: 0.36,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 24,
        tileGap: 16,
        tileRadius: 18,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'lumina_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.03,
            normY: 0.05,
            normW: 0.41,
            normH: 0.66,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'artFit': 'contain',
              'radius': 16,
            },
          ),
          WorkspaceTile(
            id: 'lumina_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.03,
            normY: 0.7,
            normW: 0.41,
            normH: 0.24,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'lumina_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 5,
            row: 0,
            colSpan: 7,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.48,
            normY: 0.03,
            normW: 0.49,
            normH: 0.87,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'lumina_l_to_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.855,
            normY: 0.915,
            normW: 0.125,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.82,
              'radius': 20,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Up Next',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'lumina_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.01,
            normY: 0.03,
            normW: 0.98,
            normH: 0.56,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'artFit': 'contain',
              'radius': 16,
            },
          ),
          WorkspaceTile(
            id: 'lumina_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 4,
            zIndex: 2,
            normX: 0.01,
            normY: 0.59,
            normW: 0.98,
            normH: 0.28,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'lumina_p_to_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.08,
            normY: 0.905,
            normW: 0.38,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.78,
              'radius': 20,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'lumina_p_to_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.54,
            normY: 0.905,
            normW: 0.38,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.78,
              'radius': 20,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Up Next',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_classic_immersive',
      name: 'Immersive',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        bgScrim: 0.36,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        foregroundMode: WorkspaceForegroundMode.auto,
        canvasPadding: 20,
        tileGap: 14,
        tileRadius: 18,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'classic_immersive_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 8,
            zIndex: 1,
            normX: 0.02,
            normY: 0.04,
            normW: 0.48,
            normH: 0.92,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'artFit': 'contain',
              'shadow': true,
            },
          ),
          WorkspaceTile(
            id: 'classic_immersive_l_transport',
            type: WorkspaceModuleType.transport,
            col: 6,
            row: 2,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 2,
            normX: 0.54,
            normY: 0.28,
            normW: 0.42,
            normH: 0.34,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'classic_immersive_l_to_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 7,
            row: 6,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.58,
            normY: 0.67,
            normW: 0.16,
            normH: 0.075,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#16FFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'classic_immersive_l_to_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 9,
            row: 6,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.76,
            normY: 0.67,
            normW: 0.16,
            normH: 0.075,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#16FFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'classic_immersive_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.03,
            normY: 0.03,
            normW: 0.94,
            normH: 0.56,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'artFit': 'contain',
              'shadow': true,
            },
          ),
          WorkspaceTile(
            id: 'classic_immersive_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 2,
            normX: 0.03,
            normY: 0.61,
            normW: 0.94,
            normH: 0.25,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'classic_immersive_p_to_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.06,
            normY: 0.89,
            normW: 0.41,
            normH: 0.064,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#16FFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'classic_immersive_p_to_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.53,
            normY: 0.89,
            normW: 0.41,
            normH: 0.064,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#16FFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_lyrics_focus',
      name: 'Spectrum',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 16,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'spectrum_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 12,
            rowSpan: 3,
            normX: 0.0,
            normY: 0.62,
            normW: 1.0,
            normH: 0.38,
            config: const <String, dynamic>{
              'bleed': true,
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.44,
              'style': 'bars',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.85,
              'smoothing': 0.55,
              'barGap': 2.0,
              'peakHold': true,
              'reflection': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 5,
            zIndex: 10,
            normX: 0.02,
            normY: 0.01,
            normW: 0.43,
            normH: 0.59,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'shadow': true,
              'radius': 14,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 5,
            rowSpan: 3,
            zIndex: 12,
            normX: 0.02,
            normY: 0.64,
            normW: 0.43,
            normH: 0.31,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 6,
            row: 0,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 10,
            normX: 0.49,
            normY: 0.06,
            normW: 0.49,
            normH: 0.58,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_l_to_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.85,
            normY: 0.88,
            normW: 0.125,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_spectrum_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'spectrum_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.69,
            normW: 1.0,
            normH: 0.31,
            config: const <String, dynamic>{
              'bleed': true,
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.42,
              'style': 'bars',
              'colorMode': 'accent',
              'barCount': 48,
              'sensitivity': 0.85,
              'smoothing': 0.55,
              'barGap': 2.0,
              'peakHold': true,
              'reflection': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 10,
            normX: 0.02,
            normY: 0.02,
            normW: 0.96,
            normH: 0.53,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'shadow': true,
              'radius': 16,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 12,
            normX: 0.02,
            normY: 0.56,
            normW: 0.96,
            normH: 0.27,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_p_to_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.08,
            normY: 0.895,
            normW: 0.4,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_spectrum_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'spectrum_p_to_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.52,
            normY: 0.895,
            normW: 0.4,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_spectrum_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_minimal',
      name: 'Wave',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.38,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 14,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'wave_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 3,
            colSpan: 12,
            rowSpan: 5,
            normX: 0.0,
            normY: 0.44,
            normW: 1.0,
            normH: 0.56,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'opacity': 0.35,
              'style': 'area',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.78,
              'smoothing': 0.75,
              'peakHold': false,
              'reflection': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_l_art',
            type: WorkspaceModuleType.artwork,
            col: 3,
            row: 0,
            colSpan: 6,
            rowSpan: 4,
            zIndex: 10,
            normX: 0.24,
            normY: 0.02,
            normW: 0.52,
            normH: 0.52,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'wave_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 2,
            row: 4,
            colSpan: 8,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.18,
            normY: 0.555,
            normW: 0.64,
            normH: 0.175,
            config: const <String, dynamic>{
              'lyricsStyle': 'spotlight',
              'lyricsAlign': 'center',
              'lyricsScale': 0.92,
              'lyricsTapAction': 'open_lyrics',
              'lyricsTapTarget': 'saved:preset_wave_lyrics',
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_l_transport',
            type: WorkspaceModuleType.transport,
            col: 3,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.27,
            normY: 0.745,
            normW: 0.46,
            normH: 0.21,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 1,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.795,
            normY: 0.89,
            normW: 0.09,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': 'saved:preset_wave_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'wave_l_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 11,
            row: 7,
            colSpan: 1,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.895,
            normY: 0.89,
            normW: 0.09,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': 'saved:preset_wave_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'wave_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 5,
            normX: 0.0,
            normY: 0.56,
            normW: 1.0,
            normH: 0.44,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'opacity': 0.35,
              'style': 'area',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.78,
              'smoothing': 0.75,
              'peakHold': false,
              'reflection': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 10,
            normX: 0.0,
            normY: 0.01,
            normW: 1.0,
            normH: 0.48,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'wave_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.04,
            normY: 0.505,
            normW: 0.92,
            normH: 0.155,
            config: const <String, dynamic>{
              'lyricsStyle': 'spotlight',
              'lyricsAlign': 'center',
              'lyricsScale': 0.92,
              'lyricsTapAction': 'open_lyrics',
              'lyricsTapTarget': 'saved:preset_wave_lyrics',
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 10,
            normX: 0.02,
            normY: 0.675,
            normW: 0.96,
            normH: 0.2,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.06,
            normY: 0.895,
            normW: 0.41,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_wave_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'wave_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.53,
            normY: 0.895,
            normW: 0.41,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_wave_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_docked_specs',
      name: 'Hi-Res',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.76,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 20,
        tileGap: 10,
        tileRadius: 14,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'hires_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.02,
            normY: 0.02,
            normW: 0.46,
            normH: 0.745,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'bgStyle': 'transparent',
              'showBorder': false,
              'shadow': true,
              'radius': 12,
            },
          ),
          WorkspaceTile(
            id: 'hires_l_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 6,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.515,
            normY: 0.02,
            normW: 0.46,
            normH: 0.072,
            config: const <String, dynamic>{
              'compactRows': true,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 6,
            row: 1,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.515,
            normY: 0.1,
            normW: 0.46,
            normH: 0.105,
            config: const <String, dynamic>{
              'style': 'line',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 1.1,
              'smoothing': 0.65,
              'barGap': 2,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.75,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 6,
            row: 2,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.515,
            normY: 0.22,
            normW: 0.222,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 10,
            },
          ),
          WorkspaceTile(
            id: 'hires_l_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 9,
            row: 2,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.753,
            normY: 0.22,
            normW: 0.222,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_queue',
              'buttonLabel': 'Up Next',
              'buttonIcon': 'list',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 10,
            },
          ),
          WorkspaceTile(
            id: 'hires_l_queue',
            type: WorkspaceModuleType.queue,
            col: 6,
            row: 3,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 1,
            normX: 0.515,
            normY: 0.305,
            normW: 0.46,
            normH: 0.47,
            config: const <String, dynamic>{
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 12,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.79,
            normW: 0.955,
            normH: 0.195,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'hires_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.01,
            normY: 0.005,
            normW: 0.98,
            normH: 0.545,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'bgStyle': 'transparent',
              'showBorder': false,
              'shadow': true,
              'radius': 14,
            },
          ),
          WorkspaceTile(
            id: 'hires_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.558,
            normW: 0.98,
            normH: 0.075,
            config: const <String, dynamic>{
              'style': 'line',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 1.1,
              'smoothing': 0.65,
              'barGap': 2,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.75,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_p_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.638,
            normW: 0.98,
            normH: 0.058,
            config: const <String, dynamic>{
              'compactRows': true,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 2,
            normX: 0.01,
            normY: 0.705,
            normW: 0.98,
            normH: 0.19,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.01,
            normY: 0.912,
            normW: 0.472,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 12,
            },
          ),
          WorkspaceTile(
            id: 'hires_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.518,
            normY: 0.912,
            normW: 0.472,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 12,
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_pocket',
      name: 'Aura',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        bgScrim: 0.42,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 14,
        tileGap: 8,
        tileRadius: 18,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'aura_l_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 5,
            zIndex: 1,
            normX: 0.02,
            normY: 0.03,
            normW: 0.44,
            normH: 0.6,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'aura_l_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 5,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.64,
            normW: 0.44,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactRows': true,
            },
          ),
          WorkspaceTile(
            id: 'aura_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 3,
            normX: 0.02,
            normY: 0.72,
            normW: 0.44,
            normH: 0.22,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'aura_l_queue',
            type: WorkspaceModuleType.queue,
            col: 6,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.49,
            normY: 0.03,
            normW: 0.49,
            normH: 0.85,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': true,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'aura_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 4,
            normX: 0.81,
            normY: 0.91,
            normW: 0.17,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonIcon': 'mic',
              'buttonLabel': 'Lyrics',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'aura_p_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.02,
            normY: 0.02,
            normW: 0.96,
            normH: 0.54,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'aura_p_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.565,
            normW: 0.96,
            normH: 0.055,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactRows': true,
            },
          ),
          WorkspaceTile(
            id: 'aura_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 3,
            normX: 0.02,
            normY: 0.65,
            normW: 0.96,
            normH: 0.19,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'aura_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 4,
            normX: 0.05,
            normY: 0.91,
            normW: 0.43,
            normH: 0.058,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonIcon': 'mic',
              'buttonLabel': 'Lyrics',
            },
          ),
          WorkspaceTile(
            id: 'aura_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 4,
            normX: 0.52,
            normY: 0.91,
            normW: 0.43,
            normH: 0.058,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'radius': 24,
              'targetLayout': 'saved:preset_queue_view',
              'buttonIcon': 'list',
              'buttonLabel': 'Queue',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_deck',
      name: 'Prism',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 10,
        tileGap: 8,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'prism_l_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 8,
            zIndex: 5,
            normX: 0.0,
            normY: 0.0,
            normW: 0.46,
            normH: 1.0,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'titleStyle': 'overlay',
            },
          ),
          WorkspaceTile(
            id: 'prism_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 6,
            row: 0,
            colSpan: 6,
            rowSpan: 4,
            zIndex: 4,
            normX: 0.48,
            normY: 0.06,
            normW: 0.5,
            normH: 0.415,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_l_visualizer',
            type: WorkspaceModuleType.visualizer,
            col: 6,
            row: 4,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.48,
            normY: 0.545,
            normW: 0.5,
            normH: 0.11,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'style': 'mirrored',
              'colorMode': 'accent',
              'barCount': 56,
              'barGap': 2,
              'sensitivity': 1.15,
              'smoothing': 0.72,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.55,
            },
          ),
          WorkspaceTile(
            id: 'prism_l_transport',
            type: WorkspaceModuleType.transport,
            col: 6,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.48,
            normY: 0.675,
            normW: 0.5,
            normH: 0.21,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'prism_l_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 9,
            row: 7,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 12,
            normX: 0.64,
            normY: 0.905,
            normW: 0.18,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'prism_p_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 5,
            zIndex: 5,
            normX: 0.0,
            normY: 0.0,
            normW: 1.0,
            normH: 0.475,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'titleStyle': 'overlay',
            },
          ),
          WorkspaceTile(
            id: 'prism_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 5,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.04,
            normY: 0.482,
            normW: 0.92,
            normH: 0.055,
            config: const <String, dynamic>{
              'lyricsStyle': 'caption',
              'lyricsAlign': 'center',
              'lyricsScale': 0.95,
              'lyricsTapAction': 'open_lyrics',
              'lyricsTapTarget': 'saved:preset_prism_lyrics',
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'prism_p_visualizer',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.542,
            normW: 1.0,
            normH: 0.105,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'style': 'mirrored',
              'colorMode': 'accent',
              'barCount': 48,
              'barGap': 2,
              'sensitivity': 1.15,
              'smoothing': 0.72,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.55,
            },
          ),
          WorkspaceTile(
            id: 'prism_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 10,
            normX: 0.03,
            normY: 0.655,
            normW: 0.94,
            normH: 0.245,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'prism_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 10,
            normX: 0.06,
            normY: 0.915,
            normW: 0.42,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'prism_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 10,
            normX: 0.52,
            normY: 0.915,
            normW: 0.42,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_streamline',
      name: 'Stage',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.65,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 20,
        tileGap: 10,
        tileRadius: 14,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'stage_l_art_main',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 7,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.0,
            normY: 0.0,
            normW: 0.56,
            normH: 0.82,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'titleStyle': 'below',
              'artFit': 'contain',
            },
          ),
          WorkspaceTile(
            id: 'stage_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 0,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.855,
            normY: 0.015,
            normW: 0.145,
            normH: 0.058,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#18FFFFFF',
              'showBorder': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'stage_l_queue_main',
            type: WorkspaceModuleType.queue,
            col: 7,
            row: 1,
            colSpan: 5,
            rowSpan: 5,
            zIndex: 1,
            normX: 0.59,
            normY: 0.085,
            normW: 0.41,
            normH: 0.735,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': true,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'stage_l_transport_main',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 12,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.835,
            normW: 1.0,
            normH: 0.165,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'stage_p_art_main',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 8,
            zIndex: 1,
            normX: 0.0,
            normY: 0.03,
            normW: 1.0,
            normH: 0.62,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'titleStyle': 'below',
              'artFit': 'contain',
            },
          ),
          WorkspaceTile(
            id: 'stage_p_transport_main',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.675,
            normW: 1.0,
            normH: 0.17,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'stage_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.0,
            normY: 0.898,
            normW: 0.482,
            normH: 0.066,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#16FFFFFF',
              'showBorder': false,
              'radius': 24,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Up Next',
              'buttonIcon': 'list',
            },
          ),
          WorkspaceTile(
            id: 'stage_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.518,
            normY: 0.898,
            normW: 0.482,
            normH: 0.066,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#16FFFFFF',
              'showBorder': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_audio_engineer',
      name: 'Console',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.staticColor,
        bgHex: '#0B0D11',
        surfaceMode: WorkspaceSurfaceMode.staticColor,
        surfaceHex: '#14171F',
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 14,
        tileGap: 10,
        tileRadius: 10,
      ),
      landscape: _seededBucket(
        allowOverlap: false,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'console_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 3,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.0,
            normW: 0.29,
            normH: 0.44,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_l_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 4,
            colSpan: 3,
            rowSpan: 2,
            zIndex: 1,
            normX: 0.0,
            normY: 0.44,
            normW: 0.29,
            normH: 0.29,
            config: const <String, dynamic>{
              'showHeader': true,
              'compactRows': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 3,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.73,
            normW: 0.29,
            normH: 0.27,
            config: const <String, dynamic>{
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
          WorkspaceTile(
            id: 'console_l_vis',
            type: WorkspaceModuleType.visualizer,
            col: 3,
            row: 0,
            colSpan: 5,
            rowSpan: 4,
            zIndex: 3,
            normX: 0.29,
            normY: 0.0,
            normW: 0.42,
            normH: 0.48,
            config: const <String, dynamic>{
              'style': 'led',
              'colorMode': 'heat',
              'barCount': 48,
              'barGap': 2,
              'sensitivity': 1.1,
              'smoothing': 0.45,
              'peakHold': true,
              'reflection': false,
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'custom',
              'bgColor': '#080A0D',
            },
          ),
          WorkspaceTile(
            id: 'console_l_eq',
            type: WorkspaceModuleType.equalizer,
            col: 3,
            row: 4,
            colSpan: 5,
            rowSpan: 4,
            zIndex: 4,
            normX: 0.29,
            normY: 0.48,
            normW: 0.42,
            normH: 0.52,
            config: const <String, dynamic>{
              'showHeader': true,
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_l_queue',
            type: WorkspaceModuleType.queue,
            col: 8,
            row: 0,
            colSpan: 4,
            rowSpan: 7,
            zIndex: 5,
            normX: 0.71,
            normY: 0.0,
            normW: 0.29,
            normH: 0.91,
            config: const <String, dynamic>{
              'compactRows': true,
              'showHeader': true,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_l_sw_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 8,
            row: 7,
            colSpan: 4,
            rowSpan: 1,
            zIndex: 6,
            normX: 0.71,
            normY: 0.91,
            normW: 0.29,
            normH: 0.09,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_console_lyrics',
              'buttonLabel': 'Synced Lyrics',
              'buttonIcon': 'mic',
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: false,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'console_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            normX: 0.0,
            normY: 0.0,
            normW: 1.0,
            normH: 0.19,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_p_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 2,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 1,
            normX: 0.0,
            normY: 0.19,
            normW: 1.0,
            normH: 0.06,
            config: const <String, dynamic>{
              'compactRows': true,
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
          WorkspaceTile(
            id: 'console_p_vis',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 4,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.25,
            normW: 1.0,
            normH: 0.17,
            config: const <String, dynamic>{
              'style': 'led',
              'colorMode': 'heat',
              'barCount': 36,
              'barGap': 2,
              'sensitivity': 1.1,
              'smoothing': 0.45,
              'peakHold': true,
              'reflection': false,
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'custom',
              'bgColor': '#080A0D',
            },
          ),
          WorkspaceTile(
            id: 'console_p_eq',
            type: WorkspaceModuleType.equalizer,
            col: 0,
            row: 6,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 3,
            normX: 0.0,
            normY: 0.42,
            normW: 1.0,
            normH: 0.29,
            config: const <String, dynamic>{
              'showHeader': true,
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_p_sw_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 1,
            zIndex: 4,
            normX: 0.0,
            normY: 0.71,
            normW: 1.0,
            normH: 0.065,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_console_lyrics',
              'buttonLabel': 'Synced Lyrics',
              'buttonIcon': 'mic',
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
          WorkspaceTile(
            id: 'console_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 10,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 5,
            normX: 0.0,
            normY: 0.775,
            normW: 1.0,
            normH: 0.225,
            config: const <String, dynamic>{
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_foobar_studio',
      name: 'Velvet',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.55,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 16,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'velvet_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 7,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.02,
            normY: 0.01,
            normW: 0.6,
            normH: 0.75,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'velvet_l_queue',
            type: WorkspaceModuleType.queue,
            col: 8,
            row: 0,
            colSpan: 4,
            rowSpan: 5,
            zIndex: 1,
            normX: 0.64,
            normY: 0.04,
            normW: 0.34,
            normH: 0.62,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#28000000',
              'showBorder': false,
              'showHeader': false,
              'radius': 16,
              'compactRows': true,
            },
          ),
          WorkspaceTile(
            id: 'velvet_l_lyrics_btn',
            type: WorkspaceModuleType.layoutSwitch,
            col: 9,
            row: 5,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 2,
            normX: 0.74,
            normY: 0.68,
            normW: 0.14,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#1EFFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'velvet_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 12,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.78,
            normW: 0.96,
            normH: 0.21,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'velvet_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.01,
            normY: 0.005,
            normW: 0.98,
            normH: 0.58,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'velvet_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 1,
            normX: 0.02,
            normY: 0.59,
            normW: 0.96,
            normH: 0.28,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'velvet_p_lyrics_btn',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 2,
            normX: 0.05,
            normY: 0.905,
            normW: 0.42,
            normH: 0.06,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#1EFFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'velvet_p_queue_btn',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 2,
            normX: 0.53,
            normY: 0.905,
            normW: 0.42,
            normH: 0.06,
            config: const <String, dynamic>{
              'bgStyle': 'custom',
              'bgColor': '#1EFFFFFF',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_sub_lyrics',
      name: '_Lyrics',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        bgScrim: 0.4,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 24,
        tileGap: 16,
        tileRadius: 18,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'sub_lyrics_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 2,
            row: 0,
            colSpan: 8,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.16,
            normY: 0.04,
            normW: 0.68,
            normH: 0.76,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'sub_lyrics_l_transport',
            type: WorkspaceModuleType.transport,
            col: 3,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.24,
            normY: 0.83,
            normW: 0.52,
            normH: 0.15,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'sub_lyrics_l_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.855,
            normY: 0.915,
            normW: 0.125,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.82,
              'radius': 20,
              'targetLayout': kLayoutSwitchBackTarget,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'sub_lyrics_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 9,
            zIndex: 1,
            normX: 0.0,
            normY: 0.02,
            normW: 1.0,
            normH: 0.7,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'sub_lyrics_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.74,
            normW: 0.98,
            normH: 0.15,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'sub_lyrics_p_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.08,
            normY: 0.905,
            normW: 0.38,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.82,
              'radius': 20,
              'targetLayout': kLayoutSwitchBackTarget,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'sub_lyrics_p_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.54,
            normY: 0.905,
            normW: 0.38,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.78,
              'radius': 20,
              'targetLayout': 'saved:preset_queue_view',
              'buttonLabel': 'Up Next',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_queue_view',
      name: '_Queue',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        bgScrim: 0.38,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 24,
        tileGap: 16,
        tileRadius: 18,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'sub_queue_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.03,
            normY: 0.05,
            normW: 0.41,
            normH: 0.66,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'artFit': 'contain',
              'radius': 16,
            },
          ),
          WorkspaceTile(
            id: 'sub_queue_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.03,
            normY: 0.7,
            normW: 0.41,
            normH: 0.24,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'sub_queue_l_queue',
            type: WorkspaceModuleType.queue,
            col: 5,
            row: 0,
            colSpan: 7,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.48,
            normY: 0.04,
            normW: 0.49,
            normH: 0.85,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': true,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'sub_queue_l_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.855,
            normY: 0.915,
            normW: 0.125,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.82,
              'radius': 20,
              'targetLayout': kLayoutSwitchBackTarget,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'sub_queue_p_queue',
            type: WorkspaceModuleType.queue,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 9,
            zIndex: 1,
            normX: 0.0,
            normY: 0.02,
            normW: 1.0,
            normH: 0.7,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': true,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'sub_queue_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.74,
            normW: 0.98,
            normH: 0.15,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'sub_queue_p_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.08,
            normY: 0.905,
            normW: 0.38,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.78,
              'radius': 20,
              'targetLayout': 'saved:preset_sub_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'sub_queue_p_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 5,
            normX: 0.54,
            normY: 0.905,
            normW: 0.38,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'elevated',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.82,
              'radius': 20,
              'targetLayout': kLayoutSwitchBackTarget,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_console_lyrics',
      name: '_Console Lyrics',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.staticColor,
        bgHex: '#0B0D11',
        surfaceMode: WorkspaceSurfaceMode.staticColor,
        surfaceHex: '#14171F',
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 14,
        tileGap: 10,
        tileRadius: 10,
      ),
      landscape: _seededBucket(
        allowOverlap: false,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'console_lyr_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 3,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.0,
            normW: 0.29,
            normH: 0.44,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_l_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 4,
            colSpan: 3,
            rowSpan: 2,
            zIndex: 1,
            normX: 0.0,
            normY: 0.44,
            normW: 0.29,
            normH: 0.29,
            config: const <String, dynamic>{
              'showHeader': true,
              'compactRows': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 3,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.73,
            normW: 0.29,
            normH: 0.27,
            config: const <String, dynamic>{
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_l_vis',
            type: WorkspaceModuleType.visualizer,
            col: 3,
            row: 0,
            colSpan: 5,
            rowSpan: 4,
            zIndex: 3,
            normX: 0.29,
            normY: 0.0,
            normW: 0.42,
            normH: 0.48,
            config: const <String, dynamic>{
              'style': 'led',
              'colorMode': 'heat',
              'barCount': 48,
              'barGap': 2,
              'sensitivity': 1.1,
              'smoothing': 0.45,
              'peakHold': true,
              'reflection': false,
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'custom',
              'bgColor': '#080A0D',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_l_eq',
            type: WorkspaceModuleType.equalizer,
            col: 3,
            row: 4,
            colSpan: 5,
            rowSpan: 4,
            zIndex: 4,
            normX: 0.29,
            normY: 0.48,
            normW: 0.42,
            normH: 0.52,
            config: const <String, dynamic>{
              'showHeader': true,
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 8,
            row: 0,
            colSpan: 4,
            rowSpan: 7,
            zIndex: 5,
            normX: 0.71,
            normY: 0.0,
            normW: 0.29,
            normH: 0.91,
            config: const <String, dynamic>{
              'showHeader': true,
              'showBorder': true,
              'bgStyle': 'default',
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_l_sw_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 8,
            row: 7,
            colSpan: 4,
            rowSpan: 1,
            zIndex: 6,
            normX: 0.71,
            normY: 0.91,
            normW: 0.29,
            normH: 0.09,
            config: const <String, dynamic>{
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Back to Queue',
              'buttonIcon': 'list',
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: false,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'console_lyr_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            normX: 0.0,
            normY: 0.0,
            normW: 1.0,
            normH: 0.19,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'showHeader': false,
              'showBorder': true,
              'bgStyle': 'default',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 2,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 1,
            normX: 0.0,
            normY: 0.19,
            normW: 1.0,
            normH: 0.52,
            config: const <String, dynamic>{
              'showHeader': true,
              'showBorder': true,
              'bgStyle': 'default',
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_p_sw_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 1,
            zIndex: 2,
            normX: 0.0,
            normY: 0.71,
            normW: 1.0,
            normH: 0.065,
            config: const <String, dynamic>{
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Back to Studio Deck',
              'buttonIcon': 'sliders',
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
          WorkspaceTile(
            id: 'console_lyr_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 10,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 3,
            normX: 0.0,
            normY: 0.775,
            normW: 1.0,
            normH: 0.225,
            config: const <String, dynamic>{
              'compactControls': false,
              'showBorder': true,
              'bgStyle': 'solid',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_spectrum_lyrics',
      name: '_Spectrum Lyrics',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 16,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'spectrum_lyr_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 12,
            rowSpan: 3,
            normX: 0.0,
            normY: 0.64,
            normW: 1.0,
            normH: 0.36,
            config: const <String, dynamic>{
              'bleed': true,
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.4,
              'style': 'bars',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.85,
              'smoothing': 0.55,
              'barGap': 2.0,
              'peakHold': true,
              'reflection': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 2,
            row: 0,
            colSpan: 8,
            rowSpan: 6,
            zIndex: 10,
            normX: 0.26,
            normY: 0.06,
            normW: 0.5,
            normH: 0.58,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_l_transport',
            type: WorkspaceModuleType.transport,
            col: 3,
            row: 6,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 12,
            normX: 0.25,
            normY: 0.74,
            normW: 0.5,
            normH: 0.22,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_l_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.85,
            normY: 0.88,
            normW: 0.125,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'spectrum_lyr_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.69,
            normW: 1.0,
            normH: 0.31,
            config: const <String, dynamic>{
              'bleed': true,
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.38,
              'style': 'bars',
              'colorMode': 'accent',
              'barCount': 48,
              'sensitivity': 0.85,
              'smoothing': 0.55,
              'barGap': 2.0,
              'peakHold': true,
              'reflection': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 8,
            zIndex: 10,
            normX: 0.02,
            normY: 0.02,
            normW: 0.96,
            normH: 0.62,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 12,
            normX: 0.02,
            normY: 0.65,
            normW: 0.96,
            normH: 0.22,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_p_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.08,
            normY: 0.895,
            normW: 0.4,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'spectrum_lyr_p_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.52,
            normY: 0.895,
            normW: 0.4,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_spectrum_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_spectrum_queue',
      name: '_Spectrum Queue',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 16,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'spectrum_q_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 12,
            rowSpan: 3,
            normX: 0.0,
            normY: 0.62,
            normW: 1.0,
            normH: 0.38,
            config: const <String, dynamic>{
              'bleed': true,
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.42,
              'style': 'bars',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.85,
              'smoothing': 0.55,
              'barGap': 2.0,
              'peakHold': true,
              'reflection': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 5,
            zIndex: 10,
            normX: 0.02,
            normY: 0.01,
            normW: 0.43,
            normH: 0.59,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
              'shadow': true,
              'radius': 14,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 5,
            rowSpan: 3,
            zIndex: 12,
            normX: 0.02,
            normY: 0.64,
            normW: 0.43,
            normH: 0.31,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_l_queue',
            type: WorkspaceModuleType.queue,
            col: 6,
            row: 0,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 10,
            normX: 0.49,
            normY: 0.03,
            normW: 0.49,
            normH: 0.68,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_l_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.85,
            normY: 0.88,
            normW: 0.125,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'spectrum_q_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.69,
            normW: 1.0,
            normH: 0.31,
            config: const <String, dynamic>{
              'bleed': true,
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'opacity': 0.38,
              'style': 'bars',
              'colorMode': 'accent',
              'barCount': 48,
              'sensitivity': 0.85,
              'smoothing': 0.55,
              'barGap': 2.0,
              'peakHold': true,
              'reflection': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_p_queue',
            type: WorkspaceModuleType.queue,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 8,
            zIndex: 10,
            normX: 0.02,
            normY: 0.02,
            normW: 0.96,
            normH: 0.62,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 3,
            zIndex: 12,
            normX: 0.02,
            normY: 0.65,
            normW: 0.96,
            normH: 0.22,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_p_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.08,
            normY: 0.895,
            normW: 0.4,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'spectrum_q_p_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 15,
            normX: 0.52,
            normY: 0.895,
            normW: 0.4,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'blur',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_spectrum_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_wave_lyrics',
      name: '_Wave Lyrics',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.44,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 14,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'wave_lyr_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 12,
            rowSpan: 3,
            normX: 0.0,
            normY: 0.56,
            normW: 1.0,
            normH: 0.44,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'opacity': 0.24,
              'style': 'area',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.78,
              'smoothing': 0.78,
              'peakHold': false,
              'reflection': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 1,
            colSpan: 4,
            rowSpan: 4,
            zIndex: 10,
            normX: 0.04,
            normY: 0.08,
            normW: 0.32,
            normH: 0.56,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 4,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.04,
            normY: 0.66,
            normW: 0.32,
            normH: 0.2,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 5,
            row: 0,
            colSpan: 7,
            rowSpan: 7,
            zIndex: 10,
            normX: 0.4,
            normY: 0.04,
            normW: 0.56,
            normH: 0.82,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsAlign': 'center',
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_l_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 1,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.795,
            normY: 0.89,
            normW: 0.09,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 0,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_l_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 11,
            row: 7,
            colSpan: 1,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.895,
            normY: 0.89,
            normW: 0.09,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': 'saved:preset_wave_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'wave_lyr_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.64,
            normW: 1.0,
            normH: 0.36,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'opacity': 0.24,
              'style': 'area',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.78,
              'smoothing': 0.78,
              'peakHold': false,
              'reflection': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 9,
            zIndex: 10,
            normX: 0.02,
            normY: 0.02,
            normW: 0.96,
            normH: 0.71,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsAlign': 'center',
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.02,
            normY: 0.74,
            normW: 0.96,
            normH: 0.135,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_p_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.06,
            normY: 0.895,
            normW: 0.41,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 0,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'wave_lyr_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.53,
            normY: 0.895,
            normW: 0.41,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_wave_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_wave_queue',
      name: '_Wave Queue',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.44,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 14,
        tileGap: 10,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'wave_q_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 12,
            rowSpan: 3,
            normX: 0.0,
            normY: 0.56,
            normW: 1.0,
            normH: 0.44,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'opacity': 0.24,
              'style': 'area',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.78,
              'smoothing': 0.78,
              'peakHold': false,
              'reflection': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_q_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 1,
            colSpan: 4,
            rowSpan: 4,
            zIndex: 10,
            normX: 0.04,
            normY: 0.08,
            normW: 0.32,
            normH: 0.56,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'wave_q_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 4,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.04,
            normY: 0.66,
            normW: 0.32,
            normH: 0.2,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_q_l_queue',
            type: WorkspaceModuleType.queue,
            col: 5,
            row: 1,
            colSpan: 7,
            rowSpan: 6,
            zIndex: 10,
            normX: 0.4,
            normY: 0.08,
            normW: 0.56,
            normH: 0.78,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_q_l_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 10,
            row: 7,
            colSpan: 1,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.795,
            normY: 0.89,
            normW: 0.09,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 0,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'wave_q_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 11,
            row: 7,
            colSpan: 1,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.895,
            normY: 0.89,
            normW: 0.09,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 22,
              'targetLayout': 'saved:preset_wave_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'wave_q_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 4,
            normX: 0.0,
            normY: 0.64,
            normW: 1.0,
            normH: 0.36,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'opacity': 0.24,
              'style': 'area',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 0.78,
              'smoothing': 0.78,
              'peakHold': false,
              'reflection': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_q_p_queue',
            type: WorkspaceModuleType.queue,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 9,
            zIndex: 10,
            normX: 0.02,
            normY: 0.02,
            normW: 0.96,
            normH: 0.71,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
            },
          ),
          WorkspaceTile(
            id: 'wave_q_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.02,
            normY: 0.74,
            normW: 0.96,
            normH: 0.135,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'wave_q_p_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.06,
            normY: 0.895,
            normW: 0.41,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 0,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'wave_q_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 20,
            normX: 0.53,
            normY: 0.895,
            normW: 0.41,
            normH: 0.062,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_wave_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_prism_lyrics',
      name: '_Prism Lyrics',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.52,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 10,
        tileGap: 8,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'prism_lyr_l_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 4,
            rowSpan: 5,
            zIndex: 5,
            normX: 0.0,
            normY: 0.0,
            normW: 0.36,
            normH: 0.64,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'titleStyle': 'overlay',
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 4,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.02,
            normY: 0.65,
            normW: 0.32,
            normH: 0.24,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_l_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 12,
            normX: 0.03,
            normY: 0.91,
            normW: 0.145,
            normH: 0.07,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_l_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 2,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 12,
            normX: 0.19,
            normY: 0.91,
            normW: 0.145,
            normH: 0.07,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 4,
            row: 0,
            colSpan: 8,
            rowSpan: 7,
            zIndex: 4,
            normX: 0.38,
            normY: 0.02,
            normW: 0.6,
            normH: 0.825,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_l_visualizer',
            type: WorkspaceModuleType.visualizer,
            col: 4,
            row: 6,
            colSpan: 8,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.38,
            normY: 0.86,
            normW: 0.6,
            normH: 0.11,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'style': 'mirrored',
              'colorMode': 'accent',
              'barCount': 64,
              'barGap': 2,
              'sensitivity': 1.1,
              'smoothing': 0.76,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.45,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'prism_lyr_p_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 5,
            normX: 0.02,
            normY: 0.01,
            normW: 0.96,
            normH: 0.11,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 2,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 4,
            normX: 0.02,
            normY: 0.14,
            normW: 0.96,
            normH: 0.505,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_p_visualizer',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 8,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.0,
            normY: 0.665,
            normW: 1.0,
            normH: 0.068,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'style': 'mirrored',
              'colorMode': 'accent',
              'barCount': 48,
              'barGap': 2,
              'sensitivity': 1.1,
              'smoothing': 0.76,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.48,
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.03,
            normY: 0.74,
            normW: 0.94,
            normH: 0.165,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_p_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 10,
            normX: 0.06,
            normY: 0.915,
            normW: 0.42,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'prism_lyr_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 10,
            normX: 0.52,
            normY: 0.915,
            normW: 0.42,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_prism_queue',
      name: '_Prism Queue',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.5,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 10,
        tileGap: 8,
        tileRadius: 16,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'prism_q_l_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 5,
            zIndex: 5,
            normX: 0.0,
            normY: 0.0,
            normW: 0.44,
            normH: 0.66,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'bleed': true,
              'titleStyle': 'overlay',
            },
          ),
          WorkspaceTile(
            id: 'prism_q_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 5,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.02,
            normY: 0.67,
            normW: 0.4,
            normH: 0.22,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_q_l_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 12,
            normX: 0.04,
            normY: 0.91,
            normW: 0.17,
            normH: 0.07,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'prism_q_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 2,
            row: 7,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 12,
            normX: 0.23,
            normY: 0.91,
            normW: 0.17,
            normH: 0.07,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
          WorkspaceTile(
            id: 'prism_q_l_queue',
            type: WorkspaceModuleType.queue,
            col: 5,
            row: 0,
            colSpan: 7,
            rowSpan: 8,
            zIndex: 4,
            normX: 0.46,
            normY: 0.02,
            normW: 0.52,
            normH: 0.96,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': true,
              'compactRows': false,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'prism_q_p_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 5,
            normX: 0.02,
            normY: 0.01,
            normW: 0.96,
            normH: 0.11,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'titleStyle': 'below',
            },
          ),
          WorkspaceTile(
            id: 'prism_q_p_queue',
            type: WorkspaceModuleType.queue,
            col: 0,
            row: 2,
            colSpan: 6,
            rowSpan: 7,
            zIndex: 4,
            normX: 0.02,
            normY: 0.13,
            normW: 0.96,
            normH: 0.59,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': true,
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'prism_q_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 10,
            normX: 0.03,
            normY: 0.735,
            normW: 0.94,
            normH: 0.165,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'showHeader': false,
              'compactControls': true,
            },
          ),
          WorkspaceTile(
            id: 'prism_q_p_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 10,
            normX: 0.06,
            normY: 0.915,
            normW: 0.42,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
            },
          ),
          WorkspaceTile(
            id: 'prism_q_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 10,
            normX: 0.52,
            normY: 0.915,
            normW: 0.42,
            normH: 0.065,
            config: const <String, dynamic>{
              'bgStyle': 'translucent',
              'showBorder': false,
              'showHeader': false,
              'radius': 24,
              'targetLayout': 'saved:preset_prism_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_hires_lyrics',
      name: '_Hi-Res Lyrics',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.76,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 20,
        tileGap: 10,
        tileRadius: 14,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'hires_lyr_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 4,
            zIndex: 1,
            normX: 0.02,
            normY: 0.02,
            normW: 0.37,
            normH: 0.51,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'bgStyle': 'transparent',
              'showBorder': false,
              'shadow': true,
              'radius': 12,
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_l_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 4,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.54,
            normW: 0.37,
            normH: 0.065,
            config: const <String, dynamic>{
              'compactRows': true,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.612,
            normW: 0.37,
            normH: 0.072,
            config: const <String, dynamic>{
              'style': 'line',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 1.1,
              'smoothing': 0.65,
              'barGap': 2,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.75,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_l_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 6,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.02,
            normY: 0.695,
            normW: 0.175,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 10,
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_l_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 2,
            row: 6,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.215,
            normY: 0.695,
            normW: 0.175,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 10,
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_l_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 5,
            row: 0,
            colSpan: 7,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.43,
            normY: 0.02,
            normW: 0.545,
            normH: 0.75,
            config: const <String, dynamic>{
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 12,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.79,
            normW: 0.955,
            normH: 0.195,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'hires_lyr_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 1,
            normX: 0.01,
            normY: 0.005,
            normW: 0.98,
            normH: 0.125,
            config: const <String, dynamic>{
              'titleStyle': 'title_only',
              'bgStyle': 'transparent',
              'showBorder': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_p_lyrics',
            type: WorkspaceModuleType.lyrics,
            col: 0,
            row: 2,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.01,
            normY: 0.135,
            normW: 0.98,
            normH: 0.495,
            config: const <String, dynamic>{
              'lyricsOnly': true,
              'lyricsEdgeFade': true,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.638,
            normW: 0.98,
            normH: 0.068,
            config: const <String, dynamic>{
              'style': 'line',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 1.1,
              'smoothing': 0.65,
              'barGap': 2,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.75,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.715,
            normW: 0.98,
            normH: 0.185,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_p_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.01,
            normY: 0.912,
            normW: 0.472,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 12,
            },
          ),
          WorkspaceTile(
            id: 'hires_lyr_p_btn_queue',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.518,
            normY: 0.912,
            normW: 0.472,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_queue',
              'buttonLabel': 'Queue',
              'buttonIcon': 'list',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 12,
            },
          ),
        ],
      ),
    ),
    _seededPreset(
      id: 'saved:preset_hires_queue',
      name: '_Hi-Res Queue',
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        bgScrim: 0.76,
        surfaceMode: WorkspaceSurfaceMode.transparent,
        accentMode: WorkspaceAccentMode.coverDominant,
        canvasPadding: 20,
        tileGap: 10,
        tileRadius: 14,
      ),
      landscape: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'hires_q_l_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 5,
            rowSpan: 4,
            zIndex: 1,
            normX: 0.02,
            normY: 0.02,
            normW: 0.37,
            normH: 0.51,
            config: const <String, dynamic>{
              'titleStyle': 'below',
              'bgStyle': 'transparent',
              'showBorder': false,
              'shadow': true,
              'radius': 12,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_l_specs',
            type: WorkspaceModuleType.audioSpecs,
            col: 0,
            row: 4,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.54,
            normW: 0.37,
            normH: 0.065,
            config: const <String, dynamic>{
              'compactRows': true,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_q_l_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 5,
            colSpan: 5,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.612,
            normW: 0.37,
            normH: 0.072,
            config: const <String, dynamic>{
              'style': 'line',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 1.1,
              'smoothing': 0.65,
              'barGap': 2,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.75,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_q_l_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 6,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.02,
            normY: 0.695,
            normW: 0.175,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 10,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_l_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 2,
            row: 6,
            colSpan: 2,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.215,
            normY: 0.695,
            normW: 0.175,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 10,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_l_queue',
            type: WorkspaceModuleType.queue,
            col: 5,
            row: 0,
            colSpan: 7,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.43,
            normY: 0.02,
            normW: 0.545,
            normH: 0.75,
            config: const <String, dynamic>{
              'showHeader': true,
              'showBorder': false,
              'bgStyle': 'transparent',
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_l_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 12,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.02,
            normY: 0.79,
            normW: 0.955,
            normH: 0.195,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
        ],
      ),
      portrait: _seededBucket(
        allowOverlap: true,
        gridScale: 2,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'hires_q_p_art',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 1,
            normX: 0.01,
            normY: 0.005,
            normW: 0.98,
            normH: 0.125,
            config: const <String, dynamic>{
              'titleStyle': 'title_only',
              'bgStyle': 'transparent',
              'showBorder': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_p_queue',
            type: WorkspaceModuleType.queue,
            col: 0,
            row: 2,
            colSpan: 6,
            rowSpan: 6,
            zIndex: 1,
            normX: 0.01,
            normY: 0.135,
            normW: 0.98,
            normH: 0.495,
            config: const <String, dynamic>{
              'showHeader': true,
              'showBorder': false,
              'bgStyle': 'transparent',
              'compactRows': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_p_viz',
            type: WorkspaceModuleType.visualizer,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.638,
            normW: 0.98,
            normH: 0.068,
            config: const <String, dynamic>{
              'style': 'line',
              'colorMode': 'accent',
              'barCount': 64,
              'sensitivity': 1.1,
              'smoothing': 0.65,
              'barGap': 2,
              'peakHold': false,
              'reflection': false,
              'opacity': 0.75,
              'showHeader': false,
              'showBorder': false,
              'bgStyle': 'transparent',
            },
          ),
          WorkspaceTile(
            id: 'hires_q_p_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 9,
            colSpan: 6,
            rowSpan: 2,
            zIndex: 2,
            normX: 0.01,
            normY: 0.715,
            normW: 0.98,
            normH: 0.185,
            config: const <String, dynamic>{
              'bgStyle': 'transparent',
              'showBorder': false,
              'compactControls': false,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_p_btn_back',
            type: WorkspaceModuleType.layoutSwitch,
            col: 0,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.01,
            normY: 0.912,
            normW: 0.472,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': kLayoutSwitchBackTarget,
              'backSteps': 1,
              'buttonLabel': 'Player',
              'buttonIcon': 'back',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 12,
            },
          ),
          WorkspaceTile(
            id: 'hires_q_p_btn_lyrics',
            type: WorkspaceModuleType.layoutSwitch,
            col: 3,
            row: 11,
            colSpan: 3,
            rowSpan: 1,
            zIndex: 3,
            normX: 0.518,
            normY: 0.912,
            normW: 0.472,
            normH: 0.068,
            config: const <String, dynamic>{
              'targetLayout': 'saved:preset_hires_lyrics',
              'buttonLabel': 'Lyrics',
              'buttonIcon': 'mic',
              'bgStyle': 'custom',
              'bgColor': '#14FFFFFF',
              'showBorder': false,
              'radius': 12,
            },
          ),
        ],
      ),
    ),
  ]);
}

/// Snaps [tile] to the nearest non-overlapping grid cell around
/// ([targetCol], [targetRow]) within [cols] × [rows]. When [allowOverlap] is
/// true, clamps directly to grid bounds without avoiding siblings.
WorkspaceTile snapTilePosition(
  WorkspaceTile tile,
  List<WorkspaceTile> allTiles, {
  required int targetCol,
  required int targetRow,
  required int cols,
  required int rows,
  bool allowOverlap = false,
}) {
  final desired = tile
      .copyWith(col: targetCol, row: targetRow, clearNormRect: true)
      .clamped(cols: cols, rows: rows);
  if (allowOverlap) {
    return desired;
  }
  final others = allTiles.where((t) => t.id != tile.id).toList(growable: false);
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

/// Snaps [tile] resize to ([targetColSpan], [targetRowSpan]) within [cols] × [rows].
/// When [allowOverlap] is true, clamps freely to `[minSpan, bounds - origin]`
/// without blocking on sibling overlap.
WorkspaceTile snapTileResize(
  WorkspaceTile tile,
  List<WorkspaceTile> allTiles, {
  required int targetColSpan,
  required int targetRowSpan,
  required int cols,
  required int rows,
  bool allowOverlap = false,
}) {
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
      .copyWith(
        colSpan: clampedColSpan,
        rowSpan: clampedRowSpan,
        clearNormRect: true,
      )
      .clamped(cols: cols, rows: rows);
  if (allowOverlap) {
    return candidate;
  }
  final others = allTiles.where((t) => t.id != tile.id).toList(growable: false);
  if (!others.any(candidate.overlaps)) {
    return candidate;
  }

  final colOnly = tile
      .copyWith(
        colSpan: clampedColSpan,
        rowSpan: tile.rowSpan,
        clearNormRect: true,
      )
      .clamped(cols: cols, rows: rows);
  if (!others.any(colOnly.overlaps)) {
    return colOnly;
  }
  final rowOnly = tile
      .copyWith(
        colSpan: tile.colSpan,
        rowSpan: clampedRowSpan,
        clearNormRect: true,
      )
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

/// Moves [tileId] toward ([targetCol], [targetRow]) in [bucket].
///
/// When [allowOverlap] is true, clamps directly to grid bounds without swapping
/// or bouncing off siblings. Otherwise, if moving overlaps one sibling, swaps
/// positions/rectangles or falls back to [snapTilePosition].
List<WorkspaceTile> swapOrMoveTile(
  List<WorkspaceTile> tiles,
  String tileId,
  int targetCol,
  int targetRow,
  WorkspaceAspectBucket bucket, {
  bool allowOverlap = false,
  int? cols,
  int? rows,
}) {
  final idx = tiles.indexWhere((t) => t.id == tileId);
  if (idx < 0) return List<WorkspaceTile>.unmodifiable(tiles);

  final effCols = cols ?? bucket.cols;
  final effRows = rows ?? bucket.rows;
  final tile = tiles[idx];
  final desired = tile
      .copyWith(col: targetCol, row: targetRow, clearNormRect: true)
      .clamped(cols: effCols, rows: effRows);

  if (allowOverlap) {
    final next = List<WorkspaceTile>.of(tiles);
    next[idx] = desired;
    return List<WorkspaceTile>.unmodifiable(next);
  }

  final others = tiles.where((t) => t.id != tileId).toList(growable: false);
  final overlapping = others.where(desired.overlaps).toList(growable: false);

  if (overlapping.isEmpty) {
    final next = List<WorkspaceTile>.of(tiles);
    next[idx] = desired;
    return List<WorkspaceTile>.unmodifiable(next);
  }

  if (overlapping.length == 1) {
    final other = overlapping.single;
    final otherIdx = tiles.indexWhere((t) => t.id == other.id);
    final rest = others
        .where((t) => t.id != other.id)
        .toList(growable: false);

    // Strategy 1: swap (col, row) keeping each tile's dimensions.
    final swappedTile = tile
        .copyWith(col: other.col, row: other.row)
        .clamped(cols: effCols, rows: effRows);
    final swappedOther = other
        .copyWith(col: tile.col, row: tile.row)
        .clamped(cols: effCols, rows: effRows);
    if (!swappedTile.overlaps(swappedOther) &&
        !rest.any(swappedTile.overlaps) &&
        !rest.any(swappedOther.overlaps)) {
      final next = List<WorkspaceTile>.of(tiles);
      next[idx] = swappedTile;
      next[otherIdx] = swappedOther;
      return List<WorkspaceTile>.unmodifiable(next);
    }

    // Strategy 2: swap exact rectangles when dimensions differ and min spans allow.
    final canSwapRects =
        other.colSpan >= tile.type.minColSpan &&
        other.rowSpan >= tile.type.minRowSpan &&
        tile.colSpan >= other.type.minColSpan &&
        tile.rowSpan >= other.type.minRowSpan;
    if (canSwapRects) {
      final rectTile = tile
          .copyWith(
            col: other.col,
            row: other.row,
            colSpan: other.colSpan,
            rowSpan: other.rowSpan,
          )
          .clamped(cols: effCols, rows: effRows);
      final rectOther = other
          .copyWith(
            col: tile.col,
            row: tile.row,
            colSpan: tile.colSpan,
            rowSpan: tile.rowSpan,
          )
          .clamped(cols: effCols, rows: effRows);
      if (!rectTile.overlaps(rectOther) &&
          !rest.any(rectTile.overlaps) &&
          !rest.any(rectOther.overlaps)) {
        final next = List<WorkspaceTile>.of(tiles);
        next[idx] = rectTile;
        next[otherIdx] = rectOther;
        return List<WorkspaceTile>.unmodifiable(next);
      }
    }
  }

  final snapped = snapTilePosition(
    tile,
    tiles,
    targetCol: targetCol,
    targetRow: targetRow,
    cols: effCols,
    rows: effRows,
  );
  final next = List<WorkspaceTile>.of(tiles);
  next[idx] = snapped;
  return List<WorkspaceTile>.unmodifiable(next);
}

/// Adds a new tile of [type] to [tiles] in [bucket], making room if the grid is
/// full:
/// 1. Uses a free non-overlapping slot if one exists.
/// 2. When [allowOverlap] is true, places the new tile on top with
///    `zIndex = maxZ + 1` instead of splitting or rejecting.
/// 3. If [replaceTileId] is provided, replaces that tile's slot.
/// 4. Otherwise splits the largest splittable tile in half (preferring
///    non-`layoutSwitch` tiles with `colSpan >= 4` or `rowSpan >= 4`).
///
/// Returns `null` if no free slot exists and no tile can be split.
List<WorkspaceTile>? addModuleMakingRoom(
  List<WorkspaceTile> tiles,
  WorkspaceModuleType type,
  WorkspaceAspectBucket bucket, {
  String? replaceTileId,
  bool allowOverlap = false,
  int? cols,
  int? rows,
}) {
  final effCols = cols ?? bucket.cols;
  final effRows = rows ?? bucket.rows;
  final existingIds = tiles.map((t) => t.id).toSet();
  var suffix = 0;
  var newId = '${type.name}_${DateTime.now().microsecondsSinceEpoch}';
  while (existingIds.contains(newId)) {
    newId = '${type.name}_${DateTime.now().microsecondsSinceEpoch}_${++suffix}';
  }

  // 1. Try normal free-slot placement.
  final free = tryFindFreeSlot(
    type,
    tiles,
    id: newId,
    cols: effCols,
    rows: effRows,
  );
  if (free != null) {
    return List<WorkspaceTile>.unmodifiable(<WorkspaceTile>[...tiles, free]);
  }

  // 1b. When overlap is allowed, layer the new tile on top with zIndex = maxZ + 1.
  if (allowOverlap) {
    final maxZ = tiles.isEmpty
        ? 0
        : tiles.map((t) => t.zIndex).reduce((a, b) => a > b ? a : b);
    final prefC = type.defaultColSpan.clamp(type.minColSpan, effCols);
    final prefR = type.defaultRowSpan.clamp(type.minRowSpan, effRows);
    final layered = WorkspaceTile(
      id: newId,
      type: type,
      col: ((effCols - prefC) ~/ 2).clamp(0, effCols - prefC),
      row: ((effRows - prefR) ~/ 2).clamp(0, effRows - prefR),
      colSpan: prefC,
      rowSpan: prefR,
      zIndex: maxZ + 1,
    ).clamped(cols: effCols, rows: effRows);
    return List<WorkspaceTile>.unmodifiable(<WorkspaceTile>[...tiles, layered]);
  }

  // 2. Replace requested tile slot if grid is full.
  if (replaceTileId != null) {
    final replaceIdx = tiles.indexWhere((t) => t.id == replaceTileId);
    if (replaceIdx >= 0) {
      final target = tiles[replaceIdx];
      final others = tiles
          .where((t) => t.id != replaceTileId)
          .toList(growable: false);
      final replacement = WorkspaceTile(
        id: newId,
        type: type,
        col: target.col,
        row: target.row,
        colSpan: target.colSpan,
        rowSpan: target.rowSpan,
      ).clamped(cols: effCols, rows: effRows);
      if (!others.any(replacement.overlaps)) {
        final next = List<WorkspaceTile>.of(tiles);
        next[replaceIdx] = replacement;
        return List<WorkspaceTile>.unmodifiable(next);
      }
    }
  }

  // 3. Find the best splittable donor tile and split it in half.
  int bestIdx = -1;
  var bestIsNonSwitch = false;
  var bestHasLargeSpan = false;
  var bestArea = -1;

  for (var i = 0; i < tiles.length; i++) {
    final candidate = tiles[i];
    final canSplitCols =
        candidate.colSpan >= candidate.type.minColSpan + type.minColSpan &&
        candidate.rowSpan >= type.minRowSpan;
    final canSplitRows =
        candidate.rowSpan >= candidate.type.minRowSpan + type.minRowSpan &&
        candidate.colSpan >= type.minColSpan;
    if (!canSplitCols && !canSplitRows) continue;

    final isNonSwitch = candidate.type != WorkspaceModuleType.layoutSwitch;
    final hasLargeSpan = candidate.colSpan >= 4 || candidate.rowSpan >= 4;
    final area = candidate.colSpan * candidate.rowSpan;

    final better =
        bestIdx < 0 ||
        (isNonSwitch != bestIsNonSwitch
            ? isNonSwitch
            : hasLargeSpan != bestHasLargeSpan
            ? hasLargeSpan
            : area > bestArea);
    if (better) {
      bestIdx = i;
      bestIsNonSwitch = isNonSwitch;
      bestHasLargeSpan = hasLargeSpan;
      bestArea = area;
    }
  }

  if (bestIdx < 0) return null;

  final donor = tiles[bestIdx];
  final canSplitCols =
      donor.colSpan >= donor.type.minColSpan + type.minColSpan &&
      donor.rowSpan >= type.minRowSpan;
  final canSplitRows =
      donor.rowSpan >= donor.type.minRowSpan + type.minRowSpan &&
      donor.colSpan >= type.minColSpan;

  final splitHorizontally =
      canSplitCols && (!canSplitRows || donor.colSpan >= donor.rowSpan);

  final WorkspaceTile shrunkDonor;
  final WorkspaceTile addedTile;
  if (splitHorizontally) {
    final leftSpan = (donor.colSpan ~/ 2).clamp(
      donor.type.minColSpan,
      donor.colSpan - type.minColSpan,
    );
    final rightSpan = donor.colSpan - leftSpan;
    shrunkDonor = donor.copyWith(colSpan: leftSpan);
    addedTile = WorkspaceTile(
      id: newId,
      type: type,
      col: donor.col + leftSpan,
      row: donor.row,
      colSpan: rightSpan,
      rowSpan: donor.rowSpan,
    );
  } else {
    final topSpan = (donor.rowSpan ~/ 2).clamp(
      donor.type.minRowSpan,
      donor.rowSpan - type.minRowSpan,
    );
    final bottomSpan = donor.rowSpan - topSpan;
    shrunkDonor = donor.copyWith(rowSpan: topSpan);
    addedTile = WorkspaceTile(
      id: newId,
      type: type,
      col: donor.col,
      row: donor.row + topSpan,
      colSpan: donor.colSpan,
      rowSpan: bottomSpan,
    );
  }

  final next = List<WorkspaceTile>.of(tiles);
  next[bestIdx] = shrunkDonor;
  next.add(addedTile);
  return List<WorkspaceTile>.unmodifiable(next);
}

/// Brings [tileId] in front of all sibling tiles (`zIndex = maxOtherZ + 1`).
List<WorkspaceTile> bringTileToFront(List<WorkspaceTile> tiles, String tileId) {
  final idx = tiles.indexWhere((t) => t.id == tileId);
  if (idx < 0 || tiles.length <= 1) return List<WorkspaceTile>.unmodifiable(tiles);
  final tile = tiles[idx];
  var maxOtherZ = tiles[idx == 0 ? 1 : 0].zIndex;
  for (var i = 0; i < tiles.length; i++) {
    if (i == idx) continue;
    if (tiles[i].zIndex > maxOtherZ) maxOtherZ = tiles[i].zIndex;
  }
  final targetZ = tile.zIndex > maxOtherZ ? tile.zIndex : maxOtherZ + 1;
  if (targetZ == tile.zIndex) return List<WorkspaceTile>.unmodifiable(tiles);
  final next = List<WorkspaceTile>.of(tiles);
  next[idx] = tile.copyWith(zIndex: targetZ);
  return List<WorkspaceTile>.unmodifiable(next);
}

/// Sends [tileId] behind all sibling tiles (`zIndex = minOtherZ - 1`).
List<WorkspaceTile> sendTileToBack(List<WorkspaceTile> tiles, String tileId) {
  final idx = tiles.indexWhere((t) => t.id == tileId);
  if (idx < 0 || tiles.length <= 1) return List<WorkspaceTile>.unmodifiable(tiles);
  final tile = tiles[idx];
  var minOtherZ = tiles[idx == 0 ? 1 : 0].zIndex;
  for (var i = 0; i < tiles.length; i++) {
    if (i == idx) continue;
    if (tiles[i].zIndex < minOtherZ) minOtherZ = tiles[i].zIndex;
  }
  final targetZ = tile.zIndex < minOtherZ ? tile.zIndex : minOtherZ - 1;
  if (targetZ == tile.zIndex) return List<WorkspaceTile>.unmodifiable(tiles);
  final next = List<WorkspaceTile>.of(tiles);
  next[idx] = tile.copyWith(zIndex: targetZ);
  return List<WorkspaceTile>.unmodifiable(next);
}

/// Adjusts [tileId]'s `zIndex` by [delta] (e.g. `+1` forward or `-1` backward).
List<WorkspaceTile> moveTileLayer(
  List<WorkspaceTile> tiles,
  String tileId,
  int delta,
) {
  if (delta == 0) return List<WorkspaceTile>.unmodifiable(tiles);
  final idx = tiles.indexWhere((t) => t.id == tileId);
  if (idx < 0) return List<WorkspaceTile>.unmodifiable(tiles);
  final next = List<WorkspaceTile>.of(tiles);
  next[idx] = tiles[idx].copyWith(zIndex: tiles[idx].zIndex + delta);
  return List<WorkspaceTile>.unmodifiable(next);
}

/// A single bucket's active preset and tile arrangement.
@immutable
class WorkspaceBucketLayout {
  const WorkspaceBucketLayout({
    required this.preset,
    required this.tiles,
    this.customAspectWidth,
    this.customAspectHeight,
    this.allowOverlap = false,
    this.gridScale = 1,
  });

  factory WorkspaceBucketLayout.preset(
    WorkspacePreset preset,
    WorkspaceAspectBucket bucket,
  ) => WorkspaceBucketLayout(
    preset: preset,
    tiles: List<WorkspaceTile>.unmodifiable(presetTilesFor(preset, bucket)),
    allowOverlap: _presetAllowsOverlap(preset),
  );

  final WorkspacePreset preset;
  final List<WorkspaceTile> tiles;
  final int? customAspectWidth;
  final int? customAspectHeight;
  final bool allowOverlap;
  final int gridScale;

  int get clampedGridScale => gridScale.clamp(1, 4);
  int effectiveCols(WorkspaceAspectBucket bucket) =>
      bucket.cols * clampedGridScale;
  int effectiveRows(WorkspaceAspectBucket bucket) =>
      bucket.rows * clampedGridScale;
  String gridBadge(WorkspaceAspectBucket bucket) =>
      '${effectiveCols(bucket)}×${effectiveRows(bucket)}';

  bool get hasCustomAspect =>
      customAspectWidth != null &&
      customAspectHeight != null &&
      customAspectWidth! > 0 &&
      customAspectHeight! > 0;

  int effectiveAspectWidth(WorkspaceAspectBucket bucket) =>
      hasCustomAspect ? customAspectWidth! : bucket.defaultAspectWidth;

  int effectiveAspectHeight(WorkspaceAspectBucket bucket) =>
      hasCustomAspect ? customAspectHeight! : bucket.defaultAspectHeight;

  double effectiveAspectRatio(WorkspaceAspectBucket bucket) =>
      effectiveAspectWidth(bucket) / effectiveAspectHeight(bucket);

  String aspectLabel(WorkspaceAspectBucket bucket) =>
      '${effectiveAspectWidth(bucket)}:${effectiveAspectHeight(bucket)}';

  /// Returns true when [other] has the same target aspect ratio as this layout
  /// in [bucket] (used to ensure linked layouts share the same aspect ratio).
  bool hasSameAspectAs(
    WorkspaceBucketLayout other,
    WorkspaceAspectBucket bucket,
  ) {
    final a = effectiveAspectRatio(bucket);
    final b = other.effectiveAspectRatio(bucket);
    return (a - b).abs() < 0.02;
  }

  /// Updates the editor snap density (`1`..`4`) without moving or rounding
  /// existing tiles (which preserve their exact normalized or grid coordinates).
  WorkspaceBucketLayout withGridScale(int nextScale) =>
      copyWith(gridScale: nextScale.clamp(1, 4));

  WorkspaceBucketLayout copyWith({
    WorkspacePreset? preset,
    List<WorkspaceTile>? tiles,
    int? customAspectWidth,
    int? customAspectHeight,
    bool clearCustomAspect = false,
    bool? allowOverlap,
    int? gridScale,
  }) => WorkspaceBucketLayout(
    preset: preset ?? this.preset,
    tiles: tiles != null ? List<WorkspaceTile>.unmodifiable(tiles) : this.tiles,
    customAspectWidth: clearCustomAspect
        ? null
        : (customAspectWidth ?? this.customAspectWidth),
    customAspectHeight: clearCustomAspect
        ? null
        : (customAspectHeight ?? this.customAspectHeight),
    allowOverlap: allowOverlap ?? this.allowOverlap,
    gridScale: (gridScale ?? this.gridScale).clamp(1, 4),
  );

  Map<String, dynamic> toJson(WorkspaceAspectBucket bucket) => <String, dynamic>{
    'version': 2,
    'bucket': bucket.id,
    'cols': bucket.cols,
    'rows': bucket.rows,
    'preset': preset.id,
    if (hasCustomAspect) 'aspectW': customAspectWidth,
    if (hasCustomAspect) 'aspectH': customAspectHeight,
    if (allowOverlap) 'allowOverlap': true,
    if (clampedGridScale != 1) 'gridScale': clampedGridScale,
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
    final rawW = WorkspaceTile._asInt(decoded['aspectW']);
    final rawH = WorkspaceTile._asInt(decoded['aspectH']);
    final validCustom = rawW != null && rawH != null && rawW > 0 && rawH > 0;
    final customW = validCustom ? rawW.clamp(1, 64) : null;
    final customH = validCustom ? rawH.clamp(1, 64) : null;
    final allowOverlap = decoded['allowOverlap'] == true;
    final gridScale = (WorkspaceTile._asInt(decoded['gridScale']) ?? 1).clamp(
      1,
      4,
    );

    if (rawTiles.isEmpty) {
      if (!allowEmpty) return null;
      return WorkspaceBucketLayout(
        preset: preset,
        tiles: const <WorkspaceTile>[],
        customAspectWidth: customW,
        customAspectHeight: customH,
        allowOverlap: allowOverlap,
        gridScale: gridScale,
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
      customAspectWidth: customW,
      customAspectHeight: customH,
      allowOverlap: allowOverlap,
      gridScale: gridScale,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WorkspaceBucketLayout) return false;
    if (other.preset != preset ||
        other.customAspectWidth != customAspectWidth ||
        other.customAspectHeight != customAspectHeight ||
        other.allowOverlap != allowOverlap ||
        other.clampedGridScale != clampedGridScale ||
        other.tiles.length != tiles.length) {
      return false;
    }
    for (var i = 0; i < tiles.length; i++) {
      if (other.tiles[i] != tiles[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    customAspectWidth,
    customAspectHeight,
    allowOverlap,
    clampedGridScale,
    Object.hashAll(tiles),
  );
}

/// A user-saved custom player layout preset covering all aspect-ratio buckets.
@immutable
class SavedPlayerLayoutPreset {
  const SavedPlayerLayoutPreset({
    required this.id,
    required this.name,
    required this.layoutsByBucket,
    this.style = const WorkspaceStyleConfig(),
  });

  final String id;
  final String name;
  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> layoutsByBucket;
  final WorkspaceStyleConfig style;

  WorkspaceBucketLayout layoutFor(WorkspaceAspectBucket bucket) =>
      layoutsByBucket[bucket] ??
      WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket);

  /// Deterministic content hash of all aspect-bucket tile layouts and style for
  /// cycle-safe export/import deduplication.
  String get contentHash =>
      layoutBucketsContentHash(layoutsByBucket, style: style);

  /// Returns a copy with any `layoutSwitch` tile `targetLayout` IDs remapped
  /// through [idRemap].
  SavedPlayerLayoutPreset remapTargetLayouts(Map<String, String> idRemap) {
    if (idRemap.isEmpty) return this;
    var changed = false;
    final nextBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{};
    for (final bucket in WorkspaceAspectBucket.values) {
      final layout = layoutFor(bucket);
      final nextTiles = <WorkspaceTile>[];
      for (final tile in layout.tiles) {
        if (tile.type == WorkspaceModuleType.layoutSwitch) {
          final target = tile.targetLayoutId;
          final mapped = idRemap[target];
          if (mapped != null && mapped != target) {
            changed = true;
            final nextCfg = Map<String, dynamic>.of(tile.config)
              ..['targetLayout'] = mapped;
            nextTiles.add(
              tile.copyWith(config: Map<String, dynamic>.unmodifiable(nextCfg)),
            );
            continue;
          }
        }
        nextTiles.add(tile);
      }
      nextBuckets[bucket] = layout.copyWith(
        tiles: List<WorkspaceTile>.unmodifiable(nextTiles),
      );
    }
    if (!changed) return this;
    return copyWith(
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        nextBuckets,
      ),
    );
  }

  SavedPlayerLayoutPreset copyWith({
    String? id,
    String? name,
    Map<WorkspaceAspectBucket, WorkspaceBucketLayout>? layoutsByBucket,
    WorkspaceStyleConfig? style,
  }) => SavedPlayerLayoutPreset(
    id: id ?? this.id,
    name: name ?? this.name,
    layoutsByBucket: layoutsByBucket ?? this.layoutsByBucket,
    style: style ?? this.style,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'buckets': <String, dynamic>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket.id: layoutFor(bucket).toJson(bucket),
    },
    if (!style.isDefault) 'style': style.toJson(),
  };

  static SavedPlayerLayoutPreset? fromJson(Map<String, dynamic> json) {
    final rawName = json['name'];
    final name = rawName is String ? rawName.trim() : '';
    if (name.isEmpty) return null;
    final rawId = json['id'];
    final id = rawId is String && isSavedPlayerLayoutId(rawId)
        ? rawId.trim()
        : makeSavedPresetId(name);
    final rawBuckets = json['buckets'];
    final bucketsMap = <WorkspaceAspectBucket, WorkspaceBucketLayout>{};
    if (rawBuckets is Map<String, dynamic>) {
      for (final bucket in WorkspaceAspectBucket.values) {
        final entry = rawBuckets[bucket.id];
        if (entry is! Map<String, dynamic>) continue;
        final parsed = WorkspaceBucketLayout.fromJsonMap(entry, bucket: bucket);
        if (parsed != null) {
          bucketsMap[bucket] = parsed.copyWith(preset: WorkspacePreset.custom);
        }
      }
      // Backward compatibility: if a legacy preset only stored `ultrawide` or
      // `square` without `landscape`, fall back to it for `landscape`.
      if (!bucketsMap.containsKey(WorkspaceAspectBucket.landscape)) {
        final legacyEntry = rawBuckets['ultrawide'] ?? rawBuckets['square'];
        if (legacyEntry is Map<String, dynamic>) {
          final parsed = WorkspaceBucketLayout.fromJsonMap(
            legacyEntry,
            bucket: WorkspaceAspectBucket.landscape,
          );
          if (parsed != null) {
            bucketsMap[WorkspaceAspectBucket.landscape] = parsed.copyWith(
              preset: WorkspacePreset.custom,
            );
          }
        }
      }
    }
    if (bucketsMap.isEmpty) return null;
    for (final bucket in WorkspaceAspectBucket.values) {
      bucketsMap.putIfAbsent(
        bucket,
        () => WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket),
      );
    }
    return SavedPlayerLayoutPreset(
      id: id,
      name: name,
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        bucketsMap,
      ),
      style: WorkspaceStyleConfig.fromJson(json['style']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SavedPlayerLayoutPreset) return false;
    if (other.id != id || other.name != name || other.style != style) {
      return false;
    }
    for (final bucket in WorkspaceAspectBucket.values) {
      if (other.layoutFor(bucket) != layoutFor(bucket)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    style,
    Object.hashAll(
      WorkspaceAspectBucket.values.map((b) => layoutFor(b)),
    ),
  );

  static String makeSavedPresetId(String name, {int? disambiguator}) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final base = slug.isEmpty ? 'preset' : slug;
    final suffix = disambiguator == null ? '' : '_$disambiguator';
    return '$kSavedPlayerLayoutPrefix$base$suffix';
  }
}

/// Complete state of all aspect-bucket layouts and user-saved presets.
@immutable
class WorkspaceLayoutState {
  const WorkspaceLayoutState({
    required this.layoutsByBucket,
    this.savedPresets = const <SavedPlayerLayoutPreset>[],
    this.loaded = false,
    this.seededDefaults = false,
    this.seededDefaultsVersion = 0,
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
        savedPresets: defaultSeededPlayerLayoutPresets(),
        loaded: loaded,
        seededDefaults: true,
        seededDefaultsVersion: kCurrentSeededDefaultsVersion,
      );

  final Map<WorkspaceAspectBucket, WorkspaceBucketLayout> layoutsByBucket;
  final List<SavedPlayerLayoutPreset> savedPresets;
  final bool loaded;
  final bool seededDefaults;
  final int seededDefaultsVersion;

  WorkspaceBucketLayout layoutFor(WorkspaceAspectBucket bucket) =>
      layoutsByBucket[bucket] ??
      WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket);

  SavedPlayerLayoutPreset? savedPresetById(String? id) {
    if (!isSavedPlayerLayoutId(id)) return null;
    for (final preset in savedPresets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  /// Resolves the active [SavedPlayerLayoutPreset] for a settings layout ID,
  /// matching both direct `saved:*` IDs and legacy built-in IDs such as
  /// `'immersive'` (`saved:preset_immersive`) or `'docked_specs'`
  /// (`saved:preset_docked_specs`).
  SavedPlayerLayoutPreset? activePresetFor(String? activeLayoutId) {
    if (activeLayoutId == null) return null;
    final trimmed = activeLayoutId.trim();
    if (trimmed.isEmpty) return null;
    final direct = savedPresetById(trimmed);
    if (direct != null) return direct;
    final mapped = savedPresetById('${kSavedPlayerLayoutPrefix}preset_$trimmed');
    if (mapped != null) return mapped;
    // If a removed legacy `saved:preset_*` ID is requested, fall back cleanly
    // to `saved:preset_immersive`.
    if (trimmed.startsWith('${kSavedPlayerLayoutPrefix}preset_')) {
      return savedPresetById('saved:preset_immersive');
    }
    return null;
  }

  /// Returns the [WorkspaceStyleConfig] of the preset matching [activeLayoutId],
  /// or default style if no saved preset matches.
  WorkspaceStyleConfig activeStyleFor(String? activeLayoutId) =>
      activePresetFor(activeLayoutId)?.style ?? const WorkspaceStyleConfig();

  /// Returns the effective [WorkspaceBucketLayout] rendered for [activeLayoutId]
  /// in [bucket], handling saved presets, built-in presets, and custom layouts.
  WorkspaceBucketLayout activeBucketLayoutFor(
    String? activeLayoutId,
    WorkspaceAspectBucket bucket,
  ) {
    final saved = activePresetFor(activeLayoutId);
    if (saved != null) return saved.layoutFor(bucket);
    final preset = WorkspacePreset.tryFromId(activeLayoutId);
    if (preset != null && preset != WorkspacePreset.custom) {
      return WorkspaceBucketLayout(
        preset: preset,
        tiles: presetTilesFor(preset, bucket),
      );
    }
    return layoutFor(bucket);
  }

  WorkspaceLayoutState withBucketLayout(
    WorkspaceAspectBucket bucket,
    WorkspaceBucketLayout layout, {
    bool? loaded,
    bool? seededDefaults,
    int? seededDefaultsVersion,
  }) {
    final next = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
      layoutsByBucket,
    );
    next[bucket] = layout;
    return WorkspaceLayoutState(
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        next,
      ),
      savedPresets: savedPresets,
      loaded: loaded ?? this.loaded,
      seededDefaults: seededDefaults ?? this.seededDefaults,
      seededDefaultsVersion:
          seededDefaultsVersion ?? this.seededDefaultsVersion,
    );
  }

  WorkspaceLayoutState withAllBuckets(
    Map<WorkspaceAspectBucket, WorkspaceBucketLayout> nextBuckets, {
    List<SavedPlayerLayoutPreset>? savedPresets,
    bool? loaded,
    bool? seededDefaults,
    int? seededDefaultsVersion,
  }) {
    final normalized = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket:
            nextBuckets[bucket] ??
            layoutsByBucket[bucket] ??
            WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket),
    };
    return WorkspaceLayoutState(
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        normalized,
      ),
      savedPresets: List<SavedPlayerLayoutPreset>.unmodifiable(
        savedPresets ?? this.savedPresets,
      ),
      loaded: loaded ?? this.loaded,
      seededDefaults: seededDefaults ?? this.seededDefaults,
      seededDefaultsVersion:
          seededDefaultsVersion ?? this.seededDefaultsVersion,
    );
  }

  WorkspaceLayoutState withSavedPresets(
    List<SavedPlayerLayoutPreset> nextPresets, {
    bool? loaded,
    bool? seededDefaults,
    int? seededDefaultsVersion,
  }) => WorkspaceLayoutState(
    layoutsByBucket: layoutsByBucket,
    savedPresets: List<SavedPlayerLayoutPreset>.unmodifiable(nextPresets),
    loaded: loaded ?? this.loaded,
    seededDefaults: seededDefaults ?? this.seededDefaults,
    seededDefaultsVersion: seededDefaultsVersion ?? this.seededDefaultsVersion,
  );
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

/// Deterministic canonical content hash of a preset's aspect-bucket layouts and
/// optional non-default style, used to deduplicate presets and prevent cycles
/// during base64 export/import.
String layoutBucketsContentHash(
  Map<WorkspaceAspectBucket, WorkspaceBucketLayout> layoutsByBucket, {
  WorkspaceStyleConfig style = const WorkspaceStyleConfig(),
}) {
  final canonical = jsonEncode(<String, dynamic>{
    for (final bucket in WorkspaceAspectBucket.values)
      bucket.id: (layoutsByBucket[bucket] ??
              WorkspaceBucketLayout.preset(
                WorkspacePreset.foobarStudio,
                bucket,
              ))
          .toJson(bucket),
    if (!style.isDefault) 'style': style.toJson(),
  });
  // 64-bit FNV-1a (split into two 32-bit lanes for JS/Wasm safety).
  var h1 = 0x811c9dc5;
  var h2 = 0x9e3779b9;
  for (var i = 0; i < canonical.length; i++) {
    final code = canonical.codeUnitAt(i);
    h1 = ((h1 ^ code) * 0x01000193) & 0xffffffff;
    h2 = ((h2 ^ (code + i)) * 0x85ebca6b) & 0xffffffff;
  }
  return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
}

/// Decoded bundle from a clipboard base64 layout preset, including any
/// referenced saved-preset dependencies (cycle-free & deduplicated).
@immutable
class DecodedPlayerLayoutBundle {
  const DecodedPlayerLayoutBundle({
    required this.primary,
    this.dependencies = const <SavedPlayerLayoutPreset>[],
  });

  final SavedPlayerLayoutPreset primary;
  final List<SavedPlayerLayoutPreset> dependencies;
}

/// Collects all saved presets referenced via `layoutSwitch` tiles starting
/// from [rootBuckets], using visited ID & content-hash sets to prevent
/// infinite cycles (e.g. A -> B -> A) and duplicates.
List<SavedPlayerLayoutPreset> _collectReferencedSavedPresets({
  required Map<WorkspaceAspectBucket, WorkspaceBucketLayout> rootBuckets,
  WorkspaceStyleConfig rootStyle = const WorkspaceStyleConfig(),
  String? rootId,
  required List<SavedPlayerLayoutPreset> allSavedPresets,
}) {
  if (allSavedPresets.isEmpty) return const <SavedPlayerLayoutPreset>[];
  final byId = <String, SavedPlayerLayoutPreset>{
    for (final p in allSavedPresets) p.id: p,
  };
  final visitedIds = <String>{?rootId};
  final visitedHashes = <String>{
    layoutBucketsContentHash(rootBuckets, style: rootStyle),
  };
  final result = <SavedPlayerLayoutPreset>[];
  final queue = <Map<WorkspaceAspectBucket, WorkspaceBucketLayout>>[rootBuckets];

  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    for (final bucket in WorkspaceAspectBucket.values) {
      final layout = current[bucket];
      if (layout == null) continue;
      for (final tile in layout.tiles) {
        if (tile.type != WorkspaceModuleType.layoutSwitch) continue;
        final targetId = tile.targetLayoutId;
        if (!isSavedPlayerLayoutId(targetId)) continue;
        if (!visitedIds.add(targetId)) continue;
        final dep = byId[targetId];
        if (dep == null) continue;
        final hash = dep.contentHash;
        if (!visitedHashes.add(hash)) continue;
        result.add(dep);
        queue.add(dep.layoutsByBucket);
      }
    }
  }
  return result;
}

/// Encodes a full multi-aspect player layout preset as a compact, clipboard-safe
/// base64 string prefixed with [kPlayerLayoutBase64Prefix]. Any saved presets
/// referenced by `layoutSwitch` tiles are cycle-safely bundled in `deps`.
String encodePlayerLayoutPresetBase64({
  required String name,
  required Map<WorkspaceAspectBucket, WorkspaceBucketLayout> layoutsByBucket,
  WorkspaceStyleConfig style = const WorkspaceStyleConfig(),
  String? rootPresetId,
  List<SavedPlayerLayoutPreset> allSavedPresets =
      const <SavedPlayerLayoutPreset>[],
}) {
  final deps = _collectReferencedSavedPresets(
    rootBuckets: layoutsByBucket,
    rootStyle: style,
    rootId: rootPresetId,
    allSavedPresets: allSavedPresets,
  );
  final payload = <String, dynamic>{
    'v': 1,
    if (rootPresetId != null && isSavedPlayerLayoutId(rootPresetId))
      'id': rootPresetId,
    'name': name.trim().isEmpty ? 'Custom Layout' : name.trim(),
    'hash': layoutBucketsContentHash(layoutsByBucket, style: style),
    if (!style.isDefault) 'style': style.toJson(),
    'buckets': <String, dynamic>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket.id: (layoutsByBucket[bucket] ??
                WorkspaceBucketLayout.preset(
                  WorkspacePreset.foobarStudio,
                  bucket,
                ))
            .toJson(bucket),
    },
    if (deps.isNotEmpty) 'deps': deps.map((d) => d.toJson()).toList(),
  };
  final encoded = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$kPlayerLayoutBase64Prefix$encoded';
}

/// Decodes a clipboard base64 string (or raw JSON) into a
/// [DecodedPlayerLayoutBundle] containing the primary preset plus any
/// cycle-free, hash-deduplicated dependency presets.
DecodedPlayerLayoutBundle? decodePlayerLayoutPresetBundleBase64(
  String raw, {
  String? fallbackName,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  String jsonText = trimmed;
  if (!trimmed.startsWith('{')) {
    var b64 = trimmed;
    if (b64.startsWith(kPlayerLayoutBase64Prefix)) {
      b64 = b64.substring(kPlayerLayoutBase64Prefix.length);
    }
    b64 = b64.replaceAll(RegExp(r'\s+'), '');
    if (b64.isEmpty) return null;
    try {
      final normalized = base64Url.normalize(b64);
      jsonText = utf8.decode(base64Url.decode(normalized));
    } catch (_) {
      try {
        final normalized = base64.normalize(b64);
        jsonText = utf8.decode(base64.decode(normalized));
      } catch (_) {
        return null;
      }
    }
  }

  try {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic>) return null;
    final rawName = decoded['name'];
    final name = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : (fallbackName?.trim().isNotEmpty ?? false)
        ? fallbackName!.trim()
        : 'Imported Layout';
    final rawId = decoded['id'];
    final primaryId = rawId is String && isSavedPlayerLayoutId(rawId)
        ? rawId.trim()
        : SavedPlayerLayoutPreset.makeSavedPresetId(name);

    // Support both `{buckets: {portrait: ...}}` and direct `{portrait: ...}`.
    final sourceBuckets = decoded['buckets'] is Map<String, dynamic>
        ? decoded['buckets'] as Map<String, dynamic>
        : decoded;
    final bucketsMap = <WorkspaceAspectBucket, WorkspaceBucketLayout>{};
    for (final bucket in WorkspaceAspectBucket.values) {
      final entry = sourceBuckets[bucket.id];
      if (entry is! Map<String, dynamic>) continue;
      final parsed = WorkspaceBucketLayout.fromJsonMap(
        entry,
        bucket: bucket,
        allowEmpty: false,
      );
      if (parsed != null) {
        bucketsMap[bucket] = parsed.copyWith(preset: WorkspacePreset.custom);
      }
    }

    // Also support importing a single-bucket JSON (`{tiles: [...], bucket: ...}`).
    if (bucketsMap.isEmpty && decoded['tiles'] is List) {
      final bucketId = decoded['bucket'] is String
          ? decoded['bucket'] as String
          : null;
      final targetBucket = WorkspaceAspectBucket.values.firstWhere(
        (b) => b.id == bucketId,
        orElse: () => WorkspaceAspectBucket.landscape,
      );
      final parsed = WorkspaceBucketLayout.fromJsonMap(
        decoded,
        bucket: targetBucket,
        allowEmpty: false,
      );
      if (parsed != null) {
        bucketsMap[targetBucket] = parsed.copyWith(
          preset: WorkspacePreset.custom,
        );
      }
    }

    if (bucketsMap.isEmpty) return null;
    for (final bucket in WorkspaceAspectBucket.values) {
      bucketsMap.putIfAbsent(
        bucket,
        () => WorkspaceBucketLayout.preset(WorkspacePreset.foobarStudio, bucket),
      );
    }
    final primary = SavedPlayerLayoutPreset(
      id: primaryId,
      name: name,
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        bucketsMap,
      ),
      style: WorkspaceStyleConfig.fromJson(decoded['style']),
    );

    final deps = <SavedPlayerLayoutPreset>[];
    final seenHashes = <String>{primary.contentHash};
    final seenIds = <String>{primary.id};
    final rawDeps = decoded['deps'];
    if (rawDeps is List) {
      for (final item in rawDeps) {
        if (item is! Map<String, dynamic>) continue;
        final dep = SavedPlayerLayoutPreset.fromJson(item);
        if (dep == null) continue;
        if (seenIds.contains(dep.id) || seenHashes.contains(dep.contentHash)) {
          continue;
        }
        seenIds.add(dep.id);
        seenHashes.add(dep.contentHash);
        deps.add(dep);
      }
    }

    return DecodedPlayerLayoutBundle(
      primary: primary,
      dependencies: List<SavedPlayerLayoutPreset>.unmodifiable(deps),
    );
  } catch (_) {
    return null;
  }
}

/// Decodes a clipboard base64 string (with or without
/// [kPlayerLayoutBase64Prefix]) or raw JSON preset into its primary
/// [SavedPlayerLayoutPreset]. Returns `null` if malformed or invalid.
SavedPlayerLayoutPreset? decodePlayerLayoutPresetBase64(
  String raw, {
  String? fallbackName,
}) => decodePlayerLayoutPresetBundleBase64(
  raw,
  fallbackName: fallbackName,
)?.primary;

/// Encodes the full per-aspect-bucket map and saved presets for KvSettings.
String encodeLayoutsByAspectJson(WorkspaceLayoutState state) {
  final map = <String, dynamic>{
    for (final bucket in WorkspaceAspectBucket.values)
      bucket.id: state.layoutFor(bucket).toJson(bucket),
    if (state.savedPresets.isNotEmpty)
      'savedPresets': state.savedPresets.map((p) => p.toJson()).toList(),
    'seededDefaults': state.seededDefaults,
    'seededDefaultsVersion': state.seededDefaultsVersion,
  };
  return jsonEncode(map);
}

/// Decodes the full per-aspect-bucket map and saved presets from KvSettings JSON.
WorkspaceLayoutState? decodeLayoutsByAspectJson(String raw) {
  if (raw.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    final seededDefaults = decoded['seededDefaults'] == true;
    final rawSeededVersion = decoded['seededDefaultsVersion'];
    final int seededDefaultsVersion;
    if (rawSeededVersion is int) {
      seededDefaultsVersion = rawSeededVersion;
    } else if (rawSeededVersion is num) {
      seededDefaultsVersion = rawSeededVersion.round();
    } else {
      seededDefaultsVersion = seededDefaults ? 1 : 0;
    }
    var state = WorkspaceLayoutState(
      layoutsByBucket: WorkspaceLayoutState.defaults(
        loaded: true,
      ).layoutsByBucket,
      savedPresets: const <SavedPlayerLayoutPreset>[],
      loaded: true,
      seededDefaults: seededDefaults,
      seededDefaultsVersion: seededDefaultsVersion,
    );
    var parsedAny = false;
    var parsedLandscape = false;
    for (final bucket in WorkspaceAspectBucket.values) {
      final entry = decoded[bucket.id];
      if (entry is! Map<String, dynamic>) continue;
      final layout = WorkspaceBucketLayout.fromJsonMap(entry, bucket: bucket);
      if (layout != null) {
        state = state.withBucketLayout(bucket, layout, loaded: true);
        parsedAny = true;
        if (bucket == WorkspaceAspectBucket.landscape) {
          parsedLandscape = true;
        }
      }
    }
    if (!parsedLandscape) {
      final legacyEntry = decoded['ultrawide'] ?? decoded['square'];
      if (legacyEntry is Map<String, dynamic>) {
        final layout = WorkspaceBucketLayout.fromJsonMap(
          legacyEntry,
          bucket: WorkspaceAspectBucket.landscape,
        );
        if (layout != null) {
          state = state.withBucketLayout(
            WorkspaceAspectBucket.landscape,
            layout,
            loaded: true,
          );
          parsedAny = true;
        }
      }
    }
    final rawSaved = decoded['savedPresets'];
    if (rawSaved is List) {
      final parsedPresets = <SavedPlayerLayoutPreset>[];
      final seenIds = <String>{};
      for (final item in rawSaved) {
        if (item is! Map<String, dynamic>) continue;
        final preset = SavedPlayerLayoutPreset.fromJson(item);
        if (preset != null && seenIds.add(preset.id)) {
          parsedPresets.add(preset);
        }
      }
      if (parsedPresets.isNotEmpty) {
        state = state.withSavedPresets(parsedPresets, loaded: true);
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

  static const Set<String> _v2RestoredDefaultIds = <String>{
    'saved:preset_immersive',
    'saved:preset_docked_specs',
    'saved:preset_sub_lyrics',
  };

  (WorkspaceLayoutState, bool) _seedDefaultsIfNeeded(
    WorkspaceLayoutState parsed,
  ) {
    if (parsed.seededDefaults &&
        parsed.seededDefaultsVersion >= kCurrentSeededDefaultsVersion) {
      return (parsed, false);
    }

    final merged = List<SavedPlayerLayoutPreset>.of(parsed.savedPresets);
    final allDefaults = defaultSeededPlayerLayoutPresets();

    if (!parsed.seededDefaults) {
      // Brand new or legacy unseeded state: seed all defaults without
      // duplicating existing presets.
      final existingIds = merged.map((p) => p.id).toSet();
      final existingNames = merged.map((p) => p.name.toLowerCase()).toSet();
      for (final preset in allDefaults) {
        if (existingIds.contains(preset.id) ||
            existingNames.contains(preset.name.toLowerCase())) {
          continue;
        }
        merged.add(preset);
        existingIds.add(preset.id);
        existingNames.add(preset.name.toLowerCase());
      }
      return (
        parsed.withSavedPresets(
          merged,
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: kCurrentSeededDefaultsVersion,
        ),
        true,
      );
    }

    if (parsed.seededDefaultsVersion < 2) {
      // Upgrading from v1 (v0.0.31) -> v2:
      // 1. If `saved:preset_lyrics_focus` is still named `_Lyrics`, rename it
      //    back to `Lyrics Focus` so it becomes a primary layout again and frees
      //    the `_Lyrics` name for the dedicated `saved:preset_sub_lyrics` sub-layout.
      final lyricsFocusIdx = merged.indexWhere(
        (p) => p.id == 'saved:preset_lyrics_focus',
      );
      if (lyricsFocusIdx >= 0 &&
          merged[lyricsFocusIdx].name.trim().toLowerCase() == '_lyrics') {
        final hasLyricsFocusName = merged.any(
          (p) => p.name.trim().toLowerCase() == 'lyrics focus',
        );
        if (!hasLyricsFocusName) {
          merged[lyricsFocusIdx] = merged[lyricsFocusIdx].copyWith(
            name: 'Lyrics Focus',
          );
        }
      }

      // 2. Merge ONLY the newly restored v2 defaults — never re-add v1 defaults
      //    that the user intentionally deleted.
      final existingIds = merged.map((p) => p.id).toSet();
      final existingNames = merged.map((p) => p.name.toLowerCase()).toSet();
      for (final preset in allDefaults) {
        if (!_v2RestoredDefaultIds.contains(preset.id)) continue;
        if (existingIds.contains(preset.id) ||
            existingNames.contains(preset.name.toLowerCase())) {
          continue;
        }
        merged.add(preset);
        existingIds.add(preset.id);
        existingNames.add(preset.name.toLowerCase());
      }
    }

    if (parsed.seededDefaultsVersion < 3) {
      // Upgrading from v2 -> v3:
      // Refresh pre-installed default presets to use transparent borderless
      // tiles so they float cleanly over the layout background without
      // clobbering user-created presets or custom tile arrangements.
      final defaultIds = allDefaults.map((p) => p.id).toSet();
      for (var i = 0; i < merged.length; i++) {
        final preset = merged[i];
        if (!defaultIds.contains(preset.id)) continue;
        final nextBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
          for (final bucket in WorkspaceAspectBucket.values)
            bucket: preset.layoutFor(bucket).copyWith(
              tiles: _transparentBorderlessTiles(preset.layoutFor(bucket).tiles),
            ),
        };
        merged[i] = preset.copyWith(
          layoutsByBucket:
              Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
                nextBuckets,
              ),
          style: preset.style.copyWith(
            surfaceMode: WorkspaceSurfaceMode.transparent,
          ),
        );
      }
    }

    if (parsed.seededDefaultsVersion < 4) {
      // Upgrading from v3 -> v4:
      // Refresh upgraded non-boxy editorial built-in presets with layered
      // overlap, bleed, spacing/radius tokens, and per-tile visualizer configs
      // without touching user-created presets or unrelated defaults.
      const v4EditorialIds = <String>{
        'saved:preset_immersive',
        'saved:preset_minimal',
        'saved:preset_deck',
        'saved:preset_lyrics_focus',
        'saved:preset_audio_engineer',
      };
      final defaultsById = <String, SavedPlayerLayoutPreset>{
        for (final preset in allDefaults) preset.id: preset,
      };
      for (var i = 0; i < merged.length; i++) {
        final preset = merged[i];
        if (!v4EditorialIds.contains(preset.id)) continue;
        final fresh = defaultsById[preset.id];
        if (fresh != null) {
          merged[i] = fresh;
        }
      }
    }

    if (parsed.seededDefaultsVersion < 6) {
      // Upgrading from v4/v5 -> v6:
      // Replace all pre-installed `saved:preset_*` presets with the v6
      // defaults (inline spotlight/caption lyrics + bespoke sub-layouts),
      // remove any obsolete `saved:preset_*` IDs no longer in the fresh
      // defaults, add any newly introduced `saved:preset_*` sub-layouts
      // referenced by kept presets, and preserve all custom user presets
      // untouched.
      final defaultsById = <String, SavedPlayerLayoutPreset>{
        for (final preset in allDefaults) preset.id: preset,
      };
      final nextMerged = <SavedPlayerLayoutPreset>[];
      final seenIds = <String>{};
      for (final preset in merged) {
        if (preset.id.startsWith('${kSavedPlayerLayoutPrefix}preset_')) {
          final fresh = defaultsById[preset.id];
          if (fresh != null && seenIds.add(fresh.id)) {
            nextMerged.add(fresh);
          }
        } else {
          if (seenIds.add(preset.id)) {
            nextMerged.add(preset);
          }
        }
      }

      // Ensure any bespoke `saved:preset_*` sub-layout referenced by a kept
      // seeded preset (via layoutSwitch or lyricsTapTarget) is also present.
      var cursor = 0;
      while (cursor < nextMerged.length) {
        final preset = nextMerged[cursor++];
        if (!preset.id.startsWith('${kSavedPlayerLayoutPrefix}preset_')) {
          continue;
        }
        for (final bucket in WorkspaceAspectBucket.values) {
          for (final tile in preset.layoutFor(bucket).tiles) {
            final targets = <String>[
              if (tile.type == WorkspaceModuleType.layoutSwitch)
                tile.targetLayoutId,
              if (tile.type == WorkspaceModuleType.lyrics &&
                  tile.lyricsTapTarget != null)
                tile.lyricsTapTarget!,
            ];
            for (final target in targets) {
              if (target.startsWith('${kSavedPlayerLayoutPrefix}preset_') &&
                  !seenIds.contains(target)) {
                final sub = defaultsById[target];
                if (sub != null) {
                  seenIds.add(sub.id);
                  nextMerged.add(sub);
                }
              }
            }
          }
        }
      }

      merged
        ..clear()
        ..addAll(nextMerged);
    }

    if (parsed.seededDefaultsVersion < 7) {
      // Upgrading from v6 (or earlier) -> v7:
      // Add the restored `Immersive` (`saved:preset_classic_immersive`) preset
      // right alongside `Lumina` without disturbing any existing or custom
      // presets.
      const v7AddedId = 'saved:preset_classic_immersive';
      final hasId = merged.any((p) => p.id == v7AddedId);
      final hasName = merged.any(
        (p) => p.name.trim().toLowerCase() == 'immersive',
      );
      if (!hasId && !hasName) {
        final immersive = allDefaults
            .where((p) => p.id == v7AddedId)
            .firstOrNull;
        if (immersive != null) {
          final luminaIdx = merged.indexWhere(
            (p) => p.id == 'saved:preset_immersive',
          );
          if (luminaIdx >= 0) {
            merged.insert(luminaIdx + 1, immersive);
          } else {
            merged.insert(0, immersive);
          }
        }
      }
    }

    return (
      parsed.withSavedPresets(
        merged,
        loaded: true,
        seededDefaults: true,
        seededDefaultsVersion: kCurrentSeededDefaultsVersion,
      ),
      true,
    );
  }

  void _fallbackActiveLayoutIfRemoved(WorkspaceLayoutState next) {
    if (!ref.mounted) return;
    try {
      final active = ref.read(settingsProvider).expandedPlayerLayout;
      if (active.startsWith('${kSavedPlayerLayoutPrefix}preset_') &&
          next.savedPresetById(active) == null &&
          next.savedPresetById('saved:preset_immersive') != null) {
        ref
            .read(settingsProvider.notifier)
            .setExpandedPlayerLayout('saved:preset_immersive');
      }
    } catch (_) {
      // Ignore if settingsProvider is unavailable in isolated unit tests.
    }
  }

  void _applySyncedJson(String raw) {
    if (!ref.mounted || raw.isEmpty) return;
    final parsed = decodeLayoutsByAspectJson(raw);
    if (parsed != null) {
      final (next, didSeed) = _seedDefaultsIfNeeded(parsed);
      state = next;
      if (didSeed) {
        _fallbackActiveLayoutIfRemoved(next);
        unawaited(_persist(next));
      }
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
          final (next, didSeed) = _seedDefaultsIfNeeded(parsed);
          state = next;
          if (didSeed) {
            _fallbackActiveLayoutIfRemoved(next);
            unawaited(_persist(next));
          }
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

  /// Updates the per-tile [config] map (background style, border, title mode,
  /// lyrics-only mode, etc.) and marks the bucket as custom.
  void updateTileConfig(
    WorkspaceAspectBucket bucket,
    String tileId,
    Map<String, dynamic> config,
  ) {
    final currentLayout = state.layoutFor(bucket);
    final idx = currentLayout.tiles.indexWhere((t) => t.id == tileId);
    if (idx < 0) return;
    final cleaned = <String, dynamic>{};
    for (final entry in config.entries) {
      if (entry.value != null) cleaned[entry.key] = entry.value;
    }
    final updatedTile = currentLayout.tiles[idx].copyWith(
      config: Map<String, dynamic>.unmodifiable(cleaned),
    );
    if (updatedTile == currentLayout.tiles[idx]) return;
    _loadGeneration++;
    final updated = List<WorkspaceTile>.of(currentLayout.tiles);
    updated[idx] = updatedTile;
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

  /// Applies [preset] across all aspect buckets so editing starts cleanly from
  /// that preset on every screen shape.
  void selectPresetAllBuckets(WorkspacePreset preset) {
    if (preset == WorkspacePreset.custom) return;
    _loadGeneration++;
    final nextBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket: WorkspaceBucketLayout.preset(preset, bucket),
    };
    final next = state.withAllBuckets(nextBuckets, loaded: true);
    state = next;
    unawaited(_persist(next));
  }

  /// Creates a brand new layout preset (blank starter with artwork + transport
  /// when [buckets] is `null`, or cloned buckets). Ensures a `_` prefix when
  /// [isSubLayout] is `true`, persists immediately, and returns the created
  /// preset.
  SavedPlayerLayoutPreset createLayoutPreset({
    required String name,
    Map<WorkspaceAspectBucket, WorkspaceBucketLayout>? buckets,
    WorkspaceStyleConfig style = const WorkspaceStyleConfig(),
    bool isSubLayout = false,
  }) {
    var trimmed = name.trim();
    if (trimmed.isEmpty) {
      trimmed = isSubLayout ? '_New Layout' : 'New Layout';
    } else if (isSubLayout && !isSubLayoutName(trimmed)) {
      trimmed = '_$trimmed';
    }
    var candidateId = SavedPlayerLayoutPreset.makeSavedPresetId(trimmed);
    var counter = 2;
    while (state.savedPresets.any((p) => p.id == candidateId)) {
      candidateId = SavedPlayerLayoutPreset.makeSavedPresetId(
        trimmed,
        disambiguator: counter++,
      );
    }
    final starter = _blankStarterBuckets();
    final normalizedBuckets = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket: (buckets?[bucket] ?? starter[bucket]!).copyWith(
          preset: WorkspacePreset.custom,
        ),
    };
    _loadGeneration++;
    final created = SavedPlayerLayoutPreset(
      id: candidateId,
      name: trimmed,
      layoutsByBucket:
          Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
            normalizedBuckets,
          ),
      style: style,
    );
    final nextList = <SavedPlayerLayoutPreset>[...state.savedPresets, created];
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return created;
  }

  /// Updates an existing saved layout preset's [name], [buckets], and/or [style]
  /// in place, persisting immediately and syncing to Onzoku.
  bool updateSavedPreset(
    String presetId, {
    String? name,
    Map<WorkspaceAspectBucket, WorkspaceBucketLayout>? buckets,
    WorkspaceStyleConfig? style,
  }) {
    final idx = state.savedPresets.indexWhere((p) => p.id == presetId);
    if (idx < 0) return false;
    final existing = state.savedPresets[idx];
    final nextName = name != null && name.trim().isNotEmpty
        ? name.trim()
        : existing.name;
    final nextBuckets = buckets == null
        ? existing.layoutsByBucket
        : Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
            <WorkspaceAspectBucket, WorkspaceBucketLayout>{
              for (final bucket in WorkspaceAspectBucket.values)
                bucket: (buckets[bucket] ?? existing.layoutFor(bucket))
                    .copyWith(preset: WorkspacePreset.custom),
            },
          );
    _loadGeneration++;
    final updated = existing.copyWith(
      name: nextName,
      layoutsByBucket: nextBuckets,
      style: style,
    );
    final nextList = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
    nextList[idx] = updated;
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return true;
  }

  /// Updates a saved preset's [WorkspaceStyleConfig] and persists immediately.
  bool updateSavedPresetStyle(String presetId, WorkspaceStyleConfig style) {
    final idx = state.savedPresets.indexWhere((p) => p.id == presetId);
    if (idx < 0) return false;
    final existing = state.savedPresets[idx];
    if (existing.style == style) return true;
    _loadGeneration++;
    final nextList = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
    nextList[idx] = existing.copyWith(style: style);
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return true;
  }

  /// Re-adds any missing pre-installed starter layouts from
  /// [defaultSeededPlayerLayoutPresets] without overwriting user edits.
  /// Returns the number of restored presets.
  int restoreDefaultPresets() {
    final nextList = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
    final existingIds = nextList.map((p) => p.id).toSet();
    final existingNames = nextList.map((p) => p.name.toLowerCase()).toSet();
    var restored = 0;
    for (final preset in defaultSeededPlayerLayoutPresets()) {
      if (existingIds.contains(preset.id) ||
          existingNames.contains(preset.name.toLowerCase())) {
        continue;
      }
      nextList.add(preset);
      existingIds.add(preset.id);
      existingNames.add(preset.name.toLowerCase());
      restored++;
    }
    if (restored > 0 ||
        !state.seededDefaults ||
        state.seededDefaultsVersion < kCurrentSeededDefaultsVersion) {
      _loadGeneration++;
      final next = state.withSavedPresets(
        nextList,
        loaded: true,
        seededDefaults: true,
        seededDefaultsVersion: kCurrentSeededDefaultsVersion,
      );
      state = next;
      unawaited(_persist(next));
    }
    return restored;
  }

  /// Saves the current multi-aspect layout under [name]. If a saved preset
  /// with the same name (case-insensitive) already exists, it is updated in
  /// place. Returns the saved preset.
  SavedPlayerLayoutPreset saveCurrentAsPreset(String name) {
    final trimmed = name.trim().isEmpty ? 'My Layout' : name.trim();
    _loadGeneration++;
    final existingIdx = state.savedPresets.indexWhere(
      (p) => p.name.toLowerCase() == trimmed.toLowerCase(),
    );
    final String id;
    if (existingIdx >= 0) {
      id = state.savedPresets[existingIdx].id;
    } else {
      var candidate = SavedPlayerLayoutPreset.makeSavedPresetId(trimmed);
      var counter = 2;
      while (state.savedPresets.any((p) => p.id == candidate)) {
        candidate = SavedPlayerLayoutPreset.makeSavedPresetId(
          trimmed,
          disambiguator: counter++,
        );
      }
      id = candidate;
    }
    final snapshot = <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket: state.layoutFor(bucket).copyWith(preset: WorkspacePreset.custom),
    };
    final saved = SavedPlayerLayoutPreset(
      id: id,
      name: trimmed,
      layoutsByBucket: Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
        snapshot,
      ),
    );
    final nextList = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
    if (existingIdx >= 0) {
      nextList[existingIdx] = saved;
    } else {
      nextList.add(saved);
    }
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return saved;
  }

  /// Loads a saved preset's per-aspect layouts into the active editor canvas.
  bool applySavedPreset(String id) {
    final preset = state.savedPresetById(id);
    if (preset == null) return false;
    _loadGeneration++;
    final next = state.withAllBuckets(preset.layoutsByBucket, loaded: true);
    state = next;
    unawaited(_persist(next));
    return true;
  }

  /// Deletes a user-saved preset by [id].
  bool deleteSavedPreset(String id) {
    final nextList = state.savedPresets.where((p) => p.id != id).toList();
    if (nextList.length == state.savedPresets.length) return false;
    _loadGeneration++;
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return true;
  }

  /// Renames a user-saved preset by [id] while preserving its ID so existing
  /// `layoutSwitch` buttons pointing to it keep working.
  SavedPlayerLayoutPreset? renameSavedPreset(String id, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return null;
    final idx = state.savedPresets.indexWhere((p) => p.id == id);
    if (idx < 0) return null;
    _loadGeneration++;
    final updated = state.savedPresets[idx].copyWith(name: trimmed);
    final nextList = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
    nextList[idx] = updated;
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return updated;
  }

  /// Duplicates an existing saved preset under a new unique name & ID.
  SavedPlayerLayoutPreset? duplicateSavedPreset(String id) {
    final source = state.savedPresetById(id);
    if (source == null) return null;
    final baseName = '${source.name} Copy';
    var finalName = baseName;
    var counter = 2;
    while (state.savedPresets.any(
      (p) => p.name.toLowerCase() == finalName.toLowerCase(),
    )) {
      finalName = '$baseName $counter';
      counter++;
    }
    var candidateId = SavedPlayerLayoutPreset.makeSavedPresetId(finalName);
    var idCounter = 2;
    while (state.savedPresets.any((p) => p.id == candidateId)) {
      candidateId = SavedPlayerLayoutPreset.makeSavedPresetId(
        finalName,
        disambiguator: idCounter++,
      );
    }
    _loadGeneration++;
    final copy = source.copyWith(id: candidateId, name: finalName);
    final nextList = <SavedPlayerLayoutPreset>[...state.savedPresets, copy];
    final next = state.withSavedPresets(nextList, loaded: true);
    state = next;
    unawaited(_persist(next));
    return copy;
  }

  /// Exports either a saved preset (by [savedPresetId]) or the current active
  /// layout to a clipboard-safe base64 string, automatically bundling any
  /// referenced saved presets (cycle-safe & deduplicated).
  String exportPresetBase64({String? savedPresetId, String? name}) {
    final saved = savedPresetId == null
        ? null
        : state.savedPresetById(savedPresetId);
    if (saved != null) {
      return encodePlayerLayoutPresetBase64(
        name: name ?? saved.name,
        layoutsByBucket: saved.layoutsByBucket,
        style: saved.style,
        rootPresetId: saved.id,
        allSavedPresets: state.savedPresets,
      );
    }
    return encodePlayerLayoutPresetBase64(
      name: name ?? 'Custom Layout',
      layoutsByBucket: state.layoutsByBucket,
      allSavedPresets: state.savedPresets,
    );
  }

  /// Imports a base64 (or JSON) layout preset bundle, hash-deduplicating any
  /// existing presets (and bundled dependencies), remapping `layoutSwitch`
  /// targets cleanly, and applying the primary preset to the active canvas.
  SavedPlayerLayoutPreset? importPresetBase64(
    String raw, {
    String? overrideName,
  }) {
    final bundle = decodePlayerLayoutPresetBundleBase64(
      raw,
      fallbackName: overrideName,
    );
    if (bundle == null) return null;
    _loadGeneration++;

    final nextList = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
    final hashToId = <String, String>{
      for (final p in nextList) p.contentHash: p.id,
    };
    final idRemap = <String, String>{};
    final touchedIds = <String>{};

    SavedPlayerLayoutPreset upsertDedup(
      SavedPlayerLayoutPreset incoming, {
      String? forcedName,
    }) {
      final existingByHashId = hashToId[incoming.contentHash];
      if (existingByHashId != null) {
        idRemap[incoming.id] = existingByHashId;
        return nextList.firstWhere((p) => p.id == existingByHashId);
      }
      final finalName = (forcedName != null && forcedName.trim().isNotEmpty)
          ? forcedName.trim()
          : incoming.name;
      final existingNameIdx = nextList.indexWhere(
        (p) => p.name.toLowerCase() == finalName.toLowerCase(),
      );
      final String assignedId;
      if (existingNameIdx >= 0) {
        assignedId = nextList[existingNameIdx].id;
      } else {
        var candidate = SavedPlayerLayoutPreset.makeSavedPresetId(finalName);
        var counter = 2;
        while (nextList.any((p) => p.id == candidate)) {
          candidate = SavedPlayerLayoutPreset.makeSavedPresetId(
            finalName,
            disambiguator: counter++,
          );
        }
        assignedId = candidate;
      }
      idRemap[incoming.id] = assignedId;
      final stored = incoming.copyWith(id: assignedId, name: finalName);
      if (existingNameIdx >= 0) {
        final previous = nextList[existingNameIdx];
        if (hashToId[previous.contentHash] == previous.id) {
          hashToId.remove(previous.contentHash);
        }
        nextList[existingNameIdx] = stored;
      } else {
        nextList.add(stored);
      }
      hashToId[stored.contentHash] = assignedId;
      touchedIds.add(assignedId);
      return stored;
    }

    // 1. Upsert bundled dependencies first (hash-deduplicated).
    for (final dep in bundle.dependencies) {
      upsertDedup(dep);
    }

    // 2. Upsert primary preset.
    final storedPrimary = upsertDedup(
      bundle.primary,
      forcedName: overrideName,
    );

    // 3. Remap any layoutSwitch targets across newly created/overwritten
    // presets if IDs changed. Never mutate unrelated hash-deduplicated presets.
    if (idRemap.isNotEmpty && touchedIds.isNotEmpty) {
      for (var i = 0; i < nextList.length; i++) {
        if (touchedIds.contains(nextList[i].id)) {
          nextList[i] = nextList[i].remapTargetLayouts(idRemap);
        }
      }
    }

    final finalPrimary = nextList.firstWhere((p) => p.id == storedPrimary.id);
    final next = state.withAllBuckets(
      finalPrimary.layoutsByBucket,
      savedPresets: nextList,
      loaded: true,
    );
    state = next;
    unawaited(_persist(next));
    return finalPrimary;
  }

  /// Updates the optional custom aspect ratio ([width]:[height]) for [bucket]
  /// (and syncs it to [presetId] if provided). Pass null for [width]/[height]
  /// to reset to the bucket's default aspect ratio (`9:16`, `3:4`, `16:9`, `21:9`).
  void updateBucketAspectRatio(
    WorkspaceAspectBucket bucket,
    int? width,
    int? height, {
    String? presetId,
  }) {
    final valid = width != null && height != null && width > 0 && height > 0;
    final current = state.layoutFor(bucket);
    final updatedBucket = valid
        ? current.copyWith(
            customAspectWidth: width.clamp(1, 64),
            customAspectHeight: height.clamp(1, 64),
          )
        : current.copyWith(clearCustomAspect: true);

    var nextPresets = state.savedPresets;
    if (presetId != null) {
      final idx = state.savedPresets.indexWhere((p) => p.id == presetId);
      if (idx >= 0) {
        final target = state.savedPresets[idx];
        final targetBucket = target.layoutFor(bucket);
        final updatedTargetBucket = valid
            ? targetBucket.copyWith(
                customAspectWidth: width.clamp(1, 64),
                customAspectHeight: height.clamp(1, 64),
              )
            : targetBucket.copyWith(clearCustomAspect: true);
        final updatedMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
          target.layoutsByBucket,
        )..[bucket] = updatedTargetBucket;
        nextPresets = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
        nextPresets[idx] = target.copyWith(
          layoutsByBucket:
              Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
                updatedMap,
              ),
        );
      }
    }

    _loadGeneration++;
    final next = state
        .withBucketLayout(
          bucket,
          updatedBucket,
          loaded: true,
        )
        .withSavedPresets(nextPresets, loaded: true);
    state = next;
    unawaited(_persist(next));
  }

  /// Updates whether [bucket] allows overlapping/layered tiles (and syncs to
  /// [presetId] if provided).
  void updateBucketAllowOverlap(
    WorkspaceAspectBucket bucket,
    bool allowOverlap, {
    String? presetId,
  }) {
    final updatedBucket = state.layoutFor(bucket).copyWith(
      allowOverlap: allowOverlap,
    );
    var nextPresets = state.savedPresets;
    if (presetId != null) {
      final idx = state.savedPresets.indexWhere((p) => p.id == presetId);
      if (idx >= 0) {
        final target = state.savedPresets[idx];
        final updatedMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
          target.layoutsByBucket,
        )..[bucket] = target.layoutFor(bucket).copyWith(allowOverlap: allowOverlap);
        nextPresets = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
        nextPresets[idx] = target.copyWith(
          layoutsByBucket:
              Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
                updatedMap,
              ),
        );
      }
    }
    _loadGeneration++;
    final next = state
        .withBucketLayout(bucket, updatedBucket, loaded: true)
        .withSavedPresets(nextPresets, loaded: true);
    state = next;
    unawaited(_persist(next));
  }

  /// Updates the editor snap density (`1`..`4`) for [bucket] without moving or
  /// rounding existing tiles (and syncs to [presetId] if provided).
  void updateBucketGridScale(
    WorkspaceAspectBucket bucket,
    int gridScale, {
    String? presetId,
  }) {
    final safeScale = gridScale.clamp(1, 4);
    final updatedBucket = state.layoutFor(bucket).withGridScale(safeScale);
    var nextPresets = state.savedPresets;
    if (presetId != null) {
      final idx = state.savedPresets.indexWhere((p) => p.id == presetId);
      if (idx >= 0) {
        final target = state.savedPresets[idx];
        final updatedMap = Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.of(
          target.layoutsByBucket,
        )..[bucket] = target.layoutFor(bucket).withGridScale(safeScale);
        nextPresets = List<SavedPlayerLayoutPreset>.of(state.savedPresets);
        nextPresets[idx] = target.copyWith(
          layoutsByBucket:
              Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
                updatedMap,
              ),
        );
      }
    }
    _loadGeneration++;
    final next = state
        .withBucketLayout(bucket, updatedBucket, loaded: true)
        .withSavedPresets(nextPresets, loaded: true);
    state = next;
    unawaited(_persist(next));
  }
}

final workspaceLayoutProvider =
    NotifierProvider<WorkspaceLayoutNotifier, WorkspaceLayoutState>(
      WorkspaceLayoutNotifier.new,
    );
