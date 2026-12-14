import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/display_topology.dart';
import '../../core/theme/tokens.dart';
import 'admin_integrations_transcode_views.dart';
import 'admin_logs_view.dart';
import 'admin_lyrics_view.dart';
import 'admin_overview_scan_views.dart';
import 'admin_settings_view.dart';
import 'admin_sonic_view.dart';
import 'admin_tagger_view.dart';
import 'admin_users_keys_views.dart';
import 'admin_widgets.dart';

enum AdminArea {
  overview('Overview', LucideIcons.layoutGrid),
  scan('Scan', LucideIcons.refreshCw),
  users('Users', LucideIcons.users),
  keys('Keys', LucideIcons.keyRound),
  integrations('Integrations', LucideIcons.plug),
  lyrics('Lyrics', LucideIcons.micVocal),
  tagger('Tagger', LucideIcons.tags),
  sonic('Sonic', LucideIcons.audioWaveform),
  transcode('Transcode', LucideIcons.slidersHorizontal),
  settings('Settings', LucideIcons.settings2),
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
  Duration? _scanPollInterval;
  bool _scanPollInFlight = false;
  bool _loading = true;
  String? _error;
  Map<AdminArea, String> _areaErrors = const {};

  OnzokuServerInfo? _serverInfo;
  OnzokuScanStatus? _scanStatus;
  List<OnzokuLibraryItem> _libraries = const [];
  List<SubsonicUser> _users = const [];
  List<OnzokuApiKeyItem> _keys = const [];
  OnzokuIntegrationsStatus? _integrations;
  OnzokuLyricProviders _lyricProvidersConfig = const OnzokuLyricProviders();
  TaggerStatus? _taggerStatus;
  List<TaggerQueueItem> _taggerQueue = const [];
  OnzokuSonicStatus? _sonicStatus;
  OnzokuTranscodeList? _transcode;
  OnzokuRuntimeSettings? _runtimeSettings;
  String _integrationsUser = '';

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
    _syncScanPollTimer();
  }

  @override
  void dispose() {
    _scanPollTimer?.cancel();
    super.dispose();
  }

  void _setArea(AdminArea area) {
    setState(() => _area = area);
    _syncScanPollTimer();
  }

  void _syncScanPollTimer() {
    final scanning = _scanStatus?.scanning == true;
    final Duration? desired = scanning
        ? const Duration(seconds: 2)
        : ((_area == AdminArea.overview || _area == AdminArea.scan)
              ? const Duration(seconds: 15)
              : null);
    if (desired == _scanPollInterval) return;
    _scanPollTimer?.cancel();
    _scanPollTimer = null;
    _scanPollInterval = desired;
    if (desired != null) {
      _scanPollTimer = Timer.periodic(
        desired,
        (_) => unawaited(_refreshScanOnly()),
      );
    }
  }

  void _exitAdmin() {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/settings');
    }
  }

  Future<void> _refreshScanOnly() async {
    if (_scanPollInFlight) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null || !mounted) return;
    _scanPollInFlight = true;
    try {
      final scan = await client.getOnzokuScanStatus();
      if (!mounted) return;
      final wasScanning = _scanStatus?.scanning == true;
      setState(() => _scanStatus = scan);
      if (wasScanning != scan.scanning) {
        _syncScanPollTimer();
      }
    } catch (_) {
      // Background poll failure surfaces on manual refresh.
    } finally {
      _scanPollInFlight = false;
    }
  }

  Future<T?> _guardEndpoint<T>(
    AdminArea area,
    Future<T> Function() call,
    Map<AdminArea, String> errors,
  ) async {
    try {
      return await call();
    } catch (e) {
      errors.putIfAbsent(area, () => '$e');
      return null;
    }
  }

  Future<void> _loadAll() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No active server connected.';
          _areaErrors = const {};
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    final areaErrors = <AdminArea, String>{};
    OnzokuServerInfo? serverInfo;
    OnzokuScanStatus? scanStatus;
    List<OnzokuLibraryItem>? libraries;
    List<SubsonicUser>? users;
    List<OnzokuApiKeyItem>? keys;
    OnzokuIntegrationsStatus? integrations;
    OnzokuLyricProviders? lyricProvidersConfig;
    TaggerStatus? taggerStatus;
    List<TaggerQueueItem>? taggerQueue;
    OnzokuSonicStatus? sonicStatus;
    OnzokuTranscodeList? transcode;
    OnzokuRuntimeSettings? runtimeSettings;

    await Future.wait<void>([
      _guardEndpoint(
        AdminArea.overview,
        client.getOnzokuServerInfo,
        areaErrors,
      ).then((v) => serverInfo = v),
      _guardEndpoint(
        AdminArea.scan,
        client.getOnzokuScanStatus,
        areaErrors,
      ).then((v) => scanStatus = v),
      _guardEndpoint(
        AdminArea.scan,
        client.getOnzokuLibraries,
        areaErrors,
      ).then((v) => libraries = v),
      _guardEndpoint(
        AdminArea.users,
        client.getUsers,
        areaErrors,
      ).then((v) => users = v),
      _guardEndpoint(
        AdminArea.keys,
        client.listOnzokuApiKeys,
        areaErrors,
      ).then((v) => keys = v),
      _guardEndpoint(
        AdminArea.integrations,
        () => client.getOnzokuIntegrations(user: _integrationsUser),
        areaErrors,
      ).then((v) => integrations = v),
      _guardEndpoint(
        AdminArea.lyrics,
        client.getLyricProvidersConfig,
        areaErrors,
      ).then((v) => lyricProvidersConfig = v),
      _guardEndpoint(
        AdminArea.tagger,
        client.getTaggerStatus,
        areaErrors,
      ).then((v) => taggerStatus = v),
      _guardEndpoint(
        AdminArea.tagger,
        client.getTaggerQueue,
        areaErrors,
      ).then((v) => taggerQueue = v),
      _guardEndpoint(
        AdminArea.sonic,
        client.getSonicStatus,
        areaErrors,
      ).then((v) => sonicStatus = v),
      _guardEndpoint(
        AdminArea.transcode,
        client.listOnzokuTranscodeProfiles,
        areaErrors,
      ).then((v) => transcode = v),
      _guardEndpoint(
        AdminArea.settings,
        client.getOnzokuSettings,
        areaErrors,
      ).then((v) => runtimeSettings = v),
    ]);

    if (!mounted) return;
    setState(() {
      if (serverInfo != null) _serverInfo = serverInfo;
      if (scanStatus != null) _scanStatus = scanStatus;
      if (libraries != null) _libraries = libraries!;
      if (users != null) _users = users!;
      if (keys != null) _keys = keys!;
      if (integrations != null) _integrations = integrations;
      if (lyricProvidersConfig != null) {
        _lyricProvidersConfig = lyricProvidersConfig!;
      }
      if (taggerStatus != null) _taggerStatus = taggerStatus;
      if (taggerQueue != null) _taggerQueue = taggerQueue!;
      if (sonicStatus != null) _sonicStatus = sonicStatus;
      if (transcode != null) _transcode = transcode;
      if (runtimeSettings != null) _runtimeSettings = runtimeSettings;
      _areaErrors = areaErrors;
      _error = areaErrors[AdminArea.overview];
      _loading = false;
    });
    _syncScanPollTimer();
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
    final areaError = _area == AdminArea.overview ? null : _areaErrors[_area];
    final content = switch (_area) {
      AdminArea.overview => AdminOverviewTab(
        info: _serverInfo,
        scan: _scanStatus,
        loading: _loading,
        error: _error,
        onRefresh: _loadAll,
        onOpenScan: () => _setArea(AdminArea.scan),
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
        onCurrentUserRenamed: (newUsername) =>
            ref.read(serversProvider.notifier).updateActiveUsername(newUsername),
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
        lyricProviders: _lyricProvidersConfig.providers,
        allowByModel: _lyricProvidersConfig.allowByModel,
        onRefresh: _loadAll,
      ),
      AdminArea.tagger => AdminTaggerTab(
        client: client,
        status: _taggerStatus,
        queue: _taggerQueue,
        onRefresh: _loadAll,
      ),
      AdminArea.sonic => AdminSonicTab(
        client: client,
        status: _sonicStatus,
        loading: _loading,
        onStatusUpdated: (updated) {
          if (mounted) setState(() => _sonicStatus = updated);
        },
        onRefresh: _loadAll,
      ),
      AdminArea.transcode => AdminTranscodeTab(
        client: client,
        transcode: _transcode,
        users: _users,
        onRefresh: _loadAll,
      ),
      AdminArea.settings => AdminSettingsTab(
        client: client,
        settings: _runtimeSettings,
        loading: _loading,
        onSettingsUpdated: (updated) {
          if (mounted) setState(() => _runtimeSettings = updated);
        },
        onRefresh: _loadAll,
        onCapabilitiesChanged: () => ref
            .read(serversProvider.notifier)
            .refreshActiveStatus(fullProbe: true),
      ),
      AdminArea.logs => AdminLogsTab(client: client),
    };
    if (areaError == null) return content;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceLg,
            0,
          ),
          child: AdminErrorBanner(message: areaError, onRetry: _loadAll),
        ),
        Expanded(child: content),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    final topology = DisplayTopology.of(context);
    final wide = topology.screenSize.width >= 720 || topology.isBookMode;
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
              const Flexible(
                child: Text(
                  'Onzoku Admin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (versionLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: 0,
                  child: Text(
                    versionLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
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
                    avatar: Icon(
                      area.icon,
                      size: 15,
                      color: selected ? c.accent : c.dim,
                    ),
                    showCheckmark: false,
                    label: Text(area.label),
                    selected: selected,
                    onSelected: (_) => _setArea(area),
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

    final leftInset = MediaQuery.paddingOf(context).left;
    final navWidth = topology.isBookMode
        ? (topology.leftPaneWidth - leftInset).clamp(
            200.0,
            topology.screenSize.width,
          )
        : 224.0;
    Widget detailContent = _buildActiveArea(client, srv);
    if (topology.isUltraWide) {
      detailContent = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: detailContent,
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: navWidth,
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
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        for (final area in AdminArea.values) ...[
                          _AdminNavItem(
                            area: area,
                            selected: _area == area,
                            onTap: () => _setArea(area),
                          ),
                          const SizedBox(height: 3),
                        ],
                      ],
                    ),
                  ),
                  if (srv != null) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        versionLabel.isNotEmpty
                            ? '${srv.name} · $versionLabel'
                            : srv.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.faint),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (topology.isBookMode && topology.verticalHingeWidth > 0)
              SizedBox(width: topology.verticalHingeWidth),
            Expanded(child: detailContent),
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
