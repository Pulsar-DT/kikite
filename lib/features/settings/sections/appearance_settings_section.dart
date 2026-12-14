import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/theme/tokens.dart';
import '../../workspace/workspace_layout.dart';
import '../settings_widgets.dart';

class AppearanceSettingsSection extends ConsumerWidget {
  const AppearanceSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);

    return SettingsEditorialList(
      children: [
        SettingsControlRow(
          title: 'Theme',
          subtitle: 'Choose the base surface palette across Kikite',
          alwaysStacked: true,
          control: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in AppThemeMode.values)
                Builder(
                  builder: (context) {
                    final preview = AppColors.from(m, settings.accent);
                    final selected = settings.themeMode == m;
                    return InkWell(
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
                  },
                ),
            ],
          ),
        ),
        SettingsControlRow(
          title: 'Accent color',
          subtitle:
              'Highlight color for active controls, indicators, and focus states',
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
          desktopControlWidth: 320,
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
            subtitle:
                'Hide the OS window frame and use the top bar to drag, minimize, maximize, and close the window.',
            value: settings.desktopCustomTitleBar,
            onChanged: (v) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setDesktopCustomTitleBar(v),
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
        Builder(
          builder: (context) {
            final savedPresets = ref.watch(
              workspaceLayoutProvider.select((s) => s.savedPresets),
            );
            final activeName = playerLayoutLabel(
              settings.expandedPlayerLayout,
              savedPresets: savedPresets,
            );
            return SettingsActionRow(
              icon: LucideIcons.layoutGrid,
              iconColor: context.colors.accent,
              title: 'Player layouts & presets',
              subtitle:
                  'Active: $activeName — presets, sub-layouts, base64 sharing & visual editor',
              onTap: () => context.push('/player-layouts'),
            );
          },
        ),
      ],
    );
  }
}
