import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';

import 'generated/app_localizations.dart';
import 'generated/app_localizations_en.dart';

export 'generated/app_localizations.dart';

/// Represents a selectable display language in Kikite's Appearance settings.
@immutable
class AppLocaleOption {
  const AppLocaleOption({
    required this.code,
    required this.nativeLabel,
    required this.locale,
  });

  /// Stable persisted identifier stored in `appearance.locale`.
  final String code;

  /// Self-name in native script so users can always recognize their language.
  final String nativeLabel;

  /// Flutter [Locale] passed to `MaterialApp.locale`.
  final Locale locale;
}

/// Ordered list of Kikite's 10 supported display languages.
const List<AppLocaleOption> kSupportedAppLocales = <AppLocaleOption>[
  AppLocaleOption(code: 'en', nativeLabel: 'English', locale: Locale('en')),
  AppLocaleOption(code: 'zh', nativeLabel: '简体中文', locale: Locale('zh')),
  AppLocaleOption(
    code: 'zh_TW',
    nativeLabel: '繁體中文',
    locale: Locale('zh', 'TW'),
  ),
  AppLocaleOption(code: 'ja', nativeLabel: '日本語', locale: Locale('ja')),
  AppLocaleOption(code: 'ko', nativeLabel: '한국어', locale: Locale('ko')),
  AppLocaleOption(code: 'es', nativeLabel: 'Español', locale: Locale('es')),
  AppLocaleOption(code: 'fr', nativeLabel: 'Français', locale: Locale('fr')),
  AppLocaleOption(code: 'de', nativeLabel: 'Deutsch', locale: Locale('de')),
  AppLocaleOption(
    code: 'pt',
    nativeLabel: 'Português (Brasil)',
    locale: Locale('pt'),
  ),
  AppLocaleOption(code: 'ru', nativeLabel: 'Русский', locale: Locale('ru')),
];

/// Full delegate list for [MaterialApp.router].
const List<LocalizationsDelegate<dynamic>> kKikiteLocalizationsDelegates =
    AppLocalizations.localizationsDelegates;

/// Parses a persisted locale string (`'zh'`, `'zh_CN'`, `'zh_TW'`, `'pt_BR'`,
/// etc.) into a supported [Locale], or `null` for System default.
Locale? parseAppLocaleCode(String? raw) {
  if (raw == null) return null;
  final normalized = raw.trim().replaceAll('-', '_');
  if (normalized.isEmpty) return null;
  final lower = normalized.toLowerCase();
  if (lower == 'zh_tw' ||
      lower == 'zh_hk' ||
      lower == 'zh_mo' ||
      lower == 'zh_hant' ||
      lower.startsWith('zh_hant_')) {
    return const Locale('zh', 'TW');
  }
  if (lower == 'zh' ||
      lower == 'zh_cn' ||
      lower == 'zh_sg' ||
      lower == 'zh_hans' ||
      lower.startsWith('zh_hans_')) {
    return const Locale('zh');
  }
  if (lower == 'pt' || lower.startsWith('pt_')) {
    return const Locale('pt');
  }
  for (final opt in kSupportedAppLocales) {
    if (opt.code.toLowerCase() == lower ||
        opt.locale.languageCode.toLowerCase() == lower) {
      return opt.locale;
    }
  }
  return null;
}

/// Canonicalizes a persisted locale string to its [AppLocaleOption.code]
/// (or `null` when unset / unrecognized).
String? canonicalAppLocaleCode(String? raw) {
  final parsed = parseAppLocaleCode(raw);
  if (parsed == null) return null;
  for (final opt in kSupportedAppLocales) {
    if (opt.locale == parsed) return opt.code;
  }
  return null;
}

/// Resolves the best matching Kikite [Locale] from the OS preferred locale list.
Locale resolveKikiteLocale(
  List<Locale>? deviceLocales,
  Iterable<Locale> supportedLocales,
) {
  if (deviceLocales != null) {
    for (final candidate in deviceLocales) {
      final lang = candidate.languageCode.toLowerCase();
      if (lang == 'zh') {
        final script = candidate.scriptCode?.toLowerCase();
        final country = candidate.countryCode?.toUpperCase();
        if (script == 'hant' ||
            country == 'TW' ||
            country == 'HK' ||
            country == 'MO') {
          return const Locale('zh', 'TW');
        }
        return const Locale('zh');
      }
      for (final supported in supportedLocales) {
        if (supported.languageCode.toLowerCase() == lang) {
          return supported;
        }
      }
    }
  }
  return const Locale('en');
}

/// Returns the native label for the operating system's resolved Kikite locale
/// (e.g. `'English'`, `'简体中文'`, `'日本語'`), independent of any manual in-app
/// override, so the "System default (...)" option always reflects the true OS
/// language.
String systemResolvedLocaleNativeLabel() {
  final osLocale = resolveKikiteLocale(
    PlatformDispatcher.instance.locales,
    AppLocalizations.supportedLocales,
  );
  final code = canonicalAppLocaleCode(osLocale.toString());
  for (final opt in kSupportedAppLocales) {
    if (opt.code == code) return opt.nativeLabel;
  }
  return kSupportedAppLocales.first.nativeLabel;
}

final AppLocalizations _fallbackEn = AppLocalizationsEn();

/// Safe localization accessor for [BuildContext].
///
/// Falls back to English when a widget is pumped in isolation (e.g. unit/widget
/// tests without [kKikiteLocalizationsDelegates] installed).
extension KikiteL10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this) ?? _fallbackEn;
}
