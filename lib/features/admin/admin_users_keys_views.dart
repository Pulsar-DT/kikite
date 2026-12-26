import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/routing/deep_link.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

const _editableRoleKeys = <String>[
  'adminRole',
  'streamRole',
  'downloadRole',
  'uploadRole',
  'playlistRole',
  'shareRole',
  'podcastRole',
  'jukeboxRole',
  'commentRole',
  'settingsRole',
  'coverArtRole',
];

String _localizedRoleLabel(String key, AppLocalizations l10n) => switch (key) {
  'adminRole' => l10n.admRoleAdmin,
  'streamRole' => l10n.admRoleStream,
  'downloadRole' => l10n.commonDownload,
  'uploadRole' => l10n.admRoleUpload,
  'playlistRole' => l10n.libraryPlaylists,
  'shareRole' => l10n.sharesTitle,
  'podcastRole' => l10n.podcastsTitle,
  'jukeboxRole' => l10n.admRoleJukebox,
  'commentRole' => l10n.admRoleChat,
  'settingsRole' => l10n.navSettings,
  'coverArtRole' => l10n.admRoleCoverArt,
  _ => key,
};

class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({
    super.key,
    required this.client,
    required this.users,
    required this.libraries,
    required this.currentUsername,
    required this.onRefresh,
    this.onCurrentUserRenamed,
  });

  final SubsonicClient client;
  final List<SubsonicUser> users;
  final List<OnzokuLibraryItem> libraries;
  final String currentUsername;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String newUsername)? onCurrentUserRenamed;

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  String? _err;
  bool _busy = false;

  Future<void> _openUserDialog([SubsonicUser? existing]) async {
    final isOnzoku = widget.client.server.isOnzoku;
    final result = await showDialog<_AdminUserDialogResult>(
      context: context,
      builder: (_) => _AdminUserDialog(
        existing: existing,
        isOnzoku: isOnzoku,
        currentUsername: widget.currentUsername,
        libraries: widget.libraries,
      ),
    );
    if (!mounted || result == null) return;

    if (result.triggerResetLink && existing != null) {
      await _generateResetLink(existing.username);
      return;
    }

    final username = result.username;
    final password = result.password;
    final email = result.email;
    final maxBitRate = result.maxBitRate;
    final roles = result.roles;
    final selectedFolders = result.selectedFolders;
    final useInviteLink = result.useInviteLink;

    if (username.isEmpty) return;
    if (existing == null && !useInviteLink && password.isEmpty) {
      setState(() => _err = context.l10n.admPasswordRequiredToCreateUser);
      return;
    }

    setState(() {
      _busy = true;
      _err = null;
    });
    OnzokuUserInviteResult? inviteResult;
    try {
      if (existing == null) {
        if (useInviteLink) {
          inviteResult = await widget.client.createOnzokuUserInvite(
            username: username,
            email: email.isEmpty ? null : email,
            maxBitRate: maxBitRate,
            roles: roles,
            musicFolderIds: selectedFolders.toList(),
          );
        } else {
          await widget.client.createUser(
            username: username,
            password: password,
            email: email,
            roles: roles,
            musicFolderIds: selectedFolders.toList(),
          );
          if (maxBitRate != null && maxBitRate > 0) {
            await widget.client.updateUser(
              username: username,
              email: email,
              maxBitRate: maxBitRate,
              roles: roles,
              musicFolderIds: selectedFolders.toList(),
            );
          }
        }
      } else {
        ProviderContainer? container;
        try {
          container = ProviderScope.containerOf(context, listen: false);
        } catch (_) {
          // Ignore when rendered outside ProviderScope in isolated tests.
        }
        final renamed = username != existing.username;
        await widget.client.updateUser(
          username: existing.username,
          newUsername: renamed ? username : null,
          password: password.isEmpty ? null : password,
          email: email,
          maxBitRate: maxBitRate ?? 0,
          roles: roles,
          musicFolderIds: selectedFolders.toList(),
        );
        if (existing.username == widget.currentUsername) {
          if (renamed) {
            await widget.onCurrentUserRenamed?.call(username);
          }
          if (container != null) {
            try {
              final activeSrv = container.read(activeServerProvider);
              if (activeSrv != null) {
                if (password.isNotEmpty &&
                    activeSrv.authMode != AuthMode.apiKey) {
                  await container.read(serversProvider.notifier).saveAndConnect(
                    activeSrv.copyWith(
                      username: renamed ? username : activeSrv.username,
                      credential: password,
                    ),
                  );
                }
                final currentSrv =
                    container.read(activeServerProvider) ?? activeSrv;
                container
                    .read(serverCacheProvider)
                    .invalidateServer(currentSrv.id);
                await container
                    .read(appDatabaseProvider)
                    .clearUiCacheForServer(currentSrv.id);
                await container
                    .read(serversProvider.notifier)
                    .refreshActiveStatus(fullProbe: true);
              }
            } catch (_) {
              // Ignore when rendered outside ProviderScope in isolated tests.
            }
          }
        }
      }
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }

    if (inviteResult != null && mounted) {
      await _showInviteLinkDialog(inviteResult);
    }
  }

  Future<void> _generateResetLink(String username) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    OnzokuUserInviteResult? result;
    try {
      result = await widget.client.createOnzokuUserResetLink(
        username: username,
      );
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (result != null && mounted) {
      await _showInviteLinkDialog(result, isResetOverride: true);
    }
  }

  Future<void> _showInviteLinkDialog(
    OnzokuUserInviteResult result, {
    bool? isResetOverride,
  }) async {
    final isReset = isResetOverride ?? result.isReset;
    final serverBase = normalizeServerUrl(widget.client.server.baseUrl);
    final encodedToken = Uri.encodeComponent(result.token);
    final webUrl = result.inviteUrl.trim().isNotEmpty
        ? result.inviteUrl.trim()
        : '$serverBase/invite/$encodedToken';
    final appDeepLink = buildKikiteInviteDeepLinkUri(
      token: result.token,
      serverUrl: serverBase,
    ).toString();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        final dialogL10n = ctx.l10n;
        Future<void> copyText(String value, String label) async {
          await Clipboard.setData(ClipboardData(text: value));
          if (!ctx.mounted) return;
          ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
            SnackBar(content: Text(dialogL10n.admCopiedToClipboard(label))),
          );
        }

        Widget linkTile(String label, String url) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              style: TextStyle(
                color: c.dim,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      url,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: dialogL10n.admCopyLabel(label),
                    onPressed: () => copyText(url, label),
                    icon: const Icon(LucideIcons.copy, size: 16),
                  ),
                ],
              ),
            ),
          ],
        );

        return AlertDialog(
          backgroundColor: c.elevated,
          title: Row(
            children: [
              Icon(
                isReset ? LucideIcons.keyRound : LucideIcons.link2,
                size: 18,
                color: c.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isReset
                      ? dialogL10n.admPasswordResetLinkReady
                      : dialogL10n.admInviteLinkReady,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isReset
                      ? dialogL10n.admResetLinkDescription(result.username)
                      : dialogL10n.admInviteLinkDescription(result.username),
                  style: TextStyle(color: c.text, fontSize: 13),
                ),
                const SizedBox(height: 14),
                linkTile(dialogL10n.admWebSetupUrl, webUrl),
                const SizedBox(height: 12),
                linkTile(dialogL10n.admKikiteAppLink, appDeepLink),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(LucideIcons.clock, size: 14, color: c.dim),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        dialogL10n.admSingleUseLinkExpires,
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(dialogL10n.commonDone),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteUser(SubsonicUser user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dialogL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dialogL10n.admDeleteUserConfirmTitle(user.username)),
          content: Text(dialogL10n.admDeleteUserConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(dialogL10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(dialogL10n.commonDelete),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await widget.client.deleteUser(user.username);
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_err != null) ...[
          AdminErrorBanner(message: _err!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: l10n.admUsersCountTitle(widget.users.length),
          trailing: FilledButton.icon(
            onPressed: _busy ? null : () => _openUserDialog(),
            icon: const Icon(LucideIcons.userPlus, size: 15),
            label: Text(l10n.admAddUser),
          ),
          child: widget.users.isEmpty
              ? Text(l10n.admNoUsersReturned, style: TextStyle(color: c.dim))
              : Column(
                  children: [
                    for (final u in widget.users) ...[
                      Container(
                        padding: const EdgeInsets.all(AppTokens.spaceMd),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          border: Border.all(color: c.line),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: u.adminRole
                                  ? c.accentDim
                                  : c.elevated,
                              child: Icon(
                                LucideIcons.user,
                                size: 15,
                                color: u.adminRole ? c.accent : c.dim,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        u.username,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: c.text,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: u.adminRole
                                              ? c.accentDim
                                              : c.elevated,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          u.adminRole
                                              ? l10n.admUserBadgeAdmin
                                              : l10n.admUserBadgeUser,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: u.adminRole
                                                ? c.accent
                                                : c.dim,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    [
                                      if (u.email.isNotEmpty) u.email,
                                      if (u.maxBitRate > 0)
                                        l10n.admMaxBitrateShort(u.maxBitRate),
                                      if (u.lastLoggedIn.isNotEmpty)
                                        l10n.admLastSeenDate(
                                          u.lastLoggedIn.split('T').first,
                                        ),
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.admEditUser,
                              onPressed: _busy ? null : () => _openUserDialog(u),
                              icon: const Icon(LucideIcons.pencil, size: 16),
                            ),
                            if (u.username != widget.currentUsername)
                              IconButton(
                                tooltip: l10n.admDeleteUser,
                                onPressed: _busy ? null : () => _deleteUser(u),
                                icon: Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: c.err,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _AdminUserDialogResult {
  const _AdminUserDialogResult({
    required this.username,
    required this.password,
    required this.email,
    required this.maxBitRate,
    required this.roles,
    required this.selectedFolders,
    required this.useInviteLink,
    this.triggerResetLink = false,
  });

  final String username;
  final String password;
  final String email;
  final int? maxBitRate;
  final Map<String, bool> roles;
  final Set<int> selectedFolders;
  final bool useInviteLink;
  final bool triggerResetLink;
}

class _AdminUserDialog extends StatefulWidget {
  const _AdminUserDialog({
    required this.existing,
    required this.isOnzoku,
    required this.currentUsername,
    required this.libraries,
  });

  final SubsonicUser? existing;
  final bool isOnzoku;
  final String currentUsername;
  final List<OnzokuLibraryItem> libraries;

  @override
  State<_AdminUserDialog> createState() => _AdminUserDialogState();
}

class _AdminUserDialogState extends State<_AdminUserDialog> {
  late final TextEditingController _userCtrl;
  late final TextEditingController _passCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _bitRateCtrl;
  late final Map<String, bool> _roles;
  late final Set<int> _selectedFolders;
  late bool _useInviteLink;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _userCtrl = TextEditingController(text: existing?.username ?? '');
    _passCtrl = TextEditingController();
    _emailCtrl = TextEditingController(text: existing?.email ?? '');
    _bitRateCtrl = TextEditingController(
      text: existing != null && existing.maxBitRate > 0
          ? '${existing.maxBitRate}'
          : '',
    );
    _roles = existing != null
        ? Map<String, bool>.from(existing.roleMap)
        : <String, bool>{
            for (final k in _editableRoleKeys)
              k: k == 'streamRole' || k == 'settingsRole' || k == 'playlistRole',
          };
    _selectedFolders = existing != null
        ? Set<int>.from(existing.folders)
        : widget.libraries
              .where((l) => !l.isUserOwned)
              .map((l) => l.id)
              .toSet();
    _useInviteLink = existing == null && widget.isOnzoku;
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    _emailCtrl.dispose();
    _bitRateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final existing = widget.existing;
    final isOnzoku = widget.isOnzoku;
    return AlertDialog(
      title: Text(
        existing == null
            ? l10n.admCreateUser
            : l10n.admEditUsername(existing.username),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _userCtrl,
                enabled: existing == null || isOnzoku,
                decoration: InputDecoration(labelText: l10n.onboardingUsername),
              ),
              if (existing == null && isOnzoku) ...[
                const SizedBox(height: 8),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.admSendInviteLink),
                  subtitle: Text(l10n.admSendInviteLinkSubtitle),
                  value: _useInviteLink,
                  onChanged: (v) => setState(() => _useInviteLink = v == true),
                ),
              ],
              if (!_useInviteLink) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: existing == null
                        ? l10n.onboardingPassword
                        : l10n.admNewPasswordHint,
                  ),
                ),
              ],
              if (existing != null &&
                  isOnzoku &&
                  existing.username != widget.currentUsername) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(
                        context,
                        const _AdminUserDialogResult(
                          username: '',
                          password: '',
                          email: '',
                          maxBitRate: null,
                          roles: <String, bool>{},
                          selectedFolders: <int>{},
                          useInviteLink: false,
                          triggerResetLink: true,
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.keyRound, size: 15),
                    label: Text(l10n.admGeneratePasswordResetLink),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                decoration: InputDecoration(labelText: l10n.admEmailOptional),
              ),
              if (existing != null || isOnzoku) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _bitRateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.admMaxBitrateKbpsHint,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                l10n.admPermissionsHeader,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final key in _editableRoleKeys)
                    FilterChip(
                      label: Text(_localizedRoleLabel(key, l10n)),
                      selected: _roles[key] == true,
                      onSelected: (v) => setState(() => _roles[key] = v),
                    ),
                ],
              ),
              if (widget.libraries.any((l) => !l.isUserOwned)) ...[
                const SizedBox(height: 14),
                Text(
                  l10n.admLibrariesHeader,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 4),
                for (final lib in widget.libraries.where((l) => !l.isUserOwned))
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(lib.name),
                    value: _selectedFolders.contains(lib.id),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selectedFolders.add(lib.id);
                      } else {
                        _selectedFolders.remove(lib.id);
                      }
                    }),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _AdminUserDialogResult(
              username: _userCtrl.text.trim(),
              password: _passCtrl.text,
              email: _emailCtrl.text.trim(),
              maxBitRate: int.tryParse(_bitRateCtrl.text.trim()),
              roles: Map<String, bool>.from(_roles),
              selectedFolders: Set<int>.from(_selectedFolders),
              useInviteLink: _useInviteLink,
            ),
          ),
          child: Text(
            existing == null
                ? (_useInviteLink
                      ? l10n.admCreateAndGenerateLink
                      : l10n.commonCreate)
                : l10n.commonSave,
          ),
        ),
      ],
    );
  }
}

class AdminKeysTab extends StatefulWidget {
  const AdminKeysTab({
    super.key,
    required this.client,
    required this.keys,
    required this.users,
    required this.onRefresh,
  });

  final SubsonicClient client;
  final List<OnzokuApiKeyItem> keys;
  final List<SubsonicUser> users;
  final Future<void> Function() onRefresh;

  @override
  State<AdminKeysTab> createState() => _AdminKeysTabState();
}

class _AdminKeysTabState extends State<AdminKeysTab> {
  final TextEditingController _nameCtrl = TextEditingController();
  String _selectedUser = '';
  int _expiryDays = 0;
  bool _busy = false;
  String? _err;
  String? _createdKey;

  @override
  void didUpdateWidget(covariant AdminKeysTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedUser.isNotEmpty &&
        !widget.users.any((u) => u.username == _selectedUser)) {
      _selectedUser = '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _createKey() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _err = context.l10n.admKeyLabelRequired);
      return;
    }
    final effectiveUser = widget.users.any((u) => u.username == _selectedUser)
        ? _selectedUser
        : '';
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final expires = _expiryDays > 0
          ? DateTime.now()
                .toUtc()
                .add(Duration(days: _expiryDays))
                .toIso8601String()
          : '';
      final item = await widget.client.createOnzokuApiKey(
        name: name,
        user: effectiveUser,
        expiresIso: expires,
      );
      if (!mounted) return;
      _nameCtrl.clear();
      setState(() => _createdKey = item.key);
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeKey(OnzokuApiKeyItem item) async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await widget.client.revokeOnzokuApiKey(item.id);
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_err != null) ...[
          AdminErrorBanner(message: _err!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        if (_createdKey != null && _createdKey!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            decoration: BoxDecoration(
              color: c.accentDim,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: c.accentLine),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.keyRound, size: 16, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.admCopyApiKeyNow,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      SelectableText(
                        _createdKey!,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          color: c.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonCopy,
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: _createdKey!)),
                  icon: const Icon(LucideIcons.copy, size: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: l10n.admCreateApiKey,
          child: Wrap(
            spacing: AppTokens.spaceMd,
            runSpacing: AppTokens.spaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.tagEditorLabel,
                    hintText: l10n.admApiKeyLabelHint,
                  ),
                ),
              ),
              if (widget.users.isNotEmpty)
                DropdownButton<String>(
                  value: (_selectedUser.isEmpty ||
                          widget.users.any((u) => u.username == _selectedUser))
                      ? _selectedUser
                      : '',
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(l10n.admCurrentUser),
                    ),
                    for (final u in widget.users)
                      DropdownMenuItem(
                        value: u.username,
                        child: Text(u.username),
                      ),
                  ],
                  onChanged: (v) => setState(() => _selectedUser = v ?? ''),
                ),
              DropdownButton<int>(
                value: _expiryDays,
                items: [
                  DropdownMenuItem(value: 0, child: Text(l10n.admNeverExpires)),
                  DropdownMenuItem(value: 30, child: Text(l10n.admExpiry30Days)),
                  DropdownMenuItem(value: 90, child: Text(l10n.admExpiry90Days)),
                  DropdownMenuItem(value: 365, child: Text(l10n.admExpiry1Year)),
                ],
                onChanged: (v) => setState(() => _expiryDays = v ?? 0),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _createKey,
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(l10n.admGenerateKey),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: l10n.admActiveKeysCountTitle(widget.keys.length),
          child: widget.keys.isEmpty
              ? Text(l10n.admNoApiKeysCreated, style: TextStyle(color: c.dim))
              : Column(
                  children: [
                    for (final k in widget.keys) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.keyRound, size: 17),
                        title: Text(k.name),
                        subtitle: Text(
                          [
                            if (k.user.isNotEmpty) k.user,
                            if (k.createdAt.isNotEmpty)
                              l10n.admKeyCreatedDate(
                                k.createdAt.split('T').first,
                              ),
                            k.expiresAt.isNotEmpty
                                ? l10n.admKeyExpiresDate(
                                    k.expiresAt.split('T').first,
                                  )
                                : l10n.admKeyNoExpiry,
                          ].join(' · '),
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: TextButton(
                          onPressed: _busy ? null : () => _revokeKey(k),
                          child: Text(
                            l10n.admRevoke,
                            style: TextStyle(color: c.err),
                          ),
                        ),
                      ),
                      Divider(color: c.line, height: 1),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
