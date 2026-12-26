import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/lifecycle/power_lifecycle.dart';
import '../../core/theme/display_topology.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../shared/desktop_window_chrome.dart';
import 'admin_integrations_transcode_views.dart';
import 'admin_logs_view.dart';
import 'admin_overview_scan_views.dart';
import 'admin_settings_view.dart';
import 'admin_sonic_view.dart';
import 'admin_tagger_view.dart';
import 'admin_users_keys_views.dart';
import 'admin_widgets.dart';

enum AdminArea {
  overview(LucideIcons.layoutGrid),
  scan(LucideIcons.refreshCw),
  users(LucideIcons.users),
  keys(LucideIcons.keyRound),
  tagger(LucideIcons.tags),
  sonic(LucideIcons.audioWaveform),
  transcode(LucideIcons.slidersHorizontal),
  settings(LucideIcons.settings2),
  logs(LucideIcons.scrollText);

  const AdminArea(this.icon);
  final IconData icon;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    AdminArea.overview => l10n.admTabOverview,
    AdminArea.scan => l10n.uploadScan,
    AdminArea.users => l10n.admTabUsers,
    AdminArea.keys => l10n.admTabKeys,
    AdminArea.tagger => l10n.admTabTagger,
    AdminArea.sonic => l10n.admTabSonic,
    AdminArea.transcode => l10n.admTabTranscode,
    AdminArea.settings => l10n.navSettings,
    AdminArea.logs => l10n.admTabLogs,
  };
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
  LifecycleAwarePeriodicTimer? _scanPollTimer;
  Duration? _scanPollInterval;
  bool _scanPollInFlight = false;
  int _loadSeq = 0;
  bool _loading = true;
  bool _noServerError = false;
  String? _error;
  Map<AdminArea, String> _areaErrors = const {};

  OnzokuServerInfo? _serverInfo;
  OnzokuScanStatus? _scanStatus;
  List<OnzokuLibraryItem> _libraries = const [];
  List<SubsonicUser> _users = const [];
  List<OnzokuApiKeyItem> _keys = const [];
  TaggerStatus? _taggerStatus;
  OnzokuSonicStatus? _sonicStatus;
  OnzokuTranscodeList? _transcode;
  OnzokuRuntimeSettings? _runtimeSettings;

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
      _scanPollTimer = LifecycleAwarePeriodicTimer(
        foregroundInterval: desired,
        fireOnResume: true,
        onTick: () => unawaited(_refreshScanOnly()),
      )..start();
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
    if (!mounted) return;
    final seq = ++_loadSeq;
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _noServerError = true;
          _error = null;
          _areaErrors = const {};
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _noServerError = false;
      _error = null;
    });

    final areaErrors = <AdminArea, String>{};
    OnzokuServerInfo? serverInfo;
    OnzokuScanStatus? scanStatus;
    List<OnzokuLibraryItem>? libraries;
    List<SubsonicUser>? users;
    List<OnzokuApiKeyItem>? keys;
    TaggerStatus? taggerStatus;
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
        AdminArea.tagger,
        client.getTaggerStatus,
        areaErrors,
      ).then((v) => taggerStatus = v),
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

    if (!mounted || seq != _loadSeq) return;
    setState(() {
      if (serverInfo != null) _serverInfo = serverInfo;
      if (scanStatus != null) _scanStatus = scanStatus;
      if (libraries != null) _libraries = libraries!;
      if (users != null) _users = users!;
      if (keys != null) _keys = keys!;
      if (taggerStatus != null) _taggerStatus = taggerStatus;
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
    final l10n = context.l10n;
    if (client == null || srv == null) {
      return Center(
        child: Text(
          l10n.admNoActiveOnzokuServer,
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
        error: _noServerError ? l10n.admNoActiveServerConnected : _error,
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
        onCurrentUserRenamed: () {
          final notifier = ref.read(serversProvider.notifier);
          return (String newUsername) =>
              notifier.updateActiveUsername(newUsername);
        }(),
      ),
      AdminArea.keys => AdminKeysTab(
        client: client,
        keys: _keys,
        users: _users,
        onRefresh: _loadAll,
      ),
      AdminArea.tagger => AdminTaggerTab(
        client: client,
        status: _taggerStatus,
        onStatusUpdated: (updated) {
          if (mounted) setState(() => _taggerStatus = updated);
        },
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
        onCapabilitiesChanged: () {
          final notifier = ref.read(serversProvider.notifier);
          return () => notifier.refreshActiveStatus(fullProbe: true);
        }(),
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
    final l10n = context.l10n;
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    final customTitleBar = isDesktopCustomTitleBarActive(ref);
    final topology = DisplayTopology.of(context);
    final wide = topology.screenSize.width >= 720 || topology.isBookMode;
    final versionLabel = _serverInfo?.version.isNotEmpty == true
        ? _serverInfo!.version
        : (srv?.onzokuVersion.isNotEmpty == true
              ? srv!.onzokuVersion
              : (srv?.serverVersion ?? ''));

    if (!wide) {
      final narrowBody = Column(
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
                  label: Text(area.localizedLabel(l10n)),
                  selected: selected,
                  onSelected: (_) => _setArea(area),
                );
              },
            ),
          ),
          Divider(color: c.line, height: 1),
          Expanded(child: _buildActiveArea(client, srv)),
        ],
      );
      return Scaffold(
        backgroundColor: c.bg,
        appBar: customTitleBar
            ? null
            : AppBar(
                backgroundColor: c.bg,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  tooltip: l10n.admExitAdmin,
                  onPressed: _exitAdmin,
                  icon: const Icon(LucideIcons.chevronLeft, size: 22),
                ),
                title: Row(
                  children: [
                    OnzokuBrandMark(
                      size: 20,
                      color: c.text,
                      dotColor: c.accent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        l10n.admTitle,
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
        body: customTitleBar
            ? Column(
                children: [
                  DesktopStandaloneTitleBar(
                    leading: OnzokuBrandMark(
                      size: 18,
                      color: c.text,
                      dotColor: c.accent,
                    ),
                    title: l10n.admTitle,
                    subtitle: versionLabel.isNotEmpty ? versionLabel : null,
                    onBack: _exitAdmin,
                    backTooltip: l10n.admExitAdmin,
                  ),
                  Expanded(child: narrowBody),
                ],
              )
            : narrowBody,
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

    final wideBody = Row(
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
              if (!customTitleBar) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      OnzokuBrandMark(
                        size: 20,
                        color: c.text,
                        dotColor: c.accent,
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
                        l10n.admHeaderAdminBadge,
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
                          l10n.admExitAdmin,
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
              ],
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
    );

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: customTitleBar
            ? Column(
                children: [
                  DesktopStandaloneTitleBar(
                    leading: OnzokuBrandMark(
                      size: 18,
                      color: c.text,
                      dotColor: c.accent,
                    ),
                    title: l10n.admTitle,
                    subtitle: versionLabel.isNotEmpty ? versionLabel : srv?.name,
                    onBack: _exitAdmin,
                    backTooltip: l10n.admExitAdmin,
                  ),
                  Expanded(child: wideBody),
                ],
              )
            : wideBody,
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
    final l10n = context.l10n;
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
                  area.localizedLabel(l10n),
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
