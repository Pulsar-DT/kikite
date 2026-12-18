import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/desktop/window_controls.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/shared/desktop_window_chrome.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('kikite/window');
  late List<(String, Object?)> calls;

  setUp(() {
    calls = <(String, Object?)>[];
    DesktopWindow.miniPlayerModeNotifier.value = false;
    DesktopWindow.alwaysOnTopNotifier.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add((call.method, call.arguments));
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('setAlwaysOnTop, setMiniPlayerMode, and setMinimizeToTray invoke native methods', () async {
    if (!DesktopWindow.isSupported) return;

    await DesktopWindow.setAlwaysOnTop(true);
    expect(DesktopWindow.isAlwaysOnTop, isTrue);
    expect(calls.last, ('setAlwaysOnTop', true));

    await DesktopWindow.setMiniPlayerMode(true);
    expect(DesktopWindow.isMiniPlayerMode, isTrue);
    expect(DesktopWindow.isAlwaysOnTop, isTrue);
    expect(calls.last, ('setMiniPlayerMode', true));

    await DesktopWindow.toggleMiniPlayerMode();
    expect(DesktopWindow.isMiniPlayerMode, isFalse);
    expect(DesktopWindow.isAlwaysOnTop, isFalse);
    expect(calls.last, ('setMiniPlayerMode', false));

    await DesktopWindow.setMinimizeToTray(true);
    expect(calls.last, ('setMinimizeToTray', true));
  });

  test('onTrayCommand stream emits native tray commands', () async {
    if (!DesktopWindow.isSupported) return;

    final received = <String>[];
    final sub = DesktopWindow.onTrayCommand.listen(received.add);
    addTearDown(sub.cancel);

    const codec = StandardMethodCodec();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(const MethodCall('onTrayCommand', 'playPause')),
          (_) {},
        );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(const MethodCall('onTrayCommand', 'next')),
          (_) {},
        );
    await Future<void>.delayed(Duration.zero);

    expect(received, ['playPause', 'next']);
  });

  testWidgets('DesktopWindowButtons includes mini-player toggle button', (
    tester,
  ) async {
    if (!DesktopWindow.isSupported) return;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
        home: const Scaffold(
          body: SizedBox(
            height: 38,
            child: DesktopWindowButtons(),
          ),
        ),
      ),
    );
    await tester.pump();

    final miniBtn = find.byKey(const ValueKey('desktop_window_mini_player'));
    expect(miniBtn, findsOneWidget);

    await tester.tap(miniBtn);
    await tester.pump();
    expect(DesktopWindow.isMiniPlayerMode, isTrue);
    expect(calls.any((c) => c.$1 == 'setMiniPlayerMode' && c.$2 == true), isTrue);
  });
}
