import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Cross-platform CJK, Cyrillic, and European fallback font stack layered
/// behind `Inter` so Chinese (SC/TC), Japanese, Korean, and extended Latin
/// scripts render crisply on Linux Wayland+Vulkan (including Denial), Windows,
/// macOS, Android, iOS, and Web.
const List<String> kKikiteFontFamilyFallback = <String>[
  'Noto Sans CJK SC',
  'Noto Sans CJK TC',
  'Noto Sans CJK JP',
  'Noto Sans CJK KR',
  'Noto Sans SC',
  'Noto Sans TC',
  'Noto Sans JP',
  'Noto Sans KR',
  'PingFang SC',
  'PingFang TC',
  'Hiragino Sans',
  'Apple SD Gothic Neo',
  'Microsoft YaHei UI',
  'Microsoft JhengHei UI',
  'Yu Gothic UI',
  'Malgun Gothic',
  'WenQuanYi Micro Hei',
  'Noto Sans',
  'sans-serif',
];

final Map<(AppThemeMode, AppAccent), ThemeData> _themeCache = {};

/// Builds (and caches) the Material ThemeData from Kikite's token set.
///
/// When [overrideColors] or [overrideColorScheme] is supplied (e.g. for live
/// [AppThemeMode.materialYou] palettes), the static preset cache is bypassed so
/// hot-reloaded system colors take effect immediately.
ThemeData buildAppTheme(
  AppThemeMode mode,
  AppAccent accent, {
  AppColors? overrideColors,
  ColorScheme? overrideColorScheme,
  double? windowOpacity,
  Brightness? brightnessOverride,
}) {
  final hasCustomOpacity = windowOpacity != null && windowOpacity < 0.999;
  if (overrideColors != null ||
      overrideColorScheme != null ||
      mode.isMaterialYou ||
      hasCustomOpacity ||
      brightnessOverride != null) {
    return _buildAppThemeUncached(
      mode,
      accent,
      overrideColors: overrideColors,
      overrideColorScheme: overrideColorScheme,
      windowOpacity: hasCustomOpacity ? windowOpacity : null,
      brightnessOverride: brightnessOverride,
    );
  }
  return _themeCache.putIfAbsent(
    (mode, accent),
    () => _buildAppThemeUncached(mode, accent),
  );
}

ThemeData _buildAppThemeUncached(
  AppThemeMode mode,
  AppAccent accent, {
  AppColors? overrideColors,
  ColorScheme? overrideColorScheme,
  double? windowOpacity,
  Brightness? brightnessOverride,
}) {
  final baseColors =
      overrideColors ??
      (overrideColorScheme != null
          ? AppColors.fromColorScheme(overrideColorScheme)
          : AppColors.from(
              mode,
              accent,
              brightnessOverride: brightnessOverride,
            ));
  final solidColors = mode == AppThemeMode.materialYouAmoled
      ? baseColors.toAmoled()
      : baseColors;
  final c = windowOpacity != null
      ? solidColors.withWindowOpacity(windowOpacity)
      : solidColors;
  final modalCard = windowOpacity != null
      ? solidColors.card.withValues(alpha: math.max(c.card.a, 0.92))
      : c.card;
  final brightness = c.isLight ? Brightness.light : Brightness.dark;

  final seeded =
      overrideColorScheme ??
      ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: brightness,
      );
  final surfaceHighest =
      Color.lerp(c.card, c.text, c.isLight ? 0.04 : 0.06) ?? c.card;

  final colorScheme = seeded.copyWith(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.secondary,
    onSecondary: AppAccent.onAccentFor(c.secondary),
    secondaryContainer:
        overrideColorScheme?.secondaryContainer ??
        Color.alphaBlend(
          c.secondary.withValues(alpha: c.isLight ? 0.16 : 0.22),
          c.card,
        ),
    onSecondaryContainer: overrideColorScheme?.onSecondaryContainer ?? c.text,
    tertiary: c.tertiary,
    onTertiary: AppAccent.onAccentFor(c.tertiary),
    tertiaryContainer:
        overrideColorScheme?.tertiaryContainer ??
        Color.alphaBlend(
          c.tertiary.withValues(alpha: c.isLight ? 0.15 : 0.20),
          c.card,
        ),
    onTertiaryContainer: overrideColorScheme?.onTertiaryContainer ?? c.text,
    error: c.err,
    onError: AppAccent.onAccentFor(c.err),
    surface: c.elevated,
    onSurface: c.text,
    onSurfaceVariant: c.dim,
    outline: c.line,
    outlineVariant: c.line.withValues(alpha: 0.65),
    surfaceContainerLowest: c.bg,
    surfaceContainerLow: c.shellSurface,
    surfaceContainer: c.elevated,
    surfaceContainerHigh: c.card,
    surfaceContainerHighest: surfaceHighest,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    fontFamilyFallback: kKikiteFontFamilyFallback,
    scaffoldBackgroundColor: c.bg,
    colorScheme: colorScheme,
    extensions: [c],
  );

  return base.copyWith(
    dividerColor: c.line,
    cardColor: c.card,
    // Avoid PredictiveBackPageTransitionsBuilder on Android, which can hijack
    // back gestures for hidden ShellRoute pages behind ExpandedPlayerOverlay.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        ...base.pageTransitionsTheme.builders,
        TargetPlatform.android: const FadeForwardsPageTransitionsBuilder(),
      },
    ),
    textTheme: base.textTheme.copyWith(
      headlineMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: c.text,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: c.text,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: c.text,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: c.text,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        color: c.dim,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: c.faint,
        letterSpacing: 0.8,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.elevated,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      hintStyle: TextStyle(color: c.faint, fontSize: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: BorderSide(color: c.accent, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        side: BorderSide(color: c.line),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.secondaryContainer;
          }
          return c.elevated;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onSecondaryContainer;
          }
          return c.dim;
        }),
        side: WidgetStatePropertyAll(BorderSide(color: c.line)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          ),
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: c.elevated,
      selectedColor: colorScheme.secondaryContainer,
      side: BorderSide(color: c.line),
      labelStyle: TextStyle(color: c.text, fontSize: 12.5),
      secondaryLabelStyle: TextStyle(
        color: colorScheme.onSecondaryContainer,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: modalCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: BorderSide(color: c.line),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: modalCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: BorderSide(color: c.line),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: modalCard,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusXl),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.card,
      contentTextStyle: TextStyle(color: c.text, fontFamily: 'Inter'),
      actionTextColor: c.accent,
      closeIconColor: c.dim,
      behavior: SnackBarBehavior.floating,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.dragged)
            ? 8.0
            : 5.5,
      ),
      crossAxisMargin: 5,
      radius: const Radius.circular(999),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.dragged)
            ? c.dim.withValues(alpha: 0.65)
            : c.dim.withValues(alpha: 0.36),
      ),
      trackColor: const WidgetStatePropertyAll(Colors.transparent),
      trackBorderColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
