import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

const _editableRoles = <(String key, String label)>[
  ('adminRole', 'Admin'),
  ('streamRole', 'Stream'),
  ('downloadRole', 'Download'),
  ('uploadRole', 'Upload'),
  ('playlistRole', 'Playlists'),
  ('shareRole', 'Shares'),
  ('podcastRole', 'Podcasts'),
  ('jukeboxRole', 'Jukebox'),
  ('commentRole', 'Chat'),
  ('settingsRole', 'Settings'),
  ('coverArtRole', 'Cover art'),
];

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
    final userCtrl = TextEditingController(text: existing?.username ?? '');
    final passCtrl = TextEditingController();
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final bitRateCtrl = TextEditingController(
      text: existing != null && existing.maxBitRate > 0
          ? '${existing.maxBitRate}'
          : '',
    );
    final roles = existing != null
        ? Map<String, bool>.from(existing.roleMap)
        : <String, bool>{
            for (final (k, _) in _editableRoles)
              k: k == 'streamRole' || k == 'settingsRole' || k == 'playlistRole',
          };
    final selectedFolders = existing != null
        ? Set<int>.from(existing.folders)
        : widget.libraries
              .where((l) => !l.isUserOwned)
              .map((l) => l.id)
              .toSet();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Create user' : 'Edit ${existing.username}',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: userCtrl,
                    enabled: existing == null || isOnzoku,
                    decoration: const InputDecoration(labelText: 'Username'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: existing == null
                          ? 'Password'
                          : 'New password (leave blank to keep)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email (optional)',
                    ),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: bitRateCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Max bitrate kbps (0 = unlimited)',
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    'PERMISSIONS',
                    style: Theme.of(ctx).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (key, label) in _editableRoles)
                        FilterChip(
                          label: Text(label),
                          selected: roles[key] == true,
                          onSelected: (v) =>
                              setModalState(() => roles[key] = v),
                        ),
                    ],
                  ),
                  if (widget.libraries.any((l) => !l.isUserOwned)) ...[
                    const SizedBox(height: 14),
                    Text(
                      'LIBRARIES',
                      style: Theme.of(ctx).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    for (final lib in widget.libraries.where(
                      (l) => !l.isUserOwned,
                    ))
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(lib.name),
                        value: selectedFolders.contains(lib.id),
                        onChanged: (v) => setModalState(() {
                          if (v == true) {
                            selectedFolders.add(lib.id);
                          } else {
                            selectedFolders.remove(lib.id);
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
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(existing == null ? 'Create' : 'Save'),
            ),
          ],
        ),
      ),
    );

    final username = userCtrl.text.trim();
    final password = passCtrl.text;
    final email = emailCtrl.text.trim();
    final maxBitRate = int.tryParse(bitRateCtrl.text.trim());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      userCtrl.dispose();
      passCtrl.dispose();
      emailCtrl.dispose();
      bitRateCtrl.dispose();
    });

    if (saved != true || username.isEmpty) return;
    if (existing == null && password.isEmpty) {
      setState(() => _err = 'Password is required to create a user.');
      return;
    }

    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (existing == null) {
        await widget.client.createUser(
          username: username,
          password: password,
          email: email,
          roles: roles,
          musicFolderIds: selectedFolders.toList(),
        );
      } else {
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
        if (renamed && existing.username == widget.currentUsername) {
          await widget.onCurrentUserRenamed?.call(username);
        }
      }
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteUser(SubsonicUser user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${user.username}"?'),
        content: const Text(
          'Removes this account and its sessions/playlists from the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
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
    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_err != null) ...[
          AdminErrorBanner(message: _err!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: 'Users (${widget.users.length})',
          trailing: FilledButton.icon(
            onPressed: _busy ? null : () => _openUserDialog(),
            icon: const Icon(LucideIcons.userPlus, size: 15),
            label: const Text('Add user'),
          ),
          child: widget.users.isEmpty
              ? Text('No users returned.', style: TextStyle(color: c.dim))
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
                                          u.adminRole ? 'admin' : 'user',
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
                                        'max ${u.maxBitRate}k',
                                      if (u.lastLoggedIn.isNotEmpty)
                                        'seen ${u.lastLoggedIn.split('T').first}',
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
                              tooltip: 'Edit user',
                              onPressed: _busy ? null : () => _openUserDialog(u),
                              icon: const Icon(LucideIcons.pencil, size: 16),
                            ),
                            if (u.username != widget.currentUsername)
                              IconButton(
                                tooltip: 'Delete user',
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
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _createKey() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _err = 'Key label is required.');
      return;
    }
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
        user: _selectedUser,
        expiresIso: expires,
      );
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
                      const Text(
                        'Copy your API key now (shown once):',
                        style: TextStyle(fontWeight: FontWeight.w600),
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
                  tooltip: 'Copy',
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
          title: 'Create API key',
          child: Wrap(
            spacing: AppTokens.spaceMd,
            runSpacing: AppTokens.spaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Label',
                    hintText: 'Kikite Web',
                  ),
                ),
              ),
              if (widget.users.isNotEmpty)
                DropdownButton<String>(
                  value: _selectedUser,
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Current user'),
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
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Never expires')),
                  DropdownMenuItem(value: 30, child: Text('30 days')),
                  DropdownMenuItem(value: 90, child: Text('90 days')),
                  DropdownMenuItem(value: 365, child: Text('1 year')),
                ],
                onChanged: (v) => setState(() => _expiryDays = v ?? 0),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _createKey,
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text('Generate key'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'Active keys (${widget.keys.length})',
          child: widget.keys.isEmpty
              ? Text('No API keys created.', style: TextStyle(color: c.dim))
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
                              'created ${k.createdAt.split('T').first}',
                            k.expiresAt.isNotEmpty
                                ? 'expires ${k.expiresAt.split('T').first}'
                                : 'no expiry',
                          ].join(' · '),
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: TextButton(
                          onPressed: _busy ? null : () => _revokeKey(k),
                          child: Text('Revoke', style: TextStyle(color: c.err)),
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
