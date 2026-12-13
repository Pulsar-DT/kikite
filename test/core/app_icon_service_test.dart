import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/platform/app_icon_service.dart';
import 'package:kikite/core/theme/tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('kikite/app_icon');

  test('AppIconService syncs only on Android and respects enabled flag', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'setAccentIcon') {
            calls.add(call.arguments as String);
          }
          return null;
        });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await AppIconService.syncLauncherIcon(
      enabled: true,
      accent: AppAccent.purple,
    );
    expect(calls, isEmpty);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await AppIconService.syncLauncherIcon(
      enabled: false,
      accent: AppAccent.purple,
    );
    await AppIconService.syncLauncherIcon(
      enabled: true,
      accent: AppAccent.purple,
    );
    await AppIconService.syncLauncherIcon(
      enabled: true,
      accent: AppAccent.pink,
    );
    expect(calls, ['teal', 'purple', 'pink']);
  });

  test('SettingsNotifier syncs launcher icon only while dynamicAppIcon is on', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'setAccentIcon') {
            calls.add(call.arguments as String);
          }
          return null;
        });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(() async {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      container.dispose();
      await db.close();
    });

    final notifier = container.read(settingsProvider.notifier);
    // Let initial _load complete.
    for (var i = 0; i < 20; i++) {
      if (container.read(settingsProvider).loaded) break;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(calls, ['teal']);
    calls.clear();

    // Accent changes do not touch launcher icon while toggle is off.
    await notifier.setAccent(AppAccent.blue);
    expect(calls, isEmpty);

    // Enabling applies current accent; changing accent updates; disabling reverts.
    await notifier.setDynamicAppIcon(true);
    await notifier.setAccent(AppAccent.orange);
    await notifier.setDynamicAppIcon(false);
    expect(calls, ['blue', 'orange', 'teal']);

    final persisted = await db.loadAllSettings();
    expect(persisted['appearance.dynamicAppIcon'], 'false');
    expect(persisted['appearance.accent'], 'orange');
  });
}
