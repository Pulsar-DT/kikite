import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
  upload(
    id: 'upload',
    label: 'Uploads & Ingest',
    subtitle: 'Upload audio files, archives & import into your library',
    description:
        'Upload music files or archives directly to your Onzoku server and route them through your library or Beets tagging pipeline.',
    icon: LucideIcons.upload,
  ),
  tagging(
    id: 'tagging',
    label: 'Tagging & Beets',
    subtitle: 'Beets review queue, per-track diffs & library tag editor',
    description:
        'Review matched Beets candidates with full per-track tag diffs, auto-tag imports, and edit metadata across songs, albums, and artists.',
    icon: LucideIcons.tags,
  ),
  sonic(
    id: 'sonic',
    label: 'Sonic Analysis',
    subtitle: '96-dim audio embeddings, mood/BPM stats & library analysis',
    description:
        'Inspect library acoustic coverage (mood, BPM, energy, brightness) and run Sonic Similarity analysis.',
    icon: LucideIcons.audioWaveform,
  ),
  lyrics(
    id: 'lyrics',
    label: 'Lyrics & Sync',
    subtitle: 'Provider priority, track lookup trace & synced lyrics editor',
    description:
        'Configure Onzoku lyrics providers, inspect lookup traces, and edit word/line-synced lyrics.',
    icon: LucideIcons.micVocal,
  ),
  integrations(
    id: 'integrations',
    label: 'Integrations',
    subtitle: 'ListenBrainz scrobbling & MusicBrainz enrichment',
    description:
        'Manage server-side ListenBrainz scrobbling, feedback sync, and MusicBrainz metadata enrichment.',
    icon: LucideIcons.plug,
  ),
  discord(
    id: 'discord',
    label: 'Discord Presence',
    subtitle: 'Server-side Discord gateway rich presence',
    description:
        'Broadcast playback from Onzoku directly to Discord without needing a desktop app open.',
    icon: LucideIcons.radio,
  ),
  apiKeys(
    id: 'keys',
    label: 'API Keys',
    subtitle: 'Generate and revoke personal Onzoku API keys',
    description:
        'Manage personal API keys for signing into Kikite clients, integrations, and automation.',
    icon: LucideIcons.keyRound,
  );

  const OnzokuManagerArea({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.description,
    required this.icon,
  });

  final String id;
  final String label;
  final String subtitle;
  final String description;
  final IconData icon;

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
    final guardBody = Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.serverOff, size: 36, color: c.dim),
            const SizedBox(height: 12),
            Text(
              'Not connected to an Onzoku server',
              style: TextStyle(
                color: c.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Connect to an Onzoku server to access tagging, uploads, Sonic analysis, and server tools.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.dim, fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _exitManager,
              child: const Text('Return to Kikite'),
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
                tooltip: 'Back',
                onPressed: _exitManager,
                icon: const Icon(LucideIcons.chevronLeft, size: 20),
              ),
              title: const Text('Onzoku Manager'),
            ),
      body: customTitleBar
          ? Column(
              children: [
                DesktopStandaloneTitleBar(
                  leading: const ServerBrandIcon(isOnzoku: true, size: 18),
                  title: 'Onzoku Manager',
                  onBack: _exitManager,
                  backTooltip: 'Back',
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
                        tooltip: 'Back to Kikite',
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
                              'Onzoku Manager',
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
                              label: area.label,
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
                        label: const Text('Back to Player'),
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
                              title: _selectedArea.label,
                              description: _selectedArea.description,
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
                      title: 'Onzoku Manager',
                      subtitle: srv.name,
                      onBack: _exitManager,
                      backTooltip: 'Back to Kikite',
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
                title: area.label,
                subtitle: area.subtitle,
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
                  tooltip: 'Back to Kikite',
                  onPressed: _exitManager,
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                title: Row(
                  children: [
                    ServerBrandIcon(isOnzoku: true, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Onzoku Manager',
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
                    title: 'Onzoku Manager',
                    subtitle: srv.name,
                    onBack: _exitManager,
                    backTooltip: 'Back to Kikite',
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
    final uploadSupported =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;
    final uploadLib = ref.watch(onzokuUploadLibraryProvider).asData?.value;

    return SettingsEditorialList(
      children: [
        SettingsActionRow(
          icon: LucideIcons.upload,
          iconColor: c.accent,
          title: 'Upload music files or archives',
          subtitle: uploadSupported
              ? (uploadLib != null && uploadLib.name.isNotEmpty
                    ? 'Target library: ${uploadLib.name}'
                    : 'Send audio files, folders, or zip/tar archives to Onzoku')
              : 'Upload is not enabled for your account on this server',
          onTap: uploadSupported ? () => showUploadDialog(context, ref) : null,
        ),
        SettingsActionRow(
          icon: LucideIcons.tags,
          title: 'Review Beets tagging queue',
          subtitle:
              'Inspect incoming uploads, compare per-track tag diffs, and apply matches',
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
    return SettingsEditorialList(
      children: [
        SettingsActionRow(
          icon: LucideIcons.keyRound,
          iconColor: c.accent,
          title: 'Manage personal API keys',
          subtitle:
              'Generate and revoke API keys for signing into Kikite clients and integrations',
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
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                title: Text(area.label),
              ),
        body: customTitleBar
            ? Column(
                children: [
                  DesktopStandaloneTitleBar(
                    leading: const ServerBrandIcon(isOnzoku: true, size: 18),
                    title: area.label,
                    onBack: () => Navigator.of(context).pop(),
                    backTooltip: 'Back',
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
