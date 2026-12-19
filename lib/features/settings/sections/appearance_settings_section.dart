import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/theme/system_material_theme_provider.dart';
import '../../../core/theme/tokens.dart';
import '../settings_widgets.dart';

class AppearanceSettingsSection extends ConsumerWidget {
  const AppearanceSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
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
                mode.label,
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
      return mode.subtitle != null
          ? Tooltip(message: mode.subtitle!, child: chip)
          : chip;
    }

    String themeSubtitle(AppThemeMode mode, String fallback) {
      if (!mode.isMaterialYou) return fallback;
      if (systemPalette != null) {
        return '${mode.subtitle!} · Active: ${systemPalette.sourceLabel}';
      }
      return mode.subtitle!;
    }

    return SettingsEditorialList(
      children: [
        SettingsToggleRow(
          icon: LucideIcons.sunMoon,
          title: 'Follow system light/dark',
          subtitle:
              'Automatically switch between your chosen Light and Dark themes when OS appearance changes',
          value: settings.followSystemTheme,
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setFollowSystemTheme(v),
          ),
        ),
        if (!settings.followSystemTheme)
          SettingsControlRow(
            title: 'Theme',
            subtitle: themeSubtitle(
              settings.themeMode,
              'Choose the base surface palette across Kikite',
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
            title: 'Light mode theme',
            subtitle: themeSubtitle(
              settings.lightThemeMode,
              'Used when your system is in Light mode',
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
            title: 'Dark mode theme',
            subtitle: themeSubtitle(
              settings.darkThemeMode,
              'Used when your system is in Dark mode',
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
          title: 'Accent color',
          subtitle: activeMode.isMaterialYou
              ? 'Fallback seed color when the OS does not expose a dynamic accent'
              : 'Highlight color for active controls, indicators, and focus states',
          alwaysStacked: true,
          control: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final acc in AppAccent.values)
                Tooltip(
                  message: acc.label,
                  child: Semantics(
                    label: acc.label,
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
          title: 'Background ambience',
          subtitle:
              'Artwork-derived backdrop style behind detail and player views',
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
                    child: Text(b.label, maxLines: 1),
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
          title: 'TV / 10-Foot Mode',
          subtitle:
              'Leanback D-pad interface for televisions and big screens',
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
                    child: Text(mode.label, maxLines: 1),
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
            title: 'Desktop top bar search',
            subtitle:
                'Show the floating search bar at the top of the desktop shell',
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
            title: 'Custom window titlebar (frameless)',
            subtitle: settings.desktopCustomTitleBarRestartPending
                ? 'Restart Kikite to apply the new window titlebar style.'
                : 'Hide the OS window frame and use the top bar to drag, minimize, maximize, and close the window.',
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
            title: 'Transparent window',
            subtitle:
                'Make window surfaces translucent on desktop (works with any theme and compositor blur)',
            value: settings.desktopWindowTransparent,
            onChanged: (v) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setDesktopWindowTransparent(v),
            ),
          ),
        if (isDesktopOS && settings.desktopWindowTransparent)
          SettingsControlRow(
            title: 'Window opacity',
            subtitle:
                'Surface opacity when window transparency is enabled (${(settings.desktopWindowOpacity * 100).round()}%)',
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
            title: 'Minimize to system tray',
            subtitle:
                'Keep Kikite running in the system tray when closing the window',
            value: settings.minimizeToTray,
            onChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setMinimizeToTray(v),
            ),
          ),
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          SettingsToggleRow(
            icon: LucideIcons.sparkles,
            title: 'Dynamic app icon',
            subtitle:
                'Match launcher icon to accent color (brief launcher refresh on change)',
            value: settings.dynamicAppIcon,
            onChanged: (v) =>
                ref.read(settingsProvider.notifier).setDynamicAppIcon(v),
          ),
      ],
    );
  }
}
