import 'dart:async';

/// Lightweight debounced broadcast bus that notifies active
/// [StaleWhileRevalidateNotifier] instances when connectivity transitions
/// from `offline -> online`.
///
/// Listeners register via [register] and receive an unsubscribe callback that
/// MUST be invoked on dispose to prevent memory leaks.
class SwrReconnectBus {
  SwrReconnectBus({
    this.debounceDuration = const Duration(milliseconds: 750),
    bool initialOffline = false,
  }) : _currentlyOffline = initialOffline,
       _pendingReconnect = initialOffline;

  /// Debounce window applied after transitioning from offline to online so
  /// rapid connectivity flapping only triggers a single revalidation wave.
  final Duration debounceDuration;

  final Set<void Function()> _listeners = <void Function()>{};
  bool _currentlyOffline;
  bool _pendingReconnect;
  Timer? _debounceTimer;
  bool _disposed = false;

  /// Number of currently registered active listeners (useful for diagnostics
  /// and leak-free disposal tests).
  int get listenerCount => _listeners.length;

  /// Whether the bus currently considers connectivity offline.
  bool get isOffline => _currentlyOffline;

  /// Whether this bus has been disposed.
  bool get isDisposed => _disposed;

  /// Registers [listener] to be invoked when connectivity recovers from
  /// offline to online. Returns an idempotent unsubscribe callback.
  void Function() register(void Function() listener) {
    if (_disposed) {
      return () {};
    }
    _listeners.add(listener);
    var removed = false;
    return () {
      if (removed) return;
      removed = true;
      _listeners.remove(listener);
    };
  }

  /// Updates the current connectivity state.
  ///
  /// - Transitioning to offline (`isOffline: true`) cancels any pending
  ///   debounced reconnect notification and arms a reconnect on next recovery.
  /// - Transitioning from offline to online (`isOffline: false`) schedules a
  ///   debounced notification to all registered listeners.
  void updateConnectivity({required bool isOffline}) {
    if (_disposed) return;

    if (isOffline) {
      _currentlyOffline = true;
      _pendingReconnect = true;
      _debounceTimer?.cancel();
      _debounceTimer = null;
      return;
    }

    final wasCurrentlyOffline = _currentlyOffline;
    _currentlyOffline = false;
    if (!_pendingReconnect) return;

    // If a debounce timer is already running and we did not flap offline in the
    // meantime, let the existing timer complete rather than extending it.
    if (_debounceTimer != null && !wasCurrentlyOffline) return;

    _debounceTimer?.cancel();
    if (debounceDuration <= Duration.zero) {
      _pendingReconnect = false;
      _notifyListeners();
    } else {
      _debounceTimer = Timer(debounceDuration, () {
        _debounceTimer = null;
        if (_disposed || _currentlyOffline) return;
        _pendingReconnect = false;
        _notifyListeners();
      });
    }
  }

  void _notifyListeners() {
    if (_disposed || _listeners.isEmpty) return;
    final snapshot = List<void Function()>.of(_listeners);
    for (final listener in snapshot) {
      if (_disposed) break;
      if (!_listeners.contains(listener)) continue;
      listener();
    }
  }

  /// Cancels any pending debounce timer and clears all listeners.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _listeners.clear();
  }
}
