import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
  static final StreamController<String> _trayCommandController =
      StreamController<String>.broadcast();
  static final ValueNotifier<bool> miniPlayerModeNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> alwaysOnTopNotifier =
      ValueNotifier<bool>(false);
  static bool _handlerRegistered = false;

  static void _ensureHandlerRegistered() {
    if (_handlerRegistered || !isSupported) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onMaximizedChanged' && call.arguments is bool) {
        _maximizedController.add(call.arguments as bool);
      } else if (call.method == 'onTrayCommand' && call.arguments is String) {
        _trayCommandController.add(call.arguments as String);
      }
    });
  }

  /// Broadcast stream of native window maximized state changes
  /// (e.g. GTK `window-state-event` on Linux).
  static Stream<bool> get onMaximizedChanged {
    _ensureHandlerRegistered();
    return _maximizedController.stream;
  }

  /// Broadcast stream of native system tray menu commands
  /// (`'playPause'`, `'next'`, `'previous'`, `'quit'`).
  static Stream<String> get onTrayCommand {
    _ensureHandlerRegistered();
    return _trayCommandController.stream;
  }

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
}
