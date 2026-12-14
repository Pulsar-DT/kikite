import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

String _formatAdminTimestamp(String raw) {
  final dt = DateTime.tryParse(raw.trim())?.toLocal();
  if (dt == null) return raw;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
}

String _formatFfmpegVersion(String raw) {
  var cleaned = raw
      .replaceFirst(RegExp(r'\s+Copyright\b.*', caseSensitive: false), '')
      .trim();
  cleaned = cleaned.replaceFirst(
    RegExp(r'^ffmpeg\s+version\s+', caseSensitive: false),
    'ffmpeg ',
  );
  return cleaned.isEmpty ? raw : cleaned;
}

class AdminOverviewTab extends StatelessWidget {
  const AdminOverviewTab({
    super.key,
    required this.info,
    required this.scan,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onOpenScan,
  });

  final OnzokuServerInfo? info;
  final OnzokuScanStatus? scan;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenScan;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (loading && info == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        children: [
          if (error != null) ...[
            AdminErrorBanner(message: error!, onRetry: onRefresh),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          if (scan != null) ...[
            AdminSectionCard(
              title: 'Live scan status',
              trailing: TextButton.icon(
                onPressed: onOpenScan,
                icon: const Icon(LucideIcons.arrowRight, size: 15),
                label: const Text('Manage scans'),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        scan!.scanning
                            ? LucideIcons.loader
                            : (scan!.paused
                                  ? LucideIcons.pause
                                  : LucideIcons.check),
                        size: 16,
                        color: scan!.scanning
                            ? c.accent
                            : (scan!.paused ? c.warn : c.ok),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        scan!.scanning
                            ? 'Scanning in progress'
                            : (scan!.paused ? 'Scan paused' : 'Idle'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      const Spacer(),
                      if (scan!.total > 0)
                        Text(
                          '${scan!.processed} / ${scan!.total}',
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                    ],
                  ),
                  if (scan!.scanning && scan!.total > 0) ...[
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: (scan!.processed / scan!.total).clamp(0.0, 1.0),
                    ),
                  ],
                  if (scan!.lastScan.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    AdminKvRow(
                      label: 'Last completed scan',
                      value: _formatAdminTimestamp(scan!.lastScan),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          if (info != null) ...[
            AdminSectionCard(
              title: 'Server info',
              trailing: IconButton(
                tooltip: 'Refresh',
                onPressed: onRefresh,
                icon: const Icon(LucideIcons.refreshCw, size: 16),
              ),
              child: Column(
                children: [
                  AdminKvRow(
                    label: 'Version',
                    value: info!.version.isEmpty ? 'dev' : info!.version,
                  ),
                  if (info!.gitCommit.isNotEmpty)
                    AdminKvRow(label: 'Commit', value: info!.gitCommit),
                  if (info!.buildDate.isNotEmpty)
                    AdminKvRow(label: 'Built', value: info!.buildDate),
                  AdminKvRow(
                    label: 'Uptime',
                    value: formatAdminUptime(info!.uptimeSec),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            AdminSectionCard(
              title: 'Storage & transcode runtime',
              child: Column(
                children: [
                  AdminKvRow(
                    label: 'Database engine',
                    value: '${info!.dbEngine} · ${formatAdminBytes(info!.dbSizeBytes)}',
                  ),
                  AdminKvRow(
                    label: 'Search index (FTS)',
                    value: info!.ftsHealthy
                        ? 'Healthy (${info!.ftsRows}/${info!.mediaFiles})'
                        : 'Drift (${info!.ftsRows}/${info!.mediaFiles})',
                    valueColor: info!.ftsHealthy ? c.ok : c.warn,
                  ),
                  AdminKvRow(
                    label: 'FFmpeg',
                    value: info!.ffmpegPresent
                        ? (info!.ffmpegVersion.isNotEmpty
                              ? _formatFfmpegVersion(info!.ffmpegVersion)
                              : info!.ffmpegPath)
                        : 'Not found (${info!.ffmpegPath})',
                    valueColor: info!.ffmpegPresent ? c.ok : c.err,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            AdminSectionCard(
              title: 'Library totals',
              child: Column(
                children: [
                  AdminKvRow(
                    label: 'Libraries',
                    value: '${info!.libraryCount}',
                  ),
                  AdminKvRow(label: 'Tracks', value: '${info!.songs}'),
                  AdminKvRow(label: 'Albums', value: '${info!.albums}'),
                  AdminKvRow(label: 'Artists', value: '${info!.artists}'),
                  AdminKvRow(
                    label: 'Media size',
                    value: formatAdminBytes(info!.librarySizeBytes),
                  ),
                  AdminKvRow(
                    label: 'Total duration',
                    value: formatAdminHours(info!.durationSec),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AdminScanTab extends StatefulWidget {
  const AdminScanTab({
    super.key,
    required this.client,
    required this.scan,
    required this.libraries,
    required this.onRefresh,
  });

  final SubsonicClient client;
  final OnzokuScanStatus? scan;
  final List<OnzokuLibraryItem> libraries;
  final Future<void> Function() onRefresh;

  @override
  State<AdminScanTab> createState() => _AdminScanTabState();
}

class _AdminScanTabState extends State<AdminScanTab> {
  bool _busy = false;
  String? _statusErr;

  Future<void> _runOp(Future<void> Function() op) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _statusErr = null;
    });
    try {
      await op();
      if (mounted) await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _statusErr = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAddLibraryDialog() async {
    final path = await showDialog<String>(
      context: context,
      builder: (_) => const _AddLibraryDialog(),
    );
    if (!mounted) return;
    if (path != null && path.isNotEmpty) {
      await _runOp(() => widget.client.addOnzokuLibrary(path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scanning = widget.scan?.scanning == true;
    final libScans = {
      for (final s in widget.scan?.libraries ?? const <OnzokuLibraryScanItem>[])
        s.libraryId: s,
    };

    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_statusErr != null) ...[
          AdminErrorBanner(message: _statusErr!),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: 'Scanner & libraries',
          trailing: Wrap(
            spacing: AppTokens.spaceSm,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _showAddLibraryDialog,
                icon: const Icon(LucideIcons.folderPlus, size: 15),
                label: const Text('Add library'),
              ),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _runOp(
                        () => scanning
                            ? widget.client.pauseOnzokuScan()
                            : widget.client.triggerOnzokuScan(),
                      ),
                icon: Icon(
                  scanning ? LucideIcons.pause : LucideIcons.play,
                  size: 15,
                ),
                label: Text(scanning ? 'Pause' : 'Trigger scan'),
              ),
            ],
          ),
          child: widget.libraries.isEmpty && libScans.isEmpty
              ? Text(
                  'No libraries registered.',
                  style: TextStyle(color: c.dim),
                )
              : Column(
                  children: [
                    for (final lib in widget.libraries) ...[
                      _LibraryRowCard(
                        lib: lib,
                        scanItem: libScans[lib.id],
                        busy: _busy,
                        onTriggerOrPause: (isLibScanning) => _runOp(
                          () => isLibScanning
                              ? widget.client.pauseOnzokuScan(libraryId: lib.id)
                              : widget.client.triggerOnzokuScan(
                                  libraryId: lib.id,
                                ),
                        ),
                        onForceRescan: () => _runOp(
                          () => widget.client.forceScanOnzokuLibrary(lib.id),
                        ),
                        onRemove: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text('Remove "${lib.name}"?'),
                              content: Text(
                                'Unregisters ${lib.path} from Onzoku. Audio files on disk are kept.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Remove'),
                                ),
                              ],
                            ),
                          );
                          if (!mounted) return;
                          if (ok == true) {
                            await _runOp(
                              () => widget.client.removeOnzokuLibrary(lib.id),
                            );
                          }
                        },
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

class _LibraryRowCard extends StatelessWidget {
  const _LibraryRowCard({
    required this.lib,
    required this.scanItem,
    required this.busy,
    required this.onTriggerOrPause,
    required this.onForceRescan,
    required this.onRemove,
  });

  final OnzokuLibraryItem lib;
  final OnzokuLibraryScanItem? scanItem;
  final bool busy;
  final void Function(bool isScanning) onTriggerOrPause;
  final VoidCallback onForceRescan;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = scanItem?.state ?? (lib.scanning ? 'scanning' : 'idle');
    final isScanning = state == 'scanning';
    final total = scanItem?.total ?? 0;
    final processed = scanItem?.processed ?? 0;

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lib.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    Text(
                      lib.path,
                      style: TextStyle(fontSize: 12, color: c.dim),
                    ),
                  ],
                ),
              ),
              if (isScanning)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    scanItem?.phase.isNotEmpty == true
                        ? '$state · ${scanItem!.phase}'
                        : state,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${lib.songs} tracks · ${lib.albums} albums · ${lib.artists} artists · ${formatAdminBytes(lib.size)}',
            style: TextStyle(fontSize: 12, color: c.dim),
          ),
          if (isScanning && total > 0) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: (processed / total).clamp(0.0, 1.0)),
            const SizedBox(height: 4),
            Text(
              '$processed / $total',
              style: TextStyle(fontSize: 11.5, color: c.dim),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceXs,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : () => onTriggerOrPause(isScanning),
                icon: Icon(
                  isScanning ? LucideIcons.pause : LucideIcons.play,
                  size: 14,
                ),
                label: Text(isScanning ? 'Pause' : 'Scan'),
              ),
              OutlinedButton.icon(
                onPressed: busy || isScanning ? null : onForceRescan,
                icon: const Icon(LucideIcons.refreshCcw, size: 14),
                label: const Text('Force rescan'),
              ),
              if (!lib.isUserOwned)
                TextButton.icon(
                  onPressed: busy ? null : onRemove,
                  icon: Icon(LucideIcons.trash2, size: 14, color: c.err),
                  label: Text('Remove', style: TextStyle(color: c.err)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddLibraryDialog extends StatefulWidget {
  const _AddLibraryDialog();

  @override
  State<_AddLibraryDialog> createState() => _AddLibraryDialogState();
}

class _AddLibraryDialogState extends State<_AddLibraryDialog> {
  late final TextEditingController _pathCtrl;

  @override
  void initState() {
    super.initState();
    _pathCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _pathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add music library'),
      content: TextField(
        controller: _pathCtrl,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Server directory path',
          hintText: '/media/music',
        ),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _pathCtrl.text.trim()),
          child: const Text('Add library'),
        ),
      ],
    );
  }
}
