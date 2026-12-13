import 'dart:async';

import 'package:flutter/foundation.dart';

import 'app_logger.dart';

/// Records uncaught Flutter framework and platform dispatcher errors into [log]
/// while forwarding them to any previously registered handlers.
VoidCallback installGlobalErrorHooks({
  required FutureOr<void> Function(String message) recordError,
}) {
  final prevFlutterError = FlutterError.onError;
  final prevPlatformError = PlatformDispatcher.instance.onError;
  var recording = false;

  void safeRecord(String message) {
    if (recording) return;
    recording = true;
    try {
      final result = recordError(AppLogger.redactText(message));
      if (result is Future<void>) {
        unawaited(result.catchError((Object _) {}));
      }
    } finally {
      recording = false;
    }
  }

  FlutterError.onError = (FlutterErrorDetails details) {
    final stack = details.stack;
    final msg = stack == null
        ? '[flutter] ${details.exceptionAsString()}'
        : '[flutter] ${details.exceptionAsString()}\n$stack';
    safeRecord(msg);
    if (prevFlutterError != null) {
      prevFlutterError(details);
    } else {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    safeRecord('[platform] $error\n$stack');
    if (prevPlatformError != null) {
      return prevPlatformError(error, stack);
    }
    return false;
  };

  return () {
    FlutterError.onError = prevFlutterError;
    PlatformDispatcher.instance.onError = prevPlatformError;
  };
}

/// Convenience helper binding [installGlobalErrorHooks] directly to [logger].
VoidCallback attachLoggerErrorHooks(AppLogger logger) =>
    installGlobalErrorHooks(recordError: logger.error);
