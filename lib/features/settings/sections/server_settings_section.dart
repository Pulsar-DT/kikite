import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/routing/deep_link.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../../core/web/web_settings.dart';
import '../../../l10n/l10n.dart';
import '../../shares/shares_sheet.dart';
import '../../upload/upload_sheet.dart';
import '../settings_widgets.dart';
import 'local_library_settings_section.dart';

/// Opens the Onzoku personal API keys management dialog.
Future<void> showPersonalApiKeysDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _PersonalApiKeysDialog(),
  );
}

class ServerSettingsSection extends ConsumerStatefulWidget {
  const ServerSettingsSection({super.key, this.onOpenLocalLibrary});

  final VoidCallback? onOpenLocalLibrary;

  @override
  ConsumerState<ServerSettingsSection> createState() =>
      _ServerSettingsSectionState();
}

class _ServerSettingsSectionState extends ConsumerState<ServerSettingsSection> {
  bool _openingInApp = false;

  Future<void> _openInKikiteApp(ServerConfig srv) async {
    if (_openingInApp) return;
    setState(() => _openingInApp = true);
    try {
      String? apiKey;
      if (srv.authMode == AuthMode.apiKey && srv.credential.trim().isNotEmpty) {
        apiKey = srv.credential.trim();
      } else if (srv.isOnzoku && srv.isAdmin) {
        final client = ref.read(subsonicClientProvider);
        if (client != null) {
          try {
            final minted = await client.createOnzokuApiKey(
              name: 'Kikite App (from Web)',
              user: srv.username,
            );
            if (minted.key.trim().isNotEmpty) {
              apiKey = minted.key.trim();
            }
          } catch (_) {
            // Fall back cleanly to URL + name without an API key.
          }
        }
      }
      final uri = buildKikiteAddServerDeepLinkUri(
        url: srv.baseUrl,
        name: srv.name,
        apiKey: apiKey,
        username: srv.username,
      );
      openExternalUrl(uri.toString());
    } finally {
      if (mounted) {
        setState(() => _openingInApp = false);
      }
    }
  }

  void _openLocalLibraryManager(BuildContext context) {
    if (widget.onOpenLocalLibrary != null) {
      widget.onOpenLocalLibrary!();
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (ctx) => Scaffold(
            backgroundColor: ctx.colors.bg,
            appBar: AppBar(
              backgroundColor: ctx.colors.bg,
              surfaceTintColor: Colors.transparent,
              title: Text(ctx.l10n.settingsCategoryLocalLibrary),
            ),
            body: const SettingsLayoutScope(
              isDesktop: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: AppTokens.spaceXl),
                child: LocalLibrarySettingsSection(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final srvState = ref.watch(serversProvider);
    final srv = srvState.activeServer;

    if (srv != null && srv.isLocal) {
      final localIdx = ref.watch(localLibraryIndexProvider);
      final scanProgress = ref.watch(localLibraryScanProgressProvider);
      final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
      final locked = ref.watch(webSettingsProvider.select((w) => w.serverLock));

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 12),
            child: Container(
              key: const Key('settings-server-local-status-card'),
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.accentLine),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.accentDim,
                          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        ),
                        child: Icon(
                          LucideIcons.folderOpen,
                          size: 20,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              srv.name,
                              style: TextStyle(
                                color: c.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              scanProgress.scanning
                                  ? (scanProgress.totalFiles > 0
                                        ? l10n.setBScanningProgress(
                                            scanProgress.processedFiles,
                                            scanProgress.totalFiles,
                                          )
                                        : l10n.setBScanningLocalFolders)
                                  : '${l10n.trackCountLabel(localIdx.trackCount)} · '
                                        '${l10n.folderCountLabel(localIdx.enabledFolderCount)}',
                              style: TextStyle(color: c.dim, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (scanProgress.scanning) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: scanProgress.totalFiles > 0
                            ? scanProgress.fraction
                            : null,
                        minHeight: 4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed:
                            scanProgress.scanning ||
                                localIdx.enabledFolderCount == 0
                            ? null
                            : () => unawaited(
                                ref.read(localLibraryScannerProvider).scanAll(),
                              ),
                        icon: const Icon(LucideIcons.refreshCw, size: 15),
                        label: Text(
                          scanProgress.scanning
                              ? l10n.setBScanning
                              : l10n.setBRescan,
                        ),
                      ),
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: () => _openLocalLibraryManager(context),
                          icon: const Icon(LucideIcons.folderOpen, size: 15),
                          label: Text(l10n.settingsLocalFoldersManageTitle),
                        ),
                      if (!locked)
                        OutlinedButton.icon(
                          onPressed: () => context.push('/auth'),
                          icon: const Icon(LucideIcons.server, size: 15),
                          label: Text(l10n.setBSwitchAddServer),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SettingsEditorialList(
            children: [
              if (!kIsWeb)
                SettingsActionRow(
                  icon: LucideIcons.folderOpen,
                  title: l10n.settingsManageLocalFolders,
                  subtitle: l10n.settingsManageLocalFoldersSubtitle,
                  onTap: () => _openLocalLibraryManager(context),
                ),
              if (!locked)
                SettingsActionRow(
                  icon: LucideIcons.server,
                  title: l10n.settingsConnectRemoteServer,
                  subtitle: l10n.settingsConnectRemoteServerSubtitle,
                  onTap: () => context.push('/auth'),
                ),
            ],
          ),
        ],
      );
    }

    return SettingsEditorialList(
      children: [
        SettingsActionRow(
          leading: ServerBrandIcon(
            isOnzoku: srv?.isOnzoku == true,
            size: 18,
          ),
          title: srv?.name ?? l10n.settingsNoServerConnected,
          subtitle: srv == null
              ? l10n.setBAddOnzokuOrSubsonic
              : '${srv.baseUrl} · ${srv.serverType} ${srv.serverVersion}',
          onTap: () {
            final locked = ref.read(webSettingsProvider).serverLock;
            if (locked && srv != null) {
              context.push('/auth/add', extra: srv);
            } else {
              context.push('/auth');
            }
          },
        ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.userCog,
            title: l10n.settingsAccount,
            subtitle: srv.username.isNotEmpty
                ? '${srv.username} · ${l10n.settingsAccountSubtitle}'
                : l10n.settingsAccountSubtitle,
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => _AccountManagementDialog(server: srv),
              ),
            ),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.scanSearch,
            title: l10n.settingsLibraryScanStatus,
            subtitle: srvState.scanStatus == null
                ? l10n.setBScanStatusUnavailable
                : (srvState.scanStatus!.scanning
                      ? l10n.setBScanningTracksIndexed(
                          srvState.scanStatus!.count,
                        )
                      : (srvState.scanStatus!.lastScan.isNotEmpty
                            ? l10n.setBServerScanSummaryWithDate(
                                l10n.trackCountLabel(
                                  srvState.scanStatus!.count,
                                ),
                                l10n.folderCountLabel(
                                  srvState.scanStatus!.folderCount,
                                ),
                                srvState.scanStatus!.lastScan.split('T').first,
                              )
                            : '${l10n.trackCountLabel(srvState.scanStatus!.count)} · ${l10n.folderCountLabel(srvState.scanStatus!.folderCount)}')),
            showChevron: false,
            trailing: srv.isAdmin
                ? OutlinedButton(
                    onPressed: srvState.scanStatus?.scanning == true
                        ? null
                        : () async {
                            final client = ref.read(subsonicClientProvider);
                            if (client == null) return;
                            final serversNotifier = ref.read(
                              serversProvider.notifier,
                            );
                            try {
                              await client.startScan();
                              await serversNotifier.refreshActiveStatus();
                            } on SubsonicException catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.l10n.setBScanFailed(e.message),
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                    child: Text(
                      srvState.scanStatus?.scanning == true
                          ? l10n.setBScanning
                          : l10n.setBStartScan,
                    ),
                  )
                : null,
          ),
        if (srv != null &&
            (ref.watch(uploadSupportedProvider).asData?.value ?? false))
          SettingsActionRow(
            icon: LucideIcons.upload,
            title: l10n.settingsUploadMusic,
            subtitle: l10n.settingsUploadMusicSubtitle,
            onTap: () => showUploadDialog(context, ref),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.share2,
            title: l10n.settingsManageShares,
            subtitle: l10n.settingsManageSharesSubtitle,
            onTap: () => showSharesManagerDialog(context, ref),
          ),
        if (srv != null && srv.isOnzoku)
          SettingsActionRow(
            key: const Key('settings-server-api-keys'),
            icon: LucideIcons.keyRound,
            title: l10n.settingsApiKeys,
            subtitle: l10n.settingsApiKeysSubtitle,
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => const _PersonalApiKeysDialog(),
              ),
            ),
          ),
        if (srv != null && srv.isOnzoku)
          SettingsActionRow(
            key: const Key('settings-server-pair-device'),
            icon: LucideIcons.tv,
            title: l10n.settingsPairTvDevice,
            subtitle: l10n.settingsPairTvDeviceSubtitle,
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => const _PairDeviceDialog(),
              ),
            ),
          ),
        if (kIsWeb && srv != null)
          SettingsActionRow(
            icon: LucideIcons.externalLink,
            iconColor: c.accent,
            title: l10n.settingsOpenInKikiteApp,
            subtitle: l10n.settingsOpenInKikiteAppSubtitle,
            trailing: _openingInApp
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _openingInApp ? null : () => unawaited(_openInKikiteApp(srv)),
          ),
        if (srv != null && srv.canOpenAdmin)
          SettingsActionRow(
            icon: LucideIcons.shield,
            iconColor: c.accent,
            title: l10n.settingsServerAdmin,
            subtitle: l10n.settingsServerAdminSubtitle,
            onTap: () => context.push('/admin'),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.logOut,
            iconColor: c.err,
            title: l10n.commonSignOut,
            titleColor: c.err,
            subtitle: srv.username.isNotEmpty
                ? l10n.setBSignedInAs(srv.username)
                : l10n.setBClearActiveSessionFor(srv.name),
            showChevron: false,
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogCtx) => AlertDialog(
                  backgroundColor: c.elevated,
                  title: Text(dialogCtx.l10n.setBSignOutConfirmTitle),
                  content: Text(
                    dialogCtx.l10n.setBSignOutConfirmBody(srv.name),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                      child: Text(dialogCtx.l10n.commonCancel),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.err,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                      child: Text(dialogCtx.l10n.commonSignOut),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              final serversNotifier = ref.read(serversProvider.notifier);
              await ref
                  .read(playbackControllerProvider)
                  .onServerSwitched();
              await serversNotifier.removeServer(srv.id);
              if (!context.mounted) return;
              final router = GoRouter.maybeOf(context);
              if (router != null && router.canPop()) {
                router.pop();
              }
            },
          ),
      ],
    );
  }
}

class _AccountManagementDialog extends ConsumerStatefulWidget {
  const _AccountManagementDialog({required this.server});

  final ServerConfig server;

  @override
  ConsumerState<_AccountManagementDialog> createState() =>
      _AccountManagementDialogState();
}

class _AccountManagementDialogState
    extends ConsumerState<_AccountManagementDialog> {
  late final TextEditingController _userCtrl = TextEditingController(
    text: widget.server.username,
  );
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  bool _loading = false;
  bool _saving = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String? _error;
  String _initialUsername = '';
  String _initialEmail = '';

  bool get _isOnzoku => widget.server.isOnzoku;

  @override
  void initState() {
    super.initState();
    _initialUsername = widget.server.username;
    if (_isOnzoku) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadAccount());
      });
    }
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAccount() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = context.l10n.setBNoActiveServerConnection;
        });
      }
      return;
    }
    try {
      final info = await client.getOnzokuUserAccount();
      if (!mounted) return;
      _initialUsername = info.username.isNotEmpty
          ? info.username
          : widget.server.username;
      _initialEmail = info.email;
      _userCtrl.text = _initialUsername;
      _emailCtrl.text = _initialEmail;
      setState(() {
        _loading = false;
        _error = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = context.l10n.setBCouldNotLoadAccount('$e');
      });
    }
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() => _error = l10n.setBNoActiveServerConnection);
      return;
    }

    final newPassword = _passCtrl.text;
    final confirmPassword = _confirmCtrl.text;

    if (_isOnzoku) {
      final newUsername = _userCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      if (newUsername.isEmpty) {
        setState(() => _error = l10n.setBUsernameEmptyError);
        return;
      }
      if (newPassword.isNotEmpty && newPassword != confirmPassword) {
        setState(() => _error = l10n.setBPasswordsDoNotMatch);
        return;
      }
      final renamed = newUsername != _initialUsername;
      final emailChanged = email != _initialEmail;
      if (!renamed && !emailChanged && newPassword.isEmpty) {
        Navigator.of(context).pop();
        return;
      }

      final serversNotifier = ref.read(serversProvider.notifier);
      final activeSrv = ref.read(activeServerProvider) ?? widget.server;
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        final updated = await client.updateOnzokuUserAccount(
          newUsername: renamed ? newUsername : null,
          email: emailChanged ? email : null,
          password: newPassword.isNotEmpty ? newPassword : null,
        );
        final resolvedUsername = updated.username.isNotEmpty
            ? updated.username
            : newUsername;
        if (renamed) {
          await serversNotifier.updateActiveUsername(resolvedUsername);
        }
        if (newPassword.isNotEmpty && activeSrv.authMode != AuthMode.apiKey) {
          await serversNotifier.saveAndConnect(
            activeSrv.copyWith(
              username: renamed ? resolvedUsername : activeSrv.username,
              credential: newPassword,
            ),
          );
        }
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        final updatedMsg = context.l10n.setBAccountUpdated;
        Navigator.of(context).pop();
        messenger?.showSnackBar(
          SnackBar(content: Text(updatedMsg)),
        );
      } on SubsonicException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = context.l10n.setBFailedUpdateAccount('$e'));
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    } else {
      if (newPassword.isEmpty) {
        setState(() => _error = l10n.setBEnterNewPasswordError);
        return;
      }
      if (newPassword != confirmPassword) {
        setState(() => _error = l10n.setBPasswordsDoNotMatch);
        return;
      }
      final username = widget.server.username.trim();
      if (username.isEmpty) {
        setState(() => _error = l10n.setBUsernameUnavailableError);
        return;
      }

      final serversNotifier = ref.read(serversProvider.notifier);
      final activeSrv = ref.read(activeServerProvider) ?? widget.server;
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        await client.changePassword(
          username: username,
          password: newPassword,
        );
        if (activeSrv.authMode != AuthMode.apiKey) {
          await serversNotifier.saveAndConnect(
            activeSrv.copyWith(credential: newPassword),
          );
        }
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        final updatedMsg = context.l10n.setBPasswordUpdated;
        Navigator.of(context).pop();
        messenger?.showSnackBar(
          SnackBar(content: Text(updatedMsg)),
        );
      } on SubsonicException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = context.l10n.setBFailedUpdatePassword('$e'));
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(
        _isOnzoku ? l10n.setBManageAccount : l10n.setBChangePassword,
      ),
      content: SizedBox(
        width: 420,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _userCtrl,
                      enabled: _isOnzoku && !_saving,
                      decoration: InputDecoration(
                        labelText: l10n.onboardingUsername,
                      ),
                    ),
                    if (_isOnzoku) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        enabled: !_saving,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: l10n.setBEmailOptional,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passCtrl,
                      enabled: !_saving,
                      obscureText: _obscurePass,
                      decoration: InputDecoration(
                        labelText: _isOnzoku
                            ? l10n.setBNewPasswordLeaveBlank
                            : l10n.setBNewPassword,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscurePass = !_obscurePass),
                          icon: Icon(
                            _obscurePass ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _confirmCtrl,
                      enabled: !_saving,
                      obscureText: _obscureConfirm,
                      decoration: InputDecoration(
                        labelText: l10n.setBConfirmPassword,
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                          icon: Icon(
                            _obscureConfirm
                                ? LucideIcons.eye
                                : LucideIcons.eyeOff,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: (_loading || _saving) ? null : () => unawaited(_save()),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.commonSave),
        ),
      ],
    );
  }
}

class _PersonalApiKeysDialog extends ConsumerStatefulWidget {
  const _PersonalApiKeysDialog();

  @override
  ConsumerState<_PersonalApiKeysDialog> createState() =>
      _PersonalApiKeysDialogState();
}

class _PersonalApiKeysDialogState
    extends ConsumerState<_PersonalApiKeysDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  List<OnzokuApiKeyItem> _keys = const [];
  int _expiryDays = 0;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _createdKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = context.l10n.setBNoActiveServerConnection;
        });
      }
      return;
    }
    setState(() {
      _loading = _keys.isEmpty;
      _error = null;
    });
    try {
      final list = await client.listOnzokuApiKeys();
      if (!mounted) return;
      setState(() {
        _keys = list;
        _loading = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _createKey() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busy) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = context.l10n.setBKeyLabelRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final expires = _expiryDays > 0
          ? DateTime.now()
                .toUtc()
                .add(Duration(days: _expiryDays))
                .toIso8601String()
          : '';
      final item = await client.createOnzokuApiKey(
        name: name,
        expiresIso: expires,
      );
      if (!mounted) return;
      _nameCtrl.clear();
      setState(() => _createdKey = item.key);
      await _load();
    } on SubsonicException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeKey(OnzokuApiKeyItem item) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await client.revokeOnzokuApiKey(item.id);
      if (!mounted) return;
      await _load();
    } on SubsonicException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;

    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.setBPersonalApiKeys),
      content: SizedBox(
        width: 500,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_createdKey != null && _createdKey!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.accentDim,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          border: Border.all(color: c.accentLine),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.keyRound,
                              size: 16,
                              color: c.accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.setBCopyApiKeyOnce,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  SelectableText(
                                    _createdKey!,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      color: c.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.commonCopy,
                              onPressed: () => Clipboard.setData(
                                ClipboardData(text: _createdKey!),
                              ),
                              icon: const Icon(LucideIcons.copy, size: 15),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 210,
                          child: TextField(
                            controller: _nameCtrl,
                            enabled: !_busy,
                            decoration: InputDecoration(
                              labelText: l10n.setBApiKeyLabel,
                              hintText: l10n.setBApiKeyHintExample,
                            ),
                            onSubmitted: (_) => unawaited(_createKey()),
                          ),
                        ),
                        DropdownButton<int>(
                          value: _expiryDays,
                          items: [
                            DropdownMenuItem(
                              value: 0,
                              child: Text(l10n.setBApiKeyNoExpiry),
                            ),
                            DropdownMenuItem(
                              value: 30,
                              child: Text(l10n.setBApiKeyExpiry30Days),
                            ),
                            DropdownMenuItem(
                              value: 90,
                              child: Text(l10n.setBApiKeyExpiry90Days),
                            ),
                            DropdownMenuItem(
                              value: 365,
                              child: Text(l10n.setBApiKeyExpiry1Year),
                            ),
                          ],
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _expiryDays = v ?? 0),
                        ),
                        FilledButton.icon(
                          onPressed: _busy ? null : () => unawaited(_createKey()),
                          icon: const Icon(LucideIcons.plus, size: 15),
                          label: Text(l10n.setBGenerate),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(height: 1, color: c.line),
                    const SizedBox(height: 8),
                    if (_keys.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l10n.setBNoApiKeysYet,
                          style: TextStyle(color: c.dim, fontSize: 13),
                        ),
                      )
                    else
                      for (final k in _keys)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(k.name.isNotEmpty ? k.name : k.id),
                          subtitle: Text(
                            [
                              if (k.createdAt.isNotEmpty)
                                l10n.setBApiKeyCreatedDate(
                                  k.createdAt.split('T').first,
                                ),
                              if (k.expiresAt.isNotEmpty)
                                l10n.setBApiKeyExpiresDate(
                                  k.expiresAt.split('T').first,
                                )
                              else
                                l10n.setBApiKeyNoExpiryLower,
                            ].join(' · '),
                            style: TextStyle(fontSize: 12, color: c.dim),
                          ),
                          trailing: TextButton(
                            onPressed: _busy
                                ? null
                                : () => unawaited(_revokeKey(k)),
                            child: Text(
                              l10n.setBRevoke,
                              style: TextStyle(color: c.err),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}

class _PairDeviceDialog extends ConsumerStatefulWidget {
  const _PairDeviceDialog();

  @override
  ConsumerState<_PairDeviceDialog> createState() => _PairDeviceDialogState();
}

class _PairDeviceDialogState extends ConsumerState<_PairDeviceDialog> {
  final TextEditingController _codeCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _submitting) return;
    final code = _codeCtrl.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    if (code.length != 6) {
      setState(() => _error = context.l10n.setBPairCodeLengthError);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await client.approveDevicePair(code);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      final successMsg = context.l10n.setBDevicePairedSuccess;
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(content: Text(successMsg)),
      );
    } on SubsonicException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;

    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.settingsPairTvDevice),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.setBPairDeviceDescription,
              style: TextStyle(color: c.dim, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('pair-device-code-input'),
              controller: _codeCtrl,
              enabled: !_submitting,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              maxLength: 7,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 20,
                letterSpacing: 3,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: l10n.setBPairingCodeLabel,
                hintText: 'ABC123',
                counterText: '',
              ),
              onSubmitted: (_) => unawaited(_submit()),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: c.err, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('pair-device-submit'),
          onPressed: _submitting ? null : () => unawaited(_submit()),
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.setBPairDeviceButton),
        ),
      ],
    );
  }
}
