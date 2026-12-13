import 'dart:async';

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

  OnzokuSonicStatus? _sonic;
  bool _sonicLoading = true;
  bool _sonicBusy = false;
  String? _sonicErr;
  Timer? _sonicPollTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSonicStatus());
  }

  @override
  void didUpdateWidget(covariant AdminIntegrationsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      unawaited(_loadSonicStatus());
    }
  }

  @override
  void dispose() {
    _sonicPollTimer?.cancel();
    _lbTokenCtrl.dispose();
    _amUrlCtrl.dispose();
    _amTokenCtrl.dispose();
    super.dispose();
  }

  void _syncSonicPoll() {
    final active = _sonic?.installing == true || _sonic?.running == true;
    if (active && _sonicPollTimer == null) {
      _sonicPollTimer = Timer.periodic(
        const Duration(milliseconds: 2500),
        (_) => unawaited(_loadSonicStatus(silent: true)),
      );
    } else if (!active && _sonicPollTimer != null) {
      _sonicPollTimer?.cancel();
      _sonicPollTimer = null;
    }
  }

  Future<void> _loadSonicStatus({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _sonicLoading = _sonic == null;
        _sonicErr = null;
      });
    }
    try {
      final next = await widget.client.getSonicStatus();
      if (!mounted) return;
      setState(() {
        _sonic = next;
        _sonicLoading = false;
        _sonicErr = null;
      });
      _syncSonicPoll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sonicLoading = false;
        if (!silent) _sonicErr = '$e';
      });
      _syncSonicPoll();
    }
  }

  Future<void> _runSonicOp(
    Future<OnzokuSonicStatus> Function() op, {
    String? okMsg,
  }) async {
    setState(() {
      _sonicBusy = true;
      _sonicErr = null;
      if (okMsg != null) _infoMsg = null;
    });
    try {
      final next = await op();
      if (!mounted) return;
      setState(() {
        _sonic = next;
        _sonicLoading = false;
        if (okMsg != null) _infoMsg = okMsg;
      });
      _syncSonicPoll();
    } catch (e) {
      if (mounted) setState(() => _sonicErr = '$e');
    } finally {
      if (mounted) setState(() => _sonicBusy = false);
    }
  }

  Future<void> _uninstallSonic() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Uninstall Sonic Analyzer?'),
        content: const Text(
          'This removes the server-managed Sonic Analyzer virtual environment. Your music library files will not be touched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Uninstall'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await _runSonicOp(
      () => widget.client.uninstallSonicAnalyzer(),
      okMsg: 'Sonic Analyzer uninstalled.',
    );
  }

  Widget _buildSonicAnalyzerCard(BuildContext context) {
    final c = context.colors;
    final sonic = _sonic;

    String statusLabel;
    Color statusColor;
    if (sonic == null) {
      statusLabel = _sonicLoading ? 'Loading…' : 'Unavailable';
      statusColor = c.dim;
    } else if (sonic.installing) {
      statusLabel = 'Installing…';
      statusColor = c.warn;
    } else if (sonic.running) {
      statusLabel = 'Analyzing…';
      statusColor = c.accent;
    } else if (sonic.installed) {
      statusLabel = 'Installed';
      statusColor = c.ok;
    } else {
      statusLabel = 'Not installed';
      statusColor = c.dim;
    }

    final missingDeps = <String>[
      if (sonic != null && !sonic.pythonAvailable) 'Python 3',
      if (sonic != null && !sonic.ffmpegAvailable) 'FFmpeg',
    ];
    final canInstall =
        sonic != null && sonic.pythonAvailable && sonic.ffmpegAvailable;
    final showProgress =
        sonic != null && (sonic.running || sonic.total > 0);
    final progressValue = sonic != null && sonic.total > 0
        ? (sonic.analyzed / sonic.total).clamp(0.0, 1.0)
        : null;

    return AdminSectionCard(
      title: 'Internal Sonic Analyzer',
      trailing: IconButton(
        tooltip: 'Refresh status',
        onPressed: _sonicBusy ? null : () => unawaited(_loadSonicStatus()),
        icon: const Icon(LucideIcons.refreshCw, size: 16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminKvRow(
            label: 'Status',
            value: statusLabel,
            valueColor: statusColor,
          ),
          if (sonic != null) ...[
            AdminKvRow(
              label: 'Python 3',
              value: sonic.pythonAvailable ? 'Available' : 'Missing',
              valueColor: sonic.pythonAvailable ? c.ok : c.err,
            ),
            AdminKvRow(
              label: 'FFmpeg',
              value: sonic.ffmpegAvailable ? 'Available' : 'Missing',
              valueColor: sonic.ffmpegAvailable ? c.ok : c.err,
            ),
          ],
          if (showProgress) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: progressValue),
            const SizedBox(height: 6),
            Text(
              '${sonic.analyzed} / ${sonic.total} tracks analyzed',
              style: TextStyle(fontSize: 12.5, color: c.text),
            ),
            if (sonic.running && sonic.currentTrack.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                sonic.currentTrack,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.dim),
              ),
            ],
          ],
          if (_sonicErr != null) ...[
            const SizedBox(height: 10),
            AdminErrorBanner(
              message: _sonicErr!,
              onRetry: () => unawaited(_loadSonicStatus()),
            ),
          ],
          if (sonic != null && sonic.lastError.isNotEmpty) ...[
            const SizedBox(height: 10),
            AdminErrorBanner(message: sonic.lastError),
          ],
          if (sonic != null) ...[
            const SizedBox(height: 12),
            if (sonic.installing)
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Installing Sonic Analyzer in server virtual environment…',
                      style: TextStyle(color: c.dim, fontSize: 13),
                    ),
                  ),
                ],
              )
            else if (!sonic.installed) ...[
              if (missingDeps.isNotEmpty) ...[
                Text(
                  'Missing server ${missingDeps.length == 1 ? 'dependency' : 'dependencies'}: ${missingDeps.join(', ')}. Install on the server to enable Sonic Analyzer.',
                  style: TextStyle(fontSize: 12.5, color: c.err),
                ),
                const SizedBox(height: 10),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: _sonicBusy || !canInstall
                      ? null
                      : () => _runSonicOp(
                          () => widget.client.installSonicAnalyzer(),
                          okMsg: 'Sonic Analyzer installation started.',
                        ),
                  icon: const Icon(LucideIcons.download, size: 15),
                  label: const Text('Install Sonic Analyzer'),
                ),
              ),
            ] else ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-analyze on scan'),
                value: sonic.autoAnalyze,
                onChanged: _sonicBusy
                    ? null
                    : (v) => _runSonicOp(
                        () => widget.client.updateSonicConfig(
                          enabled: sonic.enabled,
                          autoAnalyze: v,
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceXs,
                children: [
                  if (sonic.running)
                    OutlinedButton.icon(
                      onPressed: _sonicBusy
                          ? null
                          : () => _runSonicOp(
                              () => widget.client.stopSonicAnalysis(),
                              okMsg: 'Sonic analysis stopped.',
                            ),
                      icon: const Icon(LucideIcons.x, size: 15),
                      label: const Text('Stop'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _sonicBusy
                          ? null
                          : () => _runSonicOp(
                              () => widget.client.startSonicAnalysis(),
                              okMsg: 'Sonic library analysis started.',
                            ),
                      icon: const Icon(LucideIcons.play, size: 15),
                      label: const Text('Analyze library'),
                    ),
                  OutlinedButton.icon(
                    onPressed: _sonicBusy || sonic.running
                        ? null
                        : () => _runSonicOp(
                            () => widget.client.startSonicAnalysis(force: true),
                            okMsg: 'Full sonic re-analysis started.',
                          ),
                    icon: const Icon(LucideIcons.refreshCw, size: 15),
                    label: const Text('Re-analyze all'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _sonicBusy || sonic.running
                        ? null
                        : _uninstallSonic,
                    icon: Icon(LucideIcons.trash2, size: 15, color: c.err),
                    label: Text('Uninstall', style: TextStyle(color: c.err)),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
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
                              _lbTokenCtrl.clear();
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
        const SizedBox(height: AppTokens.spaceMd),
        _buildSonicAnalyzerCard(context),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'AudioMuse-AI (external override)',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Internal Sonic Analyzer takes priority when tracks are analyzed locally.',
                style: TextStyle(fontSize: 12.5, color: c.dim),
              ),
              const SizedBox(height: 8),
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
                      child: FilledButton.icon(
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
                        icon: const Icon(LucideIcons.link, size: 16),
                        label: const Text('Link AudioMuse'),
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
