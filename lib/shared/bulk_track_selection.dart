import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/providers.dart';
import '../core/api/subsonic_models.dart';
import '../core/desktop/drag_payload.dart';
import '../core/downloads/download_storage.dart';
import '../core/theme/haptics.dart';
import '../core/theme/tokens.dart';
import '../core/theme/widgets.dart';
import '../features/player/player_widgets.dart';
import '../features/playlists/playlist_dialogs.dart';
import '../l10n/l10n.dart';

typedef TrackKeyBuilder = String Function(Track track, int index);

/// Controller managing multi-select track selection state across list views.
class TrackSelectionController extends ChangeNotifier {
  TrackSelectionController({TrackKeyBuilder? keyBuilder})
    : _keyBuilder = keyBuilder ?? _defaultKeyBuilder;

  static String _defaultKeyBuilder(Track track, int _) => track.id;

  final TrackKeyBuilder _keyBuilder;
  final Set<String> _selectedKeys = <String>{};
  bool _selectionMode = false;
  int? _anchorIndex;

  bool get selectionMode => _selectionMode;
  bool get isActive => _selectionMode || _selectedKeys.isNotEmpty;
  int get count => _selectedKeys.length;
  Set<String> get selectedKeys => Set<String>.unmodifiable(_selectedKeys);
  int? get anchorIndex => _anchorIndex;

  String keyFor(Track track, int index) => _keyBuilder(track, index);

  bool isSelected(Track track, int index) =>
      _selectedKeys.contains(_keyBuilder(track, index));

  void enterSelectionMode() {
    if (_selectionMode) return;
    _selectionMode = true;
    notifyListeners();
  }

  void toggleSelectionMode() {
    if (isActive) {
      clear();
    } else {
      enterSelectionMode();
    }
  }

  void clear() {
    if (!_selectionMode && _selectedKeys.isEmpty && _anchorIndex == null) {
      return;
    }
    _selectionMode = false;
    _selectedKeys.clear();
    _anchorIndex = null;
    notifyListeners();
  }

  void selectAll(List<Track> tracks) {
    _selectionMode = true;
    _selectedKeys
      ..clear()
      ..addAll([
        for (var i = 0; i < tracks.length; i++) _keyBuilder(tracks[i], i),
      ]);
    _anchorIndex = tracks.isEmpty ? null : 0;
    notifyListeners();
  }

  void toggle(Track track, int index, {bool enterMode = true}) {
    final key = _keyBuilder(track, index);
    if (_selectedKeys.contains(key)) {
      _selectedKeys.remove(key);
    } else {
      _selectedKeys.add(key);
    }
    if (enterMode) {
      _selectionMode = true;
    }
    _anchorIndex = index;
    notifyListeners();
  }

  void selectRange(List<Track> tracks, int toIndex) {
    if (tracks.isEmpty || toIndex < 0 || toIndex >= tracks.length) return;
    final anchor = (_anchorIndex ?? toIndex).clamp(0, tracks.length - 1);
    final start = anchor < toIndex ? anchor : toIndex;
    final end = anchor > toIndex ? anchor : toIndex;
    _selectionMode = true;
    for (var i = start; i <= end; i++) {
      _selectedKeys.add(_keyBuilder(tracks[i], i));
    }
    _anchorIndex ??= anchor;
    notifyListeners();
  }

  void handlePrimaryTap(
    List<Track> tracks,
    int index, {
    bool shiftPressed = false,
  }) {
    if (index < 0 || index >= tracks.length) return;
    if (shiftPressed) {
      selectRange(tracks, index);
    } else {
      toggle(tracks[index], index);
    }
  }

  List<Track> selectedTracks(List<Track> tracks) => [
    for (var i = 0; i < tracks.length; i++)
      if (isSelected(tracks[i], i)) tracks[i],
  ];

  List<int> selectedIndices(List<Track> tracks) => [
    for (var i = 0; i < tracks.length; i++)
      if (isSelected(tracks[i], i)) i,
  ];

  void pruneToTracks(List<Track> tracks) {
    final valid = {
      for (var i = 0; i < tracks.length; i++) _keyBuilder(tracks[i], i),
    };
    final before = _selectedKeys.length;
    _selectedKeys.retainAll(valid);
    if (_selectedKeys.isEmpty && _selectionMode) {
      _anchorIndex = null;
    }
    if (_selectedKeys.length != before) {
      notifyListeners();
    }
  }
}

/// Returns whether a modifier key for multi-selection is currently held.
({bool shift, bool toggle}) readSelectionModifiers() {
  final kb = HardwareKeyboard.instance;
  return (
    shift: kb.isShiftPressed,
    toggle: kb.isControlPressed || kb.isMetaPressed,
  );
}

/// Track row wrapper supporting desktop `Shift+Click` range select,
/// `Ctrl/Cmd+Click` toggle, and mobile long-press / checkbox selection mode.
class SelectableTrackRow extends ConsumerWidget {
  const SelectableTrackRow({
    super.key,
    required this.controller,
    required this.track,
    required this.trackList,
    required this.listIndex,
    this.displayIndex,
    this.showCover = false,
    this.includeAlbumAction = false,
    this.onNavigateAway,
    this.onPlayTap,
  });

  final TrackSelectionController controller;
  final Track track;
  final List<Track> trackList;
  final int listIndex;
  final int? displayIndex;
  final bool showCover;
  final bool includeAlbumAction;
  final VoidCallback? onNavigateAway;
  final VoidCallback? onPlayTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isActive = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id == track.id),
    );
    final isPlaying = ref.watch(
      playbackProvider.select(
        (s) => s.currentTrack?.id == track.id && s.playing,
      ),
    );
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, track.id);
    final ctrl = ref.read(playbackControllerProvider);

    Future<void> showMenuAt(Offset globalPos) => showTrackContextMenuAt(
      context: context,
      ref: ref,
      track: track,
      globalPos: globalPos,
      trackList: trackList,
      listIndex: listIndex,
      includeAlbumAction: includeAlbumAction,
      onNavigateAway: onNavigateAway,
    );

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final inSelectionMode = controller.isActive;
        final selected = controller.isSelected(track, listIndex);

        void onRowTap() {
          final mods = readSelectionModifiers();
          if (inSelectionMode || mods.shift || mods.toggle) {
            AppHaptics.selection();
            controller.handlePrimaryTap(
              trackList,
              listIndex,
              shiftPressed: mods.shift,
            );
            return;
          }
          if (isActive) {
            unawaited(ctrl.togglePlayPause());
          } else if (onPlayTap != null) {
            onPlayTap!();
          } else {
            unawaited(ctrl.playTracks(trackList, startIndex: listIndex));
          }
        }

        final rowContent = GestureDetector(
          onSecondaryTapDown: (d) => showMenuAt(d.globalPosition),
          onLongPress: () {
            AppHaptics.medium();
            final mods = readSelectionModifiers();
            controller.handlePrimaryTap(
              trackList,
              listIndex,
              shiftPressed: mods.shift,
            );
          },
          child: DecoratedBox(
            decoration: selected
                ? BoxDecoration(
                    color: c.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(
                      color: c.accent.withValues(alpha: 0.45),
                    ),
                  )
                : const BoxDecoration(),
            child: Row(
              children: [
                if (inSelectionMode)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Checkbox(
                      value: selected,
                      visualDensity: VisualDensity.compact,
                      onChanged: (_) {
                        final mods = readSelectionModifiers();
                        controller.handlePrimaryTap(
                          trackList,
                          listIndex,
                          shiftPressed: mods.shift,
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: TrackRowTile(
                    track: track,
                    index: displayIndex,
                    showCover: showCover,
                    isActive: isActive,
                    isPlaying: isPlaying,
                    onTap: onRowTap,
                    onPlayNext: () => ctrl.playNext([track]),
                    onAddToQueue: () => ctrl.addToQueue([track]),
                    onOpenAlbum:
                        hasAccount &&
                            includeAlbumAction &&
                            track.albumId.isNotEmpty
                        ? () {
                            onNavigateAway?.call();
                            unawaited(
                              context.push(
                                '/album/${Uri.encodeComponent(track.albumId)}',
                              ),
                            );
                          }
                        : null,
                    onMenuPressed: showMenuAt,
                  ),
                ),
              ],
            ),
          ),
        );

        final selectedTracks = selected
            ? controller.selectedTracks(trackList)
            : const <Track>[];
        final dragPayload = selectedTracks.length > 1
            ? MusicDragPayload.tracks(selectedTracks)
            : MusicDragPayload.track(track);

        return DesktopMusicDraggable(
          payload: dragPayload,
          child: rowContent,
        );
      },
    );
  }
}

/// Toggle chip/button shown in track section headers to enter or exit bulk selection.
class BulkSelectToggleButton extends StatelessWidget {
  const BulkSelectToggleButton({
    super.key,
    required this.controller,
    this.compact = false,
  });

  final TrackSelectionController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final active = controller.isActive;
        return OutlinedButton.icon(
          onPressed: controller.toggleSelectionMode,
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: 6,
            ),
            foregroundColor: active ? c.accent : c.dim,
            side: BorderSide(color: active ? c.accentLine : c.line),
          ),
          icon: Icon(
            active ? LucideIcons.checkSquare : LucideIcons.listChecks,
            size: 14,
          ),
          label: Text(
            active ? context.l10n.commonDone : context.l10n.miscSelect,
            style: const TextStyle(fontSize: 12),
          ),
        );
      },
    );
  }
}

/// Floating action bar rendered when [controller.isActive] is true.
class BulkTrackActionBar extends ConsumerStatefulWidget {
  const BulkTrackActionBar({
    super.key,
    required this.controller,
    required this.tracks,
    this.onRemoveFromPlaylist,
    this.bottomMargin = 12,
  });

  final TrackSelectionController controller;
  final List<Track> tracks;
  final Future<void> Function(List<Track> selected, List<int> indices)?
  onRemoveFromPlaylist;
  final double bottomMargin;

  @override
  ConsumerState<BulkTrackActionBar> createState() => _BulkTrackActionBarState();
}

class _BulkTrackActionBarState extends ConsumerState<BulkTrackActionBar> {
  bool _busy = false;

  Future<void> _toggleStar(List<Track> selected, bool star) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || selected.isEmpty || _busy) return;
    setState(() => _busy = true);
    final ctrl = ref.read(playbackControllerProvider);
    var updated = 0;
    try {
      for (final track in selected) {
        if (star) {
          await client.star(id: track.id);
        } else {
          await client.unstar(id: track.id);
        }
        ctrl.updateTrackStarred(track.id, star);
        updated++;
      }
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        final cache = ref.read(serverCacheProvider);
        cache.invalidate(srv.id, 'starred');
        cache.invalidate(srv.id, 'libraryOverview');
      }
      ref.invalidate(starredProvider);
      ref.invalidate(libraryOverviewProvider);
      if (!mounted) return;
      final l10n = context.l10n;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            star
                ? l10n.miscBulkAddedToFavorites(updated)
                : l10n.miscBulkRemovedFromFavorites(updated),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotUpdateFavorites('$e'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hasAccount = ref.watch(subsonicClientProvider) != null;
    final starredIds = ref.watch(
      starredProvider.select(
        (v) => {
          for (final t in v.asData?.value.songs ?? const <Track>[]) t.id,
        },
      ),
    );

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (!widget.controller.isActive) return const SizedBox.shrink();
        final selected = widget.controller.selectedTracks(widget.tracks);
        final selectedIndices = widget.controller.selectedIndices(
          widget.tracks,
        );
        final count = selected.length;
        final allSelected =
            widget.tracks.isNotEmpty && count == widget.tracks.length;
        final allStarred =
            selected.isNotEmpty &&
            selected.every(
              (t) => t.starred.isNotEmpty || starredIds.contains(t.id),
            );
        final ctrl = ref.read(playbackControllerProvider);

        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, widget.bottomMargin),
            child: Material(
              elevation: 8,
              color: c.elevated,
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 920),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  border: Border.all(color: c.accentLine),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.miscSelectedCount(count),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.accent,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: widget.tracks.isEmpty
                          ? null
                          : () {
                              if (allSelected) {
                                widget.controller.clear();
                                widget.controller.enterSelectionMode();
                              } else {
                                widget.controller.selectAll(widget.tracks);
                              }
                            },
                      icon: Icon(
                        allSelected
                            ? LucideIcons.square
                            : LucideIcons.checkCheck,
                        size: 14,
                      ),
                      label: Text(
                        allSelected ? l10n.commonNone : l10n.miscSelectAll,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: count == 0 || _busy
                          ? null
                          : () async {
                              await ctrl.playNext(selected);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.l10n.miscBulkPlayingNext(count),
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(LucideIcons.listStart, size: 14),
                      label: Text(l10n.miscPlayNextTitle),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: count == 0 || _busy
                          ? null
                          : () async {
                              await ctrl.addToQueue(selected);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.l10n.miscBulkAddedToQueue(count),
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(LucideIcons.listPlus, size: 14),
                      label: Text(l10n.miscAddToQueueTitle),
                    ),
                    if (hasAccount)
                      OutlinedButton.icon(
                        onPressed: count == 0 || _busy
                            ? null
                            : () => showAddToPlaylistDialog(
                                context,
                                ref,
                                songIds: [for (final t in selected) t.id],
                                itemLabel: l10n.miscTracksCountRaw(count),
                              ),
                        icon: const Icon(LucideIcons.listMusic, size: 14),
                        label: Text(l10n.miscAddToPlaylistTitle),
                      ),
                    if (hasAccount && DownloadStorage.isSupported)
                      OutlinedButton.icon(
                        onPressed: count == 0 || _busy
                            ? null
                            : () async {
                                await ref
                                    .read(downloadManagerProvider)
                                    .enqueueTracks(selected);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.l10n.miscBulkQueuedForDownload(
                                        count,
                                      ),
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(LucideIcons.download, size: 14),
                        label: Text(l10n.commonDownload),
                      ),
                    if (hasAccount)
                      OutlinedButton.icon(
                        onPressed: count == 0 || _busy
                            ? null
                            : () => _toggleStar(selected, !allStarred),
                        icon: Icon(
                          allStarred ? Icons.star : Icons.star_border,
                          size: 15,
                          color: allStarred ? c.accent : null,
                        ),
                        label: Text(
                          allStarred ? l10n.miscUnstar : l10n.miscStar,
                        ),
                      ),
                    if (hasAccount && widget.onRemoveFromPlaylist != null)
                      OutlinedButton.icon(
                        onPressed: count == 0 || _busy
                            ? null
                            : () async {
                                setState(() => _busy = true);
                                try {
                                  await widget.onRemoveFromPlaylist!(
                                    selected,
                                    selectedIndices,
                                  );
                                } finally {
                                  if (mounted) setState(() => _busy = false);
                                }
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.err,
                          side: BorderSide(color: c.err.withValues(alpha: 0.45)),
                        ),
                        icon: const Icon(LucideIcons.trash2, size: 14),
                        label: Text(l10n.commonRemove),
                      ),
                    IconButton(
                      tooltip: l10n.miscClearSelection,
                      onPressed: _busy ? null : widget.controller.clear,
                      icon: const Icon(LucideIcons.x, size: 16),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
