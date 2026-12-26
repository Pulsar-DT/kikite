import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'playback_quality.dart';

/// Outcome of an adaptive quality evaluation step.
enum AdaptiveQualityDecision {
  /// No quality tier change occurred.
  unchanged,

  /// Stepped down one quality tier due to repeated buffering stalls or low
  /// sustained throughput.
  downgraded,

  /// Stepped up one quality tier after sustained clean playback with
  /// sufficient hysteresis.
  recovered,
}

/// Configuration for [AdaptiveQualityMonitor] hysteresis and EWMA tuning.
@immutable
class AdaptiveQualityConfig {
  const AdaptiveQualityConfig({
    this.tierLadder = defaultTierLadder,
    this.stallAlpha = 0.45,
    this.throughputAlpha = 0.30,
    this.stallsToDowngrade = 2,
    this.stallWindow = const Duration(seconds: 60),
    this.downgradeScoreThreshold = 0.65,
    this.recoveryScoreThreshold = 0.15,
    this.downgradeCooldown = const Duration(seconds: 15),
    this.upgradeCooldown = const Duration(seconds: 30),
    this.baseRecoveryCleanDuration = const Duration(seconds: 45),
    this.maxRecoveryCleanDuration = const Duration(minutes: 6),
    this.oscillationWindow = const Duration(seconds: 90),
    this.stallDecayTauSeconds = 30.0,
    this.throughputHeadroomFactor = 1.25,
    this.lowThroughputSamplesToDowngrade = 3,
  });

  /// Ordered streaming quality presets from highest to lowest bandwidth.
  static const List<AudioQualityPreset> defaultTierLadder = [
    AudioQualityPreset.max,
    AudioQualityPreset.mp3_320,
    AudioQualityPreset.opus192,
    AudioQualityPreset.mp3_192,
  ];

  final List<AudioQualityPreset> tierLadder;

  /// EWMA smoothing factor applied when a buffering stall occurs (`0 < a <= 1`).
  final double stallAlpha;

  /// EWMA smoothing factor applied to incoming throughput samples (`0 < a <= 1`).
  final double throughputAlpha;

  /// Number of stalls within [stallWindow] required to trigger a downgrade.
  final int stallsToDowngrade;

  /// Sliding window for counting recent stalls.
  final Duration stallWindow;

  /// EWMA stall score threshold above which a downgrade is permitted.
  final double downgradeScoreThreshold;

  /// EWMA stall score threshold below which recovery is permitted.
  /// Must be strictly lower than [downgradeScoreThreshold] for hysteresis.
  final double recoveryScoreThreshold;

  /// Minimum interval between consecutive downgrades.
  final Duration downgradeCooldown;

  /// Minimum interval after any tier transition before upgrading.
  final Duration upgradeCooldown;

  /// Baseline sustained clean playback required before stepping up one tier.
  final Duration baseRecoveryCleanDuration;

  /// Upper bound on backoff-scaled recovery duration after oscillations.
  final Duration maxRecoveryCleanDuration;

  /// If a downgrade happens within this window after a recovery, the monitor
  /// treats it as oscillation and backs off future recovery attempts.
  final Duration oscillationWindow;

  /// Time constant (in seconds) for exponential decay of [ewmaStallScore]
  /// during clean playback.
  final double stallDecayTauSeconds;

  /// Required throughput headroom factor over a tier's estimated bitrate.
  final double throughputHeadroomFactor;

  /// Consecutive low-throughput samples required to downgrade on throughput
  /// alone (even without a full stall watchdog expiry).
  final int lowThroughputSamplesToDowngrade;
}

/// Immutable snapshot of [AdaptiveQualityMonitor] state.
@immutable
class AdaptiveQualityState {
  const AdaptiveQualityState({
    required this.targetPreset,
    required this.effectivePreset,
    this.ewmaStallScore = 0.0,
    this.ewmaThroughputKbps,
    this.recentStallCount = 0,
    this.cleanPlaybackDuration = Duration.zero,
    this.oscillationCount = 0,
    this.downgradeSteps = 0,
    this.lastDecision = AdaptiveQualityDecision.unchanged,
  });

  /// User-configured ceiling quality preset; recovery never exceeds this.
  final AudioQualityPreset targetPreset;

  /// Currently active quality preset after adaptive downgrade/recovery.
  final AudioQualityPreset effectivePreset;

  /// Exponentially weighted moving average stall pressure in `[0.0, 1.0]`.
  final double ewmaStallScore;

  /// Exponentially weighted moving average measured throughput in kbps, or
  /// `null` if no throughput samples have been observed yet.
  final double? ewmaThroughputKbps;

  /// Number of buffering stalls observed within the active stall window.
  final int recentStallCount;

  /// Continuous clean playback accumulated since the last stall or transition.
  final Duration cleanPlaybackDuration;

  /// Number of recent upgrade-then-stall oscillations (drives recovery backoff).
  final int oscillationCount;

  /// How many ladder tiers below [targetPreset] the monitor currently sits.
  final int downgradeSteps;

  /// Outcome of the most recent evaluation.
  final AdaptiveQualityDecision lastDecision;

  /// Whether streaming quality is currently stepped down below [targetPreset].
  bool get isDowngraded => effectivePreset != targetPreset;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdaptiveQualityState &&
          other.targetPreset == targetPreset &&
          other.effectivePreset == effectivePreset &&
          (other.ewmaStallScore - ewmaStallScore).abs() < 1e-6 &&
          other.ewmaThroughputKbps == ewmaThroughputKbps &&
          other.recentStallCount == recentStallCount &&
          other.cleanPlaybackDuration == cleanPlaybackDuration &&
          other.oscillationCount == oscillationCount &&
          other.downgradeSteps == downgradeSteps &&
          other.lastDecision == lastDecision;

  @override
  int get hashCode => Object.hash(
    targetPreset,
    effectivePreset,
    (ewmaStallScore * 1000).round(),
    ewmaThroughputKbps == null ? null : (ewmaThroughputKbps! * 10).round(),
    recentStallCount,
    cleanPlaybackDuration,
    oscillationCount,
    downgradeSteps,
    lastDecision,
  );

  @override
  String toString() =>
      'AdaptiveQualityState(target: ${targetPreset.id}, '
      'effective: ${effectivePreset.id}, '
      'stallScore: ${ewmaStallScore.toStringAsFixed(3)}, '
      'throughputKbps: ${ewmaThroughputKbps?.toStringAsFixed(1)}, '
      'clean: ${cleanPlaybackDuration.inSeconds}s, '
      'oscillations: $oscillationCount, decision: $lastDecision)';
}

/// Result returned when an event is fed into [AdaptiveQualityMonitor].
@immutable
class AdaptiveQualityTransition {
  const AdaptiveQualityTransition({
    required this.decision,
    required this.previousPreset,
    required this.nextPreset,
    required this.state,
  });

  final AdaptiveQualityDecision decision;
  final AudioQualityPreset previousPreset;
  final AudioQualityPreset nextPreset;
  final AdaptiveQualityState state;

  bool get changed =>
      decision != AdaptiveQualityDecision.unchanged &&
      previousPreset != nextPreset;
}

/// EWMA stall & throughput monitor with Schmitt-trigger hysteresis and
/// oscillation dampening (`#K-12`).
///
/// Downgrades streaming bitrate tier when repeated buffering stalls or
/// persistently insufficient throughput occur, and gradually recovers back up
/// toward [targetPreset] after sustained clean playback without oscillating.
class AdaptiveQualityMonitor {
  AdaptiveQualityMonitor({
    AudioQualityPreset targetPreset = AudioQualityPreset.max,
    this.config = const AdaptiveQualityConfig(),
    DateTime Function()? clock,
    this.onStateChanged,
  }) : _clock = clock ?? DateTime.now,
       _targetPreset = targetPreset,
       _effectivePreset = targetPreset {
    _state = _buildState(AdaptiveQualityDecision.unchanged);
  }

  final AdaptiveQualityConfig config;
  final DateTime Function() _clock;
  final void Function(AdaptiveQualityState state)? onStateChanged;

  AudioQualityPreset _targetPreset;
  AudioQualityPreset _effectivePreset;
  double _ewmaStallScore = 0.0;
  double? _ewmaThroughputKbps;
  final List<DateTime> _stallTimestamps = <DateTime>[];
  Duration _cleanPlaybackDuration = Duration.zero;
  int _oscillationCount = 0;
  int _consecutiveLowThroughputSamples = 0;
  DateTime? _lastTransitionAt;
  DateTime? _lastDowngradeAt;
  DateTime? _lastUpgradeAt;
  late AdaptiveQualityState _state;

  AdaptiveQualityState get state => _state;
  AudioQualityPreset get targetPreset => _targetPreset;
  AudioQualityPreset get effectivePreset => _effectivePreset;
  bool get isDowngraded => _effectivePreset != _targetPreset;

  /// Estimated required bitrate (kbps) for a given [AudioQualityPreset].
  static double estimatedBitrateKbps(AudioQualityPreset preset) =>
      switch (preset) {
        AudioQualityPreset.max => 900.0,
        AudioQualityPreset.mp3_320 => 320.0,
        AudioQualityPreset.opus192 => 192.0,
        AudioQualityPreset.mp3_192 => 192.0,
      };

  int _tierIndex(AudioQualityPreset preset) {
    final idx = config.tierLadder.indexOf(preset);
    return idx >= 0 ? idx : 0;
  }

  /// Required clean playback duration before the next upgrade attempt,
  /// exponentially backed off by [_oscillationCount].
  Duration get requiredRecoveryCleanDuration {
    final shift = _oscillationCount.clamp(0, 4);
    final scaledMs = config.baseRecoveryCleanDuration.inMilliseconds * (1 << shift);
    final maxMs = config.maxRecoveryCleanDuration.inMilliseconds;
    return Duration(milliseconds: scaledMs > maxMs ? maxMs : scaledMs);
  }

  /// Updates the user's configured ceiling preset.
  ///
  /// When [resetDowngrade] is `true` (e.g., explicit user quality selection),
  /// clears active downgrades and stall history. Otherwise clamps
  /// [effectivePreset] so it never exceeds [target].
  AdaptiveQualityTransition setTargetPreset(
    AudioQualityPreset target, {
    bool resetDowngrade = false,
  }) {
    final prev = _effectivePreset;
    _targetPreset = target;
    if (resetDowngrade) {
      _effectivePreset = target;
      _ewmaStallScore = 0.0;
      _stallTimestamps.clear();
      _cleanPlaybackDuration = Duration.zero;
      _oscillationCount = 0;
      _consecutiveLowThroughputSamples = 0;
      _lastTransitionAt = null;
      _lastDowngradeAt = null;
      _lastUpgradeAt = null;
    } else if (_tierIndex(_effectivePreset) < _tierIndex(_targetPreset)) {
      // Effective preset was higher than the new user target -> clamp down.
      _effectivePreset = _targetPreset;
    }
    return _finalize(
      decision: AdaptiveQualityDecision.unchanged,
      previousPreset: prev,
    );
  }

  /// Resets all adaptive state back to [targetPreset].
  void reset({AudioQualityPreset? targetPreset}) {
    setTargetPreset(targetPreset ?? _targetPreset, resetDowngrade: true);
  }

  /// Records a buffering stall event and evaluates whether to step down a tier.
  AdaptiveQualityTransition recordStall({Duration? stallDuration}) {
    final now = _clock();
    final prev = _effectivePreset;
    _pruneStallWindow(now);
    _stallTimestamps.add(now);
    _cleanPlaybackDuration = Duration.zero;
    _consecutiveLowThroughputSamples = 0;

    // Weight longer stalls slightly higher while keeping EWMA bounded in [0, 1].
    final sample = (stallDuration != null && stallDuration >= const Duration(seconds: 10))
        ? 1.0
        : 0.85;
    _ewmaStallScore =
        (config.stallAlpha * sample + (1.0 - config.stallAlpha) * _ewmaStallScore)
            .clamp(0.0, 1.0);

    final shouldDowngrade =
        _stallTimestamps.length >= config.stallsToDowngrade ||
        _ewmaStallScore >= config.downgradeScoreThreshold;

    if (shouldDowngrade && _canDowngrade(now)) {
      return _performDowngrade(now, prev);
    }

    return _finalize(
      decision: AdaptiveQualityDecision.unchanged,
      previousPreset: prev,
    );
  }

  /// Feeds a measured stream/network throughput sample in kbps.
  ///
  /// Persistently insufficient throughput below the active tier's required
  /// bitrate can also trigger a downgrade, and the EWMA throughput gates
  /// premature recovery upgrades.
  AdaptiveQualityTransition recordThroughputSample(double kbps) {
    if (!kbps.isFinite || kbps <= 0.0) {
      return AdaptiveQualityTransition(
        decision: AdaptiveQualityDecision.unchanged,
        previousPreset: _effectivePreset,
        nextPreset: _effectivePreset,
        state: _state,
      );
    }
    final now = _clock();
    final prev = _effectivePreset;
    _pruneStallWindow(now);

    if (_ewmaThroughputKbps == null) {
      _ewmaThroughputKbps = kbps;
    } else {
      _ewmaThroughputKbps =
          config.throughputAlpha * kbps +
          (1.0 - config.throughputAlpha) * _ewmaThroughputKbps!;
    }

    final currentRequired = estimatedBitrateKbps(_effectivePreset);
    if (_ewmaThroughputKbps! < currentRequired * 0.85) {
      _consecutiveLowThroughputSamples++;
      _ewmaStallScore =
          (config.stallAlpha * 0.5 + (1.0 - config.stallAlpha) * _ewmaStallScore)
              .clamp(0.0, 1.0);
    } else {
      _consecutiveLowThroughputSamples = 0;
    }

    if (_consecutiveLowThroughputSamples >=
            config.lowThroughputSamplesToDowngrade &&
        _canDowngrade(now)) {
      _consecutiveLowThroughputSamples = 0;
      return _performDowngrade(now, prev);
    }

    return _finalize(
      decision: AdaptiveQualityDecision.unchanged,
      previousPreset: prev,
    );
  }

  /// Advances clean playback time (playing without buffering) and evaluates
  /// whether to recover one tier back toward [targetPreset].
  AdaptiveQualityTransition recordCleanPlayback(Duration delta) {
    if (delta <= Duration.zero) {
      return AdaptiveQualityTransition(
        decision: AdaptiveQualityDecision.unchanged,
        previousPreset: _effectivePreset,
        nextPreset: _effectivePreset,
        state: _state,
      );
    }
    final now = _clock();
    final prev = _effectivePreset;
    _pruneStallWindow(now);

    _cleanPlaybackDuration += delta;

    // Exponential decay of stall pressure during clean playback.
    if (_ewmaStallScore > 0.0 && config.stallDecayTauSeconds > 0.0) {
      final dtSec = delta.inMilliseconds / 1000.0;
      _ewmaStallScore *= math.exp(-dtSec / config.stallDecayTauSeconds);
      if (_ewmaStallScore < 1e-4) {
        _ewmaStallScore = 0.0;
      }
    }

    // Sustained clean playback at an upgraded tier clears oscillation backoff.
    if (_oscillationCount > 0 &&
        _cleanPlaybackDuration >= config.baseRecoveryCleanDuration * 2) {
      _oscillationCount = 0;
    }

    if (_canUpgrade(now)) {
      final curIdx = _tierIndex(_effectivePreset);
      final targetIdx = _tierIndex(_targetPreset);
      if (curIdx > targetIdx) {
        final nextPreset = config.tierLadder[curIdx - 1];
        if (_hasThroughputHeadroomFor(nextPreset)) {
          _effectivePreset = nextPreset;
          _cleanPlaybackDuration = Duration.zero;
          _lastTransitionAt = now;
          _lastUpgradeAt = now;
          return _finalize(
            decision: AdaptiveQualityDecision.recovered,
            previousPreset: prev,
          );
        }
      }
    }

    return _finalize(
      decision: AdaptiveQualityDecision.unchanged,
      previousPreset: prev,
    );
  }

  bool _canDowngrade(DateTime now) {
    final curIdx = _tierIndex(_effectivePreset);
    if (curIdx >= config.tierLadder.length - 1) return false;
    final lastDown = _lastDowngradeAt;
    if (lastDown != null && now.difference(lastDown) < config.downgradeCooldown) {
      return false;
    }
    return true;
  }

  bool _canUpgrade(DateTime now) {
    final curIdx = _tierIndex(_effectivePreset);
    final targetIdx = _tierIndex(_targetPreset);
    if (curIdx <= targetIdx) return false;
    if (_ewmaStallScore > config.recoveryScoreThreshold) return false;
    if (_stallTimestamps.isNotEmpty) return false;
    if (_cleanPlaybackDuration < requiredRecoveryCleanDuration) return false;
    final lastTx = _lastTransitionAt;
    if (lastTx != null && now.difference(lastTx) < config.upgradeCooldown) {
      return false;
    }
    return true;
  }

  bool _hasThroughputHeadroomFor(AudioQualityPreset candidate) {
    final throughput = _ewmaThroughputKbps;
    if (throughput == null) return true;
    final required =
        estimatedBitrateKbps(candidate) * config.throughputHeadroomFactor;
    return throughput >= required;
  }

  AdaptiveQualityTransition _performDowngrade(
    DateTime now,
    AudioQualityPreset prev,
  ) {
    final curIdx = _tierIndex(_effectivePreset);
    final nextIdx = math.min(curIdx + 1, config.tierLadder.length - 1);
    _effectivePreset = config.tierLadder[nextIdx];

    // If we just recovered recently and stalled again, dampen oscillation.
    final lastUp = _lastUpgradeAt;
    if (lastUp != null && now.difference(lastUp) <= config.oscillationWindow) {
      _oscillationCount++;
    }

    _stallTimestamps.clear();
    _cleanPlaybackDuration = Duration.zero;
    // Give the newly stepped-down tier a fair evaluation while staying above
    // recoveryScoreThreshold so we never bounce back up immediately.
    _ewmaStallScore = math.min(
      _ewmaStallScore,
      config.downgradeScoreThreshold * 0.5,
    );
    _lastTransitionAt = now;
    _lastDowngradeAt = now;

    return _finalize(
      decision: AdaptiveQualityDecision.downgraded,
      previousPreset: prev,
    );
  }

  void _pruneStallWindow(DateTime now) {
    if (_stallTimestamps.isEmpty) return;
    final cutoff = now.subtract(config.stallWindow);
    _stallTimestamps.removeWhere((t) => t.isBefore(cutoff));
  }

  AdaptiveQualityState _buildState(AdaptiveQualityDecision decision) {
    final targetIdx = _tierIndex(_targetPreset);
    final effIdx = _tierIndex(_effectivePreset);
    return AdaptiveQualityState(
      targetPreset: _targetPreset,
      effectivePreset: _effectivePreset,
      ewmaStallScore: _ewmaStallScore,
      ewmaThroughputKbps: _ewmaThroughputKbps,
      recentStallCount: _stallTimestamps.length,
      cleanPlaybackDuration: _cleanPlaybackDuration,
      oscillationCount: _oscillationCount,
      downgradeSteps: math.max(0, effIdx - targetIdx),
      lastDecision: decision,
    );
  }

  AdaptiveQualityTransition _finalize({
    required AdaptiveQualityDecision decision,
    required AudioQualityPreset previousPreset,
  }) {
    final nextState = _buildState(decision);
    final changed = nextState != _state;
    _state = nextState;
    if (changed) {
      onStateChanged?.call(nextState);
    }
    return AdaptiveQualityTransition(
      decision: decision,
      previousPreset: previousPreset,
      nextPreset: _effectivePreset,
      state: nextState,
    );
  }
}
