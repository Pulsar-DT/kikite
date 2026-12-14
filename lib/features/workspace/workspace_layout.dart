import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import 'workspace_style.dart';

export 'workspace_style.dart';

/// KvSettings key for persisting per-aspect-ratio workspace layouts as JSON.
const String kWorkspaceLayoutsByAspectKey = 'workspace.layoutsByAspect';

/// Current schema version for pre-installed default layout preset seeding.
const int kCurrentSeededDefaultsVersion = 2;

/// Aspect-ratio buckets that determine grid dimensions and isolate saved
/// layouts between portrait phones, foldables/tablets, desktop, and ultrawide.
enum WorkspaceAspectBucket {
  portrait(
    id: 'portrait',
    label: 'Portrait',
    cols: 6,
    rows: 12,
    defaultAspectWidth: 9,
    defaultAspectHeight: 16,
  ),
  square(
    id: 'square',
    label: 'Tablet',
    cols: 8,
    rows: 10,
    defaultAspectWidth: 3,
    defaultAspectHeight: 4,
  ),
  landscape(
    id: 'landscape',
    label: 'Landscape',
    cols: 12,
    rows: 8,
    defaultAspectWidth: 16,
    defaultAspectHeight: 9,
  ),
  ultrawide(
    id: 'ultrawide',
    label: 'Ultrawide',
    cols: 16,
    rows: 8,
    defaultAspectWidth: 21,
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
    this.config = const <String, dynamic>{},
  });

  final String id;
  final WorkspaceModuleType type;
  final int col;
  final int row;
  final int colSpan;
  final int rowSpan;

  /// Optional per-tile customization map (background style, custom color,
  /// border visibility, title display mode, lyrics-only mode, etc.).
  final Map<String, dynamic> config;

  String get backgroundStyle =>
      (config['bgStyle'] is String ? config['bgStyle'] as String : 'default');
  String? get customBgHex =>
      config['bgColor'] is String && (config['bgColor'] as String).isNotEmpty
      ? config['bgColor'] as String
      : null;
  bool get showBorder => config['showBorder'] != false;
  bool get showHeader => config['showHeader'] != false;
  String get titleStyle =>
      (config['titleStyle'] is String ? config['titleStyle'] as String : 'below');
  bool get lyricsOnly => config['lyricsOnly'] == true;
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
    return WorkspaceTile(
      id: id,
      type: type,
      col: safeCol,
      row: safeRow,
      colSpan: safeColSpan,
      rowSpan: safeRowSpan,
      config: config,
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
    Map<String, dynamic>? config,
  }) => WorkspaceTile(
    id: id ?? this.id,
    type: type ?? this.type,
    col: col ?? this.col,
    row: row ?? this.row,
    colSpan: colSpan ?? this.colSpan,
    rowSpan: rowSpan ?? this.rowSpan,
    config: config ?? this.config,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type.name,
    'col': col,
    'row': row,
    'colSpan': colSpan,
    'rowSpan': rowSpan,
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
    if (col == null || row == null) return null;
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
      config: parsedConfig,
    ).clamped(cols: cols, rows: rows);
  }

  static int? _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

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
          _configEquals(other.config, config);

  @override
  int get hashCode => Object.hash(
    id,
    type,
    col,
    row,
    colSpan,
    rowSpan,
    Object.hashAllUnordered(
      config.entries.map((e) => Object.hash(e.key, e.value)),
    ),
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
    case WorkspacePreset.streamline:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_stream_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 5,
          rowSpan: 7,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'sq_stream_queue',
          type: WorkspaceModuleType.queue,
          col: 5,
          row: 0,
          colSpan: 3,
          rowSpan: 7,
          config: <String, dynamic>{'bgStyle': 'translucent'},
        ),
        WorkspaceTile(
          id: 'sq_stream_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 7,
          colSpan: 6,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'sq_stream_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 6,
          row: 7,
          colSpan: 2,
          rowSpan: 3,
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
          id: 'sq_pocket_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 8,
          rowSpan: 4,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'sq_pocket_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 4,
          colSpan: 8,
          rowSpan: 2,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'sq_pocket_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 0,
          row: 6,
          colSpan: 4,
          rowSpan: 4,
          config: <String, dynamic>{'lyricsOnly': true},
        ),
        WorkspaceTile(
          id: 'sq_pocket_queue',
          type: WorkspaceModuleType.queue,
          col: 4,
          row: 6,
          colSpan: 4,
          rowSpan: 4,
        ),
      ];
    case WorkspacePreset.deck:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_deck_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
          config: <String, dynamic>{'titleStyle': 'overlay'},
        ),
        WorkspaceTile(
          id: 'sq_deck_queue',
          type: WorkspaceModuleType.queue,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'sq_deck_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 4,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'sq_deck_vis',
          type: WorkspaceModuleType.visualizer,
          col: 0,
          row: 6,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'sq_deck_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 4,
          row: 6,
          colSpan: 4,
          rowSpan: 4,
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
    case WorkspacePreset.streamline:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_stream_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 5,
          rowSpan: 6,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
          },
        ),
        WorkspaceTile(
          id: 'uw_stream_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 5,
          row: 0,
          colSpan: 6,
          rowSpan: 6,
          config: <String, dynamic>{
            'bgStyle': 'transparent',
            'showBorder': false,
            'lyricsOnly': true,
          },
        ),
        WorkspaceTile(
          id: 'uw_stream_queue',
          type: WorkspaceModuleType.queue,
          col: 11,
          row: 0,
          colSpan: 5,
          rowSpan: 6,
          config: <String, dynamic>{'bgStyle': 'translucent'},
        ),
        WorkspaceTile(
          id: 'uw_stream_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 16,
          rowSpan: 2,
        ),
      ];
    case WorkspacePreset.pocket:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_pocket_artwork',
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
          id: 'uw_pocket_transport',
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
          id: 'uw_pocket_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 5,
          row: 0,
          colSpan: 6,
          rowSpan: 8,
          config: <String, dynamic>{
            'bgStyle': 'translucent',
            'lyricsOnly': true,
          },
        ),
        WorkspaceTile(
          id: 'uw_pocket_queue',
          type: WorkspaceModuleType.queue,
          col: 11,
          row: 0,
          colSpan: 5,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'uw_pocket_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 11,
          row: 6,
          colSpan: 5,
          rowSpan: 2,
        ),
      ];
    case WorkspacePreset.deck:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_deck_library',
          type: WorkspaceModuleType.library,
          col: 0,
          row: 0,
          colSpan: 3,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_deck_artwork',
          type: WorkspaceModuleType.artwork,
          col: 3,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
          config: <String, dynamic>{'titleStyle': 'overlay'},
        ),
        WorkspaceTile(
          id: 'uw_deck_transport',
          type: WorkspaceModuleType.transport,
          col: 3,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_deck_vis',
          type: WorkspaceModuleType.visualizer,
          col: 3,
          row: 6,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_deck_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 7,
          row: 0,
          colSpan: 5,
          rowSpan: 8,
        ),
        WorkspaceTile(
          id: 'uw_deck_queue',
          type: WorkspaceModuleType.queue,
          col: 12,
          row: 0,
          colSpan: 4,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'uw_deck_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 12,
          row: 5,
          colSpan: 4,
          rowSpan: 3,
        ),
      ];
  }
}

/// Returns the tailored tile list for the pre-installed `_Queue` sub-layout in
/// [bucket] (artwork + queue + Back layout switch button).
List<WorkspaceTile> _queueViewSubLayoutTiles(WorkspaceAspectBucket bucket) {
  const backConfig = <String, dynamic>{
    'bgStyle': 'translucent',
    'targetLayout': kLayoutSwitchBackTarget,
    'buttonIcon': 'arrow_left',
    'buttonLabel': 'Back',
  };
  switch (bucket) {
    case WorkspaceAspectBucket.portrait:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_qview_back',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 1,
          config: backConfig,
        ),
        WorkspaceTile(
          id: 'p_qview_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 1,
          colSpan: 6,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'p_qview_queue',
          type: WorkspaceModuleType.queue,
          col: 0,
          row: 5,
          colSpan: 6,
          rowSpan: 7,
        ),
      ];
    case WorkspaceAspectBucket.square:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_qview_back',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 1,
          config: backConfig,
        ),
        WorkspaceTile(
          id: 'sq_qview_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 1,
          colSpan: 3,
          rowSpan: 9,
        ),
        WorkspaceTile(
          id: 'sq_qview_queue',
          type: WorkspaceModuleType.queue,
          col: 3,
          row: 0,
          colSpan: 5,
          rowSpan: 10,
        ),
      ];
    case WorkspaceAspectBucket.landscape:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_qview_back',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 1,
          config: backConfig,
        ),
        WorkspaceTile(
          id: 'l_qview_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 1,
          colSpan: 5,
          rowSpan: 7,
        ),
        WorkspaceTile(
          id: 'l_qview_queue',
          type: WorkspaceModuleType.queue,
          col: 5,
          row: 0,
          colSpan: 7,
          rowSpan: 8,
        ),
      ];
    case WorkspaceAspectBucket.ultrawide:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_qview_back',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 1,
          config: backConfig,
        ),
        WorkspaceTile(
          id: 'uw_qview_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 1,
          colSpan: 6,
          rowSpan: 7,
        ),
        WorkspaceTile(
          id: 'uw_qview_queue',
          type: WorkspaceModuleType.queue,
          col: 6,
          row: 0,
          colSpan: 10,
          rowSpan: 8,
        ),
      ];
  }
}

/// Returns a minimal starter multi-aspect layout (artwork + transport) for
/// newly created blank layouts.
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
          ),
          WorkspaceTile(
            id: 'p_starter_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 7,
            colSpan: 6,
            rowSpan: 3,
          ),
        ],
      ),
      WorkspaceAspectBucket.square: const WorkspaceBucketLayout(
        preset: WorkspacePreset.custom,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'sq_starter_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 8,
            rowSpan: 6,
          ),
          WorkspaceTile(
            id: 'sq_starter_transport',
            type: WorkspaceModuleType.transport,
            col: 0,
            row: 6,
            colSpan: 8,
            rowSpan: 3,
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
          ),
          WorkspaceTile(
            id: 'l_starter_transport',
            type: WorkspaceModuleType.transport,
            col: 6,
            row: 2,
            colSpan: 6,
            rowSpan: 4,
          ),
        ],
      ),
      WorkspaceAspectBucket.ultrawide: const WorkspaceBucketLayout(
        preset: WorkspacePreset.custom,
        tiles: <WorkspaceTile>[
          WorkspaceTile(
            id: 'uw_starter_artwork',
            type: WorkspaceModuleType.artwork,
            col: 0,
            row: 0,
            colSpan: 8,
            rowSpan: 8,
          ),
          WorkspaceTile(
            id: 'uw_starter_transport',
            type: WorkspaceModuleType.transport,
            col: 8,
            row: 2,
            colSpan: 8,
            rowSpan: 4,
          ),
        ],
      ),
    },
  );
}

List<WorkspaceTile> _immersivePresetTiles(WorkspaceAspectBucket bucket) {
  const transparentCfg = <String, dynamic>{
    'bgStyle': 'transparent',
    'showBorder': false,
  };
  const lyricsBtnCfg = <String, dynamic>{
    'bgStyle': 'translucent',
    'showBorder': false,
    'targetLayout': 'saved:preset_sub_lyrics',
    'buttonIcon': 'mic',
    'buttonLabel': 'Lyrics',
  };
  const queueBtnCfg = <String, dynamic>{
    'bgStyle': 'translucent',
    'showBorder': false,
    'targetLayout': 'saved:preset_queue_view',
    'buttonIcon': 'list',
    'buttonLabel': 'Queue',
  };

  switch (bucket) {
    case WorkspaceAspectBucket.portrait:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_imm_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 7,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'p_imm_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 7,
          colSpan: 6,
          rowSpan: 3,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'p_imm_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 10,
          colSpan: 3,
          rowSpan: 1,
          config: lyricsBtnCfg,
        ),
        WorkspaceTile(
          id: 'p_imm_btn_queue',
          type: WorkspaceModuleType.layoutSwitch,
          col: 3,
          row: 10,
          colSpan: 3,
          rowSpan: 1,
          config: queueBtnCfg,
        ),
      ];
    case WorkspaceAspectBucket.square:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_imm_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 8,
          rowSpan: 6,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'sq_imm_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 8,
          rowSpan: 3,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'sq_imm_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 9,
          colSpan: 4,
          rowSpan: 1,
          config: lyricsBtnCfg,
        ),
        WorkspaceTile(
          id: 'sq_imm_btn_queue',
          type: WorkspaceModuleType.layoutSwitch,
          col: 4,
          row: 9,
          colSpan: 4,
          rowSpan: 1,
          config: queueBtnCfg,
        ),
      ];
    case WorkspaceAspectBucket.landscape:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_imm_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 8,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'l_imm_transport',
          type: WorkspaceModuleType.transport,
          col: 6,
          row: 1,
          colSpan: 6,
          rowSpan: 4,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'l_imm_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 6,
          row: 6,
          colSpan: 3,
          rowSpan: 1,
          config: lyricsBtnCfg,
        ),
        WorkspaceTile(
          id: 'l_imm_btn_queue',
          type: WorkspaceModuleType.layoutSwitch,
          col: 9,
          row: 6,
          colSpan: 3,
          rowSpan: 1,
          config: queueBtnCfg,
        ),
      ];
    case WorkspaceAspectBucket.ultrawide:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_imm_artwork',
          type: WorkspaceModuleType.artwork,
          col: 1,
          row: 0,
          colSpan: 6,
          rowSpan: 8,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'uw_imm_transport',
          type: WorkspaceModuleType.transport,
          col: 8,
          row: 1,
          colSpan: 7,
          rowSpan: 4,
          config: transparentCfg,
        ),
        WorkspaceTile(
          id: 'uw_imm_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 8,
          row: 6,
          colSpan: 3,
          rowSpan: 1,
          config: lyricsBtnCfg,
        ),
        WorkspaceTile(
          id: 'uw_imm_btn_queue',
          type: WorkspaceModuleType.layoutSwitch,
          col: 12,
          row: 6,
          colSpan: 3,
          rowSpan: 1,
          config: queueBtnCfg,
        ),
      ];
  }
}

List<WorkspaceTile> _dockedSpecsPresetTiles(WorkspaceAspectBucket bucket) {
  const lyricsBtnCfg = <String, dynamic>{
    'bgStyle': 'translucent',
    'showBorder': false,
    'targetLayout': 'saved:preset_sub_lyrics',
    'buttonIcon': 'mic',
    'buttonLabel': 'Lyrics',
  };
  const queueBtnCfg = <String, dynamic>{
    'bgStyle': 'translucent',
    'showBorder': false,
    'targetLayout': 'saved:preset_queue_view',
    'buttonIcon': 'list',
    'buttonLabel': 'Queue',
  };

  switch (bucket) {
    case WorkspaceAspectBucket.portrait:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'p_docked_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 6,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'p_docked_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 5,
          colSpan: 6,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'p_docked_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 7,
          colSpan: 6,
          rowSpan: 3,
        ),
        WorkspaceTile(
          id: 'p_docked_btn_lyrics',
          type: WorkspaceModuleType.layoutSwitch,
          col: 0,
          row: 10,
          colSpan: 3,
          rowSpan: 1,
          config: lyricsBtnCfg,
        ),
        WorkspaceTile(
          id: 'p_docked_btn_queue',
          type: WorkspaceModuleType.layoutSwitch,
          col: 3,
          row: 10,
          colSpan: 3,
          rowSpan: 1,
          config: queueBtnCfg,
        ),
      ];
    case WorkspaceAspectBucket.square:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'sq_docked_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'sq_docked_queue',
          type: WorkspaceModuleType.queue,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 5,
        ),
        WorkspaceTile(
          id: 'sq_docked_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 5,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'sq_docked_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 7,
          colSpan: 8,
          rowSpan: 3,
        ),
      ];
    case WorkspaceAspectBucket.landscape:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'l_docked_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 4,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'l_docked_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 4,
          colSpan: 4,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_docked_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 4,
          row: 0,
          colSpan: 4,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'l_docked_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 8,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'l_docked_queue',
          type: WorkspaceModuleType.queue,
          col: 8,
          row: 0,
          colSpan: 4,
          rowSpan: 8,
        ),
      ];
    case WorkspaceAspectBucket.ultrawide:
      return const <WorkspaceTile>[
        WorkspaceTile(
          id: 'uw_docked_artwork',
          type: WorkspaceModuleType.artwork,
          col: 0,
          row: 0,
          colSpan: 5,
          rowSpan: 4,
        ),
        WorkspaceTile(
          id: 'uw_docked_specs',
          type: WorkspaceModuleType.audioSpecs,
          col: 0,
          row: 4,
          colSpan: 5,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_docked_lyrics',
          type: WorkspaceModuleType.lyrics,
          col: 5,
          row: 0,
          colSpan: 5,
          rowSpan: 6,
        ),
        WorkspaceTile(
          id: 'uw_docked_transport',
          type: WorkspaceModuleType.transport,
          col: 0,
          row: 6,
          colSpan: 10,
          rowSpan: 2,
        ),
        WorkspaceTile(
          id: 'uw_docked_queue',
          type: WorkspaceModuleType.queue,
          col: 10,
          row: 0,
          colSpan: 6,
          rowSpan: 8,
        ),
      ];
  }
}

/// Returns the pre-installed starter layouts seeded as ordinary editable
/// [SavedPlayerLayoutPreset]s with stable `saved:preset_*` IDs across all 4
/// aspect buckets.
List<SavedPlayerLayoutPreset> defaultSeededPlayerLayoutPresets() {
  Map<WorkspaceAspectBucket, WorkspaceBucketLayout> bucketsForPreset(
    WorkspacePreset preset,
  ) => Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
    <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket: WorkspaceBucketLayout.preset(preset, bucket),
    },
  );

  Map<WorkspaceAspectBucket, WorkspaceBucketLayout> bucketsFromBuilder(
    List<WorkspaceTile> Function(WorkspaceAspectBucket) builder,
  ) => Map<WorkspaceAspectBucket, WorkspaceBucketLayout>.unmodifiable(
    <WorkspaceAspectBucket, WorkspaceBucketLayout>{
      for (final bucket in WorkspaceAspectBucket.values)
        bucket: WorkspaceBucketLayout(
          preset: WorkspacePreset.custom,
          tiles: List<WorkspaceTile>.unmodifiable(builder(bucket)),
        ),
    },
  );

  return List<SavedPlayerLayoutPreset>.unmodifiable(<SavedPlayerLayoutPreset>[
    SavedPlayerLayoutPreset(
      id: 'saved:preset_immersive',
      name: 'Immersive',
      layoutsByBucket: bucketsFromBuilder(_immersivePresetTiles),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        accentMode: WorkspaceAccentMode.coverDominant,
        surfaceMode: WorkspaceSurfaceMode.transparent,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_docked_specs',
      name: 'Docked + Specs',
      layoutsByBucket: bucketsFromBuilder(_dockedSpecsPresetTiles),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        accentMode: WorkspaceAccentMode.coverDominant,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_foobar_studio',
      name: 'Studio',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.foobarStudio),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_streamline',
      name: 'Streamline',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.streamline),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.coverDominant,
        accentMode: WorkspaceAccentMode.coverDominant,
        surfaceMode: WorkspaceSurfaceMode.coverTinted,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_pocket',
      name: 'Pocket',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.pocket),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientGradient,
        accentMode: WorkspaceAccentMode.coverDominant,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_deck',
      name: 'Deck',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.deck),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_lyrics_focus',
      name: 'Lyrics Focus',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.lyricsFocus),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        accentMode: WorkspaceAccentMode.coverDominant,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_minimal',
      name: 'Minimal',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.minimal),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_audio_engineer',
      name: 'Audio Engineer',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.audioEngineer),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_sub_lyrics',
      name: '_Lyrics',
      layoutsByBucket: bucketsForPreset(WorkspacePreset.lyricsFocus),
      style: const WorkspaceStyleConfig(
        bgMode: WorkspaceBgMode.ambientBlur,
        accentMode: WorkspaceAccentMode.coverDominant,
      ),
    ),
    SavedPlayerLayoutPreset(
      id: 'saved:preset_queue_view',
      name: '_Queue',
      layoutsByBucket: bucketsFromBuilder(_queueViewSubLayoutTiles),
    ),
  ]);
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

/// Moves [tileId] toward ([targetCol], [targetRow]) in [bucket].
///
/// If moving to the target cell overlaps exactly one sibling tile, swaps their
/// positions (or swaps their exact rectangles when dimensions differ and both
/// fit without overlapping a third tile). Otherwise falls back to
/// [snapTilePosition].
List<WorkspaceTile> swapOrMoveTile(
  List<WorkspaceTile> tiles,
  String tileId,
  int targetCol,
  int targetRow,
  WorkspaceAspectBucket bucket,
) {
  final idx = tiles.indexWhere((t) => t.id == tileId);
  if (idx < 0) return List<WorkspaceTile>.unmodifiable(tiles);

  final tile = tiles[idx];
  final desired = tile
      .copyWith(col: targetCol, row: targetRow)
      .clamped(cols: bucket.cols, rows: bucket.rows);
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
        .clamped(cols: bucket.cols, rows: bucket.rows);
    final swappedOther = other
        .copyWith(col: tile.col, row: tile.row)
        .clamped(cols: bucket.cols, rows: bucket.rows);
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
          .clamped(cols: bucket.cols, rows: bucket.rows);
      final rectOther = other
          .copyWith(
            col: tile.col,
            row: tile.row,
            colSpan: tile.colSpan,
            rowSpan: tile.rowSpan,
          )
          .clamped(cols: bucket.cols, rows: bucket.rows);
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
    cols: bucket.cols,
    rows: bucket.rows,
  );
  final next = List<WorkspaceTile>.of(tiles);
  next[idx] = snapped;
  return List<WorkspaceTile>.unmodifiable(next);
}

/// Adds a new tile of [type] to [tiles] in [bucket], making room if the grid is
/// full:
/// 1. Uses a free non-overlapping slot if one exists.
/// 2. If [replaceTileId] is provided, replaces that tile's slot.
/// 3. Otherwise splits the largest splittable tile in half (preferring
///    non-`layoutSwitch` tiles with `colSpan >= 4` or `rowSpan >= 4`).
///
/// Returns `null` if no free slot exists and no tile can be split.
List<WorkspaceTile>? addModuleMakingRoom(
  List<WorkspaceTile> tiles,
  WorkspaceModuleType type,
  WorkspaceAspectBucket bucket, {
  String? replaceTileId,
}) {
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
    cols: bucket.cols,
    rows: bucket.rows,
  );
  if (free != null) {
    return List<WorkspaceTile>.unmodifiable(<WorkspaceTile>[...tiles, free]);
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
      ).clamped(cols: bucket.cols, rows: bucket.rows);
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

/// A single bucket's active preset and tile arrangement.
@immutable
class WorkspaceBucketLayout {
  const WorkspaceBucketLayout({
    required this.preset,
    required this.tiles,
    this.customAspectWidth,
    this.customAspectHeight,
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
  final int? customAspectWidth;
  final int? customAspectHeight;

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

  WorkspaceBucketLayout copyWith({
    WorkspacePreset? preset,
    List<WorkspaceTile>? tiles,
    int? customAspectWidth,
    int? customAspectHeight,
    bool clearCustomAspect = false,
  }) => WorkspaceBucketLayout(
    preset: preset ?? this.preset,
    tiles: tiles != null ? List<WorkspaceTile>.unmodifiable(tiles) : this.tiles,
    customAspectWidth: clearCustomAspect
        ? null
        : (customAspectWidth ?? this.customAspectWidth),
    customAspectHeight: clearCustomAspect
        ? null
        : (customAspectHeight ?? this.customAspectHeight),
  );

  Map<String, dynamic> toJson(WorkspaceAspectBucket bucket) => <String, dynamic>{
    'version': 2,
    'bucket': bucket.id,
    'cols': bucket.cols,
    'rows': bucket.rows,
    'preset': preset.id,
    if (hasCustomAspect) 'aspectW': customAspectWidth,
    if (hasCustomAspect) 'aspectH': customAspectHeight,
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

    if (rawTiles.isEmpty) {
      if (!allowEmpty) return null;
      return WorkspaceBucketLayout(
        preset: preset,
        tiles: const <WorkspaceTile>[],
        customAspectWidth: customW,
        customAspectHeight: customH,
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
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WorkspaceBucketLayout) return false;
    if (other.preset != preset ||
        other.customAspectWidth != customAspectWidth ||
        other.customAspectHeight != customAspectHeight ||
        other.tiles.length != tiles.length) {
      return false;
    }
    for (var i = 0; i < tiles.length; i++) {
      if (other.tiles[i] != tiles[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(preset, Object.hashAll(tiles));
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
    return savedPresetById('${kSavedPlayerLayoutPrefix}preset_$trimmed');
  }

  /// Returns the [WorkspaceStyleConfig] of the preset matching [activeLayoutId],
  /// or default style if no saved preset matches.
  WorkspaceStyleConfig activeStyleFor(String? activeLayoutId) =>
      activePresetFor(activeLayoutId)?.style ?? const WorkspaceStyleConfig();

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
    for (final bucket in WorkspaceAspectBucket.values) {
      final entry = decoded[bucket.id];
      if (entry is! Map<String, dynamic>) continue;
      final layout = WorkspaceBucketLayout.fromJsonMap(entry, bucket: bucket);
      if (layout != null) {
        state = state.withBucketLayout(bucket, layout, loaded: true);
        parsedAny = true;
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

  void _applySyncedJson(String raw) {
    if (!ref.mounted || raw.isEmpty) return;
    final parsed = decodeLayoutsByAspectJson(raw);
    if (parsed != null) {
      final (next, didSeed) = _seedDefaultsIfNeeded(parsed);
      state = next;
      if (didSeed) {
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
}

final workspaceLayoutProvider =
    NotifierProvider<WorkspaceLayoutNotifier, WorkspaceLayoutState>(
      WorkspaceLayoutNotifier.new,
    );
