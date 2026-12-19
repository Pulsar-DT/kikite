import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

import '../../app/providers.dart';
import '../../core/logging/app_logger.dart';
import '../../core/persistence/app_database.dart';
import '../../core/theme/tokens.dart';

/// Client diagnostics ring-buffer log viewer.
class AppLogsScreen extends ConsumerStatefulWidget {
  const AppLogsScreen({super.key});

  @override
  ConsumerState<AppLogsScreen> createState() => _AppLogsScreenState();
}

class _AppLogsScreenState extends ConsumerState<AppLogsScreen> {
  String _levelFilter = 'all';
  final Set<int> _expandedIds = {};

  bool get _isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(appLogsProvider.notifier).refresh());
  }

  Future<void> _saveExportToFile(
    List<AppLog> allEntries, {
    String? serverSummary,
  }) async {
    try {
      final text = AppLogger.formatExport(
        allEntries,
        serverSummary: serverSummary,
      );
      final loc = await getSaveLocation(
        suggestedName: 'kikite-logs.txt',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Log / Text files', extensions: ['txt', 'log']),
        ],
      );
      if (loc == null) return;
      await File(loc.path).writeAsString(text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved logs to ${loc.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save logs: $e')),
        );
      }
    }
  }

  Future<void> _shareExport(
    List<AppLog> allEntries, {
    String? serverSummary,
  }) async {
    try {
      final text = AppLogger.formatExport(
        allEntries,
        serverSummary: serverSummary,
      );
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/kikite-logs.txt');
      await file.writeAsString(text);

      Rect? shareOrigin;
      if (mounted) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          shareOrigin = box.localToGlobal(Offset.zero) & box.size;
        }
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/plain')],
          subject: 'Kikite App Logs',
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share logs: $e')),
        );
      }
    }
  }

  String _formatSingleEntry(AppLog entry) =>
      '[${entry.createdAt.toUtc().toIso8601String()}] [${entry.level.toUpperCase()}] ${entry.message}';

  Future<void> _copySingleEntry(AppLog entry) async {
    await Clipboard.setData(ClipboardData(text: _formatSingleEntry(entry)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied log entry to clipboard')),
    );
  }

  String _filterLabel() => switch (_levelFilter) {
    'warn' => 'warn',
    'error' => 'error',
    _ => 'all',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final allEntries = ref.watch(appLogsProvider);
    final srv = ref.watch(activeServerProvider);
    final serverSummary = srv == null
        ? null
        : '${srv.name} (${srv.serverType} ${srv.serverVersion})';
    final entries = _levelFilter == 'all'
        ? allEntries
        : allEntries.where((e) => e.level == _levelFilter).toList();
    final filterLabel = _filterLabel();
    final compact = MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('App logs'),
        actions: [
          if (_isDesktop)
            IconButton(
              tooltip: _levelFilter == 'all'
                  ? 'Save all logs to file'
                  : 'Save $filterLabel logs to file',
              onPressed: entries.isEmpty
                  ? null
                  : () => _saveExportToFile(
                      entries,
                      serverSummary: serverSummary,
                    ),
              icon: const Icon(LucideIcons.download, size: 18),
            ),
          if (_isMobile)
            IconButton(
              tooltip: _levelFilter == 'all'
                  ? 'Share all logs'
                  : 'Share $filterLabel logs',
              onPressed: entries.isEmpty
                  ? null
                  : () => _shareExport(
                      entries,
                      serverSummary: serverSummary,
                    ),
              icon: const Icon(LucideIcons.share2, size: 18),
            ),
          IconButton(
            tooltip: _levelFilter == 'all'
                ? 'Copy all logs'
                : 'Copy $filterLabel logs',
            onPressed: entries.isEmpty
                ? null
                : () async {
                    final text = AppLogger.formatExport(
                      entries,
                      serverSummary: serverSummary,
                    );
                    await Clipboard.setData(ClipboardData(text: text));
                    if (context.mounted) {
                      final scope = _levelFilter == 'all'
                          ? '${entries.length} log(s)'
                          : '${entries.length} $filterLabel log(s)';
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copied $scope to clipboard')),
                      );
                    }
                  },
            icon: const Icon(LucideIcons.copy, size: 18),
          ),
          IconButton(
            tooltip: 'Clear logs',
            onPressed: () {
              setState(() => _expandedIds.clear());
              ref.read(appLogsProvider.notifier).clear();
            },
            icon: Icon(LucideIcons.trash2, size: 18, color: c.err),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceLg,
              vertical: AppTokens.spaceSm,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'warn', label: Text('Warn')),
                  ButtonSegment(value: 'error', label: Text('Error')),
                ],
                selected: {_levelFilter},
                onSelectionChanged: (sel) =>
                    setState(() => _levelFilter = sel.first),
              ),
            ),
          ),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      'No log entries',
                      style: TextStyle(color: c.dim),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppTokens.spaceLg),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: c.line),
                    itemBuilder: (context, idx) {
                      final e = entries[idx];
                      final color = switch (e.level) {
                        'error' => c.err,
                        'warn' => c.warn,
                        _ => c.dim,
                      };
                      final isLong =
                          e.message.contains('\n') ||
                          e.message.length > (compact ? 96 : 220);
                      final isExpanded = _expandedIds.contains(e.id);
                      return InkWell(
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        onLongPress: () => _copySingleEntry(e),
                        onTap: isLong
                            ? () => setState(() {
                                if (isExpanded) {
                                  _expandedIds.remove(e.id);
                                } else {
                                  _expandedIds.add(e.id);
                                }
                              })
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 4,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.createdAt.toIso8601String().substring(11, 19),
                                style: TextStyle(
                                  color: c.faint,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                e.level.toUpperCase(),
                                style: TextStyle(
                                  color: color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  e.message,
                                  maxLines: (!isLong || isExpanded)
                                      ? null
                                      : (compact ? 2 : 4),
                                  overflow: (!isLong || isExpanded)
                                      ? TextOverflow.visible
                                      : TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.text,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              if (isLong) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  isExpanded
                                      ? LucideIcons.chevronUp
                                      : LucideIcons.chevronDown,
                                  size: 14,
                                  color: c.dim,
                                ),
                              ],
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: 'Copy entry',
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => _copySingleEntry(e),
                                icon: Icon(
                                  LucideIcons.copy,
                                  size: 13.5,
                                  color: c.dim,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
