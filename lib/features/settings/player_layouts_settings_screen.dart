import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../shared/desktop_window_chrome.dart';
import 'sections/player_layouts_settings_section.dart';

/// Dedicated full-page wrapper for `/player-layouts` deep links that hosts
/// [PlayerLayoutsSettingsSection].
class PlayerLayoutsSettingsScreen extends ConsumerWidget {
  const PlayerLayoutsSettingsScreen({super.key});

  void _exit(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/settings');
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final customTitleBar = isDesktopCustomTitleBarActive(ref);
    final bodyContent = SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: const SingleChildScrollView(
            padding: EdgeInsets.only(bottom: AppTokens.spaceXl),
            child: PlayerLayoutsSettingsSection(),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: customTitleBar
          ? null
          : AppBar(
              backgroundColor: c.bg,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                tooltip: l10n.setABackToSettings,
                onPressed: () => _exit(context),
                icon: const Icon(LucideIcons.chevronLeft, size: 22),
              ),
              title: Row(
                children: [
                  Icon(LucideIcons.layoutGrid, size: 18, color: c.dim),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      l10n.setAPlayerLayoutsTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
      body: customTitleBar
          ? Column(
              children: [
                DesktopStandaloneTitleBar(
                  leading: Icon(LucideIcons.layoutGrid, size: 16, color: c.dim),
                  title: l10n.setAPlayerLayoutsTitle,
                  onBack: () => _exit(context),
                  backTooltip: l10n.setABackToSettings,
                ),
                Expanded(child: bodyContent),
              ],
            )
          : bodyContent,
    );
  }
}
