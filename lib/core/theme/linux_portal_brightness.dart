import 'dart:ui' show Brightness;

import 'linux_portal_brightness_stub.dart'
    if (dart.library.io) 'linux_portal_brightness_io.dart'
    as platform;

/// Parses the XDG Desktop Portal `org.freedesktop.appearance` `color-scheme`
/// uint32 value:
/// - `1` => prefer dark (`Brightness.dark`)
/// - `2` => prefer light (`Brightness.light`)
/// - `0` or anything else => no preference (`null`)
Brightness? parsePortalColorSchemeValue(int? code) => switch (code) {
  1 => Brightness.dark,
  2 => Brightness.light,
  _ => null,
};

/// Parses GNOME / GTK `color-scheme` string values (e.g. `'prefer-dark'`,
/// `'prefer-light'`, `'default'`).
Brightness? parseGtkColorSchemeString(String? raw) {
  if (raw == null) return null;
  final normalized = raw.trim().replaceAll("'", '').replaceAll('"', '').toLowerCase();
  if (normalized == 'prefer-dark' || normalized == 'dark') {
    return Brightness.dark;
  }
  if (normalized == 'prefer-light' || normalized == 'light') {
    return Brightness.light;
  }
  return null;
}

/// Infers brightness from a `GTK_THEME` environment value or theme name
/// (e.g. `Adwaita:dark`, `Breeze-Dark`, `Catppuccin-Mocha-Dark`).
Brightness? parseGtkThemeName(String? raw) {
  if (raw == null) return null;
  final lower = raw.trim().toLowerCase();
  if (lower.isEmpty) return null;
  if (lower.endsWith(':dark') ||
      lower.endsWith('-dark') ||
      lower.endsWith('_dark') ||
      lower.contains('dark')) {
    return Brightness.dark;
  }
  if (lower.endsWith(':light') ||
      lower.endsWith('-light') ||
      lower.endsWith('_light')) {
    return Brightness.light;
  }
  return null;
}

/// Parses KDE's `~/.config/kdeglobals` `ColorScheme=...` entry under `[General]`.
Brightness? parseKdeGlobalsColorScheme(String contents) {
  var inGeneral = false;
  for (final rawLine in contents.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) continue;
    if (line.startsWith('[') && line.endsWith(']')) {
      inGeneral = line.toLowerCase() == '[general]';
      continue;
    }
    if (!inGeneral) continue;
    final eq = line.indexOf('=');
    if (eq <= 0) continue;
    final key = line.substring(0, eq).trim().toLowerCase();
    if (key != 'colorscheme') continue;
    final value = line.substring(eq + 1).trim().toLowerCase();
    if (value.contains('dark') || value.contains('amoled') || value.contains('noir')) {
      return Brightness.dark;
    }
    if (value.contains('light') || value.contains('day')) {
      return Brightness.light;
    }
    return null;
  }
  return null;
}

/// Reads and watches the Linux desktop light/dark color-scheme preference via
/// XDG Desktop Portal (`org.freedesktop.portal.Settings`) with desktop-agnostic
/// fallbacks (`org.gnome.desktop.interface`, `GTK_THEME`, `kdeglobals`,
/// `gsettings`).
///
/// Returns `null` / empty stream on non-Linux platforms, web, and inside
/// `flutter test` (`FLUTTER_TEST`) so Flutter's native
/// `PlatformDispatcher.instance.platformBrightness` continues to drive
/// `ThemeMode.system` cleanly everywhere else.
class LinuxPortalBrightnessService {
  const LinuxPortalBrightnessService();

  /// Reads the current Linux desktop brightness preference, or `null` if not
  /// applicable / no preference is set.
  Future<Brightness?> readCurrent() => platform.readLinuxPortalBrightness();

  /// Streams live brightness changes from `org.freedesktop.portal.Settings`'s
  /// `SettingChanged` signal on Linux.
  Stream<Brightness?> watch() => platform.watchLinuxPortalBrightness();
}
