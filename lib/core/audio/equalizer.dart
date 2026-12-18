import 'package:flutter/foundation.dart';

/// Standard 10-band ISO center frequencies (in Hz).
const List<int> kEqualizerBandFrequenciesHz = <int>[
  32,
  64,
  125,
  250,
  500,
  1000,
  2000,
  4000,
  8000,
  16000,
];

/// Compact display labels for the 10 ISO equalizer bands.
const List<String> kEqualizerBandLabels = <String>[
  '32',
  '64',
  '125',
  '250',
  '500',
  '1k',
  '2k',
  '4k',
  '8k',
  '16k',
];

const int kEqualizerBandCount = 10;
const double kEqualizerMinGainDb = -12.0;
const double kEqualizerMaxGainDb = 12.0;

/// Built-in 10-band equalizer presets.
abstract final class EqualizerPresets {
  static const String flat = 'Flat';
  static const String bassBoost = 'Bass Boost';
  static const String vocal = 'Vocal';
  static const String electronic = 'Electronic';
  static const String rock = 'Rock';
  static const String acoustic = 'Acoustic';
  static const String lateNight = 'Late Night';
  static const String custom = 'Custom';

  static const Map<String, List<double>> presets = <String, List<double>>{
    flat: <double>[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    bassBoost: <double>[6.0, 5.0, 4.0, 2.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.5],
    vocal: <double>[-2.0, -1.5, -0.5, 1.5, 3.5, 4.0, 3.5, 2.0, 0.5, -1.0],
    electronic: <double>[5.0, 4.0, 2.0, 0.0, -1.5, 0.5, 2.0, 3.5, 4.5, 4.0],
    rock: <double>[4.0, 3.0, 1.5, 0.0, -1.5, -0.5, 1.5, 3.0, 3.5, 3.0],
    acoustic: <double>[2.5, 2.0, 1.0, 1.0, 2.0, 1.5, 2.0, 2.5, 2.0, 1.0],
    lateNight: <double>[-3.0, -2.0, 0.0, 1.5, 2.5, 2.5, 1.5, 0.0, -1.5, -2.5],
  };

  static List<String> get names => presets.keys.toList(growable: false);

  static List<double>? gainsFor(String name) => presets[name];
}

/// Immutable 10-band equalizer configuration.
@immutable
class EqualizerConfig {
  EqualizerConfig({
    this.enabled = false,
    this.presetName = EqualizerPresets.flat,
    List<double>? bandGainsDb,
  }) : bandGainsDb = _normalizeBands(bandGainsDb);

  const EqualizerConfig.flat({this.enabled = false})
    : presetName = EqualizerPresets.flat,
      bandGainsDb = const <double>[
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
      ];

  factory EqualizerConfig.fromPreset(
    String presetName, {
    bool enabled = true,
  }) {
    final gains = EqualizerPresets.gainsFor(presetName);
    if (gains == null) {
      return EqualizerConfig.flat(enabled: enabled);
    }
    return EqualizerConfig(
      enabled: enabled,
      presetName: presetName,
      bandGainsDb: gains,
    );
  }

  factory EqualizerConfig.fromJson(Map<String, dynamic> json) {
    final enabled = json['enabled'] == true;
    final rawPreset = json['presetName'];
    final presetName =
        rawPreset is String && rawPreset.trim().isNotEmpty
            ? rawPreset.trim()
            : EqualizerPresets.flat;
    final rawBands = json['bandGainsDb'];
    final parsed = <double>[];
    if (rawBands is List) {
      for (final entry in rawBands) {
        if (entry is num) {
          parsed.add(entry.toDouble());
        } else if (entry is String) {
          parsed.add(double.tryParse(entry) ?? 0.0);
        } else {
          parsed.add(0.0);
        }
      }
    }
    return EqualizerConfig(
      enabled: enabled,
      presetName: presetName,
      bandGainsDb: parsed.isEmpty ? null : parsed,
    );
  }

  final bool enabled;
  final String presetName;
  final List<double> bandGainsDb;

  bool get isFlat => bandGainsDb.every((g) => g.abs() < 0.05);

  bool get isActive => enabled && !isFlat;

  static List<double> normalizeGains(List<double>? raw) => _normalizeBands(raw);

  static List<double> _normalizeBands(List<double>? raw) {
    final normalized = List<double>.filled(kEqualizerBandCount, 0.0);
    if (raw != null) {
      final count =
          raw.length < kEqualizerBandCount ? raw.length : kEqualizerBandCount;
      for (var i = 0; i < count; i++) {
        final v = raw[i];
        normalized[i] =
            v.isFinite
                ? v.clamp(kEqualizerMinGainDb, kEqualizerMaxGainDb).toDouble()
                : 0.0;
      }
    }
    return List<double>.unmodifiable(normalized);
  }

  EqualizerConfig copyWith({
    bool? enabled,
    String? presetName,
    List<double>? bandGainsDb,
  }) => EqualizerConfig(
    enabled: enabled ?? this.enabled,
    presetName: presetName ?? this.presetName,
    bandGainsDb: bandGainsDb ?? this.bandGainsDb,
  );

  /// Returns a copy with [bandIndex] updated to [gainDb] and preset set to Custom.
  EqualizerConfig withBandGain(int bandIndex, double gainDb) {
    if (bandIndex < 0 || bandIndex >= kEqualizerBandCount) return this;
    final next = List<double>.of(bandGainsDb);
    next[bandIndex] =
        gainDb.isFinite
            ? gainDb.clamp(kEqualizerMinGainDb, kEqualizerMaxGainDb).toDouble()
            : 0.0;
    return EqualizerConfig(
      enabled: enabled,
      presetName: EqualizerPresets.custom,
      bandGainsDb: next,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enabled': enabled,
    'presetName': presetName,
    'bandGainsDb': List<double>.of(bandGainsDb),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EqualizerConfig &&
          other.enabled == enabled &&
          other.presetName == presetName &&
          listEquals(other.bandGainsDb, bandGainsDb);

  @override
  int get hashCode =>
      Object.hash(enabled, presetName, Object.hashAll(bandGainsDb));

  @override
  String toString() =>
      'EqualizerConfig(enabled: $enabled, presetName: $presetName, bandGainsDb: $bandGainsDb)';
}

/// Builds libmpv `lavfi` equalizer audio filter entries for [config].
///
/// Returns an empty list when the equalizer is disabled or all bands are ~0 dB.
/// Bands with gain within `(-0.05, 0.05)` dB are omitted.
List<String> buildMpvEqualizerFilters(EqualizerConfig config) {
  if (!config.enabled) return const <String>[];
  final filters = <String>[];
  for (var i = 0; i < kEqualizerBandCount; i++) {
    final gain = config.bandGainsDb[i].clamp(
      kEqualizerMinGainDb,
      kEqualizerMaxGainDb,
    );
    if (gain.abs() < 0.05) continue;
    final freq = kEqualizerBandFrequenciesHz[i];
    filters.add(
      'lavfi=[equalizer=f=$freq:width_type=o:width=1:g=${gain.toStringAsFixed(1)}]',
    );
  }
  return List<String>.unmodifiable(filters);
}

/// Combines equalizer and optional visualizer filters into a single mpv `af`
/// property string so enabling or disabling either feature never wipes out the other.
String buildMpvAudioFilterChain({
  required EqualizerConfig equalizer,
  String? visualizerFilter,
}) {
  final parts = <String>[
    ...buildMpvEqualizerFilters(equalizer),
    if (visualizerFilter != null && visualizerFilter.trim().isNotEmpty)
      visualizerFilter.trim(),
  ];
  return parts.join(',');
}
