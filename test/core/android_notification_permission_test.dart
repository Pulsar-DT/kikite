import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/audio/mobile_audio_player_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.pulsar.kikite/notifications');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    MobileAudioPlayerService.resetNotificationPermissionCacheForTest();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('returns true without invoking channel on non-Android', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });

    final granted =
        await MobileAudioPlayerService.ensureAndroidNotificationPermission(
          isAndroidOverride: false,
        );
    expect(granted, isTrue);
    expect(calls, isEmpty);
  });

  test('caches granted result and avoids duplicate platform calls', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });

    final first =
        await MobileAudioPlayerService.ensureAndroidNotificationPermission(
          isAndroidOverride: true,
        );
    final second =
        await MobileAudioPlayerService.ensureAndroidNotificationPermission(
          isAndroidOverride: true,
        );

    expect(first, isTrue);
    expect(second, isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'ensureNotificationPermission');
    expect(calls.single.arguments, {'force': false});
  });

  test(
    'does not re-prompt after denial unless force is true, then caches grant',
    () async {
      var nextResult = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return nextResult;
          });

      final first =
          await MobileAudioPlayerService.ensureAndroidNotificationPermission(
            isAndroidOverride: true,
          );
      final second =
          await MobileAudioPlayerService.ensureAndroidNotificationPermission(
            isAndroidOverride: true,
          );
      expect(first, isFalse);
      expect(second, isFalse);
      expect(calls, hasLength(1));

      nextResult = true;
      final forced =
          await MobileAudioPlayerService.ensureAndroidNotificationPermission(
            force: true,
            isAndroidOverride: true,
          );
      expect(forced, isTrue);
      expect(calls, hasLength(2));
      expect(calls[1].arguments, {'force': true});

      final afterGrant =
          await MobileAudioPlayerService.ensureAndroidNotificationPermission(
            isAndroidOverride: true,
          );
      expect(afterGrant, isTrue);
      expect(calls, hasLength(2));
    },
  );

  test('coalesces concurrent in-flight permission checks', () async {
    final completer = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) {
          calls.add(call);
          return completer.future;
        });

    final f1 = MobileAudioPlayerService.ensureAndroidNotificationPermission(
      isAndroidOverride: true,
    );
    final f2 = MobileAudioPlayerService.ensureAndroidNotificationPermission(
      isAndroidOverride: true,
    );
    expect(calls, hasLength(1));

    completer.complete(true);
    expect(await f1, isTrue);
    expect(await f2, isTrue);
  });

  test('MissingPluginException does not poison cache for later retries', () async {
    // No mock handler registered -> triggers MissingPluginException.
    final initial =
        await MobileAudioPlayerService.ensureAndroidNotificationPermission(
          isAndroidOverride: true,
        );
    expect(initial, isFalse);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });

    final retried =
        await MobileAudioPlayerService.ensureAndroidNotificationPermission(
          isAndroidOverride: true,
        );
    expect(retried, isTrue);
    expect(calls, hasLength(1));
  });
}
