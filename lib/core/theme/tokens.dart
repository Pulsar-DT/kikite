import 'package:material_ui/material_ui.dart';

/// Supported visual themes — includes neutral modes plus curated multi-tone
/// palettes with distinct canvas, surface, secondary, and tertiary identities.
enum AppThemeMode {
  dark('dark', 'Dark'),
  light('light', 'Light'),
  amoled('amoled', 'AMOLED'),
  midnight('midnight', 'Midnight'),
  nordic('nordic', 'Nordic'),
  espresso('espresso', 'Espresso'),
  sakura('sakura', 'Sakura'),
  forest('forest', 'Forest');

  const AppThemeMode(this.id, this.label);
  final String id;
  final String label;

  static AppThemeMode fromId(String? id) => values.firstWhere(
    (e) => e.id == id,
    orElse: () => AppThemeMode.dark,
  );
}

/// Fixed accent palette.
enum AppAccent {
  teal('teal', 'Teal', Color(0xFF2DD4BF), Color(0xFF0F766E)),
  green('green', 'Green', Color(0xFF3DDC84), Color(0xFF166534)),
  blue('blue', 'Blue', Color(0xFF60A5FA), Color(0xFF1D4ED8)),
  purple('purple', 'Purple', Color(0xFFA78BFA), Color(0xFF7C3AED)),
  orange('orange', 'Orange', Color(0xFFFB923C), Color(0xFF9A3412)),
  pink('pink', 'Pink', Color(0xFFF472B6), Color(0xFFBE185D));

  const AppAccent(this.id, this.label, this.color, this.lightColor);
  final String id;
  final String label;
  final Color color;
  final Color lightColor;

  Color colorFor(AppThemeMode mode) =>
      mode == AppThemeMode.light ? lightColor : color;

  Color get dim => color.withValues(alpha: 0.15);
  Color get line => color.withValues(alpha: 0.40);

  Color get onAccent => onAccentFor(color);

  static Color onAccentFor(Color accentColor) =>
      accentColor.computeLuminance() > 0.28
      ? const Color(0xFF0B0B0E)
      : Colors.white;

  static AppAccent fromId(String? id) => values.firstWhere(
    (e) => e.id == id,
    orElse: () => AppAccent.teal,
  );
}

/// Dynamic cover-art ambience rendering modes.
enum AmbienceStyle {
  blur('blur', 'Blur'),
  gradient('gradient', 'Gradient'),
  solid('solid', 'Solid'),
  none('none', 'None');

  const AmbienceStyle(this.id, this.label);
  final String id;
  final String label;

  static AmbienceStyle fromId(String? id) => values.firstWhere(
    (e) => e.id == id,
    orElse: () => AmbienceStyle.blur,
  );
}

/// Layout breakpoints derived purely from window width.
enum AppLayoutClass {
  compact,
  medium,
  expanded;

  static const double compactMax = 600.0;
  static const double mediumMax = 840.0;

  static AppLayoutClass fromWidth(double width) {
    if (width < compactMax) return AppLayoutClass.compact;
    if (width <= mediumMax) return AppLayoutClass.medium;
    return AppLayoutClass.expanded;
  }

  bool get isDesktopShell => this == AppLayoutClass.expanded;
  bool get isSplitPlayer => this != AppLayoutClass.compact;
}

/// Viewport-responsive UI scale multiplier for high-resolution displays
/// (1080p -> 1440p -> 4K) while keeping `<= 1280px` at `1.0`.
abstract final class AppScale {
  static double uiScaleForWidth(double width) {
    if (width <= 1280.0) return 1.0;
    final double raw;
    if (width <= 1920.0) {
      raw = 1.0 + ((width - 1280.0) / (1920.0 - 1280.0)) * 0.15;
    } else if (width <= 2560.0) {
      raw = 1.15 + ((width - 1920.0) / (2560.0 - 1920.0)) * 0.15;
    } else {
      raw = 1.30 + ((width - 2560.0) / (3840.0 - 2560.0)) * 0.20;
    }
    return raw.clamp(1.0, 1.55);
  }

  static double of(BuildContext context) =>
      uiScaleForWidth(MediaQuery.sizeOf(context).width);
}

/// Standard cover art tiers.
abstract final class CoverSizes {
  static const double row = 46;
  static const double list = 56;
  static const double homeCard = 176;
  static const double gridMin = 192;
  static const double detail = 200;
  static const double miniPlayer = 52;
  static const double playerLarge = 480;
}

/// Spacing, radius, and timing constants (single source of truth).
abstract final class AppTokens {
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 18;
  static const double spaceXl = 24;
  static const double space2xl = 36;

  static const double radiusSm = 6;
  static const double radiusMd = 8;
  static const double radiusLg = 12;
  static const double radiusXl = 16;

  static const double sidebarWidth = 248;
  static const double miniCardHeight = 76;
  static const double miniBarHeight = 90;

  static const Duration uiMotion = Duration(milliseconds: 200);
  static const Duration ambienceFade = Duration(milliseconds: 700);
}

/// Semantic + neutral palette attached via ThemeExtension.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.elevated,
    required this.card,
    required this.line,
    required this.text,
    required this.dim,
    required this.faint,
    required this.accent,
    required this.accentDim,
    required this.accentLine,
    required this.onAccent,
    required this.secondary,
    required this.tertiary,
    required this.ok,
    required this.warn,
    required this.err,
    required this.shellSurface,
    required this.isLight,
  });

  final Color bg;
  final Color elevated;
  final Color card;
  final Color line;
  final Color text;
  final Color dim;
  final Color faint;
  final Color accent;
  final Color accentDim;
  final Color accentLine;
  final Color onAccent;
  final Color secondary;
  final Color tertiary;
  final Color ok;
  final Color warn;
  final Color err;
  final Color shellSurface;
  final bool isLight;

  static const Color semanticOk = Color(0xFF34D399);
  static const Color semanticWarn = Color(0xFFFBBF24);
  static const Color semanticErr = Color(0xFFF87171);

  static const Color semanticOkLight = Color(0xFF047857);
  static const Color semanticWarnLight = Color(0xFF92400E);
  static const Color semanticErrLight = Color(0xFFB91C1C);

  factory AppColors.from(AppThemeMode mode, AppAccent accent) {
    final accentColor = accent.colorFor(mode);
    final accentDim = accentColor.withValues(alpha: 0.15);
    final accentLine = accentColor.withValues(alpha: 0.40);
    final onAccent = AppAccent.onAccentFor(accentColor);

    // Subtly harmonize neutral surfaces and borders with the active accent's
    // hue so every theme/accent pair forms a cohesive tonal palette rather than
    // flat grey + isolated accent.
    Color tint(Color base, double amount) =>
        Color.lerp(base, accentColor, amount) ?? base;

    // Analogous secondary/tertiary shift for neutral modes so even Dark/Light/
    // AMOLED have genuine 3-tone depth instead of repeating one accent color.
    final hsl = HSLColor.fromColor(accentColor);
    final shiftedSecondary = hsl
        .withHue((hsl.hue + 34) % 360)
        .withSaturation((hsl.saturation * 0.72).clamp(0.25, 0.85))
        .toColor();
    final shiftedTertiary = hsl
        .withHue((hsl.hue + 320) % 360)
        .withSaturation((hsl.saturation * 0.68).clamp(0.25, 0.82))
        .toColor();

    switch (mode) {
      case AppThemeMode.light:
        return AppColors(
          bg: tint(const Color(0xFFECECF2), 0.035),
          elevated: tint(const Color(0xFFF6F6FA), 0.025),
          card: tint(const Color(0xFFFFFFFF), 0.012),
          line: tint(const Color(0xFFD2D2DC), 0.08),
          text: tint(const Color(0xFF15161B), 0.04),
          dim: tint(const Color(0xFF525460), 0.06),
          faint: tint(const Color(0xFF646673), 0.05),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: shiftedSecondary,
          tertiary: shiftedTertiary,
          ok: semanticOkLight,
          warn: semanticWarnLight,
          err: semanticErrLight,
          shellSurface: tint(const Color(0xFFF1F1F7), 0.04),
          isLight: true,
        );
      case AppThemeMode.amoled:
        return AppColors(
          bg: const Color(0xFF000000),
          elevated: tint(const Color(0xFF0C0C10), 0.04),
          card: tint(const Color(0xFF131319), 0.055),
          line: tint(const Color(0xFF24242F), 0.09),
          text: const Color(0xFFF2F2F5),
          dim: tint(const Color(0xFF9A9AA6), 0.06),
          faint: tint(const Color(0xFF848492), 0.05),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: shiftedSecondary,
          tertiary: shiftedTertiary,
          ok: semanticOk,
          warn: semanticWarn,
          err: semanticErr,
          shellSurface: tint(const Color(0xFF060609), 0.03),
          isLight: false,
        );
      case AppThemeMode.midnight:
        return AppColors(
          bg: const Color(0xFF0B1020),
          elevated: const Color(0xFF131B32),
          card: const Color(0xFF1A2442),
          line: const Color(0xFF29365E),
          text: const Color(0xFFEDF1FC),
          dim: const Color(0xFF9AA7CC),
          faint: const Color(0xFF7583AC),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: const Color(0xFF818CF8),
          tertiary: const Color(0xFF38BDF8),
          ok: semanticOk,
          warn: semanticWarn,
          err: semanticErr,
          shellSurface: const Color(0xFF0E1428),
          isLight: false,
        );
      case AppThemeMode.nordic:
        return AppColors(
          bg: const Color(0xFF1B212C),
          elevated: const Color(0xFF242B39),
          card: const Color(0xFF2D3647),
          line: const Color(0xFF3E4A60),
          text: const Color(0xFFECEFF4),
          dim: const Color(0xFFA7B3C7),
          faint: const Color(0xFF8290A8),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: const Color(0xFF88C0D0),
          tertiary: const Color(0xFFA3BE8C),
          ok: const Color(0xFFA3BE8C),
          warn: const Color(0xFFEBCB8B),
          err: const Color(0xFFBF616A),
          shellSurface: const Color(0xFF1F2633),
          isLight: false,
        );
      case AppThemeMode.espresso:
        return AppColors(
          bg: const Color(0xFF14100E),
          elevated: const Color(0xFF1F1916),
          card: const Color(0xFF2A221E),
          line: const Color(0xFF3E332D),
          text: const Color(0xFFF5EDE4),
          dim: const Color(0xFFB8A99B),
          faint: const Color(0xFF8E7E70),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: const Color(0xFFE5A158),
          tertiary: const Color(0xFF9BB582),
          ok: const Color(0xFF9BB582),
          warn: const Color(0xFFE5A158),
          err: const Color(0xFFE07A68),
          shellSurface: const Color(0xFF191411),
          isLight: false,
        );
      case AppThemeMode.sakura:
        return AppColors(
          bg: const Color(0xFF161019),
          elevated: const Color(0xFF211826),
          card: const Color(0xFF2C2033),
          line: const Color(0xFF42314C),
          text: const Color(0xFFF5ECF4),
          dim: const Color(0xFFB9A3BE),
          faint: const Color(0xFF8E7896),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: const Color(0xFFE899B8),
          tertiary: const Color(0xFFC4A7E7),
          ok: const Color(0xFF8BD5CA),
          warn: const Color(0xFFF6C177),
          err: const Color(0xFFEB6F92),
          shellSurface: const Color(0xFF1B1420),
          isLight: false,
        );
      case AppThemeMode.forest:
        return AppColors(
          bg: const Color(0xFF0E1512),
          elevated: const Color(0xFF16211C),
          card: const Color(0xFF1E2D26),
          line: const Color(0xFF2E4339),
          text: const Color(0xFFECF3EE),
          dim: const Color(0xFF9BB2A4),
          faint: const Color(0xFF768F80),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: const Color(0xFF7FBF9F),
          tertiary: const Color(0xFFE0B866),
          ok: const Color(0xFF7FBF9F),
          warn: const Color(0xFFE0B866),
          err: const Color(0xFFE67E80),
          shellSurface: const Color(0xFF121B17),
          isLight: false,
        );
      case AppThemeMode.dark:
        return AppColors(
          bg: tint(const Color(0xFF0E0F12), 0.025),
          elevated: tint(const Color(0xFF17181E), 0.045),
          card: tint(const Color(0xFF202129), 0.06),
          line: tint(const Color(0xFF2C2D38), 0.10),
          text: const Color(0xFFF4F4F6),
          dim: tint(const Color(0xFF9B9CA8), 0.07),
          faint: tint(const Color(0xFF838594), 0.06),
          accent: accentColor,
          accentDim: accentDim,
          accentLine: accentLine,
          onAccent: onAccent,
          secondary: shiftedSecondary,
          tertiary: shiftedTertiary,
          ok: semanticOk,
          warn: semanticWarn,
          err: semanticErr,
          shellSurface: tint(const Color(0xFF121318), 0.038),
          isLight: false,
        );
    }
  }

  @override
  AppColors copyWith({
    Color? bg,
    Color? elevated,
    Color? card,
    Color? line,
    Color? text,
    Color? dim,
    Color? faint,
    Color? accent,
    Color? accentDim,
    Color? accentLine,
    Color? onAccent,
    Color? secondary,
    Color? tertiary,
    Color? ok,
    Color? warn,
    Color? err,
    Color? shellSurface,
    bool? isLight,
  }) => AppColors(
    bg: bg ?? this.bg,
    elevated: elevated ?? this.elevated,
    card: card ?? this.card,
    line: line ?? this.line,
    text: text ?? this.text,
    dim: dim ?? this.dim,
    faint: faint ?? this.faint,
    accent: accent ?? this.accent,
    accentDim: accentDim ?? this.accentDim,
    accentLine: accentLine ?? this.accentLine,
    onAccent: onAccent ?? this.onAccent,
    secondary: secondary ?? this.secondary,
    tertiary: tertiary ?? this.tertiary,
    ok: ok ?? this.ok,
    warn: warn ?? this.warn,
    err: err ?? this.err,
    shellSurface: shellSurface ?? this.shellSurface,
    isLight: isLight ?? this.isLight,
  );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      card: Color.lerp(card, other.card, t)!,
      line: Color.lerp(line, other.line, t)!,
      text: Color.lerp(text, other.text, t)!,
      dim: Color.lerp(dim, other.dim, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentDim: Color.lerp(accentDim, other.accentDim, t)!,
      accentLine: Color.lerp(accentLine, other.accentLine, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      ok: Color.lerp(ok, other.ok, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      err: Color.lerp(err, other.err, t)!,
      shellSurface: Color.lerp(shellSurface, other.shellSurface, t)!,
      isLight: t < 0.5 ? isLight : other.isLight,
    );
  }
}

extension AppColorsBuildContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
