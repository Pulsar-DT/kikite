import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Platform view type registered natively on iOS and macOS for `AVRoutePickerView`.
const String airPlayRoutePickerViewType = 'kikite/airplay_route_picker';

/// Returns true when the current (or overridden) platform supports native
/// AirPlay routing via `AVRoutePickerView` (iOS and macOS, non-web).
bool isAirPlaySupported({
  TargetPlatform? platformOverride,
  bool? isWebOverride,
}) {
  final isWeb = isWebOverride ?? kIsWeb;
  if (isWeb) return false;
  final platform = platformOverride ?? defaultTargetPlatform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
}

bool _isFlutterTestEnvironment() {
  if (kIsWeb) return false;
  return Platform.environment.containsKey('FLUTTER_TEST');
}

/// Native AirPlay route picker button backed by `AVRoutePickerView` on iOS
/// (`UiKitView`) and macOS (`AppKitView`).
///
/// Renders a lightweight icon fallback under `flutter test` (or when
/// [forceTestPlaceholder] is true) so widget tests never attempt to instantiate
/// a native platform view.
class AirPlayRoutePicker extends StatelessWidget {
  const AirPlayRoutePicker({
    super.key,
    this.size = 32,
    this.tintColor,
    this.activeTintColor,
    this.forceTestPlaceholder,
  });

  final double size;
  final Color? tintColor;
  final Color? activeTintColor;
  final bool? forceTestPlaceholder;

  @override
  Widget build(BuildContext context) {
    final platform = defaultTargetPlatform;
    if (!isAirPlaySupported(platformOverride: platform)) {
      return const SizedBox.shrink();
    }

    final resolvedTint = tintColor ?? Theme.of(context).colorScheme.onSurface;
    final resolvedActiveTint =
        activeTintColor ?? Theme.of(context).colorScheme.primary;
    final usePlaceholder = forceTestPlaceholder ?? _isFlutterTestEnvironment();

    if (usePlaceholder) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Icon(
            LucideIcons.airplay,
            size: size * 0.625,
            color: resolvedTint,
          ),
        ),
      );
    }

    final creationParams = <String, dynamic>{
      'tintColor': resolvedTint.toARGB32(),
      'activeTintColor': resolvedActiveTint.toARGB32(),
    };

    return SizedBox(
      width: size,
      height: size,
      child: platform == TargetPlatform.iOS
          ? UiKitView(
              viewType: airPlayRoutePickerViewType,
              creationParams: creationParams,
              creationParamsCodec: const StandardMessageCodec(),
            )
          : AppKitView(
              viewType: airPlayRoutePickerViewType,
              creationParams: creationParams,
              creationParamsCodec: const StandardMessageCodec(),
            ),
    );
  }
}
