import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/auth/auth_screens.dart';
import 'package:kikite/features/settings/sections/appearance_settings_section.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Locale parsing & resolution', () {
    test('parseAppLocaleCode normalizes aliases cleanly', () {
      expect(parseAppLocaleCode(null), isNull);
      expect(parseAppLocaleCode(''), isNull);
      expect(parseAppLocaleCode('en'), const Locale('en'));
      expect(parseAppLocaleCode('zh'), const Locale('zh'));
      expect(parseAppLocaleCode('zh_CN'), const Locale('zh'));
      expect(parseAppLocaleCode('zh-Hans'), const Locale('zh'));
      expect(parseAppLocaleCode('zh_TW'), const Locale('zh', 'TW'));
      expect(parseAppLocaleCode('zh-Hant-HK'), const Locale('zh', 'TW'));
      expect(parseAppLocaleCode('pt_BR'), const Locale('pt'));
      expect(parseAppLocaleCode('ja'), const Locale('ja'));
      expect(parseAppLocaleCode('ko'), const Locale('ko'));
      expect(parseAppLocaleCode('es'), const Locale('es'));
      expect(parseAppLocaleCode('fr'), const Locale('fr'));
      expect(parseAppLocaleCode('de'), const Locale('de'));
      expect(parseAppLocaleCode('ru'), const Locale('ru'));
      expect(parseAppLocaleCode('xx'), isNull);
    });

    test('resolveKikiteLocale resolves Chinese script/region & fallbacks', () {
      final supported = AppLocalizations.supportedLocales;
      expect(
        resolveKikiteLocale(const [Locale('zh', 'CN')], supported),
        const Locale('zh'),
      );
      expect(
        resolveKikiteLocale(const [Locale('zh', 'TW')], supported),
        const Locale('zh', 'TW'),
      );
      expect(
        resolveKikiteLocale(const [Locale('zh', 'HK')], supported),
        const Locale('zh', 'TW'),
      );
      expect(
        resolveKikiteLocale(
          const [Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')],
          supported,
        ),
        const Locale('zh', 'TW'),
      );
      expect(
        resolveKikiteLocale(const [Locale('pt', 'BR')], supported),
        const Locale('pt'),
      );
      expect(
        resolveKikiteLocale(const [Locale('ja', 'JP')], supported),
        const Locale('ja'),
      );
      expect(
        resolveKikiteLocale(const [Locale('sv', 'SE')], supported),
        const Locale('en'),
      );
    });

    test('all 10 locales load cleanly and format placeholders/plurals', () async {
      expect(kSupportedAppLocales, hasLength(10));
      for (final opt in kSupportedAppLocales) {
        final l10n = await AppLocalizations.delegate.load(opt.locale);
        expect(l10n.appTitle, 'Kikite');
        expect(l10n.navHome, isNotEmpty);
        expect(l10n.settingsLanguage, isNotEmpty);
        expect(l10n.trackCountLabel(0), isNotEmpty);
        expect(l10n.trackCountLabel(1), isNotEmpty);
        expect(l10n.trackCountLabel(5), isNotEmpty);
        expect(l10n.settingsWindowOpacitySubtitle(80), contains('80'));
        expect(l10n.searchNoResultsFor('Nujabes'), contains('Nujabes'));
      }
    });
  });

  group('AppearanceSettingsSection language picker', () {
    testWidgets('updates settingsProvider.appLocale and re-localizes UI', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) {
              final localeCode = ref.watch(
                settingsProvider.select((s) => s.appLocale),
              );
              return MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                locale: parseAppLocaleCode(localeCode),
                localizationsDelegates: kKikiteLocalizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const Scaffold(
                  body: SingleChildScrollView(
                    child: AppearanceSettingsSection(),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-appearance-language')), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('System default (English)'), findsOneWidget);

      await container.read(settingsProvider.notifier).setAppLocale('zh');
      await tester.pumpAndSettle();

      expect(container.read(settingsProvider).appLocale, 'zh');
      // Simplified Chinese label should now be shown instead of English.
      expect(find.text('Language'), findsNothing);
    });
  });

  group('OnboardingScreen language switcher', () {
    testWidgets('switches login screen locale directly from globe menu', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) {
              final localeCode = ref.watch(
                settingsProvider.select((s) => s.appLocale),
              );
              return MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                locale: parseAppLocaleCode(localeCode),
                localizationsDelegates: kKikiteLocalizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const OnboardingScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth-language-switcher')), findsOneWidget);
      await tester.tap(find.byKey(const Key('auth-language-switcher')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('简体中文').last);
      await tester.pumpAndSettle();

      expect(container.read(settingsProvider).appLocale, 'zh');
      expect(find.text('连接到音乐服务器'), findsOneWidget);
    });
  });
}
