import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Native desktop window control bridge (`kikite/window` method channel).
///
/// Supports Linux (`linux/runner/my_application.cc`), Windows
/// (`windows/runner/flutter_window.cpp` / `win32_window.cpp`), and macOS
/// (`macos/Runner/MainFlutterWindow.swift`). All methods are
/// safe no-ops on unsupported platforms and in headless widget tests.
abstract final class DesktopWindow {
  static const MethodChannel _channel = MethodChannel('kikite/window');
  static final StreamController<bool> _maximizedController =
      StreamController<bool>.broadcast();
  static final StreamController<bool> _visibilityController =
      StreamController<bool>.broadcast();
  static final StreamController<String> _trayCommandController =
      StreamController<String>.broadcast();
  static final ValueNotifier<bool> miniPlayerModeNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> alwaysOnTopNotifier =
      ValueNotifier<bool>(false);
  /// Bottom system bar inset (logical px) reported by compositors that expose
  /// `denial_insets_v1` (e.g. Denial phone home pill). Always 0.0 on other
  /// compositors, fullscreen, and desktop layouts.
  static final ValueNotifier<double> systemBottomInsetNotifier =
      ValueNotifier<double>(0.0);
  static bool _handlerRegistered = false;

  static bool get _canUsePlatformChannel {
    if (!isSupported) return false;
    var hasBinding = true;
    assert(() {
      hasBinding = BindingBase.debugBindingType() != null;
      return true;
    }());
    return hasBinding;
  }

  static void _ensureHandlerRegistered() {
    if (_handlerRegistered || !_canUsePlatformChannel) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onMaximizedChanged' && call.arguments is bool) {
        _maximizedController.add(call.arguments as bool);
      } else if (call.method == 'onVisibilityChanged' &&
          call.arguments is bool) {
        _visibilityController.add(call.arguments as bool);
      } else if (call.method == 'onTrayCommand' && call.arguments is String) {
        _trayCommandController.add(call.arguments as String);
      } else if (call.method == 'onSystemInsetsChanged' &&
          call.arguments is num) {
        final next = (call.arguments as num).toDouble();
        systemBottomInsetNotifier.value =
            (next.isFinite && next > 0) ? next : 0.0;
      }
    });
  }

  /// Queries the native runner for the current bottom system inset (e.g.
  /// Denial phone home indicator via `denial_insets_v1`) and ensures live
  /// updates are listened to. Safe no-op on non-Linux platforms and tests.
  static Future<void> syncSystemBottomInset() async {
    _ensureHandlerRegistered();
    if (kIsWeb || !Platform.isLinux || !_canUsePlatformChannel) return;
    try {
      final raw = await _channel.invokeMethod<num>('getSystemBottomInset');
      if (raw != null) {
        final next = raw.toDouble();
        systemBottomInsetNotifier.value =
            (next.isFinite && next > 0) ? next : 0.0;
      }
    } on MissingPluginException {
      // Ignore in tests or runners without denial_insets_v1 support.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Broadcast stream of native window maximized state changes
  /// (e.g. GTK `window-state-event` on Linux).
  static Stream<bool> get onMaximizedChanged {
    _ensureHandlerRegistered();
    return _maximizedController.stream;
  }

  /// Broadcast stream of native window visibility changes (shown/hidden to tray).
  static Stream<bool> get onVisibilityChanged {
    _ensureHandlerRegistered();
    return _visibilityController.stream;
  }

  /// Broadcast stream of native system tray menu commands
  /// (`'playPause'`, `'next'`, `'previous'`, `'toggleFavorite'`, `'quit'`).
  static Stream<String> get onTrayCommand {
    _ensureHandlerRegistered();
    return _trayCommandController.stream;
  }

  /// Default target logical size for compact desktop Mini-Player mode.
  static const Size miniPlayerSize = Size(340, 480);

  /// Minimum logical size supported cleanly by [MiniPlayerSurface].
  static const Size miniPlayerMinSize = Size(300, 180);

  /// Whether compact always-on-top mini-player mode is currently active.
  static bool get isMiniPlayerMode => miniPlayerModeNotifier.value;

  /// Whether always-on-top mode is currently active.
  static bool get isAlwaysOnTop => alwaysOnTopNotifier.value;

  /// Whether native frameless/window controls are supported on this platform.
  static bool get isSupported =>
      !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  /// Raises and focuses the main application window.
  static Future<void> raise() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('raise');
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Toggles OS window decorations (frameless mode).
  ///
  /// Returns `true` when applied immediately (or on platforms that do not
  /// require a restart), and `false` when a restart is required to apply the
  /// new decoration style (e.g. Linux/Wayland).
  static Future<bool> setFrameless(bool enabled) async {
    if (!isSupported) return true;
    try {
      final applied = await _channel.invokeMethod<bool>(
        'setFrameless',
        enabled,
      );
      return applied ?? true;
    } on MissingPluginException {
      // Headless widget tests / platforms without native handler.
      return true;
    } on PlatformException {
      // Ignore native errors gracefully.
      return true;
    }
  }

  /// Toggles native desktop window transparency (translucent backing surface /
  /// compositor alpha channel).
  static Future<bool> setTransparent(bool enabled) async {
    if (!isSupported) return true;
    try {
      final applied = await _channel.invokeMethod<bool>(
        'setTransparent',
        enabled,
      );
      return applied ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Initiates an OS-managed window move drag from the current pointer position.
  static Future<void> startDrag() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('startDrag');
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Minimizes (iconifies) the main application window.
  static Future<void> minimize() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('minimize');
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Toggles between maximized and restored window states and returns the
  /// resulting maximized state.
  static Future<bool> toggleMaximize() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('toggleMaximize') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Returns whether the main application window is currently maximized.
  static Future<bool> isMaximized() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('isMaximized') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Requests the OS to close the main application window.
  static Future<void> close() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('close');
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Requests a clean process shutdown via the native runner (bypassing
  /// minimize-to-tray), falling back to `exit(0)` on platforms that do not
  /// implement the native `quit` method.
  static Future<void> quit() async {
    if (!isSupported) return;
    try {
      final handled = await _channel.invokeMethod<bool>('quit');
      if (handled == true) return;
    } on MissingPluginException {
      // Fall back below when runner does not handle `quit`.
    } on PlatformException {
      // Fall back below.
    }
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      exit(0);
    }
  }

  /// Sets native fullscreen state on desktop platforms.
  static Future<void> setFullscreen(bool enabled) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setFullscreen', enabled);
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Returns whether the main application window is currently fullscreen.
  static Future<bool> isFullscreen() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('isFullscreen') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Pins or unpins the main application window above normal windows.
  static Future<void> setAlwaysOnTop(bool enabled) async {
    alwaysOnTopNotifier.value = enabled;
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setAlwaysOnTop', enabled);
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Toggles always-on-top pinning and returns the resulting active state.
  static Future<bool> toggleAlwaysOnTop() async {
    final next = !alwaysOnTopNotifier.value;
    await setAlwaysOnTop(next);
    return next;
  }

  /// Toggles compact always-on-top Mini-Player mode (~340x480), restoring
  /// previous window bounds when exited.
  static Future<void> setMiniPlayerMode(bool enabled) async {
    miniPlayerModeNotifier.value = enabled;
    alwaysOnTopNotifier.value = enabled;
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setMiniPlayerMode', enabled);
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Toggles Mini-Player mode and returns the resulting active state.
  static Future<bool> toggleMiniPlayerMode() async {
    final next = !miniPlayerModeNotifier.value;
    await setMiniPlayerMode(next);
    return next;
  }

  /// Enables or disables native close-to-system-tray behavior and tray icon.
  static Future<void> setMinimizeToTray(bool enabled) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setMinimizeToTray', enabled);
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Suppresses or restores the native GTK tray icon on Linux when a D-Bus
  /// StatusNotifierItem tray is active, without disabling close-to-tray.
  static Future<void> setNativeTrayIconSuppressed(bool suppressed) async {
    if (!_canUsePlatformChannel) return;
    try {
      await _channel.invokeMethod<bool>(
        'setNativeTrayIconSuppressed',
        suppressed,
      );
    } on MissingPluginException {
      // Ignore in tests or platforms that do not need suppression.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }

  /// Toggles window visibility (hide if visible, show & raise if hidden) and
  /// returns the resulting visibility state.
  static Future<bool> toggleVisibility() async {
    if (!_canUsePlatformChannel) return true;
    try {
      return await _channel.invokeMethod<bool>('toggleVisibility') ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Returns whether the main application window is currently visible.
  static Future<bool> isVisible() async {
    if (!_canUsePlatformChannel) return true;
    try {
      return await _channel.invokeMethod<bool>('isVisible') ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Updates the native system tray tooltip and context-menu labels.
  static Future<void> updateTrayState({
    required String nowPlaying,
    required bool hasTrack,
    required bool playing,
    required bool isStarred,
  }) async {
    if (!_canUsePlatformChannel) return;
    try {
      await _channel.invokeMethod<bool>('updateTrayState', <String, Object>{
        'nowPlaying': nowPlaying,
        'hasTrack': hasTrack,
        'playing': playing,
        'isStarred': isStarred,
      });
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
    }
  }
}

/// Applies an additional bottom system inset (such as the Denial OS mobile
/// home pill reported by `denial_insets_v1`) to [mq]'s `padding` and
/// `viewPadding`, leaving `top`, `left`, `right`, and `viewInsets` untouched.
///
/// When `viewInsets.bottom` (e.g. an on-screen keyboard) overlaps the bottom
/// bar, `padding.bottom` shrinks accordingly while `viewPadding.bottom` keeps
/// reporting the full system inset, matching Flutter's standard [MediaQuery]
/// contract.
MediaQueryData applySystemBottomInset(
  MediaQueryData mq,
  double systemBottomInset,
) {
  if (!systemBottomInset.isFinite || systemBottomInset <= 0) {
    return mq;
  }
  final nextViewPaddingBottom = math.max(
    mq.viewPadding.bottom,
    systemBottomInset,
  );
  final nextPaddingBottom = math.max(
    mq.padding.bottom,
    math.max(0.0, nextViewPaddingBottom - mq.viewInsets.bottom),
  );
  if (nextViewPaddingBottom == mq.viewPadding.bottom &&
      nextPaddingBottom == mq.padding.bottom) {
    return mq;
  }
  return mq.copyWith(
    padding: mq.padding.copyWith(bottom: nextPaddingBottom),
    viewPadding: mq.viewPadding.copyWith(bottom: nextViewPaddingBottom),
  );
}
