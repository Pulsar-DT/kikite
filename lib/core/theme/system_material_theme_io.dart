import 'dart:async';
import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'system_material_theme.dart';

String? _resolveLinuxConfigRoot(String? override) {
  if (override != null && override.trim().isNotEmpty) {
    return override.trim();
  }
  final xdg = Platform.environment['XDG_CONFIG_HOME']?.trim();
  if (xdg != null && xdg.isNotEmpty) return xdg;
  final home = Platform.environment['HOME']?.trim();
  if (home != null && home.isNotEmpty) return p.join(home, '.config');
  return null;
}

Future<SystemMaterialPalette?> _tryLoadLinuxKikiteJson(
  String configRoot, {
  required Brightness brightness,
  required Color fallbackSeed,
}) async {
  final file = File(p.join(configRoot, 'kikite', 'colors.json'));
  try {
    if (!await file.exists()) return null;
    final contents = await file.readAsString();
    return parseMatugenColorsJson(
      contents,
      preferredBrightness: brightness,
      fallbackSeed: fallbackSeed,
      sourceLabel: 'matugen (~/.config/kikite/colors.json)',
    );
  } catch (_) {
    return null;
  }
}

Future<SystemMaterialPalette?> _tryLoadLinuxGtkCss(
  String configRoot, {
  required Brightness brightness,
  required Color fallbackSeed,
}) async {
  final candidates = <(String relDir, String fileName, String label)>[
    ('gtk-4.0', 'colors.css', 'GTK 4 (colors.css)'),
    ('gtk-4.0', 'gtk.css', 'GTK 4 (gtk.css)'),
    ('gtk-3.0', 'colors.css', 'GTK 3 (colors.css)'),
    ('gtk-3.0', 'gtk.css', 'GTK 3 (gtk.css)'),
  ];

  for (final candidate in candidates) {
    final dirPath = p.join(configRoot, candidate.$1);
    final file = File(p.join(dirPath, candidate.$2));
    try {
      if (!await file.exists()) continue;
      final contents = await file.readAsString();
      final parsed = parseGtkDefineColors(
        contents,
        resolveImport: (importTarget) =>
            _readGtkImportSync(dirPath, importTarget),
      );
      final palette = paletteFromGtkColors(
        parsed,
        fallbackBrightness: brightness,
        fallbackSeed: fallbackSeed,
        sourceLabel: candidate.$3,
      );
      if (palette != null) return palette;
    } catch (_) {
      // Ignore unreadable/partial files and continue to next candidate.
    }
  }
  return null;
}

String? _readGtkImportSync(String baseDir, String importTarget) {
  try {
    var pathStr = importTarget.trim();
    if (pathStr.isEmpty) return null;
    if (pathStr.startsWith('file://')) {
      pathStr = Uri.parse(pathStr).toFilePath();
    } else if (!p.isAbsolute(pathStr)) {
      pathStr = p.normalize(p.join(baseDir, pathStr));
    }
    final file = File(pathStr);
    if (!file.existsSync()) return null;
    return file.readAsStringSync();
  } catch (_) {
    return null;
  }
}

Future<String?> _runPortalQuery(String key) async {
  const timeout = Duration(milliseconds: 1200);
  // Try gdbus first (widely available on GNOME/GTK/Wayland desktops).
  try {
    final res = await Process.run('gdbus', [
      'call',
      '--session',
      '--dest',
      'org.freedesktop.portal.Desktop',
      '--object-path',
      '/org/freedesktop/portal/desktop',
      '--method',
      'org.freedesktop.portal.Settings.Read',
      'org.freedesktop.appearance',
      key,
    ]).timeout(timeout);
    if (res.exitCode == 0) {
      final out = res.stdout.toString().trim();
      if (out.isNotEmpty) return out;
    }
  } catch (_) {
    // Fall through to dbus-send.
  }

  try {
    final res = await Process.run('dbus-send', [
      '--session',
      '--print-reply=literal',
      '--dest=org.freedesktop.portal.Desktop',
      '/org/freedesktop/portal/desktop',
      'org.freedesktop.portal.Settings.Read',
      'string:org.freedesktop.appearance',
      'string:$key',
    ]).timeout(timeout);
    if (res.exitCode == 0) {
      final out = res.stdout.toString().trim();
      if (out.isNotEmpty) return out;
    }
  } catch (_) {
    // Portal unavailable.
  }
  return null;
}

Future<SystemMaterialPalette?> _tryLoadLinuxXdgPortal({
  required Brightness brightness,
  required Color fallbackSeed,
}) async {
  final results = await Future.wait([
    _runPortalQuery('accent-color'),
    _runPortalQuery('color-scheme'),
  ]);
  final accentOut = results[0];
  final schemeOut = results[1];

  final accent = accentOut == null ? null : parseXdgPortalAccentColor(accentOut);
  final portalBrightness =
      schemeOut == null ? null : parseXdgPortalColorScheme(schemeOut);

  if (accent == null && portalBrightness == null) return null;

  return paletteFromSeedColor(
    accent ?? fallbackSeed,
    brightness: portalBrightness ?? brightness,
    source: SystemThemeSource.xdgPortal,
    sourceLabel: 'XDG Desktop Portal',
  );
}

Future<SystemMaterialPalette> _loadLinuxPalette({
  required Brightness brightness,
  required Color fallbackSeed,
  String? linuxConfigRootOverride,
}) async {
  final configRoot = _resolveLinuxConfigRoot(linuxConfigRootOverride);
  if (configRoot != null) {
    // Priority 1: ~/.config/kikite/colors.json
    final fromJson = await _tryLoadLinuxKikiteJson(
      configRoot,
      brightness: brightness,
      fallbackSeed: fallbackSeed,
    );
    if (fromJson != null) return fromJson;

    // Priority 2: GTK4 / GTK3 @define-color CSS
    final fromGtk = await _tryLoadLinuxGtkCss(
      configRoot,
      brightness: brightness,
      fallbackSeed: fallbackSeed,
    );
    if (fromGtk != null) return fromGtk;
  }

  // Priority 3: XDG Desktop Portal (skip external host D-Bus when a test
  // explicitly injected an isolated config root).
  if (linuxConfigRootOverride == null) {
    final fromPortal = await _tryLoadLinuxXdgPortal(
      brightness: brightness,
      fallbackSeed: fallbackSeed,
    );
    if (fromPortal != null) return fromPortal;

    // Priority 4: dynamic_color plugin accent on GTK desktops.
    try {
      final pluginAccent = await DynamicColorPlugin.getAccentColor();
      if (pluginAccent != null) {
        return paletteFromSeedColor(
          pluginAccent,
          brightness: brightness,
          source: SystemThemeSource.platformAccent,
          sourceLabel: 'GTK System Accent',
        );
      }
    } catch (_) {
      // Plugin unavailable (e.g. headless/test environment).
    }
  }

  return paletteFromSeedColor(
    fallbackSeed,
    brightness: brightness,
    source: SystemThemeSource.platformFallback,
    sourceLabel: 'System Brightness',
  );
}

/// Native cross-platform loader for Material You / system dynamic themes.
Future<SystemMaterialPalette> loadSystemMaterialPalette({
  required Brightness brightness,
  required Color fallbackSeed,
  String? linuxConfigRootOverride,
}) async {
  if (Platform.isLinux) {
    return _loadLinuxPalette(
      brightness: brightness,
      fallbackSeed: fallbackSeed,
      linuxConfigRootOverride: linuxConfigRootOverride,
    );
  }

  if (Platform.isAndroid) {
    try {
      final corePalette = await DynamicColorPlugin.getCorePalette();
      if (corePalette != null) {
        final scheme = corePalette.toColorScheme(brightness: brightness);
        return paletteFromColorScheme(
          scheme,
          source: SystemThemeSource.androidDynamic,
          sourceLabel: 'Android Material You',
        );
      }
    } catch (_) {
      // Pre-Android 12 or plugin unavailable.
    }
  }

  if (Platform.isWindows || Platform.isMacOS) {
    try {
      final accent = await DynamicColorPlugin.getAccentColor();
      if (accent != null) {
        return paletteFromSeedColor(
          accent,
          brightness: brightness,
          source: SystemThemeSource.platformAccent,
          sourceLabel: Platform.isWindows ? 'Windows Accent' : 'macOS Accent',
        );
      }
    } catch (_) {
      // Plugin unavailable.
    }
  }

  return paletteFromSeedColor(
    fallbackSeed,
    brightness: brightness,
    source: SystemThemeSource.platformFallback,
    sourceLabel: 'System Brightness',
  );
}

/// Watches Linux theme config directories (`~/.config/kikite`,
/// `~/.config/gtk-4.0`, `~/.config/gtk-3.0`) with [debounce] and emits a new
/// [SystemMaterialPalette] whenever the resolved palette changes.
Stream<SystemMaterialPalette> watchSystemMaterialPalette({
  required Brightness Function() brightnessProvider,
  required Color Function() fallbackSeedProvider,
  String? linuxConfigRootOverride,
  Duration debounce = const Duration(milliseconds: 150),
}) {
  if (!Platform.isLinux) {
    return const Stream<SystemMaterialPalette>.empty();
  }

  final configRoot = _resolveLinuxConfigRoot(linuxConfigRootOverride);
  if (configRoot == null) {
    return const Stream<SystemMaterialPalette>.empty();
  }

  late StreamController<SystemMaterialPalette> controller;
  final subs = <String, StreamSubscription<FileSystemEvent>>{};
  Timer? debounceTimer;
  SystemMaterialPalette? lastEmitted;
  var closed = false;

  Future<void> reload() async {
    if (closed || controller.isClosed) return;
    final palette = await _loadLinuxPalette(
      brightness: brightnessProvider(),
      fallbackSeed: fallbackSeedProvider(),
      linuxConfigRootOverride: linuxConfigRootOverride,
    );
    if (closed || controller.isClosed) return;
    if (palette != lastEmitted) {
      lastEmitted = palette;
      controller.add(palette);
    }
  }

  void attachWatchers() {
    if (closed) return;
    final targetDirs = [
      p.join(configRoot, 'kikite'),
      p.join(configRoot, 'gtk-4.0'),
      p.join(configRoot, 'gtk-3.0'),
    ];
    var missingAny = false;
    for (final dirPath in targetDirs) {
      if (subs.containsKey(dirPath)) continue;
      final dir = Directory(dirPath);
      if (!dir.existsSync()) {
        missingAny = true;
        continue;
      }
      try {
        subs[dirPath] = dir.watch(recursive: false).listen(
          (event) {
            final name = p.basename(event.path).toLowerCase();
            if (name != 'colors.json' &&
                name != 'colors.css' &&
                name != 'gtk.css' &&
                !name.endsWith('.json') &&
                !name.endsWith('.css')) {
              return;
            }
            debounceTimer?.cancel();
            debounceTimer = Timer(debounce, () => unawaited(reload()));
          },
          onError: (_) {},
        );
      } catch (_) {
        // Ignore unwatcheable directories (permissions / inotify limits).
      }
    }

    // Also watch configRoot non-recursively if a target subdir didn't exist yet
    // so creating ~/.config/kikite/ later starts watching it automatically.
    if (missingAny && !subs.containsKey(configRoot)) {
      final rootDir = Directory(configRoot);
      if (rootDir.existsSync()) {
        try {
          subs[configRoot] = rootDir.watch(recursive: false).listen(
            (event) {
              final name = p.basename(event.path);
              if (name == 'kikite' || name == 'gtk-4.0' || name == 'gtk-3.0') {
                attachWatchers();
                debounceTimer?.cancel();
                debounceTimer = Timer(debounce, () => unawaited(reload()));
              }
            },
            onError: (_) {},
          );
        } catch (_) {}
      }
    }
  }

  controller = StreamController<SystemMaterialPalette>.broadcast(
    onListen: () {
      attachWatchers();
    },
    onCancel: () {
      closed = true;
      debounceTimer?.cancel();
      debounceTimer = null;
      for (final sub in subs.values) {
        unawaited(sub.cancel());
      }
      subs.clear();
      unawaited(controller.close());
    },
  );

  return controller.stream;
}
