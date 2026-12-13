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

  /// Whether native frameless/window controls are supported on this platform.
  static bool get isSupported =>
      !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  /// Toggles OS window decorations (frameless mode).
  static Future<void> setFrameless(bool enabled) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setFrameless', enabled);
    } on MissingPluginException {
      // Headless widget tests / platforms without native handler.
    } on PlatformException {
      // Ignore native errors gracefully.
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

  /// Toggles between maximized and restored window states.
  static Future<void> toggleMaximize() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('toggleMaximize');
    } on MissingPluginException {
      // Ignore in tests.
    } on PlatformException {
      // Ignore native errors gracefully.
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
}
