import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import 'admin_integrations_transcode_views.dart';
import 'admin_logs_view.dart';
import 'admin_lyrics_view.dart';
import 'admin_overview_scan_views.dart';
import 'admin_users_keys_views.dart';

enum AdminArea {
  overview('Overview', LucideIcons.layoutGrid),
  scan('Scan', LucideIcons.refreshCw),
  users('Users', LucideIcons.users),
  keys('Keys', LucideIcons.keyRound),
  integrations('Integrations', LucideIcons.plug),
  lyrics('Lyrics', LucideIcons.micVocal),
  transcode('Transcode', LucideIcons.slidersHorizontal),
  logs('Logs', LucideIcons.scrollText);

  const AdminArea(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Standalone native Onzoku admin surface covering all 7 admin areas while
/// preserving background playback cleanly.
class ServerAdminScreen extends ConsumerStatefulWidget {
  const ServerAdminScreen({super.key});

  @override
  ConsumerState<ServerAdminScreen> createState() => _ServerAdminScreenState();
}

class _ServerAdminScreenState extends ConsumerState<ServerAdminScreen> {
  AdminArea _area = AdminArea.overview;
  Timer? _scanPollTimer;
  bool _loading = true;
  String? _error;

  OnzokuServerInfo? _serverInfo;
  OnzokuScanStatus? _scanStatus;
  List<OnzokuLibraryItem> _libraries = const [];
  List<SubsonicUser> _users = const [];
  List<OnzokuApiKeyItem> _keys = const [];
  OnzokuIntegrationsStatus? _integrations;
  List<OnzokuLyricProviderItem> _lyricProviders = const [];
  OnzokuTranscodeList? _transcode;
  String _integrationsUser = '';

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
    _scanPollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final scanning = _scanStatus?.scanning == true;
      if (scanning ||
          _area == AdminArea.overview ||
          _area == AdminArea.scan) {
        unawaited(_refreshScanOnly());
      }
    });
  }

  @override
  void dispose() {
    _scanPollTimer?.cancel();
    super.dispose();
  }

  void _exitAdmin() {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/settings');
    }
  }

  Future<void> _refreshScanOnly() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || !mounted) return;
    try {
      final scan = await client.getOnzokuScanStatus();
      if (mounted) setState(() => _scanStatus = scan);
    } catch (_) {
      // Background poll failure surfaces on manual refresh.
    }
  }

  Future<void> _loadAll() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No active server connected.';
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        client.getOnzokuServerInfo(),
        client.getOnzokuScanStatus(),
        client.getOnzokuLibraries(),
        client.getUsers(),
        client.listOnzokuApiKeys(),
        client.getOnzokuIntegrations(user: _integrationsUser),
        client.getLyricProviders(),
        client.listOnzokuTranscodeProfiles(),
      ]);
      if (!mounted) return;
      setState(() {
        _serverInfo = results[0] as OnzokuServerInfo;
        _scanStatus = results[1] as OnzokuScanStatus;
        _libraries = results[2] as List<OnzokuLibraryItem>;
        _users = results[3] as List<SubsonicUser>;
        _keys = results[4] as List<OnzokuApiKeyItem>;
        _integrations = results[5] as OnzokuIntegrationsStatus;
        _lyricProviders = results[6] as List<OnzokuLyricProviderItem>;
        _transcode = results[7] as OnzokuTranscodeList;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  Widget _buildActiveArea(SubsonicClient? client, ServerConfig? srv) {
    if (client == null || srv == null) {
      return Center(
        child: Text(
          'No active Onzoku server connected.',
          style: TextStyle(color: context.colors.dim),
        ),
      );
    }
    return switch (_area) {
      AdminArea.overview => AdminOverviewTab(
        info: _serverInfo,
        scan: _scanStatus,
        loading: _loading,
        error: _error,
        onRefresh: _loadAll,
        onOpenScan: () => setState(() => _area = AdminArea.scan),
      ),
      AdminArea.scan => AdminScanTab(
        client: client,
        scan: _scanStatus,
        libraries: _libraries,
        onRefresh: _loadAll,
      ),
      AdminArea.users => AdminUsersTab(
        client: client,
        users: _users,
        libraries: _libraries,
        currentUsername: srv.username,
        onRefresh: _loadAll,
      ),
      AdminArea.keys => AdminKeysTab(
        client: client,
        keys: _keys,
        users: _users,
        onRefresh: _loadAll,
      ),
      AdminArea.integrations => AdminIntegrationsTab(
        client: client,
        users: _users,
        selectedUser: _integrationsUser,
        status: _integrations,
        onUserChanged: (u) {
          setState(() => _integrationsUser = u);
          unawaited(_loadAll());
        },
        onRefresh: _loadAll,
      ),
      AdminArea.lyrics => AdminLyricsTab(
        client: client,
        lyricProviders: _lyricProviders,
        onRefresh: _loadAll,
      ),
      AdminArea.transcode => AdminTranscodeTab(
        client: client,
        transcode: _transcode,
        users: _users,
        onRefresh: _loadAll,
      ),
      AdminArea.logs => AdminLogsTab(client: client),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final versionLabel = _serverInfo?.version.isNotEmpty == true
        ? _serverInfo!.version
        : (srv?.onzokuVersion.isNotEmpty == true
              ? srv!.onzokuVersion
              : (srv?.serverVersion ?? ''));

    if (!wide) {
      return Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.bg,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Exit admin',
            onPressed: _exitAdmin,
            icon: const Icon(LucideIcons.chevronLeft, size: 22),
          ),
          title: Row(
            children: [
              Image.asset(
                'assets/icons/onzoku.png',
                width: 20,
                height: 20,
                color: c.text,
                filterQuality: FilterQuality.medium,
              ),
              const SizedBox(width: 8),
              const Text('Onzoku Admin'),
              if (versionLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  versionLabel,
                  style: TextStyle(fontSize: 12, color: c.dim),
                ),
              ],
            ],
          ),
        ),
        body: Column(
          children: [
            SizedBox(
              height: 46,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.spaceMd,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: AdminArea.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final area = AdminArea.values[idx];
                  final selected = _area == area;
                  return ChoiceChip(
                    label: Text(area.label),
                    selected: selected,
                    onSelected: (_) => setState(() => _area = area),
                  );
                },
              ),
            ),
            Divider(color: c.line, height: 1),
            Expanded(child: _buildActiveArea(client, srv)),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 224,
              decoration: BoxDecoration(
                color: c.shellSurface,
                border: Border(right: BorderSide(color: c.line)),
              ),
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        Image.asset(
                          'assets/icons/onzoku.png',
                          width: 20,
                          height: 20,
                          color: c.text,
                          filterQuality: FilterQuality.medium,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Onzoku',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'admin',
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _exitAdmin,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(LucideIcons.chevronLeft, size: 16, color: c.accent),
                          const SizedBox(width: 6),
                          Text(
                            'Exit admin',
                            style: TextStyle(
                              color: c.accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(color: c.line, height: 18),
                  for (final area in AdminArea.values) ...[
                    _AdminNavItem(
                      area: area,
                      selected: _area == area,
                      onTap: () => setState(() => _area = area),
                    ),
                    const SizedBox(height: 3),
                  ],
                  const Spacer(),
                  if (srv != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.elevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: c.ok,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              versionLabel.isNotEmpty
                                  ? '${srv.name} · $versionLabel'
                                  : srv.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: c.text),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: _buildActiveArea(client, srv)),
          ],
        ),
      ),
    );
  }
}

class _AdminNavItem extends StatelessWidget {
  const _AdminNavItem({
    required this.area,
    required this.selected,
    required this.onTap,
  });

  final AdminArea area;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(
                area.icon,
                size: 16,
                color: selected ? c.accent : c.dim,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  area.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? c.accent : c.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
