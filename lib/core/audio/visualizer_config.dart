import 'dart:collection';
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
const String kVisualizerStyleArea = 'area';
const String kVisualizerStyleLed = 'led';
const String kVisualizerStyleMirrored = 'mirrored';
const String kVisualizerStyleLine = 'line';
const String kVisualizerStyleRadial = 'radial';
const String kVisualizerStyleWaveform = 'waveform';
const String kDefaultVisualizerStyle = kVisualizerStyleBars;

const List<String> kVisualizerStyles = <String>[
  kVisualizerStyleBars,
  kVisualizerStyleArea,
  kVisualizerStyleLed,
  kVisualizerStyleMirrored,
  kVisualizerStyleLine,
  kVisualizerStyleRadial,
  kVisualizerStyleWaveform,
];

const String kVisualizerColorModeAccent = 'accent';
const String kVisualizerColorModeSpectrum = 'spectrum';
const String kVisualizerColorModeHeat = 'heat';
const String kDefaultVisualizerColorMode = kVisualizerColorModeAccent;

const List<String> kVisualizerColorModes = <String>[
  kVisualizerColorModeAccent,
  kVisualizerColorModeSpectrum,
  kVisualizerColorModeHeat,
];

const bool kDefaultVisualizerPeakHold = false;
const bool kDefaultVisualizerReflection = true;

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

String normalizeVisualizerStyle(String? value) {
  final trimmed = value?.trim().toLowerCase();
  if (trimmed != null && kVisualizerStyles.contains(trimmed)) {
    return trimmed;
  }
  return kDefaultVisualizerStyle;
}

String normalizeVisualizerColorMode(String? value) {
  final trimmed = value?.trim().toLowerCase();
  if (trimmed != null && kVisualizerColorModes.contains(trimmed)) {
    return trimmed;
  }
  return kDefaultVisualizerColorMode;
}

/// Complete, serializable configuration for an audio visualizer instance
/// (global settings or per-tile workspace override).
class VisualizerConfig {
  const VisualizerConfig({
    this.barCount = kDefaultVisualizerBarCount,
    this.sensitivity = kDefaultVisualizerSensitivity,
    this.smoothing = kDefaultVisualizerSmoothing,
    this.barGap = kDefaultVisualizerBarGap,
    this.style = kDefaultVisualizerStyle,
    this.peakHold = kDefaultVisualizerPeakHold,
    this.colorMode = kDefaultVisualizerColorMode,
    this.reflection = kDefaultVisualizerReflection,
  });

  final int barCount;
  final double sensitivity;
  final double smoothing;
  final double barGap;
  final String style;
  final bool peakHold;
  final String colorMode;
  final bool reflection;

  VisualizerConfig normalized() => VisualizerConfig(
    barCount: clampVisualizerBarCount(barCount),
    sensitivity: clampVisualizerSensitivity(sensitivity),
    smoothing: clampVisualizerSmoothing(smoothing),
    barGap: clampVisualizerBarGap(barGap),
    style: normalizeVisualizerStyle(style),
    peakHold: peakHold,
    colorMode: normalizeVisualizerColorMode(colorMode),
    reflection: reflection,
  );

  VisualizerConfig copyWith({
    int? barCount,
    double? sensitivity,
    double? smoothing,
    double? barGap,
    String? style,
    bool? peakHold,
    String? colorMode,
    bool? reflection,
  }) => VisualizerConfig(
    barCount: barCount != null
        ? clampVisualizerBarCount(barCount)
        : this.barCount,
    sensitivity: sensitivity != null
        ? clampVisualizerSensitivity(sensitivity)
        : this.sensitivity,
    smoothing: smoothing != null
        ? clampVisualizerSmoothing(smoothing)
        : this.smoothing,
    barGap: barGap != null ? clampVisualizerBarGap(barGap) : this.barGap,
    style: style != null ? normalizeVisualizerStyle(style) : this.style,
    peakHold: peakHold ?? this.peakHold,
    colorMode: colorMode != null
        ? normalizeVisualizerColorMode(colorMode)
        : this.colorMode,
    reflection: reflection ?? this.reflection,
  );

  Map<String, dynamic> toMap() => <String, dynamic>{
    'barCount': clampVisualizerBarCount(barCount),
    'sensitivity': clampVisualizerSensitivity(sensitivity),
    'smoothing': clampVisualizerSmoothing(smoothing),
    'barGap': clampVisualizerBarGap(barGap),
    'style': normalizeVisualizerStyle(style),
    'peakHold': peakHold,
    'colorMode': normalizeVisualizerColorMode(colorMode),
    'reflection': reflection,
  };

  factory VisualizerConfig.fromMap(
    Map<String, dynamic> map, {
    VisualizerConfig fallback = const VisualizerConfig(),
  }) {
    int parseInt(Object? raw, int fb) {
      if (raw is int) return raw;
      if (raw is num && raw.isFinite) return raw.round();
      if (raw is String) return int.tryParse(raw.trim()) ?? fb;
      return fb;
    }

    double parseDouble(Object? raw, double fb) {
      if (raw is double) return raw;
      if (raw is num) return raw.toDouble();
      if (raw is String) return double.tryParse(raw.trim()) ?? fb;
      return fb;
    }

    bool parseBool(Object? raw, bool fb) {
      if (raw is bool) return raw;
      if (raw is String) {
        final s = raw.trim().toLowerCase();
        if (s == 'true' || s == '1') return true;
        if (s == 'false' || s == '0') return false;
      }
      if (raw is num) return raw != 0;
      return fb;
    }

    String parseStyle(Object? raw, String fb) {
      if (raw is String) {
        final trimmed = raw.trim().toLowerCase();
        if (kVisualizerStyles.contains(trimmed)) return trimmed;
      }
      return normalizeVisualizerStyle(fb);
    }

    String parseColorMode(Object? raw, String fb) {
      if (raw is String) {
        final trimmed = raw.trim().toLowerCase();
        if (kVisualizerColorModes.contains(trimmed)) return trimmed;
      }
      return normalizeVisualizerColorMode(fb);
    }

    return VisualizerConfig(
      barCount: clampVisualizerBarCount(
        parseInt(map['barCount'], fallback.barCount),
      ),
      sensitivity: clampVisualizerSensitivity(
        parseDouble(map['sensitivity'], fallback.sensitivity),
      ),
      smoothing: clampVisualizerSmoothing(
        parseDouble(map['smoothing'], fallback.smoothing),
      ),
      barGap: clampVisualizerBarGap(
        parseDouble(map['barGap'], fallback.barGap),
      ),
      style: parseStyle(map['style'], fallback.style),
      peakHold: parseBool(map['peakHold'], fallback.peakHold),
      colorMode: parseColorMode(map['colorMode'], fallback.colorMode),
      reflection: parseBool(map['reflection'], fallback.reflection),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisualizerConfig &&
          runtimeType == other.runtimeType &&
          barCount == other.barCount &&
          sensitivity == other.sensitivity &&
          smoothing == other.smoothing &&
          barGap == other.barGap &&
          style == other.style &&
          peakHold == other.peakHold &&
          colorMode == other.colorMode &&
          reflection == other.reflection;

  @override
  int get hashCode => Object.hash(
    barCount,
    sensitivity,
    smoothing,
    barGap,
    style,
    peakHold,
    colorMode,
    reflection,
  );

  @override
  String toString() =>
      'VisualizerConfig(barCount: $barCount, sensitivity: $sensitivity, '
      'smoothing: $smoothing, barGap: $barGap, style: $style, '
      'peakHold: $peakHold, colorMode: $colorMode, reflection: $reflection)';
}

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

/// Converts Web Audio `AnalyserNode.getFloatFrequencyData` dBFS bins into
/// [bandCount] logarithmically spaced visualizer bands (`0.0..1.0`) while
/// compensating for `HTMLMediaElement.volume` attenuation.
///
/// In browsers, `AudioContext.createMediaElementSource(el)` outputs audio
/// already scaled by `el.volume`. Adding `-20 * log10(elementVolume)` in the
/// 32-bit float dB domain cancels out the in-app volume slider completely so
/// Web's visualizer stays volume-invariant down to very low volumes.
List<double> computeWebVisualizerBands(
  List<double> freqDb, {
  required double sampleRate,
  double elementVolume = 1.0,
  int bandCount = 64,
  double minDecibels = -68.0,
  double maxDecibels = -6.0,
}) {
  final bands = List<double>.filled(bandCount, 0.0);
  if (freqDb.isEmpty || bandCount <= 0) return bands;

  final clampedVol = elementVolume.isFinite
      ? elementVolume.clamp(0.0, 1.0).toDouble()
      : 1.0;
  if (clampedVol <= 1e-4) {
    return bands;
  }

  final dbSpan = maxDecibels - minDecibels;
  if (dbSpan <= 0.0) return bands;

  final volCompDb = -20.0 * math.log(clampedVol) / math.ln10;
  final effectiveRate = (sampleRate.isFinite && sampleRate > 0)
      ? sampleRate
      : 44100.0;
  final nyquist = effectiveRate * 0.5;
  final binCount = freqDb.length;
  const minHz = 40.0;
  final maxHz = math.min(16000.0, nyquist * 0.95);
  if (maxHz <= minHz) return bands;
  final logRatio = math.log(maxHz / minHz);

  for (var b = 0; b < bandCount; b++) {
    final f0 = minHz * math.exp(logRatio * (b / bandCount));
    final f1 = minHz * math.exp(logRatio * ((b + 1) / bandCount));
    final lo = ((f0 / nyquist) * binCount).floor().clamp(1, binCount - 1);
    final hi = math.max(
      lo,
      ((f1 / nyquist) * binCount).ceil().clamp(lo, binCount - 1),
    );
    var peak = 0.0;
    var sum = 0.0;
    var count = 0;
    for (var k = lo; k <= hi; k++) {
      final raw = freqDb[k];
      final level = raw.isFinite
          ? (((raw + volCompDb) - minDecibels) / dbSpan).clamp(0.0, 1.0)
          : 0.0;
      if (level > peak) peak = level;
      sum += level;
      count++;
    }
    final avg = count > 0 ? (sum / count) : 0.0;
    final blended = peak * 0.65 + avg * 0.35;
    if (blended <= 0.002) {
      bands[b] = 0.0;
    } else {
      final tiltDb = bandCount > 1 ? (b / (bandCount - 1)) * 6.5 : 0.0;
      final norm = (blended + (tiltDb / dbSpan)).clamp(0.0, 1.0);
      bands[b] = math.pow(norm, 1.25).toDouble();
    }
  }
  return bands;
}

/// Time-based delay queue used to align pre-output audio analysis frames (such
/// as Web Audio `AnalyserNode` readings captured at `AudioContext.currentTime`)
/// with actual audible speaker / Bluetooth output delayed by `outputLatency`.
class VisualizerLatencyDelayQueue {
  static const double _maxDelaySec = 0.6;
  static const double _displayLeadSec = 0.010;
  static const int _maxEntries = 120;

  final Queue<({double releaseAtSec, List<double> bands})> _entries =
      Queue<({double releaseAtSec, List<double> bands})>();

  int get length => _entries.length;

  void clear() => _entries.clear();

  /// Pushes [bands] captured at [nowSec] with hardware output latency
  /// [delaySec], returning the latest frame ready for display at [nowSec] (or
  /// `null` while initial delay buffer fills).
  List<double>? pushAndPop({
    required double nowSec,
    required double delaySec,
    required List<double> bands,
  }) {
    if (!nowSec.isFinite) return bands;
    final clampedDelay = delaySec.isFinite
        ? (delaySec - _displayLeadSec).clamp(0.0, _maxDelaySec).toDouble()
        : 0.0;
    if (clampedDelay <= 0.004) {
      _entries.clear();
      return bands;
    }
    if (_entries.isNotEmpty && nowSec + clampedDelay < _entries.last.releaseAtSec - 0.1) {
      // Clock reset or backward jump.
      _entries.clear();
    }
    _entries.addLast((releaseAtSec: nowSec + clampedDelay, bands: bands));
    while (_entries.length > _maxEntries) {
      _entries.removeFirst();
    }
    List<double>? ready;
    while (_entries.isNotEmpty && _entries.first.releaseAtSec <= nowSec) {
      ready = _entries.removeFirst().bands;
    }
    return ready;
  }
}
