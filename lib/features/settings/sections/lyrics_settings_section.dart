import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/desktop/update_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/web/web_platform.dart';
import '../settings_widgets.dart';

/// Per-user Lyrics Sources & Rankings settings section for Onzoku servers.
class LyricsSettingsSection extends ConsumerStatefulWidget {
  const LyricsSettingsSection({super.key});

  @override
  ConsumerState<LyricsSettingsSection> createState() =>
      _LyricsSettingsSectionState();
}

class _LyricsSettingsSectionState extends ConsumerState<LyricsSettingsSection> {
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

  static String _displayProviderName(String raw, AppLocalizations l10n) =>
      switch (raw) {
        'lrclib' => 'LRCLib',
        'lrc.red' => 'LRC.Red',
        'netease' => 'NetEase',
        'embedded' => l10n.setALyricsProviderEmbedded,
        _ => raw,
      };

  List<OnzokuLyricProviderItem> _providers = const [];
  bool _allowByModel = false;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  String? _error;
  String? _infoMsg;
  String? _loadedServerId;

  // Track lyrics trace, search & refetch state.
  final TextEditingController _trackIdCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  List<Track> _hits = const [];
  OnzokuLyricsTrace? _trace;
  bool _enhanced = true;
  bool _providerOnly = false;
  bool _searching = false;
  bool _tracing = false;
  String? _refetchingTrackId;
  int _searchSeq = 0;
  int _traceSeq = 0;
  String? _traceError;
  String? _traceInfo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _trackIdCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _providers = const [];
          _allowByModel = false;
          _error = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final cfg = await client.getLyricProvidersConfig();
      if (!mounted) return;
      setState(() {
        _providers = [...cfg.providers];
        _allowByModel = cfg.allowByModel;
        _loading = false;
        _dirty = false;
        _error = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  void _reorderProviders(int oldIndex, int newIndex) {
    setState(() {
      final item = _providers.removeAt(oldIndex);
      _providers.insert(newIndex, item);
      _dirty = true;
    });
  }

  void _moveProvider(int index, int delta) {
    final nextIndex = index + delta;
    if (nextIndex < 0 || nextIndex >= _providers.length) return;
    setState(() {
      final item = _providers.removeAt(index);
      _providers.insert(nextIndex, item);
      _dirty = true;
    });
  }

  Future<bool> _saveProviders(
    List<OnzokuLyricProviderItem> next,
    String msg, {
    bool? allowByModel,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return false;
    setState(() {
      _saving = true;
      _error = null;
      _infoMsg = null;
    });
    try {
      final updated = await client.setLyricProvidersConfig(
        next,
        allowByModel: allowByModel ?? _allowByModel,
      );
      if (!mounted) return true;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        ref.read(serverCacheProvider).invalidatePrefix(srv.id, 'lyrics::');
      }
      ref.invalidate(trackLyricsProvider);
      setState(() {
        _providers = [...updated.providers];
        _allowByModel = updated.allowByModel;
        _saving = false;
        _dirty = false;
        _infoMsg = msg;
      });
      return true;
    } on SubsonicException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
      return false;
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$e';
        });
      }
      return false;
    }
  }

  Future<void> _toggleAllowByModel(bool nextVal) async {
    final l10n = context.l10n;
    final prevVal = _allowByModel;
    setState(() => _allowByModel = nextVal);
    final ok = await _saveProviders(
      _providers,
      nextVal
          ? l10n.setALyricsByModelEnabled
          : l10n.setALyricsByModelDisabled,
      allowByModel: nextVal,
    );
    if (!ok && mounted) {
      setState(() => _allowByModel = prevVal);
    }
  }

  Future<void> _resetProviders() async {
    final l10n = context.l10n;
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
    await _saveProviders(enabled, l10n.setALyricsProvidersReset);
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
    final client = ref.read(subsonicClientProvider);
    final trimmed = query.trim();
    if (client == null || trimmed.isEmpty) return;
    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _traceError = null;
    });
    try {
      final res = await client.search3(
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
          _traceError = '$e';
        });
      }
    }
  }

  Future<void> _runTrace([String? explicitId]) async {
    if (_tracing) return;
    final l10n = context.l10n;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final id = (explicitId ?? _trackIdCtrl.text).trim();
    if (id.isEmpty) {
      setState(() => _traceError = l10n.setALyricsTraceMissingTrackId);
      return;
    }
    final seq = ++_traceSeq;
    _trackIdCtrl.text = id;
    setState(() {
      _tracing = true;
      _traceError = null;
      _traceInfo = null;
    });
    try {
      final res = await client.traceOnzokuLyrics(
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
          _traceError = '$e';
        });
      }
    }
  }

  Future<void> _refetchTrackLyrics(String trackId) async {
    final id = trackId.trim();
    if (id.isEmpty || _refetchingTrackId != null) return;
    final l10n = context.l10n;
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) return;
    final cache = ref.read(serverCacheProvider);
    final dm = ref.read(downloadManagerProvider);
    setState(() {
      _refetchingTrackId = id;
      _traceError = null;
      _traceInfo = null;
    });
    try {
      await client.refetchOnzokuLyrics(id);
      cache.invalidatePrefix(srv.id, 'lyrics::$id::');
      await dm.clearCachedLyrics(id);
      if (!mounted) return;
      ref.invalidate(trackLyricsProvider(id));
      setState(() {
        _refetchingTrackId = null;
        _traceInfo = l10n.setALyricsRefetched(id);
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _refetchingTrackId = null;
          _traceError = l10n.setALyricsRefetchFailed('$e');
        });
      }
    }
  }

  void _openRef(String url) {
    if (!openWebUrl(url)) {
      unawaited(DesktopUpdateService.openExternalUrl(url));
    }
  }

  void _openEditor(String trackId) {
    final id = trackId.trim();
    if (id.isEmpty) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push('/lyrics-editor/${Uri.encodeComponent(id)}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);

    if (srv != null && srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load());
      });
    }

    final busy = _loading || _saving;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          subheading: l10n.setALyricsSourcesHeading,
          topPadding: 12,
          children: [
        SettingsToggleRow(
          key: const Key('settings-lyrics-allow-by-model'),
          icon: LucideIcons.sparkles,
          iconColor: _allowByModel ? c.accent : c.dim,
          title: l10n.setALyricsAllowByModelTitle,
          subtitle: l10n.setALyricsAllowByModelSubtitle,
          value: _allowByModel,
          onChanged: busy ? null : (v) => unawaited(_toggleAllowByModel(v)),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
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
                          l10n.setALyricsPriorityTitle,
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.setALyricsPrioritySubtitle,
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('settings-lyrics-refresh-button'),
                    tooltip: l10n.setALyricsRefreshTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: busy ? null : () => unawaited(_load()),
                    icon: _loading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('settings-lyrics-reset-button'),
                    onPressed: busy || _providers.isEmpty
                        ? null
                        : () => unawaited(_resetProviders()),
                    icon: const Icon(LucideIcons.rotateCcw, size: 14),
                    label: Text(l10n.setALyricsResetDefault),
                  ),
                  FilledButton.icon(
                    key: const Key('settings-lyrics-save-button'),
                    onPressed: busy || _providers.isEmpty
                        ? null
                        : () => unawaited(
                            _saveProviders(
                              _providers,
                              l10n.setALyricsOrderSaved,
                            ),
                          ),
                    icon: _saving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.save, size: 14),
                    label: Text(
                      _dirty
                          ? l10n.setALyricsSaveOrderDirty
                          : l10n.setALyricsSaveOrder,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.err.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.err.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: c.err, fontSize: 12.5),
                  ),
                ),
              ],
              if (_infoMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentDim,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.accentLine),
                  ),
                  child: Text(
                    _infoMsg!,
                    style: TextStyle(color: c.accent, fontSize: 12.5),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (_loading && _providers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_providers.isEmpty)
                Text(
                  l10n.setALyricsNoProviders,
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                )
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: _providers.length,
                  onReorderItem: _reorderProviders,
                  itemBuilder: (context, i) {
                    final item = _providers[i];
                    final key = _prefKey(item);
                    return Container(
                      key: ValueKey('lyrics-provider-$key'),
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: item.enabled
                            ? c.bg
                            : c.bg.withValues(alpha: 0.45),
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
                            key: Key('lyrics-provider-toggle-$key'),
                            value: item.enabled,
                            onChanged: busy
                                ? null
                                : (v) => setState(() {
                                    _providers[i] = OnzokuLyricProviderItem(
                                      provider: item.provider,
                                      enabled: v,
                                      order: item.order,
                                      quality: item.quality,
                                    );
                                    _dirty = true;
                                  }),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _displayProviderName(item.provider, l10n),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                                color: item.enabled ? c.text : c.dim,
                              ),
                            ),
                          ),
                          if (item.quality.isNotEmpty) ...[
                            _LyricTierBadge(
                              quality: item.quality,
                              enabled: item.enabled,
                            ),
                            const SizedBox(width: 4),
                          ],
                          IconButton(
                            key: Key('lyrics-provider-up-$key'),
                            tooltip: l10n.setAMoveUp,
                            visualDensity: VisualDensity.compact,
                            onPressed: (busy || i == 0)
                                ? null
                                : () => _moveProvider(i, -1),
                            icon: Icon(
                              LucideIcons.chevronUp,
                              size: 15,
                              color: i == 0 ? c.faint : c.dim,
                            ),
                          ),
                          IconButton(
                            key: Key('lyrics-provider-down-$key'),
                            tooltip: l10n.setAMoveDown,
                            visualDensity: VisualDensity.compact,
                            onPressed: (busy || i == _providers.length - 1)
                                ? null
                                : () => _moveProvider(i, 1),
                            icon: Icon(
                              LucideIcons.chevronDown,
                              size: 15,
                              color: i == _providers.length - 1
                                  ? c.faint
                                  : c.dim,
                            ),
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
    ),
        SettingsEditorialList(
          subheading: l10n.setALyricsTraceHeading,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.setALyricsTraceTitle,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.setALyricsTraceSubtitle,
                    style: TextStyle(color: c.dim, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('settings-lyrics-trace-id'),
                          controller: _trackIdCtrl,
                          decoration: InputDecoration(
                            labelText: l10n.setALyricsTrackIdLabel,
                            hintText: l10n.setALyricsTrackIdHint,
                          ),
                          onSubmitted: (_) => unawaited(_runTrace()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        key: const Key('settings-lyrics-trace-button'),
                        onPressed: _tracing ? null : () => unawaited(_runTrace()),
                        icon: const Icon(LucideIcons.searchCheck, size: 15),
                        label: Text(
                          _tracing
                              ? l10n.setALyricsTracing
                              : l10n.setALyricsTraceResolution,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: AppTokens.spaceMd,
                    runSpacing: 4,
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
                          Text(l10n.setALyricsEnhancedWordSync),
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
                          Text(l10n.setALyricsProviderOnly),
                        ],
                      ),
                    ],
                  ),
                  if (_traceError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.err.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: c.err.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _traceError!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (_traceInfo != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.accentDim,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: c.accentLine),
                      ),
                      child: Text(
                        _traceInfo!,
                        style: TextStyle(color: c.accent, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (_trace != null) ...[
                    const Divider(height: 24),
                    _TraceResultView(
                      trace: _trace!,
                      refetching: _refetchingTrackId == _trace!.id,
                      onOpenRef: _openRef,
                      onOpenEditor: () => _openEditor(_trace!.id),
                      onRefetch: () =>
                          unawaited(_refetchTrackLyrics(_trace!.id)),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.setALyricsFindTrack,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('settings-lyrics-search-input'),
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.setALyricsSearchArtistOrTitle,
                      prefixIcon: const Icon(LucideIcons.search, size: 16),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : (_searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    tooltip: l10n.commonClear,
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
                          [t.artist, t.album]
                              .where((s) => s.isNotEmpty)
                              .join(' · '),
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        trailing: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: _tracing
                                  ? null
                                  : () => unawaited(_runTrace(t.id)),
                              child: Text(l10n.setALyricsTraceAction),
                            ),
                            FilledButton.tonal(
                              onPressed: () => _openEditor(t.id),
                              child: Text(l10n.setALyricsOpenEditor),
                            ),
                            IconButton(
                              tooltip: l10n.setALyricsRefetchTooltip,
                              visualDensity: VisualDensity.compact,
                              onPressed: _refetchingTrackId != null
                                  ? null
                                  : () => unawaited(_refetchTrackLyrics(t.id)),
                              icon: _refetchingTrackId == t.id
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      LucideIcons.refreshCw,
                                      size: 15,
                                    ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

String _prettyTraceWinner(String raw, AppLocalizations l10n) {
  final s = raw.trim();
  if (s.isEmpty || s == 'none') return l10n.setALyricsWinnerNone;
  if (s == 'lrc.red') return 'LRC.Red';
  if (s == 'lrclib') return 'LRCLIB';
  if (s == 'netease') return 'NetEase';
  if (s == 'sidecar' ||
      s == 'stored:sidecar' ||
      s.startsWith('stored:sidecar:')) {
    return l10n.setALyricsWinnerSavedFile;
  }
  if (s == 'embedded' ||
      s == 'stored:embedded' ||
      s.startsWith('stored:')) {
    return l10n.setALyricsWinnerEmbedded;
  }
  return s;
}

class _TraceResultView extends StatelessWidget {
  const _TraceResultView({
    required this.trace,
    required this.refetching,
    required this.onOpenRef,
    required this.onOpenEditor,
    required this.onRefetch,
  });

  final OnzokuLyricsTrace trace;
  final bool refetching;
  final ValueChanged<String> onOpenRef;
  final VoidCallback onOpenEditor;
  final VoidCallback onRefetch;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
                l10n.setALyricsTraceWinner(
                  _prettyTraceWinner(trace.winner, l10n),
                ),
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
                  l10n.setALyricsTimingSynced(trace.timing),
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                ),
              if (trace.cached)
                Text(
                  l10n.setALyricsDiskCache,
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                ),
              if (trace.ref.isNotEmpty)
                TextButton.icon(
                  onPressed: () => onOpenRef(trace.ref),
                  icon: const Icon(LucideIcons.externalLink, size: 13),
                  label: Text(l10n.setALyricsSourcePage),
                ),
              if (trace.id.isNotEmpty) ...[
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onOpenEditor,
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 13),
                  label: Text(l10n.setALyricsOpenEditor),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: refetching ? null : onRefetch,
                  icon: refetching
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.refreshCw, size: 13),
                  label: Text(
                    refetching
                        ? l10n.setALyricsRefetching
                        : l10n.setALyricsRefetch,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (trace.steps.isEmpty)
            Text(
              l10n.setALyricsNoRungs,
              style: TextStyle(color: c.dim, fontSize: 12.5),
            )
          else
            for (final s in trace.steps)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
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
                            ? (s.outcome.isEmpty
                                  ? l10n.setALyricsOutcomeChecked
                                  : s.outcome)
                            : l10n.setALyricsOutcomeSkipped,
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

class _LyricTierBadge extends StatelessWidget {
  const _LyricTierBadge({required this.quality, required this.enabled});

  final String quality;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final norm = quality.trim().toLowerCase();
    final (label, tint) = switch (norm) {
      'word' => (l10n.setALyricsTierWord, const Color(0xFF4C8DFF)),
      'line' => (l10n.setALyricsTierLine, const Color(0xFF3FB978)),
      'plain' => (l10n.setALyricsTierUnsynced, c.dim),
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
