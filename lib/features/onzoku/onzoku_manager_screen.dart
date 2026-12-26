import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../shared/desktop_window_chrome.dart';
import '../settings/sections/discord_settings_section.dart';
import '../settings/sections/integrations_settings_section.dart';
import '../settings/sections/lyrics_settings_section.dart';
import '../settings/sections/server_settings_section.dart';
import '../settings/sections/sonic_settings_section.dart';
import '../settings/sections/tagging_settings_section.dart';
import '../settings/settings_widgets.dart';
import '../upload/upload_sheet.dart';

enum OnzokuManagerArea {
  upload(id: 'upload', label: 'Uploads & Ingest', icon: LucideIcons.upload),
  tagging(id: 'tagging', label: 'Tagging & Beets', icon: LucideIcons.tags),
  sonic(id: 'sonic', label: 'Sonic Analysis', icon: LucideIcons.audioWaveform),
  lyrics(id: 'lyrics', label: 'Lyrics & Sync', icon: LucideIcons.micVocal),
  integrations(
    id: 'integrations',
    label: 'Integrations',
    icon: LucideIcons.plug,
  ),
  discord(id: 'discord', label: 'Discord Presence', icon: LucideIcons.radio),
  apiKeys(id: 'keys', label: 'API Keys', icon: LucideIcons.keyRound);

  const OnzokuManagerArea({
    required this.id,
    required this.label,
    required this.icon,
  });

  final String id;
  final String label;
  final IconData icon;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    OnzokuManagerArea.upload => l10n.admMgrUploadLabel,
    OnzokuManagerArea.tagging => l10n.admMgrTaggingLabel,
    OnzokuManagerArea.sonic => l10n.admMgrSonicLabel,
    OnzokuManagerArea.lyrics => l10n.admMgrLyricsLabel,
    OnzokuManagerArea.integrations => l10n.admMgrIntegrationsLabel,
    OnzokuManagerArea.discord => l10n.admMgrDiscordLabel,
    OnzokuManagerArea.apiKeys => l10n.admMgrApiKeysLabel,
  };

  String localizedSubtitle(AppLocalizations l10n) => switch (this) {
    OnzokuManagerArea.upload => l10n.admMgrUploadSubtitle,
    OnzokuManagerArea.tagging => l10n.admMgrTaggingSubtitle,
    OnzokuManagerArea.sonic => l10n.admMgrSonicSubtitle,
    OnzokuManagerArea.lyrics => l10n.admMgrLyricsSubtitle,
    OnzokuManagerArea.integrations => l10n.admMgrIntegrationsSubtitle,
    OnzokuManagerArea.discord => l10n.admMgrDiscordSubtitle,
    OnzokuManagerArea.apiKeys => l10n.admMgrApiKeysSubtitle,
  };

  String localizedDescription(AppLocalizations l10n) => switch (this) {
    OnzokuManagerArea.upload => l10n.admMgrUploadDescription,
    OnzokuManagerArea.tagging => l10n.admMgrTaggingDescription,
    OnzokuManagerArea.sonic => l10n.admMgrSonicDescription,
    OnzokuManagerArea.lyrics => l10n.admMgrLyricsDescription,
    OnzokuManagerArea.integrations => l10n.admMgrIntegrationsDescription,
    OnzokuManagerArea.discord => l10n.admMgrDiscordDescription,
    OnzokuManagerArea.apiKeys => l10n.admMgrApiKeysDescription,
  };

  static OnzokuManagerArea fromId(String? raw) {
    final norm = raw?.trim().toLowerCase() ?? '';
    for (final a in values) {
      if (a.id == norm || a.name.toLowerCase() == norm) {
        return a;
      }
    }
    return OnzokuManagerArea.tagging;
  }
}

/// Dedicated full-screen Onzoku Manager workspace housing all features that
/// Onzoku provides beyond standard OpenSubsonic: uploads/ingest, Beets tagging,
/// Sonic analysis, lyrics providers/editor, integrations, server-side Discord
/// presence, personal API keys, and Server Admin.
class OnzokuManagerScreen extends ConsumerStatefulWidget {
  const OnzokuManagerScreen({super.key, this.initialTab});

  final String? initialTab;

  @override
  ConsumerState<OnzokuManagerScreen> createState() =>
      _OnzokuManagerScreenState();
}

class _OnzokuManagerScreenState extends ConsumerState<OnzokuManagerScreen> {
  late OnzokuManagerArea _selectedArea;
  final ScrollController _rightPaneScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _selectedArea = OnzokuManagerArea.fromId(widget.initialTab);
  }

  @override
  void dispose() {
    _rightPaneScrollCtrl.dispose();
    super.dispose();
  }

  void _selectArea(OnzokuManagerArea area) {
    setState(() => _selectedArea = area);
    if (_rightPaneScrollCtrl.hasClients) {
      _rightPaneScrollCtrl.jumpTo(0);
    }
  }

  void _exitManager() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      router?.go('/');
    }
  }

  void _openMobileArea(OnzokuManagerArea area) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _OnzokuManagerSubPage(
            area: area,
            body: _buildAreaContent(area),
          ),
        ),
      ),
    );
  }

  Widget _buildAreaContent(OnzokuManagerArea area) {
    return switch (area) {
      OnzokuManagerArea.upload => _OnzokuUploadIngestView(
        onOpenTaggingQueue: () {
          if (MediaQuery.sizeOf(context).width >= 840) {
            _selectArea(OnzokuManagerArea.tagging);
          } else {
            _openMobileArea(OnzokuManagerArea.tagging);
          }
        },
      ),
      OnzokuManagerArea.tagging => const TaggingSettingsSection(),
      OnzokuManagerArea.sonic => const SonicSettingsSection(),
      OnzokuManagerArea.lyrics => const LyricsSettingsSection(),
      OnzokuManagerArea.integrations => const IntegrationsSettingsSection(),
      OnzokuManagerArea.discord => const DiscordSettingsSection(
        showServer: true,
        showLocal: false,
      ),
      OnzokuManagerArea.apiKeys => const _OnzokuApiKeysView(),
    };
  }

  Widget _buildNotOnzokuGuard(
    BuildContext context, {
    required bool customTitleBar,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final guardBody = Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.serverOff, size: 36, color: c.dim),
            const SizedBox(height: 12),
            Text(
              l10n.admNotConnectedToOnzoku,
              style: TextStyle(
                color: c.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.admNotConnectedToOnzokuSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.dim, fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _exitManager,
              child: Text(l10n.admReturnToKikite),
            ),
          ],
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
                tooltip: l10n.commonBack,
                onPressed: _exitManager,
                icon: const Icon(LucideIcons.chevronLeft, size: 20),
              ),
              title: Text(l10n.settingsOnzokuManager),
            ),
      body: customTitleBar
          ? Column(
              children: [
                DesktopStandaloneTitleBar(
                  leading: const ServerBrandIcon(isOnzoku: true, size: 18),
                  title: l10n.settingsOnzokuManager,
                  onBack: _exitManager,
                  backTooltip: l10n.commonBack,
                ),
                Expanded(child: guardBody),
              ],
            )
          : guardBody,
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context,
    double width,
    ServerConfig srv, {
    required bool customTitleBar,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final contentHPad = width >= 1280 ? 48.0 : 36.0;

    final splitBody = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left Onzoku Manager Rail
        Container(
          key: const Key('onzoku-manager-desktop-rail'),
          width: 260,
          decoration: BoxDecoration(
            color: c.shellSurface,
            border: Border(right: BorderSide(color: c.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!customTitleBar) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 14, 10),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: l10n.admBackToKikite,
                        onPressed: _exitManager,
                        icon: const Icon(
                          LucideIcons.chevronLeft,
                          size: 18,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 4),
                      ServerBrandIcon(isOnzoku: true, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsOnzokuManager,
                              style: TextStyle(
                                color: c.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              srv.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.dim,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: c.line),
              ],
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          for (final area in OnzokuManagerArea.values)
                            _OnzokuRailItem(
                              key: Key('onzoku-rail-${area.id}'),
                              icon: area.icon,
                              label: area.localizedLabel(l10n),
                              selected: _selectedArea == area,
                              onTap: () => _selectArea(area),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: c.line),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: OutlinedButton.icon(
                        onPressed: _exitManager,
                        icon: const Icon(LucideIcons.music, size: 15),
                        label: Text(l10n.admBackToPlayer),
                      ),
                    ),
                  ],
                ),
              ),
              // Right Content Pane
              Expanded(
                child: ListView(
                  key: const Key('onzoku-manager-desktop-content'),
                  controller: _rightPaneScrollCtrl,
                  padding: EdgeInsets.symmetric(
                    horizontal: contentHPad,
                    vertical: 28,
                  ),
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SettingsCategoryHeader(
                              title: _selectedArea.localizedLabel(l10n),
                              description:
                                  _selectedArea.localizedDescription(l10n),
                            ),
                            _buildAreaContent(_selectedArea),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

    return SettingsLayoutScope(
      isDesktop: true,
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: customTitleBar
              ? Column(
                  children: [
                    DesktopStandaloneTitleBar(
                      leading: const ServerBrandIcon(isOnzoku: true, size: 18),
                      title: l10n.settingsOnzokuManager,
                      subtitle: srv.name,
                      onBack: _exitManager,
                      backTooltip: l10n.admBackToKikite,
                    ),
                    Expanded(child: splitBody),
                  ],
                )
              : splitBody,
        ),
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    ServerConfig srv, {
    required bool customTitleBar,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final listBody = ListView(
      key: const Key('onzoku-manager-mobile-hub'),
      padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            AppTokens.spaceSm,
            AppTokens.spaceMd,
            AppTokens.spaceSm,
          ),
          child: Text(
            '${srv.name}${srv.onzokuVersion.isNotEmpty ? ' · Onzoku ${srv.onzokuVersion}' : ''}',
            style: TextStyle(
              color: c.dim,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        SettingsEditorialList(
          children: [
            for (final area in OnzokuManagerArea.values)
              SettingsActionRow(
                key: Key('onzoku-hub-area-${area.id}'),
                icon: area.icon,
                title: area.localizedLabel(l10n),
                subtitle: area.localizedSubtitle(l10n),
                onTap: () => _openMobileArea(area),
              ),
          ],
        ),
      ],
    );
    return SettingsLayoutScope(
      isDesktop: false,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: customTitleBar
            ? null
            : AppBar(
                backgroundColor: c.bg,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  tooltip: l10n.admBackToKikite,
                  onPressed: _exitManager,
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                title: Row(
                  children: [
                    ServerBrandIcon(isOnzoku: true, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.settingsOnzokuManager,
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
                    leading: const ServerBrandIcon(isOnzoku: true, size: 18),
                    title: l10n.settingsOnzokuManager,
                    subtitle: srv.name,
                    onBack: _exitManager,
                    backTooltip: l10n.admBackToKikite,
                  ),
                  Expanded(child: listBody),
                ],
              )
            : listBody,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final srv = ref.watch(activeServerProvider);
    final customTitleBar = isDesktopCustomTitleBarActive(ref);
    if (srv == null || !srv.isOnzoku) {
      return _buildNotOnzokuGuard(context, customTitleBar: customTitleBar);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return _buildDesktopLayout(
            context,
            constraints.maxWidth,
            srv,
            customTitleBar: customTitleBar,
          );
        }
        return _buildMobileLayout(
          context,
          srv,
          customTitleBar: customTitleBar,
        );
      },
    );
  }
}

class _OnzokuUploadIngestView extends ConsumerWidget {
  const _OnzokuUploadIngestView({required this.onOpenTaggingQueue});

  final VoidCallback onOpenTaggingQueue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final uploadSupported =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;
    final uploadLib = ref.watch(onzokuUploadLibraryProvider).asData?.value;
    final folders = ref.watch(musicFoldersProvider).asData?.value ?? const [];
    final targetLibName = (uploadLib != null && uploadLib.name.isNotEmpty)
        ? uploadLib.name
        : (folders.length == 1 && folders.first.name.isNotEmpty
              ? folders.first.name
              : null);

    return SettingsEditorialList(
      children: [
        SettingsActionRow(
          icon: LucideIcons.upload,
          iconColor: c.accent,
          title: l10n.admUploadMusicFilesOrArchives,
          subtitle: uploadSupported
              ? (targetLibName != null
                    ? l10n.admTargetLibrary(targetLibName)
                    : l10n.admUploadMusicSubtitle)
              : l10n.admUploadNotEnabled,
          onTap: uploadSupported ? () => showUploadDialog(context, ref) : null,
        ),
        SettingsActionRow(
          icon: LucideIcons.tags,
          title: l10n.admReviewBeetsTaggingQueue,
          subtitle: l10n.admReviewBeetsTaggingQueueSubtitle,
          onTap: onOpenTaggingQueue,
        ),
      ],
    );
  }
}

class _OnzokuApiKeysView extends ConsumerWidget {
  const _OnzokuApiKeysView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    return SettingsEditorialList(
      children: [
        SettingsActionRow(
          icon: LucideIcons.keyRound,
          iconColor: c.accent,
          title: l10n.admManagePersonalApiKeys,
          subtitle: l10n.admManagePersonalApiKeysSubtitle,
          onTap: () => unawaited(showPersonalApiKeysDialog(context)),
        ),
      ],
    );
  }
}

class _OnzokuManagerSubPage extends ConsumerWidget {
  const _OnzokuManagerSubPage({required this.area, required this.body});

  final OnzokuManagerArea area;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final customTitleBar = isDesktopCustomTitleBarActive(ref);
    final content = ListView(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
      children: [body],
    );
    return SettingsLayoutScope(
      isDesktop: false,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: customTitleBar
            ? null
            : AppBar(
                backgroundColor: c.bg,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  tooltip: l10n.commonBack,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                title: Text(area.localizedLabel(l10n)),
              ),
        body: customTitleBar
            ? Column(
                children: [
                  DesktopStandaloneTitleBar(
                    leading: const ServerBrandIcon(isOnzoku: true, size: 18),
                    title: area.localizedLabel(l10n),
                    onBack: () => Navigator.of(context).pop(),
                    backTooltip: l10n.commonBack,
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
    );
  }
}

class _OnzokuRailItem extends StatelessWidget {
  const _OnzokuRailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1.5),
      child: Material(
        color: selected ? c.accent.withValues(alpha: 0.13) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? c.accent : c.dim,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? c.text : c.text.withValues(alpha: 0.85),
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
