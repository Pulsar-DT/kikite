import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

Future<ProviderContainer> _pumpQualityPickerHost(
  WidgetTester tester, {
  required AppDatabase db,
  required FakePlayerService fakePlayer,
}) async {
  late ProviderContainer container;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fakePlayer),
      ],
      child: MaterialApp(
        theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context, listen: false);
              return Center(
                child: ElevatedButton(
                  onPressed: () => showQualityPicker(context, ref),
                  child: const Text('Open Quality Picker'),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets(
    'Adaptive quality on cellular edits mobileAudioQuality and leaves Wi-Fi audioQuality unchanged',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(420, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = await _pumpQualityPickerHost(
        tester,
        db: db,
        fakePlayer: fake,
      );

      final notifier = container.read(settingsProvider.notifier);
      await notifier.setAudioQuality(AudioQualityPreset.max);
      await notifier.setMobileAudioQuality(AudioQualityPreset.opus192);
      await notifier.setAdaptiveQuality(true);
      await notifier.setNetworkCondition(NetworkCondition.cellular);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Quality Picker'));
      await tester.pumpAndSettle();

      expect(find.text('Streaming quality'), findsOneWidget);
      expect(find.text('Mobile Data (Adaptive)'), findsOneWidget);
      expect(find.text('Wi-Fi (Adaptive)'), findsNothing);

      // The check icon should be next to the mobile preset (opus192), not max.
      final opusRow = find.ancestor(
        of: find.text(AudioQualityPreset.opus192.label),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: opusRow.first, matching: find.byIcon(LucideIcons.check)),
        findsOneWidget,
      );
      final maxRow = find.ancestor(
        of: find.text(AudioQualityPreset.max.label),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: maxRow.first, matching: find.byIcon(LucideIcons.check)),
        findsNothing,
      );

      // Select Data Saver · 192 MP3 while on cellular.
      await tester.tap(find.text(AudioQualityPreset.mp3_192.label));
      await tester.pumpAndSettle();

      final updated = container.read(settingsProvider);
      expect(updated.mobileAudioQuality, AudioQualityPreset.mp3_192);
      expect(updated.audioQuality, AudioQualityPreset.max);
    },
  );

  testWidgets(
    'Adaptive quality on Wi-Fi edits audioQuality and leaves mobileAudioQuality unchanged',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(420, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = await _pumpQualityPickerHost(
        tester,
        db: db,
        fakePlayer: fake,
      );

      final notifier = container.read(settingsProvider.notifier);
      await notifier.setAudioQuality(AudioQualityPreset.max);
      await notifier.setMobileAudioQuality(AudioQualityPreset.mp3_192);
      await notifier.setAdaptiveQuality(true);
      await notifier.setNetworkCondition(NetworkCondition.wifi);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Quality Picker'));
      await tester.pumpAndSettle();

      expect(find.text('Streaming quality'), findsOneWidget);
      expect(find.text('Wi-Fi (Adaptive)'), findsOneWidget);
      expect(find.text('Mobile Data (Adaptive)'), findsNothing);

      // The check icon should be next to the Wi-Fi preset (max), not mp3_192.
      final maxRow = find.ancestor(
        of: find.text(AudioQualityPreset.max.label),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: maxRow.first, matching: find.byIcon(LucideIcons.check)),
        findsOneWidget,
      );

      // Select High · 320 MP3 while on Wi-Fi.
      await tester.tap(find.text(AudioQualityPreset.mp3_320.label));
      await tester.pumpAndSettle();

      final updated = container.read(settingsProvider);
      expect(updated.audioQuality, AudioQualityPreset.mp3_320);
      expect(updated.mobileAudioQuality, AudioQualityPreset.mp3_192);
    },
  );

  testWidgets(
    'Non-adaptive mode on cellular edits audioQuality and hides adaptive badge',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      tester.view.physicalSize = const Size(420, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = await _pumpQualityPickerHost(
        tester,
        db: db,
        fakePlayer: fake,
      );

      final notifier = container.read(settingsProvider.notifier);
      await notifier.setAudioQuality(AudioQualityPreset.max);
      await notifier.setMobileAudioQuality(AudioQualityPreset.opus192);
      await notifier.setAdaptiveQuality(false);
      await notifier.setNetworkCondition(NetworkCondition.cellular);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Quality Picker'));
      await tester.pumpAndSettle();

      expect(find.text('Mobile Data (Adaptive)'), findsNothing);
      expect(find.text('Wi-Fi (Adaptive)'), findsNothing);

      await tester.tap(find.text(AudioQualityPreset.mp3_320.label));
      await tester.pumpAndSettle();

      final updated = container.read(settingsProvider);
      expect(updated.audioQuality, AudioQualityPreset.mp3_320);
      expect(updated.mobileAudioQuality, AudioQualityPreset.opus192);
    },
  );
}
