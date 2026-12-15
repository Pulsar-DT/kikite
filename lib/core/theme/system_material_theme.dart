import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';

import 'system_material_theme_stub.dart'
    if (dart.library.io) 'system_material_theme_io.dart'
    as platform;
import 'tokens.dart';

/// Origin of the active Material You / system dynamic palette.
enum SystemThemeSource {
  kikiteJson,
  gtkCss,
  xdgPortal,
  androidDynamic,
  platformAccent,
  platformFallback,
}

/// Resolved dynamic palette produced by [SystemMaterialThemeService].
@immutable
class SystemMaterialPalette {
  const SystemMaterialPalette({
    required this.colors,
    required this.colorScheme,
    required this.source,
    required this.sourceLabel,
    required this.brightness,
  });

  final AppColors colors;
  final ColorScheme colorScheme;
  final SystemThemeSource source;
  final String sourceLabel;
  final Brightness brightness;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SystemMaterialPalette &&
        other.colors == colors &&
        other.source == source &&
        other.sourceLabel == sourceLabel &&
        other.brightness == brightness;
  }

  @override
  int get hashCode => Object.hash(colors, source, sourceLabel, brightness);
}

/// Converts a key like `onSurfaceVariant` or `surface-container-high` into
/// canonical `snake_case` (`on_surface_variant`, `surface_container_high`).
String _normalizeTokenKey(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final buf = StringBuffer();
  for (var i = 0; i < trimmed.length; i++) {
    final ch = trimmed[i];
    if (ch == '-' || ch == ' ') {
      buf.write('_');
    } else if (ch.toUpperCase() == ch && ch.toLowerCase() != ch) {
      if (i > 0 && trimmed[i - 1] != '_' && trimmed[i - 1] != '-') {
        buf.write('_');
      }
      buf.write(ch.toLowerCase());
    } else {
      buf.write(ch.toLowerCase());
    }
  }
  return buf.toString();
}

/// Parses hex (`#RGB`, `#RRGGBB`, `#RRGGBBAA`, `RRGGBB`, `0xAARRGGBB`) and CSS
/// `rgb(...)` / `rgba(...)` color strings into a [Color].
Color? parseHexOrCssColor(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;

  if (s.startsWith('0x') || s.startsWith('0X')) {
    final hex = s.substring(2);
    if (hex.length == 8) {
      final v = int.tryParse(hex, radix: 16);
      if (v != null) return Color(v);
    }
    return null;
  }

  final lower = s.toLowerCase();
  if (lower.startsWith('rgba(') || lower.startsWith('rgb(')) {
    final open = s.indexOf('(');
    final close = s.lastIndexOf(')');
    if (open < 0 || close <= open) return null;
    final inner = s.substring(open + 1, close).trim();
    // Support both comma-separated and CSS Color 4 space/slash syntax.
    final parts = inner
        .replaceAll('/', ' ')
        .split(RegExp(r'[\s,]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length < 3 || parts.length > 4) return null;

    int? parseChannel(String p) {
      if (p.endsWith('%')) {
        final pct = double.tryParse(p.substring(0, p.length - 1));
        if (pct == null) return null;
        return ((pct / 100.0) * 255.0).round().clamp(0, 255);
      }
      final val = double.tryParse(p);
      if (val == null) return null;
      return val.round().clamp(0, 255);
    }

    final r = parseChannel(parts[0]);
    final g = parseChannel(parts[1]);
    final b = parseChannel(parts[2]);
    if (r == null || g == null || b == null) return null;

    var alpha = 1.0;
    if (parts.length == 4) {
      final aStr = parts[3];
      if (aStr.endsWith('%')) {
        final pct = double.tryParse(aStr.substring(0, aStr.length - 1));
        if (pct == null) return null;
        alpha = (pct / 100.0).clamp(0.0, 1.0);
      } else {
        final aVal = double.tryParse(aStr);
        if (aVal == null) return null;
        alpha = aVal > 1.0 ? (aVal / 255.0).clamp(0.0, 1.0) : aVal.clamp(0.0, 1.0);
      }
    }
    return Color.fromARGB((alpha * 255).round().clamp(0, 255), r, g, b);
  }

  var hex = s.startsWith('#') ? s.substring(1) : s;
  if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(hex)) return null;

  if (hex.length == 3) {
    hex = '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
  } else if (hex.length == 4) {
    // CSS #RGBA -> #RRGGBBAA
    hex =
        '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}${hex[3]}${hex[3]}';
  }

  if (hex.length == 6) {
    final v = int.tryParse('FF$hex', radix: 16);
    return v == null ? null : Color(v);
  }
  if (hex.length == 8) {
    // CSS hex8 is RRGGBBAA.
    final rrggbb = hex.substring(0, 6);
    final aa = hex.substring(6, 8);
    final v = int.tryParse('$aa$rrggbb', radix: 16);
    return v == null ? null : Color(v);
  }
  return null;
}

/// Builds a [SystemMaterialPalette] from a Material 3 [ColorScheme].
SystemMaterialPalette paletteFromColorScheme(
  ColorScheme scheme, {
  required SystemThemeSource source,
  required String sourceLabel,
}) {
  final colors = AppColors.fromColorScheme(scheme);
  return SystemMaterialPalette(
    colors: colors,
    colorScheme: scheme,
    source: source,
    sourceLabel: sourceLabel,
    brightness: scheme.brightness,
  );
}

/// Builds a [SystemMaterialPalette] from a seed [Color] and [Brightness].
SystemMaterialPalette paletteFromSeedColor(
  Color seed, {
  required Brightness brightness,
  required SystemThemeSource source,
  required String sourceLabel,
}) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  return paletteFromColorScheme(
    scheme,
    source: source,
    sourceLabel: sourceLabel,
  );
}

/// Parses `~/.config/kikite/colors.json` (flat, nested `dark`/`light`, or
/// `matugen --json hex` format) into a [SystemMaterialPalette].
///
/// Returns `null` if the JSON is malformed or contains no recognizable colors.
SystemMaterialPalette? parseMatugenColorsJson(
  String jsonSource, {
  Brightness preferredBrightness = Brightness.dark,
  Color fallbackSeed = const Color(0xFF2DD4BF),
  String sourceLabel = 'matugen (~/.config/kikite/colors.json)',
}) {
  Object? decoded;
  try {
    decoded = jsonDecode(jsonSource);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;

  final root = decoded.map((k, v) => MapEntry(k.toString(), v));
  final modeHint = (root['mode'] ?? root['brightness'])
      ?.toString()
      .trim()
      .toLowerCase();
  final targetBrightness = modeHint == 'light'
      ? Brightness.light
      : modeHint == 'dark'
      ? Brightness.dark
      : preferredBrightness;
  final preferredKey = targetBrightness == Brightness.light ? 'light' : 'dark';
  final alternateKey = preferredKey == 'light' ? 'dark' : 'light';

  Brightness? explicitBranchBrightness = modeHint == 'light'
      ? Brightness.light
      : modeHint == 'dark'
      ? Brightness.dark
      : null;

  Map<String, Color> extractFlatMap(Map rawMap) {
    final result = <String, Color>{};
    for (final entry in rawMap.entries) {
      final key = _normalizeTokenKey(entry.key.toString());
      if (key.isEmpty) continue;
      final val = entry.value;
      if (val is String) {
        final parsed = parseHexOrCssColor(val);
        if (parsed != null) result[key] = parsed;
      } else if (val is Map) {
        // Handle matugen per-token format: {"primary": {"dark": "#...", "light": "#..."}}
        final nested = val[preferredKey] ?? val['default'] ?? val[alternateKey];
        if (nested is String) {
          final parsed = parseHexOrCssColor(nested);
          if (parsed != null) result[key] = parsed;
        } else if (nested is Map && nested['color'] is String) {
          final parsed = parseHexOrCssColor(nested['color'] as String);
          if (parsed != null) result[key] = parsed;
        }
      }
    }
    return result;
  }

  Map<String, Color> tokens = const {};
  final colorsNode = root['colors'];
  if (colorsNode is Map) {
    if (colorsNode[preferredKey] is Map) {
      explicitBranchBrightness ??= targetBrightness;
      tokens = extractFlatMap(colorsNode[preferredKey] as Map);
    } else if (colorsNode[alternateKey] is Map) {
      explicitBranchBrightness ??=
          alternateKey == 'light' ? Brightness.light : Brightness.dark;
      tokens = extractFlatMap(colorsNode[alternateKey] as Map);
    } else {
      tokens = extractFlatMap(colorsNode);
    }
  } else if (root[preferredKey] is Map) {
    explicitBranchBrightness ??= targetBrightness;
    tokens = extractFlatMap(root[preferredKey] as Map);
  } else if (root[alternateKey] is Map) {
    explicitBranchBrightness ??=
        alternateKey == 'light' ? Brightness.light : Brightness.dark;
    tokens = extractFlatMap(root[alternateKey] as Map);
  } else {
    tokens = extractFlatMap(root);
  }

  if (tokens.isEmpty) return null;

  final bgHint = tokens['background'] ?? tokens['surface'];
  final resolvedBrightness =
      explicitBranchBrightness ??
      (bgHint != null
          ? (bgHint.computeLuminance() >= 0.45
                ? Brightness.light
                : Brightness.dark)
          : targetBrightness);

  final colors = AppColors.fromMatugenTokens(
    tokens,
    brightnessOverride: resolvedBrightness,
    fallbackSeed: fallbackSeed,
  );
  final seeded = ColorScheme.fromSeed(
    seedColor: colors.accent,
    brightness: resolvedBrightness,
  );
  final scheme = seeded.copyWith(
    brightness: resolvedBrightness,
    primary: colors.accent,
    onPrimary: colors.onAccent,
    primaryContainer: tokens['primary_container'] ?? seeded.primaryContainer,
    onPrimaryContainer:
        tokens['on_primary_container'] ?? seeded.onPrimaryContainer,
    secondary: colors.secondary,
    onSecondary: tokens['on_secondary'] ?? AppAccent.onAccentFor(colors.secondary),
    secondaryContainer:
        tokens['secondary_container'] ?? seeded.secondaryContainer,
    onSecondaryContainer:
        tokens['on_secondary_container'] ?? seeded.onSecondaryContainer,
    tertiary: colors.tertiary,
    onTertiary: tokens['on_tertiary'] ?? AppAccent.onAccentFor(colors.tertiary),
    tertiaryContainer: tokens['tertiary_container'] ?? seeded.tertiaryContainer,
    onTertiaryContainer:
        tokens['on_tertiary_container'] ?? seeded.onTertiaryContainer,
    error: colors.err,
    onError: tokens['on_error'] ?? AppAccent.onAccentFor(colors.err),
    surface: colors.elevated,
    onSurface: colors.text,
    onSurfaceVariant: colors.dim,
    outline: tokens['outline'] ?? colors.line,
    outlineVariant: tokens['outline_variant'] ?? colors.line,
    surfaceContainerLowest: colors.bg,
    surfaceContainerLow: colors.shellSurface,
    surfaceContainer: colors.elevated,
    surfaceContainerHigh: colors.card,
  );

  return SystemMaterialPalette(
    colors: colors,
    colorScheme: scheme,
    source: SystemThemeSource.kikiteJson,
    sourceLabel: sourceLabel,
    brightness: resolvedBrightness,
  );
}

final RegExp _cssCommentRe = RegExp(r'/\*[\s\S]*?\*/');
final RegExp _cssImportRe = RegExp(
  r'''@import\s+(?:url\(\s*['"]?([^'")\s]+)['"]?\s*\)|['"]([^'"]+)['"])\s*;''',
  caseSensitive: false,
);
final RegExp _gtkDefineColorRe = RegExp(
  r'@define-color\s+([A-Za-z0-9_-]+)\s+([^;]+);',
  caseSensitive: false,
);
final RegExp _gtkAlphaFnRe = RegExp(
  r'^alpha\(\s*([^,]+?)\s*,\s*([0-9.]+)\s*\)$',
  caseSensitive: false,
);

/// Parses GTK4/GTK3 `@define-color` declarations from [cssSource], recursively
/// resolving `@import` directives via [resolveImport] when supplied.
Map<String, Color> parseGtkDefineColors(
  String cssSource, {
  String? Function(String importPath)? resolveImport,
  Set<String>? visitedImports,
}) {
  final visited = visitedImports ?? <String>{};
  final cleaned = cssSource.replaceAll(_cssCommentRe, '');
  final rawValues = <String, String>{};
  final resolved = <String, Color>{};

  if (resolveImport != null) {
    for (final m in _cssImportRe.allMatches(cleaned)) {
      final target = (m.group(1) ?? m.group(2) ?? '').trim();
      if (target.isEmpty || visited.contains(target)) continue;
      visited.add(target);
      final importedCss = resolveImport(target);
      if (importedCss != null && importedCss.isNotEmpty) {
        resolved.addAll(
          parseGtkDefineColors(
            importedCss,
            resolveImport: resolveImport,
            visitedImports: visited,
          ),
        );
      }
    }
  }

  for (final m in _gtkDefineColorRe.allMatches(cleaned)) {
    final name = m.group(1)!.trim().toLowerCase();
    final expr = m.group(2)!.trim();
    rawValues[name] = expr;
  }

  Color? evalExpr(String expr, Set<String> stack) {
    final trimmed = expr.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('@')) {
      final ref = trimmed.substring(1).trim().toLowerCase();
      if (resolved.containsKey(ref)) return resolved[ref];
      if (rawValues.containsKey(ref) && !stack.contains(ref)) {
        stack.add(ref);
        return evalExpr(rawValues[ref]!, stack);
      }
      return null;
    }
    final alphaMatch = _gtkAlphaFnRe.firstMatch(trimmed);
    if (alphaMatch != null) {
      final inner = evalExpr(alphaMatch.group(1)!, stack);
      final factor = double.tryParse(alphaMatch.group(2)!);
      if (inner != null && factor != null) {
        final nextAlpha = (inner.a * factor).clamp(0.0, 1.0);
        return inner.withValues(alpha: nextAlpha);
      }
      return null;
    }
    return parseHexOrCssColor(trimmed);
  }

  for (final entry in rawValues.entries) {
    final color = evalExpr(entry.value, {entry.key});
    if (color != null) {
      resolved[entry.key] = color;
    }
  }

  return resolved;
}

/// Converts parsed GTK4/GTK3 `@define-color` tokens into a cohesive
/// [SystemMaterialPalette], automatically inferring dark vs light from
/// `window_bg_color` / `view_bg_color` luminance.
SystemMaterialPalette? paletteFromGtkColors(
  Map<String, Color> gtk, {
  Brightness? fallbackBrightness,
  Color fallbackSeed = const Color(0xFF2DD4BF),
  String sourceLabel = 'GTK CSS (colors.css)',
}) {
  if (gtk.isEmpty) return null;

  Color? pick(List<String> keys) {
    for (final k in keys) {
      final c = gtk[k];
      if (c != null) return c;
    }
    return null;
  }

  final bgRaw = pick([
    'window_bg_color',
    'theme_bg_color',
    'view_bg_color',
    'background',
  ]);
  final accentRaw = pick([
    'accent_bg_color',
    'accent_color',
    'theme_selected_bg_color',
    'primary',
  ]);
  if (bgRaw == null && accentRaw == null) return null;

  final brightness = bgRaw != null
      ? (bgRaw.computeLuminance() >= 0.45 ? Brightness.light : Brightness.dark)
      : (fallbackBrightness ?? Brightness.dark);
  final isLight = brightness == Brightness.light;
  final seed = accentRaw ?? fallbackSeed;
  final seeded = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);

  final bg = bgRaw?.withValues(alpha: 1.0) ??
      (isLight ? seeded.surfaceContainer : seeded.surface);

  Color opaqueOverBg(Color? c, Color fallback) {
    if (c == null) return fallback;
    if (c.a >= 0.999) return c;
    return Color.alphaBlend(c, bg);
  }

  final shellSurface = opaqueOverBg(
    pick([
      'sidebar_bg_color',
      'headerbar_bg_color',
      'secondary_sidebar_bg_color',
      'surface_container_low',
    ]),
    Color.lerp(bg, seeded.surfaceContainerLow, 0.5) ?? seeded.surfaceContainerLow,
  );
  final elevated = opaqueOverBg(
    pick(['view_bg_color', 'popover_bg_color', 'dialog_bg_color']),
    Color.lerp(bg, isLight ? Colors.white : Colors.white, isLight ? 0.35 : 0.05) ??
        seeded.surfaceContainer,
  );
  final card = opaqueOverBg(
    pick(['card_bg_color', 'popover_bg_color', 'dialog_bg_color']),
    Color.lerp(
          elevated,
          isLight ? Colors.white : Colors.white,
          isLight ? 0.55 : 0.06,
        ) ??
        seeded.surfaceContainerHigh,
  );

  final rawLine = opaqueOverBg(
    pick(['borders', 'card_shade_color', 'outline_variant']),
    seeded.outlineVariant,
  );
  final line = AppColors.contrastRatio(rawLine, card) >= 1.18
      ? rawLine
      : (Color.lerp(card, isLight ? Colors.black : Colors.white, 0.14) ??
            seeded.outlineVariant);

  final rawText = opaqueOverBg(
    pick(['window_fg_color', 'view_fg_color', 'theme_fg_color', 'card_fg_color']),
    seeded.onSurface,
  );
  final text = AppColors.ensureContrast(
    AppColors.ensureContrast(rawText, bg, minRatio: 7.0),
    card,
    minRatio: 7.0,
  );
  final rawDim = Color.lerp(text, bg, isLight ? 0.32 : 0.30) ?? seeded.onSurfaceVariant;
  final dim = AppColors.ensureContrast(
    AppColors.ensureContrast(rawDim, bg, minRatio: 4.5),
    card,
    minRatio: 4.5,
  );
  final faintBase = Color.lerp(dim, bg, isLight ? 0.16 : 0.18) ?? dim;
  final faint = AppColors.ensureContrast(
    AppColors.ensureContrast(faintBase, bg, minRatio: 3.2),
    card,
    minRatio: 3.2,
  );

  final accent = opaqueOverBg(accentRaw, seeded.primary);
  final onAccent = AppColors.ensureContrast(
    opaqueOverBg(
      pick(['accent_fg_color', 'theme_selected_fg_color']),
      AppAccent.onAccentFor(accent),
    ),
    accent,
    minRatio: 4.5,
  );

  final ok = opaqueOverBg(
    pick(['success_bg_color', 'success_color']),
    isLight ? AppColors.semanticOkLight : AppColors.semanticOk,
  );
  final warn = opaqueOverBg(
    pick(['warning_bg_color', 'warning_color']),
    isLight ? AppColors.semanticWarnLight : AppColors.semanticWarn,
  );
  final err = opaqueOverBg(
    pick(['error_bg_color', 'error_color', 'destructive_bg_color']),
    seeded.error,
  );

  final colors = AppColors(
    bg: bg,
    elevated: elevated,
    card: card,
    line: line,
    text: text,
    dim: dim,
    faint: faint,
    accent: accent,
    accentDim: accent.withValues(alpha: 0.15),
    accentLine: accent.withValues(alpha: 0.40),
    onAccent: onAccent,
    secondary: seeded.secondary,
    tertiary: seeded.tertiary,
    ok: ok,
    warn: warn,
    err: err,
    shellSurface: shellSurface,
    isLight: isLight,
  );

  final scheme = seeded.copyWith(
    brightness: brightness,
    primary: accent,
    onPrimary: onAccent,
    error: err,
    surface: elevated,
    onSurface: text,
    onSurfaceVariant: dim,
    outline: line,
    outlineVariant: line.withValues(alpha: 0.65),
    surfaceContainerLowest: bg,
    surfaceContainerLow: shellSurface,
    surfaceContainer: elevated,
    surfaceContainerHigh: card,
  );

  return SystemMaterialPalette(
    colors: colors,
    colorScheme: scheme,
    source: SystemThemeSource.gtkCss,
    sourceLabel: sourceLabel,
    brightness: brightness,
  );
}

/// Parses XDG Desktop Portal `org.freedesktop.appearance` `accent-color` output
/// from `gdbus` (e.g. `(<(0.21, 0.52, 0.89)>,)`) or `dbus-send` (`double ...`).
Color? parseXdgPortalAccentColor(String output) {
  // gdbus tuple format: (0.207843, 0.517647, 0.894118)
  final tupleRe = RegExp(
    r'\(\s*([0-9]+(?:\.[0-9]+)?)\s*,\s*([0-9]+(?:\.[0-9]+)?)\s*,\s*([0-9]+(?:\.[0-9]+)?)\s*\)',
  );
  final tupleMatch = tupleRe.firstMatch(output);
  if (tupleMatch != null) {
    final r = double.tryParse(tupleMatch.group(1)!);
    final g = double.tryParse(tupleMatch.group(2)!);
    final b = double.tryParse(tupleMatch.group(3)!);
    if (r != null && g != null && b != null && r <= 1.0 && g <= 1.0 && b <= 1.0) {
      return Color.fromARGB(
        255,
        (r * 255).round().clamp(0, 255),
        (g * 255).round().clamp(0, 255),
        (b * 255).round().clamp(0, 255),
      );
    }
  }

  // dbus-send format: three `double <val>` lines.
  final doubles = RegExp(r'double\s+([0-9]+(?:\.[0-9]+)?)')
      .allMatches(output)
      .map((m) => double.tryParse(m.group(1)!))
      .whereType<double>()
      .toList();
  if (doubles.length >= 3 &&
      doubles[0] <= 1.0 &&
      doubles[1] <= 1.0 &&
      doubles[2] <= 1.0) {
    return Color.fromARGB(
      255,
      (doubles[0] * 255).round().clamp(0, 255),
      (doubles[1] * 255).round().clamp(0, 255),
      (doubles[2] * 255).round().clamp(0, 255),
    );
  }
  return null;
}

/// Parses XDG Desktop Portal `org.freedesktop.appearance` `color-scheme` output:
/// `1` -> [Brightness.dark], `2` -> [Brightness.light], `0`/other -> `null`.
Brightness? parseXdgPortalColorScheme(String output) {
  final match = RegExp(r'uint32\s+(\d+)').firstMatch(output);
  if (match == null) return null;
  return switch (int.tryParse(match.group(1)!)) {
    1 => Brightness.dark,
    2 => Brightness.light,
    _ => null,
  };
}

/// Cross-platform loader & live watcher for Material You / system dynamic
/// themes across Linux, Android, Windows, macOS, iOS, and Web.
class SystemMaterialThemeService {
  const SystemMaterialThemeService({
    this.linuxConfigRootOverride,
    this.watchDebounce = const Duration(milliseconds: 150),
  });

  /// Optional override for `~/.config` on Linux (primarily for unit tests).
  final String? linuxConfigRootOverride;

  /// Debounce duration for file-system hot-reload events on Linux.
  final Duration watchDebounce;

  /// Loads the current system Material You palette once.
  Future<SystemMaterialPalette> loadCurrent({
    Brightness? brightness,
    Color fallbackSeed = const Color(0xFF2DD4BF),
  }) {
    final effectiveBrightness =
        brightness ?? PlatformDispatcher.instance.platformBrightness;
    return platform.loadSystemMaterialPalette(
      brightness: effectiveBrightness,
      fallbackSeed: fallbackSeed,
      linuxConfigRootOverride: linuxConfigRootOverride,
    );
  }

  /// Watches for live palette changes (e.g. `matugen` regenerating
  /// `colors.json` or GTK `colors.css` on Linux).
  Stream<SystemMaterialPalette> watch({
    Brightness Function()? brightnessProvider,
    Color Function()? fallbackSeedProvider,
  }) {
    return platform.watchSystemMaterialPalette(
      brightnessProvider:
          brightnessProvider ??
          () => PlatformDispatcher.instance.platformBrightness,
      fallbackSeedProvider:
          fallbackSeedProvider ?? () => const Color(0xFF2DD4BF),
      linuxConfigRootOverride: linuxConfigRootOverride,
      debounce: watchDebounce,
    );
  }
}
