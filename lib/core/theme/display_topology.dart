import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

/// Describes the physical display topology of the current viewport, including
/// foldable hinge/fold regions (Book mode & Tabletop/Flex mode) as well as
/// ultra-narrow cover screens and ultra-wide desktop monitors.
@immutable
class DisplayTopology {
  const DisplayTopology({
    required this.screenSize,
    this.verticalHinge,
    this.horizontalHinge,
  });

  factory DisplayTopology.of(BuildContext context) {
    return DisplayTopology.from(
      screenSize: MediaQuery.sizeOf(context),
      displayFeatures: MediaQuery.displayFeaturesOf(context),
    );
  }

  factory DisplayTopology.from({
    required Size screenSize,
    required List<DisplayFeature> displayFeatures,
  }) {
    Rect? verticalHinge;
    Rect? horizontalHinge;

    for (final feature in displayFeatures) {
      final isHinge = feature.type == DisplayFeatureType.hinge;
      final isFold = feature.type == DisplayFeatureType.fold;
      if (!isHinge && !isFold) continue;

      final bounds = feature.bounds;
      final isHalfOpened =
          feature.state == DisplayFeatureState.postureHalfOpened;

      if (verticalHinge == null &&
          bounds.height >= bounds.width &&
          bounds.left > 0 &&
          bounds.right < screenSize.width &&
          (isHinge || isHalfOpened)) {
        verticalHinge = bounds;
      } else if (horizontalHinge == null &&
          bounds.width > bounds.height &&
          bounds.top > 0 &&
          bounds.bottom < screenSize.height &&
          isHalfOpened) {
        horizontalHinge = bounds;
      }
    }

    return DisplayTopology(
      screenSize: screenSize,
      verticalHinge: verticalHinge,
      horizontalHinge: horizontalHinge,
    );
  }

  final Size screenSize;
  final Rect? verticalHinge;
  final Rect? horizontalHinge;

  bool get isBookMode => verticalHinge != null;

  bool get isTabletopMode => horizontalHinge != null && verticalHinge == null;

  bool get isUltraNarrow => screenSize.width < 340;

  bool get isUltraWide => screenSize.width >= 1920;

  double get leftPaneWidth => verticalHinge?.left ?? 0;

  double get verticalHingeWidth => verticalHinge?.width ?? 0;

  double get rightPaneWidth => verticalHinge != null
      ? (screenSize.width - verticalHinge!.right).clamp(0.0, screenSize.width)
      : 0;

  double get topPaneHeight => horizontalHinge?.top ?? 0;

  double get horizontalHingeHeight => horizontalHinge?.height ?? 0;

  double get bottomPaneHeight => horizontalHinge != null
      ? (screenSize.height - horizontalHinge!.bottom).clamp(
          0.0,
          screenSize.height,
        )
      : 0;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DisplayTopology &&
        other.screenSize == screenSize &&
        other.verticalHinge == verticalHinge &&
        other.horizontalHinge == horizontalHinge;
  }

  @override
  int get hashCode => Object.hash(screenSize, verticalHinge, horizontalHinge);

  @override
  String toString() =>
      'DisplayTopology(screenSize: $screenSize, verticalHinge: $verticalHinge, horizontalHinge: $horizontalHinge)';
}
