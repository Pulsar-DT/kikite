import 'dart:async';

import 'package:kikite/l10n/l10n.dart';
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
      builder: (ctx) {
        final dialogL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dialogL10n.admClearTranscodeCacheConfirmTitle),
          content: Text(
            _stats != null
                ? dialogL10n.admClearTranscodeCacheConfirmBodyWithStats(
                    _stats!.fileCount,
                    formatAdminBytes(_stats!.sizeBytes),
                  )
                : dialogL10n.admClearTranscodeCacheConfirmBodyDefault,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(dialogL10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(dialogL10n.admClearCache),
            ),
          ],
        );
      },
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
          content: Text(context.l10n.admClearedTranscodeCacheSnackbar(removed)),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _err = '$e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.admFailedToClearCache('$e'))),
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
    final l10n = context.l10n;
    final profiles = widget.transcode?.profiles ?? const [];
    final prefs = widget.transcode?.prefs ?? const [];

    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_err != null) ...[
          AdminErrorBanner(message: _err!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        _buildCacheStatsCard(c, l10n),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: l10n.admTranscodeProfilesCountTitle(profiles.length),
          trailing: FilledButton.icon(
            onPressed: _busy ? null : _showCreateProfileDialog,
            icon: const Icon(LucideIcons.plus, size: 15),
            label: Text(l10n.admNewProfile),
          ),
          child: profiles.isEmpty
              ? Text(l10n.admNoProfilesReturned, style: TextStyle(color: c.dim))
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
                          p.bitRate > 0
                              ? l10n.admTranscodeProfileBitrateTitle(
                                  p.format.toUpperCase(),
                                  p.bitRate,
                                )
                              : l10n.admTranscodeProfileLosslessTitle(
                                  p.format.toUpperCase(),
                                ),
                        ),
                        subtitle: Text(
                          p.builtin
                              ? l10n.admProfileBuiltIn(p.id)
                              : l10n.admProfileCustom(p.id),
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        trailing: p.builtin
                            ? null
                            : IconButton(
                                tooltip: l10n.admDeleteProfile,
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
          title: l10n.admUserClientOverridesCountTitle(prefs.length),
          trailing: OutlinedButton.icon(
            onPressed: _busy || widget.users.isEmpty
                ? null
                : _showSetOverrideDialog,
            icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
            label: Text(l10n.admAddOverride),
          ),
          child: prefs.isEmpty
              ? Text(
                  l10n.admNoOverridesConfigured,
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
                          '${pref.user.isNotEmpty ? pref.user : pref.userId} · ${pref.client.isEmpty ? l10n.admAllClients : pref.client}',
                        ),
                        subtitle: Text(
                          l10n.admTranscodeOverrideFormatBitrate(
                            pref.format.toUpperCase(),
                            pref.bitRate,
                          ),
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
                          child: Text(
                            l10n.commonClear,
                            style: TextStyle(color: c.err),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildCacheStatsCard(AppColors c, AppLocalizations l10n) {
    final stats = _stats;
    final budgetText = stats != null && stats.maxBytes > 0
        ? '${formatAdminBytes(stats.sizeBytes)} / ${formatAdminBytes(stats.maxBytes)}'
        : (stats != null ? formatAdminBytes(stats.sizeBytes) : '—');
    return AdminSectionCard(
      title: l10n.admTranscodeCacheFfmpegStatus,
      trailing: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          IconButton(
            tooltip: l10n.admRefreshTranscodeStats,
            onPressed: _loadingStats || _busy ? null : _loadStats,
            icon: Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
          ),
          OutlinedButton.icon(
            onPressed: _busy || _loadingStats ? null : _clearCache,
            icon: const Icon(LucideIcons.trash2, size: 15),
            label: Text(l10n.admClearTranscodeCache),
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
              l10n.admTranscodeStatsUnavailable(_statsErr!),
              style: TextStyle(fontSize: 13, color: c.dim),
            )
          : stats == null
          ? Text(
              l10n.admNoTranscodeCacheData,
              style: TextStyle(fontSize: 13, color: c.dim),
            )
          : Column(
              children: [
                AdminKvRow(
                  label: 'FFmpeg',
                  value: stats.ffmpegReady
                      ? l10n.admAvailable
                      : l10n.admUnavailable,
                  valueColor: stats.ffmpegReady ? c.ok : c.err,
                ),
                if (stats.ffmpegPath.isNotEmpty)
                  AdminKvRow(
                    label: l10n.admFfmpegPath,
                    value: stats.ffmpegPath,
                  ),
                AdminKvRow(
                  label: l10n.admCachedFiles,
                  value: '${stats.fileCount}',
                ),
                AdminKvRow(label: l10n.admCacheDiskUsage, value: budgetText),
                if (stats.maxConcurrent > 0)
                  AdminKvRow(
                    label: l10n.admMaxConcurrentJobs,
                    value: '${stats.maxConcurrent}',
                  ),
                if (stats.cacheDir.isNotEmpty)
                  AdminKvRow(
                    label: l10n.admCacheDirectory,
                    value: stats.cacheDir,
                  ),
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
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.admCreateTranscodeProfile),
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
            decoration: InputDecoration(
              labelText: l10n.admBitrateKbpsCopyHint,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            format: _format,
            bitRate: int.tryParse(_brCtrl.text.trim()) ?? 0,
          )),
          child: Text(l10n.commonCreate),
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
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.admSetUserClientOverride),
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
            decoration: InputDecoration(
              labelText: l10n.admClientNameBlankHint,
              hintText: l10n.admClientNameExampleHint,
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
            decoration: InputDecoration(labelText: l10n.admBitrateKbpsLabel),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            user: _user,
            clientName: _clientCtrl.text.trim(),
            format: _format,
            bitRate: int.tryParse(_brCtrl.text.trim()) ?? 0,
          )),
          child: Text(l10n.admSaveOverride),
        ),
      ],
    );
  }
}
