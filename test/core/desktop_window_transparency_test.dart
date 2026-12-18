import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';

void main() {
  group('Desktop window transparency theme support', () {
    test('AppColors.withWindowOpacity makes surfaces translucent while keeping text opaque', () {
      final base = AppColors.from(AppThemeMode.dark, AppAccent.teal);
      final translucent = base.withWindowOpacity(0.70);

      expect(translucent.bg.a, closeTo(0.70, 0.005));
      expect(translucent.shellSurface.a, lessThan(0.70));
      expect(translucent.elevated.a, lessThan(0.70));
      expect(translucent.card.a, lessThan(0.70));
      expect(translucent.text.a, closeTo(1.0, 0.001));
      expect(translucent.accent.a, closeTo(1.0, 0.001));
      expect(translucent.onAccent.a, closeTo(1.0, 0.001));
    });

    test('AppColors.withWindowOpacity is a no-op at full opacity', () {
      final base = AppColors.from(AppThemeMode.amoled, AppAccent.purple);
      expect(base.withWindowOpacity(1.0), equals(base));
    });

    test('buildAppTheme applies windowOpacity to scaffold while keeping dialogs readable', () {
      final theme = buildAppTheme(
        AppThemeMode.materialYouAmoled,
        AppAccent.teal,
        windowOpacity: 0.60,
      );
      final colors = theme.extension<AppColors>()!;

      expect(theme.scaffoldBackgroundColor.a, closeTo(0.60, 0.005));
      expect(colors.bg.a, closeTo(0.60, 0.005));
      expect(theme.dialogTheme.backgroundColor!.a, greaterThanOrEqualTo(0.92));
      expect(theme.popupMenuTheme.color!.a, greaterThanOrEqualTo(0.92));
      expect(theme.bottomSheetTheme.backgroundColor!.a, greaterThanOrEqualTo(0.92));
    });
  });
}
