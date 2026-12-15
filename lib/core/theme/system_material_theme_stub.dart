import 'package:material_ui/material_ui.dart';

import 'system_material_theme.dart';

/// Web / non-IO fallback: derives a Material 3 palette from the platform
/// brightness and Kikite's active accent seed.
Future<SystemMaterialPalette> loadSystemMaterialPalette({
  required Brightness brightness,
  required Color fallbackSeed,
  String? linuxConfigRootOverride,
}) async {
  return paletteFromSeedColor(
    fallbackSeed,
    brightness: brightness,
    source: SystemThemeSource.platformFallback,
    sourceLabel: 'System Brightness',
  );
}

/// Web / non-IO platforms do not have filesystem watchers.
Stream<SystemMaterialPalette> watchSystemMaterialPalette({
  required Brightness Function() brightnessProvider,
  required Color Function() fallbackSeedProvider,
  String? linuxConfigRootOverride,
  Duration debounce = const Duration(milliseconds: 150),
}) => const Stream<SystemMaterialPalette>.empty();
