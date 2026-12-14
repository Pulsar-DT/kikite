import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

class AdminIntegrationsTab extends StatefulWidget {
  const AdminIntegrationsTab({
    super.key,
    required this.client,
    required this.users,
    required this.selectedUser,
    required this.status,
    required this.onUserChanged,
    required this.onRefresh,
  });

  final SubsonicClient client;
  final List<SubsonicUser> users;
  final String selectedUser;
  final OnzokuIntegrationsStatus? status;
  final ValueChanged<String> onUserChanged;
  final Future<void> Function() onRefresh;

  @override
  State<AdminIntegrationsTab> createState() => _AdminIntegrationsTabState();
}

class _AdminIntegrationsTabState extends State<AdminIntegrationsTab> {
  final TextEditingController _lbTokenCtrl = TextEditingController();
  bool _busy = false;
  String? _err;
  String? _infoMsg;

  @override
  void dispose() {
    _lbTokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _runOp(String okMsg, Future<void> Function() op) async {
    setState(() {
      _busy = true;
      _err = null;
      _infoMsg = null;
    });
    try {
      await op();
      await widget.onRefresh();
      if (mounted) setState(() => _infoMsg = okMsg);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final st = widget.status;

    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_err != null) ...[
          AdminErrorBanner(message: _err!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        if (_infoMsg != null) ...[
          Container(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            decoration: BoxDecoration(
              color: c.accentDim,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: c.accentLine),
            ),
            child: Text(_infoMsg!, style: TextStyle(color: c.accent)),
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        if (widget.users.isNotEmpty) ...[
          AdminSectionCard(
            title: 'Scoped user',
            child: DropdownButton<String>(
              value: (widget.selectedUser.isEmpty ||
                      widget.users.any(
                        (u) => u.username == widget.selectedUser,
                      ))
                  ? widget.selectedUser
                  : '',
              items: [
                const DropdownMenuItem(value: '', child: Text('Current admin')),
                for (final u in widget.users)
                  DropdownMenuItem(value: u.username, child: Text(u.username)),
              ],
              onChanged: (v) => widget.onUserChanged(v ?? ''),
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: 'ListenBrainz',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminKvRow(
                label: 'Status',
                value: st?.listenBrainzLinked == true
                    ? 'Linked (${st!.listenBrainzUser})'
                    : 'Not linked',
                valueColor: st?.listenBrainzLinked == true ? c.ok : c.dim,
              ),
              if (st?.listenBrainzLinked == true) ...[
                AdminKvRow(
                  label: 'Feedback sync',
                  value: st!.listenBrainzSyncing
                      ? 'Syncing (${st.listenBrainzTotal})'
                      : (st.listenBrainzLastSynced.isNotEmpty
                            ? 'Synced ${st.listenBrainzLastSynced.split('T').first}'
                            : 'Idle'),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: AppTokens.spaceSm,
                  children: [
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _runOp(
                              'ListenBrainz sync started.',
                              () => widget.client.syncListenBrainz(
                                user: widget.selectedUser,
                              ),
                            ),
                      icon: const Icon(LucideIcons.refreshCw, size: 15),
                      label: const Text('Sync now'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _runOp(
                              'ListenBrainz unlinked.',
                              () => widget.client.unlinkListenBrainz(
                                user: widget.selectedUser,
                              ),
                            ),
                      icon: Icon(LucideIcons.unlink, size: 15, color: c.err),
                      label: Text('Unlink', style: TextStyle(color: c.err)),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _lbTokenCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ListenBrainz user token',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _runOp('ListenBrainz linked.', () async {
                              final tok = _lbTokenCtrl.text.trim();
                              if (tok.isEmpty) {
                                throw StateError('Token is required.');
                              }
                              await widget.client.linkListenBrainz(
                                token: tok,
                                user: widget.selectedUser,
                              );
                              if (mounted) _lbTokenCtrl.clear();
                            }),
                      icon: const Icon(LucideIcons.link, size: 16),
                      label: const Text('Link'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'MusicBrainz enrichment',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminKvRow(
                label: 'Artist metadata',
                value: st == null
                    ? 'Unknown'
                    : '${st.artistInfo.enriched}/${st.artistInfo.total} enriched${st.artistInfo.running ? ' (running)' : ''}',
              ),
              AdminKvRow(
                label: 'Album metadata',
                value: st == null
                    ? 'Unknown'
                    : '${st.albumInfo.enriched}/${st.albumInfo.total} enriched${st.albumInfo.running ? ' (running)' : ''}',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceXs,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runOp(
                            'MusicBrainz artist enrichment started.',
                            () => widget.client.triggerMusicBrainzArtistInfo(),
                          ),
                    icon: const Icon(LucideIcons.users, size: 15),
                    label: const Text('Run artist enrichment'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runOp(
                            'MusicBrainz album enrichment started.',
                            () => widget.client.triggerMusicBrainzAlbumInfo(),
                          ),
                    icon: const Icon(LucideIcons.disc3, size: 15),
                    label: const Text('Run album enrichment'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AdminTranscodeTab extends StatefulWidget {
  const AdminTranscodeTab({
    super.key,
    required this.client,
    required this.transcode,
    required this.users,
    required this.onRefresh,
  });

  final SubsonicClient client;
  final OnzokuTranscodeList? transcode;
  final List<SubsonicUser> users;
  final Future<void> Function() onRefresh;

  @override
  State<AdminTranscodeTab> createState() => _AdminTranscodeTabState();
}

class _AdminTranscodeTabState extends State<AdminTranscodeTab> {
  bool _busy = false;
  String? _err;

  Future<void> _runOp(Future<void> Function() op) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await op();
      if (mounted) await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCreateProfileDialog() async {
    final result = await showDialog<({String format, int bitRate})>(
      context: context,
      builder: (_) => const _CreateTranscodeProfileDialog(),
    );
    if (!mounted || result == null) return;
    await _runOp(
      () => widget.client.createOnzokuTranscodeProfile(
        format: result.format,
        bitRate: result.bitRate,
      ),
    );
  }

  Future<void> _showSetOverrideDialog() async {
    final result = await showDialog<
      ({String user, String clientName, String format, int bitRate})
    >(
      context: context,
      builder: (_) => _SetTranscodeOverrideDialog(users: widget.users),
    );
    if (!mounted || result == null) return;
    if (result.user.isNotEmpty) {
      await _runOp(
        () => widget.client.setOnzokuTranscodeOverride(
          user: result.user,
          clientName: result.clientName,
          format: result.format,
          bitRate: result.bitRate,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final profiles = widget.transcode?.profiles ?? const [];
    final prefs = widget.transcode?.prefs ?? const [];

    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_err != null) ...[
          AdminErrorBanner(message: _err!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: 'Transcode profiles (${profiles.length})',
          trailing: FilledButton.icon(
            onPressed: _busy ? null : _showCreateProfileDialog,
            icon: const Icon(LucideIcons.plus, size: 15),
            label: const Text('New profile'),
          ),
          child: profiles.isEmpty
              ? Text('No profiles returned.', style: TextStyle(color: c.dim))
              : Column(
                  children: [
                    for (final p in profiles)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Switch.adaptive(
                          value: p.enabled,
                          onChanged: _busy
                              ? null
                              : (v) => _runOp(
                                  () => widget.client
                                      .setOnzokuTranscodeProfileEnabled(
                                        id: p.id,
                                        enabled: v,
                                      ),
                                ),
                        ),
                        title: Text(
                          '${p.format.toUpperCase()} · ${p.bitRate > 0 ? '${p.bitRate} kbps' : 'Lossless / Copy'}',
                        ),
                        subtitle: Text(
                          p.builtin ? '${p.id} · built-in' : '${p.id} · custom',
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        trailing: p.builtin
                            ? null
                            : IconButton(
                                tooltip: 'Delete profile',
                                onPressed: _busy
                                    ? null
                                    : () => _runOp(
                                        () => widget.client
                                            .deleteOnzokuTranscodeProfile(p.id),
                                      ),
                                icon: Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: c.err,
                                ),
                              ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'User & client overrides (${prefs.length})',
          trailing: OutlinedButton.icon(
            onPressed: _busy || widget.users.isEmpty
                ? null
                : _showSetOverrideDialog,
            icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
            label: const Text('Add override'),
          ),
          child: prefs.isEmpty
              ? Text(
                  'No per-user or per-client transcode overrides configured.',
                  style: TextStyle(color: c.dim),
                )
              : Column(
                  children: [
                    for (final pref in prefs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          LucideIcons.slidersHorizontal,
                          size: 18,
                          color: c.dim,
                        ),
                        title: Text(
                          '${pref.user.isNotEmpty ? pref.user : pref.userId} · ${pref.client.isEmpty ? 'All clients' : pref.client}',
                        ),
                        subtitle: Text(
                          '${pref.format.toUpperCase()} @ ${pref.bitRate} kbps',
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        trailing: TextButton(
                          onPressed: _busy
                              ? null
                              : () => _runOp(
                                  () => widget.client
                                      .clearOnzokuTranscodeOverride(
                                        user: pref.user.isNotEmpty
                                            ? pref.user
                                            : pref.userId,
                                        clientName: pref.client,
                                      ),
                                ),
                          child: Text('Clear', style: TextStyle(color: c.err)),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _CreateTranscodeProfileDialog extends StatefulWidget {
  const _CreateTranscodeProfileDialog();

  @override
  State<_CreateTranscodeProfileDialog> createState() =>
      _CreateTranscodeProfileDialogState();
}

class _CreateTranscodeProfileDialogState
    extends State<_CreateTranscodeProfileDialog> {
  String _format = 'opus';
  late final TextEditingController _brCtrl;

  @override
  void initState() {
    super.initState();
    _brCtrl = TextEditingController(text: '192');
  }

  @override
  void dispose() {
    _brCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create transcode profile'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButton<String>(
            value: _format,
            items: const [
              DropdownMenuItem(value: 'opus', child: Text('Opus')),
              DropdownMenuItem(value: 'mp3', child: Text('MP3')),
              DropdownMenuItem(value: 'aac', child: Text('AAC')),
              DropdownMenuItem(value: 'flac', child: Text('FLAC')),
            ],
            onChanged: (v) => setState(() => _format = v ?? 'opus'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _brCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Bitrate kbps (0 = copy / lossless)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            format: _format,
            bitRate: int.tryParse(_brCtrl.text.trim()) ?? 0,
          )),
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _SetTranscodeOverrideDialog extends StatefulWidget {
  const _SetTranscodeOverrideDialog({required this.users});

  final List<SubsonicUser> users;

  @override
  State<_SetTranscodeOverrideDialog> createState() =>
      _SetTranscodeOverrideDialogState();
}

class _SetTranscodeOverrideDialogState
    extends State<_SetTranscodeOverrideDialog> {
  late String _user;
  String _format = 'opus';
  late final TextEditingController _clientCtrl;
  late final TextEditingController _brCtrl;

  @override
  void initState() {
    super.initState();
    _user = widget.users.isNotEmpty ? widget.users.first.username : '';
    _clientCtrl = TextEditingController();
    _brCtrl = TextEditingController(text: '192');
  }

  @override
  void dispose() {
    _clientCtrl.dispose();
    _brCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set user/client override'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.users.isNotEmpty)
            DropdownButton<String>(
              value: widget.users.any((u) => u.username == _user)
                  ? _user
                  : widget.users.first.username,
              items: [
                for (final u in widget.users)
                  DropdownMenuItem(value: u.username, child: Text(u.username)),
              ],
              onChanged: (v) => setState(() => _user = v ?? ''),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _clientCtrl,
            decoration: const InputDecoration(
              labelText: 'Client name (blank = all clients)',
              hintText: 'Kikite Mobile',
            ),
          ),
          const SizedBox(height: 8),
          DropdownButton<String>(
            value: _format,
            items: const [
              DropdownMenuItem(value: 'opus', child: Text('Opus')),
              DropdownMenuItem(value: 'mp3', child: Text('MP3')),
              DropdownMenuItem(value: 'aac', child: Text('AAC')),
              DropdownMenuItem(value: 'flac', child: Text('FLAC')),
            ],
            onChanged: (v) => setState(() => _format = v ?? 'opus'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _brCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Bitrate kbps'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            user: _user,
            clientName: _clientCtrl.text.trim(),
            format: _format,
            bitRate: int.tryParse(_brCtrl.text.trim()) ?? 0,
          )),
          child: const Text('Save override'),
        ),
      ],
    );
  }
}
