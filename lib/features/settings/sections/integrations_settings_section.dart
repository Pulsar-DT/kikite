import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/theme/tokens.dart';
import '../settings_widgets.dart';

/// Settings section for Onzoku integrations:
/// - ListenBrainz account linking & feedback sync
/// - MusicBrainz artist & album metadata enrichment (per-library + live progress)
class IntegrationsSettingsSection extends ConsumerStatefulWidget {
  const IntegrationsSettingsSection({super.key});

  @override
  ConsumerState<IntegrationsSettingsSection> createState() =>
      _IntegrationsSettingsSectionState();
}

class _IntegrationsSettingsSectionState
    extends ConsumerState<IntegrationsSettingsSection> {
  final TextEditingController _tokenCtrl = TextEditingController();

  OnzokuIntegrationsStatus? _status;
  List<MusicFolder> _folders = const [];
  int? _selectedLibraryId;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _infoMsg;
  String? _loadedServerId;
  bool _loadedIsOnzoku = false;
  int _loadAllSeq = 0;
  int _statusReqSeq = 0;
  int? _statusInFlightSeq;
  int _opSeq = 0;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadAll());
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _tokenCtrl.dispose();
    super.dispose();
  }

  void _syncPoll() {
    final active =
        _status?.artistInfo.running == true ||
        _status?.albumInfo.running == true ||
        _status?.listenBrainzSyncing == true;
    if (active && _pollTimer == null) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_loadStatus(silent: true)),
      );
    } else if (!active && _pollTimer != null) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _loadAll() async {
    final loadSeq = ++_loadAllSeq;
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    final targetServerId = srv?.id;
    final targetIsOnzoku = srv?.isOnzoku ?? false;
    final serverChanged =
        targetServerId != _loadedServerId || targetIsOnzoku != _loadedIsOnzoku;
    _loadedServerId = targetServerId;
    _loadedIsOnzoku = targetIsOnzoku;
    _statusReqSeq++;
    _statusInFlightSeq = null;
    if (srv == null || !srv.isOnzoku || client == null) {
      _opSeq++;
      _tokenCtrl.clear();
      _pollTimer?.cancel();
      _pollTimer = null;
      if (mounted) {
        setState(() {
          _busy = false;
          _loading = false;
          _status = null;
          _folders = const [];
          _selectedLibraryId = null;
          _infoMsg = null;
          _error = null;
        });
      }
      _syncPoll();
      return;
    }

    if (serverChanged) {
      _opSeq++;
      _tokenCtrl.clear();
      _pollTimer?.cancel();
      _pollTimer = null;
    }
    if (mounted) {
      setState(() {
        if (serverChanged) {
          _busy = false;
          _status = null;
          _folders = const [];
          _selectedLibraryId = null;
          _infoMsg = null;
        }
        _loading = _status == null;
        _error = null;
      });
    }

    List<MusicFolder> folders = serverChanged ? const [] : _folders;
    try {
      folders = await client.getMusicFolders();
    } catch (_) {
      // Folder list is optional; default to all libraries.
    }

    if (!mounted ||
        loadSeq != _loadAllSeq ||
        _loadedServerId != targetServerId ||
        ref.read(activeServerProvider)?.id != targetServerId) {
      return;
    }
    final validSelected =
        _selectedLibraryId != null &&
        folders.any((f) => int.tryParse(f.id) == _selectedLibraryId);
    setState(() {
      _folders = folders;
      if (!validSelected) _selectedLibraryId = null;
    });

    await _loadStatus();
  }

  Future<void> _loadStatus({bool silent = false}) async {
    if (!mounted) return;
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null ||
        !srv.isOnzoku ||
        client == null ||
        srv.id != _loadedServerId) {
      _pollTimer?.cancel();
      _pollTimer = null;
      return;
    }
    if (silent && _statusInFlightSeq != null) return;
    final seq = ++_statusReqSeq;
    _statusInFlightSeq = seq;
    final targetLibraryId = _selectedLibraryId;
    final targetServerId = _loadedServerId;
    try {
      if (!silent && mounted) {
        setState(() {
          _loading = _status == null;
          _error = null;
        });
      }
      final st = await client.getOnzokuIntegrations(
        libraryId: targetLibraryId,
      );
      if (!mounted ||
          seq != _statusReqSeq ||
          _selectedLibraryId != targetLibraryId ||
          _loadedServerId != targetServerId ||
          ref.read(activeServerProvider)?.id != targetServerId) {
        return;
      }
      setState(() {
        _status = st;
        _loading = false;
        _error = null;
      });
      _syncPoll();
    } on SubsonicException catch (e) {
      if (!mounted ||
          seq != _statusReqSeq ||
          _selectedLibraryId != targetLibraryId ||
          _loadedServerId != targetServerId ||
          ref.read(activeServerProvider)?.id != targetServerId) {
        return;
      }
      setState(() {
        _loading = false;
        if (!silent) _error = e.message;
      });
      _syncPoll();
    } catch (e) {
      if (!mounted ||
          seq != _statusReqSeq ||
          _selectedLibraryId != targetLibraryId ||
          _loadedServerId != targetServerId ||
          ref.read(activeServerProvider)?.id != targetServerId) {
        return;
      }
      setState(() {
        _loading = false;
        if (!silent) _error = '$e';
      });
      _syncPoll();
    } finally {
      if (_statusInFlightSeq == seq) {
        _statusInFlightSeq = null;
      }
    }
  }

  void _selectLibrary(int? libraryId) {
    if (_selectedLibraryId == libraryId) return;
    setState(() {
      _selectedLibraryId = libraryId;
      _infoMsg = null;
    });
    unawaited(_loadStatus());
  }

  Future<void> _runOp(
    String okMsg,
    Future<void> Function() op, {
    VoidCallback? onSuccess,
  }) async {
    if (_busy) return;
    final opSeq = ++_opSeq;
    final targetServerId = _loadedServerId;
    final activeSrv = ref.read(activeServerProvider);
    if (targetServerId == null ||
        activeSrv == null ||
        !activeSrv.isOnzoku ||
        activeSrv.id != targetServerId ||
        ref.read(subsonicClientProvider) == null) {
      return;
    }
    bool isStillActive() {
      if (!mounted) return false;
      final cur = ref.read(activeServerProvider);
      return opSeq == _opSeq &&
          _loadedServerId == targetServerId &&
          cur != null &&
          cur.isOnzoku &&
          cur.id == targetServerId;
    }

    setState(() {
      _busy = true;
      _error = null;
      _infoMsg = null;
    });
    try {
      await op();
      if (!isStillActive()) return;
      onSuccess?.call();
      await _loadStatus();
      if (!isStillActive()) return;
      setState(() => _infoMsg = okMsg);
    } on SubsonicException catch (e) {
      if (!isStillActive()) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!isStillActive()) return;
      setState(() => _error = '$e');
    } finally {
      if (isStillActive()) {
        setState(() => _busy = false);
      }
    }
  }

  String _enrichmentSummary(
    AppLocalizations l10n,
    OnzokuEnrichmentStatus? info,
  ) {
    if (info == null) return _loading ? l10n.commonLoading : l10n.commonUnknown;
    return info.running
        ? l10n.setAIntEnrichedProgressRunning(info.enriched, info.total)
        : l10n.setAIntEnrichedProgress(info.enriched, info.total);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    final canAct = !_busy && client != null && srv != null && srv.isOnzoku;

    ref.listen<(String?, bool)>(
      activeServerProvider.select((s) => (s?.id, s?.isOnzoku ?? false)),
      (prev, next) {
        if (next != (_loadedServerId, _loadedIsOnzoku)) {
          unawaited(_loadAll());
        }
      },
    );

    final st = _status;
    final linked = st?.listenBrainzLinked == true;
    final lbStatusLabel = st == null
        ? (_loading ? l10n.commonLoading : l10n.setAStatusUnavailable)
        : (linked
              ? (st.listenBrainzUser.isNotEmpty
                    ? l10n.setAIntLinkedAs(st.listenBrainzUser)
                    : l10n.setAIntLinked)
              : l10n.setAIntNotLinked);
    final lbStatusColor = st == null ? c.dim : (linked ? c.ok : c.dim);

    final selectableFolders = <(int, String)>[
      for (final f in _folders)
        if (int.tryParse(f.id) case final id?) (id, f.name),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          ),
        if (_infoMsg != null)
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          ),
        SettingsEditorialList(
          subheading: 'ListenBrainz',
          topPadding: 12,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              l10n.setAIntAccountStatus,
                              style: TextStyle(
                                color: c.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              key: const Key('settings-integrations-lb-badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: lbStatusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusSm,
                                ),
                                border: Border.all(
                                  color: lbStatusColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                lbStatusLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: lbStatusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('settings-integrations-refresh-button'),
                        tooltip: l10n.setAIntRefreshTooltip,
                        visualDensity: VisualDensity.compact,
                        onPressed: _busy ? null : () => unawaited(_loadAll()),
                        icon: _loading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                LucideIcons.refreshCw,
                                size: 15,
                                color: c.dim,
                              ),
                      ),
                    ],
                  ),
                  if (linked) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          l10n.setAIntFeedbackSync,
                          style: TextStyle(color: c.dim, fontSize: 13),
                        ),
                        const Spacer(),
                        Text(
                          st!.listenBrainzSyncing
                              ? l10n.setAIntSyncingCount(st.listenBrainzTotal)
                              : (st.listenBrainzLastSynced.isNotEmpty
                                    ? l10n.setAIntSyncedDate(
                                        st.listenBrainzLastSynced
                                            .split('T')
                                            .first,
                                      )
                                    : l10n.setAIntIdle),
                          style: TextStyle(color: c.text, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceXs,
                      children: [
                        FilledButton.icon(
                          key: const Key('settings-integrations-lb-sync'),
                          onPressed: !canAct
                              ? null
                              : () => unawaited(
                                  _runOp(
                                    l10n.setAIntLbSyncStarted,
                                    () => client.syncListenBrainz(),
                                  ),
                                ),
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: Text(l10n.setAIntSyncNow),
                        ),
                        OutlinedButton.icon(
                          key: const Key('settings-integrations-lb-unlink'),
                          onPressed: !canAct
                              ? null
                              : () => unawaited(
                                  _runOp(
                                    l10n.setAIntLbUnlinked,
                                    () => client.unlinkListenBrainz(),
                                  ),
                                ),
                          icon: Icon(
                            LucideIcons.unlink,
                            size: 15,
                            color: c.err,
                          ),
                          label: Text(
                            l10n.setAIntUnlink,
                            style: TextStyle(color: c.err),
                          ),
                        ),
                      ],
                    ),
                  ] else if (!_loading) ...[
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('settings-integrations-lb-token'),
                      controller: _tokenCtrl,
                      enabled: canAct,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: l10n.setAIntLbUserTokenLabel,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        key: const Key('settings-integrations-lb-link'),
                        onPressed: !canAct
                            ? null
                            : () {
                                final tok = _tokenCtrl.text.trim();
                                if (tok.isEmpty) {
                                  setState(() {
                                    _error = l10n.setAIntTokenRequired;
                                    _infoMsg = null;
                                  });
                                  return;
                                }
                                unawaited(
                                  _runOp(
                                    l10n.setAIntLbLinked,
                                    () => client.linkListenBrainz(token: tok),
                                    onSuccess: _tokenCtrl.clear,
                                  ),
                                );
                              },
                        icon: const Icon(LucideIcons.link, size: 15),
                        label: Text(l10n.setAIntLink),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        SettingsEditorialList(
          subheading: l10n.setAIntMbEnrichmentHeading,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (selectableFolders.length > 1) ...[
                    Row(
                      children: [
                        Text(
                          l10n.setALibraryScope,
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        DropdownButton<int?>(
                          key: const Key('settings-integrations-library-picker'),
                          value: _selectedLibraryId,
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(l10n.setAAllMyLibraries),
                            ),
                            for (final (id, name) in selectableFolders)
                              DropdownMenuItem<int?>(
                                value: id,
                                child: Text(
                                  name.isNotEmpty
                                      ? name
                                      : l10n.setALibraryNumber(id),
                                ),
                              ),
                          ],
                          onChanged: _busy ? null : _selectLibrary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  _EnrichmentProgressRow(
                    progressKey: const Key(
                      'settings-integrations-artist-progress',
                    ),
                    label: l10n.setAIntArtistMetadata,
                    summary: _enrichmentSummary(l10n, st?.artistInfo),
                    info: st?.artistInfo,
                  ),
                  const SizedBox(height: 12),
                  _EnrichmentProgressRow(
                    progressKey: const Key(
                      'settings-integrations-album-progress',
                    ),
                    label: l10n.setAIntAlbumMetadata,
                    summary: _enrichmentSummary(l10n, st?.albumInfo),
                    info: st?.albumInfo,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: AppTokens.spaceSm,
                    runSpacing: AppTokens.spaceXs,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('settings-integrations-mb-artist'),
                        onPressed: !canAct || st?.artistInfo.running == true
                            ? null
                            : () => unawaited(
                                _runOp(
                                  l10n.setAIntMbArtistStarted,
                                  () => client.triggerMusicBrainzArtistInfo(
                                    libraryId: _selectedLibraryId,
                                  ),
                                ),
                              ),
                        icon: const Icon(LucideIcons.users, size: 15),
                        label: Text(l10n.setAIntRunArtistEnrichment),
                      ),
                      OutlinedButton.icon(
                        key: const Key('settings-integrations-mb-album'),
                        onPressed: !canAct || st?.albumInfo.running == true
                            ? null
                            : () => unawaited(
                                _runOp(
                                  l10n.setAIntMbAlbumStarted,
                                  () => client.triggerMusicBrainzAlbumInfo(
                                    libraryId: _selectedLibraryId,
                                  ),
                                ),
                              ),
                        icon: const Icon(LucideIcons.disc3, size: 15),
                        label: Text(l10n.setAIntRunAlbumEnrichment),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EnrichmentProgressRow extends StatelessWidget {
  const _EnrichmentProgressRow({
    required this.progressKey,
    required this.label,
    required this.summary,
    required this.info,
  });

  final Key progressKey;
  final String label;
  final String summary;
  final OnzokuEnrichmentStatus? info;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final showProgress = info != null && (info!.running || info!.total > 0);
    final double? progressValue = info != null && info!.total > 0
        ? (info!.enriched / info!.total).clamp(0.0, 1.0)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(label, style: TextStyle(color: c.dim, fontSize: 13)),
            const Spacer(),
            Text(
              summary,
              style: TextStyle(
                color: c.text,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        if (showProgress) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              key: progressKey,
              value: progressValue,
              minHeight: 5,
            ),
          ),
        ],
      ],
    );
  }
}
