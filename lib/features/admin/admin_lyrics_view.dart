import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/desktop/update_service.dart';
import '../../core/theme/tokens.dart';
import '../../core/web/web_platform.dart';
import 'admin_widgets.dart';

/// Admin lyrics manager: trace per-track resolution across providers, search
/// tracks, and configure account lyric provider walk order.
class AdminLyricsTab extends ConsumerStatefulWidget {
  const AdminLyricsTab({
    super.key,
    required this.client,
    required this.lyricProviders,
    this.allowByModel = false,
    required this.onRefresh,
  });

  final SubsonicClient client;
  final List<OnzokuLyricProviderItem> lyricProviders;
  final bool allowByModel;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<AdminLyricsTab> createState() => _AdminLyricsTabState();
}

class _AdminLyricsTabState extends ConsumerState<AdminLyricsTab> {
  final TextEditingController _trackIdCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  late List<OnzokuLyricProviderItem> _providers;
  late bool _allowByModel;
  List<Track> _hits = const [];
  OnzokuLyricsTrace? _trace;
  bool _enhanced = true;
  bool _providerOnly = false;
  bool _searching = false;
  bool _tracing = false;
  bool _savingProviders = false;
  int _searchSeq = 0;
  int _traceSeq = 0;
  String? _err;
  String? _infoMsg;

  static const _defaultOrder = [
    'lrclib:word',
    'lrc.red:word',
    'netease:word',
    'embedded:line',
    'lrclib:line',
    'lrc.red:line',
    'netease:line',
    'embedded:plain',
    'lrclib:plain',
  ];

  static String _prefKey(OnzokuLyricProviderItem p) =>
      p.quality.isNotEmpty ? '${p.provider}:${p.quality}' : p.provider;

  static String _displayProviderName(String raw) => switch (raw) {
    'lrclib' => 'LRCLib',
    'lrc.red' => 'LRC.Red',
    'netease' => 'NetEase',
    'embedded' => 'Embedded tags & .lrc',
    _ => raw,
  };

  @override
  void initState() {
    super.initState();
    _providers = [...widget.lyricProviders];
    _allowByModel = widget.allowByModel;
  }

  @override
  void didUpdateWidget(covariant AdminLyricsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lyricProviders != widget.lyricProviders) {
      _providers = [...widget.lyricProviders];
    }
    if (oldWidget.allowByModel != widget.allowByModel) {
      _allowByModel = widget.allowByModel;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _trackIdCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final q = raw.trim();
    if (q.isEmpty) {
      ++_searchSeq;
      setState(() {
        _hits = const [];
        _searching = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_runSearch(q));
    });
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _err = null;
    });
    try {
      final res = await widget.client.search3(
        trimmed,
        artistCount: 0,
        albumCount: 0,
        songCount: 12,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _hits = res.songs;
        _searching = false;
      });
    } catch (e) {
      if (mounted && seq == _searchSeq) {
        setState(() {
          _searching = false;
          _err = '$e';
        });
      }
    }
  }

  Future<void> _runTrace([String? explicitId]) async {
    if (_tracing) return;
    final id = (explicitId ?? _trackIdCtrl.text).trim();
    if (id.isEmpty) {
      setState(() => _err = 'Enter a track ID or pick one from search.');
      return;
    }
    final seq = ++_traceSeq;
    _trackIdCtrl.text = id;
    setState(() {
      _tracing = true;
      _err = null;
      _infoMsg = null;
    });
    try {
      final res = await widget.client.traceOnzokuLyrics(
        trackId: id,
        enhanced: _enhanced,
        providerOnly: _providerOnly,
      );
      if (!mounted || seq != _traceSeq) return;
      setState(() {
        _trace = res;
        _tracing = false;
      });
    } catch (e) {
      if (mounted && seq == _traceSeq) {
        setState(() {
          _tracing = false;
          _err = '$e';
        });
      }
    }
  }

  void _reorderProviders(int oldIndex, int newIndex) {
    setState(() {
      final item = _providers.removeAt(oldIndex);
      _providers.insert(newIndex, item);
    });
  }

  Future<bool> _saveProviders(
    List<OnzokuLyricProviderItem> next,
    String msg, {
    bool? allowByModel,
  }) async {
    setState(() {
      _savingProviders = true;
      _err = null;
      _infoMsg = null;
    });
    try {
      final updated = await widget.client.setLyricProvidersConfig(
        next,
        allowByModel: allowByModel ?? _allowByModel,
      );
      if (!mounted) return true;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        ref.read(serverCacheProvider).invalidatePrefix(srv.id, 'lyrics::');
      }
      ref.invalidate(trackLyricsProvider);
      await widget.onRefresh();
      if (!mounted) return true;
      setState(() {
        _providers = [...updated.providers];
        _allowByModel = updated.allowByModel;
        _savingProviders = false;
        _infoMsg = msg;
      });
      return true;
    } catch (e) {
      if (mounted) {
        setState(() {
          _savingProviders = false;
          _err = '$e';
        });
      }
      return false;
    }
  }

  Future<void> _toggleAllowByModel(bool nextVal) async {
    final prevVal = _allowByModel;
    setState(() => _allowByModel = nextVal);
    final ok = await _saveProviders(
      _providers,
      nextVal
          ? 'Enabled lrc.red model-generated (byModel) lyrics.'
          : 'Disabled lrc.red model-generated (byModel) lyrics.',
      allowByModel: nextVal,
    );
    if (!ok && mounted) {
      setState(() => _allowByModel = prevVal);
    }
  }

  Future<void> _resetProviders() async {
    final next = [..._providers]
      ..sort((a, b) {
        final ai = _defaultOrder.indexOf(_prefKey(a));
        final bi = _defaultOrder.indexOf(_prefKey(b));
        final av = ai >= 0 ? ai : 999;
        final bv = bi >= 0 ? bi : 999;
        return av.compareTo(bv);
      });
    final enabled = [
      for (final p in next)
        OnzokuLyricProviderItem(
          provider: p.provider,
          enabled: true,
          order: p.order,
          quality: p.quality,
        ),
    ];
    await _saveProviders(enabled, 'Lyric providers reset to default order.');
  }

  void _openRef(String url) {
    if (!openWebUrl(url)) {
      unawaited(DesktopUpdateService.openExternalUrl(url));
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
        AdminSectionCard(
          title: 'Lyrics resolution trace',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _trackIdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Track ID',
                        hintText: 'Paste a track ID or pick one below',
                      ),
                      onSubmitted: (_) => unawaited(_runTrace()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _tracing ? null : () => unawaited(_runTrace()),
                    icon: const Icon(LucideIcons.searchCheck, size: 15),
                    label: Text(_tracing ? 'Tracing...' : 'Trace resolution'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: AppTokens.spaceMd,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch.adaptive(
                        value: _enhanced,
                        onChanged: (v) => setState(() => _enhanced = v),
                      ),
                      const SizedBox(width: 6),
                      const Text('Enhanced (word sync)'),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch.adaptive(
                        value: _providerOnly,
                        onChanged: (v) => setState(() => _providerOnly = v),
                      ),
                      const SizedBox(width: 6),
                      const Text('Provider only (skip stored)'),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Live trace bypasses disk cache and checks every provider.',
                style: TextStyle(fontSize: 12, color: c.dim),
              ),
              if (_trace != null) ...[
                const Divider(height: 24),
                _TraceResultView(trace: _trace!, onOpenRef: _openRef),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'Find a track',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  labelText: 'Search artist or title',
                  prefixIcon: const Icon(LucideIcons.search, size: 16),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : (_searchCtrl.text.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear',
                                onPressed: () {
                                  _searchDebounce?.cancel();
                                  ++_searchSeq;
                                  _searchCtrl.clear();
                                  setState(() {
                                    _hits = const [];
                                    _searching = false;
                                  });
                                },
                                icon: const Icon(LucideIcons.x, size: 15),
                              )
                            : null),
                ),
                onChanged: _onSearchChanged,
                onSubmitted: (v) => unawaited(_runSearch(v)),
              ),
              if (_hits.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final t in _hits)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(t.title),
                    subtitle: Text(
                      [t.artist, t.album].where((s) => s.isNotEmpty).join(' · '),
                      style: TextStyle(fontSize: 12, color: c.dim),
                    ),
                    trailing: OutlinedButton(
                      onPressed: _tracing ? null : () => unawaited(_runTrace(t.id)),
                      child: const Text('Trace'),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        AdminSectionCard(
          title: 'Source preference (this account)',
          trailing: Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _savingProviders || _providers.isEmpty
                    ? null
                    : () => unawaited(_resetProviders()),
                icon: const Icon(LucideIcons.rotateCcw, size: 15),
                label: const Text('Reset default'),
              ),
              FilledButton.icon(
                onPressed: _savingProviders || _providers.isEmpty
                    ? null
                    : () => unawaited(
                        _saveProviders(
                          _providers,
                          'Lyric provider order saved.',
                        ),
                      ),
                icon: const Icon(LucideIcons.save, size: 15),
                label: const Text('Save order'),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Allow lrc.red model-generated (byModel) lyrics',
                ),
                subtitle: Text(
                  'Permit AI/model-aligned fallback lyrics from lrc.red when community-synced lyrics are unavailable.',
                  style: TextStyle(fontSize: 12, color: c.dim),
                ),
                value: _allowByModel,
                onChanged: _savingProviders
                    ? null
                    : (v) => unawaited(_toggleAllowByModel(v)),
              ),
              const Divider(height: 16),
              Text(
                'Walk order: drag rows to prioritize any provider and sync level (e.g. put LRCLib Line ahead of LRC.Red Word).',
                style: TextStyle(fontSize: 12.5, color: c.dim),
              ),
              const SizedBox(height: 8),
              if (_providers.isEmpty)
                Text('No lyric provider data.', style: TextStyle(color: c.dim))
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: _providers.length,
                  onReorderItem: _reorderProviders,
                  itemBuilder: (context, i) {
                    final item = _providers[i];
                    return Container(
                      key: ValueKey(_prefKey(item)),
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: item.enabled
                            ? c.card
                            : c.card.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              child: Icon(
                                LucideIcons.gripVertical,
                                size: 16,
                                color: c.dim,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: item.enabled,
                            onChanged: (v) => setState(() {
                              _providers[i] = OnzokuLyricProviderItem(
                                provider: item.provider,
                                enabled: v,
                                order: item.order,
                                quality: item.quality,
                              );
                            }),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _displayProviderName(item.provider),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: item.enabled ? c.text : c.dim,
                              ),
                            ),
                          ),
                          if (item.quality.isNotEmpty)
                            _LyricTierBadge(
                              quality: item.quality,
                              enabled: item.enabled,
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LyricTierBadge extends StatelessWidget {
  const _LyricTierBadge({required this.quality, required this.enabled});

  final String quality;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final norm = quality.trim().toLowerCase();
    final (label, tint) = switch (norm) {
      'word' => ('Word', const Color(0xFF4C8DFF)),
      'line' => ('Line', const Color(0xFF3FB978)),
      'plain' => ('Unsynced', c.dim),
      _ => (quality, c.dim),
    };
    final fg = enabled ? tint : c.dim.withValues(alpha: 0.7);
    final bg = fg.withValues(alpha: norm == 'plain' ? 0.14 : 0.16);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            norm == 'plain' ? LucideIcons.alignLeft : LucideIcons.captions,
            size: 13,
            color: fg,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

String _prettyTraceWinner(String raw) {
  final s = raw.trim();
  if (s.isEmpty || s == 'none') return 'none';
  if (s == 'lrc.red') return 'LRC.Red';
  if (s == 'lrclib') return 'LRCLIB';
  if (s == 'netease') return 'NetEase';
  if (s == 'sidecar' ||
      s == 'stored:sidecar' ||
      s.startsWith('stored:sidecar:')) {
    return 'Saved lyrics file';
  }
  if (s == 'embedded' ||
      s == 'stored:embedded' ||
      s.startsWith('stored:')) {
    return 'Embedded tags';
  }
  return s;
}

class _TraceResultView extends StatelessWidget {
  const _TraceResultView({required this.trace, required this.onOpenRef});

  final OnzokuLyricsTrace trace;
  final ValueChanged<String> onOpenRef;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Text(
          '${trace.title} — ${trace.artist}',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: c.text,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Winner: ${_prettyTraceWinner(trace.winner)}',
              style: TextStyle(
                color: trace.winner.isEmpty || trace.winner == 'none'
                    ? c.dim
                    : c.accent,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            if (trace.timing.isNotEmpty)
              Text(
                '· ${trace.timing}-synced',
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
            if (trace.cached)
              Text(
                '· disk cache',
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
            if (trace.ref.isNotEmpty)
              TextButton.icon(
                onPressed: () => onOpenRef(trace.ref),
                icon: const Icon(LucideIcons.externalLink, size: 13),
                label: const Text('Source page'),
              ),
            if (trace.id.isNotEmpty)
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => context.push(
                  '/lyrics-editor/${Uri.encodeComponent(trace.id)}',
                ),
                icon: const Icon(LucideIcons.slidersHorizontal, size: 13),
                label: const Text('Open Editor'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (trace.steps.isEmpty)
          Text('No rungs recorded.', style: TextStyle(color: c.dim, fontSize: 12.5))
        else
          for (final s in trace.steps)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                border: Border.all(color: c.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 82,
                    child: Text(
                      s.provider,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: s.outcome == 'hit' ? c.accent : c.text,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      s.consulted
                          ? (s.outcome.isEmpty ? 'checked' : s.outcome)
                          : 'skipped',
                      style: TextStyle(
                        color: s.outcome == 'hit'
                            ? c.ok
                            : (s.consulted ? c.warn : c.faint),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      [
                        if (s.rank.isNotEmpty) '[${s.rank}]',
                        if (s.detail.isNotEmpty) s.detail,
                      ].join(' '),
                      style: TextStyle(color: c.dim, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
      ],
      ),
    );
  }
}
