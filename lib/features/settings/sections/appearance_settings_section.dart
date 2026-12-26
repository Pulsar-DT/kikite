import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/theme/linux_portal_brightness_provider.dart';
import '../../../core/theme/system_material_theme_provider.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../settings_widgets.dart';

class AppearanceSettingsSection extends ConsumerWidget {
  const AppearanceSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final portalBrightness = ref.watch(linuxPortalBrightnessProvider);
    final platformBrightness = resolvePlatformBrightness(
      portalBrightness,
      MediaQuery.platformBrightnessOf(context),
    );
    final activeMode = settings.effectiveThemeModeFor(platformBrightness);
    final needsSystemPalette = settings.followSystemTheme
        ? (settings.lightThemeMode.isMaterialYou ||
              settings.darkThemeMode.isMaterialYou)
        : settings.themeMode.isMaterialYou;
    final systemPalette = needsSystemPalette
        ? ref.watch(systemMaterialThemeProvider)
        : null;

    Widget buildThemeChip({
      required AppThemeMode mode,
      required bool selected,
      required VoidCallback onTap,
      Brightness? brightnessOverride,
    }) {
      final usePalette =
          mode.isMaterialYou &&
          systemPalette != null &&
          (brightnessOverride == null ||
              systemPalette.brightness == brightnessOverride ||
              mode == AppThemeMode.materialYouAmoled);
      final preview = usePalette
          ? (mode == AppThemeMode.materialYouAmoled
                ? systemPalette.colors.toAmoled()
                : systemPalette.colors)
          : AppColors.from(
              mode,
              settings.accent,
              brightnessOverride: brightnessOverride,
            );
      final chip = InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: preview.bg,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: selected ? c.accent : preview.line,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 16,
                decoration: BoxDecoration(
                  color: preview.card,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(3),
                  ),
                ),
              ),
              Container(width: 6, height: 16, color: preview.secondary),
              Container(
                width: 6,
                height: 16,
                decoration: BoxDecoration(
                  color: preview.accent,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(3),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                mode.localizedLabel(l10n),
                style: TextStyle(
                  color: preview.text,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
      final modeSubtitle = mode.localizedSubtitle(l10n);
      return modeSubtitle != null
          ? Tooltip(message: modeSubtitle, child: chip)
          : chip;
    }

    String themeSubtitle(AppThemeMode mode, String fallback) {
      if (!mode.isMaterialYou) return fallback;
      final sub = mode.localizedSubtitle(l10n) ?? fallback;
      if (systemPalette != null) {
        return l10n.setBThemeActiveSource(
          sub,
          systemPalette.sourceLabel,
        );
      }
      return sub;
    }

    String ambienceStyleLabel(AmbienceStyle style) => switch (style) {
      AmbienceStyle.blur => l10n.ambienceBlur,
      AmbienceStyle.coverBlur => l10n.setBAmbienceCoverBlur,
      AmbienceStyle.gradient => l10n.ambienceGradient,
      AmbienceStyle.solid => l10n.ambienceSolid,
      AmbienceStyle.none => l10n.ambienceOff,
    };

    String tvModePreferenceLabel(TvModePreference mode) => switch (mode) {
      TvModePreference.auto => l10n.tvModeAuto,
      TvModePreference.on => l10n.tvModeOn,
      TvModePreference.off => l10n.tvModeOff,
    };

    final selectedLocaleCode = canonicalAppLocaleCode(settings.appLocale);

    return SettingsEditorialList(
      children: [
        SettingsControlRow(
          title: l10n.settingsLanguage,
          subtitle: l10n.settingsLanguageSubtitle,
          desktopControlWidth: 260,
          control: KeyedSubtree(
            key: const Key('settings-appearance-language'),
            child: DropdownButtonFormField<String>(
              key: ValueKey(
                'settings-appearance-language-${selectedLocaleCode ?? ''}',
              ),
              initialValue: selectedLocaleCode ?? '',
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                filled: true,
                fillColor: c.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  borderSide: BorderSide(color: c.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  borderSide: BorderSide(color: c.line),
                ),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: '',
                  child: Text(
                    '${l10n.languageSystem} (${systemResolvedLocaleNativeLabel()})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final opt in kSupportedAppLocales)
                  DropdownMenuItem<String>(
                    value: opt.code,
                    child: Text(
                      opt.nativeLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .setAppLocale(
                      (value == null || value.isEmpty) ? null : value,
                    ),
              ),
            ),
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.sunMoon,
          title: l10n.settingsFollowSystemTheme,
          subtitle: l10n.settingsFollowSystemThemeSubtitle,
          value: settings.followSystemTheme,
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setFollowSystemTheme(v),
          ),
        ),
        if (!settings.followSystemTheme)
          SettingsControlRow(
            title: l10n.settingsTheme,
            subtitle: themeSubtitle(
              settings.themeMode,
              l10n.settingsThemeSubtitle,
            ),
            alwaysStacked: true,
            control: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AppThemeMode.values)
                  buildThemeChip(
                    mode: m,
                    selected: settings.themeMode == m,
                    onTap: () => unawaited(
                      ref.read(settingsProvider.notifier).setTheme(m),
                    ),
                  ),
              ],
            ),
          )
        else ...[
          SettingsControlRow(
            title: l10n.settingsLightModeTheme,
            subtitle: themeSubtitle(
              settings.lightThemeMode,
              l10n.settingsLightModeThemeSubtitle,
            ),
            alwaysStacked: true,
            control: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AppThemeMode.values)
                  if (m.isLightCapable)
                    buildThemeChip(
                      mode: m,
                      selected: settings.lightThemeMode == m,
                      brightnessOverride: Brightness.light,
                      onTap: () => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setLightThemeMode(m),
                      ),
                    ),
              ],
            ),
          ),
          SettingsControlRow(
            title: l10n.settingsDarkModeTheme,
            subtitle: themeSubtitle(
              settings.darkThemeMode,
              l10n.settingsDarkModeThemeSubtitle,
            ),
            alwaysStacked: true,
            control: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AppThemeMode.values)
                  if (m.isDarkCapable)
                    buildThemeChip(
                      mode: m,
                      selected: settings.darkThemeMode == m,
                      brightnessOverride: Brightness.dark,
                      onTap: () => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setDarkThemeMode(m),
                      ),
                    ),
              ],
            ),
          ),
        ],
        SettingsControlRow(
          title: l10n.settingsAccentColor,
          subtitle: activeMode.isMaterialYou
              ? l10n.settingsAccentColorFallbackSubtitle
              : l10n.settingsAccentColorSubtitle,
          alwaysStacked: true,
          control: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final acc in AppAccent.values)
                Tooltip(
                  message: acc.localizedLabel(l10n),
                  child: Semantics(
                    label: acc.localizedLabel(l10n),
                    button: true,
                    selected: settings.accent == acc,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          ref.read(settingsProvider.notifier).setAccent(acc),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: acc.color,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: settings.accent == acc
                                ? c.text
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: settings.accent == acc
                            ? Center(
                                child: Icon(
                                  LucideIcons.check,
                                  size: 16,
                                  color: acc.onAccent,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SettingsControlRow(
          title: l10n.settingsBackgroundAmbience,
          subtitle: l10n.settingsBackgroundAmbienceSubtitle,
          desktopControlWidth: 420,
          control: SegmentedButton<AmbienceStyle>(
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
            segments: [
              for (final b in AmbienceStyle.values)
                ButtonSegment(
                  value: b,
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(ambienceStyleLabel(b), maxLines: 1),
                  ),
                ),
            ],
            selected: {settings.ambienceStyle},
            onSelectionChanged: (sel) => ref
                .read(settingsProvider.notifier)
                .setAmbienceStyle(sel.first),
          ),
        ),
        SettingsControlRow(
          title: l10n.settingsTvMode,
          subtitle: l10n.settingsTvModeSubtitle,
          desktopControlWidth: 300,
          control: SegmentedButton<TvModePreference>(
            key: const Key('settings-appearance-tv-mode'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
            segments: [
              for (final mode in TvModePreference.values)
                ButtonSegment(
                  value: mode,
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tvModePreferenceLabel(mode), maxLines: 1),
                  ),
                ),
            ],
            selected: {settings.tvModePreference},
            onSelectionChanged: (sel) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setTvModePreference(sel.first),
            ),
          ),
        ),
        if (kIsWeb ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.windows)
          SettingsToggleRow(
            icon: LucideIcons.search,
            title: l10n.settingsTopSearchBar,
            subtitle: l10n.settingsTopSearchBarSubtitle,
            value: settings.showDesktopTopSearchBar,
            onChanged: (v) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setShowDesktopTopSearchBar(v),
            ),
          ),
        if (isDesktopOS)
          SettingsToggleRow(
            icon: LucideIcons.appWindow,
            title: l10n.settingsCustomTitleBar,
            subtitle: settings.desktopCustomTitleBarRestartPending
                ? l10n.settingsCustomTitleBarRestart
                : l10n.settingsCustomTitleBarSubtitle,
            value: settings.desktopCustomTitleBar,
            onChanged: (v) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setDesktopCustomTitleBar(v),
            ),
          ),
        if (isDesktopOS)
          SettingsToggleRow(
            icon: LucideIcons.layers,
            title: l10n.settingsTransparentWindow,
            subtitle: l10n.settingsTransparentWindowSubtitle,
            value: settings.desktopWindowTransparent,
            onChanged: (v) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setDesktopWindowTransparent(v),
            ),
          ),
        if (isDesktopOS && settings.desktopWindowTransparent)
          SettingsControlRow(
            title: l10n.settingsWindowOpacity,
            subtitle: l10n.settingsWindowOpacitySubtitle(
              (settings.desktopWindowOpacity * 100).round(),
            ),
            desktopControlWidth: 320,
            control: Row(
              children: [
                Expanded(
                  child: Slider(
                    value: settings.desktopWindowOpacity.clamp(0.20, 0.95),
                    min: 0.20,
                    max: 0.95,
                    divisions: 15,
                    label: '${(settings.desktopWindowOpacity * 100).round()}%',
                    onChanged: (v) => unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setDesktopWindowOpacity(v),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 42,
                  child: Text(
                    '${(settings.desktopWindowOpacity * 100).round()}%',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (isDesktopOS)
          SettingsToggleRow(
            icon: LucideIcons.panelBottomClose,
            title: l10n.settingsMinimizeToTray,
            subtitle: l10n.settingsMinimizeToTraySubtitle,
            value: settings.minimizeToTray,
            onChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setMinimizeToTray(v),
            ),
          ),
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          SettingsToggleRow(
            icon: LucideIcons.sparkles,
            title: l10n.settingsDynamicAppIcon,
            subtitle: l10n.settingsDynamicAppIconSubtitle,
            value: settings.dynamicAppIcon,
            onChanged: (v) =>
                ref.read(settingsProvider.notifier).setDynamicAppIcon(v),
          ),
      ],
    );
  }
}
