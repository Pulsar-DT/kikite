import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kikite/core/logging/app_logger.dart';

import 'wake_lock_windows_stub.dart'
    if (dart.library.ffi) 'wake_lock_windows.dart';

void _logWakeLockDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[wake-lock] $message'));
  }
}

typedef WakeLockProcessStarter =
    Future<Process> Function(String executable, List<String> arguments);

typedef WindowsWakeLockSetter = bool Function(bool active);

/// Keeps the desktop awake during active playback.
class DesktopWakeLockService {
  DesktopWakeLockService({
    WakeLockProcessStarter? processStarter,
    WindowsWakeLockSetter? windowsWakeLockSetter,
    this.isLinuxOverride,
    this.isMacOsOverride,
    this.isWindowsOverride,
  }) : _startProcess = processStarter ?? Process.start,
       _setWindowsWakeLock = windowsWakeLockSetter ?? setWindowsWakeLock;

  final WakeLockProcessStarter _startProcess;
  final WindowsWakeLockSetter _setWindowsWakeLock;
  final bool? isLinuxOverride;
  final bool? isMacOsOverride;
  final bool? isWindowsOverride;

  Process? _inhibitProcess;
  bool _windowsActive = false;
  bool _desiredActive = false;
  bool _transitioning = false;

  bool get isSupported {
    if (kIsWeb) return false;
    return _isLinux || _isMacOs || _isWindows;
  }

  bool get isActive => _isWindows ? _windowsActive : _inhibitProcess != null;

  bool get _isLinux =>
      !kIsWeb && (isLinuxOverride ?? Platform.isLinux);

  bool get _isMacOs =>
      !kIsWeb && (isMacOsOverride ?? Platform.isMacOS);

  bool get _isWindows =>
      !kIsWeb && (isWindowsOverride ?? Platform.isWindows);

  /// Updates the wake-lock state idempotently for the requested [active] flag.
  Future<void> setActive(bool active) async {
    if (!isSupported) return;
    _desiredActive = active;
    if (_isWindows) {
      if (_desiredActive == _windowsActive) return;
      try {
        final ok = _setWindowsWakeLock(_desiredActive);
        if (_desiredActive) {
          _windowsActive = ok;
          if (!ok) {
            _logWakeLockDebug('SetThreadExecutionState failed to acquire wake lock');
          }
        } else {
          _windowsActive = false;
        }
      } catch (e) {
        _logWakeLockDebug('Windows wake lock transition failed: $e');
        if (!_desiredActive) {
          _windowsActive = false;
        }
      }
      return;
    }
    if (_transitioning) return;
    _transitioning = true;
    try {
      while ((_desiredActive && _inhibitProcess == null) ||
          (!_desiredActive && _inhibitProcess != null)) {
        if (_desiredActive) {
          await _acquire();
          // If acquiring failed, stop retrying to avoid a busy loop.
          if (_inhibitProcess == null) break;
        } else {
          await _release();
        }
      }
    } finally {
      _transitioning = false;
    }
  }

  Future<void> _acquire() async {
    final (String executable, List<String> args) = _isLinux
        ? (
            'systemd-inhibit',
            <String>[
              '--what=sleep',
              '--who=Kikite',
              '--why=Playing music',
              'sh',
              '-c',
              'while kill -0 "\$1" 2>/dev/null; do sleep 2; done',
              '_',
              '$pid',
            ],
          )
        : (
            'caffeinate',
            <String>['-i', '-w', '$pid'],
          );

    try {
      final proc = await _startProcess(executable, args);
      if (!_desiredActive) {
        proc.kill(ProcessSignal.sigterm);
        return;
      }
      _inhibitProcess = proc;
      unawaited(
        proc.exitCode.then((_) {
          if (identical(_inhibitProcess, proc)) {
            _inhibitProcess = null;
          }
        }),
      );
    } catch (e) {
      // Host environment may lack systemd-inhibit/caffeinate (containers/CI).
      _logWakeLockDebug('Failed to start wake-lock process ($executable): $e');
      _inhibitProcess = null;
    }
  }

  Future<void> _release() async {
    if (_windowsActive) {
      _windowsActive = false;
      try {
        _setWindowsWakeLock(false);
      } catch (e) {
        _logWakeLockDebug('Ignoring error releasing Windows wake lock: $e');
      }
    }
    final proc = _inhibitProcess;
    _inhibitProcess = null;
    if (proc == null) return;
    try {
      proc.kill(ProcessSignal.sigterm);
    } catch (e) {
      _logWakeLockDebug('Ignoring error terminating wake-lock process: $e');
    }
  }

  /// Releases any held sleep inhibitor process.
  Future<void> dispose() async {
    _desiredActive = false;
    await _release();
  }
}
