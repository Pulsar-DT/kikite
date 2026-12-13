import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/logging/app_logger.dart';
import '../../core/theme/tokens.dart';

/// Client diagnostics ring-buffer log viewer.
class AppLogsScreen extends ConsumerStatefulWidget {
  const AppLogsScreen({super.key});

  @override
  ConsumerState<AppLogsScreen> createState() => _AppLogsScreenState();
}

class _AppLogsScreenState extends ConsumerState<AppLogsScreen> {
  String _levelFilter = 'all';

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(appLogsProvider.notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final allEntries = ref.watch(appLogsProvider);
    final srv = ref.watch(activeServerProvider);
    final entries = _levelFilter == 'all'
        ? allEntries
        : allEntries.where((e) => e.level == _levelFilter).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('App logs'),
        actions: [
          IconButton(
            tooltip: 'Copy export',
            onPressed: () async {
              final text = AppLogger.formatExport(
                allEntries,
                serverSummary: srv == null
                    ? null
                    : '${srv.name} (${srv.serverType} ${srv.serverVersion})',
              );
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied logs to clipboard')),
                );
              }
            },
            icon: const Icon(LucideIcons.copy, size: 18),
          ),
          IconButton(
            tooltip: 'Clear logs',
            onPressed: () => ref.read(appLogsProvider.notifier).clear(),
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
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.createdAt.toIso8601String().substring(11, 19),
                              style: TextStyle(color: c.faint, fontSize: 11.5),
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
                                style: TextStyle(color: c.text, fontSize: 12.5),
                              ),
                            ),
                          ],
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
