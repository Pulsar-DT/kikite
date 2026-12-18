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
    final systemPalette = settings.themeMode.isMaterialYou
        ? ref.watch(systemMaterialThemeProvider)
        : null;

    return SettingsEditorialList(
      children: [
        SettingsControlRow(
          title: 'Theme',
          subtitle: settings.themeMode.isMaterialYou
              ? (systemPalette != null
                    ? '${settings.themeMode.subtitle!} · Active: ${systemPalette.sourceLabel}'
                    : settings.themeMode.subtitle!)
              : 'Choose the base surface palette across Kikite',
          alwaysStacked: true,
          control: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in AppThemeMode.values)
                Builder(
                  builder: (context) {
                    final preview =
                        m == AppThemeMode.materialYou && systemPalette != null
                        ? systemPalette.colors
                        : (m == AppThemeMode.materialYouAmoled &&
                                  systemPalette != null
                              ? systemPalette.colors.toAmoled()
                              : AppColors.from(m, settings.accent));
                    final selected = settings.themeMode == m;
                    final chip = InkWell(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      onTap: () =>
                          ref.read(settingsProvider.notifier).setTheme(m),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: preview.bg,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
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
                            Container(
                              width: 6,
                              height: 16,
                              color: preview.secondary,
                            ),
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
                              m.label,
                              style: TextStyle(
                                color: preview.text,
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                    return m.subtitle != null
                        ? Tooltip(message: m.subtitle!, child: chip)
                        : chip;
                  },
                ),
            ],
          ),
        ),
        SettingsControlRow(
          title: 'Accent color',
          subtitle: settings.themeMode.isMaterialYou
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
