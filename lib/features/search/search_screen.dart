import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../../shared/bulk_track_selection.dart';
import '../library/library_providers.dart';
import '../player/player_widgets.dart';
import 'unified_search_helper.dart';

enum _SearchFilterType { all, artists, albums, playlists, genres, songs }

/// Debounced OpenSubsonic `search3` screen with history, type filters, pagination, and bulk actions.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  static const int _initialArtistCount = 10;
  static const int _initialAlbumCount = 15;
  static const int _initialSongCount = 30;
  static const int _pageSize = 30;
  static const int _maxHistoryItems = 10;
  static const String _historySettingPrefix = 'search_recent_history_v1';

  late final TextEditingController _ctrl;
  final FocusNode _searchFocusNode = FocusNode();
  final TrackSelectionController _selection = TrackSelectionController();
  Timer? _debounce;

  _SearchFilterType _filterType = _SearchFilterType.all;
  List<String> _recentQueries = const [];
  String? _loadedHistoryServerId;

  String _paginatedQuery = '';
  int _paginationEpoch = 0;
  List<Artist> _extraArtists = const [];
  List<Album> _extraAlbums = const [];
  List<Track> _extraSongs = const [];
  bool _loadingMoreArtists = false;
  bool _loadingMoreAlbums = false;
  bool _loadingMoreSongs = false;
  bool _artistsExhausted = false;
  bool _albumsExhausted = false;
  bool _songsExhausted = false;
  bool _playingGenre = false;
  String? _loadMoreError;

  @override
  void initState() {
    super.initState();
    final initial = (widget.initialQuery ?? '').trim();
    if (initial.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(searchQueryProvider.notifier).setQuery(initial);
          unawaited(_recordHistory(initial));
        }
      });
    }
    _ctrl = TextEditingController(
      text: initial.isNotEmpty ? initial : ref.read(searchQueryProvider),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadHistory());
    });
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextInitial = (widget.initialQuery ?? '').trim();
    final prevInitial = (oldWidget.initialQuery ?? '').trim();
    if (nextInitial != prevInitial && nextInitial.isNotEmpty) {
      _debounce?.cancel();
      _ctrl.value = TextEditingValue(
        text: nextInitial,
        selection: TextSelection.collapsed(offset: nextInitial.length),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(searchQueryProvider.notifier).setQuery(nextInitial);
          unawaited(_recordHistory(nextInitial));
        }
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocusNode.dispose();
    _ctrl.dispose();
    _selection.dispose();
    super.dispose();
  }

  String _historyKey(String? srvId) =>
      srvId == null || srvId.isEmpty
      ? _historySettingPrefix
      : '$_historySettingPrefix::$srvId';

  Future<void> _loadHistory() async {
    final srvId = ref.read(activeServerProvider)?.id;
    _loadedHistoryServerId = srvId;
    try {
      final raw = await ref
          .read(appDatabaseProvider)
          .getSetting(_historyKey(srvId));
      if (!mounted) return;
      if (raw == null || raw.isEmpty) {
        setState(() => _recentQueries = const []);
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final items = decoded
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(_maxHistoryItems)
            .toList(growable: false);
        setState(() => _recentQueries = items);
      }
    } catch (_) {}
  }

  Future<void> _persistHistory(List<String> next) async {
    final srvId = ref.read(activeServerProvider)?.id;
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_historyKey(srvId), jsonEncode(next));
    } catch (_) {}
  }

  Future<void> _recordHistory(String rawQuery) async {
    final q = rawQuery.trim();
    if (q.length < 2) return;
    final lower = q.toLowerCase();
    final next = <String>[
      q,
      for (final item in _recentQueries)
        if (item.toLowerCase() != lower) item,
    ].take(_maxHistoryItems).toList(growable: false);
    if (mounted) {
      setState(() => _recentQueries = next);
    }
    await _persistHistory(next);
  }

  Future<void> _removeHistoryItem(String item) async {
    final next = _recentQueries.where((e) => e != item).toList(growable: false);
    setState(() => _recentQueries = next);
    await _persistHistory(next);
  }

  Future<void> _clearHistory() async {
    setState(() => _recentQueries = const []);
    await _persistHistory(const []);
  }

  void _resetPaginationFor(String query) {
    _paginationEpoch++;
    _paginatedQuery = query;
    _extraArtists = const [];
    _extraAlbums = const [];
    _extraSongs = const [];
    _loadingMoreArtists = false;
    _loadingMoreAlbums = false;
    _loadingMoreSongs = false;
    _artistsExhausted = false;
    _albumsExhausted = false;
    _songsExhausted = false;
    _loadMoreError = null;
    _selection.clear();
  }

  void _applyQuery(String val, {bool immediate = false}) {
    _debounce?.cancel();
    if (immediate) {
      _ctrl.value = TextEditingValue(
        text: val,
        selection: TextSelection.collapsed(offset: val.length),
      );
      setState(() {});
      ref.read(searchQueryProvider.notifier).setQuery(val);
      if (val.trim().isNotEmpty) {
        unawaited(_recordHistory(val));
      }
      return;
    }
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).setQuery(val);
      }
    });
  }

  Future<void> _loadMoreArtists(String query, int currentCount) async {
    if (_loadingMoreArtists || _artistsExhausted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = _paginationEpoch;
    setState(() {
      _loadingMoreArtists = true;
      _loadMoreError = null;
    });
    try {
      final res = await client.search3Paged(
        query,
        artistCount: _pageSize,
        artistOffset: currentCount,
        albumCount: 0,
        songCount: 0,
        musicFolderId: ref.read(selectedMusicFolderIdProvider),
      );
      if (!mounted || epoch != _paginationEpoch) return;
      final existing = <String>{for (final a in _extraArtists) a.id};
      final added = [
        for (final a in res.artists)
          if (a.id.isNotEmpty && existing.add(a.id)) a,
      ];
      setState(() {
        _extraArtists = [..._extraArtists, ...added];
        _loadingMoreArtists = false;
        if (res.artists.length < _pageSize || added.isEmpty) {
          _artistsExhausted = true;
        }
      });
    } catch (e) {
      if (!mounted || epoch != _paginationEpoch) return;
      setState(() {
        _loadingMoreArtists = false;
        _loadMoreError = e.toString();
      });
    }
  }

  Future<void> _loadMoreAlbums(String query, int currentCount) async {
    if (_loadingMoreAlbums || _albumsExhausted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = _paginationEpoch;
    setState(() {
      _loadingMoreAlbums = true;
      _loadMoreError = null;
    });
    try {
      final res = await client.search3Paged(
        query,
        artistCount: 0,
        albumCount: _pageSize,
        albumOffset: currentCount,
        songCount: 0,
        musicFolderId: ref.read(selectedMusicFolderIdProvider),
      );
      if (!mounted || epoch != _paginationEpoch) return;
      final existing = <String>{for (final a in _extraAlbums) a.id};
      final added = [
        for (final a in res.albums)
          if (a.id.isNotEmpty && existing.add(a.id)) a,
      ];
      setState(() {
        _extraAlbums = [..._extraAlbums, ...added];
        _loadingMoreAlbums = false;
        if (res.albums.length < _pageSize || added.isEmpty) {
          _albumsExhausted = true;
        }
      });
    } catch (e) {
      if (!mounted || epoch != _paginationEpoch) return;
      setState(() {
        _loadingMoreAlbums = false;
        _loadMoreError = e.toString();
      });
    }
  }

  Future<void> _loadMoreSongs(String query, int currentCount) async {
    if (_loadingMoreSongs || _songsExhausted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = _paginationEpoch;
    setState(() {
      _loadingMoreSongs = true;
      _loadMoreError = null;
    });
    try {
      final res = await client.search3Paged(
        query,
        artistCount: 0,
        albumCount: 0,
        songCount: _pageSize,
        songOffset: currentCount,
        musicFolderId: ref.read(selectedMusicFolderIdProvider),
      );
      if (!mounted || epoch != _paginationEpoch) return;
      final existing = <String>{for (final t in _extraSongs) t.id};
      final added = [
        for (final t in res.songs)
          if (t.id.isNotEmpty && existing.add(t.id)) t,
      ];
      setState(() {
        _extraSongs = [..._extraSongs, ...added];
        _loadingMoreSongs = false;
        if (res.songs.length < _pageSize || added.isEmpty) {
          _songsExhausted = true;
        }
      });
    } catch (e) {
      if (!mounted || epoch != _paginationEpoch) return;
      setState(() {
        _loadingMoreSongs = false;
        _loadMoreError = e.toString();
      });
    }
  }

  List<T> _mergeUnique<T>(
    List<T> base,
    List<T> extra,
    String Function(T) idOf,
  ) {
    if (extra.isEmpty) return base;
    final seen = <String>{for (final item in base) idOf(item)};
    return <T>[
      ...base,
      for (final item in extra)
        if (seen.add(idOf(item))) item,
    ];
  }

  Future<void> _playAlbum(Album album) async {
    var tracks = album.songs;
    if (tracks.isEmpty) {
      try {
        final bundle = await ref.read(albumDetailProvider(album.id).future);
        if (!mounted) return;
        tracks = bundle.album.songs;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.brwFailedToLoadAlbum('$e'))),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    if (tracks.isNotEmpty) {
      await ref
          .read(playbackControllerProvider)
          .playTracks(tracks, startIndex: 0);
    }
  }

  Future<void> _playGenre(String genreName, {required bool offlineOnly}) async {
    if (_playingGenre) return;
    setState(() => _playingGenre = true);
    try {
      List<Track> tracks = const [];
      if (!offlineOnly) {
        final client = ref.read(subsonicClientProvider);
        if (client != null) {
          try {
            tracks = await client.getSongsByGenre(genreName, count: 50);
            if (tracks.isEmpty) {
              tracks = await client.getRandomSongs(size: 50, genre: genreName);
            }
          } catch (_) {
            // Fall through to offline downloaded tracks for this genre.
          }
        }
      }
      if (tracks.isEmpty) {
        final normalized = genreName.trim().toLowerCase();
        tracks = [
          for (final e in ref.read(downloadsProvider).completedTracks)
            if (e.track.genre.trim().toLowerCase() == normalized) e.track,
        ];
      }
      if (!mounted) return;
      if (tracks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.brwNoTracksFoundForGenre(genreName)),
          ),
        );
        return;
      }
      await ref
          .read(playbackControllerProvider)
          .playTracks(tracks, startIndex: 0);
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
      if (prev != next && next != _loadedHistoryServerId) {
        _resetPaginationFor('');
        unawaited(_loadHistory());
      }
    });
    final query = ref.watch(searchQueryProvider);
    final trimmedQuery = query.trim();
    final isDeviceOffline = ref.watch(isDeviceOfflineProvider);
    final hasClient = ref.watch(subsonicClientProvider) != null;
    final forceOffline = isDeviceOffline || !hasClient;

    ref.listen<String?>(selectedMusicFolderIdProvider, (prev, next) {
      if (prev != next) {
        setState(() => _resetPaginationFor(trimmedQuery));
      }
    });
    if (_paginatedQuery != trimmedQuery) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _paginatedQuery != trimmedQuery) {
          setState(() => _resetPaginationFor(trimmedQuery));
        }
      });
    }
    if (!forceOffline) {
      ref.listen<AsyncValue<SearchResult>>(searchResultsProvider, (_, next) {
        final data = next.asData?.value;
        final q = ref.read(searchQueryProvider).trim();
        if (data != null && !data.isEmpty && q.length >= 2) {
          unawaited(_recordHistory(q));
        }
      });
    }
    ref.listen<int>(searchFocusRequestProvider, (_, _) {
      if (mounted) {
        _searchFocusNode.requestFocus();
        _ctrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _ctrl.text.length,
        );
      }
    });

    Widget body;
    if (trimmedQuery.isEmpty) {
      body = _buildEmptyOrHistory(context, c);
    } else if (forceOffline) {
      final downloads = ref.watch(downloadsProvider);
      final offline = buildOfflineSearchResults(downloads, trimmedQuery);
      body = _buildResultsView(
        context,
        c: c,
        query: query,
        trimmedQuery: trimmedQuery,
        artists: offline.artists,
        albums: offline.albums,
        songs: offline.songs,
        playlists: offline.playlists,
        genres: offline.genres,
        canLoadMoreArtists: false,
        canLoadMoreAlbums: false,
        canLoadMoreSongs: false,
        isOfflineFallback: true,
        canRetryRemote: false,
      );
    } else {
      final resAsync = ref.watch(searchResultsProvider);
      final playlistsAsync = ref.watch(playlistsProvider);
      final genresAsync = ref.watch(libraryGenresProvider);

      body = resAsync.when(
        loading: () => const SkeletonTrackList(),
        error: (_, _) {
          final downloads = ref.watch(downloadsProvider);
          final offline = buildOfflineSearchResults(downloads, trimmedQuery);
          return _buildResultsView(
            context,
            c: c,
            query: query,
            trimmedQuery: trimmedQuery,
            artists: offline.artists,
            albums: offline.albums,
            songs: offline.songs,
            playlists: offline.playlists,
            genres: offline.genres,
            canLoadMoreArtists: false,
            canLoadMoreAlbums: false,
            canLoadMoreSongs: false,
            isOfflineFallback: true,
            canRetryRemote: true,
          );
        },
        data: (baseRes) {
          final artists = _mergeUnique(
            baseRes.artists,
            _extraArtists,
            (a) => a.id,
          );
          final albums = _mergeUnique(
            baseRes.albums,
            _extraAlbums,
            (a) => a.id,
          );
          final songs = _mergeUnique(
            baseRes.songs,
            _extraSongs,
            (t) => t.id,
          );
          final matchedPlaylists = filterMatchingPlaylists(
            playlistsAsync.asData?.value ?? const [],
            trimmedQuery,
          );
          final matchedGenres = filterMatchingGenres(
            genresAsync.asData?.value ?? const [],
            trimmedQuery,
          );
          return _buildResultsView(
            context,
            c: c,
            query: query,
            trimmedQuery: trimmedQuery,
            artists: artists,
            albums: albums,
            songs: songs,
            playlists: matchedPlaylists,
            genres: matchedGenres,
            canLoadMoreArtists:
                !_artistsExhausted &&
                baseRes.artists.length >= _initialArtistCount,
            canLoadMoreAlbums:
                !_albumsExhausted &&
                baseRes.albums.length >= _initialAlbumCount,
            canLoadMoreSongs:
                !_songsExhausted &&
                baseRes.songs.length >= _initialSongCount,
            isOfflineFallback: false,
            canRetryRemote: false,
          );
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceLg,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: TextField(
            controller: _ctrl,
            focusNode: _searchFocusNode,
            autofocus: isDesktopOS,
            onChanged: _applyQuery,
            onSubmitted: (v) => _applyQuery(v, immediate: true),
            decoration: InputDecoration(
              hintText: l10n.searchHint,
              prefixIcon: Icon(LucideIcons.search, size: 18, color: c.dim),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: l10n.commonClear,
                      onPressed: () {
                        _debounce?.cancel();
                        _ctrl.clear();
                        setState(() {
                          _filterType = _SearchFilterType.all;
                          _resetPaginationFor('');
                        });
                        ref.read(searchQueryProvider.notifier).setQuery('');
                      },
                      icon: Icon(LucideIcons.x, size: 16, color: c.dim),
                    )
                  : null,
            ),
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _buildResultsView(
    BuildContext context, {
    required AppColors c,
    required String query,
    required String trimmedQuery,
    required List<Artist> artists,
    required List<Album> albums,
    required List<Track> songs,
    required List<Playlist> playlists,
    required List<SubsonicGenre> genres,
    required bool canLoadMoreArtists,
    required bool canLoadMoreAlbums,
    required bool canLoadMoreSongs,
    required bool isOfflineFallback,
    required bool canRetryRemote,
  }) {
    final l10n = context.l10n;
    final hasAnyResult =
        artists.isNotEmpty ||
        albums.isNotEmpty ||
        playlists.isNotEmpty ||
        genres.isNotEmpty ||
        songs.isNotEmpty;

    if (!hasAnyResult) {
      return Column(
        children: [
          if (isOfflineFallback)
            _OfflineSearchBanner(
              canRetry: canRetryRemote,
              onRetry: () => ref.invalidate(searchResultsProvider),
            ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.searchNoResultsFor(query),
                    style: TextStyle(color: c.dim),
                  ),
                  if (isOfflineFallback) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/downloads'),
                      icon: const Icon(LucideIcons.download, size: 15),
                      label: Text(l10n.navDownloads),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    final showArtists =
        (_filterType == _SearchFilterType.all ||
            _filterType == _SearchFilterType.artists) &&
        artists.isNotEmpty;
    final showAlbums =
        (_filterType == _SearchFilterType.all ||
            _filterType == _SearchFilterType.albums) &&
        albums.isNotEmpty;
    final showPlaylists =
        (_filterType == _SearchFilterType.all ||
            _filterType == _SearchFilterType.playlists) &&
        playlists.isNotEmpty;
    final showGenres =
        (_filterType == _SearchFilterType.all ||
            _filterType == _SearchFilterType.genres) &&
        genres.isNotEmpty;
    final showSongs =
        (_filterType == _SearchFilterType.all ||
            _filterType == _SearchFilterType.songs) &&
        songs.isNotEmpty;

    return Stack(
      children: [
        Column(
          children: [
            if (isOfflineFallback)
              _OfflineSearchBanner(
                canRetry: canRetryRemote,
                onRetry: () => ref.invalidate(searchResultsProvider),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceLg,
                0,
                AppTokens.spaceLg,
                8,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(l10n.searchFilterAll),
                      selected: _filterType == _SearchFilterType.all,
                      onSelected: (_) =>
                          setState(() => _filterType = _SearchFilterType.all),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text('${l10n.searchArtists} (${artists.length})'),
                      selected: _filterType == _SearchFilterType.artists,
                      onSelected: (_) => setState(
                        () => _filterType = _SearchFilterType.artists,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text('${l10n.searchAlbums} (${albums.length})'),
                      selected: _filterType == _SearchFilterType.albums,
                      onSelected: (_) => setState(
                        () => _filterType = _SearchFilterType.albums,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text('${l10n.searchTracks} (${songs.length})'),
                      selected: _filterType == _SearchFilterType.songs,
                      onSelected: (_) =>
                          setState(() => _filterType = _SearchFilterType.songs),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(
                        '${l10n.searchPlaylists} (${playlists.length})',
                      ),
                      selected: _filterType == _SearchFilterType.playlists,
                      onSelected: (_) => setState(
                        () => _filterType = _SearchFilterType.playlists,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text('${l10n.libraryGenres} (${genres.length})'),
                      selected: _filterType == _SearchFilterType.genres,
                      onSelected: (_) => setState(
                        () => _filterType = _SearchFilterType.genres,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child:
                  !showArtists &&
                      !showAlbums &&
                      !showPlaylists &&
                      !showGenres &&
                      !showSongs
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.searchNoResults,
                            style: TextStyle(color: c.dim),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () => setState(
                              () => _filterType = _SearchFilterType.all,
                            ),
                            child: Text(l10n.brwShowAllResults),
                          ),
                        ],
                      ),
                    )
                  : CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            AppTokens.spaceLg,
                            AppTokens.spaceSm,
                            AppTokens.spaceLg,
                            showSongs ? 0 : AppTokens.spaceLg,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (showArtists) ...[
                                  SectionHeader(
                                    title: l10n.searchArtists,
                                    trailing: canLoadMoreArtists
                                        ? TextButton.icon(
                                            onPressed: _loadingMoreArtists
                                                ? null
                                                : () => _loadMoreArtists(
                                                    trimmedQuery,
                                                    artists.length,
                                                  ),
                                            icon: _loadingMoreArtists
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  )
                                                : const Icon(
                                                    LucideIcons.chevronRight,
                                                    size: 14,
                                                  ),
                                            label: Text(l10n.brwLoadMore),
                                          )
                                        : null,
                                  ),
                                  SizedBox(
                                    height:
                                        72 +
                                        6 +
                                        MediaQuery.textScalerOf(
                                          context,
                                        ).scale(18) +
                                        8,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: artists.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(
                                            width: AppTokens.spaceMd,
                                          ),
                                      itemBuilder: (context, idx) {
                                        final a = artists[idx];
                                        return GestureDetector(
                                          onSecondaryTapDown: (d) => unawaited(
                                            showArtistContextMenu(
                                              context,
                                              ref,
                                              a,
                                              d.globalPosition,
                                            ),
                                          ),
                                          onLongPressStart: (d) => unawaited(
                                            showArtistContextMenu(
                                              context,
                                              ref,
                                              a,
                                              d.globalPosition,
                                            ),
                                          ),
                                          child: SizedBox(
                                            width: 84,
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppTokens.radiusMd,
                                                  ),
                                              onTap: a.id.isEmpty
                                                  ? null
                                                  : () => context.push(
                                                      '/artist/${Uri.encodeComponent(a.id)}',
                                                    ),
                                              child: Column(
                                                children: [
                                                  CoverArtView(
                                                    coverIdOrUrl:
                                                        a.preferredCoverId,
                                                    size: 72,
                                                    isCircular: true,
                                                    fallbackIcon:
                                                        LucideIcons.user,
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    a.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.spaceLg),
                                ],
                                if (showAlbums) ...[
                                  SectionHeader(
                                    title: l10n.searchAlbums,
                                    trailing: canLoadMoreAlbums
                                        ? TextButton.icon(
                                            onPressed: _loadingMoreAlbums
                                                ? null
                                                : () => _loadMoreAlbums(
                                                    trimmedQuery,
                                                    albums.length,
                                                  ),
                                            icon: _loadingMoreAlbums
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  )
                                                : const Icon(
                                                    LucideIcons.chevronRight,
                                                    size: 14,
                                                  ),
                                            label: Text(l10n.brwLoadMore),
                                          )
                                        : null,
                                  ),
                                  Builder(
                                    builder: (context) {
                                      final cardSize = responsiveCardSize(
                                        MediaQuery.sizeOf(context).width,
                                      );
                                      return SizedBox(
                                        height:
                                            cardSize +
                                            MediaQuery.textScalerOf(
                                              context,
                                            ).scale(46) +
                                            10,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: albums.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(
                                                width: AppTokens.spaceMd,
                                              ),
                                          itemBuilder: (context, idx) {
                                            final al = albums[idx];
                                            return AlbumCard(
                                              album: al,
                                              coverSize: cardSize,
                                              onTap: al.id.isEmpty
                                                  ? () =>
                                                      unawaited(_playAlbum(al))
                                                  : () => context.push(
                                                      '/album/${Uri.encodeComponent(al.id)}',
                                                    ),
                                              onPlay: () =>
                                                  unawaited(_playAlbum(al)),
                                              onContextMenu: (pos) =>
                                                  showAlbumContextMenu(
                                                    context,
                                                    ref,
                                                    al,
                                                    pos,
                                                  ),
                                            );
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: AppTokens.spaceLg),
                                ],
                                if (showPlaylists) ...[
                                  SectionHeader(title: l10n.searchPlaylists),
                                  Builder(
                                    builder: (context) {
                                      final cardSize = responsiveCardSize(
                                        MediaQuery.sizeOf(context).width,
                                      );
                                      return SizedBox(
                                        height:
                                            cardSize +
                                            MediaQuery.textScalerOf(
                                              context,
                                            ).scale(46) +
                                            10,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: playlists.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(
                                                width: AppTokens.spaceMd,
                                              ),
                                          itemBuilder: (context, idx) {
                                            final pl = playlists[idx];
                                            final subtitle = pl.comment
                                                    .trim()
                                                    .isNotEmpty
                                                ? '${l10n.trackCountLabel(pl.songCount)} · ${pl.comment.trim()}'
                                                : l10n.trackCountLabel(
                                                    pl.songCount,
                                                  );
                                            return SizedBox(
                                              width: cardSize,
                                              child: GestureDetector(
                                                onSecondaryTapDown: (d) =>
                                                    showPlaylistContextMenu(
                                                      context,
                                                      ref,
                                                      pl,
                                                      d.globalPosition,
                                                    ),
                                                onLongPressStart: (d) =>
                                                    showPlaylistContextMenu(
                                                      context,
                                                      ref,
                                                      pl,
                                                      d.globalPosition,
                                                    ),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        AppTokens.radiusMd,
                                                      ),
                                                  onTap: () => context.push(
                                                    '/playlist/${Uri.encodeComponent(pl.id)}',
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      PlaylistCoverArt(
                                                        playlist: pl,
                                                        size: cardSize,
                                                        borderRadius:
                                                            AppTokens.radiusMd,
                                                      ),
                                                      const SizedBox(height: 8),
                                                      Row(
                                                        children: [
                                                          if (pl.id.startsWith(
                                                            'smart:',
                                                          )) ...[
                                                            Icon(
                                                              LucideIcons
                                                                  .sparkles,
                                                              size: 13,
                                                              color: c.accent,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                          ],
                                                          Expanded(
                                                            child: Text(
                                                              pl.name,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                color: c.text,
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      Text(
                                                        subtitle,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: c.dim,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: AppTokens.spaceLg),
                                ],
                                if (showGenres) ...[
                                  SectionHeader(title: l10n.libraryGenres),
                                  Wrap(
                                    spacing: AppTokens.spaceSm,
                                    runSpacing: AppTokens.spaceSm,
                                    children: [
                                      for (final g in genres)
                                        _GenreSearchChip(
                                          genre: g,
                                          busy: _playingGenre,
                                          onTap: () => unawaited(
                                            _playGenre(
                                              g.value,
                                              offlineOnly: isOfflineFallback,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: AppTokens.spaceLg),
                                ],
                                if (showSongs)
                                  Builder(
                                    builder: (context) {
                                      final tapBehavior = ref.watch(
                                        settingsProvider.select(
                                          (s) => s.searchSongTapBehavior,
                                        ),
                                      );
                                      final isMix =
                                          tapBehavior ==
                                          SearchSongTapBehavior.songMix;
                                      return SectionHeader(
                                        title: l10n.searchTracks,
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Tooltip(
                                              message: isMix
                                                  ? 'Tap starts song mix (tap to switch to single song)'
                                                  : 'Tap queues only this song (tap to switch to song mix)',
                                              child: ActionChip(
                                                key: const Key(
                                                  'search-song-tap-mode-chip',
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                avatar: Icon(
                                                  isMix
                                                      ? LucideIcons.radio
                                                      : LucideIcons.music,
                                                  size: 13,
                                                  color: isMix
                                                      ? c.accent
                                                      : c.dim,
                                                ),
                                                label: Text(
                                                  isMix
                                                      ? 'Song mix'
                                                      : (tapBehavior ==
                                                              SearchSongTapBehavior
                                                                  .searchResults
                                                          ? 'All results'
                                                          : 'Single song'),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: isMix
                                                        ? c.accent
                                                        : c.text,
                                                  ),
                                                ),
                                                onPressed: () {
                                                  final next = isMix
                                                      ? SearchSongTapBehavior
                                                          .singleTrack
                                                      : SearchSongTapBehavior
                                                          .songMix;
                                                  unawaited(
                                                    ref
                                                        .read(
                                                          settingsProvider
                                                              .notifier,
                                                        )
                                                        .setSearchSongTapBehavior(
                                                          next,
                                                        ),
                                                  );
                                                },
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            BulkSelectToggleButton(
                                              controller: _selection,
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (showSongs)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              AppTokens.spaceLg,
                              0,
                              AppTokens.spaceLg,
                              canLoadMoreSongs
                                  ? AppTokens.spaceMd
                                  : AppTokens.spaceXl * 2,
                            ),
                            sliver: SliverList.builder(
                              itemCount: songs.length,
                              itemBuilder: (context, i) {
                                final song = songs[i];
                                final tapBehavior = ref.watch(
                                  settingsProvider.select(
                                    (s) => s.searchSongTapBehavior,
                                  ),
                                );
                                return SelectableTrackRow(
                                  controller: _selection,
                                  track: song,
                                  trackList: songs,
                                  listIndex: i,
                                  showCover: true,
                                  includeAlbumAction: true,
                                  onPlayTap: () {
                                    final ctrl = ref.read(
                                      playbackControllerProvider,
                                    );
                                    switch (tapBehavior) {
                                      case SearchSongTapBehavior.singleTrack:
                                        unawaited(
                                          ctrl.playTracks([song], startIndex: 0),
                                        );
                                      case SearchSongTapBehavior.songMix:
                                        unawaited(
                                          ctrl.startRadio(
                                            song,
                                            fallbackPool: songs,
                                          ),
                                        );
                                      case SearchSongTapBehavior.searchResults:
                                        unawaited(
                                          ctrl.playTracks(songs, startIndex: i),
                                        );
                                    }
                                  },
                                );
                              },
                            ),
                          ),
                        if (showSongs &&
                            (canLoadMoreSongs ||
                                _loadingMoreSongs ||
                                _loadMoreError != null))
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppTokens.spaceLg,
                              0,
                              AppTokens.spaceLg,
                              AppTokens.spaceXl * 2,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: Center(
                                child: _loadingMoreSongs
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                        ),
                                      )
                                    : OutlinedButton.icon(
                                        onPressed: () => unawaited(
                                          _loadMoreSongs(
                                            trimmedQuery,
                                            songs.length,
                                          ),
                                        ),
                                        icon: const Icon(
                                          LucideIcons.chevronDown,
                                          size: 15,
                                        ),
                                        label: Text(l10n.brwLoadMoreSongs),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
        if (showSongs)
          BulkTrackActionBar(controller: _selection, tracks: songs),
      ],
    );
  }

  Widget _buildEmptyOrHistory(BuildContext context, AppColors c) {
    final l10n = context.l10n;
    if (_recentQueries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.search, size: 36, color: c.faint),
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              l10n.brwSearchYourLibrary,
              style: TextStyle(color: c.dim, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        AppTokens.spaceMd,
        AppTokens.spaceLg,
        AppTokens.spaceLg,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.searchRecent,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => unawaited(_clearHistory()),
              child: Text(l10n.commonClear),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in _recentQueries)
              InputChip(
                avatar: Icon(LucideIcons.history, size: 14, color: c.dim),
                label: Text(q),
                onPressed: () => _applyQuery(q, immediate: true),
                onDeleted: () => unawaited(_removeHistoryItem(q)),
              ),
          ],
        ),
      ],
    );
  }
}

class _OfflineSearchBanner extends StatelessWidget {
  const _OfflineSearchBanner({
    required this.canRetry,
    required this.onRetry,
  });

  final bool canRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        0,
        AppTokens.spaceLg,
        8,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: c.line),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.wifiOff, size: 14, color: c.dim),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Searching offline library',
                style: TextStyle(
                  color: c.dim,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (canRetry)
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n.commonRetry,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GenreSearchChip extends StatelessWidget {
  const _GenreSearchChip({
    required this.genre,
    required this.busy,
    required this.onTap,
  });

  final SubsonicGenre genre;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final counts = <String>[
      if (genre.albumCount > 0) l10n.albumCountLabel(genre.albumCount),
      if (genre.songCount > 0) l10n.trackCountLabel(genre.songCount),
    ].join(' · ');

    return Material(
      color: c.elevated,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(color: c.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.tag, size: 14, color: c.accent),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    genre.value,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (counts.isNotEmpty)
                    Text(
                      counts,
                      style: TextStyle(color: c.dim, fontSize: 11.5),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              Icon(LucideIcons.play, size: 13, color: c.dim),
            ],
          ),
        ),
      ),
    );
  }
}
