import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kikite/l10n/l10n.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_helpers.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../shared/bulk_track_selection.dart';
import '../player/player_widgets.dart';
import 'library_providers.dart';

/// Shared responsive album grid with pagination controls used by Genres and Decades tabs.
class _PaginatedAlbumGrid extends ConsumerWidget {
  const _PaginatedAlbumGrid({
    required this.albums,
    required this.loadingInitial,
    required this.hasMore,
    required this.loadingMore,
    required this.onLoadMore,
    this.error,
    this.onRetry,
    this.emptyLabel,
  });

  final List<Album> albums;
  final bool loadingInitial;
  final bool hasMore;
  final bool loadingMore;
  final Future<void> Function() onLoadMore;
  final String? error;
  final VoidCallback? onRetry;
  final String? emptyLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    if (loadingInitial && albums.isEmpty) {
      return const SkeletonAlbumGrid();
    }
    if (error != null && albums.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.brwCouldNotLoadAlbums,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                error!,
                style: TextStyle(color: c.dim, fontSize: 12.5),
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: AppTokens.spaceMd),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(LucideIcons.refreshCw, size: 15),
                  label: Text(l10n.commonRetry),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (albums.isEmpty) {
      return Center(
        child: Text(
          emptyLabel ?? l10n.brwNoAlbumsFound,
          style: TextStyle(color: c.dim),
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (hasMore && !loadingMore && error == null && n.metrics.extentAfter < 320) {
          unawaited(onLoadMore());
        }
        return false;
      },
      child: LayoutBuilder(
        builder: (context, gridConstraints) {
          final gridWidth = (gridConstraints.maxWidth - AppTokens.spaceLg * 2)
              .clamp(160.0, double.infinity);
          final crossAxisCount = math.max(
            1,
            ((gridWidth + AppTokens.spaceLg) / (205 + AppTokens.spaceLg)).ceil(),
          );
          final itemWidth =
              (gridWidth - AppTokens.spaceLg * (crossAxisCount - 1)) /
              crossAxisCount;
          final textAllowance = MediaQuery.textScalerOf(context).scale(46) + 12;

          return CustomScrollView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(640),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.spaceLg,
                  4,
                  AppTokens.spaceLg,
                  AppTokens.spaceLg,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: AppTokens.spaceLg,
                    crossAxisSpacing: AppTokens.spaceLg,
                    mainAxisExtent: itemWidth + textAllowance,
                  ),
                  delegate: SliverChildBuilderDelegate((context, idx) {
                    final al = albums[idx];
                    return AlbumCard(
                      album: al,
                      coverSize: itemWidth,
                      onTap: () =>
                          context.push('/album/${Uri.encodeComponent(al.id)}'),
                      onPlay: () => unawaited(
                        playAlbumById(
                          context,
                          ref,
                          al.id,
                          albumName: al.name,
                          prefetchedTracks: al.songs,
                        ),
                      ),
                      onContextMenu: (pos) =>
                          showAlbumContextMenu(context, ref, al, pos),
                    );
                  }, childCount: albums.length),
                ),
              ),
              if (hasMore || loadingMore || error != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
                    child: Center(
                      child: loadingMore
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            )
                          : error != null
                          ? OutlinedButton.icon(
                              onPressed: () => unawaited(onLoadMore()),
                              icon: const Icon(LucideIcons.refreshCw, size: 15),
                              label: Text(l10n.brwRetryLoadingAlbums),
                            )
                          : OutlinedButton.icon(
                              onPressed: () => unawaited(onLoadMore()),
                              icon: const Icon(LucideIcons.chevronDown, size: 15),
                              label: Text(l10n.brwLoadMoreAlbums),
                            ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BrowseFilterBox extends StatelessWidget {
  const _BrowseFilterBox({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 34,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(fontSize: 12.5, color: c.text),
        decoration: InputDecoration(
          isDense: true,
          hintText: hintText,
          hintStyle: TextStyle(fontSize: 12.5, color: c.faint),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 7,
          ),
          prefixIcon: Icon(LucideIcons.search, size: 14, color: c.dim),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  tooltip: context.l10n.detailClearFilter,
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: Icon(LucideIcons.x, size: 14, color: c.dim),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 30,
            minHeight: 30,
          ),
          filled: true,
          fillColor: c.elevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            borderSide: BorderSide(color: c.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            borderSide: BorderSide(color: c.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            borderSide: BorderSide(color: c.accentLine),
          ),
        ),
      ),
    );
  }
}

/// Genre browser with album drill-down and quick genre playback.
class LibraryGenresTab extends ConsumerStatefulWidget {
  const LibraryGenresTab({super.key});

  @override
  ConsumerState<LibraryGenresTab> createState() => _LibraryGenresTabState();
}

class _LibraryGenresTabState extends ConsumerState<LibraryGenresTab> {
  static const int _pageSize = 60;

  final TextEditingController _filterCtrl = TextEditingController();
  String _filter = '';

  String? _selectedGenre;
  int _epoch = 0;
  List<Album> _albums = const [];
  bool _loadingInitial = false;
  bool _loadingMore = false;
  bool _exhausted = false;
  String? _error;
  bool _playingGenre = false;

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  void _selectGenre(String genre) {
    AppHaptics.selection();
    setState(() {
      _selectedGenre = genre;
      _epoch++;
      _albums = const [];
      _loadingInitial = true;
      _loadingMore = false;
      _exhausted = false;
      _error = null;
    });
    unawaited(_loadMoreAlbums(initial: true));
  }

  void _clearGenre() {
    setState(() {
      _selectedGenre = null;
      _epoch++;
      _albums = const [];
      _loadingInitial = false;
      _loadingMore = false;
      _exhausted = false;
      _error = null;
    });
  }

  Future<void> _loadMoreAlbums({bool initial = false}) async {
    final genre = _selectedGenre;
    if (genre == null) return;
    if (!initial && (_loadingMore || _exhausted)) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = _epoch;
    setState(() {
      if (initial) {
        _loadingInitial = true;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final offset = initial ? 0 : _albums.length;
      final page = await client.getAlbumList2(
        type: 'byGenre',
        genre: genre,
        size: _pageSize,
        offset: offset,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _albums = initial ? page : [..._albums, ...page];
        _loadingInitial = false;
        _loadingMore = false;
        if (page.length < _pageSize) {
          _exhausted = true;
        }
      });
    } catch (e) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _loadingInitial = false;
        _loadingMore = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _playGenre(String genre, {required bool shuffle}) async {
    if (_playingGenre) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() => _playingGenre = true);
    try {
      var tracks = shuffle
          ? await client.getRandomSongs(size: 50, genre: genre)
          : await client.getSongsByGenre(genre, count: 50);
      if (tracks.isEmpty) {
        tracks = await client.getRandomSongs(size: 50, genre: genre);
      }
      if (!mounted) return;
      if (tracks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.brwNoTracksFoundForGenre(genre))),
        );
        return;
      }
      await ref.read(playbackControllerProvider).playTracks(tracks);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwCouldNotPlayGenre('$e'))),
      );
    } finally {
      if (mounted) setState(() => _playingGenre = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    ref.listen<String?>(activeServerProvider.select((s) => s?.id), (prev, next) {
      if (prev != next) {
        _clearGenre();
      }
    });

    if (_selectedGenre != null) {
      final genre = _selectedGenre!;
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              4,
              AppTokens.spaceLg,
              10,
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _clearGenre,
                  icon: const Icon(LucideIcons.arrowLeft, size: 15),
                  label: Text(l10n.brwAllGenres),
                ),
                Text(
                  genre,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (!_loadingInitial)
                  Text(
                    _exhausted
                        ? l10n.albumCountLabel(_albums.length)
                        : l10n.brwAlbumsCountPlus(_albums.length),
                    style: TextStyle(color: c.dim, fontSize: 12.5),
                  ),
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  onPressed: _playingGenre
                      ? null
                      : () => _playGenre(genre, shuffle: false),
                  icon: const Icon(LucideIcons.play, size: 14),
                  label: Text(l10n.commonPlay),
                ),
                OutlinedButton.icon(
                  onPressed: _playingGenre
                      ? null
                      : () => _playGenre(genre, shuffle: true),
                  icon: const Icon(LucideIcons.shuffle, size: 14),
                  label: Text(l10n.commonShuffle),
                ),
              ],
            ),
          ),
          Expanded(
            child: _PaginatedAlbumGrid(
              albums: _albums,
              loadingInitial: _loadingInitial,
              hasMore: !_exhausted && !_loadingInitial,
              loadingMore: _loadingMore,
              onLoadMore: () => _loadMoreAlbums(),
              error: _error,
              onRetry: () => _loadMoreAlbums(initial: true),
              emptyLabel: l10n.brwNoAlbumsTaggedWithGenre(genre),
            ),
          ),
        ],
      );
    }

    final genresAsync = ref.watch(libraryGenresProvider);
    return genresAsync.when(
      loading: () => const SkeletonTrackList(),
      error: (e, _) => NetworkErrorView(
        message: e.toString(),
        onRetry: () => ref.invalidate(libraryGenresProvider),
        onBrowseDownloads: () => context.go('/downloads'),
      ),
      data: (genres) {
        if (genres.isEmpty) {
          return Center(
            child: Text(l10n.brwNoGenresFound, style: TextStyle(color: c.dim)),
          );
        }
        final q = _filter.trim().toLowerCase();
        final filtered = q.isEmpty
            ? genres
            : genres.where((g) => g.value.toLowerCase().contains(q)).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceLg,
                4,
                AppTokens.spaceLg,
                10,
              ),
              child: Row(
                children: [
                  Text(
                    q.isEmpty
                        ? l10n.brwGenresCount(genres.length)
                        : l10n.brwFilteredGenresCount(
                            filtered.length,
                            genres.length,
                          ),
                    style: TextStyle(color: c.dim, fontSize: 12.5),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: _BrowseFilterBox(
                          controller: _filterCtrl,
                          hintText: l10n.brwFilterGenresHint,
                          onChanged: (v) => setState(() => _filter = v),
                          onClear: () {
                            _filterCtrl.clear();
                            setState(() => _filter = '');
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        l10n.brwNoGenresMatch(_filter),
                        style: TextStyle(color: c.dim),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final width =
                            (constraints.maxWidth - AppTokens.spaceLg * 2)
                                .clamp(160.0, double.infinity);
                        final cols = math.max(
                          1,
                          ((width + AppTokens.spaceMd) / 230).floor(),
                        );
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(
                            AppTokens.spaceLg,
                            4,
                            AppTokens.spaceLg,
                            AppTokens.spaceLg,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                mainAxisSpacing: AppTokens.spaceSm,
                                crossAxisSpacing: AppTokens.spaceSm,
                                mainAxisExtent: 74,
                              ),
                          itemCount: filtered.length,
                          itemBuilder: (context, idx) {
                            final g = filtered[idx];
                            final counts = <String>[
                              if (g.albumCount > 0)
                                l10n.albumCountLabel(g.albumCount),
                              if (g.songCount > 0)
                                l10n.trackCountLabel(g.songCount),
                            ].join(' · ');
                            return Material(
                              color: c.elevated,
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusMd,
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                onTap: () => _selectGenre(g.value),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusMd,
                                    ),
                                    border: Border.all(color: c.line),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.tag,
                                        size: 16,
                                        color: c.accent,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              g.value,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: c.text,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            if (counts.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                counts,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: c.dim,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        LucideIcons.chevronRight,
                                        size: 15,
                                        color: c.dim,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _DecadeRange {
  const _DecadeRange({
    required this.id,
    required this.minYear,
    required this.maxYear,
  });

  final String id;
  final int minYear;
  final int maxYear;

  String localizedLabel(AppLocalizations l10n) => id == 'earlier'
      ? l10n.brwDecadeBefore1960
      : l10n.brwDecadeLabel(minYear);
}

const List<_DecadeRange> _kDecadeRanges = [
  _DecadeRange(id: '2020s', minYear: 2020, maxYear: 2029),
  _DecadeRange(id: '2010s', minYear: 2010, maxYear: 2019),
  _DecadeRange(id: '2000s', minYear: 2000, maxYear: 2009),
  _DecadeRange(id: '1990s', minYear: 1990, maxYear: 1999),
  _DecadeRange(id: '1980s', minYear: 1980, maxYear: 1989),
  _DecadeRange(id: '1970s', minYear: 1970, maxYear: 1979),
  _DecadeRange(id: '1960s', minYear: 1960, maxYear: 1969),
  _DecadeRange(id: 'earlier', minYear: 1, maxYear: 1959),
];

/// Browse albums by decade (`getAlbumList2` with `type: byYear`).
class LibraryDecadesTab extends ConsumerStatefulWidget {
  const LibraryDecadesTab({super.key});

  @override
  ConsumerState<LibraryDecadesTab> createState() => _LibraryDecadesTabState();
}

class _LibraryDecadesTabState extends ConsumerState<LibraryDecadesTab> {
  static const int _pageSize = 60;

  _DecadeRange _selected = _kDecadeRanges.first;
  bool _newestFirst = true;
  int _epoch = 0;
  List<Album> _albums = const [];
  bool _loadingInitial = false;
  bool _loadingMore = false;
  bool _exhausted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadMore(initial: true));
    });
  }

  void _selectDecade(_DecadeRange range) {
    if (_selected.id == range.id) return;
    AppHaptics.selection();
    setState(() {
      _selected = range;
    });
    unawaited(_loadMore(initial: true));
  }

  void _toggleOrder() {
    AppHaptics.selection();
    setState(() {
      _newestFirst = !_newestFirst;
    });
    unawaited(_loadMore(initial: true));
  }

  Future<void> _loadMore({bool initial = false}) async {
    if (!initial && (_loadingMore || _exhausted)) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = initial ? ++_epoch : _epoch;
    setState(() {
      if (initial) {
        _albums = const [];
        _loadingInitial = true;
        _loadingMore = false;
        _exhausted = false;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final offset = initial ? 0 : _albums.length;
      final page = await client.getAlbumList2(
        type: 'byYear',
        fromYear: _newestFirst ? _selected.maxYear : _selected.minYear,
        toYear: _newestFirst ? _selected.minYear : _selected.maxYear,
        size: _pageSize,
        offset: offset,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _albums = initial ? page : [..._albums, ...page];
        _loadingInitial = false;
        _loadingMore = false;
        if (page.length < _pageSize) {
          _exhausted = true;
        }
      });
    } catch (e) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _loadingInitial = false;
        _loadingMore = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    ref.listen<String?>(activeServerProvider.select((s) => s?.id), (prev, next) {
      if (prev != next && next != null) {
        unawaited(_loadMore(initial: true));
      }
    });

    final selectedLabel = _selected.localizedLabel(l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            4,
            AppTokens.spaceLg,
            8,
          ),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final decade in _kDecadeRanges)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(decade.localizedLabel(l10n)),
                            selected: _selected.id == decade.id,
                            onSelected: (_) => _selectDecade(decade),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _toggleOrder,
                icon: Icon(
                  _newestFirst
                      ? LucideIcons.arrowDownWideNarrow
                      : LucideIcons.arrowUpNarrowWide,
                  size: 14,
                ),
                label: Text(_newestFirst ? l10n.brwNewest : l10n.brwOldest),
              ),
            ],
          ),
        ),
        if (!_loadingInitial && _albums.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              0,
              AppTokens.spaceLg,
              6,
            ),
            child: Text(
              l10n.brwAlbumsInDecade(
                '${_albums.length}${_exhausted ? '' : '+'}',
                selectedLabel,
              ),
              style: TextStyle(color: c.dim, fontSize: 12.5),
            ),
          ),
        Expanded(
          child: _PaginatedAlbumGrid(
            albums: _albums,
            loadingInitial: _loadingInitial,
            hasMore: !_exhausted && !_loadingInitial,
            loadingMore: _loadingMore,
            onLoadMore: () => _loadMore(),
            error: _error,
            onRetry: () => _loadMore(initial: true),
            emptyLabel: l10n.brwNoAlbumsFromDecade(selectedLabel),
          ),
        ),
      ],
    );
  }
}

/// Music directory folder browser (`getMusicFolders`, `getIndexes`, `getMusicDirectory`).
class LibraryFoldersTab extends ConsumerStatefulWidget {
  const LibraryFoldersTab({super.key});

  @override
  ConsumerState<LibraryFoldersTab> createState() => _LibraryFoldersTabState();
}

class _LibraryFoldersTabState extends ConsumerState<LibraryFoldersTab> {
  String _selectedMusicFolderId = '';
  final List<({String id, String title})> _stack = [];
  final TextEditingController _filterCtrl = TextEditingController();
  String _filter = '';
  final TrackSelectionController _selection = TrackSelectionController();

  @override
  void dispose() {
    _filterCtrl.dispose();
    _selection.dispose();
    super.dispose();
  }

  void _openFolder(MusicDirectoryFolder folder) {
    if (folder.id.isEmpty) return;
    AppHaptics.selection();
    _selection.clear();
    _filterCtrl.clear();
    setState(() {
      _filter = '';
      _stack.add((id: folder.id, title: folder.title));
    });
  }

  void _popTo(int depth) {
    AppHaptics.selection();
    _selection.clear();
    _filterCtrl.clear();
    setState(() {
      _filter = '';
      if (depth < 0) {
        _stack.clear();
      } else if (depth < _stack.length) {
        _stack.removeRange(depth + 1, _stack.length);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    ref.listen<String?>(activeServerProvider.select((s) => s?.id), (prev, next) {
      if (prev != next) {
        _selection.clear();
        _filterCtrl.clear();
        setState(() {
          _filter = '';
          _selectedMusicFolderId = '';
          _stack.clear();
        });
      }
    });

    final musicFoldersAsync = ref.watch(libraryMusicFoldersProvider);
    final musicFolders = musicFoldersAsync.asData?.value ?? const <MusicFolder>[];
    final currentDirAsync = _stack.isEmpty
        ? ref.watch(libraryFolderIndexesProvider(_selectedMusicFolderId))
        : ref.watch(libraryDirectoryProvider(_stack.last.id));

    return currentDirAsync.when(
      loading: () => const SkeletonTrackList(),
      error: (e, _) => NetworkErrorView(
        message: e.toString(),
        onRetry: () {
          if (_stack.isEmpty) {
            ref.invalidate(libraryFolderIndexesProvider(_selectedMusicFolderId));
          } else {
            ref.invalidate(libraryDirectoryProvider(_stack.last.id));
          }
        },
        onBrowseDownloads: () => context.go('/downloads'),
      ),
      data: (dir) {
        final q = _filter.trim().toLowerCase();
        final folders = q.isEmpty
            ? dir.folders
            : dir.folders
                  .where(
                    (f) =>
                        f.title.toLowerCase().contains(q) ||
                        f.artist.toLowerCase().contains(q),
                  )
                  .toList();
        final tracks = q.isEmpty
            ? dir.tracks
            : dir.tracks
                  .where(
                    (t) =>
                        t.title.toLowerCase().contains(q) ||
                        t.formattedArtist.toLowerCase().contains(q) ||
                        t.album.toLowerCase().contains(q),
                  )
                  .toList();

        return Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    4,
                    AppTokens.spaceLg,
                    8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (musicFolders.length > 1) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ChoiceChip(
                                label: Text(l10n.brwAllLibraries),
                                selected: _selectedMusicFolderId.isEmpty,
                                onSelected: (_) {
                                  _selection.clear();
                                  setState(() {
                                    _selectedMusicFolderId = '';
                                    _stack.clear();
                                  });
                                },
                              ),
                              const SizedBox(width: 6),
                              for (final mf in musicFolders)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(
                                      mf.name.isEmpty
                                          ? l10n.brwLibraryWithId(mf.id)
                                          : mf.name,
                                    ),
                                    selected: _selectedMusicFolderId == mf.id,
                                    onSelected: (_) {
                                      _selection.clear();
                                      setState(() {
                                        _selectedMusicFolderId = mf.id;
                                        _stack.clear();
                                      });
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_stack.isNotEmpty)
                            IconButton(
                              tooltip: l10n.brwUpOneFolder,
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _popTo(_stack.length - 2),
                              icon: const Icon(LucideIcons.arrowLeft, size: 16),
                            ),
                          ActionChip(
                            avatar: const Icon(LucideIcons.folderTree, size: 14),
                            label: Text(l10n.brwRootFolder),
                            onPressed: _stack.isEmpty ? null : () => _popTo(-1),
                          ),
                          for (var i = 0; i < _stack.length; i++) ...[
                            Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: c.dim,
                            ),
                            ActionChip(
                              label: Text(_stack[i].title),
                              onPressed: i == _stack.length - 1
                                  ? null
                                  : () => _popTo(i),
                            ),
                          ],
                          const SizedBox(width: 6),
                          if (tracks.isNotEmpty) ...[
                            FilledButton.tonalIcon(
                              onPressed: () => unawaited(
                                ref
                                    .read(playbackControllerProvider)
                                    .playTracks(tracks),
                              ),
                              icon: const Icon(LucideIcons.play, size: 14),
                              label: Text(l10n.brwPlayWithCount(tracks.length)),
                            ),
                            BulkSelectToggleButton(
                              controller: _selection,
                              compact: true,
                            ),
                          ],
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 160,
                              maxWidth: 240,
                            ),
                            child: _BrowseFilterBox(
                              controller: _filterCtrl,
                              hintText: l10n.brwFilterFolderHint,
                              onChanged: (v) => setState(() => _filter = v),
                              onClear: () {
                                _filterCtrl.clear();
                                setState(() => _filter = '');
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: folders.isEmpty && tracks.isEmpty
                      ? Center(
                          child: Text(
                            q.isEmpty
                                ? l10n.brwFolderEmpty
                                : l10n.brwNoItemsMatch(_filter),
                            style: TextStyle(color: c.dim),
                          ),
                        )
                      : CustomScrollView(
                          slivers: [
                            if (folders.isNotEmpty)
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppTokens.spaceLg,
                                  4,
                                  AppTokens.spaceLg,
                                  8,
                                ),
                                sliver: SliverList.separated(
                                  itemCount: folders.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 4),
                                  itemBuilder: (context, idx) {
                                    final folder = folders[idx];
                                    return ListTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppTokens.radiusMd,
                                        ),
                                      ),
                                      leading: folder.coverArt.isNotEmpty
                                          ? CoverArtView(
                                              coverIdOrUrl: folder.coverArt,
                                              size: CoverSizes.list,
                                              radius: AppTokens.radiusSm,
                                              fallbackIcon: LucideIcons.folder,
                                            )
                                          : Container(
                                              width: CoverSizes.list,
                                              height: CoverSizes.list,
                                              decoration: BoxDecoration(
                                                color: c.elevated,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppTokens.radiusSm,
                                                    ),
                                                border: Border.all(
                                                  color: c.line,
                                                ),
                                              ),
                                              child: Icon(
                                                LucideIcons.folder,
                                                size: 18,
                                                color: c.accent,
                                              ),
                                            ),
                                      title: Text(
                                        folder.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: folder.songCount > 0 ||
                                              folder.artist.isNotEmpty
                                          ? Text(
                                              [
                                                if (folder.artist.isNotEmpty)
                                                  folder.artist,
                                                if (folder.songCount > 0)
                                                  l10n.trackCountLabel(
                                                    folder.songCount,
                                                  ),
                                              ].join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: c.dim,
                                                fontSize: 12,
                                              ),
                                            )
                                          : null,
                                      trailing: Icon(
                                        LucideIcons.chevronRight,
                                        size: 16,
                                        color: c.dim,
                                      ),
                                      onTap: () => _openFolder(folder),
                                    );
                                  },
                                ),
                              ),
                            if (tracks.isNotEmpty)
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppTokens.spaceLg,
                                  4,
                                  AppTokens.spaceLg,
                                  AppTokens.spaceXl * 2,
                                ),
                                sliver: SliverList.builder(
                                  itemCount: tracks.length,
                                  itemBuilder: (context, idx) =>
                                      SelectableTrackRow(
                                        controller: _selection,
                                        track: tracks[idx],
                                        trackList: tracks,
                                        listIndex: idx,
                                        showCover: true,
                                        includeAlbumAction: true,
                                      ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
            if (tracks.isNotEmpty)
              BulkTrackActionBar(
                controller: _selection,
                tracks: tracks,
              ),
          ],
        );
      },
    );
  }
}
