import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';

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
const double kEqualizerMinPreampDb = -12.0;
const double kEqualizerMaxPreampDb = 12.0;
const double kMinPitchSemitones = -6.0;
const double kMaxPitchSemitones = 6.0;
const double kMaxPositiveBoostDb = 12.0;
const double kMaxPositiveReplayGainScale = 4.0;

/// User-saved custom named 10-band equalizer preset.
@immutable
class EqualizerPreset {
  EqualizerPreset({
    required String name,
    List<double>? bandGainsDb,
    double preampDb = 0.0,
  }) : name = name.trim(),
       bandGainsDb = EqualizerConfig.normalizeGains(bandGainsDb),
       preampDb = EqualizerConfig.normalizePreampDb(preampDb);

  factory EqualizerPreset.fromJson(Map<String, dynamic> json) {
    final rawName = json['name'];
    final name = rawName is String ? rawName.trim() : '';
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
    final rawPreamp = json['preampDb'];
    final preamp = rawPreamp is num
        ? rawPreamp.toDouble()
        : (rawPreamp is String ? double.tryParse(rawPreamp) ?? 0.0 : 0.0);
    return EqualizerPreset(
      name: name,
      bandGainsDb: parsed.isEmpty ? null : parsed,
      preampDb: preamp,
    );
  }

  final String name;
  final List<double> bandGainsDb;
  final double preampDb;

  EqualizerPreset copyWith({
    String? name,
    List<double>? bandGainsDb,
    double? preampDb,
  }) => EqualizerPreset(
    name: name ?? this.name,
    bandGainsDb: bandGainsDb ?? this.bandGainsDb,
    preampDb: preampDb ?? this.preampDb,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'bandGainsDb': List<double>.of(bandGainsDb),
    'preampDb': preampDb,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EqualizerPreset &&
          other.name == name &&
          (other.preampDb - preampDb).abs() < 1e-6 &&
          listEquals(other.bandGainsDb, bandGainsDb);

  @override
  int get hashCode =>
      Object.hash(name, preampDb.toStringAsFixed(3), Object.hashAll(bandGainsDb));

  @override
  String toString() =>
      'EqualizerPreset(name: $name, preampDb: $preampDb, bandGainsDb: $bandGainsDb)';
}

/// Encodes a list of custom [EqualizerPreset]s to a compact JSON string.
String encodeCustomEqualizerPresets(List<EqualizerPreset> presets) =>
    jsonEncode([for (final p in presets) if (p.name.isNotEmpty) p.toJson()]);

/// Decodes persisted custom [EqualizerPreset]s JSON safely, skipping malformed
/// or duplicate entries.
List<EqualizerPreset> decodeCustomEqualizerPresets(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const <EqualizerPreset>[];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const <EqualizerPreset>[];
    final result = <EqualizerPreset>[];
    final seenLower = <String>{};
    for (final item in decoded) {
      if (item is! Map) continue;
      final preset = EqualizerPreset.fromJson(Map<String, dynamic>.from(item));
      if (preset.name.isEmpty) continue;
      final key = preset.name.toLowerCase();
      if (!seenLower.add(key)) continue;
      result.add(preset);
    }
    return List<EqualizerPreset>.unmodifiable(result);
  } catch (_) {
    return const <EqualizerPreset>[];
  }
}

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

  static bool isBuiltIn(String name) =>
      presets.containsKey(name) || name == custom;

  static List<double>? gainsFor(String name) => presets[name];
}

/// Returns the localized display label for built-in [EqualizerPresets] keys,
/// falling back to [presetName] unchanged for user-created custom presets.
String localizedEqualizerPresetName(AppLocalizations l10n, String presetName) =>
    switch (presetName) {
      EqualizerPresets.flat => l10n.coreBEqPresetFlat,
      EqualizerPresets.bassBoost => l10n.coreBEqPresetBassBoost,
      EqualizerPresets.vocal => l10n.coreBEqPresetVocal,
      EqualizerPresets.electronic => l10n.coreBEqPresetElectronic,
      EqualizerPresets.rock => l10n.coreBEqPresetRock,
      EqualizerPresets.acoustic => l10n.coreBEqPresetAcoustic,
      EqualizerPresets.lateNight => l10n.coreBEqPresetLateNight,
      EqualizerPresets.custom => l10n.wsPresetCustom,
      _ => presetName,
    };

/// Immutable 10-band equalizer configuration.
@immutable
class EqualizerConfig {
  EqualizerConfig({
    this.enabled = false,
    this.presetName = EqualizerPresets.flat,
    List<double>? bandGainsDb,
    double preampDb = 0.0,
  }) : bandGainsDb = _normalizeBands(bandGainsDb),
       preampDb = normalizePreampDb(preampDb);

  const EqualizerConfig.flat({this.enabled = false, this.preampDb = 0.0})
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
    double? preampDb,
    List<EqualizerPreset> customPresets = const <EqualizerPreset>[],
  }) {
    final gains = EqualizerPresets.gainsFor(presetName);
    if (gains != null) {
      return EqualizerConfig(
        enabled: enabled,
        presetName: presetName,
        bandGainsDb: gains,
        preampDb: preampDb ?? 0.0,
      );
    }
    for (final custom in customPresets) {
      if (custom.name == presetName) {
        return EqualizerConfig(
          enabled: enabled,
          presetName: custom.name,
          bandGainsDb: custom.bandGainsDb,
          preampDb: preampDb ?? custom.preampDb,
        );
      }
    }
    final lower = presetName.trim().toLowerCase();
    for (final custom in customPresets) {
      if (custom.name.toLowerCase() == lower) {
        return EqualizerConfig(
          enabled: enabled,
          presetName: custom.name,
          bandGainsDb: custom.bandGainsDb,
          preampDb: preampDb ?? custom.preampDb,
        );
      }
    }
    return EqualizerConfig.flat(enabled: enabled, preampDb: preampDb ?? 0.0);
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
    final rawPreamp = json['preampDb'];
    final preamp = rawPreamp is num
        ? rawPreamp.toDouble()
        : (rawPreamp is String ? double.tryParse(rawPreamp) ?? 0.0 : 0.0);
    return EqualizerConfig(
      enabled: enabled,
      presetName: presetName,
      bandGainsDb: parsed.isEmpty ? null : parsed,
      preampDb: preamp,
    );
  }

  final bool enabled;
  final String presetName;
  final List<double> bandGainsDb;
  final double preampDb;

  bool get isFlat =>
      bandGainsDb.every((g) => g.abs() < 0.05) && preampDb.abs() < 0.05;

  bool get isActive => enabled && !isFlat;

  static List<double> normalizeGains(List<double>? raw) => _normalizeBands(raw);

  static double normalizePreampDb(double raw) =>
      raw.isFinite
          ? raw.clamp(kEqualizerMinPreampDb, kEqualizerMaxPreampDb).toDouble()
          : 0.0;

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
    double? preampDb,
  }) => EqualizerConfig(
    enabled: enabled ?? this.enabled,
    presetName: presetName ?? this.presetName,
    bandGainsDb: bandGainsDb ?? this.bandGainsDb,
    preampDb: preampDb ?? this.preampDb,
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
      preampDb: preampDb,
    );
  }

  /// Returns a copy with [preampDb] clamped to `[-12.0, +12.0]`.
  EqualizerConfig withPreampDb(double db) => EqualizerConfig(
    enabled: enabled,
    presetName: presetName,
    bandGainsDb: bandGainsDb,
    preampDb: normalizePreampDb(db),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enabled': enabled,
    'presetName': presetName,
    'bandGainsDb': List<double>.of(bandGainsDb),
    'preampDb': preampDb,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EqualizerConfig &&
          other.enabled == enabled &&
          other.presetName == presetName &&
          (other.preampDb - preampDb).abs() < 1e-6 &&
          listEquals(other.bandGainsDb, bandGainsDb);

  @override
  int get hashCode => Object.hash(
    enabled,
    presetName,
    preampDb.toStringAsFixed(3),
    Object.hashAll(bandGainsDb),
  );

  @override
  String toString() =>
      'EqualizerConfig(enabled: $enabled, presetName: $presetName, preampDb: $preampDb, bandGainsDb: $bandGainsDb)';
}

/// Audiophile DSP settings shared across desktop, mobile, and web engines.
@immutable
class AudioDspConfig {
  const AudioDspConfig({
    this.audioExclusiveMode = false,
    this.skipSilence = false,
    this.monoDownmix = false,
    this.stereoBalance = 0.0,
    this.pitchSemitones = 0.0,
  });

  final bool audioExclusiveMode;
  final bool skipSilence;
  final bool monoDownmix;
  final double stereoBalance;
  final double pitchSemitones;

  double get clampedBalance =>
      stereoBalance.isFinite ? stereoBalance.clamp(-1.0, 1.0).toDouble() : 0.0;

  double get clampedPitchSemitones => pitchSemitones.isFinite
      ? pitchSemitones
          .clamp(kMinPitchSemitones, kMaxPitchSemitones)
          .toDouble()
      : 0.0;

  bool get hasActiveFilters =>
      skipSilence ||
      monoDownmix ||
      clampedBalance.abs() >= 0.01 ||
      clampedPitchSemitones.abs() >= 0.05;

  AudioDspConfig copyWith({
    bool? audioExclusiveMode,
    bool? skipSilence,
    bool? monoDownmix,
    double? stereoBalance,
    double? pitchSemitones,
  }) => AudioDspConfig(
    audioExclusiveMode: audioExclusiveMode ?? this.audioExclusiveMode,
    skipSilence: skipSilence ?? this.skipSilence,
    monoDownmix: monoDownmix ?? this.monoDownmix,
    stereoBalance: stereoBalance != null
        ? (stereoBalance.isFinite
              ? stereoBalance.clamp(-1.0, 1.0).toDouble()
              : 0.0)
        : this.stereoBalance,
    pitchSemitones: pitchSemitones != null
        ? (pitchSemitones.isFinite
              ? pitchSemitones
                  .clamp(kMinPitchSemitones, kMaxPitchSemitones)
                  .toDouble()
              : 0.0)
        : this.pitchSemitones,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioDspConfig &&
          other.audioExclusiveMode == audioExclusiveMode &&
          other.skipSilence == skipSilence &&
          other.monoDownmix == monoDownmix &&
          (other.clampedBalance - clampedBalance).abs() < 1e-6 &&
          (other.clampedPitchSemitones - clampedPitchSemitones).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(
    audioExclusiveMode,
    skipSilence,
    monoDownmix,
    clampedBalance.toStringAsFixed(3),
    clampedPitchSemitones.toStringAsFixed(3),
  );

  @override
  String toString() =>
      'AudioDspConfig(exclusive: $audioExclusiveMode, skipSilence: $skipSilence, '
      'mono: $monoDownmix, balance: $clampedBalance, pitch: ${clampedPitchSemitones}st)';
}

/// Converts a pitch shift in [semitones] (`-6.0..+6.0`) to a frequency ratio
/// (`2^(semitones / 12)`).
double pitchRatioFromSemitones(double semitones) {
  final clamped = semitones.isFinite
      ? semitones.clamp(kMinPitchSemitones, kMaxPitchSemitones).toDouble()
      : 0.0;
  if (clamped.abs() < 0.05) return 1.0;
  return math.pow(2.0, clamped / 12.0).toDouble();
}

/// Computes left/right linear channel gains (`0.0..1.0`) for stereo [balance]
/// (`-1.0` = full left, `0.0` = center, `+1.0` = full right).
({double left, double right}) computeStereoBalanceGains(double balance) {
  final b = balance.isFinite ? balance.clamp(-1.0, 1.0).toDouble() : 0.0;
  if (b.abs() < 0.01) return (left: 1.0, right: 1.0);
  if (b < 0.0) {
    return (left: 1.0, right: (1.0 + b).clamp(0.0, 1.0));
  }
  return (left: (1.0 - b).clamp(0.0, 1.0), right: 1.0);
}

/// Computes positive ReplayGain boost in dB for linear [scale] (`> 1.0`),
/// returning `0.0` when `scale <= 1.0` and clamping safely to `<= maxBoostDb`.
double computePositiveReplayGainBoostDb(
  double scale, {
  double maxBoostDb = kMaxPositiveBoostDb,
}) {
  if (!scale.isFinite || scale <= 1.0) return 0.0;
  final db = 20.0 * math.log(scale) / math.ln10;
  if (!db.isFinite || db <= 0.0) return 0.0;
  final upper = maxBoostDb.isFinite && maxBoostDb > 0.0
      ? maxBoostDb
      : kMaxPositiveBoostDb;
  return db.clamp(0.0, upper).toDouble();
}

/// Computes Android playback volume (`0.0..1.0`) and `AndroidLoudnessEnhancer`
/// target gain (`0.0..12.0` dB) combining ReplayGain (>1.0 positive boost or
/// <=1.0 attenuation), EQ preamp dB, user volume, crossfade, and ducking.
({
  double playerVolume,
  double loudnessEnhancerGainDb,
  bool loudnessEnhancerEnabled,
})
computeAndroidGainPlan({
  required double userVolume,
  required double replayGainScale,
  double crossfadeMultiplier = 1.0,
  double duckMultiplier = 1.0,
  double eqPreampDb = 0.0,
  bool eqEnabled = false,
}) {
  final safeUser = userVolume.isFinite ? userVolume.clamp(0.0, 1.0) : 1.0;
  final safeCrossfade = crossfadeMultiplier.isFinite
      ? crossfadeMultiplier.clamp(0.0, 1.0)
      : 1.0;
  final safeDuck =
      duckMultiplier.isFinite ? duckMultiplier.clamp(0.0, 1.0) : 1.0;
  final safeRg =
      replayGainScale.isFinite && replayGainScale >= 0.0
          ? replayGainScale.clamp(0.0, kMaxPositiveReplayGainScale).toDouble()
          : 1.0;

  final rgAttenScale = safeRg > 1.0 ? 1.0 : safeRg;
  final rgBoostDb = computePositiveReplayGainBoostDb(safeRg);
  final effectivePreampDb =
      eqEnabled ? EqualizerConfig.normalizePreampDb(eqPreampDb) : 0.0;

  double enhancerGainDb;
  double preampAttenScale = 1.0;

  if (effectivePreampDb >= 0.0) {
    enhancerGainDb = (rgBoostDb + effectivePreampDb)
        .clamp(0.0, kMaxPositiveBoostDb)
        .toDouble();
  } else {
    final netBoostDb = rgBoostDb + effectivePreampDb;
    if (netBoostDb > 0.0) {
      enhancerGainDb = netBoostDb.clamp(0.0, kMaxPositiveBoostDb).toDouble();
    } else {
      enhancerGainDb = 0.0;
      preampAttenScale =
          math.pow(10.0, netBoostDb / 20.0).toDouble().clamp(0.0, 1.0);
    }
  }

  final playerVolume =
      (safeUser * rgAttenScale * preampAttenScale * safeCrossfade * safeDuck)
          .clamp(0.0, 1.0)
          .toDouble();
  final enhancerEnabled = enhancerGainDb >= 0.05;

  return (
    playerVolume: playerVolume,
    loudnessEnhancerGainDb: enhancerEnabled ? enhancerGainDb : 0.0,
    loudnessEnhancerEnabled: enhancerEnabled,
  );
}

/// Normalizes explicit A-B loop bounds, swapping if `end < start` and clamping
/// against `Duration.zero` (and [duration] when positive).
({Duration? start, Duration? end}) normalizeAbLoopBounds(
  Duration? start,
  Duration? end, {
  Duration duration = Duration.zero,
}) {
  if (start == null && end == null) {
    return (start: null, end: null);
  }
  Duration clampPos(Duration d) {
    if (d < Duration.zero) return Duration.zero;
    if (duration > Duration.zero && d > duration) return duration;
    return d;
  }

  if (start != null && end == null) {
    return (start: clampPos(start), end: null);
  }
  if (start == null && end != null) {
    return (start: Duration.zero, end: clampPos(end));
  }
  var a = clampPos(start!);
  var b = clampPos(end!);
  if (b < a) {
    final tmp = a;
    a = b;
    b = tmp;
  }
  if (b == a) {
    return (start: null, end: null);
  }
  return (start: a, end: b);
}

/// Computes the next A-B loop state on a single button tap:
/// 1. Neither set -> sets `A = position`, `B = null`.
/// 2. Only `A` set -> sets `B = position` (swapping if `B < A`, or nudging if
///    equal) and activates looping.
/// 3. Both `A` and `B` set -> clears the loop (`null, null`).
({Duration? start, Duration? end}) computeNextAbLoopToggle({
  required Duration? currentStart,
  required Duration? currentEnd,
  required Duration position,
  Duration duration = Duration.zero,
}) {
  final pos = position < Duration.zero
      ? Duration.zero
      : (duration > Duration.zero && position > duration ? duration : position);

  if (currentStart == null) {
    return (start: pos, end: null);
  }
  if (currentEnd == null) {
    if (pos == currentStart) {
      final fallbackEnd = pos + const Duration(seconds: 1);
      if (duration > Duration.zero && fallbackEnd > duration) {
        if (duration > currentStart) {
          return (start: currentStart, end: duration);
        }
        return (start: null, end: null);
      }
      return (start: currentStart, end: fallbackEnd);
    }
    return normalizeAbLoopBounds(currentStart, pos, duration: duration);
  }
  return (start: null, end: null);
}

/// Builds libmpv `lavfi` equalizer (and preamp) audio filter entries for [config].
///
/// Returns an empty list when the equalizer is disabled or all bands and preamp
/// are ~0 dB. Bands with gain within `(-0.05, 0.05)` dB are omitted.
List<String> buildMpvEqualizerFilters(EqualizerConfig config) {
  if (!config.enabled) return const <String>[];
  final filters = <String>[];
  final preamp = EqualizerConfig.normalizePreampDb(config.preampDb);
  if (preamp.abs() >= 0.05) {
    filters.add('lavfi=[volume=${preamp.toStringAsFixed(1)}dB]');
  }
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

/// Builds libmpv `lavfi` DSP filter entries for silence skipping, mono downmix,
/// L/R stereo balance, and independent pitch shifting.
List<String> buildMpvDspFilters({
  bool skipSilence = false,
  bool monoDownmix = false,
  double stereoBalance = 0.0,
  double pitchSemitones = 0.0,
}) {
  final filters = <String>[];
  if (skipSilence) {
    filters.add(
      'lavfi=[silenceremove=stop_periods=-1:stop_duration=0.4:stop_threshold=-45dB]',
    );
  }
  final balance =
      stereoBalance.isFinite ? stereoBalance.clamp(-1.0, 1.0).toDouble() : 0.0;
  final hasBalance = balance.abs() >= 0.01;
  if (monoDownmix && hasBalance) {
    final gains = computeStereoBalanceGains(balance);
    final l = (0.5 * gains.left).toStringAsFixed(3);
    final r = (0.5 * gains.right).toStringAsFixed(3);
    filters.add('lavfi=[pan=stereo|c0=$l*c0+$l*c1|c1=$r*c0+$r*c1]');
  } else if (monoDownmix) {
    filters.add('lavfi=[pan=mono|c0=0.5*c0+0.5*c1]');
  } else if (hasBalance) {
    final gains = computeStereoBalanceGains(balance);
    final l = gains.left.toStringAsFixed(3);
    final r = gains.right.toStringAsFixed(3);
    filters.add('lavfi=[pan=stereo|c0=$l*c0|c1=$r*c1]');
  }
  final clampedPitch = pitchSemitones.isFinite
      ? pitchSemitones
          .clamp(kMinPitchSemitones, kMaxPitchSemitones)
          .toDouble()
      : 0.0;
  if (clampedPitch.abs() >= 0.05) {
    final ratio = pitchRatioFromSemitones(clampedPitch);
    const baseRate = 48000;
    final shiftedRate = (baseRate * ratio).round();
    final tempoCompensation = (1.0 / ratio).toStringAsFixed(4);
    filters.add(
      'lavfi=[aresample=$baseRate,asetrate=$shiftedRate,'
      'aresample=$baseRate,atempo=$tempoCompensation]',
    );
  }
  return List<String>.unmodifiable(filters);
}

/// Combines equalizer, audiophile DSP, and optional visualizer filters into a
/// single mpv `af` property string so enabling or disabling any feature never
/// wipes out the others.
String buildMpvAudioFilterChain({
  required EqualizerConfig equalizer,
  String? visualizerFilter,
  bool skipSilence = false,
  bool monoDownmix = false,
  double stereoBalance = 0.0,
  double pitchSemitones = 0.0,
}) {
  final parts = <String>[
    ...buildMpvEqualizerFilters(equalizer),
    ...buildMpvDspFilters(
      skipSilence: skipSilence,
      monoDownmix: monoDownmix,
      stereoBalance: stereoBalance,
      pitchSemitones: pitchSemitones,
    ),
    if (visualizerFilter != null && visualizerFilter.trim().isNotEmpty)
      visualizerFilter.trim(),
  ];
  return parts.join(',');
}
