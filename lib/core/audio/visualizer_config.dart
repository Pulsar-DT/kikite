import 'dart:math' as math;

/// Log-spaced bar count presets for the audio visualizer slider (12..1024).
const List<int> kVisualizerBarCountStops = <int>[
  12,
  16,
  24,
  32,
  48,
  64,
  96,
  128,
  192,
  256,
  384,
  512,
  768,
  1024,
];

const int kMinVisualizerBarCount = 12;
const int kMaxVisualizerBarCount = 1024;
const int kDefaultVisualizerBarCount = 24;

const double kMinVisualizerSensitivity = 0.5;
const double kMaxVisualizerSensitivity = 2.0;
const double kDefaultVisualizerSensitivity = 1.0;

const double kMinVisualizerSmoothing = 0.0;
const double kMaxVisualizerSmoothing = 1.0;
const double kDefaultVisualizerSmoothing = 0.5;

const double kMinVisualizerBarGap = 0.0;
const double kMaxVisualizerBarGap = 6.0;
const double kDefaultVisualizerBarGap = 3.0;

const String kVisualizerStyleBars = 'bars';
const String kVisualizerStyleMirrored = 'mirrored';
const String kDefaultVisualizerStyle = kVisualizerStyleBars;

const bool kDefaultVisualizerPeakHold = false;

int clampVisualizerBarCount(int value) =>
    value.clamp(kMinVisualizerBarCount, kMaxVisualizerBarCount);

double clampVisualizerSensitivity(double value) => value.isFinite
    ? value
          .clamp(kMinVisualizerSensitivity, kMaxVisualizerSensitivity)
          .toDouble()
    : kDefaultVisualizerSensitivity;

double clampVisualizerSmoothing(double value) => value.isFinite
    ? value.clamp(kMinVisualizerSmoothing, kMaxVisualizerSmoothing).toDouble()
    : kDefaultVisualizerSmoothing;

double clampVisualizerBarGap(double value) => value.isFinite
    ? value.clamp(kMinVisualizerBarGap, kMaxVisualizerBarGap).toDouble()
    : kDefaultVisualizerBarGap;

String normalizeVisualizerStyle(String? value) =>
    value?.trim() == kVisualizerStyleMirrored
    ? kVisualizerStyleMirrored
    : kVisualizerStyleBars;

/// Returns the index in [kVisualizerBarCountStops] closest (in log space) to
/// [barCount].
int nearestVisualizerBarCountStopIndex(int barCount) {
  final clamped = clampVisualizerBarCount(barCount);
  final targetLog = math.log(clamped);
  var bestIndex = 0;
  var bestDist = double.infinity;
  for (var i = 0; i < kVisualizerBarCountStops.length; i++) {
    final dist = (math.log(kVisualizerBarCountStops[i]) - targetLog).abs();
    if (dist < bestDist) {
      bestDist = dist;
      bestIndex = i;
    }
  }
  return bestIndex;
}

/// Maps [smoothing] (`0.0` = snappy .. `1.0` = silky smooth) to frame-rate-
/// independent exponential attack/decay rates (1/s) and peak-hold gravity (1/s).
({double attackRate, double decayRate, double peakFallRate})
visualizerRatesForSmoothing(double smoothing) {
  final s = clampVisualizerSmoothing(smoothing);
  return (
    attackRate: 38.0 - 30.0 * s, // 38/s (snappy) .. 8/s (smooth)
    decayRate: 14.0 - 11.5 * s, // 14/s (snappy) .. 2.5/s (smooth)
    peakFallRate: 0.65 - 0.35 * s, // 0.65/s .. 0.30/s linear gravity
  );
}

/// Resamples [incoming] spectrum bands into [target] using smooth cosine
/// interpolation and applies [sensitivity], clamping all values to `0.0..1.0`.
void resampleVisualizerBandsCosine(
  List<double> incoming,
  List<double> target, {
  double sensitivity = 1.0,
}) {
  final count = target.length;
  if (count == 0) return;
  final gain = clampVisualizerSensitivity(sensitivity);

  if (incoming.isEmpty) {
    for (var i = 0; i < count; i++) {
      target[i] = 0.0;
    }
    return;
  }

  if (incoming.length == 1) {
    final v = (incoming[0] * gain).clamp(0.0, 1.0);
    for (var i = 0; i < count; i++) {
      target[i] = v;
    }
    return;
  }

  if (incoming.length == count) {
    for (var i = 0; i < count; i++) {
      target[i] = (incoming[i] * gain).clamp(0.0, 1.0);
    }
    return;
  }

  final srcMax = incoming.length - 1;
  final dstDenom = math.max(1, count - 1);
  for (var i = 0; i < count; i++) {
    final pos = (i * srcMax) / dstDenom;
    final lo = pos.floor().clamp(0, srcMax);
    final hi = pos.ceil().clamp(0, srcMax);
    final frac = pos - lo;
    final mu = (1.0 - math.cos(frac * math.pi)) * 0.5;
    final v = incoming[lo] * (1.0 - mu) + incoming[hi] * mu;
    target[i] = (v * gain).clamp(0.0, 1.0);
  }
}
