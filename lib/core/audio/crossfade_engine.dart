import 'dart:math' as math;

const int kMinCrossfadeSeconds = 0;
const int kMaxCrossfadeSeconds = 12;

/// Pure equal-power/cosine crossfade volume envelope calculator.
///
/// Smoothly ramps volume down as playback approaches `duration - crossfadeDuration`
/// and ramps volume back up across `[0, crossfadeDuration]` after an automatic
/// crossfaded track transition.
///
/// When [crossfadeSeconds] is `0` (default), [computeMultiplier] always returns
/// `1.0` with zero overhead.
class CrossfadeEngine {
  CrossfadeEngine({int crossfadeSeconds = 0})
    : _crossfadeSeconds = clampCrossfadeSeconds(crossfadeSeconds);

  static const int _minTrackDurationMs = 1000;

  int _crossfadeSeconds;
  bool _fadingOut = false;
  bool _fadingIn = false;
  bool _awaitingTrackStart = false;
  double _currentMultiplier = 1.0;

  int get crossfadeSeconds => _crossfadeSeconds;
  bool get isEnabled => _crossfadeSeconds > 0;
  bool get isFadingOut => _fadingOut;
  bool get isFadingIn => _fadingIn;
  double get currentMultiplier => _currentMultiplier;

  static int clampCrossfadeSeconds(int seconds) =>
      seconds.clamp(kMinCrossfadeSeconds, kMaxCrossfadeSeconds);

  /// Equal-power cosine fade-out curve: `1.0` at `progress == 0.0`,
  /// `~0.707` at `progress == 0.5`, `0.0` at `progress == 1.0`.
  static double fadeOutCurve(double progress01) {
    final t = progress01.clamp(0.0, 1.0);
    return math.cos(t * math.pi * 0.5).clamp(0.0, 1.0);
  }

  /// Equal-power sine fade-in curve: `0.0` at `progress == 0.0`,
  /// `~0.707` at `progress == 0.5`, `1.0` at `progress == 1.0`.
  static double fadeInCurve(double progress01) {
    final t = progress01.clamp(0.0, 1.0);
    return math.sin(t * math.pi * 0.5).clamp(0.0, 1.0);
  }

  /// Computes the effective crossfade duration in milliseconds for a track
  /// of [duration], capped to half of [duration] and disabled for `< 1s` tracks.
  static int effectiveFadeMsFor(int crossfadeSeconds, Duration duration) {
    final clampedSeconds = clampCrossfadeSeconds(crossfadeSeconds);
    if (clampedSeconds <= 0) return 0;
    final durMs = duration.inMilliseconds;
    final requestedFadeMs = clampedSeconds * 1000;
    if (durMs <= 0) return requestedFadeMs;
    if (durMs < _minTrackDurationMs) return 0;
    return math.min(requestedFadeMs, durMs ~/ 2);
  }

  /// Equal-power gain pair `(outgoing, incoming)` for normalized dual-deck
  /// crossfade [progress01] (`0.0..1.0`).
  static ({double outgoing, double incoming}) computeDualDeckGains(
    double progress01,
  ) => (
    outgoing: fadeOutCurve(progress01),
    incoming: fadeInCurve(progress01),
  );

  /// Returns `true` when transitioning automatically between consecutive
  /// tracks of the same album so smart album crossfade can keep gapless
  /// playback intact.
  ///
  /// Requires:
  /// - [shuffled] is `false`,
  /// - [currentAlbumId] and [nextAlbumId] are non-empty and identical, and
  /// - sequential disc/track order: either same disc with
  ///   `currentTrackNumber > 0 && nextTrackNumber == currentTrackNumber + 1`,
  ///   or next disc (`nextDisc == currentDisc + 1`) with `nextTrackNumber == 1`.
  static bool isConsecutiveAlbumTransition({
    required String currentAlbumId,
    required String nextAlbumId,
    required int currentDiscNumber,
    required int nextDiscNumber,
    required int currentTrackNumber,
    required int nextTrackNumber,
    bool shuffled = false,
  }) {
    if (shuffled) return false;
    final curAlb = currentAlbumId.trim();
    final nxtAlb = nextAlbumId.trim();
    if (curAlb.isEmpty || curAlb != nxtAlb) return false;
    final curDisc = currentDiscNumber > 0 ? currentDiscNumber : 1;
    final nxtDisc = nextDiscNumber > 0 ? nextDiscNumber : 1;
    if (curDisc == nxtDisc) {
      return currentTrackNumber > 0 &&
          nextTrackNumber == currentTrackNumber + 1;
    }
    return nxtDisc == curDisc + 1 && nextTrackNumber == 1;
  }

  /// Updates the configured crossfade duration in seconds (`0..12`).
  ///
  /// Setting `0` immediately resets any active fade state and returns `1.0`.
  double setCrossfadeSeconds(int seconds) {
    _crossfadeSeconds = clampCrossfadeSeconds(seconds);
    if (_crossfadeSeconds == 0) {
      return reset();
    }
    return _currentMultiplier;
  }

  /// Computes the effective crossfade volume multiplier (`0.0..1.0`) for
  /// [position] within a track of [duration].
  ///
  /// Set [allowFadeOut] to `false` when there is no next track to transition
  /// into (e.g. final track with repeat off).
  double computeMultiplier({
    required Duration position,
    required Duration duration,
    bool allowFadeOut = true,
    bool isTrackStartConfirmed = false,
  }) {
    if (_crossfadeSeconds <= 0) {
      _fadingOut = false;
      _fadingIn = false;
      _awaitingTrackStart = false;
      _currentMultiplier = 1.0;
      return 1.0;
    }

    final posMs = position.inMilliseconds < 0 ? 0 : position.inMilliseconds;
    final durMs = duration.inMilliseconds;
    final requestedFadeMs = _crossfadeSeconds * 1000;

    // Effective fade window is capped to half of track duration so fade-in
    // and fade-out windows never overlap on short tracks.
    final int effectiveFadeMs;
    if (durMs > 0) {
      if (durMs < _minTrackDurationMs) {
        _fadingOut = false;
        _fadingIn = false;
        _awaitingTrackStart = false;
        _currentMultiplier = 1.0;
        return 1.0;
      }
      effectiveFadeMs = math.min(requestedFadeMs, durMs ~/ 2);
    } else {
      effectiveFadeMs = requestedFadeMs;
    }

    if (effectiveFadeMs <= 0) {
      _fadingOut = false;
      _fadingIn = false;
      _awaitingTrackStart = false;
      _currentMultiplier = 1.0;
      return 1.0;
    }

    // 1. Fade-in phase at the beginning of a track after a crossfaded transition.
    if (_fadingIn) {
      if (_awaitingTrackStart) {
        if (isTrackStartConfirmed || posMs < effectiveFadeMs) {
          _awaitingTrackStart = false;
        } else {
          // Stale near-end position tick from the previous track before the
          // new track's position resets to 0. Keep fade-in active at 0.0.
          _fadingOut = false;
          return _currentMultiplier;
        }
      }
      if (posMs >= effectiveFadeMs) {
        _fadingIn = false;
      } else {
        final progress = posMs / effectiveFadeMs;
        _fadingOut = false;
        _currentMultiplier = fadeInCurve(progress);
        return _currentMultiplier;
      }
    }

    // 2. Fade-out phase near the end of the track.
    if (allowFadeOut && durMs >= _minTrackDurationMs) {
      final fadeOutStartMs = durMs - effectiveFadeMs;
      if (posMs >= fadeOutStartMs) {
        _fadingOut = true;
        final progress = (posMs - fadeOutStartMs) / effectiveFadeMs;
        _currentMultiplier = fadeOutCurve(progress);
        return _currentMultiplier;
      }
    }

    _fadingOut = false;
    _currentMultiplier = 1.0;
    return 1.0;
  }

  /// Called when playback automatically advances to the next track.
  ///
  /// Begins a fade-in ramp whenever crossfade is enabled and [allowFadeIn] is
  /// `true` (even if the previous track ended slightly before the fade-out
  /// window due to duration metadata mismatch); otherwise resets to `1.0`.
  double onTrackAutoAdvanced({bool allowFadeIn = true}) {
    if (_crossfadeSeconds > 0 && allowFadeIn) {
      _fadingOut = false;
      _fadingIn = true;
      _awaitingTrackStart = true;
      _currentMultiplier = 0.0;
      return 0.0;
    }
    return reset();
  }

  /// Resets all fade state (used on manual seek, skip, stop, or disabling).
  double reset() {
    _fadingOut = false;
    _fadingIn = false;
    _awaitingTrackStart = false;
    _currentMultiplier = 1.0;
    return 1.0;
  }
}
