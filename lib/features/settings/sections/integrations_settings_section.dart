import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
        _status?.albumInfo.running == true;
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
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _status = null;
          _folders = const [];
          _selectedLibraryId = null;
          _error = null;
        });
      }
      _syncPoll();
      return;
    }

    if (mounted) {
      setState(() {
        _loading = _status == null;
        _error = null;
      });
    }

    List<MusicFolder> folders = _folders;
    try {
      folders = await client.getMusicFolders();
    } catch (_) {
      // Folder list is optional; default to all libraries.
    }

    if (!mounted) return;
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
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    if (!silent && mounted) {
      setState(() {
        _loading = _status == null;
        _error = null;
      });
    }
    try {
      final st = await client.getOnzokuIntegrations(
        libraryId: _selectedLibraryId,
      );
      if (!mounted) return;
      setState(() {
        _status = st;
        _loading = false;
        _error = null;
      });
      _syncPoll();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = e.message;
      });
      _syncPoll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = '$e';
      });
      _syncPoll();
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

  Future<void> _runOp(String okMsg, Future<void> Function() op) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _infoMsg = null;
    });
    try {
      await op();
      await _loadStatus();
      if (mounted) setState(() => _infoMsg = okMsg);
    } on SubsonicException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _enrichmentSummary(OnzokuEnrichmentStatus? info) {
    if (info == null) return _loading ? 'Loading…' : 'Unknown';
    return '${info.enriched}/${info.total} enriched${info.running ? ' (running)' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);

    if (srv != null && srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadAll());
      });
    }

    final st = _status;
    final linked = st?.listenBrainzLinked == true;
    final lbStatusLabel = st == null
        ? (_loading ? 'Loading…' : 'Unavailable')
        : (linked
              ? (st.listenBrainzUser.isNotEmpty
                    ? 'Linked (${st.listenBrainzUser})'
                    : 'Linked')
              : 'Not linked');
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
                              'Account status',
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
                        tooltip: 'Refresh integrations',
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
                          'Feedback sync',
                          style: TextStyle(color: c.dim, fontSize: 13),
                        ),
                        const Spacer(),
                        Text(
                          st!.listenBrainzSyncing
                              ? 'Syncing (${st.listenBrainzTotal})'
                              : (st.listenBrainzLastSynced.isNotEmpty
                                    ? 'Synced ${st.listenBrainzLastSynced.split('T').first}'
                                    : 'Idle'),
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
                          onPressed: _busy || client == null
                              ? null
                              : () => unawaited(
                                  _runOp(
                                    'ListenBrainz sync started.',
                                    () => client.syncListenBrainz(),
                                  ),
                                ),
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: const Text('Sync now'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('settings-integrations-lb-unlink'),
                          onPressed: _busy || client == null
                              ? null
                              : () => unawaited(
                                  _runOp(
                                    'ListenBrainz unlinked.',
                                    () => client.unlinkListenBrainz(),
                                  ),
                                ),
                          icon: Icon(
                            LucideIcons.unlink,
                            size: 15,
                            color: c.err,
                          ),
                          label: Text(
                            'Unlink',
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
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: 'ListenBrainz user token',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        key: const Key('settings-integrations-lb-link'),
                        onPressed: _busy || client == null
                            ? null
                            : () => unawaited(
                                _runOp('ListenBrainz linked.', () async {
                                  final tok = _tokenCtrl.text.trim();
                                  if (tok.isEmpty) {
                                    throw StateError('Token is required.');
                                  }
                                  await client.linkListenBrainz(token: tok);
                                  if (mounted) _tokenCtrl.clear();
                                }),
                              ),
                        icon: const Icon(LucideIcons.link, size: 15),
                        label: const Text('Link'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        SettingsEditorialList(
          subheading: 'MusicBrainz enrichment',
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
                          'Library scope',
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
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('All my libraries'),
                            ),
                            for (final (id, name) in selectableFolders)
                              DropdownMenuItem<int?>(
                                value: id,
                                child: Text(name.isNotEmpty ? name : 'Library $id'),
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
                    label: 'Artist metadata',
                    summary: _enrichmentSummary(st?.artistInfo),
                    info: st?.artistInfo,
                  ),
                  const SizedBox(height: 12),
                  _EnrichmentProgressRow(
                    progressKey: const Key(
                      'settings-integrations-album-progress',
                    ),
                    label: 'Album metadata',
                    summary: _enrichmentSummary(st?.albumInfo),
                    info: st?.albumInfo,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: AppTokens.spaceSm,
                    runSpacing: AppTokens.spaceXs,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('settings-integrations-mb-artist'),
                        onPressed:
                            _busy ||
                                client == null ||
                                st?.artistInfo.running == true
                            ? null
                            : () => unawaited(
                                _runOp(
                                  'MusicBrainz artist enrichment started.',
                                  () => client.triggerMusicBrainzArtistInfo(
                                    libraryId: _selectedLibraryId,
                                  ),
                                ),
                              ),
                        icon: const Icon(LucideIcons.users, size: 15),
                        label: const Text('Run artist enrichment'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('settings-integrations-mb-album'),
                        onPressed:
                            _busy ||
                                client == null ||
                                st?.albumInfo.running == true
                            ? null
                            : () => unawaited(
                                _runOp(
                                  'MusicBrainz album enrichment started.',
                                  () => client.triggerMusicBrainzAlbumInfo(
                                    libraryId: _selectedLibraryId,
                                  ),
                                ),
                              ),
                        icon: const Icon(LucideIcons.disc3, size: 15),
                        label: const Text('Run album enrichment'),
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
