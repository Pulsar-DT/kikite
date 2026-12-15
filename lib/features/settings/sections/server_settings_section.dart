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
        if (srv != null && srv.isOnzoku)
          SettingsActionRow(
            key: const Key('settings-server-listenbrainz'),
            icon: LucideIcons.plug,
            title: 'ListenBrainz',
            subtitle: 'Link account, sync feedback, or unlink ListenBrainz',
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => const _ListenBrainzDialog(),
              ),
            ),
          ),
        if (srv != null && srv.isOnzoku)
          SettingsActionRow(
            key: const Key('settings-server-api-keys'),
            icon: LucideIcons.keyRound,
            title: 'API keys',
            subtitle: 'Generate and revoke personal API keys for your account',
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => const _PersonalApiKeysDialog(),
              ),
            ),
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
                'Overview, scan, users, keys, integrations, sonic, transcode & logs',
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

class _ListenBrainzDialog extends ConsumerStatefulWidget {
  const _ListenBrainzDialog();

  @override
  ConsumerState<_ListenBrainzDialog> createState() =>
      _ListenBrainzDialogState();
}

class _ListenBrainzDialogState extends ConsumerState<_ListenBrainzDialog> {
  final TextEditingController _tokenCtrl = TextEditingController();
  OnzokuIntegrationsStatus? _status;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _infoMsg;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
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
    setState(() {
      _loading = _status == null;
      _error = null;
    });
    try {
      final st = await client.getOnzokuIntegrations();
      if (!mounted) return;
      setState(() {
        _status = st;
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

  Future<void> _runOp(String okMsg, Future<void> Function() op) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _infoMsg = null;
    });
    try {
      await op();
      await _load();
      if (mounted) setState(() => _infoMsg = okMsg);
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
    final st = _status;
    final client = ref.read(subsonicClientProvider);

    return AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('ListenBrainz'),
      content: SizedBox(
        width: 440,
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
                    if (_infoMsg != null) ...[
                      Text(
                        _infoMsg!,
                        style: TextStyle(color: c.accent, fontSize: 12.5),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Text(
                          'Status',
                          style: TextStyle(color: c.dim, fontSize: 13),
                        ),
                        const Spacer(),
                        Text(
                          st?.listenBrainzLinked == true
                              ? 'Linked (${st!.listenBrainzUser})'
                              : 'Not linked',
                          style: TextStyle(
                            color: st?.listenBrainzLinked == true
                                ? c.ok
                                : c.dim,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    if (st?.listenBrainzLinked == true) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'Feedback sync',
                            style: TextStyle(color: c.dim, fontSize: 13),
                          ),
                          const Spacer(),
                          Text(
                            st!.listenBrainzSyncing
                                ? 'Syncing (${st.listenBrainzTotal})'
                                : (st.listenBrainzLastSynced.isNotEmpty
                                      ? 'Synced ${st.listenBrainzLastSynced.split('T').first}'
                                      : 'Idle'),
                            style: TextStyle(color: c.text, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: _busy || client == null
                                ? null
                                : () => unawaited(
                                    _runOp(
                                      'ListenBrainz sync started.',
                                      () => client.syncListenBrainz(),
                                    ),
                                  ),
                            icon: const Icon(LucideIcons.refreshCw, size: 15),
                            label: const Text('Sync now'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy || client == null
                                ? null
                                : () => unawaited(
                                    _runOp(
                                      'ListenBrainz unlinked.',
                                      () => client.unlinkListenBrainz(),
                                    ),
                                  ),
                            icon: Icon(
                              LucideIcons.unlink,
                              size: 15,
                              color: c.err,
                            ),
                            label: Text(
                              'Unlink',
                              style: TextStyle(color: c.err),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _tokenCtrl,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'ListenBrainz user token',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: _busy || client == null
                              ? null
                              : () => unawaited(
                                  _runOp('ListenBrainz linked.', () async {
                                    final tok = _tokenCtrl.text.trim();
                                    if (tok.isEmpty) {
                                      throw StateError('Token is required.');
                                    }
                                    await client.linkListenBrainz(token: tok);
                                    if (mounted) _tokenCtrl.clear();
                                  }),
                                ),
                          icon: const Icon(LucideIcons.link, size: 15),
                          label: const Text('Link'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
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
    unawaited(_load());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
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
      setState(() => _error = 'Key label is required.');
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

    return AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('Personal API keys'),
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
                                  const Text(
                                    'Copy your API key now (shown once):',
                                    style: TextStyle(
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
                              tooltip: 'Copy',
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
                            decoration: const InputDecoration(
                              labelText: 'Label',
                              hintText: 'Kikite Mobile',
                            ),
                            onSubmitted: (_) => unawaited(_createKey()),
                          ),
                        ),
                        DropdownButton<int>(
                          value: _expiryDays,
                          items: const [
                            DropdownMenuItem(value: 0, child: Text('No expiry')),
                            DropdownMenuItem(value: 30, child: Text('30 days')),
                            DropdownMenuItem(value: 90, child: Text('90 days')),
                            DropdownMenuItem(value: 365, child: Text('1 year')),
                          ],
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _expiryDays = v ?? 0),
                        ),
                        FilledButton.icon(
                          onPressed: _busy ? null : () => unawaited(_createKey()),
                          icon: const Icon(LucideIcons.plus, size: 15),
                          label: const Text('Generate'),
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
                          'No API keys yet.',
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
                                'created ${k.createdAt.split('T').first}',
                              if (k.expiresAt.isNotEmpty)
                                'expires ${k.expiresAt.split('T').first}'
                              else
                                'no expiry',
                            ].join(' · '),
                            style: TextStyle(fontSize: 12, color: c.dim),
                          ),
                          trailing: TextButton(
                            onPressed: _busy
                                ? null
                                : () => unawaited(_revokeKey(k)),
                            child: Text(
                              'Revoke',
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
          child: const Text('Close'),
        ),
      ],
    );
  }
}
