import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/theme/linux_portal_brightness.dart';
import 'package:kikite/core/theme/linux_portal_brightness_io.dart';
import 'package:kikite/core/theme/linux_portal_brightness_provider.dart';
import 'package:material_ui/material_ui.dart';

class _FakeLinuxPortalBrightnessService extends LinuxPortalBrightnessService {
  _FakeLinuxPortalBrightnessService({
    required this.initial,
    required this.controller,
  });

  final Brightness? initial;
  final StreamController<Brightness?> controller;

  @override
  Future<Brightness?> readCurrent() async => initial;

  @override
  Stream<Brightness?> watch() => controller.stream;
}

void main() {
  group('Linux portal brightness parsers', () {
    test('parsePortalColorSchemeValue maps XDG portal spec uint32 codes', () {
      expect(parsePortalColorSchemeValue(1), Brightness.dark);
      expect(parsePortalColorSchemeValue(2), Brightness.light);
      expect(parsePortalColorSchemeValue(0), isNull);
      expect(parsePortalColorSchemeValue(99), isNull);
      expect(parsePortalColorSchemeValue(null), isNull);
    });

    test('parseGtkColorSchemeString maps GNOME/GTK strings', () {
      expect(parseGtkColorSchemeString("'prefer-dark'\n"), Brightness.dark);
      expect(parseGtkColorSchemeString('prefer-light'), Brightness.light);
      expect(parseGtkColorSchemeString("'default'"), isNull);
      expect(parseGtkColorSchemeString(null), isNull);
    });

    test('parseGtkThemeName detects dark/light theme suffixes', () {
      expect(parseGtkThemeName('Adwaita:dark'), Brightness.dark);
      expect(parseGtkThemeName('Breeze-Dark'), Brightness.dark);
      expect(parseGtkThemeName('Adwaita:light'), Brightness.light);
      expect(parseGtkThemeName('Adwaita'), isNull);
    });

    test('parseKdeGlobalsColorScheme reads [General] ColorScheme', () {
      expect(
        parseKdeGlobalsColorScheme('''
[ColorEffects:Disabled]
Color=56,56,56

[General]
ColorScheme=BreezeDark
Name=Breeze Dark
'''),
        Brightness.dark,
      );
      expect(
        parseKdeGlobalsColorScheme('''
[General]
ColorScheme=BreezeLight
'''),
        Brightness.light,
      );
      expect(
        parseKdeGlobalsColorScheme('''
[Other]
ColorScheme=BreezeDark
'''),
        isNull,
      );
    });

    test('parsePortalDBusBrightnessValue unwraps single and double variants', () {
      expect(
        parsePortalDBusBrightnessValue(
          const DBusVariant(DBusVariant(DBusUint32(1))),
        ),
        Brightness.dark,
      );
      expect(
        parsePortalDBusBrightnessValue(const DBusVariant(DBusUint32(2))),
        Brightness.light,
      );
      expect(
        parsePortalDBusBrightnessValue(const DBusVariant(DBusUint32(0))),
        isNull,
      );
      expect(
        parsePortalDBusBrightnessValue(
          const DBusVariant(DBusString('prefer-dark')),
        ),
        Brightness.dark,
      );
    });
  });

  group('resolveAppThemeMode & resolvePlatformBrightness', () {
    test('uses explicit ThemeMode when Linux portal reports brightness', () {
      expect(
        resolveAppThemeMode(
          followSystem: true,
          portalBrightness: Brightness.dark,
        ),
        ThemeMode.dark,
      );
      expect(
        resolveAppThemeMode(
          followSystem: true,
          portalBrightness: Brightness.light,
        ),
        ThemeMode.light,
      );
      expect(
        resolveAppThemeMode(followSystem: true, portalBrightness: null),
        ThemeMode.system,
      );
      expect(
        resolveAppThemeMode(
          followSystem: false,
          portalBrightness: Brightness.dark,
        ),
        ThemeMode.light,
      );
    });

    test('resolvePlatformBrightness prefers portal over dispatcher', () {
      expect(
        resolvePlatformBrightness(Brightness.dark, Brightness.light),
        Brightness.dark,
      );
      expect(
        resolvePlatformBrightness(null, Brightness.light),
        Brightness.light,
      );
    });
  });

  group('linuxPortalBrightnessProvider', () {
    test('loads initial brightness and updates live on stream events', () async {
      final controller = StreamController<Brightness?>.broadcast();
      addTearDown(controller.close);

      final container = ProviderContainer(
        overrides: [
          linuxPortalBrightnessServiceProvider.overrideWithValue(
            _FakeLinuxPortalBrightnessService(
              initial: Brightness.dark,
              controller: controller,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Initial build schedules async readCurrent().
      expect(container.read(linuxPortalBrightnessProvider), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(linuxPortalBrightnessProvider), Brightness.dark);

      controller.add(Brightness.light);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(linuxPortalBrightnessProvider), Brightness.light);

      controller.add(Brightness.dark);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(linuxPortalBrightnessProvider), Brightness.dark);
    });

    test('default service returns null under FLUTTER_TEST', () async {
      const service = LinuxPortalBrightnessService();
      expect(await service.readCurrent(), isNull);
    });
  });
}
