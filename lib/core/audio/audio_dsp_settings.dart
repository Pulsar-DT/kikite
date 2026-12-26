import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'equalizer.dart';

/// Shared MethodChannel name used by both Android (`KikiteDspStore`) and iOS
/// (`VisualizerPlugin`) native software DSP engines.
const String kAudioDspMethodChannelName = 'kikite/audio_dsp';

/// Standard 10-band peaking EQ center frequencies (in Hz) used by the native
/// Android `KikiteDspAudioProcessor`.
const List<int> kNativeDspBandFrequenciesHz = <int>[
  31,
  62,
  125,
  250,
  500,
  1000,
  2000,
  4000,
  8000,
  16000,
];

const double kDefaultLimiterCeilingDb = -0.5;
const double kMinLimiterCeilingDb = -6.0;
const double kMaxLimiterCeilingDb = 0.0;
const double kDefaultLimiterAttackMs = 1.0;
const double kDefaultLimiterReleaseMs = 50.0;
const double kDefaultNightModeStrength = 0.6;

/// Soft-knee true-peak limiter settings (`#K-4`) preventing digital clipping
/// when EQ, preamp, ReplayGain, or Night Mode DRC boosts the signal.
@immutable
class LimiterConfig {
  const LimiterConfig({
    this.enabled = true,
    double ceilingDb = kDefaultLimiterCeilingDb,
    double attackMs = kDefaultLimiterAttackMs,
    double releaseMs = kDefaultLimiterReleaseMs,
  }) : ceilingDb = (ceilingDb != ceilingDb ||
               ceilingDb == double.infinity ||
               ceilingDb == double.negativeInfinity)
           ? kDefaultLimiterCeilingDb
           : (ceilingDb < kMinLimiterCeilingDb
                 ? kMinLimiterCeilingDb
                 : (ceilingDb > kMaxLimiterCeilingDb
                       ? kMaxLimiterCeilingDb
                       : ceilingDb)),
       attackMs = (attackMs != attackMs ||
               attackMs == double.infinity ||
               attackMs == double.negativeInfinity)
           ? kDefaultLimiterAttackMs
           : (attackMs < 0.1 ? 0.1 : (attackMs > 80.0 ? 80.0 : attackMs)),
       releaseMs = (releaseMs != releaseMs ||
               releaseMs == double.infinity ||
               releaseMs == double.negativeInfinity)
           ? kDefaultLimiterReleaseMs
           : (releaseMs < 5.0
                 ? 5.0
                 : (releaseMs > 1000.0 ? 1000.0 : releaseMs));

  factory LimiterConfig.fromJson(Map<String, dynamic> json) {
    final enabled = json['enabled'] is bool ? json['enabled'] as bool : true;
    final ceiling = _parseDouble(json['ceilingDb'], kDefaultLimiterCeilingDb);
    final attack = _parseDouble(json['attackMs'], kDefaultLimiterAttackMs);
    final release = _parseDouble(json['releaseMs'], kDefaultLimiterReleaseMs);
    return LimiterConfig(
      enabled: enabled,
      ceilingDb: ceiling,
      attackMs: attack,
      releaseMs: release,
    );
  }

  final bool enabled;
  final double ceilingDb;
  final double attackMs;
  final double releaseMs;

  /// Linear amplitude ceiling corresponding to [ceilingDb] (e.g. `~0.944` at `-0.5 dBFS`).
  double get ceilingLinear => math.pow(10.0, ceilingDb / 20.0).toDouble();

  LimiterConfig copyWith({
    bool? enabled,
    double? ceilingDb,
    double? attackMs,
    double? releaseMs,
  }) => LimiterConfig(
    enabled: enabled ?? this.enabled,
    ceilingDb: ceilingDb ?? this.ceilingDb,
    attackMs: attackMs ?? this.attackMs,
    releaseMs: releaseMs ?? this.releaseMs,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enabled': enabled,
    'ceilingDb': ceilingDb,
    'attackMs': attackMs,
    'releaseMs': releaseMs,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LimiterConfig &&
          other.enabled == enabled &&
          (other.ceilingDb - ceilingDb).abs() < 1e-6 &&
          (other.attackMs - attackMs).abs() < 1e-6 &&
          (other.releaseMs - releaseMs).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(
    enabled,
    ceilingDb.toStringAsFixed(3),
    attackMs.toStringAsFixed(3),
    releaseMs.toStringAsFixed(3),
  );

  @override
  String toString() =>
      'LimiterConfig(enabled: $enabled, ceilingDb: ${ceilingDb.toStringAsFixed(2)}, '
      'attackMs: ${attackMs.toStringAsFixed(1)}, releaseMs: ${releaseMs.toStringAsFixed(1)})';
}

/// Night Mode soft-knee dynamic range compression settings (`#K-4`).
///
/// Lifts quiet passages and tames loud peaks for comfortable low-volume
/// late-night listening.
@immutable
class NightModeDrcConfig {
  const NightModeDrcConfig({
    this.enabled = false,
    double strength = kDefaultNightModeStrength,
  }) : strength = (strength != strength ||
               strength == double.infinity ||
               strength == double.negativeInfinity)
           ? kDefaultNightModeStrength
           : (strength < 0.0 ? 0.0 : (strength > 1.0 ? 1.0 : strength));

  factory NightModeDrcConfig.fromJson(Map<String, dynamic> json) {
    final enabled = json['enabled'] == true;
    final strength = _parseDouble(json['strength'], kDefaultNightModeStrength);
    return NightModeDrcConfig(enabled: enabled, strength: strength);
  }

  final bool enabled;

  /// Normalized compression intensity in `0.0..1.0`.
  final double strength;

  /// Compression threshold in dBFS (`-16 dB` at `0.0` .. `-30 dB` at `1.0`).
  double get thresholdDb => -16.0 - 14.0 * strength;

  /// Linear amplitude threshold for FFmpeg `acompressor`.
  double get thresholdLinear =>
      math.pow(10.0, thresholdDb / 20.0).toDouble().clamp(0.001, 1.0);

  /// Compression ratio (`2:1` at `0.0` .. `6:1` at `1.0`).
  double get ratio => 2.0 + 4.0 * strength;

  /// Soft-knee width in dB (native) and linear factor (FFmpeg `acompressor`, `1..8`).
  double get kneeDb => 12.0;

  /// FFmpeg `acompressor` knee factor (`1.0..8.0`, soft knee).
  double get mpvKneeFactor => 4.0;

  /// Attack time in milliseconds.
  double get attackMs => 10.0;

  /// Release time in milliseconds.
  double get releaseMs => 180.0;

  /// Auto makeup gain in dB (`+2 dB` at `0.0` .. `+9 dB` at `1.0`).
  double get makeupDb => 2.0 + 7.0 * strength;

  /// Linear makeup gain for FFmpeg `acompressor` (`1..64`).
  double get makeupLinear =>
      math.pow(10.0, makeupDb / 20.0).toDouble().clamp(1.0, 64.0);

  NightModeDrcConfig copyWith({bool? enabled, double? strength}) =>
      NightModeDrcConfig(
        enabled: enabled ?? this.enabled,
        strength: strength ?? this.strength,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enabled': enabled,
    'strength': strength,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NightModeDrcConfig &&
          other.enabled == enabled &&
          (other.strength - strength).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(enabled, strength.toStringAsFixed(3));

  @override
  String toString() =>
      'NightModeDrcConfig(enabled: $enabled, strength: ${strength.toStringAsFixed(2)})';
}

/// Complete cross-platform DSP pipeline configuration combining 10-band EQ,
/// mono/balance/pitch/silence DSP, ReplayGain boost, Night Mode DRC, and
/// soft-knee true-peak limiting.
@immutable
class AudioDspSettings {
  const AudioDspSettings({
    this.equalizer = const EqualizerConfig.flat(),
    this.dsp = const AudioDspConfig(),
    this.limiter = const LimiterConfig(),
    this.nightMode = const NightModeDrcConfig(),
    double replayGainBoostDb = 0.0,
  }) : replayGainBoostDb = (replayGainBoostDb != replayGainBoostDb ||
               replayGainBoostDb == double.infinity ||
               replayGainBoostDb == double.negativeInfinity)
           ? 0.0
           : (replayGainBoostDb < 0.0
                 ? 0.0
                 : (replayGainBoostDb > kMaxPositiveBoostDb
                       ? kMaxPositiveBoostDb
                       : replayGainBoostDb));

  factory AudioDspSettings.fromJson(Map<String, dynamic> json) {
    final eqJson = json['equalizer'];
    final eq = eqJson is Map
        ? EqualizerConfig.fromJson(Map<String, dynamic>.from(eqJson))
        : const EqualizerConfig.flat();

    final dspJson = json['dsp'];
    final dsp = dspJson is Map
        ? AudioDspConfig(
            audioExclusiveMode: dspJson['audioExclusiveMode'] == true,
            skipSilence: dspJson['skipSilence'] == true,
            monoDownmix: dspJson['monoDownmix'] == true,
            stereoBalance: _parseDouble(dspJson['stereoBalance'], 0.0),
            pitchSemitones: _parseDouble(dspJson['pitchSemitones'], 0.0),
          )
        : const AudioDspConfig();

    final limiterJson = json['limiter'];
    final limiter = limiterJson is Map
        ? LimiterConfig.fromJson(Map<String, dynamic>.from(limiterJson))
        : const LimiterConfig();

    final nightJson = json['nightMode'];
    final nightMode = nightJson is Map
        ? NightModeDrcConfig.fromJson(Map<String, dynamic>.from(nightJson))
        : const NightModeDrcConfig();

    final rgBoost = _parseDouble(json['replayGainBoostDb'], 0.0);

    return AudioDspSettings(
      equalizer: eq,
      dsp: dsp,
      limiter: limiter,
      nightMode: nightMode,
      replayGainBoostDb: rgBoost,
    );
  }

  final EqualizerConfig equalizer;
  final AudioDspConfig dsp;
  final LimiterConfig limiter;
  final NightModeDrcConfig nightMode;
  final double replayGainBoostDb;

  /// Whether any DSP stage modifies the audio signal.
  bool get hasActiveProcessing =>
      equalizer.isActive ||
      dsp.hasActiveFilters ||
      nightMode.enabled ||
      limiter.enabled ||
      replayGainBoostDb >= 0.05;

  /// Serializes settings into the exact `updateDsp` MethodChannel argument map
  /// consumed by Android's `KikiteDspStore` and iOS's `VisualizerPlugin`.
  Map<String, Object?> toNativeMethodChannelArgs() => <String, Object?>{
    'eqEnabled': equalizer.enabled,
    'bandGainsDb': List<double>.of(equalizer.bandGainsDb),
    'preampDb': equalizer.enabled ? equalizer.preampDb : 0.0,
    'replayGainBoostDb': replayGainBoostDb,
    'monoDownmix': dsp.monoDownmix,
    'stereoBalance': dsp.clampedBalance,
    'limiterEnabled': limiter.enabled,
    'limiterCeilingDb': limiter.ceilingDb,
    'nightModeEnabled': nightMode.enabled,
    'nightModeStrength': nightMode.strength,
  };

  AudioDspSettings copyWith({
    EqualizerConfig? equalizer,
    AudioDspConfig? dsp,
    LimiterConfig? limiter,
    NightModeDrcConfig? nightMode,
    double? replayGainBoostDb,
  }) => AudioDspSettings(
    equalizer: equalizer ?? this.equalizer,
    dsp: dsp ?? this.dsp,
    limiter: limiter ?? this.limiter,
    nightMode: nightMode ?? this.nightMode,
    replayGainBoostDb: replayGainBoostDb ?? this.replayGainBoostDb,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'equalizer': equalizer.toJson(),
    'dsp': <String, dynamic>{
      'audioExclusiveMode': dsp.audioExclusiveMode,
      'skipSilence': dsp.skipSilence,
      'monoDownmix': dsp.monoDownmix,
      'stereoBalance': dsp.clampedBalance,
      'pitchSemitones': dsp.clampedPitchSemitones,
    },
    'limiter': limiter.toJson(),
    'nightMode': nightMode.toJson(),
    'replayGainBoostDb': replayGainBoostDb,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioDspSettings &&
          other.equalizer == equalizer &&
          other.dsp == dsp &&
          other.limiter == limiter &&
          other.nightMode == nightMode &&
          (other.replayGainBoostDb - replayGainBoostDb).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(
    equalizer,
    dsp,
    limiter,
    nightMode,
    replayGainBoostDb.toStringAsFixed(3),
  );

  @override
  String toString() =>
      'AudioDspSettings(equalizer: $equalizer, dsp: $dsp, '
      'limiter: $limiter, nightMode: $nightMode, replayGainBoostDb: $replayGainBoostDb)';
}

/// Builds a libmpv `lavfi=[acompressor=...]` filter for Night Mode DRC (`#K-4`),
/// returning `null` when Night Mode is disabled.
String? buildMpvNightModeDrcFilter(NightModeDrcConfig config) {
  if (!config.enabled) return null;
  final threshold = config.thresholdLinear.toStringAsFixed(4);
  final ratio = config.ratio.toStringAsFixed(2);
  final attack = config.attackMs.toStringAsFixed(1);
  final release = config.releaseMs.toStringAsFixed(1);
  final knee = config.mpvKneeFactor.toStringAsFixed(1);
  final makeup = config.makeupLinear.toStringAsFixed(3);
  return 'lavfi=[acompressor=threshold=$threshold:ratio=$ratio:'
      'attack=$attack:release=$release:knee=$knee:makeup=$makeup:'
      'detection=rms:link=average]';
}

/// Builds a libmpv `lavfi=[alimiter=...]` soft-knee true-peak limiter filter
/// (`#K-4`), returning `null` when the limiter is disabled.
String? buildMpvLimiterFilter(LimiterConfig config) {
  if (!config.enabled) return null;
  final limit = config.ceilingLinear.clamp(0.0625, 1.0).toStringAsFixed(4);
  final attack = config.attackMs.toStringAsFixed(1);
  final release = config.releaseMs.toStringAsFixed(1);
  return 'lavfi=[alimiter=limit=$limit:attack=$attack:release=$release:level=disabled]';
}

/// Builds ordered desktop libmpv dynamics filter entries: Night Mode DRC first
/// (if enabled), followed by the soft-knee limiter (if enabled) so compressor
/// makeup gain is always ceiling-protected.
List<String> buildMpvDynamicsFilters({
  LimiterConfig limiter = const LimiterConfig(),
  NightModeDrcConfig nightMode = const NightModeDrcConfig(),
}) {
  final filters = <String>[];
  final drc = buildMpvNightModeDrcFilter(nightMode);
  if (drc != null) filters.add(drc);
  final lim = buildMpvLimiterFilter(limiter);
  if (lim != null) filters.add(lim);
  return List<String>.unmodifiable(filters);
}

/// Builds the complete desktop libmpv `af` filter chain string combining:
/// 1. 10-band EQ & preamp
/// 2. Audiophile DSP (skip silence, mono downmix, stereo balance, pitch shift)
/// 3. Night Mode DRC (`acompressor`)
/// 4. Soft-knee true-peak limiter (`alimiter`)
/// 5. Optional visualizer tap filter
String buildFullMpvAudioFilterChain({
  required AudioDspSettings settings,
  String? visualizerFilter,
}) {
  final parts = <String>[
    ...buildMpvEqualizerFilters(settings.equalizer),
    ...buildMpvDspFilters(
      skipSilence: settings.dsp.skipSilence,
      monoDownmix: settings.dsp.monoDownmix,
      stereoBalance: settings.dsp.clampedBalance,
      pitchSemitones: settings.dsp.clampedPitchSemitones,
    ),
    ...buildMpvDynamicsFilters(
      limiter: settings.limiter,
      nightMode: settings.nightMode,
    ),
    if (visualizerFilter != null && visualizerFilter.trim().isNotEmpty)
      visualizerFilter.trim(),
  ];
  return parts.join(',');
}

double _parseDouble(Object? raw, double fallback) {
  if (raw is num) {
    final v = raw.toDouble();
    return v.isFinite ? v : fallback;
  }
  if (raw is String) {
    final v = double.tryParse(raw);
    if (v != null && v.isFinite) return v;
  }
  return fallback;
}
