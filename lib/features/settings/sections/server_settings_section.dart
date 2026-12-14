import 'dart:async';

import 'package:flutter/foundation.dart';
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
import '../../shares/shares_sheet.dart';
import '../../upload/upload_sheet.dart';
import '../settings_widgets.dart';

class ServerSettingsSection extends ConsumerStatefulWidget {
  const ServerSettingsSection({super.key});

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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srvState = ref.watch(serversProvider);
    final srv = srvState.activeServer;

    return SettingsEditorialList(
      children: [
        SettingsActionRow(
          leading: ServerBrandIcon(
            isOnzoku: srv?.isOnzoku == true,
            size: 18,
          ),
          title: srv?.name ?? 'No server connected',
          subtitle: srv == null
              ? 'Add Onzoku or an OpenSubsonic server'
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
            title: 'Account',
            subtitle: srv.username.isNotEmpty
                ? '${srv.username} · Manage account & password'
                : 'Manage account & password',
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
            title: 'Library scan status',
            subtitle: srvState.scanStatus == null
                ? 'Scan status unavailable'
                : (srvState.scanStatus!.scanning
                      ? 'Scanning… ${srvState.scanStatus!.count} tracks indexed'
                      : '${srvState.scanStatus!.count} tracks · ${srvState.scanStatus!.folderCount} folders${srvState.scanStatus!.lastScan.isNotEmpty ? ' · last ${srvState.scanStatus!.lastScan.split('T').first}' : ''}'),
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
                                    content: Text('Scan failed: ${e.message}'),
                                  ),
                                );
                              }
                            }
                          },
                    child: Text(
                      srvState.scanStatus?.scanning == true
                          ? 'Scanning…'
                          : 'Start scan',
                    ),
                  )
                : null,
          ),
        if (srv != null &&
            (ref.watch(uploadSupportedProvider).asData?.value ?? false))
          SettingsActionRow(
            icon: LucideIcons.upload,
            title: 'Upload music',
            subtitle: 'Send audio files or archives via upload.view',
            onTap: () => showUploadDialog(context, ref),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.share2,
            title: 'Manage shares',
            subtitle: 'View, copy, or revoke your shared media links',
            onTap: () => showSharesManagerDialog(context, ref),
          ),
        if (kIsWeb && srv != null)
          SettingsActionRow(
            icon: LucideIcons.externalLink,
            iconColor: c.accent,
            title: 'Open in Kikite App',
            subtitle:
                'Sign in to ${srv.name} in the installed desktop or mobile app',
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
            title: 'Server admin',
            subtitle:
                'Overview, scan, users, keys, integrations, lyrics, transcode & logs',
            onTap: () => context.push('/admin'),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.logOut,
            iconColor: c.err,
            title: 'Sign out',
            titleColor: c.err,
            subtitle: srv.username.isNotEmpty
                ? 'Signed in as ${srv.username}'
                : 'Clear active session for ${srv.name}',
            showChevron: false,
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogCtx) => AlertDialog(
                  backgroundColor: c.elevated,
                  title: const Text('Sign out?'),
                  content: Text(
                    'Remove ${srv.name} and clear the active session on this device?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.err,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                      child: const Text('Sign out'),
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
      unawaited(_loadAccount());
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
          _error = 'No active server connection.';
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
        _error = 'Could not load account: $e';
      });
    }
  }

  Future<void> _save() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() => _error = 'No active server connection.');
      return;
    }

    final newPassword = _passCtrl.text;
    final confirmPassword = _confirmCtrl.text;

    if (_isOnzoku) {
      final newUsername = _userCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      if (newUsername.isEmpty) {
        setState(() => _error = 'Username cannot be empty.');
        return;
      }
      if (newPassword.isNotEmpty && newPassword != confirmPassword) {
        setState(() => _error = 'Passwords do not match.');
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
        Navigator.of(context).pop();
        messenger?.showSnackBar(
          const SnackBar(content: Text('Account updated.')),
        );
      } on SubsonicException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = 'Failed to update account: $e');
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    } else {
      if (newPassword.isEmpty) {
        setState(() => _error = 'Please enter a new password.');
        return;
      }
      if (newPassword != confirmPassword) {
        setState(() => _error = 'Passwords do not match.');
        return;
      }
      final username = widget.server.username.trim();
      if (username.isEmpty) {
        setState(() => _error = 'Username is unavailable for this server.');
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
        Navigator.of(context).pop();
        messenger?.showSnackBar(
          const SnackBar(content: Text('Password updated.')),
        );
      } on SubsonicException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = 'Failed to update password: $e');
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(_isOnzoku ? 'Manage account' : 'Change password'),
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
                      decoration: const InputDecoration(labelText: 'Username'),
                    ),
                    if (_isOnzoku) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        enabled: !_saving,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email (optional)',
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
                            ? 'New password (leave blank to keep)'
                            : 'New password',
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
                        labelText: 'Confirm password',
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
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: (_loading || _saving) ? null : () => unawaited(_save()),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
