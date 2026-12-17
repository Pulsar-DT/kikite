import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/system_material_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  group('AppThemeMode.materialYou serialization & tokens', () {
    test('serializes and deserializes material_you with safe fallback', () {
      expect(AppThemeMode.values.length, 10);
      expect(AppThemeMode.materialYou.id, 'material_you');
      expect(AppThemeMode.materialYou.label, 'Material You');
      expect(AppThemeMode.materialYou.subtitle, isNotNull);
      expect(AppThemeMode.fromId('material_you'), AppThemeMode.materialYou);
      expect(AppThemeMode.fromId('unknown_future_theme'), AppThemeMode.dark);
      expect(AppThemeMode.fromId(null), AppThemeMode.dark);
    });

    test('AppColors.fromColorScheme enforces WCAG contrast for dark & light', () {
      for (final brightness in Brightness.values) {
        final scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C4DFF),
          brightness: brightness,
        );
        final colors = AppColors.fromColorScheme(scheme);
        expect(colors.isLight, brightness == Brightness.light);
        expect(
          AppColors.contrastRatio(colors.text, colors.bg),
          greaterThanOrEqualTo(7.0),
        );
        expect(
          AppColors.contrastRatio(colors.text, colors.card),
          greaterThanOrEqualTo(7.0),
        );
        expect(
          AppColors.contrastRatio(colors.dim, colors.bg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppColors.contrastRatio(colors.dim, colors.card),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppColors.contrastRatio(colors.onAccent, colors.accent),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    test('AppColors.fromMatugenTokens corrects poor contrast pairs', () {
      final colors = AppColors.fromMatugenTokens(const {
        'background': Color(0xFF141418),
        'surface_container_high': Color(0xFF22222A),
        'on_surface': Color(0xFF25252B), // intentionally unreadable
        'on_surface_variant': Color(0xFF282830), // intentionally unreadable
        'primary': Color(0xFF90CAF9),
        'on_primary': Color(0xFF88C0F0), // intentionally unreadable
      });

      expect(colors.isLight, isFalse);
      expect(
        AppColors.contrastRatio(colors.text, colors.bg),
        greaterThanOrEqualTo(7.0),
      );
      expect(
        AppColors.contrastRatio(colors.dim, colors.card),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppColors.contrastRatio(colors.onAccent, colors.accent),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('buildAppTheme works for AppThemeMode.materialYou with & without overrides', () {
      final fallbackTheme = buildAppTheme(
        AppThemeMode.materialYou,
        AppAccent.teal,
      );
      expect(fallbackTheme.extension<AppColors>(), isNotNull);

      final customScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFE06C75),
        brightness: Brightness.dark,
      );
      final customColors = AppColors.fromColorScheme(customScheme);
      final liveTheme = buildAppTheme(
        AppThemeMode.materialYou,
        AppAccent.teal,
        overrideColors: customColors,
        overrideColorScheme: customScheme,
      );
      final ext = liveTheme.extension<AppColors>()!;
      expect(ext.accent, customColors.accent);
      expect(ext.bg, customColors.bg);
      expect(liveTheme.brightness, Brightness.dark);
    });

    test('AppThemeMode.materialYouAmoled preserves dynamic accent on true-black AMOLED surfaces', () {
      expect(AppThemeMode.materialYouAmoled.id, 'material_you_amoled');
      expect(AppThemeMode.materialYouAmoled.label, 'Material You AMOLED');
      expect(AppThemeMode.materialYouAmoled.isMaterialYou, isTrue);
      expect(
        AppThemeMode.fromId('material_you_amoled'),
        AppThemeMode.materialYouAmoled,
      );

      final customScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFE06C75),
        brightness: Brightness.dark,
      );
      final customColors = AppColors.fromColorScheme(customScheme);
      final liveAmoledTheme = buildAppTheme(
        AppThemeMode.materialYouAmoled,
        AppAccent.teal,
        overrideColors: customColors,
        overrideColorScheme: customScheme,
      );
      final ext = liveAmoledTheme.extension<AppColors>()!;
      expect(ext.bg, const Color(0xFF000000));
      expect(ext.shellSurface, const Color(0xFF000000));
      expect(ext.accent, customColors.accent);
      expect(ext.isLight, isFalse);
      expect(liveAmoledTheme.brightness, Brightness.dark);
      expect(liveAmoledTheme.scaffoldBackgroundColor, const Color(0xFF000000));
    });
  });

  group('parseHexOrCssColor', () {
    test('parses hex with/without #, short hex, rgb, and rgba', () {
      expect(parseHexOrCssColor('#121318'), const Color(0xFF121318));
      expect(parseHexOrCssColor('a8c7fa'), const Color(0xFFA8C7FA));
      expect(parseHexOrCssColor('#abc'), const Color(0xFFAABBCC));
      expect(parseHexOrCssColor('#11223380'), const Color(0x80112233));
      expect(parseHexOrCssColor('rgb(18, 19, 24)'), const Color(0xFF121318));
      expect(
        parseHexOrCssColor('rgba(255, 128, 0, 0.5)'),
        const Color.fromARGB(128, 255, 128, 0),
      );
      expect(
        parseHexOrCssColor('rgb(18 19 24 / 0.5)'),
        const Color.fromARGB(128, 18, 19, 24),
      );
      expect(parseHexOrCssColor('not-a-color'), isNull);
      expect(parseHexOrCssColor(''), isNull);
    });
  });

  group('parseMatugenColorsJson', () {
    test('parses flat matugen JSON with and without # prefix', () {
      const jsonStr = '''
      {
        "background": "#111318",
        "surface": "111318",
        "surface_container_low": "#191b22",
        "surface_container": "#1d2027",
        "surface_container_high": "#282a33",
        "primary": "#a8c7fa",
        "on_primary": "#062e6f",
        "secondary": "#bdc7dc",
        "tertiary": "#dcbee2",
        "on_surface": "#e2e2e9",
        "on_surface_variant": "#c4c6d0",
        "outline": "#8e9099",
        "outline_variant": "#44474e",
        "error": "#ffb4ab"
      }
      ''';

      final palette = parseMatugenColorsJson(jsonStr);
      expect(palette, isNotNull);
      expect(palette!.source, SystemThemeSource.kikiteJson);
      expect(palette.brightness, Brightness.dark);
      expect(palette.colors.bg, const Color(0xFF111318));
      expect(palette.colors.shellSurface, const Color(0xFF191B22));
      expect(palette.colors.elevated, const Color(0xFF1D2027));
      expect(palette.colors.card, const Color(0xFF282A33));
      expect(palette.colors.accent, const Color(0xFFA8C7FA));
      expect(palette.colors.secondary, const Color(0xFFBDC7DC));
      expect(palette.colors.tertiary, const Color(0xFFDCBEE2));
      expect(palette.colors.err, const Color(0xFFFFB4AB));
    });

    test('parses nested colors.dark / colors.light respecting brightness', () {
      const jsonStr = '''
      {
        "colors": {
          "dark": {
            "background": "#101418",
            "primary": "#80d4ff",
            "on_surface": "#e0e3e8"
          },
          "light": {
            "background": "#f8f9ff",
            "primary": "#006494",
            "on_surface": "#181c20"
          }
        }
      }
      ''';

      final dark = parseMatugenColorsJson(
        jsonStr,
        preferredBrightness: Brightness.dark,
      );
      expect(dark, isNotNull);
      expect(dark!.brightness, Brightness.dark);
      expect(dark.colors.bg, const Color(0xFF101418));
      expect(dark.colors.accent, const Color(0xFF80D4FF));

      final light = parseMatugenColorsJson(
        jsonStr,
        preferredBrightness: Brightness.light,
      );
      expect(light, isNotNull);
      expect(light!.brightness, Brightness.light);
      expect(light.colors.isLight, isTrue);
      expect(light.colors.bg, const Color(0xFFF8F9FF));
      expect(light.colors.accent, const Color(0xFF006494));
    });

    test('parses matugen --json hex per-token dark/light structure', () {
      const jsonStr = '''
      {
        "colors": {
          "background": {"dark": "#141218", "light": "#fef7ff"},
          "primary": {"dark": "#d0bcff", "light": "#6750a4"},
          "on_surface": {"dark": "#e6e0e9", "light": "#1d1b20"}
        }
      }
      ''';

      final dark = parseMatugenColorsJson(
        jsonStr,
        preferredBrightness: Brightness.dark,
      );
      expect(dark, isNotNull);
      expect(dark!.colors.accent, const Color(0xFFD0BCFF));
      expect(dark.colors.bg, const Color(0xFF141218));

      final light = parseMatugenColorsJson(
        jsonStr,
        preferredBrightness: Brightness.light,
      );
      expect(light, isNotNull);
      expect(light!.colors.accent, const Color(0xFF6750A4));
      expect(light.colors.bg, const Color(0xFFFEF7FF));
    });

    test('returns null cleanly on invalid or empty JSON', () {
      expect(parseMatugenColorsJson('{not valid json'), isNull);
      expect(parseMatugenColorsJson('[]'), isNull);
      expect(parseMatugenColorsJson('{}'), isNull);
      expect(parseMatugenColorsJson('{"primary": "not_a_color"}'), isNull);
    });
  });

  group('GTK4/GTK3 @define-color CSS parsing', () {
    test('parses @define-color with @import, rgba, comments, and dark detection', () {
      const colorsCss = '''
      /* Generated by matugen */
      @define-color window_bg_color #131318;
      @define-color view_bg_color #1b1b22;
      @define-color card_bg_color #24242e;
      @define-color headerbar_bg_color #17171d;
      @define-color accent_bg_color #c0c1ff;
      @define-color accent_color @accent_bg_color;
      @define-color window_fg_color #e4e1e9;
      @define-color borders rgba(228, 225, 233, 0.16);
      ''';
      const gtkCss = '''
      @import url("colors.css");
      /* Override card_bg_color slightly */
      @define-color card_bg_color #262632;
      ''';

      final map = parseGtkDefineColors(
        gtkCss,
        resolveImport: (path) => path == 'colors.css' ? colorsCss : null,
      );
      expect(map['window_bg_color'], const Color(0xFF131318));
      expect(map['card_bg_color'], const Color(0xFF262632));
      expect(map['accent_color'], const Color(0xFFC0C1FF));

      final palette = paletteFromGtkColors(map);
      expect(palette, isNotNull);
      expect(palette!.source, SystemThemeSource.gtkCss);
      expect(palette.brightness, Brightness.dark);
      expect(palette.colors.isLight, isFalse);
      expect(palette.colors.bg, const Color(0xFF131318));
      expect(palette.colors.card, const Color(0xFF262632));
      expect(palette.colors.accent, const Color(0xFFC0C1FF));
      expect(
        AppColors.contrastRatio(palette.colors.text, palette.colors.bg),
        greaterThanOrEqualTo(7.0),
      );
    });

    test('detects light theme from high-luminance window_bg_color', () {
      const lightCss = '''
      @define-color window_bg_color #f5f5fa;
      @define-color card_bg_color #ffffff;
      @define-color accent_bg_color #3b5bdb;
      @define-color window_fg_color #1a1b26;
      @define-color borders alpha(@window_fg_color, 0.14);
      ''';

      final map = parseGtkDefineColors(lightCss);
      final palette = paletteFromGtkColors(map);
      expect(palette, isNotNull);
      expect(palette!.brightness, Brightness.light);
      expect(palette.colors.isLight, isTrue);
      expect(palette.colors.bg, const Color(0xFFF5F5FA));
      expect(palette.colors.accent, const Color(0xFF3B5BDB));
    });

    test('handles circular @import safely without infinite loop', () {
      final map = parseGtkDefineColors(
        '@import url("b.css");\n@define-color accent_bg_color #ff5500;',
        resolveImport: (path) => path == 'b.css'
            ? '@import url("a.css");\n@define-color window_bg_color #111111;'
            : '@import url("b.css");',
      );
      expect(map['window_bg_color'], const Color(0xFF111111));
      expect(map['accent_bg_color'], const Color(0xFFFF5500));
    });
  });

  group('XDG Desktop Portal parsers', () {
    test('parses gdbus and dbus-send accent-color & color-scheme', () {
      expect(
        parseXdgPortalAccentColor('(<(0.2, 0.4, 0.8)>,)'),
        const Color.fromARGB(255, 51, 102, 204),
      );
      expect(
        parseXdgPortalAccentColor('''
          variant       struct {
            double 1.0
            double 0.5
            double 0.0
          }
        '''),
        const Color.fromARGB(255, 255, 128, 0),
      );
      expect(parseXdgPortalColorScheme('(<uint32 1>,)'), Brightness.dark);
      expect(parseXdgPortalColorScheme('(<uint32 2>,)'), Brightness.light);
      expect(parseXdgPortalColorScheme('(<uint32 0>,)'), isNull);
    });
  });

  group('Linux live file watcher hot-reload', () {
    test(
      'reloads live when colors.json is updated in watched config dir',
      () async {
        final tmpDir = await Directory.systemTemp.createTemp(
          'kikite_material_you_test_',
        );
        addTearDown(() async {
          if (await tmpDir.exists()) {
            await tmpDir.delete(recursive: true);
          }
        });

        final kikiteDir = Directory(p.join(tmpDir.path, 'kikite'));
        await kikiteDir.create(recursive: true);
        final colorsFile = File(p.join(kikiteDir.path, 'colors.json'));
        await colorsFile.writeAsString(
          '{"background": "#121318", "primary": "#44aaee"}',
        );

        final service = SystemMaterialThemeService(
          linuxConfigRootOverride: tmpDir.path,
          watchDebounce: const Duration(milliseconds: 50),
        );

        final initial = await service.loadCurrent(brightness: Brightness.dark);
        expect(initial.source, SystemThemeSource.kikiteJson);
        expect(initial.colors.accent, const Color(0xFF44AAEE));

        final updatedCompleter = Completer<SystemMaterialPalette>();
        final sub = service
            .watch(brightnessProvider: () => Brightness.dark)
            .listen((palette) {
              if (!updatedCompleter.isCompleted &&
                  palette.colors.accent == const Color(0xFFFF77AA)) {
                updatedCompleter.complete(palette);
              }
            });
        addTearDown(sub.cancel);

        // Give inotify subscription a brief moment to attach.
        await Future<void>.delayed(const Duration(milliseconds: 60));

        await colorsFile.writeAsString(
          '{"background": "#151218", "primary": "#ff77aa"}',
        );

        final updated = await updatedCompleter.future.timeout(
          const Duration(seconds: 3),
        );
        expect(updated.source, SystemThemeSource.kikiteJson);
        expect(updated.colors.accent, const Color(0xFFFF77AA));
        expect(updated.colors.bg, const Color(0xFF151218));
      },
      skip: !Platform.isLinux,
    );

    test(
      'falls back to GTK4 gtk.css importing colors.css and hot-reloads on edit',
      () async {
        final tmpDir = await Directory.systemTemp.createTemp(
          'kikite_gtk_material_you_test_',
        );
        addTearDown(() async {
          if (await tmpDir.exists()) {
            await tmpDir.delete(recursive: true);
          }
        });

        final gtk4Dir = Directory(p.join(tmpDir.path, 'gtk-4.0'));
        await gtk4Dir.create(recursive: true);
        final gtkCss = File(p.join(gtk4Dir.path, 'gtk.css'));
        final colorsCss = File(p.join(gtk4Dir.path, 'colors.css'));

        await colorsCss.writeAsString('''
          @define-color window_bg_color #14161b;
          @define-color accent_bg_color #55cc99;
          @define-color window_fg_color #eceff4;
        ''');
        await gtkCss.writeAsString('@import url("colors.css");\n');

        final service = SystemMaterialThemeService(
          linuxConfigRootOverride: tmpDir.path,
          watchDebounce: const Duration(milliseconds: 50),
        );

        final initial = await service.loadCurrent(brightness: Brightness.dark);
        expect(initial.source, SystemThemeSource.gtkCss);
        expect(initial.colors.accent, const Color(0xFF55CC99));

        final updatedCompleter = Completer<SystemMaterialPalette>();
        final sub = service
            .watch(brightnessProvider: () => Brightness.dark)
            .listen((palette) {
              if (!updatedCompleter.isCompleted &&
                  palette.colors.accent == const Color(0xFFAA88FF)) {
                updatedCompleter.complete(palette);
              }
            });
        addTearDown(sub.cancel);

        await Future<void>.delayed(const Duration(milliseconds: 60));

        await colorsCss.writeAsString('''
          @define-color window_bg_color #16141e;
          @define-color accent_bg_color #aa88ff;
          @define-color window_fg_color #f2effa;
        ''');

        final updated = await updatedCompleter.future.timeout(
          const Duration(seconds: 3),
        );
        expect(updated.source, SystemThemeSource.gtkCss);
        expect(updated.colors.accent, const Color(0xFFAA88FF));
      },
      skip: !Platform.isLinux,
    );
  });
}
