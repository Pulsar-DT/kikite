import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/sections/player_layouts_settings_section.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  Future<ProviderContainer> pumpPlayerLayoutsSection(
    WidgetTester tester, {
    Size size = const Size(1200, 900),
  }) async {
    final db = AppDatabase(NativeDatabase.memory());
    final fake = FakePlayerService();
    addTearDown(db.close);
    addTearDown(fake.dispose);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fake),
        enableDesktopIntegrationsProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: PlayerLayoutsSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  List<SavedPlayerLayoutPreset> primaryPresetsOf(ProviderContainer container) {
    final all = sortSavedPlayerLayoutPresets(
      container.read(workspaceLayoutProvider).savedPresets,
    );
    return all.where((p) => !isSubLayoutName(p.name)).toList(growable: false);
  }

  testWidgets('Preview button appears on every preset card', (tester) async {
    final container = await pumpPlayerLayoutsSection(tester);
    final allPresets = sortSavedPlayerLayoutPresets(
      container.read(workspaceLayoutProvider).savedPresets,
    );
    expect(allPresets.length, greaterThanOrEqualTo(2));

    expect(find.byTooltip('Preview layout'), findsNWidgets(allPresets.length));
    expect(find.byIcon(LucideIcons.eye), findsNWidgets(allPresets.length));
    for (final preset in allPresets) {
      expect(
        find.byKey(Key('layout-preview-btn-${preset.id}')),
        findsOneWidget,
      );
    }
  });

  testWidgets(
    'Tapping Preview opens live preview without changing active layout, cycles Next/Previous, and Close leaves active layout unchanged',
    (tester) async {
      final container = await pumpPlayerLayoutsSection(tester);
      final primaries = primaryPresetsOf(container);
      expect(primaries.length, greaterThanOrEqualTo(2));

      final initialActive =
          container.read(settingsProvider).expandedPlayerLayout;
      final nonActivePreset = primaries.firstWhere(
        (p) =>
            p.id != initialActive && p.id != 'saved:preset_$initialActive',
      );
      final startIdx = primaries.indexOf(nonActivePreset);
      final nextPreset = primaries[(startIdx + 1) % primaries.length];

      await tester.tap(
        find.byKey(Key('layout-preview-btn-${nonActivePreset.id}')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const Key('layout-live-preview-overlay')),
        findsOneWidget,
      );
      expect(find.byType(ModularWorkspaceScreen), findsOneWidget);
      expect(find.text('Preview · ${nonActivePreset.name}'), findsOneWidget);
      expect(find.byKey(const Key('layout-preview-use')), findsOneWidget);

      // Opening preview must not mutate active layout.
      expect(
        container.read(settingsProvider).expandedPlayerLayout,
        equals(initialActive),
      );

      // Step Next -> advances to nextPreset.
      await tester.tap(find.byKey(const Key('layout-preview-next')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Preview · ${nextPreset.name}'), findsOneWidget);

      // Step Previous -> returns to nonActivePreset.
      await tester.tap(find.byKey(const Key('layout-preview-prev')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Preview · ${nonActivePreset.name}'), findsOneWidget);

      // Tap Close -> closes overlay and leaves original active layout intact.
      await tester.tap(find.byKey(const Key('layout-preview-close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const Key('layout-live-preview-overlay')),
        findsNothing,
      );
      expect(
        container.read(settingsProvider).expandedPlayerLayout,
        equals(initialActive),
      );
    },
  );

  testWidgets(
    'Tapping Use Layout applies the previewed preset and closes the overlay',
    (tester) async {
      final container = await pumpPlayerLayoutsSection(tester);
      final primaries = primaryPresetsOf(container);
      expect(primaries.length, greaterThanOrEqualTo(2));

      final initialActive =
          container.read(settingsProvider).expandedPlayerLayout;
      final targetPreset = primaries.firstWhere(
        (p) =>
            p.id != initialActive && p.id != 'saved:preset_$initialActive',
      );

      await tester.tap(
        find.byKey(Key('layout-preview-btn-${targetPreset.id}')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const Key('layout-live-preview-overlay')),
        findsOneWidget,
      );
      expect(find.text('Use Layout'), findsOneWidget);

      await tester.tap(find.byKey(const Key('layout-preview-use')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const Key('layout-live-preview-overlay')),
        findsNothing,
      );
      expect(
        container.read(settingsProvider).expandedPlayerLayout,
        equals(targetPreset.id),
      );
    },
  );

  testWidgets('Pressing Escape dismisses live preview without applying', (
    tester,
  ) async {
    final container = await pumpPlayerLayoutsSection(tester);
    final primaries = primaryPresetsOf(container);
    final initialActive = container.read(settingsProvider).expandedPlayerLayout;
    final targetPreset = primaries.firstWhere(
      (p) => p.id != initialActive && p.id != 'saved:preset_$initialActive',
    );

    await tester.tap(find.byKey(Key('layout-preview-btn-${targetPreset.id}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const Key('layout-live-preview-overlay')),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('layout-live-preview-overlay')), findsNothing);
    expect(
      container.read(settingsProvider).expandedPlayerLayout,
      equals(initialActive),
    );
  });
}
