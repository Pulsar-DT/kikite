import 'package:material_ui/material_ui.dart';

/// Supported visual themes.
enum AppThemeMode {
  dark('dark', 'Dark'),
  light('light', 'Light'),
  amoled('amoled', 'AMOLED');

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

  static const double radiusSm = 8;
  static const double radiusMd = 10;
  static const double radiusLg = 14;
  static const double radiusXl = 18;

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
          ok: semanticOk,
          warn: semanticWarn,
          err: semanticErr,
          shellSurface: tint(const Color(0xFF060609), 0.03),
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
