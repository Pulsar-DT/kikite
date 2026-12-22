import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/providers.dart';
import '../core/theme/tokens.dart';
import 'l10n.dart';

/// Compact globe + native-label language picker button for auth / onboarding
/// screens so users who speak any of Kikite's 10 supported languages can switch
/// immediately before signing in.
class KikiteLanguageMenuButton extends ConsumerWidget {
  const KikiteLanguageMenuButton({super.key});

  String _activeLabel(String? selectedCode) {
    if (selectedCode != null) {
      for (final opt in kSupportedAppLocales) {
        if (opt.code == selectedCode) return opt.nativeLabel;
      }
    }
    return systemResolvedLocaleNativeLabel();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final rawLocale = ref.watch(settingsProvider.select((s) => s.appLocale));
    final selectedCode = canonicalAppLocaleCode(rawLocale);
    final label = _activeLabel(selectedCode);

    return PopupMenuButton<String>(
      key: const Key('auth-language-switcher'),
      tooltip: l10n.settingsLanguage,
      initialValue: selectedCode ?? '',
      position: PopupMenuPosition.under,
      onSelected: (value) => unawaited(
        ref
            .read(settingsProvider.notifier)
            .setAppLocale(value.isEmpty ? null : value),
      ),
      itemBuilder: (ctx) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: '',
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: selectedCode == null
                    ? Icon(LucideIcons.check, size: 15, color: c.accent)
                    : null,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${ctx.l10n.languageSystem} (${systemResolvedLocaleNativeLabel()})',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selectedCode == null
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        for (final opt in kSupportedAppLocales)
          PopupMenuItem<String>(
            value: opt.code,
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: selectedCode == opt.code
                      ? Icon(LucideIcons.check, size: 15, color: c.accent)
                      : null,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    opt.nativeLabel,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selectedCode == opt.code
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(color: c.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.globe, size: 15, color: c.dim),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: c.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 3),
              Icon(LucideIcons.chevronDown, size: 13, color: c.faint),
            ],
          ),
        ),
      ),
    );
  }
}
