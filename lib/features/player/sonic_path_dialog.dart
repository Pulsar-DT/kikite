import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import 'player_widgets.dart';

/// Opens the Sonic Path ("Acoustic Bridge") dialog for building a smooth sonic
/// transition path between a starting track and a destination track.
Future<void> showSonicPathDialog(
  BuildContext context,
  WidgetRef ref, {
  Track? startTrack,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _SonicPathDialog(initialStartTrack: startTrack),
  );
}

class _SonicPathDialog extends ConsumerStatefulWidget {
  const _SonicPathDialog({this.initialStartTrack});

  final Track? initialStartTrack;

  @override
  ConsumerState<_SonicPathDialog> createState() => _SonicPathDialogState();
}

class _SonicPathDialogState extends ConsumerState<_SonicPathDialog> {
  Track? _startTrack;
  Track? _endTrack;
  bool _pickingStart = false;
  int _maxSteps = 8;

  late final TextEditingController _searchCtrl;
  Timer? _searchDebounce;
  bool _searching = false;
  List<Track> _searchResults = const [];
  String? _searchError;

  bool _building = false;
  int _buildGen = 0;
  String? _buildError;
  List<Track> _bridge = const [];
  bool _savingPlaylist = false;

  @override
  void initState() {
    super.initState();
    _startTrack =
        widget.initialStartTrack ?? ref.read(playbackProvider).currentTrack;
    _pickingStart = _startTrack == null;
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final q = raw.trim();
    if (q.isEmpty) {
      setState(() {
        _searching = false;
        _searchResults = const [];
        _searchError = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(_runSearch(q));
    });
  }

  Future<void> _runSearch(String query) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searchError = context.l10n.plrSonicConnectToSearch;
      });
      return;
    }
    try {
      final res = await client.search3(
        query,
        artistCount: 0,
        albumCount: 0,
        songCount: 18,
      );
      if (!mounted || _searchCtrl.text.trim() != query) return;
      setState(() {
        _searching = false;
        _searchResults = res.songs;
        _searchError = null;
      });
    } catch (e) {
      if (!mounted || _searchCtrl.text.trim() != query) return;
      setState(() {
        _searching = false;
        _searchError = '$e';
      });
    }
  }

  void _selectSearchedTrack(Track track) {
    _searchDebounce?.cancel();
    setState(() {
      if (_pickingStart) {
        _startTrack = track;
        _pickingStart = false;
      } else {
        _endTrack = track;
      }
      _searching = false;
      _searchCtrl.clear();
      _searchResults = const [];
      _searchError = null;
      _buildError = null;
    });
    if (_startTrack != null && _endTrack != null) {
      unawaited(_buildBridge());
    }
  }

  Future<void> _buildBridge() async {
    final gen = ++_buildGen;
    final start = _startTrack;
    final end = _endTrack;
    if (start == null || end == null) return;
    if (start.id == end.id) {
      setState(() {
        _building = false;
        _bridge = const [];
        _buildError = context.l10n.plrSonicPickTwoDifferent;
      });
      return;
    }
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _building = false;
        _buildError = context.l10n.plrSonicNoActiveServer;
      });
      return;
    }
    setState(() {
      _building = true;
      _buildError = null;
      _bridge = const [];
    });
    try {
      final path = await client.findSonicPath(
        start.id,
        end.id,
        maxSteps: _maxSteps,
      );
      if (!mounted || gen != _buildGen) return;
      setState(() {
        _building = false;
        _bridge = path;
        if (path.isEmpty) {
          _buildError = context.l10n.plrSonicNoBridgeFound;
        }
      });
    } catch (e) {
      if (!mounted || gen != _buildGen) return;
      setState(() {
        _building = false;
        _buildError = '$e';
      });
    }
  }

  Future<void> _playBridge() async {
    if (_bridge.isEmpty) return;
    final ctrl = ref.read(playbackControllerProvider);
    await ctrl.playTracks(_bridge, startIndex: 0);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _queueBridge() async {
    if (_bridge.isEmpty) return;
    final ctrl = ref.read(playbackControllerProvider);
    await ctrl.addToQueue(_bridge);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.plrSonicAddedBridgeToQueue(_bridge.length)),
      ),
    );
  }

  Future<void> _saveBridgeAsPlaylist() async {
    if (_bridge.isEmpty || _savingPlaylist) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final l10n = context.l10n;
    final startTitle = _startTrack?.title ?? _bridge.first.title;
    final endTitle = _endTrack?.title ?? _bridge.last.title;
    final defaultName = l10n.plrSonicBridgeDefaultName(startTitle, endTitle);
    final chosenName = await showDialog<String>(
      context: context,
      builder: (_) => _SaveBridgePlaylistDialog(defaultName: defaultName),
    );
    if (chosenName == null || chosenName.isEmpty || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _savingPlaylist = true);
    try {
      await client.createPlaylist(
        name: chosenName,
        songIds: [for (final t in _bridge) t.id],
      );
      container.invalidate(playlistsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.plrSonicSavedPlaylist(chosenName, _bridge.length),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.plrSonicFailedSavePlaylist('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingPlaylist = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      title: Row(
        children: [
          Icon(LucideIcons.waypoints, size: 19, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.plrSonicPathTitle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: l10n.commonClose,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(LucideIcons.x, size: 18),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.plrSonicPathDescription,
                  style: TextStyle(fontSize: 12.5, color: c.dim),
                ),
                const SizedBox(height: 12),
                _EndpointCard(
                  label: l10n.plrSonicStartTrack,
                  track: _startTrack,
                  active: _pickingStart,
                  onChangeTap: () => setState(() => _pickingStart = true),
                ),
                const SizedBox(height: 8),
                _EndpointCard(
                  label: l10n.plrSonicDestinationTrack,
                  track: _endTrack,
                  active: !_pickingStart,
                  onChangeTap: () => setState(() => _pickingStart = false),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    labelText: _pickingStart
                        ? l10n.plrSonicSearchStartTrack
                        : l10n.plrSonicSearchDestinationTrack,
                    hintText: l10n.plrSonicSearchHint,
                    prefixIcon: const Icon(LucideIcons.search, size: 16),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: l10n.plrClearSearch,
                            onPressed: () {
                              _searchCtrl.clear();
                              _onSearchChanged('');
                            },
                            icon: const Icon(LucideIcons.x, size: 15),
                          )
                        : null,
                  ),
                ),
                if (_searching)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                if (_searchError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _searchError!,
                      style: TextStyle(fontSize: 12, color: c.err),
                    ),
                  ),
                if (_searchResults.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 190),
                      child: Material(
                        color: c.card,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          side: BorderSide(color: c.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _searchResults.length,
                          itemBuilder: (ctx, i) {
                            final t = _searchResults[i];
                            return ListTile(
                              dense: true,
                              leading: CoverArtView(
                                coverIdOrUrl: trackCoverId(t),
                                size: 34,
                                radius: 6,
                              ),
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                t.formattedArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: c.dim),
                              ),
                              trailing: Text(
                                formatDurationSeconds(t.duration),
                                style: TextStyle(fontSize: 11.5, color: c.dim),
                              ),
                              onTap: () => _selectSearchedTrack(t),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.plrSonicBridgeLength,
                          style: TextStyle(fontSize: 12.5, color: c.dim),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          value: _maxSteps,
                          items: [
                            DropdownMenuItem(
                              value: 5,
                              child: Text(l10n.trackCountLabel(5)),
                            ),
                            DropdownMenuItem(
                              value: 8,
                              child: Text(l10n.trackCountLabel(8)),
                            ),
                            DropdownMenuItem(
                              value: 12,
                              child: Text(l10n.trackCountLabel(12)),
                            ),
                            DropdownMenuItem(
                              value: 16,
                              child: Text(l10n.trackCountLabel(16)),
                            ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _maxSteps = v);
                            if (_startTrack != null && _endTrack != null) {
                              unawaited(_buildBridge());
                            }
                          },
                        ),
                      ],
                    ),
                    FilledButton.icon(
                      onPressed:
                          _building || _startTrack == null || _endTrack == null
                          ? null
                          : _buildBridge,
                      icon: const Icon(LucideIcons.sparkles, size: 15),
                      label: Text(
                        _building
                            ? l10n.plrSonicBuilding
                            : l10n.plrSonicBuildBridge,
                      ),
                    ),
                  ],
                ),
                if (_building)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                if (_buildError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      _buildError!,
                      style: TextStyle(fontSize: 12.5, color: c.err),
                    ),
                  ),
                if (_bridge.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    l10n.plrSonicPreviewCount(_bridge.length),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: Material(
                      color: c.card,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        side: BorderSide(color: c.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _bridge.length,
                        itemBuilder: (ctx, i) {
                          final t = _bridge[i];
                          return ListTile(
                            dense: true,
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 20,
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.dim,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                CoverArtView(
                                  coverIdOrUrl: trackCoverId(t),
                                  size: 32,
                                  radius: 6,
                                ),
                              ],
                            ),
                            title: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              t.formattedArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: c.dim),
                            ),
                            trailing: Text(
                              formatDurationSeconds(t.duration),
                              style: TextStyle(fontSize: 11.5, color: c.dim),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (_bridge.isNotEmpty) ...[
          OutlinedButton.icon(
            onPressed: _savingPlaylist ? null : _saveBridgeAsPlaylist,
            icon: const Icon(LucideIcons.listPlus, size: 15),
            label: Text(
              _savingPlaylist
                  ? l10n.plrSavingEllipsis
                  : l10n.plrSonicSavePlaylist,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _queueBridge,
            icon: const Icon(LucideIcons.listEnd, size: 15),
            label: Text(l10n.plrSonicAddToQueue),
          ),
          FilledButton.icon(
            onPressed: _playBridge,
            icon: const Icon(LucideIcons.play, size: 15),
            label: Text(l10n.plrSonicPlayBridge),
          ),
        ] else
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
      ],
    );
  }
}

class _EndpointCard extends StatelessWidget {
  const _EndpointCard({
    required this.label,
    required this.track,
    required this.active,
    required this.onChangeTap,
  });

  final String label;
  final Track? track;
  final bool active;
  final VoidCallback onChangeTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onChangeTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(
            color: active ? c.accent : c.line,
            width: active ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            if (track != null)
              CoverArtView(
                coverIdOrUrl: trackCoverId(track!),
                size: 34,
                radius: 6,
              )
            else
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.elevated,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(LucideIcons.music, size: 16, color: c.dim),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: active ? c.accent : c.dim,
                    ),
                  ),
                  Text(
                    track != null
                        ? '${track!.title} — ${track!.formattedArtist}'
                        : context.l10n.plrSonicSelectUsingSearch,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: track != null ? c.text : c.dim,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onChangeTap,
              child: Text(
                active
                    ? context.l10n.plrSonicPicking
                    : context.l10n.plrSonicChange,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveBridgePlaylistDialog extends StatefulWidget {
  const _SaveBridgePlaylistDialog({required this.defaultName});

  final String defaultName;

  @override
  State<_SaveBridgePlaylistDialog> createState() =>
      _SaveBridgePlaylistDialogState();
}

class _SaveBridgePlaylistDialogState extends State<_SaveBridgePlaylistDialog> {
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.defaultName,
  );

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.plrSonicSaveBridgeTitle),
      content: TextField(
        controller: _nameCtrl,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.playlistNameHint),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _nameCtrl.text.trim()),
          child: Text(context.l10n.commonSave),
        ),
      ],
    );
  }
}
