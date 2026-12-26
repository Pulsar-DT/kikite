import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Active mode for the playback sleep timer.
enum SleepTimerMode { off, timed, endOfTrack, endOfAlbum }

/// Immutable snapshot of the sleep timer state exposed to UI and controllers.
@immutable
class SleepTimerState {
  const SleepTimerState({
    this.mode = SleepTimerMode.off,
    this.remaining,
    this.totalDuration,
    this.fadeMultiplier = 1.0,
  });

  const SleepTimerState.off()
    : mode = SleepTimerMode.off,
      remaining = null,
      totalDuration = null,
      fadeMultiplier = 1.0;

  const SleepTimerState.endOfTrack()
    : mode = SleepTimerMode.endOfTrack,
      remaining = null,
      totalDuration = null,
      fadeMultiplier = 1.0;

  const SleepTimerState.endOfAlbum()
    : mode = SleepTimerMode.endOfAlbum,
      remaining = null,
      totalDuration = null,
      fadeMultiplier = 1.0;

  final SleepTimerMode mode;
  final Duration? remaining;
  final Duration? totalDuration;
  final double fadeMultiplier;

  bool get isActive => mode != SleepTimerMode.off;
  bool get endOfTrack => mode == SleepTimerMode.endOfTrack;
  bool get endOfAlbum => mode == SleepTimerMode.endOfAlbum;
  bool get isTimed => mode == SleepTimerMode.timed;
  bool get isFading => isTimed && fadeMultiplier < 1.0;

  /// Human-readable countdown string, e.g. `"24:12"`, `"1:05:00"`,
  /// `"End of track"`, or `"End of album"`. Returns `""` when inactive.
  String get formattedRemaining {
    switch (mode) {
      case SleepTimerMode.off:
        return '';
      case SleepTimerMode.endOfTrack:
        return 'End of track';
      case SleepTimerMode.endOfAlbum:
        return 'End of album';
      case SleepTimerMode.timed:
        final rem = remaining;
        if (rem == null) return '';
        return formatSleepDuration(rem);
    }
  }

  SleepTimerState copyWith({
    SleepTimerMode? mode,
    Duration? remaining,
    bool clearRemaining = false,
    Duration? totalDuration,
    bool clearTotalDuration = false,
    double? fadeMultiplier,
  }) => SleepTimerState(
    mode: mode ?? this.mode,
    remaining: clearRemaining ? null : (remaining ?? this.remaining),
    totalDuration: clearTotalDuration
        ? null
        : (totalDuration ?? this.totalDuration),
    fadeMultiplier: fadeMultiplier ?? this.fadeMultiplier,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SleepTimerState &&
          other.mode == mode &&
          other.remaining == remaining &&
          other.totalDuration == totalDuration &&
          (other.fadeMultiplier - fadeMultiplier).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(
    mode,
    remaining,
    totalDuration,
    (fadeMultiplier * 1000).round(),
  );

  @override
  String toString() =>
      'SleepTimerState(mode: $mode, remaining: $remaining, '
      'fadeMultiplier: ${fadeMultiplier.toStringAsFixed(3)})';
}

/// Formats a remaining sleep duration as `m:ss` (e.g. `24:12`) or `h:mm:ss`
/// when 1 hour or longer.
String formatSleepDuration(Duration duration) {
  if (duration <= Duration.zero) return '0:00';
  // Round up partial seconds so a 15:00 timer displays 15:00 -> 14:59 ... 0:01.
  final totalSeconds = (duration.inMilliseconds + 999) ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final mins = (totalSeconds % 3600) ~/ 60;
  final secs = (totalSeconds % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    final minsPadded = mins.toString().padLeft(2, '0');
    return '$hours:$minsPadded:$secs';
  }
  return '$mins:$secs';
}

/// Manages timed sleep countdowns with a smooth equal-power fade-out window,
/// as well as end-of-track pause mode.
class SleepTimer {
  SleepTimer({
    this.fadeDuration = defaultFadeDuration,
    this.tickInterval = const Duration(milliseconds: 100),
    DateTime Function()? clock,
    this.onStateChanged,
    this.onFadeMultiplierChanged,
    this.onExpired,
  }) : _clock = clock ?? DateTime.now;

  static const Duration defaultFadeDuration = Duration(seconds: 5);

  /// Standard preset durations offered in the Sleep Timer UI.
  static const List<Duration> presets = [
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 45),
    Duration(minutes: 60),
  ];

  /// Quick extension increments offered in the Sleep Timer UI (`+5m`, `+15m`).
  static const List<Duration> quickExtensions = [
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  final Duration fadeDuration;
  final Duration tickInterval;
  final DateTime Function() _clock;
  final void Function(SleepTimerState state)? onStateChanged;
  final void Function(double multiplier)? onFadeMultiplierChanged;
  final FutureOr<void> Function()? onExpired;

  SleepTimerState _state = const SleepTimerState.off();
  SleepTimerState get state => _state;

  Timer? _ticker;
  DateTime? _endsAt;
  Duration? _totalDuration;
  int _lastEmittedDisplaySeconds = -1;
  double _lastEmittedFade = 1.0;
  bool _disposed = false;

  /// Pure equal-power sine/cosine fade-out curve over [fadeDuration].
  ///
  /// Returns `1.0` outside the fade window, smoothly ramps down to `0.0`
  /// during the final [fadeDuration] (capped to [totalDuration] if shorter),
  /// and returns `0.0` at or below [Duration.zero].
  static double computeFadeMultiplier({
    required Duration remaining,
    Duration fadeDuration = defaultFadeDuration,
    Duration? totalDuration,
  }) {
    if (remaining <= Duration.zero) return 0.0;
    if (fadeDuration <= Duration.zero) return 1.0;
    final effectiveFade =
        (totalDuration != null &&
            totalDuration > Duration.zero &&
            totalDuration < fadeDuration)
        ? totalDuration
        : fadeDuration;
    if (remaining >= effectiveFade) return 1.0;
    final progress = (remaining.inMilliseconds / effectiveFade.inMilliseconds)
        .clamp(0.0, 1.0);
    return math.sin(progress * math.pi * 0.5).clamp(0.0, 1.0);
  }

  /// Starts or replaces a timed countdown for [duration].
  ///
  /// Passing a non-positive duration cancels the timer.
  void startDuration(Duration duration) {
    if (_disposed) return;
    _ticker?.cancel();
    _ticker = null;
    if (duration <= Duration.zero) {
      cancel();
      return;
    }

    _totalDuration = duration;
    _endsAt = _clock().add(duration);
    final initialFade = computeFadeMultiplier(
      remaining: duration,
      fadeDuration: fadeDuration,
      totalDuration: duration,
    );
    _lastEmittedDisplaySeconds = (duration.inMilliseconds + 999) ~/ 1000;
    _emitFade(initialFade, force: true);
    _setState(
      SleepTimerState(
        mode: SleepTimerMode.timed,
        remaining: duration,
        totalDuration: duration,
        fadeMultiplier: initialFade,
      ),
    );

    _ticker = Timer.periodic(tickInterval, (_) => _onTick());
  }

  /// Extends an active timed countdown by [delta] (e.g. `+5m` or `+15m`),
  /// restoring fade multiplier if extending out of the fade window.
  ///
  /// When the timer is not currently in [SleepTimerMode.timed], starts a fresh
  /// countdown for [delta]. Non-positive deltas are ignored.
  void extend(Duration delta) {
    if (_disposed || delta <= Duration.zero) return;
    if (_state.mode != SleepTimerMode.timed || _endsAt == null) {
      startDuration(delta);
      return;
    }

    final now = _clock();
    final currentRemaining = _endsAt!.difference(now);
    final nextRemaining =
        (currentRemaining > Duration.zero ? currentRemaining : Duration.zero) +
        delta;
    final nextTotal = (_totalDuration ?? Duration.zero) + delta;

    _endsAt = now.add(nextRemaining);
    _totalDuration = nextTotal;

    final nextFade = computeFadeMultiplier(
      remaining: nextRemaining,
      fadeDuration: fadeDuration,
      totalDuration: nextTotal,
    );
    final displaySecs = (nextRemaining.inMilliseconds + 999) ~/ 1000;
    _lastEmittedDisplaySeconds = displaySecs;
    _emitFade(nextFade);
    _setState(
      SleepTimerState(
        mode: SleepTimerMode.timed,
        remaining: Duration(seconds: displaySecs),
        totalDuration: nextTotal,
        fadeMultiplier: nextFade,
      ),
    );
  }

  /// Switches to end-of-track mode (cancels any active countdown and restores
  /// fade multiplier to `1.0`).
  void setEndOfTrack() {
    if (_disposed) return;
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
    _totalDuration = null;
    _lastEmittedDisplaySeconds = -1;
    _emitFade(1.0);
    _setState(const SleepTimerState.endOfTrack());
  }

  /// Switches to end-of-album mode (cancels any active countdown and restores
  /// fade multiplier to `1.0`).
  void setEndOfAlbum() {
    if (_disposed) return;
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
    _totalDuration = null;
    _lastEmittedDisplaySeconds = -1;
    _emitFade(1.0);
    _setState(const SleepTimerState.endOfAlbum());
  }

  /// Cancels any active sleep timer and immediately restores fade multiplier
  /// to `1.0`.
  void cancel() {
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
    _totalDuration = null;
    _lastEmittedDisplaySeconds = -1;
    _emitFade(1.0);
    if (_state.isActive || _state.fadeMultiplier != 1.0) {
      _setState(const SleepTimerState.off());
    }
  }

  /// Called by the owner when the active track completes in [SleepTimerMode.endOfTrack].
  /// Returns `true` if end-of-track sleep was active and consumed.
  bool consumeEndOfTrack() {
    if (_state.mode != SleepTimerMode.endOfTrack) return false;
    cancel();
    return true;
  }

  /// Called by the owner when the active album finishes in [SleepTimerMode.endOfAlbum].
  /// Returns `true` if end-of-album sleep was active and consumed.
  bool consumeEndOfAlbum() {
    if (_state.mode != SleepTimerMode.endOfAlbum) return false;
    cancel();
    return true;
  }

  void _onTick() {
    if (_disposed || _state.mode != SleepTimerMode.timed || _endsAt == null) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }

    final remaining = _endsAt!.difference(_clock());
    if (remaining <= Duration.zero) {
      _ticker?.cancel();
      _ticker = null;
      _endsAt = null;
      _totalDuration = null;
      _lastEmittedDisplaySeconds = -1;
      _emitFade(0.0, force: true);
      _setState(const SleepTimerState.off());
      final expired = onExpired;
      if (expired != null) {
        final res = expired();
        if (res is Future<void>) {
          unawaited(res);
        }
      }
      return;
    }

    final fade = computeFadeMultiplier(
      remaining: remaining,
      fadeDuration: fadeDuration,
      totalDuration: _totalDuration,
    );
    final displaySecs = (remaining.inMilliseconds + 999) ~/ 1000;
    final fadeChanged = (fade - _lastEmittedFade).abs() >= 0.01;

    if (fadeChanged) {
      _emitFade(fade);
    }

    if (displaySecs != _lastEmittedDisplaySeconds || fadeChanged) {
      _lastEmittedDisplaySeconds = displaySecs;
      _setState(
        SleepTimerState(
          mode: SleepTimerMode.timed,
          remaining: Duration(seconds: displaySecs),
          totalDuration: _totalDuration,
          fadeMultiplier: fade,
        ),
      );
    }
  }

  void _emitFade(double multiplier, {bool force = false}) {
    final clamped = multiplier.isFinite ? multiplier.clamp(0.0, 1.0) : 1.0;
    if (!force && (clamped - _lastEmittedFade).abs() < 1e-6) return;
    _lastEmittedFade = clamped;
    onFadeMultiplierChanged?.call(clamped);
  }

  void _setState(SleepTimerState next) {
    if (_disposed) return;
    _state = next;
    onStateChanged?.call(next);
  }

  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
  }
}
