import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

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
  OnzokuTranscodeStats? _stats;
  bool _loadingStats = false;
  String? _statsErr;

  @override
  void initState() {
    super.initState();
    unawaited(_loadStats());
  }

  @override
  void didUpdateWidget(covariant AdminTranscodeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      unawaited(_loadStats());
    }
  }

  Future<void> _loadStats() async {
    if (!mounted) return;
    setState(() {
      _loadingStats = true;
      _statsErr = null;
    });
    try {
      final stats = await widget.client.getTranscodeStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _loadingStats = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statsErr = '$e';
        _loadingStats = false;
      });
    }
  }

  Future<void> _clearCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear transcode cache?'),
        content: Text(
          _stats != null
              ? 'This will remove ${_stats!.fileCount} cached transcode '
                    '${_stats!.fileCount == 1 ? 'file' : 'files'} '
                    '(${formatAdminBytes(_stats!.sizeBytes)}) from the server.'
              : 'This will remove all cached transcoded audio files from the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final removed = await widget.client.clearTranscodeCache();
      await _loadStats();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cleared $removed cached transcode ${removed == 1 ? 'file' : 'files'}.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _err = '$e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to clear cache: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
        _buildCacheStatsCard(c),
        const SizedBox(height: AppTokens.spaceMd),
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

  Widget _buildCacheStatsCard(AppColors c) {
    final stats = _stats;
    final budgetText = stats != null && stats.maxBytes > 0
        ? '${formatAdminBytes(stats.sizeBytes)} / ${formatAdminBytes(stats.maxBytes)}'
        : (stats != null ? formatAdminBytes(stats.sizeBytes) : '—');
    return AdminSectionCard(
      title: 'Transcode Cache & FFmpeg Status',
      trailing: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          IconButton(
            tooltip: 'Refresh transcode stats',
            onPressed: _loadingStats || _busy ? null : _loadStats,
            icon: Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
          ),
          OutlinedButton.icon(
            onPressed: _busy || _loadingStats ? null : _clearCache,
            icon: const Icon(LucideIcons.trash2, size: 15),
            label: const Text('Clear Transcode Cache'),
          ),
        ],
      ),
      child: _loadingStats && stats == null
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            )
          : _statsErr != null && stats == null
          ? Text(
              'Transcode stats unavailable: $_statsErr',
              style: TextStyle(fontSize: 13, color: c.dim),
            )
          : stats == null
          ? Text(
              'No transcode cache data returned.',
              style: TextStyle(fontSize: 13, color: c.dim),
            )
          : Column(
              children: [
                AdminKvRow(
                  label: 'FFmpeg',
                  value: stats.ffmpegReady ? 'Available' : 'Unavailable',
                  valueColor: stats.ffmpegReady ? c.ok : c.err,
                ),
                if (stats.ffmpegPath.isNotEmpty)
                  AdminKvRow(label: 'FFmpeg path', value: stats.ffmpegPath),
                AdminKvRow(
                  label: 'Cached files',
                  value: '${stats.fileCount}',
                ),
                AdminKvRow(label: 'Cache disk usage', value: budgetText),
                if (stats.maxConcurrent > 0)
                  AdminKvRow(
                    label: 'Max concurrent jobs',
                    value: '${stats.maxConcurrent}',
                  ),
                if (stats.cacheDir.isNotEmpty)
                  AdminKvRow(label: 'Cache directory', value: stats.cacheDir),
              ],
            ),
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
