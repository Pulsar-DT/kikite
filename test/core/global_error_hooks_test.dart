import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/logging/global_error_hooks.dart';

void main() {
  test('installGlobalErrorHooks records Flutter and platform errors', () {
    final recorded = <String>[];
    var prevFlutterCalled = false;
    var prevPlatformCalled = false;

    final origFlutter = FlutterError.onError;
    final origPlatform = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = origFlutter;
      PlatformDispatcher.instance.onError = origPlatform;
    });

    FlutterError.onError = (_) => prevFlutterCalled = true;
    PlatformDispatcher.instance.onError = (_, _) {
      prevPlatformCalled = true;
      return true;
    };

    final uninstall = installGlobalErrorHooks(recordError: recorded.add);
    addTearDown(uninstall);

    FlutterError.onError?.call(
      FlutterErrorDetails(
        exception: StateError('boom'),
        stack: StackTrace.current,
      ),
    );
    expect(prevFlutterCalled, isTrue);
    expect(recorded, hasLength(1));
    expect(recorded.single, contains('[flutter] Bad state: boom'));

    final handled = PlatformDispatcher.instance.onError?.call(
      ArgumentError('bad arg'),
      StackTrace.current,
    );
    expect(prevPlatformCalled, isTrue);
    expect(handled, isTrue);
    expect(recorded, hasLength(2));
    expect(recorded.last, contains('[platform] Invalid argument(s): bad arg'));
  });
}
