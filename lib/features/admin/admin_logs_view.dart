import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/web/web_platform.dart';
import 'admin_widgets.dart';

class AdminLogsTab extends StatefulWidget {
  const AdminLogsTab({super.key, required this.client});

  final SubsonicClient client;

  @override
  State<AdminLogsTab> createState() => _AdminLogsTabState();
}

class _AdminLogsTabState extends State<AdminLogsTab> {
  final TextEditingController _queryCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  Timer? _pollTimer;
  String _level = '';
  bool _autoRefresh = true;
  bool _loading = true;
  bool _inFlight = false;
  int _reqSeq = 0;
  String? _err;
  int _nextSeq = 0;
  int _capacity = 5000;
  List<OnzokuLogLine> _entries = [];

  @override
  void initState() {
    super.initState();
    unawaited(_load(reset: true));
    _syncTimer();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _queryCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _syncTimer() {
    _pollTimer?.cancel();
    if (_autoRefresh) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_load(reset: false)),
      );
    }
  }

  Future<void> _load({required bool reset}) async {
    if (!reset && _inFlight) return;
    final seq = ++_reqSeq;
    _inFlight = true;
    if (reset && mounted) {
      setState(() {
        _loading = true;
        _err = null;
      });
    }
    try {
      final page = await widget.client.getOnzokuLogs(
        level: _level,
        query: _queryCtrl.text,
        after: reset ? null : _nextSeq,
        limit: 250,
      );
      if (!mounted || seq != _reqSeq) return;
      final wasAtBottom =
          !_scrollCtrl.hasClients ||
          (_scrollCtrl.position.maxScrollExtent - _scrollCtrl.offset) <= 24;
      setState(() {
        _loading = false;
        _err = null;
        _capacity = page.capacity > 0 ? page.capacity : _capacity;
        _nextSeq = page.next;
        if (reset) {
          _entries = [...page.entries];
        } else if (page.entries.isNotEmpty) {
          _entries = [..._entries, ...page.entries];
          if (_entries.length > 500) {
            _entries = _entries.sublist(_entries.length - 500);
          }
        }
      });
      if (_entries.isNotEmpty &&
          (reset || (page.entries.isNotEmpty && wasAtBottom))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scrollCtrl.hasClients) {
            _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
          }
        });
      }
    } catch (e) {
      if (mounted && seq == _reqSeq) {
        setState(() {
          _loading = false;
          _err = '$e';
        });
      }
    } finally {
      if (seq == _reqSeq) {
        _inFlight = false;
      }
    }
  }

  Future<void> _downloadLog() async {
    try {
      final text = await widget.client.downloadOnzokuLogsText();
      if (kIsWeb) {
        downloadWebTextFile('onzoku.log', text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Downloaded onzoku.log')),
          );
        }
        return;
      }
      final loc = await getSaveLocation(suggestedName: 'onzoku.log');
      if (loc != null) {
        await File(loc.path).writeAsString(text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saved logs to ${loc.path}')),
          );
        }
        return;
      }
      await Clipboard.setData(ClipboardData(text: text));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Log download failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: '', label: Text('All')),
                  ButtonSegment(value: 'info', label: Text('Info')),
                  ButtonSegment(value: 'warn', label: Text('Warn')),
                  ButtonSegment(value: 'error', label: Text('Error')),
                ],
                selected: {_level},
                onSelectionChanged: (sel) {
                  setState(() => _level = sel.first);
                  unawaited(_load(reset: true));
                },
              ),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _queryCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Filter text…',
                    prefixIcon: Icon(LucideIcons.search, size: 15),
                    isDense: true,
                  ),
                  onSubmitted: (_) => unawaited(_load(reset: true)),
                ),
              ),
              FilterChip(
                label: const Text('Auto'),
                selected: _autoRefresh,
                onSelected: (v) {
                  setState(() => _autoRefresh = v);
                  _syncTimer();
                },
              ),
              IconButton(
                tooltip: 'Refresh logs',
                onPressed: () => unawaited(_load(reset: true)),
                icon: const Icon(LucideIcons.refreshCw, size: 16),
              ),
              OutlinedButton.icon(
                onPressed: _downloadLog,
                icon: const Icon(LucideIcons.download, size: 15),
                label: const Text('.log'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          if (_err != null) ...[
            AdminErrorBanner(
              message: _err!,
              onRetry: () => _load(reset: true),
            ),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: _loading && _entries.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : (_entries.isEmpty
                        ? Center(
                            child: Text(
                              'No matching log entries.',
                              style: TextStyle(color: c.dim),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollCtrl,
                            itemCount: _entries.length,
                            itemBuilder: (_, idx) {
                              final e = _entries[idx];
                              final lvlUpper = e.level.toUpperCase();
                              final lvlColor = switch (lvlUpper) {
                                'ERROR' => c.err,
                                'WARN' => c.warn,
                                _ => c.dim,
                              };
                              final shortTime = e.time.contains('T')
                                  ? e.time.split('T').last.split('.').first
                                  : e.time;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: SelectableText.rich(
                                  TextSpan(
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      height: 1.45,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '$shortTime  ',
                                        style: TextStyle(color: c.faint),
                                      ),
                                      TextSpan(
                                        text: '${lvlUpper.padRight(5)}  ',
                                        style: TextStyle(
                                          color: lvlColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      TextSpan(
                                        text: e.line,
                                        style: TextStyle(color: c.text),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          )),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Ring buffer capacity: $_capacity lines · showing ${_entries.length}',
            style: TextStyle(fontSize: 11.5, color: c.faint),
          ),
        ],
      ),
    );
  }
}
