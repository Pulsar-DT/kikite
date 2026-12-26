import 'dart:async';

import 'package:flutter/widgets.dart';

/// Coarse power mode derived from Flutter's [AppLifecycleState].
enum BackgroundPowerMode {
  /// App is visible and actively focused (`AppLifecycleState.resumed`).
  foreground,

  /// App is unfocused or transitioning (`AppLifecycleState.inactive`), e.g.
  /// desktop window blur while still visible on screen.
  inactive,

  /// App is hidden, minimized, paused, or detached (`hidden`, `paused`,
  /// `detached`). Non-essential polling and visualizers should suspend while
  /// active audio playback continues uninterrupted.
  background,
}

/// Tracks [AppLifecycleState] transitions so services (visualizers, periodic
/// health/status pollers, queue sync) can enter low-power mode when the app is
/// backgrounded and resume seamlessly when returning to the foreground.
class AppPowerLifecycle extends ChangeNotifier {
  AppPowerLifecycle({AppLifecycleState initialState = AppLifecycleState.resumed})
    : _state = initialState;

  /// Process-wide lifecycle notifier driven by `KikiteApp`'s
  /// `AppLifecycleListener`.
  static final AppPowerLifecycle instance = AppPowerLifecycle();

  AppLifecycleState _state;

  /// Latest reported [AppLifecycleState].
  AppLifecycleState get state => _state;

  /// Coarse power mode corresponding to [state].
  BackgroundPowerMode get powerMode => switch (_state) {
    AppLifecycleState.resumed => BackgroundPowerMode.foreground,
    AppLifecycleState.inactive => BackgroundPowerMode.inactive,
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => BackgroundPowerMode.background,
  };

  /// Whether the app is currently in the foreground (`resumed`).
  bool get isForeground => _state == AppLifecycleState.resumed;

  /// Whether the app is currently `inactive` (unfocused / transitioning).
  bool get isInactive => _state == AppLifecycleState.inactive;

  /// Whether the app is backgrounded (`paused`, `hidden`, or `detached`).
  bool get isBackgrounded => powerMode == BackgroundPowerMode.background;

  /// Updates the current [AppLifecycleState] and notifies listeners when the
  /// state actually changes.
  void updateState(AppLifecycleState next) {
    if (_state == next) return;
    _state = next;
    notifyListeners();
  }

  /// Resets the lifecycle state back to [state] for unit tests.
  @visibleForTesting
  void resetForTesting({AppLifecycleState state = AppLifecycleState.resumed}) {
    if (_state == state) return;
    _state = state;
    notifyListeners();
  }
}

/// Periodic timer wrapper that automatically pauses (or relaxes to a slower
/// [backgroundInterval]) while [AppPowerLifecycle.isBackgrounded] is `true`,
/// and resumes seamlessly when returning to the foreground.
class LifecycleAwarePeriodicTimer {
  LifecycleAwarePeriodicTimer({
    required this.foregroundInterval,
    required this.onTick,
    this.backgroundInterval,
    this.fireOnResume = false,
    AppPowerLifecycle? lifecycle,
  }) : _lifecycle = lifecycle ?? AppPowerLifecycle.instance;

  /// Cadence while in foreground/inactive states.
  final Duration foregroundInterval;

  /// Optional relaxed cadence while backgrounded. When `null`, the timer is
  /// completely paused while backgrounded (zero background wakeups).
  final Duration? backgroundInterval;

  /// If `true`, triggers [onTick] once immediately upon returning from a
  /// backgrounded state before restarting the foreground periodic timer.
  final bool fireOnResume;

  /// Callback invoked on each periodic tick (and optionally on resume).
  final void Function() onTick;
  final AppPowerLifecycle _lifecycle;

  Timer? _timer;
  Duration? _currentInterval;
  bool _active = false;
  bool _wasBackgrounded = false;
  bool _listening = false;

  /// Whether [start] has been called and [cancel] has not.
  bool get isActive => _active;

  /// Whether an underlying [Timer] is currently scheduled.
  bool get isRunning => _timer != null;

  /// Whether this timer is logically active but suspended due to background
  /// power mode.
  bool get isPausedForBackground =>
      _active && _lifecycle.isBackgrounded && backgroundInterval == null;

  /// Active timer interval, or `null` when stopped/paused.
  Duration? get currentInterval => _currentInterval;

  /// Starts the timer and begins observing [AppPowerLifecycle] changes.
  void start() {
    if (_active) return;
    _active = true;
    _wasBackgrounded = _lifecycle.isBackgrounded;
    if (!_listening) {
      _lifecycle.addListener(_handleLifecycleChanged);
      _listening = true;
    }
    _reschedule();
  }

  /// Stops the timer and detaches from [AppPowerLifecycle].
  void cancel() {
    _active = false;
    _timer?.cancel();
    _timer = null;
    _currentInterval = null;
    if (_listening) {
      _lifecycle.removeListener(_handleLifecycleChanged);
      _listening = false;
    }
  }

  /// Alias for [cancel].
  void dispose() => cancel();

  void _handleLifecycleChanged() {
    if (!_active) return;
    final nowBackgrounded = _lifecycle.isBackgrounded;
    final resumedFromBackground = _wasBackgrounded && !nowBackgrounded;
    _wasBackgrounded = nowBackgrounded;
    _reschedule();
    if (resumedFromBackground && fireOnResume && _active) {
      onTick();
    }
  }

  void _reschedule() {
    if (!_active) return;
    final Duration? desired = _lifecycle.isBackgrounded
        ? backgroundInterval
        : foregroundInterval;
    if (desired == _currentInterval && (_timer != null || desired == null)) {
      return;
    }
    _timer?.cancel();
    _timer = null;
    _currentInterval = desired;
    if (desired != null) {
      _timer = Timer.periodic(desired, (_) {
        if (_active) {
          onTick();
        }
      });
    }
  }
}
