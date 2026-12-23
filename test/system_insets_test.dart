import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/desktop/window_controls.dart';

void main() {
  group('applySystemBottomInset', () {
    test('returns identical MediaQueryData when inset is zero or negative', () {
      const base = MediaQueryData(
        size: Size(390, 844),
        padding: EdgeInsets.only(top: 10),
        viewPadding: EdgeInsets.only(top: 10),
      );
      expect(identical(applySystemBottomInset(base, 0), base), isTrue);
      expect(identical(applySystemBottomInset(base, -5), base), isTrue);
      expect(identical(applySystemBottomInset(base, double.nan), base), isTrue);
    });

    test('sets bottom padding and viewPadding while preserving other edges', () {
      const base = MediaQueryData(
        size: Size(390, 844),
        padding: EdgeInsets.only(top: 8, left: 4, right: 6),
        viewPadding: EdgeInsets.only(top: 8, left: 4, right: 6),
      );
      final updated = applySystemBottomInset(base, 24);

      expect(updated.padding, const EdgeInsets.fromLTRB(4, 8, 6, 24));
      expect(updated.viewPadding, const EdgeInsets.fromLTRB(4, 8, 6, 24));
    });

    test('reduces padding.bottom by viewInsets.bottom when keyboard is up', () {
      const base = MediaQueryData(
        size: Size(390, 844),
        viewInsets: EdgeInsets.only(bottom: 300),
      );
      final updated = applySystemBottomInset(base, 24);

      expect(updated.viewPadding.bottom, 24);
      expect(updated.padding.bottom, 0);
      expect(updated.viewInsets.bottom, 300);
    });

    test('never shrinks existing larger bottom padding', () {
      const base = MediaQueryData(
        size: Size(390, 844),
        padding: EdgeInsets.only(bottom: 34),
        viewPadding: EdgeInsets.only(bottom: 34),
      );
      final updated = applySystemBottomInset(base, 24);
      expect(identical(updated, base), isTrue);
    });
  });

  group('DesktopWindow system bottom inset channel', () {
    const channel = MethodChannel('kikite/window');

    tearDown(() {
      DesktopWindow.systemBottomInsetNotifier.value = 0.0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    testWidgets('syncSystemBottomInset queries native value and receives live updates', (
      tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getSystemBottomInset') {
          return 24.0;
        }
        return null;
      });

      await DesktopWindow.syncSystemBottomInset();
      expect(DesktopWindow.systemBottomInsetNotifier.value, 24.0);

      // Simulate compositor dropping inset to 0 in fullscreen.
      final codec = const StandardMethodCodec();
      final msg = codec.encodeMethodCall(
        const MethodCall('onSystemInsetsChanged', 0.0),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(channel.name, msg, (_) {});
      expect(DesktopWindow.systemBottomInsetNotifier.value, 0.0);

      // Simulate compositor restoring a dynamic inset value (e.g. 28).
      final msg2 = codec.encodeMethodCall(
        const MethodCall('onSystemInsetsChanged', 28.0),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(channel.name, msg2, (_) {});
      expect(DesktopWindow.systemBottomInsetNotifier.value, 28.0);
    });
  });
}
