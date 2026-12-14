import 'package:flutter/foundation.dart';

/// Action emitted by [ScrobbleTracker.onProgress] or track start.
@immutable
class ScrobbleEvents {
  const ScrobbleEvents({this.sendPlayNow = false, this.sendSubmission = false});

  final bool sendPlayNow;
  final bool sendSubmission;
}

/// Pure scrobbling state machine: - Play-scrobble (`submission: false`) once playback actually starts.
class ScrobbleTracker {
  String _trackId = '';
  Duration _duration = Duration.zero;
  Duration _accumulated = Duration.zero;
  Duration _lastReportedPosition = Duration.zero;
  bool _playNowSent = false;
  bool _submissionSent = false;

  static const Duration maxThreshold = Duration(seconds: 240);
  static const Duration fallbackUnknownDurationThreshold = Duration(
    seconds: 30,
  );

  /// Returns true when [trackId] refers to a federated proxy track (`fed:...`)
  /// which does not exist on the local peer server and must not be scrobbled locally.
  static bool isFederatedTrackId(String trackId) => trackId.startsWith('fed:');

  /// Computes the submission threshold `min(duration / 2, 240s)`.
  static Duration thresholdFor(Duration duration) {
    if (duration <= Duration.zero) {
      return fallbackUnknownDurationThreshold;
    }
    final half = Duration(milliseconds: duration.inMilliseconds ~/ 2);
    return half < maxThreshold ? half : maxThreshold;
  }

  String get activeTrackId => _trackId;
  Duration get accumulatedPlayTime => _accumulated;
  bool get playNowSent => _playNowSent;
  bool get submissionSent => _submissionSent;

  /// Resets state for a new track instance (also call on repeat-one replay).
  void startTrack(String trackId, Duration duration) {
    _trackId = trackId;
    _duration = duration;
    _accumulated = Duration.zero;
    _lastReportedPosition = Duration.zero;
    _playNowSent = false;
    _submissionSent = false;
  }

  /// Updates track duration if metadata resolves slightly after stream open.
  void updateDuration(Duration duration) {
    if (duration > Duration.zero) {
      _duration = duration;
    }
  }

  void onSeek(Duration targetPosition) {
    _lastReportedPosition = targetPosition;
  }

  /// Advances state on position ticks.
  ScrobbleEvents onProgress({
    required bool playing,
    required Duration position,
    Duration? wallDelta,
  }) {
    if (_trackId.isEmpty || isFederatedTrackId(_trackId) || !playing) {
      _lastReportedPosition = position;
      return const ScrobbleEvents();
    }

    var sendNow = false;
    if (!_playNowSent) {
      _playNowSent = true;
      sendNow = true;
    }

    final delta = wallDelta ?? _inferStep(position);
    _lastReportedPosition = position;

    if (delta > Duration.zero && delta <= const Duration(seconds: 5)) {
      _accumulated += delta;
    }

    var submit = false;
    if (!_submissionSent && _accumulated >= thresholdFor(_duration)) {
      _submissionSent = true;
      submit = true;
    }

    return ScrobbleEvents(sendPlayNow: sendNow, sendSubmission: submit);
  }

  Duration _inferStep(Duration position) {
    final diff = position - _lastReportedPosition;
    if (diff <= Duration.zero || diff > const Duration(seconds: 3)) {
      return Duration.zero;
    }
    return diff;
  }
}
