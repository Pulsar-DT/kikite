import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';

/// Bridges browser `navigator.mediaSession` metadata, playback state,
/// position state, and hardware/OS media keys on Web (JS & Wasm compatible).
class WebMediaSessionBridge {
  WebMediaSessionBridge({
    required this.onPlay,
    required this.onPause,
    required this.onPrevious,
    required this.onNext,
    required this.onSeekTo,
    required this.onSeekBackward,
    required this.onSeekForward,
  }) {
    _registerHandlers();
  }

  static const List<String> _actions = [
    'play',
    'pause',
    'previoustrack',
    'nexttrack',
    'seekto',
    'seekbackward',
    'seekforward',
  ];

  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<Duration> onSeekBackward;
  final ValueChanged<Duration> onSeekForward;

  bool _disposed = false;
  String? _lastMetaKey;
  String? _lastPlaybackState;
  Duration? _lastReportedPos;
  Duration? _lastReportedDur;
  double? _lastReportedRate;

  JSObject? get _mediaSession {
    final nav = globalContext['navigator'];
    if (nav == null || !nav.isA<JSObject>()) return null;
    final ms = (nav as JSObject)['mediaSession'];
    if (ms == null || !ms.isA<JSObject>()) return null;
    return ms as JSObject;
  }

  void _setHandler(JSObject ms, String action, JSFunction? handler) {
    try {
      ms.callMethod<JSAny?>('setActionHandler'.toJS, action.toJS, handler);
    } catch (_) {
      // Some browsers reject specific MediaSession actions (e.g. seekto).
    }
  }

  void _registerHandlers() {
    final ms = _mediaSession;
    if (ms == null) return;

    _setHandler(ms, 'play', ((JSAny? _) {
      if (!_disposed) onPlay();
    }).toJS);

    _setHandler(ms, 'pause', ((JSAny? _) {
      if (!_disposed) onPause();
    }).toJS);

    _setHandler(ms, 'previoustrack', ((JSAny? _) {
      if (!_disposed) onPrevious();
    }).toJS);

    _setHandler(ms, 'nexttrack', ((JSAny? _) {
      if (!_disposed) onNext();
    }).toJS);

    _setHandler(ms, 'seekto', ((JSAny? details) {
      if (_disposed || details == null || !details.isA<JSObject>()) return;
      final seekTime = (details as JSObject)['seekTime'];
      if (seekTime != null && seekTime.isA<JSNumber>()) {
        final sec = (seekTime as JSNumber).toDartDouble;
        if (sec.isFinite && sec >= 0) {
          onSeekTo(Duration(milliseconds: (sec * 1000).round()));
        }
      }
    }).toJS);

    _setHandler(ms, 'seekbackward', ((JSAny? details) {
      if (_disposed) return;
      onSeekBackward(_extractSeekOffset(details));
    }).toJS);

    _setHandler(ms, 'seekforward', ((JSAny? details) {
      if (_disposed) return;
      onSeekForward(_extractSeekOffset(details));
    }).toJS);
  }

  static Duration _extractSeekOffset(JSAny? details) {
    const defaultOffset = Duration(seconds: 10);
    if (details == null || !details.isA<JSObject>()) return defaultOffset;
    final raw = (details as JSObject)['seekOffset'];
    if (raw != null && raw.isA<JSNumber>()) {
      final sec = (raw as JSNumber).toDartDouble;
      if (sec.isFinite && sec > 0) {
        return Duration(milliseconds: (sec * 1000).round());
      }
    }
    return defaultOffset;
  }

  void update({
    required Track? track,
    required bool playing,
    required Duration position,
    required Duration duration,
    required double playbackRate,
    String? coverArtUrl,
  }) {
    if (_disposed) return;
    final ms = _mediaSession;
    if (ms == null) return;

    final nextState = track == null
        ? 'none'
        : (playing ? 'playing' : 'paused');
    final stateChanged = nextState != _lastPlaybackState;
    if (stateChanged) {
      _lastPlaybackState = nextState;
      try {
        ms['playbackState'] = nextState.toJS;
      } catch (_) {}
    }

    if (track == null) {
      if (_lastMetaKey != null) {
        _lastMetaKey = null;
        _lastReportedPos = null;
        _lastReportedDur = null;
        _lastReportedRate = null;
        try {
          ms['metadata'] = null;
        } catch (_) {}
      }
      return;
    }

    final artist = track.formattedArtist.trim().isNotEmpty
        ? track.formattedArtist.trim()
        : track.artist.trim();
    final art = (coverArtUrl ?? '').trim();
    final metaKey = '${track.id}\u0000${track.title}\u0000$artist\u0000${track.album}\u0000$art';
    final metaChanged = metaKey != _lastMetaKey;
    if (metaChanged) {
      _lastMetaKey = metaKey;
      try {
        final ctor = globalContext['MediaMetadata'];
        if (ctor != null && ctor.isA<JSFunction>()) {
          final init = JSObject();
          init['title'] = track.title.toJS;
          init['artist'] = artist.toJS;
          init['album'] = track.album.toJS;
          if (art.isNotEmpty) {
            final artObj = JSObject();
            artObj['src'] = art.toJS;
            artObj['sizes'] = '512x512'.toJS;
            artObj['type'] = 'image/jpeg'.toJS;
            init['artwork'] = <JSObject>[artObj].toJS;
          }
          ms['metadata'] = (ctor as JSFunction).callAsConstructor<JSObject>(init);
        }
      } catch (_) {}
    }

    if (duration > Duration.zero) {
      final safeRate =
          (playbackRate.isFinite && playbackRate > 0) ? playbackRate : 1.0;
      final posDelta = _lastReportedPos == null
          ? const Duration(seconds: 99)
          : (position - _lastReportedPos!).abs();
      final shouldUpdatePos =
          metaChanged ||
          stateChanged ||
          duration != _lastReportedDur ||
          safeRate != _lastReportedRate ||
          posDelta >= const Duration(seconds: 1);
      if (shouldUpdatePos) {
        _lastReportedPos = position;
        _lastReportedDur = duration;
        _lastReportedRate = safeRate;
        final clampedMs = position.inMilliseconds.clamp(
          0,
          duration.inMilliseconds,
        );
        try {
          final posState = JSObject();
          posState['duration'] = (duration.inMilliseconds / 1000.0).toJS;
          posState['position'] = (clampedMs / 1000.0).toJS;
          posState['playbackRate'] = safeRate.toJS;
          ms.callMethod<JSAny?>('setPositionState'.toJS, posState);
        } catch (_) {}
      }
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final ms = _mediaSession;
    if (ms == null) return;
    for (final action in _actions) {
      _setHandler(ms, action, null);
    }
    try {
      ms['playbackState'] = 'none'.toJS;
      ms['metadata'] = null;
    } catch (_) {}
  }
}
