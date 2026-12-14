import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';

/// No-op stub for the Web Media Session API on non-web platforms.
class WebMediaSessionBridge {
  WebMediaSessionBridge({
    required VoidCallback onPlay,
    required VoidCallback onPause,
    required VoidCallback onPrevious,
    required VoidCallback onNext,
    required ValueChanged<Duration> onSeekTo,
    required ValueChanged<Duration> onSeekBackward,
    required ValueChanged<Duration> onSeekForward,
  });

  void update({
    required Track? track,
    required bool playing,
    required Duration position,
    required Duration duration,
    required double playbackRate,
    String? coverArtUrl,
  }) {}

  void dispose() {}
}
