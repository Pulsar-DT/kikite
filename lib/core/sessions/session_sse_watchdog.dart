import 'dart:async';

/// Default inactivity window before an open SSE stream is treated as stalled.
const Duration kDefaultSseInactivityTimeout = Duration(seconds: 45);

/// Reusable inactivity watchdog timer for SSE transports.
///
/// Resets on every received frame/event and invokes [onTimeout] once if no
/// activity arrives within [timeout].
class SseInactivityWatchdog {
  SseInactivityWatchdog({
    required this.timeout,
    required this.onTimeout,
  });

  final Duration? timeout;
  final void Function(TimeoutException error) onTimeout;

  Timer? _timer;
  bool _disposed = false;

  bool get isActive => _timer?.isActive ?? false;

  /// Arms or resets the inactivity deadline.
  void reset() {
    _timer?.cancel();
    _timer = null;
    final dur = timeout;
    if (_disposed || dur == null || dur <= Duration.zero) {
      return;
    }
    _timer = Timer(dur, () {
      _timer = null;
      if (_disposed) return;
      onTimeout(
        TimeoutException(
          'SSE stream inactive for ${dur.inSeconds}s',
          dur,
        ),
      );
    });
  }

  /// Cancels any pending timer without permanently disposing the watchdog.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Permanently cancels and disables the watchdog.
  void dispose() {
    _disposed = true;
    cancel();
  }
}
