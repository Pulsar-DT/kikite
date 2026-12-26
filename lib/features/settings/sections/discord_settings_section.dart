import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/desktop/discord_rpc_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../desktop_settings_section.dart';
import '../qr_code_widget.dart';
import '../settings_widgets.dart';

/// Unified Discord settings section:
/// - Server-side Discord Presence (when connected to Onzoku)
/// - Desktop Rich Presence via Local IPC (on desktop OS)
class DiscordSettingsSection extends ConsumerWidget {
  const DiscordSettingsSection({
    super.key,
    this.showServer = true,
    this.showLocal = true,
  });

  final bool showServer;
  final bool showLocal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final srv = ref.watch(activeServerProvider);
    final showServerDiscord = showServer && srv != null && srv.isOnzoku;
    final showDesktopDiscord = showLocal && isDesktopOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showServerDiscord) const _ServerDiscordPresenceSection(),
        if (showDesktopDiscord)
          _DesktopDiscordRpcSection(
            topPadding: showServerDiscord ? 24 : 12,
          ),
      ],
    );
  }
}

class _DesktopDiscordRpcSection extends ConsumerWidget {
  const _DesktopDiscordRpcSection({this.topPadding = 12});

  final double topPadding;

  Future<void> _editDiscordClientId(
    BuildContext context,
    WidgetRef ref,
    String currentId,
  ) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => DiscordClientIdDialog(initialId: currentId),
    );
    if (saved != null && context.mounted) {
      await ref.read(settingsProvider.notifier).setDiscordClientId(saved);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final displayType = const [0, 1, 2].contains(settings.discordDisplayType)
        ? settings.discordDisplayType
        : 0;
    final activityType =
        const [0, 2, 3, 5].contains(settings.discordActivityType)
        ? settings.discordActivityType
        : 2;

    return SettingsEditorialList(
      subheading: l10n.settingsDesktopRichPresenceHeading,
      topPadding: topPadding,
      children: [
        SettingsToggleRow(
          icon: LucideIcons.radio,
          iconColor: settings.discordRpcEnabled ? c.accent : c.dim,
          title: l10n.settingsCategoryDiscord,
          subtitle: l10n.settingsDiscordRpcSubtitle,
          value: settings.discordRpcEnabled,
          onChanged: (v) => unawaited(notifier.setDiscordRpcEnabled(v)),
        ),
        if (settings.discordRpcEnabled) ...[
          SettingsToggleRow(
            icon: LucideIcons.pause,
            title: l10n.settingsShowWhenPaused,
            subtitle: l10n.settingsShowWhenPausedSubtitle,
            value: settings.discordShowWhenPaused,
            onChanged: (v) => unawaited(notifier.setDiscordShowWhenPaused(v)),
          ),
          SettingsToggleRow(
            icon: LucideIcons.clock,
            title: l10n.settingsShowTimestamps,
            subtitle: l10n.settingsShowTimestampsSubtitle,
            value: settings.discordShowTimestamps,
            onChanged: (v) => unawaited(notifier.setDiscordShowTimestamps(v)),
          ),
          SettingsControlRow(
            title: l10n.settingsDiscordStatusDisplay,
            subtitle: l10n.settingsDiscordStatusDisplaySubtitle,
            desktopControlWidth: 240,
            control: DropdownButtonFormField<int>(
              key: ValueKey('desktop-discord-display-$displayType'),
              initialValue: displayType,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 0,
                  child: Text(l10n.setBDiscordDisplayAppName),
                ),
                DropdownMenuItem(
                  value: 2,
                  child: Text(l10n.setBDiscordDisplaySongTitle),
                ),
                DropdownMenuItem(
                  value: 1,
                  child: Text(l10n.setBDiscordDisplayArtistName),
                ),
              ],
              onChanged: (v) {
                if (v != null) {
                  unawaited(notifier.setDiscordDisplayType(v));
                }
              },
            ),
          ),
          SettingsControlRow(
            title: l10n.settingsActivityType,
            subtitle: l10n.settingsActivityTypeSubtitle,
            desktopControlWidth: 240,
            control: DropdownButtonFormField<int>(
              key: ValueKey('desktop-discord-activity-$activityType'),
              initialValue: activityType,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 2,
                  child: Text(l10n.setBDiscordActivityListening),
                ),
                DropdownMenuItem(
                  value: 0,
                  child: Text(l10n.setBDiscordActivityPlaying),
                ),
                DropdownMenuItem(
                  value: 3,
                  child: Text(l10n.setBDiscordActivityWatching),
                ),
                DropdownMenuItem(
                  value: 5,
                  child: Text(l10n.setBDiscordActivityCompeting),
                ),
              ],
              onChanged: (v) {
                if (v != null) {
                  unawaited(notifier.setDiscordActivityType(v));
                }
              },
            ),
          ),
          SettingsControlRow(
            title: l10n.settingsCoverArtSource,
            subtitle: switch (settings.discordImagePriority) {
              DiscordImagePriority.server =>
                l10n.setBDiscordCoverArtServerLocal,
              DiscordImagePriority.musicbrainz =>
                l10n.setBDiscordCoverArtMusicBrainz,
              DiscordImagePriority.none => l10n.setBDiscordCoverArtNone,
            },
            desktopControlWidth: 240,
            control: DropdownButtonFormField<DiscordImagePriority>(
              key: ValueKey(
                'desktop-discord-image-priority-${settings.discordImagePriority.name}',
              ),
              initialValue: settings.discordImagePriority,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                for (final p in DiscordImagePriority.values)
                  DropdownMenuItem(
                    value: p,
                    child: Text(switch (p) {
                      DiscordImagePriority.server =>
                        l10n.setBDiscordImagePriorityServer,
                      DiscordImagePriority.musicbrainz =>
                        l10n.setBDiscordImagePriorityMbz,
                      DiscordImagePriority.none => l10n.ambienceOff,
                    }),
                  ),
              ],
              onChanged: (v) {
                if (v != null) {
                  unawaited(notifier.setDiscordImagePriority(v));
                }
              },
            ),
          ),
          SettingsActionRow(
            icon: LucideIcons.keyRound,
            title: l10n.settingsDiscordClientId,
            subtitle: settings.discordClientId,
            trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
            onTap: () => unawaited(
              _editDiscordClientId(context, ref, settings.discordClientId),
            ),
          ),
        ],
      ],
    );
  }
}

class _ServerDiscordPresenceSection extends ConsumerStatefulWidget {
  const _ServerDiscordPresenceSection();

  @override
  ConsumerState<_ServerDiscordPresenceSection> createState() =>
      _ServerDiscordPresenceSectionState();
}

class _ServerDiscordPresenceSectionState
    extends ConsumerState<_ServerDiscordPresenceSection> {
  static const String _devToolsSnippet =
      "window.webpackChunkdiscord_app.push([[Math.random()],{},e=>{for(const m of Object.values(e.c)){const t=m?.exports?.default?.getToken?.()||m?.exports?.getToken?.();if(typeof t==='string'&&t.length>20){copy(t);console.log('Discord token copied to clipboard!');break}}}]);";

  final TextEditingController _tokenCtrl = TextEditingController();
  OnzokuDiscordPresenceConfig? _config;
  bool _loading = true;
  bool _saving = false;
  bool _obscureToken = true;
  bool _showTokenHelp = false;
  bool _copiedSnippet = false;
  String? _loadError;
  String? _loadedServerId;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadedServerId = ref.read(activeServerProvider)?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _loadSeq++;
    _tokenCtrl.dispose();
    super.dispose();
  }

  static String _sanitizeToken(String raw) {
    var s = raw.trim();
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      s = s.substring(1, s.length - 1).trim();
    }
    if (s.toLowerCase().startsWith('bearer ')) {
      s = s.substring(7).trim();
    }
    return s;
  }

  Future<void> _pasteTokenFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final cleaned = _sanitizeToken(data?.text ?? '');
    if (cleaned.isEmpty) return;
    _tokenCtrl.text = cleaned;
    _tokenCtrl.selection = TextSelection.collapsed(offset: cleaned.length);
  }

  Future<void> _copyDevToolsSnippet() async {
    await Clipboard.setData(const ClipboardData(text: _devToolsSnippet));
    if (!mounted) return;
    setState(() => _copiedSnippet = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedSnippet = false);
    });
  }

  Future<void> _openQrLoginDialog() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return;
    final completed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _DiscordQrLoginDialog(client: client),
    );
    if (completed == true && mounted) {
      await _load();
    }
  }

  Future<void> _editClientId(String currentId) async {
    final serverId = ref.read(activeServerProvider)?.id;
    final saved = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => DiscordClientIdDialog(
        initialId: currentId,
        title: dialogCtx.l10n.settingsDiscordAppClientId,
      ),
    );
    if (saved != null &&
        mounted &&
        ref.read(activeServerProvider)?.id == serverId) {
      final trimmed = saved.trim();
      await _update(
        clientId: trimmed.isEmpty ? DiscordRpcConfig.defaultClientId : trimmed,
      );
    }
  }

  Future<void> _load({bool serverChanged = false}) async {
    final seq = ++_loadSeq;
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    final changed = serverChanged || srv?.id != _loadedServerId;
    _loadedServerId = srv?.id;
    if (changed) {
      _tokenCtrl.clear();
    }
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _saving = false;
          _config = null;
          _loadError = null;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        if (changed) {
          _config = null;
        }
        _loading = true;
        _saving = false;
        _loadError = null;
      });
    }
    try {
      final cfg = await client.getOnzokuDiscordPresence();
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _config = cfg;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loading = false;
        _loadError = e is SubsonicException ? e.message : '$e';
      });
    }
  }

  Future<void> _update({
    bool? enabled,
    String? token,
    bool clearToken = false,
    bool? showWhenPaused,
    int? displayType,
    int? activityType,
    bool? showTimestamps,
    String? imagePriority,
    String? clientId,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return;
    final seq = ++_loadSeq;
    setState(() {
      _loading = false;
      _saving = true;
      _loadError = null;
    });
    try {
      final updated = await client.updateOnzokuDiscordPresence(
        enabled: enabled,
        token: token,
        clearToken: clearToken,
        showWhenPaused: showWhenPaused,
        displayType: displayType,
        activityType: activityType,
        showTimestamps: showTimestamps,
        imagePriority: imagePriority,
        clientId: clientId,
      );
      if (!mounted || seq != _loadSeq) return;
      if (token != null) {
        _tokenCtrl.clear();
      }
      setState(() {
        _config = updated;
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loadError = e is SubsonicException ? e.message : '$e';
      });
    } finally {
      if (mounted && seq == _loadSeq) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _removeToken() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return;
    final seq = ++_loadSeq;
    setState(() {
      _loading = false;
      _saving = true;
      _loadError = null;
    });
    try {
      await client.deleteOnzokuDiscordPresence();
      if (!mounted || seq != _loadSeq) return;
      _tokenCtrl.clear();
      setState(() {
        final prev = _config ?? const OnzokuDiscordPresenceConfig();
        _config = prev.copyWith(
          enabled: false,
          hasToken: false,
          status: 'disabled',
          lastError: '',
        );
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loadError = e is SubsonicException ? e.message : '$e';
      });
    } finally {
      if (mounted && seq == _loadSeq) {
        setState(() => _saving = false);
      }
    }
  }

  void _saveManualToken() {
    final trimmed = _sanitizeToken(_tokenCtrl.text);
    if (trimmed.isEmpty) return;
    unawaited(_update(token: trimmed, enabled: true));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);
    if (srv?.id != _loadedServerId) {
      _loadSeq++;
      _loadedServerId = srv?.id;
      _config = null;
      _loadError = null;
      _loading = srv != null && srv.isOnzoku;
      _saving = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tokenCtrl.clear();
          unawaited(_load(serverChanged: true));
        }
      });
    }

    final cfg = _config ?? const OnzokuDiscordPresenceConfig();
    final statusLower = cfg.status.toLowerCase();
    final (statusLabel, statusColor) = switch (statusLower) {
      'connected' => (l10n.settingsConnected, c.ok),
      'connecting' => (l10n.setBDiscordStatusConnecting, c.warn),
      'idle' => (l10n.setBDiscordStatusIdle, c.dim),
      'auth_failed' => (l10n.setBDiscordStatusTokenRejected, c.err),
      'error' => (l10n.setBDiscordStatusConnectionError, c.err),
      _ => (l10n.setBDiscordStatusDisabled, c.dim),
    };
    final pillColor = _loading ? c.dim : statusColor;
    final imagePriority = cfg.effectiveImagePriority;
    final controlsDisabled = _loading || _saving;

    return SettingsEditorialList(
      subheading: l10n.settingsServerDiscordHeading,
      topPadding: 12,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Container(
                          key: const Key('settings-server-discord-status-pill'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: pillColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: pillColor.withValues(alpha: 0.32),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: pillColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                _loading
                                    ? l10n.setBDiscordCheckingStatus
                                    : statusLabel,
                                style: TextStyle(
                                  color: pillColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_loading && cfg.hasToken)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.shieldCheck,
                                size: 14,
                                color: c.ok,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.setBDiscordTokenSaved,
                                style: TextStyle(
                                  color: c.ok,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('settings-server-discord-refresh-button'),
                    tooltip: l10n.commonRefresh,
                    visualDensity: VisualDensity.compact,
                    onPressed: controlsDisabled
                        ? null
                        : () => unawaited(_load()),
                    icon: controlsDisabled
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
                  ),
                ],
              ),
              if (cfg.lastError.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  cfg.lastError,
                  style: TextStyle(color: c.err, fontSize: 12),
                ),
              ],
              if (_loadError != null && _loadError!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _loadError!,
                  style: TextStyle(color: c.err, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        SettingsToggleRow(
          key: const Key('settings-server-discord-enabled-switch'),
          icon: LucideIcons.radio,
          iconColor: cfg.enabled ? c.accent : c.dim,
          title: l10n.settingsEnableServerDiscord,
          subtitle: l10n.settingsEnableServerDiscordSubtitle,
          value: cfg.enabled,
          onChanged: controlsDisabled
              ? null
              : (v) => unawaited(_update(enabled: v)),
        ),
        if (cfg.enabled) ...[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      key: const Key('settings-server-discord-qr-button'),
                      onPressed: controlsDisabled
                          ? null
                          : () => unawaited(_openQrLoginDialog()),
                      icon: const Icon(LucideIcons.qrCode, size: 16),
                      label: Text(
                        cfg.hasToken
                            ? l10n.setBDiscordReconnectQr
                            : l10n.setBDiscordSignInQr,
                      ),
                    ),
                    if (cfg.hasToken)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.err,
                          side: BorderSide(color: c.err.withValues(alpha: 0.45)),
                        ),
                        onPressed: controlsDisabled
                            ? null
                            : () => unawaited(_removeToken()),
                        icon: const Icon(LucideIcons.trash2, size: 14),
                        label: Text(l10n.commonDisconnect),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('settings-server-discord-token-field'),
                        controller: _tokenCtrl,
                        obscureText: _obscureToken,
                        enabled: !controlsDisabled,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: cfg.hasToken
                              ? l10n.setBDiscordTokenHintReplace
                              : l10n.setBDiscordTokenHintManual,
                          suffixIcon: IconButton(
                            tooltip: _obscureToken
                                ? l10n.setBDiscordShowToken
                                : l10n.setBDiscordHideToken,
                            onPressed: () =>
                                setState(() => _obscureToken = !_obscureToken),
                            icon: Icon(
                              _obscureToken
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 16,
                            ),
                          ),
                        ),
                        onSubmitted: (_) => _saveManualToken(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const Key('settings-server-discord-paste-button'),
                      onPressed: controlsDisabled
                          ? null
                          : () => unawaited(_pasteTokenFromClipboard()),
                      child: Text(l10n.setBPaste),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: controlsDisabled ? null : _saveManualToken,
                      child: Text(l10n.commonSave),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () =>
                      setState(() => _showTokenHelp = !_showTokenHelp),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showTokenHelp
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 14,
                          color: c.dim,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.setBDiscordHowToGetToken,
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showTokenHelp) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.setBDiscordTokenHelpSteps,
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const Key(
                            'settings-server-discord-copy-snippet-button',
                          ),
                          onPressed: () => unawaited(_copyDevToolsSnippet()),
                          icon: Icon(
                            _copiedSnippet
                                ? LucideIcons.check
                                : LucideIcons.copy,
                            size: 14,
                          ),
                          label: Text(
                            _copiedSnippet
                                ? l10n.setBDiscordCopiedSnippet
                                : l10n.setBDiscordCopySnippet,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  l10n.setBDiscordServerExplanation,
                  style: TextStyle(color: c.dim, fontSize: 11.5, height: 1.35),
                ),
              ],
            ),
          ),
          SettingsToggleRow(
            icon: LucideIcons.pause,
            title: l10n.settingsShowWhenPaused,
            subtitle: l10n.settingsShowWhenPausedSubtitle,
            value: cfg.showWhenPaused,
            onChanged: controlsDisabled
                ? null
                : (v) => unawaited(_update(showWhenPaused: v)),
          ),
          SettingsToggleRow(
            icon: LucideIcons.clock,
            title: l10n.settingsShowTimestamps,
            subtitle: l10n.settingsShowTimestampsSubtitle,
            value: cfg.showTimestamps,
            onChanged: controlsDisabled
                ? null
                : (v) => unawaited(_update(showTimestamps: v)),
          ),
          SettingsControlRow(
            title: l10n.settingsStatusDisplayText,
            subtitle: l10n.settingsDiscordStatusDisplaySubtitle,
            desktopControlWidth: 240,
            control: DropdownButtonFormField<int>(
              key: ValueKey(
                'server-discord-display-$_loadedServerId-${cfg.displayType}',
              ),
              initialValue: const [0, 1, 2].contains(cfg.displayType)
                  ? cfg.displayType
                  : 0,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 0,
                  child: Text(l10n.setBDiscordDisplayAppName),
                ),
                DropdownMenuItem(
                  value: 2,
                  child: Text(l10n.setBDiscordDisplaySongTitle),
                ),
                DropdownMenuItem(
                  value: 1,
                  child: Text(l10n.setBDiscordDisplayArtistName),
                ),
              ],
              onChanged: controlsDisabled
                  ? null
                  : (v) {
                      if (v != null) {
                        unawaited(_update(displayType: v));
                      }
                    },
            ),
          ),
          SettingsControlRow(
            title: l10n.settingsActivityType,
            subtitle: l10n.settingsActivityTypeSubtitle,
            desktopControlWidth: 240,
            control: DropdownButtonFormField<int>(
              key: ValueKey(
                'server-discord-activity-$_loadedServerId-${cfg.activityType}',
              ),
              initialValue: const [0, 2, 3, 5].contains(cfg.activityType)
                  ? cfg.activityType
                  : 2,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 2,
                  child: Text(l10n.setBDiscordActivityListening),
                ),
                DropdownMenuItem(
                  value: 0,
                  child: Text(l10n.setBDiscordActivityPlaying),
                ),
                DropdownMenuItem(
                  value: 3,
                  child: Text(l10n.setBDiscordActivityWatching),
                ),
                DropdownMenuItem(
                  value: 5,
                  child: Text(l10n.setBDiscordActivityCompeting),
                ),
              ],
              onChanged: controlsDisabled
                  ? null
                  : (v) {
                      if (v != null) {
                        unawaited(_update(activityType: v));
                      }
                    },
            ),
          ),
          SettingsControlRow(
            title: l10n.settingsCoverArtSource,
            subtitle: switch (imagePriority) {
              DiscordImagePriority.server =>
                l10n.setBDiscordCoverArtServerRemote,
              DiscordImagePriority.musicbrainz =>
                l10n.setBDiscordCoverArtMusicBrainz,
              DiscordImagePriority.none => l10n.setBDiscordCoverArtNone,
            },
            desktopControlWidth: 240,
            control: DropdownButtonFormField<DiscordImagePriority>(
              key: ValueKey(
                'server-discord-image-priority-$_loadedServerId-${imagePriority.name}',
              ),
              initialValue: imagePriority,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                for (final p in DiscordImagePriority.values)
                  DropdownMenuItem(
                    value: p,
                    child: Text(switch (p) {
                      DiscordImagePriority.server =>
                        l10n.setBDiscordImagePriorityServer,
                      DiscordImagePriority.musicbrainz =>
                        l10n.setBDiscordImagePriorityMbz,
                      DiscordImagePriority.none => l10n.ambienceOff,
                    }),
                  ),
              ],
              onChanged: controlsDisabled
                  ? null
                  : (v) {
                      if (v != null) {
                        unawaited(_update(imagePriority: v.id));
                      }
                    },
            ),
          ),
          SettingsActionRow(
            icon: LucideIcons.keyRound,
            title: l10n.settingsDiscordAppClientId,
            subtitle: cfg.effectiveClientId,
            trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
            onTap: controlsDisabled
                ? null
                : () => unawaited(_editClientId(cfg.effectiveClientId)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.users, size: 16, color: c.dim),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.setBDiscordListenAlongHint,
                    style: TextStyle(color: c.dim, fontSize: 12, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DiscordQrLoginDialog extends StatefulWidget {
  const _DiscordQrLoginDialog({required this.client});

  final SubsonicClient client;

  @override
  State<_DiscordQrLoginDialog> createState() => _DiscordQrLoginDialogState();
}

class _DiscordQrLoginDialogState extends State<_DiscordQrLoginDialog> {
  static const int _maxConsecutivePollErrors = 3;

  OnzokuDiscordQrSession? _session;
  bool _starting = true;
  String? _error;
  Timer? _pollTimer;
  bool _polling = false;
  bool _completed = false;
  int _consecutivePollErrors = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  void _cancelSessionIfActive(OnzokuDiscordQrSession? sess) {
    if (sess != null &&
        sess.sessionId.isNotEmpty &&
        !_completed &&
        !sess.isTerminal) {
      unawaited(
        widget.client
            .cancelOnzokuDiscordQrLogin(sess.sessionId)
            .catchError((Object _) {}),
      );
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _cancelSessionIfActive(_session);
    super.dispose();
  }

  Future<void> _start() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _consecutivePollErrors = 0;
    final previous = _session;
    _session = null;
    _cancelSessionIfActive(previous);
    if (mounted) {
      setState(() {
        _starting = true;
        _error = null;
        _session = null;
      });
    }
    try {
      final sess = await widget.client.startOnzokuDiscordQrLogin();
      if (!mounted) {
        _cancelSessionIfActive(sess);
        return;
      }
      setState(() {
        _session = sess;
        _starting = false;
        _error = sess.error.isNotEmpty ? sess.error : null;
      });
      if (sess.sessionId.isNotEmpty && !sess.isTerminal) {
        _pollTimer = Timer.periodic(
          const Duration(seconds: 2),
          (_) => unawaited(_poll()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = e is SubsonicException ? e.message : '$e';
      });
    }
  }

  bool _isTerminalPollError(Object error) {
    if (error is SubsonicException) {
      if (error.isAuthError || error.isPermissionError) return true;
      if (error.code == 70 ||
          error.code == 400 ||
          error.code == 401 ||
          error.code == 403 ||
          error.code == 404 ||
          error.code == 410) {
        return true;
      }
    }
    return false;
  }

  Future<void> _poll() async {
    final sess = _session;
    if (_polling || _completed || sess == null || sess.sessionId.isEmpty) {
      return;
    }
    _polling = true;
    try {
      final next = await widget.client.getOnzokuDiscordQrStatus(sess.sessionId);
      if (!mounted || _session?.sessionId != sess.sessionId) return;
      _consecutivePollErrors = 0;
      setState(() {
        _session = next;
        _error = next.error.isNotEmpty ? next.error : null;
      });
      if (next.isCompleted) {
        _completed = true;
        _pollTimer?.cancel();
        _pollTimer = null;
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (mounted) Navigator.of(context).pop(true);
        });
      } else if (next.isTerminal) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    } catch (e) {
      if (!mounted || _session?.sessionId != sess.sessionId) return;
      _consecutivePollErrors++;
      if (_isTerminalPollError(e) ||
          _consecutivePollErrors >= _maxConsecutivePollErrors) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
      setState(() {
        _error = e is SubsonicException ? e.message : '$e';
      });
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final sess = _session;
    final statusLower = (sess?.status ?? '').toLowerCase();
    final isScanned =
        statusLower == 'scanned' ||
        statusLower == 'pending_confirm' ||
        statusLower == 'confirming';
    final isCompleted = sess?.isCompleted ?? false;
    final isExpired = statusLower == 'expired';
    final isFailed =
        _error != null ||
        statusLower == 'error' ||
        statusLower == 'failed' ||
        statusLower == 'cancelled' ||
        statusLower == 'canceled';

    final String statusMessage;
    final Color statusColor;
    if (_starting) {
      statusMessage = l10n.setBDiscordQrStarting;
      statusColor = c.dim;
    } else if (isCompleted) {
      statusMessage = (sess?.username ?? '').isNotEmpty
          ? l10n.setBDiscordQrConnectedAs(sess!.username)
          : l10n.setBDiscordQrConnected;
      statusColor = c.ok;
    } else if (isScanned) {
      statusMessage = (sess?.username ?? '').isNotEmpty
          ? l10n.setBDiscordQrConfirmAs(sess!.username)
          : l10n.setBDiscordQrConfirm;
      statusColor = c.accent;
    } else if (isExpired) {
      statusMessage = l10n.setBDiscordQrExpired;
      statusColor = c.warn;
    } else if (isFailed) {
      statusMessage = _error?.isNotEmpty == true
          ? _error!
          : l10n.setBDiscordQrFailed;
      statusColor = c.err;
    } else {
      statusMessage = l10n.setBDiscordQrScanPrompt;
      statusColor = c.text;
    }

    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.setBDiscordSignInQr),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_starting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(),
              )
            else if (isCompleted)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Icon(LucideIcons.circleCheck, size: 56, color: c.ok),
              )
            else if (sess != null &&
                sess.qrUrl.isNotEmpty &&
                !isExpired &&
                !isFailed)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: QrCodeWidget(data: sess.qrUrl, size: 210),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Icon(
                  isExpired ? LucideIcons.clock : LucideIcons.circleAlert,
                  size: 44,
                  color: isExpired ? c.warn : c.err,
                ),
              ),
            const SizedBox(height: 16),
            Text(
              statusMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: statusColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (!_starting && !isCompleted && !isExpired && !isFailed) ...[
              const SizedBox(height: 6),
              Text(
                l10n.setBDiscordQrInstructions,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (isExpired || isFailed)
          FilledButton.tonal(
            onPressed: _starting ? null : () => unawaited(_start()),
            child: Text(l10n.setBTryAgain),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_completed),
          child: Text(isCompleted ? l10n.commonDone : l10n.commonCancel),
        ),
      ],
    );
  }
}
