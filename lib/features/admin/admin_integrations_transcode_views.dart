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
  final TextEditingController _amUrlCtrl = TextEditingController();
  final TextEditingController _amTokenCtrl = TextEditingController();
  bool _busy = false;
  String? _err;
  String? _infoMsg;

  @override
  void dispose() {
    _lbTokenCtrl.dispose();
    _amUrlCtrl.dispose();
    _amTokenCtrl.dispose();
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
              value: widget.selectedUser,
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
                    FilledButton(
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
                              _lbTokenCtrl.clear();
                            }),
                      child: const Text('Link'),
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
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'AudioMuse-AI (sonic similarity)',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminKvRow(
                label: 'Status',
                value: st?.audioMuseLinked == true
                    ? 'Linked (${st!.audioMuseUrl})'
                    : 'Not linked',
                valueColor: st?.audioMuseLinked == true ? c.ok : c.dim,
              ),
              const SizedBox(height: 10),
              if (st?.audioMuseLinked == true)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runOp(
                            'AudioMuse unlinked.',
                            () => widget.client.unlinkAudioMuse(),
                          ),
                    icon: Icon(LucideIcons.unlink, size: 15, color: c.err),
                    label: Text(
                      'Unlink AudioMuse',
                      style: TextStyle(color: c.err),
                    ),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _amUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'AudioMuse URL',
                        hintText: 'http://127.0.0.1:8000',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _amTokenCtrl,
                      decoration: const InputDecoration(
                        labelText: 'API token (optional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _runOp('AudioMuse linked.', () async {
                                final url = _amUrlCtrl.text.trim();
                                if (url.isEmpty) {
                                  throw StateError('URL is required.');
                                }
                                await widget.client.linkAudioMuse(
                                  url: url,
                                  apiToken: _amTokenCtrl.text.trim(),
                                );
                              }),
                        child: const Text('Link AudioMuse'),
                      ),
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
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await op();
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCreateProfileDialog() async {
    var format = 'opus';
    final brCtrl = TextEditingController(text: '192');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Create transcode profile'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButton<String>(
                value: format,
                items: const [
                  DropdownMenuItem(value: 'opus', child: Text('Opus')),
                  DropdownMenuItem(value: 'mp3', child: Text('MP3')),
                  DropdownMenuItem(value: 'aac', child: Text('AAC')),
                  DropdownMenuItem(value: 'flac', child: Text('FLAC')),
                ],
                onChanged: (v) => setModalState(() => format = v ?? 'opus'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: brCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Bitrate kbps (0 = copy / lossless)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    final br = int.tryParse(brCtrl.text.trim()) ?? 0;
    brCtrl.dispose();
    if (ok == true) {
      await _runOp(
        () => widget.client.createOnzokuTranscodeProfile(
          format: format,
          bitRate: br,
        ),
      );
    }
  }

  Future<void> _showSetOverrideDialog() async {
    var user = widget.users.isNotEmpty ? widget.users.first.username : '';
    final clientCtrl = TextEditingController();
    var format = 'opus';
    final brCtrl = TextEditingController(text: '192');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Set user/client override'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.users.isNotEmpty)
                DropdownButton<String>(
                  value: user,
                  items: [
                    for (final u in widget.users)
                      DropdownMenuItem(
                        value: u.username,
                        child: Text(u.username),
                      ),
                  ],
                  onChanged: (v) => setModalState(() => user = v ?? ''),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: clientCtrl,
                decoration: const InputDecoration(
                  labelText: 'Client name (blank = all clients)',
                  hintText: 'Kikite Mobile',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButton<String>(
                value: format,
                items: const [
                  DropdownMenuItem(value: 'opus', child: Text('Opus')),
                  DropdownMenuItem(value: 'mp3', child: Text('MP3')),
                  DropdownMenuItem(value: 'aac', child: Text('AAC')),
                  DropdownMenuItem(value: 'flac', child: Text('FLAC')),
                ],
                onChanged: (v) => setModalState(() => format = v ?? 'opus'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: brCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Bitrate kbps'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save override'),
            ),
          ],
        ),
      ),
    );
    final clientName = clientCtrl.text.trim();
    final br = int.tryParse(brCtrl.text.trim()) ?? 0;
    clientCtrl.dispose();
    brCtrl.dispose();
    if (ok == true && user.isNotEmpty) {
      await _runOp(
        () => widget.client.setOnzokuTranscodeOverride(
          user: user,
          clientName: clientName,
          format: format,
          bitRate: br,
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
