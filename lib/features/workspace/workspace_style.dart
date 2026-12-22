import 'package:kikite/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/ambience.dart';
import '../../core/theme/tokens.dart';

/// Background rendering mode for a modular workspace preset.
enum WorkspaceBgMode {
  theme('theme', 'Theme'),
  ambientBlur('ambient_blur', 'Ambient Blur'),
  coverBlur('cover_blur', 'Cover Blur'),
  ambientGradient('ambient_gradient', 'Ambient Gradient'),
  coverDominant('cover_dominant', 'Cover Dominant'),
  coverSecondary('cover_secondary', 'Cover Secondary'),
  staticColor('static_color', 'Static Color');

  const WorkspaceBgMode(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceBgMode.theme => l10n.settingsTheme,
    WorkspaceBgMode.ambientBlur => l10n.wsStyleAmbientBlur,
    WorkspaceBgMode.coverBlur => l10n.wsStyleCoverBlur,
    WorkspaceBgMode.ambientGradient => l10n.wsStyleAmbientGradient,
    WorkspaceBgMode.coverDominant => l10n.wsStyleCoverDominant,
    WorkspaceBgMode.coverSecondary => l10n.wsStyleCoverSecondary,
    WorkspaceBgMode.staticColor => l10n.wsStyleStaticColor,
  };

  static WorkspaceBgMode fromId(String? id) {
    if (id == null) return WorkspaceBgMode.theme;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceBgMode.theme;
  }
}

/// Surface / card coloring mode for tiles inside a modular workspace preset.
enum WorkspaceSurfaceMode {
  theme('theme', 'Theme'),
  coverTinted('cover_tinted', 'Cover Tinted'),
  transparent('transparent', 'Transparent'),
  staticColor('static_color', 'Static Color');

  const WorkspaceSurfaceMode(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceSurfaceMode.theme => l10n.settingsTheme,
    WorkspaceSurfaceMode.coverTinted => l10n.wsStyleCoverTinted,
    WorkspaceSurfaceMode.transparent => l10n.wsStyleTransparent,
    WorkspaceSurfaceMode.staticColor => l10n.wsStyleStaticColor,
  };

  static WorkspaceSurfaceMode fromId(String? id) {
    if (id == null) return WorkspaceSurfaceMode.theme;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceSurfaceMode.theme;
  }
}

/// Accent coloring mode for interactive controls inside a modular workspace preset.
enum WorkspaceAccentMode {
  theme('theme', 'Theme'),
  coverDominant('cover_dominant', 'Cover Dominant'),
  coverSecondary('cover_secondary', 'Cover Secondary'),
  staticColor('static_color', 'Static Color');

  const WorkspaceAccentMode(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceAccentMode.theme => l10n.settingsTheme,
    WorkspaceAccentMode.coverDominant => l10n.wsStyleCoverDominant,
    WorkspaceAccentMode.coverSecondary => l10n.wsStyleCoverSecondary,
    WorkspaceAccentMode.staticColor => l10n.wsStyleStaticColor,
  };

  static WorkspaceAccentMode fromId(String? id) {
    if (id == null) return WorkspaceAccentMode.theme;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceAccentMode.theme;
  }
}

/// Foreground (text & icon) coloring mode for a modular workspace preset.
enum WorkspaceForegroundMode {
  auto('auto', 'Auto Contrast'),
  theme('theme', 'Theme'),
  staticColor('static_color', 'Static Color');

  const WorkspaceForegroundMode(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceForegroundMode.auto => l10n.wsStyleAutoContrast,
    WorkspaceForegroundMode.theme => l10n.settingsTheme,
    WorkspaceForegroundMode.staticColor => l10n.wsStyleStaticColor,
  };

  static WorkspaceForegroundMode fromId(String? id) {
    if (id == null) return WorkspaceForegroundMode.auto;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceForegroundMode.auto;
  }
}

/// Top header chrome mode for a modular workspace preset inside the player.
enum WorkspaceHeaderStyle {
  standard('standard', 'Standard'),
  minimal('minimal', 'Minimal'),
  hidden('hidden', 'Hidden');

  const WorkspaceHeaderStyle(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceHeaderStyle.standard => l10n.wsStyleStandard,
    WorkspaceHeaderStyle.minimal => l10n.wsPresetMinimal,
    WorkspaceHeaderStyle.hidden => l10n.wsStyleHidden,
  };

  static WorkspaceHeaderStyle fromId(String? id) {
    if (id == null) return WorkspaceHeaderStyle.standard;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceHeaderStyle.standard;
  }
}

/// Bottom pull-out queue drawer bar visibility mode for a modular preset.
enum WorkspaceBottomDrawerMode {
  auto('auto', 'Auto'),
  always('always', 'Always'),
  never('never', 'Never');

  const WorkspaceBottomDrawerMode(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceBottomDrawerMode.auto => l10n.commonAuto,
    WorkspaceBottomDrawerMode.always => l10n.wsStyleAlways,
    WorkspaceBottomDrawerMode.never => l10n.sharesNever,
  };

  static WorkspaceBottomDrawerMode fromId(String? id) {
    if (id == null) return WorkspaceBottomDrawerMode.auto;
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceBottomDrawerMode.auto;
  }
}

/// Background coloring mode for the modular pull-out bar and queue/lyrics drawer.
enum WorkspaceDrawerBgMode {
  auto('auto', 'Auto'),
  coverTinted('cover_tinted', 'Cover Tinted'),
  transparent('transparent', 'Transparent'),
  staticColor('static_color', 'Static Color');

  const WorkspaceDrawerBgMode(this.id, this.label);

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    WorkspaceDrawerBgMode.auto => l10n.commonAuto,
    WorkspaceDrawerBgMode.coverTinted => l10n.wsStyleCoverTinted,
    WorkspaceDrawerBgMode.transparent => l10n.wsStyleTransparent,
    WorkspaceDrawerBgMode.staticColor => l10n.wsStyleStaticColor,
  };

  static WorkspaceDrawerBgMode fromId(String? id) {
    if (id == null) return WorkspaceDrawerBgMode.auto;
    switch (id) {
      case 'coverTinted':
        return WorkspaceDrawerBgMode.coverTinted;
      case 'staticColor':
        return WorkspaceDrawerBgMode.staticColor;
    }
    for (final value in values) {
      if (value.id == id) return value;
    }
    return WorkspaceDrawerBgMode.auto;
  }
}

/// Safely parses a hex color string (`#RGB`, `#RRGGBB`, or `#AARRGGBB`, with
/// optional `#` or `0x` prefix). Returns `null` if invalid.
Color? parseWorkspaceHexColor(String? hex) {
  if (hex == null) return null;
  var cleaned = hex.trim();
  if (cleaned.isEmpty) return null;
  if (cleaned.startsWith('#')) {
    cleaned = cleaned.substring(1);
  } else if (cleaned.startsWith('0x') || cleaned.startsWith('0X')) {
    cleaned = cleaned.substring(2);
  }
  if (cleaned.length == 3) {
    final r = cleaned[0];
    final g = cleaned[1];
    final b = cleaned[2];
    cleaned = 'FF$r$r$g$g$b$b';
  } else if (cleaned.length == 6) {
    cleaned = 'FF$cleaned';
  } else if (cleaned.length != 8) {
    return null;
  }
  final parsed = int.tryParse(cleaned, radix: 16);
  if (parsed == null) return null;
  return Color(parsed);
}

String? _normalizeHex(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Per-preset coloring and ambience configuration for a [SavedPlayerLayoutPreset].
@immutable
class WorkspaceStyleConfig {
  const WorkspaceStyleConfig({
    this.bgMode = WorkspaceBgMode.theme,
    this.bgHex,
    this.bgScrim = defaultBgScrim,
    this.bgBlur,
    this.surfaceMode = WorkspaceSurfaceMode.theme,
    this.surfaceHex,
    this.accentMode = WorkspaceAccentMode.theme,
    this.accentHex,
    this.foregroundMode = WorkspaceForegroundMode.auto,
    this.foregroundHex,
    this.canvasPadding = defaultCanvasPadding,
    this.tileGap = defaultTileGap,
    this.tileRadius = defaultTileRadius,
    this.headerStyle = WorkspaceHeaderStyle.standard,
    this.bottomDrawerMode = WorkspaceBottomDrawerMode.auto,
    this.drawerBgMode = WorkspaceDrawerBgMode.auto,
    this.drawerBgHex,
    this.drawerFgHex,
    this.drawerAccentHex,
    this.drawerOpacity = defaultDrawerOpacity,
    this.drawerRadius = defaultDrawerRadius,
  });

  static const double defaultBgScrim = 0.45;
  static const double minBgScrim = 0.0;
  static const double maxBgScrim = 0.9;

  static const double defaultBgBlur = kDefaultCoverBlurSigma;
  static const double minBgBlur = 0.0;
  static const double maxBgBlur = 48.0;

  static const double defaultCanvasPadding = 0.0;
  static const double minCanvasPadding = 0.0;
  static const double maxCanvasPadding = 40.0;

  static const double defaultTileGap = 0.0;
  static const double minTileGap = 0.0;
  static const double maxTileGap = 28.0;

  static const double defaultTileRadius = 0.0;
  static const double minTileRadius = 0.0;
  static const double maxTileRadius = 28.0;

  static const double defaultDrawerOpacity = 0.92;
  static const double minDrawerOpacity = 0.2;
  static const double maxDrawerOpacity = 1.0;

  static const double defaultDrawerRadius = 24.0;
  static const double minDrawerRadius = 0.0;
  static const double maxDrawerRadius = 32.0;

  final WorkspaceBgMode bgMode;
  final String? bgHex;
  final double bgScrim;
  final double? bgBlur;
  final WorkspaceSurfaceMode surfaceMode;
  final String? surfaceHex;
  final WorkspaceAccentMode accentMode;
  final String? accentHex;
  final WorkspaceForegroundMode foregroundMode;
  final String? foregroundHex;
  final double canvasPadding;
  final double tileGap;
  final double tileRadius;
  final WorkspaceHeaderStyle headerStyle;
  final WorkspaceBottomDrawerMode bottomDrawerMode;
  final WorkspaceDrawerBgMode drawerBgMode;
  final String? drawerBgHex;
  final String? drawerFgHex;
  final String? drawerAccentHex;
  final double drawerOpacity;
  final double drawerRadius;

  double get clampedBgScrim => bgScrim.clamp(minBgScrim, maxBgScrim);
  double? get clampedBgBlur =>
      bgBlur?.clamp(minBgBlur, maxBgBlur).toDouble();
  double get effectiveBgBlur =>
      (bgBlur ?? defaultBgBlur).clamp(minBgBlur, maxBgBlur).toDouble();
  double get clampedCanvasPadding =>
      canvasPadding.clamp(minCanvasPadding, maxCanvasPadding).toDouble();
  double get clampedTileGap =>
      tileGap.clamp(minTileGap, maxTileGap).toDouble();
  double get clampedTileRadius =>
      tileRadius.clamp(minTileRadius, maxTileRadius).toDouble();
  double get clampedDrawerOpacity =>
      drawerOpacity.clamp(minDrawerOpacity, maxDrawerOpacity).toDouble();
  double get clampedDrawerRadius =>
      drawerRadius.clamp(minDrawerRadius, maxDrawerRadius).toDouble();

  /// True when all fields equal their default values.
  bool get isDefault =>
      bgMode == WorkspaceBgMode.theme &&
      _normalizeHex(bgHex) == null &&
      (clampedBgScrim - defaultBgScrim).abs() < 0.0001 &&
      clampedBgBlur == null &&
      surfaceMode == WorkspaceSurfaceMode.theme &&
      _normalizeHex(surfaceHex) == null &&
      accentMode == WorkspaceAccentMode.theme &&
      _normalizeHex(accentHex) == null &&
      foregroundMode == WorkspaceForegroundMode.auto &&
      _normalizeHex(foregroundHex) == null &&
      clampedCanvasPadding < 0.0001 &&
      clampedTileGap < 0.0001 &&
      clampedTileRadius < 0.0001 &&
      headerStyle == WorkspaceHeaderStyle.standard &&
      bottomDrawerMode == WorkspaceBottomDrawerMode.auto &&
      drawerBgMode == WorkspaceDrawerBgMode.auto &&
      _normalizeHex(drawerBgHex) == null &&
      _normalizeHex(drawerFgHex) == null &&
      _normalizeHex(drawerAccentHex) == null &&
      (clampedDrawerOpacity - defaultDrawerOpacity).abs() < 0.0001 &&
      (clampedDrawerRadius - defaultDrawerRadius).abs() < 0.0001;

  /// Concise human-readable summary label for preset cards and pickers.
  String get summaryLabel {
    switch (bgMode) {
      case WorkspaceBgMode.ambientBlur:
        return 'Ambient Blur';
      case WorkspaceBgMode.coverBlur:
        return 'Cover Blur';
      case WorkspaceBgMode.ambientGradient:
        return 'Ambient Gradient';
      case WorkspaceBgMode.coverDominant:
        return 'Cover Dominant';
      case WorkspaceBgMode.coverSecondary:
        return 'Cover Secondary';
      case WorkspaceBgMode.staticColor:
        return 'Custom Color';
      case WorkspaceBgMode.theme:
        if (accentMode == WorkspaceAccentMode.coverDominant ||
            accentMode == WorkspaceAccentMode.coverSecondary) {
          return 'Cover Accent';
        }
        if (accentMode == WorkspaceAccentMode.staticColor ||
            surfaceMode == WorkspaceSurfaceMode.staticColor ||
            foregroundMode == WorkspaceForegroundMode.staticColor) {
          return 'Custom Color';
        }
        if (surfaceMode == WorkspaceSurfaceMode.coverTinted) {
          return 'Cover Tinted';
        }
        if (surfaceMode == WorkspaceSurfaceMode.transparent) {
          return 'Transparent';
        }
        return 'Theme';
    }
  }

  /// Localized summary label for preset cards and pickers.
  String localizedSummaryLabel(AppLocalizations l10n) {
    switch (bgMode) {
      case WorkspaceBgMode.ambientBlur:
        return l10n.wsStyleAmbientBlur;
      case WorkspaceBgMode.coverBlur:
        return l10n.wsStyleCoverBlur;
      case WorkspaceBgMode.ambientGradient:
        return l10n.wsStyleAmbientGradient;
      case WorkspaceBgMode.coverDominant:
        return l10n.wsStyleCoverDominant;
      case WorkspaceBgMode.coverSecondary:
        return l10n.wsStyleCoverSecondary;
      case WorkspaceBgMode.staticColor:
        return l10n.wsStyleCustomColor;
      case WorkspaceBgMode.theme:
        if (accentMode == WorkspaceAccentMode.coverDominant ||
            accentMode == WorkspaceAccentMode.coverSecondary) {
          return l10n.wsStyleCoverAccent;
        }
        if (accentMode == WorkspaceAccentMode.staticColor ||
            surfaceMode == WorkspaceSurfaceMode.staticColor ||
            foregroundMode == WorkspaceForegroundMode.staticColor) {
          return l10n.wsStyleCustomColor;
        }
        if (surfaceMode == WorkspaceSurfaceMode.coverTinted) {
          return l10n.wsStyleCoverTinted;
        }
        if (surfaceMode == WorkspaceSurfaceMode.transparent) {
          return l10n.wsStyleTransparent;
        }
        return l10n.settingsTheme;
    }
  }

  WorkspaceStyleConfig copyWith({
    WorkspaceBgMode? bgMode,
    String? bgHex,
    bool clearBgHex = false,
    double? bgScrim,
    double? bgBlur,
    bool clearBgBlur = false,
    WorkspaceSurfaceMode? surfaceMode,
    String? surfaceHex,
    bool clearSurfaceHex = false,
    WorkspaceAccentMode? accentMode,
    String? accentHex,
    bool clearAccentHex = false,
    WorkspaceForegroundMode? foregroundMode,
    String? foregroundHex,
    bool clearForegroundHex = false,
    double? canvasPadding,
    double? tileGap,
    double? tileRadius,
    WorkspaceHeaderStyle? headerStyle,
    WorkspaceBottomDrawerMode? bottomDrawerMode,
    WorkspaceDrawerBgMode? drawerBgMode,
    String? drawerBgHex,
    bool clearDrawerBgHex = false,
    String? drawerFgHex,
    bool clearDrawerFgHex = false,
    String? drawerAccentHex,
    bool clearDrawerAccentHex = false,
    double? drawerOpacity,
    double? drawerRadius,
  }) {
    final nextScrim = (bgScrim ?? this.bgScrim).clamp(minBgScrim, maxBgScrim);
    final nextBgBlur = clearBgBlur
        ? null
        : (bgBlur ?? this.bgBlur)?.clamp(minBgBlur, maxBgBlur).toDouble();
    final nextCanvasPadding = (canvasPadding ?? this.canvasPadding)
        .clamp(minCanvasPadding, maxCanvasPadding)
        .toDouble();
    final nextTileGap = (tileGap ?? this.tileGap)
        .clamp(minTileGap, maxTileGap)
        .toDouble();
    final nextTileRadius = (tileRadius ?? this.tileRadius)
        .clamp(minTileRadius, maxTileRadius)
        .toDouble();
    final nextDrawerOpacity = (drawerOpacity ?? this.drawerOpacity)
        .clamp(minDrawerOpacity, maxDrawerOpacity)
        .toDouble();
    final nextDrawerRadius = (drawerRadius ?? this.drawerRadius)
        .clamp(minDrawerRadius, maxDrawerRadius)
        .toDouble();
    return WorkspaceStyleConfig(
      bgMode: bgMode ?? this.bgMode,
      bgHex: clearBgHex ? null : _normalizeHex(bgHex ?? this.bgHex),
      bgScrim: nextScrim,
      bgBlur: nextBgBlur,
      surfaceMode: surfaceMode ?? this.surfaceMode,
      surfaceHex: clearSurfaceHex
          ? null
          : _normalizeHex(surfaceHex ?? this.surfaceHex),
      accentMode: accentMode ?? this.accentMode,
      accentHex: clearAccentHex
          ? null
          : _normalizeHex(accentHex ?? this.accentHex),
      foregroundMode: foregroundMode ?? this.foregroundMode,
      foregroundHex: clearForegroundHex
          ? null
          : _normalizeHex(foregroundHex ?? this.foregroundHex),
      canvasPadding: nextCanvasPadding,
      tileGap: nextTileGap,
      tileRadius: nextTileRadius,
      headerStyle: headerStyle ?? this.headerStyle,
      bottomDrawerMode: bottomDrawerMode ?? this.bottomDrawerMode,
      drawerBgMode: drawerBgMode ?? this.drawerBgMode,
      drawerBgHex: clearDrawerBgHex
          ? null
          : _normalizeHex(drawerBgHex ?? this.drawerBgHex),
      drawerFgHex: clearDrawerFgHex
          ? null
          : _normalizeHex(drawerFgHex ?? this.drawerFgHex),
      drawerAccentHex: clearDrawerAccentHex
          ? null
          : _normalizeHex(drawerAccentHex ?? this.drawerAccentHex),
      drawerOpacity: nextDrawerOpacity,
      drawerRadius: nextDrawerRadius,
    );
  }

  /// Compact JSON map omitting default and null fields.
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (bgMode != WorkspaceBgMode.theme) {
      map['bgMode'] = bgMode.id;
    }
    final normBg = _normalizeHex(bgHex);
    if (normBg != null) {
      map['bgHex'] = normBg;
    }
    final scrim = clampedBgScrim;
    if ((scrim - defaultBgScrim).abs() >= 0.0001) {
      map['bgScrim'] = double.parse(scrim.toStringAsFixed(3));
    }
    final blur = clampedBgBlur;
    if (blur != null) {
      map['bgBlur'] = double.parse(blur.toStringAsFixed(2));
    }
    if (surfaceMode != WorkspaceSurfaceMode.theme) {
      map['surfaceMode'] = surfaceMode.id;
    }
    final normSurf = _normalizeHex(surfaceHex);
    if (normSurf != null) {
      map['surfaceHex'] = normSurf;
    }
    if (accentMode != WorkspaceAccentMode.theme) {
      map['accentMode'] = accentMode.id;
    }
    final normAcc = _normalizeHex(accentHex);
    if (normAcc != null) {
      map['accentHex'] = normAcc;
    }
    if (foregroundMode != WorkspaceForegroundMode.auto) {
      map['foregroundMode'] = foregroundMode.id;
    }
    final normFg = _normalizeHex(foregroundHex);
    if (normFg != null) {
      map['foregroundHex'] = normFg;
    }
    final pad = clampedCanvasPadding;
    if (pad >= 0.0001) {
      map['canvasPadding'] = double.parse(pad.toStringAsFixed(2));
    }
    final gap = clampedTileGap;
    if (gap >= 0.0001) {
      map['tileGap'] = double.parse(gap.toStringAsFixed(2));
    }
    final rad = clampedTileRadius;
    if (rad >= 0.0001) {
      map['tileRadius'] = double.parse(rad.toStringAsFixed(2));
    }
    if (headerStyle != WorkspaceHeaderStyle.standard) {
      map['headerStyle'] = headerStyle.id;
    }
    if (bottomDrawerMode != WorkspaceBottomDrawerMode.auto) {
      map['bottomDrawerMode'] = bottomDrawerMode.id;
    }
    if (drawerBgMode != WorkspaceDrawerBgMode.auto) {
      map['drawerBgMode'] = drawerBgMode.id;
    }
    final normDrawerBg = _normalizeHex(drawerBgHex);
    if (normDrawerBg != null) {
      map['drawerBgHex'] = normDrawerBg;
    }
    final normDrawerFg = _normalizeHex(drawerFgHex);
    if (normDrawerFg != null) {
      map['drawerFgHex'] = normDrawerFg;
    }
    final normDrawerAcc = _normalizeHex(drawerAccentHex);
    if (normDrawerAcc != null) {
      map['drawerAccentHex'] = normDrawerAcc;
    }
    final dOp = clampedDrawerOpacity;
    if ((dOp - defaultDrawerOpacity).abs() >= 0.0001) {
      map['drawerOpacity'] = double.parse(dOp.toStringAsFixed(3));
    }
    final dRad = clampedDrawerRadius;
    if ((dRad - defaultDrawerRadius).abs() >= 0.0001) {
      map['drawerRadius'] = double.parse(dRad.toStringAsFixed(2));
    }
    return map;
  }

  static double _parseClampedDouble(
    Object? raw, {
    required double fallback,
    required double min,
    required double max,
  }) {
    if (raw is num && raw.isFinite) {
      return raw.toDouble().clamp(min, max).toDouble();
    }
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      if (parsed != null && parsed.isFinite) {
        return parsed.clamp(min, max).toDouble();
      }
    }
    return fallback;
  }

  static double? _parseOptionalClampedDouble(
    Object? raw, {
    required double min,
    required double max,
  }) {
    if (raw is num && raw.isFinite) {
      return raw.toDouble().clamp(min, max).toDouble();
    }
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      if (parsed != null && parsed.isFinite) {
        return parsed.clamp(min, max).toDouble();
      }
    }
    return null;
  }

  static WorkspaceStyleConfig fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return const WorkspaceStyleConfig();
    final scrim = _parseClampedDouble(
      raw['bgScrim'],
      fallback: defaultBgScrim,
      min: minBgScrim,
      max: maxBgScrim,
    );
    final bgBlur = _parseOptionalClampedDouble(
      raw['bgBlur'],
      min: minBgBlur,
      max: maxBgBlur,
    );
    final canvasPadding = _parseClampedDouble(
      raw['canvasPadding'],
      fallback: defaultCanvasPadding,
      min: minCanvasPadding,
      max: maxCanvasPadding,
    );
    final tileGap = _parseClampedDouble(
      raw['tileGap'],
      fallback: defaultTileGap,
      min: minTileGap,
      max: maxTileGap,
    );
    final tileRadius = _parseClampedDouble(
      raw['tileRadius'],
      fallback: defaultTileRadius,
      min: minTileRadius,
      max: maxTileRadius,
    );
    final drawerOpacity = _parseClampedDouble(
      raw['drawerOpacity'],
      fallback: defaultDrawerOpacity,
      min: minDrawerOpacity,
      max: maxDrawerOpacity,
    );
    final drawerRadius = _parseClampedDouble(
      raw['drawerRadius'],
      fallback: defaultDrawerRadius,
      min: minDrawerRadius,
      max: maxDrawerRadius,
    );
    return WorkspaceStyleConfig(
      bgMode: WorkspaceBgMode.fromId(
        raw['bgMode'] is String ? raw['bgMode'] as String : null,
      ),
      bgHex: _normalizeHex(
        raw['bgHex'] is String ? raw['bgHex'] as String : null,
      ),
      bgScrim: scrim,
      bgBlur: bgBlur,
      surfaceMode: WorkspaceSurfaceMode.fromId(
        raw['surfaceMode'] is String ? raw['surfaceMode'] as String : null,
      ),
      surfaceHex: _normalizeHex(
        raw['surfaceHex'] is String ? raw['surfaceHex'] as String : null,
      ),
      accentMode: WorkspaceAccentMode.fromId(
        raw['accentMode'] is String ? raw['accentMode'] as String : null,
      ),
      accentHex: _normalizeHex(
        raw['accentHex'] is String ? raw['accentHex'] as String : null,
      ),
      foregroundMode: WorkspaceForegroundMode.fromId(
        raw['foregroundMode'] is String
            ? raw['foregroundMode'] as String
            : null,
      ),
      foregroundHex: _normalizeHex(
        raw['foregroundHex'] is String ? raw['foregroundHex'] as String : null,
      ),
      canvasPadding: canvasPadding,
      tileGap: tileGap,
      tileRadius: tileRadius,
      headerStyle: WorkspaceHeaderStyle.fromId(
        raw['headerStyle'] is String ? raw['headerStyle'] as String : null,
      ),
      bottomDrawerMode: WorkspaceBottomDrawerMode.fromId(
        raw['bottomDrawerMode'] is String
            ? raw['bottomDrawerMode'] as String
            : null,
      ),
      drawerBgMode: WorkspaceDrawerBgMode.fromId(
        raw['drawerBgMode'] is String ? raw['drawerBgMode'] as String : null,
      ),
      drawerBgHex: _normalizeHex(
        raw['drawerBgHex'] is String ? raw['drawerBgHex'] as String : null,
      ),
      drawerFgHex: _normalizeHex(
        raw['drawerFgHex'] is String ? raw['drawerFgHex'] as String : null,
      ),
      drawerAccentHex: _normalizeHex(
        raw['drawerAccentHex'] is String
            ? raw['drawerAccentHex'] as String
            : null,
      ),
      drawerOpacity: drawerOpacity,
      drawerRadius: drawerRadius,
    );
  }

  static bool _sameOptionalDouble(double? a, double? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return (a - b).abs() < 0.0001;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkspaceStyleConfig &&
          other.bgMode == bgMode &&
          _normalizeHex(other.bgHex) == _normalizeHex(bgHex) &&
          (other.clampedBgScrim - clampedBgScrim).abs() < 0.0001 &&
          _sameOptionalDouble(other.clampedBgBlur, clampedBgBlur) &&
          other.surfaceMode == surfaceMode &&
          _normalizeHex(other.surfaceHex) == _normalizeHex(surfaceHex) &&
          other.accentMode == accentMode &&
          _normalizeHex(other.accentHex) == _normalizeHex(accentHex) &&
          other.foregroundMode == foregroundMode &&
          _normalizeHex(other.foregroundHex) == _normalizeHex(foregroundHex) &&
          (other.clampedCanvasPadding - clampedCanvasPadding).abs() < 0.0001 &&
          (other.clampedTileGap - clampedTileGap).abs() < 0.0001 &&
          (other.clampedTileRadius - clampedTileRadius).abs() < 0.0001 &&
          other.headerStyle == headerStyle &&
          other.bottomDrawerMode == bottomDrawerMode &&
          other.drawerBgMode == drawerBgMode &&
          _normalizeHex(other.drawerBgHex) == _normalizeHex(drawerBgHex) &&
          _normalizeHex(other.drawerFgHex) == _normalizeHex(drawerFgHex) &&
          _normalizeHex(other.drawerAccentHex) ==
              _normalizeHex(drawerAccentHex) &&
          (other.clampedDrawerOpacity - clampedDrawerOpacity).abs() < 0.0001 &&
          (other.clampedDrawerRadius - clampedDrawerRadius).abs() < 0.0001;

  @override
  int get hashCode => Object.hashAll([
    bgMode,
    _normalizeHex(bgHex),
    (clampedBgScrim * 1000).round(),
    clampedBgBlur == null ? null : (clampedBgBlur! * 100).round(),
    surfaceMode,
    _normalizeHex(surfaceHex),
    accentMode,
    _normalizeHex(accentHex),
    foregroundMode,
    _normalizeHex(foregroundHex),
    (clampedCanvasPadding * 100).round(),
    (clampedTileGap * 100).round(),
    (clampedTileRadius * 100).round(),
    headerStyle,
    bottomDrawerMode,
    drawerBgMode,
    _normalizeHex(drawerBgHex),
    _normalizeHex(drawerFgHex),
    _normalizeHex(drawerAccentHex),
    (clampedDrawerOpacity * 1000).round(),
    (clampedDrawerRadius * 100).round(),
  ]);
}

/// Resolved runtime colors and ambience rendering instructions derived from a
/// base [AppColors], a preset's [WorkspaceStyleConfig], and the current track's
/// [AmbiencePalette].
@immutable
class ResolvedWorkspaceTheme {
  const ResolvedWorkspaceTheme({
    required this.colors,
    required this.ambienceStyle,
    required this.solidBackgroundColor,
    required this.scrimOpacity,
    required this.previewSwatchColor,
  });

  final AppColors colors;
  final AmbienceStyle? ambienceStyle;
  final Color? solidBackgroundColor;
  final double scrimOpacity;
  final Color? previewSwatchColor;
}

Color _legibleCoverAccent(Color source, bool isLight) {
  final hsl = HSLColor.fromColor(source);
  final sat = hsl.saturation < 0.08 ? 0.14 : hsl.saturation.clamp(0.42, 0.90);
  final light = isLight
      ? hsl.lightness.clamp(0.28, 0.48)
      : hsl.lightness.clamp(0.54, 0.74);
  return hsl.withSaturation(sat).withLightness(light).toColor();
}

/// Pure resolver combining the app's base [AppColors], a preset's
/// [WorkspaceStyleConfig], and the active track's [AmbiencePalette].
ResolvedWorkspaceTheme resolveWorkspaceTheme({
  required AppColors base,
  required WorkspaceStyleConfig style,
  required AmbiencePalette? palette,
}) {
  final scrim = style.clampedBgScrim;

  Color? previewSwatchColor;
  if (style.bgMode == WorkspaceBgMode.staticColor) {
    previewSwatchColor = parseWorkspaceHexColor(style.bgHex);
  } else if (style.accentMode == WorkspaceAccentMode.staticColor) {
    previewSwatchColor = parseWorkspaceHexColor(style.accentHex);
  } else if (style.surfaceMode == WorkspaceSurfaceMode.staticColor) {
    previewSwatchColor = parseWorkspaceHexColor(style.surfaceHex);
  }

  if (style.isDefault) {
    return ResolvedWorkspaceTheme(
      colors: base,
      ambienceStyle: null,
      solidBackgroundColor: base.bg,
      scrimOpacity: scrim,
      previewSwatchColor: null,
    );
  }

  // 1. Resolve background mode, ambience style, and effective background color.
  final AmbienceStyle? ambienceStyle;
  final Color? solidBackgroundColor;
  final Color effectiveBg;

  switch (style.bgMode) {
    case WorkspaceBgMode.theme:
      ambienceStyle = null;
      effectiveBg = base.bg;
      solidBackgroundColor = base.bg;
    case WorkspaceBgMode.ambientBlur:
      ambienceStyle = AmbienceStyle.blur;
      solidBackgroundColor = null;
      effectiveBg = palette != null
          ? Color.alphaBlend(
              Colors.black.withValues(alpha: scrim),
              palette.primary,
            )
          : base.bg;
    case WorkspaceBgMode.coverBlur:
      ambienceStyle = AmbienceStyle.coverBlur;
      solidBackgroundColor = null;
      effectiveBg = Color.alphaBlend(
        Colors.black.withValues(alpha: scrim),
        palette?.primary ?? const Color(0xFF181A22),
      );
    case WorkspaceBgMode.ambientGradient:
      ambienceStyle = AmbienceStyle.gradient;
      solidBackgroundColor = null;
      if (palette != null) {
        final blended =
            Color.lerp(palette.primary, palette.secondary, 0.35) ??
            palette.primary;
        effectiveBg = Color.alphaBlend(
          Colors.black.withValues(alpha: scrim),
          blended,
        );
      } else {
        effectiveBg = base.bg;
      }
    case WorkspaceBgMode.coverDominant:
      ambienceStyle = null;
      effectiveBg = palette != null
          ? Color.alphaBlend(
              Colors.black.withValues(alpha: scrim),
              palette.primary,
            )
          : base.bg;
      solidBackgroundColor = effectiveBg;
    case WorkspaceBgMode.coverSecondary:
      ambienceStyle = null;
      effectiveBg = palette != null
          ? Color.alphaBlend(
              Colors.black.withValues(alpha: scrim),
              palette.secondary,
            )
          : base.bg;
      solidBackgroundColor = effectiveBg;
    case WorkspaceBgMode.staticColor:
      ambienceStyle = null;
      effectiveBg = parseWorkspaceHexColor(style.bgHex) ?? base.bg;
      solidBackgroundColor = effectiveBg;
  }

  // 2. Resolve foreground & effective brightness.
  final Color text;
  final Color dim;
  final Color faint;
  final bool isLight;

  switch (style.foregroundMode) {
    case WorkspaceForegroundMode.auto:
      if (style.bgMode == WorkspaceBgMode.theme) {
        text = base.text;
        dim = base.dim;
        faint = base.faint;
        isLight = base.isLight;
      } else {
        isLight = effectiveBg.computeLuminance() > 0.45;
        text = isLight ? const Color(0xFF121318) : const Color(0xFFF8F9FA);
        dim = isLight ? const Color(0xFF474A57) : const Color(0xFFC4C7D4);
        faint = isLight ? const Color(0xFF6B6F80) : const Color(0xFF9398AA);
      }
    case WorkspaceForegroundMode.theme:
      text = base.text;
      dim = base.dim;
      faint = base.faint;
      isLight = base.isLight;
    case WorkspaceForegroundMode.staticColor:
      final parsedFg = parseWorkspaceHexColor(style.foregroundHex);
      if (parsedFg != null) {
        text = parsedFg;
        dim = parsedFg.withValues(alpha: 0.72);
        faint = parsedFg.withValues(alpha: 0.50);
        isLight = parsedFg.computeLuminance() < 0.45;
      } else {
        text = base.text;
        dim = base.dim;
        faint = base.faint;
        isLight = base.isLight;
      }
  }

  // 3. Resolve surfaces (elevated, card, line).
  final Color elevated;
  final Color card;
  final Color line;

  switch (style.surfaceMode) {
    case WorkspaceSurfaceMode.theme:
      if (style.bgMode == WorkspaceBgMode.theme || isLight == base.isLight) {
        elevated = base.elevated;
        card = base.card;
        line = base.line;
      } else {
        elevated = isLight
            ? Colors.white.withValues(alpha: 0.72)
            : Colors.black.withValues(alpha: 0.42);
        card = isLight
            ? Colors.white.withValues(alpha: 0.85)
            : Colors.black.withValues(alpha: 0.52);
        line = isLight
            ? Colors.black.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.14);
      }
    case WorkspaceSurfaceMode.coverTinted:
      final tintSource = palette?.primary ?? base.accent;
      final baseSurface = isLight ? Colors.white : const Color(0xFF101116);
      elevated =
          (Color.lerp(baseSurface, tintSource, isLight ? 0.14 : 0.24) ??
                  baseSurface)
              .withValues(alpha: 0.76);
      card =
          (Color.lerp(baseSurface, tintSource, isLight ? 0.10 : 0.18) ??
                  baseSurface)
              .withValues(alpha: 0.68);
      line =
          (Color.lerp(
                    isLight ? Colors.black : Colors.white,
                    tintSource,
                    0.35,
                  ) ??
                  tintSource)
              .withValues(alpha: isLight ? 0.16 : 0.22);
    case WorkspaceSurfaceMode.transparent:
      elevated = (isLight ? Colors.white : Colors.black).withValues(
        alpha: 0.16,
      );
      card = Colors.transparent;
      line = (isLight ? Colors.black : Colors.white).withValues(alpha: 0.14);
    case WorkspaceSurfaceMode.staticColor:
      final parsedSurf = parseWorkspaceHexColor(style.surfaceHex);
      if (parsedSurf != null) {
        card = parsedSurf;
        elevated =
            Color.lerp(
              parsedSurf,
              isLight ? Colors.white : Colors.black,
              0.12,
            ) ??
            parsedSurf;
        line =
            Color.lerp(
              parsedSurf,
              isLight ? Colors.black : Colors.white,
              0.18,
            ) ??
            parsedSurf;
      } else {
        elevated = base.elevated;
        card = base.card;
        line = base.line;
      }
  }

  // 4. Resolve accent & derived accent tokens.
  final Color accent;
  final Color accentDim;
  final Color accentLine;
  final Color onAccent;

  switch (style.accentMode) {
    case WorkspaceAccentMode.theme:
      accent = base.accent;
      accentDim = base.accentDim;
      accentLine = base.accentLine;
      onAccent = base.onAccent;
    case WorkspaceAccentMode.coverDominant:
      accent = palette != null ? palette.controlsColor(isLight) : base.accent;
      accentDim = accent.withValues(alpha: 0.15);
      accentLine = accent.withValues(alpha: 0.40);
      onAccent = AppAccent.onAccentFor(accent);
    case WorkspaceAccentMode.coverSecondary:
      accent = palette != null
          ? _legibleCoverAccent(palette.secondary, isLight)
          : base.accent;
      accentDim = accent.withValues(alpha: 0.15);
      accentLine = accent.withValues(alpha: 0.40);
      onAccent = AppAccent.onAccentFor(accent);
    case WorkspaceAccentMode.staticColor:
      accent = parseWorkspaceHexColor(style.accentHex) ?? base.accent;
      accentDim = accent.withValues(alpha: 0.15);
      accentLine = accent.withValues(alpha: 0.40);
      onAccent = AppAccent.onAccentFor(accent);
  }

  final effectiveSolidBackground =
      solidBackgroundColor != null &&
          style.bgMode != WorkspaceBgMode.theme &&
          base.bg.a < 0.999
      ? solidBackgroundColor.withValues(
          alpha: (solidBackgroundColor.a * base.bg.a).clamp(0.0, 1.0),
        )
      : solidBackgroundColor;

  return ResolvedWorkspaceTheme(
    colors: base.copyWith(
      bg: effectiveBg,
      elevated: elevated,
      card: card,
      line: line,
      text: text,
      dim: dim,
      faint: faint,
      accent: accent,
      accentDim: accentDim,
      accentLine: accentLine,
      onAccent: onAccent,
      isLight: isLight,
    ),
    ambienceStyle: ambienceStyle,
    solidBackgroundColor: effectiveSolidBackground,
    scrimOpacity: scrim,
    previewSwatchColor: previewSwatchColor,
  );
}

/// Shared edge-to-edge backdrop renderer for a modular workspace preset.
///
/// Paints the preset's [WorkspaceStyleConfig] background (`ambientBlur`,
/// `ambientGradient` + scrim, `coverDominant`, `coverSecondary`, `staticColor`,
/// or optional [fallbackAmbienceStyle] when `bgMode == WorkspaceBgMode.theme`)
/// seamlessly across the entire viewport so headers, tiles, and bottom chrome
/// share one unified surface without hard seams.
class WorkspaceStyleBackdrop extends StatelessWidget {
  const WorkspaceStyleBackdrop({
    super.key,
    required this.baseColors,
    required this.style,
    required this.resolvedTheme,
    required this.palette,
    required this.isDesktopLayout,
    required this.child,
    this.coverImageProvider,
    this.fallbackAmbienceStyle,
    this.paintThemeSolidBackground = true,
  });

  final AppColors baseColors;
  final WorkspaceStyleConfig style;
  final ResolvedWorkspaceTheme resolvedTheme;
  final AmbiencePalette? palette;
  final bool isDesktopLayout;
  final Widget child;

  /// Optional album cover [ImageProvider] used when rendering [WorkspaceBgMode.coverBlur]
  /// or [AmbienceStyle.coverBlur].
  final ImageProvider<Object>? coverImageProvider;

  /// Optional player-level ambience style to use when
  /// `style.bgMode == WorkspaceBgMode.theme`.
  final AmbienceStyle? fallbackAmbienceStyle;

  /// When `false` and `style.bgMode == WorkspaceBgMode.theme` with no fallback
  /// ambience, skips painting a solid `baseColors.bg` box (useful when an outer
  /// container already painted the theme background).
  final bool paintThemeSolidBackground;

  @override
  Widget build(BuildContext context) {
    final effectivePalette =
        palette ?? AmbiencePalette(baseColors.accent, baseColors.elevated);
    final effectiveCover =
        coverImageProvider ?? palette?.coverImageProvider;

    if (resolvedTheme.ambienceStyle != null) {
      if (resolvedTheme.ambienceStyle == AmbienceStyle.coverBlur &&
          effectiveCover != null) {
        return AmbienceBackdrop(
          style: AmbienceStyle.coverBlur,
          palette: effectivePalette,
          coverImageProvider: effectiveCover,
          blurSigma: style.effectiveBgBlur,
          scrimOpacity: resolvedTheme.scrimOpacity,
          isDesktop: isDesktopLayout,
          fullBleed: true,
          child: child,
        );
      }
      return AmbienceBackdrop(
        style: resolvedTheme.ambienceStyle == AmbienceStyle.coverBlur
            ? AmbienceStyle.blur
            : resolvedTheme.ambienceStyle!,
        palette: effectivePalette,
        isDesktop: isDesktopLayout,
        fullBleed: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (resolvedTheme.scrimOpacity > 0)
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(
                    alpha:
                        resolvedTheme.scrimOpacity *
                        (baseColors.bg.a < 0.999
                            ? baseColors.bg.a.clamp(0.0, 1.0)
                            : 1.0),
                  ),
                ),
              ),
            child,
          ],
        ),
      );
    }

    if (style.bgMode == WorkspaceBgMode.theme &&
        fallbackAmbienceStyle != null &&
        fallbackAmbienceStyle != AmbienceStyle.none) {
      final effectiveFallback =
          fallbackAmbienceStyle == AmbienceStyle.coverBlur &&
              effectiveCover == null
          ? AmbienceStyle.blur
          : fallbackAmbienceStyle!;
      return AmbienceBackdrop(
        style: effectiveFallback,
        palette: effectivePalette,
        coverImageProvider: effectiveCover,
        blurSigma: style.effectiveBgBlur,
        isDesktop: isDesktopLayout,
        fullBleed: true,
        child: child,
      );
    }

    if (resolvedTheme.solidBackgroundColor != null &&
        (paintThemeSolidBackground || style.bgMode != WorkspaceBgMode.theme)) {
      return ColoredBox(
        color: resolvedTheme.solidBackgroundColor!,
        child: child,
      );
    }

    return child;
  }
}

/// Resolved colors and geometry for the modular pull-out bar and queue drawer.
@immutable
class ResolvedWorkspaceDrawerTheme {
  const ResolvedWorkspaceDrawerTheme({
    required this.colors,
    required this.sheetColor,
    required this.barBackgroundColor,
    required this.pillColor,
    required this.borderColor,
    required this.radius,
  });

  final AppColors colors;
  final Color sheetColor;
  final Color barBackgroundColor;
  final Color pillColor;
  final Color borderColor;
  final double radius;
}

/// Resolves the pull-out queue bar and sheet styling from [style], [base], and
/// the current track's [palette].
ResolvedWorkspaceDrawerTheme resolveWorkspaceDrawerTheme({
  required AppColors base,
  required WorkspaceStyleConfig style,
  required AmbiencePalette? palette,
}) {
  final workspaceTheme = resolveWorkspaceTheme(
    base: base,
    style: style,
    palette: palette,
  );
  final wc = workspaceTheme.colors;
  final opacity = style.clampedDrawerOpacity;
  final radius = style.clampedDrawerRadius;

  // 1. Resolve base sheet background color.
  final Color baseSheet;
  switch (style.drawerBgMode) {
    case WorkspaceDrawerBgMode.auto:
      if (style.surfaceMode == WorkspaceSurfaceMode.transparent) {
        final tintSource = palette?.primary ?? wc.accent;
        final darkBase = wc.isLight ? Colors.white : const Color(0xFF14151B);
        baseSheet =
            Color.lerp(darkBase, tintSource, wc.isLight ? 0.10 : 0.18) ??
            darkBase;
      } else {
        baseSheet = wc.elevated.a < 0.35 ? wc.bg : wc.elevated;
      }
    case WorkspaceDrawerBgMode.coverTinted:
      final tintSource = palette?.primary ?? base.accent;
      final surface = wc.isLight ? Colors.white : const Color(0xFF121319);
      baseSheet =
          Color.lerp(surface, tintSource, wc.isLight ? 0.14 : 0.24) ?? surface;
    case WorkspaceDrawerBgMode.transparent:
      baseSheet = wc.isLight ? Colors.white : Colors.black;
    case WorkspaceDrawerBgMode.staticColor:
      baseSheet = parseWorkspaceHexColor(style.drawerBgHex) ?? wc.elevated;
  }

  final effectiveSheetOpacity =
      style.drawerBgMode == WorkspaceDrawerBgMode.transparent
      ? (opacity * 0.55).clamp(0.15, 0.78)
      : opacity;
  final sheetColor = baseSheet.withValues(alpha: effectiveSheetOpacity);

  // 2. Resolve foreground & accent overrides.
  final bool drawerIsLight = style.drawerBgMode == WorkspaceDrawerBgMode.staticColor
      ? baseSheet.computeLuminance() > 0.45
      : wc.isLight;

  final parsedFg = parseWorkspaceHexColor(style.drawerFgHex);
  final Color text;
  final Color dim;
  final Color faint;
  if (parsedFg != null) {
    text = parsedFg;
    dim = parsedFg.withValues(alpha: 0.72);
    faint = parsedFg.withValues(alpha: 0.50);
  } else if (style.drawerBgMode == WorkspaceDrawerBgMode.staticColor) {
    text = drawerIsLight ? const Color(0xFF121318) : const Color(0xFFF8F9FA);
    dim = drawerIsLight ? const Color(0xFF474A57) : const Color(0xFFC4C7D4);
    faint = drawerIsLight ? const Color(0xFF6B6F80) : const Color(0xFF9398AA);
  } else {
    text = wc.text;
    dim = wc.dim;
    faint = wc.faint;
  }

  final parsedAccent = parseWorkspaceHexColor(style.drawerAccentHex);
  final accent = parsedAccent ?? wc.accent;
  final accentDim = accent.withValues(alpha: 0.15);
  final accentLine = accent.withValues(alpha: 0.40);
  final onAccent = parsedAccent != null
      ? AppAccent.onAccentFor(parsedAccent)
      : wc.onAccent;

  final borderColor = (drawerIsLight ? Colors.black : Colors.white).withValues(
    alpha: drawerIsLight ? 0.12 : 0.16,
  );
  final barBackgroundColor = baseSheet.withValues(
    alpha: (effectiveSheetOpacity * 0.48).clamp(0.12, 0.65),
  );
  final pillColor = baseSheet.withValues(
    alpha: (effectiveSheetOpacity * 0.65).clamp(0.18, 0.85),
  );

  final drawerColors = wc.copyWith(
    bg: sheetColor,
    elevated: sheetColor,
    card: baseSheet.withValues(alpha: (effectiveSheetOpacity * 0.85).clamp(0.2, 1.0)),
    line: borderColor,
    text: text,
    dim: dim,
    faint: faint,
    accent: accent,
    accentDim: accentDim,
    accentLine: accentLine,
    onAccent: onAccent,
    isLight: drawerIsLight,
  );

  return ResolvedWorkspaceDrawerTheme(
    colors: drawerColors,
    sheetColor: sheetColor,
    barBackgroundColor: barBackgroundColor,
    pillColor: pillColor,
    borderColor: borderColor,
    radius: radius,
  );
}
