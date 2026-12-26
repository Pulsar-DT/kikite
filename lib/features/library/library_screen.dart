import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_helpers.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/local_library/local_library_client.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../../l10n/l10n.dart';
import '../../shared/bulk_track_selection.dart';
import '../../shared/widgets/music_folder_filter_pill.dart';
import '../../shared/widgets/star_rating.dart';
import '../player/player_widgets.dart';
import '../playlists/playlist_dialogs.dart';
import '../playlists/smart_playlist_dialog.dart';
import '../shares/shares_sheet.dart';
import '../upload/upload_sheet.dart';
import 'library_browse_tabs.dart';

enum LibraryTab {
  albums('Albums'),
  artists('Artists'),
  tracks('Tracks'),
  genres('Genres'),
  decades('Decades'),
  folders('Folders'),
  favorites('Favorites'),
  playlists('Playlists');

  const LibraryTab(this.label);
  final String label;

  String localizedLabel(BuildContext context) => switch (this) {
    LibraryTab.albums => context.l10n.libraryAlbums,
    LibraryTab.artists => context.l10n.libraryArtists,
    LibraryTab.tracks => context.l10n.brwTracksTab,
    LibraryTab.genres => context.l10n.libraryGenres,
    LibraryTab.decades => context.l10n.brwDecadesTab,
    LibraryTab.folders => context.l10n.libraryFolders,
    LibraryTab.favorites => context.l10n.libraryStarred,
    LibraryTab.playlists => context.l10n.libraryPlaylists,
  };

  static LibraryTab fromId(String? id) => values.firstWhere(
    (e) => e.name == id,
    orElse: () => LibraryTab.albums,
  );
}

enum AlbumSortMode {
  nameAsc('Name (A–Z)'),
  nameDesc('Name (Z–A)'),
  newest('Newest'),
  highest('Highest rated'),
  yearDesc('Year (newest)'),
  yearAsc('Year (oldest)'),
  artistAsc('Artist (A–Z)'),
  playsDesc('Most played'),
  recent('Recently played'),
  random('Random');

  const AlbumSortMode(this.label);
  final String label;

  String localizedLabel(BuildContext context) => switch (this) {
    AlbumSortMode.nameAsc => context.l10n.brwSortNameAz,
    AlbumSortMode.nameDesc => context.l10n.brwSortNameZa,
    AlbumSortMode.newest => context.l10n.brwNewest,
    AlbumSortMode.highest => context.l10n.brwSortHighestRated,
    AlbumSortMode.yearDesc => context.l10n.brwSortYearNewest,
    AlbumSortMode.yearAsc => context.l10n.brwSortYearOldest,
    AlbumSortMode.artistAsc => context.l10n.brwSortArtistAzDash,
    AlbumSortMode.playsDesc => context.l10n.librarySortMostPlayed,
    AlbumSortMode.recent => context.l10n.homeRecentlyPlayed,
    AlbumSortMode.random => context.l10n.brwSortRandom,
  };
}

enum ArtistSortMode {
  nameAsc('Name (A–Z)'),
  nameDesc('Name (Z–A)'),
  releasesDesc('Most releases');

  const ArtistSortMode(this.label);
  final String label;

  String localizedLabel(BuildContext context) => switch (this) {
    ArtistSortMode.nameAsc => context.l10n.brwSortNameAz,
    ArtistSortMode.nameDesc => context.l10n.brwSortNameZa,
    ArtistSortMode.releasesDesc => context.l10n.brwSortMostReleases,
  };
}

enum TrackSortMode {
  titleAsc('Title (A–Z)'),
  titleDesc('Title (Z–A)'),
  artistAsc('Artist (A–Z)'),
  albumAsc('Album (A–Z)');

  const TrackSortMode(this.label);
  final String label;

  String localizedLabel(BuildContext context) => switch (this) {
    TrackSortMode.titleAsc => context.l10n.brwSortTitleAzDash,
    TrackSortMode.titleDesc => context.l10n.brwSortTitleZaDash,
    TrackSortMode.artistAsc => context.l10n.brwSortArtistAzDash,
    TrackSortMode.albumAsc => context.l10n.brwSortAlbumAzDash,
  };
}

enum PlaylistSortMode {
  nameAsc('Name (A–Z)'),
  nameDesc('Name (Z–A)'),
  tracksDesc('Most tracks');

  const PlaylistSortMode(this.label);
  final String label;

  String localizedLabel(BuildContext context) => switch (this) {
    PlaylistSortMode.nameAsc => context.l10n.brwSortNameAz,
    PlaylistSortMode.nameDesc => context.l10n.brwSortNameZa,
    PlaylistSortMode.tracksDesc => context.l10n.brwSortMostTracks,
  };
}

const List<String> kAlphabetBuckets = [
  '#',
  'A',
  'B',
  'C',
  'D',
  'E',
  'F',
  'G',
  'H',
  'I',
  'J',
  'K',
  'L',
  'M',
  'N',
  'O',
  'P',
  'Q',
  'R',
  'S',
  'T',
  'U',
  'V',
  'W',
  'X',
  'Y',
  'Z',
];

/// Maps [name] to `#` or uppercase `A`..`Z` for alphabetical index jumping.
String artistAlphabetBucket(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '#';
  final ch = trimmed[0].toUpperCase();
  final code = ch.codeUnitAt(0);
  if (code >= 65 && code <= 90) return ch;
  return '#';
}

/// Library browser with single-line horizontally scrollable tabs.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.initialTab});

  /// Accepts either a [LibraryTab] or a tab ID string (`'albums'`, `'artists'`,
  /// `'tracks'`, `'favorites'`, `'playlists'`).
  final Object? initialTab;

  static LibraryTab resolveTab(Object? raw) {
    if (raw is LibraryTab) return raw;
    if (raw is String) return LibraryTab.fromId(raw);
    return LibraryTab.albums;
  }

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  static const int _albumPageSize = 80;
  static const int _trackPageSize = 100;

  late LibraryTab _tab;
  AlbumSortMode _albumSort = AlbumSortMode.nameAsc;
  ArtistSortMode _artistSort = ArtistSortMode.nameAsc;
  TrackSortMode _trackSort = TrackSortMode.titleAsc;
  PlaylistSortMode _playlistSort = PlaylistSortMode.nameAsc;

  final TextEditingController _filterCtrl = TextEditingController();
  Timer? _filterDebounce;
  String _filterQuery = '';

  int _albumPaginationEpoch = 0;
  int _serverAlbumEpoch = 0;
  int _trackPaginationEpoch = 0;
  int _trackSearchEpoch = 0;

  final List<Album> _extraAlbums = [];
  List<Album>? _cachedBaseAlbums;
  int _cachedExtraAlbumCount = 0;
  List<Album> _cachedMergedAlbums = const [];
  bool _loadingMoreAlbums = false;
  bool _albumsExhausted = false;
  String? _loadMoreError;

  List<Album> _serverAlbums = const [];
  final Set<String> _serverAlbumIds = {};
  bool _serverAlbumsInitialLoaded = false;
  bool _loadingServerAlbums = false;
  bool _serverAlbumsExhausted = false;
  bool _serverAlbumsUsingLocalFallback = false;
  String? _serverAlbumsError;

  List<Track> _libraryTracks = const [];
  final Set<String> _libraryTrackIds = {};
  bool _tracksInitialLoaded = false;
  bool _loadingTracks = false;
  bool _tracksExhausted = false;
  bool _tracksUsingRandomFallback = false;
  String? _tracksError;
  int _tracksOffset = 0;

  List<Track> _serverSearchTracks = const [];
  final Set<String> _serverSearchTrackIds = {};
  bool _trackSearchInitialLoaded = false;
  bool _loadingTrackSearch = false;
  bool _trackSearchExhausted = false;
  bool _trackSearchUsingLocalFallback = false;
  String? _trackSearchError;
  int _trackSearchOffset = 0;

  bool _isDraggingFiles = false;
  bool _uploadDialogOpen = false;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows);

  Future<void> _openUploadDialog({List<UploadQueueItem>? initialItems}) async {
    if (_uploadDialogOpen || !mounted) return;
    setState(() => _uploadDialogOpen = true);
    try {
      await showUploadDialog(context, ref, initialItems: initialItems);
    } finally {
      if (mounted) {
        setState(() => _uploadDialogOpen = false);
      }
    }
  }

  Future<void> _handleDroppedFiles(List<XFile> files) async {
    if (_uploadDialogOpen || !mounted || files.isEmpty) return;
    final items = await collectUploadableItemsFromDroppedFiles(files);
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwNoSupportedDroppedFiles),
        ),
      );
      return;
    }
    await _openUploadDialog(initialItems: items);
  }

  @override
  void initState() {
    super.initState();
    _tab = LibraryScreen.resolveTab(widget.initialTab);
    if (_tab == LibraryTab.tracks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadMoreTracks(initial: true));
      });
    }
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextTab = LibraryScreen.resolveTab(widget.initialTab);
    final prevTab = LibraryScreen.resolveTab(oldWidget.initialTab);
    if (nextTab != prevTab) {
      _tab = nextTab;
      _filterDebounce?.cancel();
      _filterCtrl.clear();
      _filterQuery = '';
      _resetTrackSearch();
      if (_albumSort == AlbumSortMode.nameAsc) {
        _resetServerAlbumQuery();
      } else if (_tab == LibraryTab.albums) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_loadServerAlbums(initial: true));
        });
      }
      if (_tab == LibraryTab.tracks &&
          !_tracksInitialLoaded &&
          !_loadingTracks) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_loadMoreTracks(initial: true));
        });
      }
    }
  }

  @override
  void dispose() {
    _filterDebounce?.cancel();
    _filterCtrl.dispose();
    super.dispose();
  }

  bool get _serverAlbumQueryActive =>
      _filterQuery.trim().isNotEmpty || _albumSort != AlbumSortMode.nameAsc;

  void _onFilterChanged(String value) {
    _filterDebounce?.cancel();
    _filterDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted || _filterQuery == value) return;
      setState(() => _filterQuery = value);
      if (_tab == LibraryTab.albums) {
        if (_serverAlbumQueryActive) {
          unawaited(_loadServerAlbums(initial: true));
        } else {
          setState(_resetServerAlbumQuery);
        }
      } else if (_tab == LibraryTab.tracks) {
        if (value.trim().isNotEmpty) {
          unawaited(_loadServerSearchTracks(initial: true));
        } else {
          setState(_resetTrackSearch);
        }
      }
    });
  }

  void _onClearFilter() {
    _filterDebounce?.cancel();
    _filterCtrl.clear();
    if (_filterQuery.isNotEmpty) {
      setState(() => _filterQuery = '');
      if (_tab == LibraryTab.albums) {
        if (_serverAlbumQueryActive) {
          unawaited(_loadServerAlbums(initial: true));
        } else {
          setState(_resetServerAlbumQuery);
        }
      } else if (_tab == LibraryTab.tracks) {
        setState(_resetTrackSearch);
      }
    } else {
      setState(() {});
    }
  }

  void _onAlbumSortChanged(AlbumSortMode mode) {
    if (_albumSort == mode && mode != AlbumSortMode.random) return;
    setState(() => _albumSort = mode);
    if (_serverAlbumQueryActive) {
      unawaited(_loadServerAlbums(initial: true));
    } else {
      setState(_resetServerAlbumQuery);
    }
  }

  void _resetAlbumPagination() {
    _albumPaginationEpoch++;
    _extraAlbums.clear();
    _cachedBaseAlbums = null;
    _cachedExtraAlbumCount = 0;
    _cachedMergedAlbums = const [];
    _loadingMoreAlbums = false;
    _albumsExhausted = false;
    _loadMoreError = null;
  }

  void _resetServerAlbumQuery() {
    _serverAlbumEpoch++;
    _serverAlbums = const [];
    _serverAlbumIds.clear();
    _serverAlbumsInitialLoaded = false;
    _loadingServerAlbums = false;
    _serverAlbumsExhausted = false;
    _serverAlbumsUsingLocalFallback = false;
    _serverAlbumsError = null;
  }

  List<Album> _mergedAlbums(List<Album> base) {
    if (_extraAlbums.isEmpty) return base;
    if (identical(_cachedBaseAlbums, base) &&
        _cachedExtraAlbumCount == _extraAlbums.length) {
      return _cachedMergedAlbums;
    }
    final seenIds = <String>{for (final a in base) a.id};
    final merged = <Album>[
      ...base,
      for (final a in _extraAlbums)
        if (seenIds.add(a.id)) a,
    ];
    _cachedBaseAlbums = base;
    _cachedExtraAlbumCount = _extraAlbums.length;
    _cachedMergedAlbums = merged;
    return merged;
  }

  void _resetTrackPagination() {
    _trackPaginationEpoch++;
    _libraryTracks = const [];
    _libraryTrackIds.clear();
    _tracksInitialLoaded = false;
    _loadingTracks = false;
    _tracksExhausted = false;
    _tracksUsingRandomFallback = false;
    _tracksError = null;
    _tracksOffset = 0;
  }

  void _resetTrackSearch() {
    _trackSearchEpoch++;
    _serverSearchTracks = const [];
    _serverSearchTrackIds.clear();
    _trackSearchInitialLoaded = false;
    _loadingTrackSearch = false;
    _trackSearchExhausted = false;
    _trackSearchUsingLocalFallback = false;
    _trackSearchError = null;
    _trackSearchOffset = 0;
  }

  Future<void> _loadServerAlbums({bool initial = false}) async {
    if (!initial && (_loadingServerAlbums || _serverAlbumsExhausted)) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final baseAlbums =
        ref.read(libraryOverviewProvider).asData?.value.albums ??
        const <Album>[];
    final query = _filterQuery.trim();
    final sort = _albumSort;
    final epoch = initial ? ++_serverAlbumEpoch : _serverAlbumEpoch;
    final offset = initial ? 0 : _serverAlbums.length;

    setState(() {
      if (initial) {
        _serverAlbums = const [];
        _serverAlbumIds.clear();
        _serverAlbumsInitialLoaded = false;
        _serverAlbumsExhausted = false;
        _serverAlbumsUsingLocalFallback = false;
      }
      _loadingServerAlbums = true;
      _serverAlbumsError = null;
    });

    try {
      final musicFolderId = ref.read(selectedMusicFolderIdProvider);
      List<Album> page;
      var exhausted = false;
      if (query.isNotEmpty) {
        final res = await client.search3Paged(
          query,
          artistCount: 0,
          albumCount: _albumPageSize,
          songCount: 0,
          albumOffset: offset,
          musicFolderId: musicFolderId,
        );
        page = res.albums;
        exhausted = page.length < _albumPageSize;
      } else if (sort == AlbumSortMode.nameDesc) {
        if (baseAlbums.length < _albumPageSize && _albumsExhausted) {
          page = baseAlbums;
          exhausted = true;
        } else {
          page = await client.getAlbumList2(
            type: 'alphabeticalByName',
            size: 500,
            offset: 0,
            musicFolderId: musicFolderId,
          );
          exhausted = true;
        }
      } else {
        final (listType, fromYear, toYear) = switch (sort) {
          AlbumSortMode.nameAsc => ('alphabeticalByName', null, null),
          AlbumSortMode.nameDesc => ('alphabeticalByName', null, null),
          AlbumSortMode.newest => ('newest', null, null),
          AlbumSortMode.highest => ('highest', null, null),
          AlbumSortMode.yearDesc => ('byYear', 3000, 1),
          AlbumSortMode.yearAsc => ('byYear', 1, 3000),
          AlbumSortMode.artistAsc => ('alphabeticalByArtist', null, null),
          AlbumSortMode.playsDesc => ('frequent', null, null),
          AlbumSortMode.recent => ('recent', null, null),
          AlbumSortMode.random => ('random', null, null),
        };
        page = await client.getAlbumList2(
          type: listType,
          size: _albumPageSize,
          offset: offset,
          fromYear: fromYear,
          toYear: toYear,
          musicFolderId: musicFolderId,
        );
        exhausted = page.length < _albumPageSize;
      }

      if (!mounted || epoch != _serverAlbumEpoch) return;

      if (initial &&
          page.isEmpty &&
          baseAlbums.isNotEmpty &&
          baseAlbums.length < _albumPageSize) {
        setState(() {
          _serverAlbumsUsingLocalFallback = true;
          _serverAlbumsInitialLoaded = true;
          _serverAlbumsExhausted = true;
          _loadingServerAlbums = false;
        });
        return;
      }

      setState(() {
        final next = initial ? <Album>[] : List<Album>.of(_serverAlbums);
        var added = 0;
        for (final al in page) {
          if (al.id.isNotEmpty && _serverAlbumIds.add(al.id)) {
            next.add(al);
            added++;
          }
        }
        _serverAlbums = next;
        _serverAlbumsInitialLoaded = true;
        _loadingServerAlbums = false;
        _serverAlbumsExhausted = exhausted || (!initial && added == 0);
      });
    } catch (e) {
      if (!mounted || epoch != _serverAlbumEpoch) return;
      setState(() {
        _loadingServerAlbums = false;
        _serverAlbumsError = e.toString();
      });
    }
  }

  Future<void> _loadServerSearchTracks({bool initial = false}) async {
    final query = _filterQuery.trim();
    if (query.isEmpty) return;
    if (!initial && (_loadingTrackSearch || _trackSearchExhausted)) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = initial ? ++_trackSearchEpoch : _trackSearchEpoch;
    final offset = initial ? 0 : _trackSearchOffset;

    setState(() {
      if (initial) {
        _serverSearchTracks = const [];
        _serverSearchTrackIds.clear();
        _trackSearchInitialLoaded = false;
        _trackSearchExhausted = false;
        _trackSearchUsingLocalFallback = false;
        _trackSearchOffset = 0;
      }
      _loadingTrackSearch = true;
      _trackSearchError = null;
    });

    try {
      final musicFolderId = ref.read(selectedMusicFolderIdProvider);
      final res = await client.search3Paged(
        query,
        artistCount: 0,
        albumCount: 0,
        songCount: _trackPageSize,
        songOffset: offset,
        musicFolderId: musicFolderId,
      );
      if (!mounted || epoch != _trackSearchEpoch) return;
      final page = res.songs;

      if (initial &&
          page.isEmpty &&
          _libraryTracks.isNotEmpty &&
          _libraryTracks.length < _trackPageSize) {
        setState(() {
          _trackSearchUsingLocalFallback = true;
          _trackSearchInitialLoaded = true;
          _trackSearchExhausted = true;
          _loadingTrackSearch = false;
        });
        return;
      }

      setState(() {
        final next = initial
            ? <Track>[]
            : List<Track>.of(_serverSearchTracks);
        var added = 0;
        for (final t in page) {
          if (t.id.isNotEmpty && _serverSearchTrackIds.add(t.id)) {
            next.add(t);
            added++;
          }
        }
        _serverSearchTracks = next;
        _trackSearchOffset += page.length;
        _trackSearchInitialLoaded = true;
        _loadingTrackSearch = false;
        _trackSearchExhausted =
            page.length < _trackPageSize || (!initial && added == 0);
      });
    } catch (e) {
      if (!mounted || epoch != _trackSearchEpoch) return;
      setState(() {
        _loadingTrackSearch = false;
        _trackSearchError = e.toString();
      });
    }
  }

  Future<void> _loadMoreTracks({bool initial = false}) async {
    if (_loadingTracks || (_tracksExhausted && !initial)) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = _trackPaginationEpoch;
    setState(() {
      _loadingTracks = true;
      _tracksError = null;
    });
    try {
      final musicFolderId = ref.read(selectedMusicFolderIdProvider);
      List<Track> page;
      var usingRandom = _tracksUsingRandomFallback;
      if (!usingRandom) {
        final env = await client.call(
          'search3',
          params: {
            'query': '',
            'artistCount': '0',
            'albumCount': '0',
            'songCount': '$_trackPageSize',
            'songOffset': '$_tracksOffset',
            if (musicFolderId != null && musicFolderId.isNotEmpty)
              'musicFolderId': musicFolderId,
          },
        );
        final box = env['searchResult3'] as Map<String, dynamic>? ?? const {};
        page = SearchResult.fromJson(box).songs;
        if (page.isEmpty && _tracksOffset == 0) {
          usingRandom = true;
          page = await client.getRandomSongs(
            size: _trackPageSize,
            musicFolderId: musicFolderId,
          );
        }
      } else {
        page = await client.getRandomSongs(
          size: _trackPageSize,
          musicFolderId: musicFolderId,
        );
      }
      if (!mounted || epoch != _trackPaginationEpoch) return;
      var added = 0;
      setState(() {
        _tracksUsingRandomFallback = usingRandom;
        final nextTracks = List<Track>.of(_libraryTracks);
        for (final t in page) {
          if (t.id.isNotEmpty && _libraryTrackIds.add(t.id)) {
            nextTracks.add(t);
            added++;
          }
        }
        if (added > 0) {
          _libraryTracks = nextTracks;
        }
        _tracksOffset += page.length;
        _tracksInitialLoaded = true;
        _loadingTracks = false;
        if (!usingRandom && page.length < _trackPageSize) {
          _tracksExhausted = true;
        } else if (usingRandom && added == 0) {
          _tracksExhausted = true;
        }
      });
    } catch (e) {
      if (!mounted || epoch != _trackPaginationEpoch) return;
      setState(() {
        _loadingTracks = false;
        _tracksError = e.toString();
      });
    }
  }

  Future<void> _loadMoreAlbums(int baseCount) async {
    if (_loadingMoreAlbums || _albumsExhausted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = _albumPaginationEpoch;
    setState(() {
      _loadingMoreAlbums = true;
      _loadMoreError = null;
    });
    try {
      final offset = baseCount + _extraAlbums.length;
      final page = await client.getAlbumList2(
        type: 'alphabeticalByName',
        size: _albumPageSize,
        offset: offset,
        musicFolderId: ref.read(selectedMusicFolderIdProvider),
      );
      if (!mounted || epoch != _albumPaginationEpoch) return;
      setState(() {
        _extraAlbums.addAll(page);
        if (page.length < _albumPageSize) {
          _albumsExhausted = true;
        }
        _loadingMoreAlbums = false;
      });
    } catch (e) {
      if (!mounted || epoch != _albumPaginationEpoch) return;
      setState(() {
        _loadingMoreAlbums = false;
        _loadMoreError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    ref.listen<String?>(
      activeServerProvider.select((s) => s?.id),
      (prev, next) {
        if (prev != next) {
          setState(() {
            _resetAlbumPagination();
            _resetServerAlbumQuery();
            _resetTrackPagination();
            _resetTrackSearch();
          });
          if (_tab == LibraryTab.tracks && next != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) unawaited(_loadMoreTracks(initial: true));
            });
          }
          if (_tab == LibraryTab.albums &&
              next != null &&
              _serverAlbumQueryActive) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) unawaited(_loadServerAlbums(initial: true));
            });
          }
        }
      },
    );
    ref.listen<String?>(
      selectedMusicFolderIdProvider,
      (prev, next) {
        if (prev != next) {
          setState(() {
            _resetAlbumPagination();
            _resetServerAlbumQuery();
            _resetTrackPagination();
            _resetTrackSearch();
          });
          if (_tab == LibraryTab.tracks) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) unawaited(_loadMoreTracks(initial: true));
            });
          }
          if (_tab == LibraryTab.albums && _serverAlbumQueryActive) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) unawaited(_loadServerAlbums(initial: true));
            });
          }
        }
      },
    );
    ref.listen<AsyncValue<LibraryOverviewData>>(
      libraryOverviewProvider,
      (prev, next) {
        final prevAlbums = prev?.asData?.value.albums;
        final nextAlbums = next.asData?.value.albums;
        if (nextAlbums != null && !identical(prevAlbums, nextAlbums)) {
          if (_extraAlbums.isNotEmpty || _albumsExhausted) {
            setState(_resetAlbumPagination);
          }
        }
      },
    );
    final srv = ref.watch(activeServerProvider);
    final libAsync = ref.watch(libraryOverviewProvider);
    final isTableView = ref.watch(
      settingsProvider.select((s) => s.libraryTableView),
    );

    if (srv == null) {
      return Center(
        child: FilledButton(
          onPressed: () => context.push('/auth'),
          child: Text(context.l10n.onboardingConnectServer),
        ),
      );
    }

    final scanStatus = ref.watch(
      serversProvider.select((s) => s.scanStatus),
    );
    final supportsUpload =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompactHeader = constraints.maxWidth < 640;
              final topActionConstraints = isCompactHeader
                  ? const BoxConstraints.tightFor(width: 34, height: 34)
                  : null;
              final topActionPadding = isCompactHeader ? EdgeInsets.zero : null;
              final topActionDensity = isCompactHeader
                  ? VisualDensity.compact
                  : null;

              final segmentedControl = SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: c.elevated,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final tab in LibraryTab.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            onTap: () {
                              AppHaptics.selection();
                              _filterDebounce?.cancel();
                              setState(() {
                                _tab = tab;
                                _filterCtrl.clear();
                                _filterQuery = '';
                                _resetTrackSearch();
                                if (_albumSort == AlbumSortMode.nameAsc) {
                                  _resetServerAlbumQuery();
                                }
                              });
                              if (tab == LibraryTab.tracks &&
                                  !_tracksInitialLoaded &&
                                  !_loadingTracks) {
                                unawaited(_loadMoreTracks(initial: true));
                              }
                              if (tab == LibraryTab.albums &&
                                  _albumSort != AlbumSortMode.nameAsc) {
                                unawaited(_loadServerAlbums(initial: true));
                              }
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompactHeader ? 10 : 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: _tab == tab
                                    ? c.accentDim
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusSm,
                                ),
                                border: Border.all(
                                  color: _tab == tab
                                      ? c.accentLine
                                      : Colors.transparent,
                                ),
                              ),
                              child: Text(
                                tab.localizedLabel(context),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: _tab == tab
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: _tab == tab ? c.accent : c.dim,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );

              final actionButtons = <Widget>[
                const MusicFolderFilterPill(
                  padding: EdgeInsets.only(right: 4),
                ),
                if (supportsUpload)
                  IconButton(
                    tooltip: context.l10n.settingsUploadMusic,
                    constraints: topActionConstraints,
                    padding: topActionPadding,
                    visualDensity: topActionDensity,
                    onPressed: () => unawaited(_openUploadDialog()),
                    icon: Icon(LucideIcons.upload, size: 17, color: c.dim),
                  ),
                if (!srv.isLocal)
                  IconButton(
                    tooltip: context.l10n.settingsManageShares,
                    constraints: topActionConstraints,
                    padding: topActionPadding,
                    visualDensity: topActionDensity,
                    onPressed: () => showSharesManagerDialog(context, ref),
                    icon: Icon(LucideIcons.share2, size: 17, color: c.dim),
                  ),
                if (srv.isAdmin)
                  IconButton(
                    tooltip: scanStatus?.scanning == true
                        ? context.l10n.brwScanningTracksProgress(
                            scanStatus?.count ?? 0,
                          )
                        : context.l10n.brwScanLibrary,
                    constraints: topActionConstraints,
                    padding: topActionPadding,
                    visualDensity: topActionDensity,
                    onPressed: scanStatus?.scanning == true
                        ? null
                        : () async {
                            try {
                              final client = ref.read(subsonicClientProvider);
                              if (client == null) return;
                              final serversNotifier = ref.read(
                                serversProvider.notifier,
                              );
                              await client.startScan();
                              await serversNotifier.refreshActiveStatus();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.l10n.brwLibraryScanStarted,
                                    ),
                                  ),
                                );
                              }
                            } on SubsonicException catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.l10n.brwScanFailed(e.message),
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                    icon: scanStatus?.scanning == true
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(LucideIcons.refreshCw, size: 17, color: c.dim),
                  ),
              ];

              if (isCompactHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: segmentedControl,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: actionButtons,
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: segmentedControl,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ...actionButtons,
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            0,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (!srv.isLocal) ...[
                  _LibraryQuickLinkChip(
                    icon: LucideIcons.bookmark,
                    label: context.l10n.paletteBookmarks,
                    onTap: () => unawaited(context.push('/bookmarks')),
                  ),
                  const SizedBox(width: 8),
                  _LibraryQuickLinkChip(
                    icon: LucideIcons.radio,
                    label: context.l10n.radioTitle,
                    onTap: () => unawaited(context.push('/radio')),
                  ),
                  const SizedBox(width: 8),
                  _LibraryQuickLinkChip(
                    icon: LucideIcons.podcast,
                    label: context.l10n.podcastsTitle,
                    onTap: () => unawaited(context.push('/podcasts')),
                  ),
                  const SizedBox(width: 8),
                ],
                _LibraryQuickLinkChip(
                  icon: LucideIcons.history,
                  label: context.l10n.brwHistory,
                  onTap: () => unawaited(context.push('/history')),
                ),
                if (srv.isLocal) ...[
                  const SizedBox(width: 8),
                  _LibraryQuickLinkChip(
                    icon: LucideIcons.chartColumn,
                    label: context.l10n.navStats,
                    onTap: () => unawaited(context.push('/stats')),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: switch (_tab) {
            LibraryTab.genres => const LibraryGenresTab(),
            LibraryTab.decades => const LibraryDecadesTab(),
            LibraryTab.folders => const LibraryFoldersTab(),
            _ => libAsync.when(
              loading: () => _tab == LibraryTab.albums
                  ? const SkeletonAlbumGrid()
                  : const SkeletonTrackList(),
              error: (e, _) => NetworkErrorView(
                message: e.toString(),
                onRetry: () {
                  setState(() {
                    _resetAlbumPagination();
                    _resetServerAlbumQuery();
                    _resetTrackPagination();
                    _resetTrackSearch();
                  });
                  unawaited(
                    ref.read(libraryOverviewProvider.notifier).refresh(),
                  );
                  if (_tab == LibraryTab.tracks) {
                    unawaited(_loadMoreTracks(initial: true));
                  }
                },
                onBrowseDownloads: () => context.go('/downloads'),
              ),
              data: (data) {
                final mergedAlbums = _mergedAlbums(data.albums);
                final usingServerAlbums =
                    _serverAlbumQueryActive && !_serverAlbumsUsingLocalFallback;
                final activeAlbums =
                    usingServerAlbums ? _serverAlbums : mergedAlbums;
                final hasMoreAlbums = usingServerAlbums
                    ? (_serverAlbumsInitialLoaded && !_serverAlbumsExhausted)
                    : (!_albumsExhausted &&
                          data.albums.length >= _albumPageSize);
                final preserveAlbumServerOrder =
                    usingServerAlbums &&
                    _filterQuery.trim().isEmpty &&
                    _albumSort != AlbumSortMode.nameDesc &&
                    _albumSort != AlbumSortMode.nameAsc;

                final usingServerTrackSearch =
                    _filterQuery.trim().isNotEmpty &&
                    !_trackSearchUsingLocalFallback;
                final activeTracks =
                    usingServerTrackSearch ? _serverSearchTracks : _libraryTracks;
                final onFilterChanged = _onFilterChanged;
                final onClearFilter = _onClearFilter;
                void onToggleTableView() {
                  AppHaptics.selection();
                  unawaited(
                    ref
                        .read(settingsProvider.notifier)
                        .setLibraryTableView(!isTableView),
                  );
                }
                return switch (_tab) {
                  LibraryTab.albums => _AlbumGrid(
                    albums: activeAlbums,
                    sortMode: _albumSort,
                    onSortChanged: _onAlbumSortChanged,
                    filterController: _filterCtrl,
                    filterQuery: _filterQuery,
                    onFilterChanged: onFilterChanged,
                    onClearFilter: onClearFilter,
                    isTableView: isTableView,
                    onToggleViewMode: onToggleTableView,
                    loadingInitial:
                        usingServerAlbums &&
                        !_serverAlbumsInitialLoaded &&
                        _loadingServerAlbums,
                    preserveServerOrder: preserveAlbumServerOrder,
                    serverFiltered:
                        usingServerAlbums && _filterQuery.trim().isNotEmpty,
                    hasMore: hasMoreAlbums,
                    loadingMore: usingServerAlbums
                        ? (_serverAlbumsInitialLoaded && _loadingServerAlbums)
                        : _loadingMoreAlbums,
                    loadMoreError: usingServerAlbums
                        ? _serverAlbumsError
                        : _loadMoreError,
                    onLoadMore: usingServerAlbums
                        ? () => _loadServerAlbums()
                        : () => _loadMoreAlbums(data.albums.length),
                  ),
                  LibraryTab.artists => _ArtistList(
                    artists: data.artists,
                    sortMode: _artistSort,
                    onSortChanged: (m) => setState(() => _artistSort = m),
                    filterController: _filterCtrl,
                    filterQuery: _filterQuery,
                    onFilterChanged: onFilterChanged,
                    onClearFilter: onClearFilter,
                  ),
                  LibraryTab.tracks => _TrackList(
                    tracks: activeTracks,
                    sortMode: _trackSort,
                    onSortChanged: (m) => setState(() => _trackSort = m),
                    filterController: _filterCtrl,
                    filterQuery: _filterQuery,
                    onFilterChanged: onFilterChanged,
                    onClearFilter: onClearFilter,
                    serverFiltered: usingServerTrackSearch,
                    loadingInitial: usingServerTrackSearch
                        ? (!_trackSearchInitialLoaded && _loadingTrackSearch)
                        : (!_tracksInitialLoaded && _loadingTracks),
                    hasMore: usingServerTrackSearch
                        ? (_trackSearchInitialLoaded && !_trackSearchExhausted)
                        : (_tracksInitialLoaded && !_tracksExhausted),
                    loadingMore: usingServerTrackSearch
                        ? (_trackSearchInitialLoaded && _loadingTrackSearch)
                        : (_tracksInitialLoaded && _loadingTracks),
                    loadMoreError: usingServerTrackSearch
                        ? _trackSearchError
                        : _tracksError,
                    onLoadMore: usingServerTrackSearch
                        ? () => _loadServerSearchTracks()
                        : () => _loadMoreTracks(),
                    onRetryInitial: usingServerTrackSearch
                        ? () => _loadServerSearchTracks(initial: true)
                        : () => _loadMoreTracks(initial: true),
                  ),
                  LibraryTab.favorites => _FavoritesView(
                    starred: data.starred,
                    filterController: _filterCtrl,
                    filterQuery: _filterQuery,
                    onFilterChanged: onFilterChanged,
                    onClearFilter: onClearFilter,
                  ),
                  LibraryTab.playlists => _PlaylistsView(
                    playlists: data.playlists,
                    sortMode: _playlistSort,
                    onSortChanged: (m) => setState(() => _playlistSort = m),
                    filterController: _filterCtrl,
                    filterQuery: _filterQuery,
                    onFilterChanged: onFilterChanged,
                    onClearFilter: onClearFilter,
                    isTableView: isTableView,
                    onToggleViewMode: onToggleTableView,
                  ),
                  LibraryTab.genres ||
                  LibraryTab.decades ||
                  LibraryTab.folders => const SizedBox.shrink(),
                };
              },
            ),
          },
        ),
      ],
    );

    if (!_isDesktop || !supportsUpload) {
      return body;
    }

    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;

    return DropTarget(
      enable: !_uploadDialogOpen && isCurrentRoute,
      onDragEntered: (_) {
        if (mounted && !_isDraggingFiles) {
          setState(() => _isDraggingFiles = true);
        }
      },
      onDragExited: (_) {
        if (mounted && _isDraggingFiles) {
          setState(() => _isDraggingFiles = false);
        }
      },
      onDragDone: (details) {
        if (mounted && _isDraggingFiles) {
          setState(() => _isDraggingFiles = false);
        }
        unawaited(_handleDroppedFiles(details.files));
      },
      child: Stack(
        children: [
          body,
          if (_isDraggingFiles)
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceMd),
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.bg.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                      border: Border.all(color: c.accent, width: 1.5),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.uploadCloud,
                            size: 34,
                            color: c.accent,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            context.l10n.uploadDropHint,
                            style: TextStyle(
                              color: c.text,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _formatTotalDuration(int seconds) =>
    seconds <= 0 ? '—' : formatDurationSeconds(seconds);

class _InlineFilterField extends StatelessWidget {
  const _InlineFilterField({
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

class _LibraryToolbar<T> extends StatelessWidget {
  const _LibraryToolbar({
    required this.countLabel,
    required this.sortMode,
    required this.sortOptions,
    required this.labelOf,
    required this.onSortChanged,
    this.filterController,
    this.filterHint,
    this.onFilterChanged,
    this.onClearFilter,
    this.isTableView,
    this.onToggleViewMode,
    this.trailing,
    this.compactTrailing,
  });

  final String countLabel;
  final T sortMode;
  final List<T> sortOptions;
  final String Function(T) labelOf;
  final ValueChanged<T> onSortChanged;
  final TextEditingController? filterController;
  final String? filterHint;
  final ValueChanged<String>? onFilterChanged;
  final VoidCallback? onClearFilter;
  final bool? isTableView;
  final VoidCallback? onToggleViewMode;
  final Widget? trailing;
  final Widget? compactTrailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sortButton = PopupMenuButton<T>(
      initialValue: sortMode,
      onSelected: onSortChanged,
      tooltip: context.l10n.librarySortBy,
      color: c.elevated,
      itemBuilder: (_) => [
        for (final opt in sortOptions)
          PopupMenuItem<T>(
            value: opt,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  opt == sortMode ? LucideIcons.check : null,
                  size: 14,
                  color: c.accent,
                ),
                const SizedBox(width: 8),
                Text(labelOf(opt)),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.arrowUpDown, size: 13, color: c.accent),
            const SizedBox(width: 6),
            Text(
              labelOf(sortMode),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronDown, size: 13, color: c.dim),
          ],
        ),
      ),
    );
    final filterField =
        filterController != null &&
            onFilterChanged != null &&
            onClearFilter != null
        ? _InlineFilterField(
            controller: filterController!,
            hintText: filterHint ?? context.l10n.brwFilterEllipsis,
            onChanged: onFilterChanged!,
            onClear: onClearFilter!,
          )
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final inlineBreakpoint = trailing != null ? 1080.0 : 680.0;
        final isCompact = constraints.maxWidth < inlineBreakpoint;
        final useCompactTrailing = constraints.maxWidth < 620;
        final useWrapLayout =
            constraints.maxWidth < (trailing != null ? 880.0 : 560.0);
        final inlineFilter = !isCompact && filterField != null;
        final effectiveTrailing =
            useCompactTrailing && compactTrailing != null
                ? compactTrailing
                : trailing;
        final viewToggleButton =
            isTableView != null && onToggleViewMode != null
            ? IconButton(
                tooltip: isTableView!
                    ? context.l10n.libraryViewGrid
                    : context.l10n.libraryViewTable,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  backgroundColor: c.elevated,
                  side: BorderSide(color: c.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  ),
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
                onPressed: onToggleViewMode,
                icon: Icon(
                  isTableView!
                      ? LucideIcons.layoutGrid
                      : LucideIcons.list,
                  size: 16,
                  color: c.text,
                ),
              )
            : null;

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            4,
            AppTokens.spaceLg,
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (useWrapLayout)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      countLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ?effectiveTrailing,
                        ?viewToggleButton,
                        sortButton,
                      ],
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    if (inlineFilter) ...[
                      Text(
                        countLabel,
                        style: TextStyle(color: c.dim, fontSize: 12.5),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(width: 220, child: filterField),
                      const Spacer(),
                    ] else ...[
                      Expanded(
                        child: Text(
                          countLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (effectiveTrailing != null) ...[
                      effectiveTrailing,
                      const SizedBox(width: 8),
                    ],
                    if (viewToggleButton != null) ...[
                      viewToggleButton,
                      const SizedBox(width: 8),
                    ],
                    sortButton,
                  ],
                ),
              if (isCompact && filterField != null) ...[
                const SizedBox(height: 8),
                filterField,
              ],
            ],
          ),
        );
      },
    );
  }
}

class _AlbumGrid extends ConsumerStatefulWidget {
  const _AlbumGrid({
    required this.albums,
    required this.sortMode,
    required this.onSortChanged,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.isTableView,
    required this.onToggleViewMode,
    this.loadingInitial = false,
    this.preserveServerOrder = false,
    this.serverFiltered = false,
    required this.hasMore,
    required this.loadingMore,
    this.loadMoreError,
    required this.onLoadMore,
  });

  final List<Album> albums;
  final AlbumSortMode sortMode;
  final ValueChanged<AlbumSortMode> onSortChanged;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final bool isTableView;
  final VoidCallback onToggleViewMode;
  final bool loadingInitial;
  final bool preserveServerOrder;
  final bool serverFiltered;
  final bool hasMore;
  final bool loadingMore;
  final String? loadMoreError;
  final Future<void> Function() onLoadMore;

  @override
  ConsumerState<_AlbumGrid> createState() => _AlbumGridState();
}

class _AlbumGridState extends ConsumerState<_AlbumGrid> {
  List<Album>? _cachedSource;
  AlbumSortMode? _cachedSort;
  String? _cachedQuery;
  bool? _cachedPreserveOrder;
  bool? _cachedServerFiltered;
  List<Album> _cachedResult = const [];

  List<Album> _filteredAndSorted() {
    if (identical(_cachedSource, widget.albums) &&
        _cachedSort == widget.sortMode &&
        _cachedQuery == widget.filterQuery &&
        _cachedPreserveOrder == widget.preserveServerOrder &&
        _cachedServerFiltered == widget.serverFiltered) {
      return _cachedResult;
    }
    if (widget.preserveServerOrder) {
      _cachedSource = widget.albums;
      _cachedSort = widget.sortMode;
      _cachedQuery = widget.filterQuery;
      _cachedPreserveOrder = widget.preserveServerOrder;
      _cachedServerFiltered = widget.serverFiltered;
      _cachedResult = widget.albums;
      return widget.albums;
    }
    final q = widget.serverFiltered ? '' : widget.filterQuery.trim().toLowerCase();
    final keyed = <({Album item, String name, String artist})>[];
    for (final a in widget.albums) {
      final nameLower = a.name.toLowerCase();
      final artistLower = a.formattedArtist.toLowerCase();
      if (q.isEmpty ||
          nameLower.contains(q) ||
          artistLower.contains(q) ||
          a.genre.toLowerCase().contains(q)) {
        keyed.add((item: a, name: nameLower, artist: artistLower));
      }
    }
    keyed.sort((a, b) => switch (widget.sortMode) {
      AlbumSortMode.nameAsc ||
      AlbumSortMode.newest ||
      AlbumSortMode.recent ||
      AlbumSortMode.random => a.name.compareTo(b.name),
      AlbumSortMode.highest =>
        b.item.userRating != a.item.userRating
            ? b.item.userRating.compareTo(a.item.userRating)
            : a.name.compareTo(b.name),
      AlbumSortMode.nameDesc => b.name.compareTo(a.name),
      AlbumSortMode.yearDesc =>
        b.item.year != a.item.year
            ? b.item.year.compareTo(a.item.year)
            : a.name.compareTo(b.name),
      AlbumSortMode.yearAsc =>
        a.item.year != b.item.year
            ? a.item.year.compareTo(b.item.year)
            : a.name.compareTo(b.name),
      AlbumSortMode.artistAsc =>
        a.artist != b.artist
            ? a.artist.compareTo(b.artist)
            : a.name.compareTo(b.name),
      AlbumSortMode.playsDesc =>
        b.item.playCount != a.item.playCount
            ? b.item.playCount.compareTo(a.item.playCount)
            : a.name.compareTo(b.name),
    });
    final copy = [for (final k in keyed) k.item];
    _cachedSource = widget.albums;
    _cachedSort = widget.sortMode;
    _cachedQuery = widget.filterQuery;
    _cachedPreserveOrder = widget.preserveServerOrder;
    _cachedServerFiltered = widget.serverFiltered;
    _cachedResult = copy;
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final sorted = _filteredAndSorted();
    final hasFilter = widget.filterQuery.trim().isNotEmpty;
    final countText = widget.loadingInitial
        ? l10n.brwLoadingAlbums
        : hasFilter && !widget.serverFiltered
        ? l10n.brwFilteredAlbumsCount(sorted.length, widget.albums.length)
        : widget.hasMore
        ? l10n.brwAlbumsCountPlus(sorted.length)
        : l10n.brwAlbumsCountPlain(sorted.length);
    return Column(
      children: [
        _LibraryToolbar<AlbumSortMode>(
          countLabel: countText,
          sortMode: widget.sortMode,
          sortOptions: AlbumSortMode.values,
          labelOf: (m) => m.localizedLabel(context),
          onSortChanged: widget.onSortChanged,
          filterController: widget.filterController,
          filterHint: l10n.brwFilterAlbumsHint,
          onFilterChanged: widget.onFilterChanged,
          onClearFilter: widget.onClearFilter,
          isTableView: widget.isTableView,
          onToggleViewMode: widget.onToggleViewMode,
        ),
        Expanded(
          child: widget.loadingInitial
              ? const SkeletonAlbumGrid()
              : sorted.isEmpty
              ? Center(
                  child: Text(
                    hasFilter
                        ? l10n.brwNoAlbumsMatch(widget.filterQuery)
                        : l10n.brwNoAlbums,
                    style: TextStyle(color: c.dim),
                  ),
                )
              : widget.isTableView
              ? _AlbumTableView(
                  albums: sorted,
                  sortMode: widget.sortMode,
                  onSortChanged: widget.onSortChanged,
                  hasMore: widget.hasMore,
                  loadingMore: widget.loadingMore,
                  loadMoreError: widget.loadMoreError,
                  onLoadMore: widget.onLoadMore,
                )
              : NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (widget.hasMore &&
                        !widget.loadingMore &&
                        widget.loadMoreError == null &&
                        n.metrics.extentAfter < 320) {
                      unawaited(widget.onLoadMore());
                    }
                    return false;
                  },
                  child: LayoutBuilder(
                    builder: (context, gridConstraints) {
                      final gridWidth =
                          (gridConstraints.maxWidth - AppTokens.spaceLg * 2)
                              .clamp(160.0, double.infinity);
                      final crossAxisCount = math.max(
                        1,
                        ((gridWidth + AppTokens.spaceLg) /
                                (205 + AppTokens.spaceLg))
                            .ceil(),
                      );
                      final itemWidth =
                          (gridWidth -
                              AppTokens.spaceLg * (crossAxisCount - 1)) /
                          crossAxisCount;
                      final textAllowance =
                          MediaQuery.textScalerOf(context).scale(46) + 12;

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
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                mainAxisSpacing: AppTokens.spaceLg,
                                crossAxisSpacing: AppTokens.spaceLg,
                                mainAxisExtent: itemWidth + textAllowance,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, idx) {
                                  final al = sorted[idx];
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
                                        showAlbumContextMenu(
                                          context,
                                          ref,
                                          al,
                                          pos,
                                        ),
                                  );
                                },
                                childCount: sorted.length,
                              ),
                            ),
                          ),
                          if (widget.hasMore ||
                              widget.loadingMore ||
                              widget.loadMoreError != null)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppTokens.spaceXl,
                                ),
                                child: Center(
                                  child: widget.loadingMore
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                          ),
                                        )
                                      : widget.loadMoreError != null
                                      ? OutlinedButton.icon(
                                          onPressed: () =>
                                              unawaited(widget.onLoadMore()),
                                          icon: const Icon(
                                            LucideIcons.refreshCw,
                                            size: 15,
                                          ),
                                          label: Text(
                                            l10n.brwRetryLoadingAlbums,
                                          ),
                                        )
                                      : OutlinedButton.icon(
                                          onPressed: () =>
                                              unawaited(widget.onLoadMore()),
                                          icon: const Icon(
                                            LucideIcons.chevronDown,
                                            size: 15,
                                          ),
                                          label: Text(l10n.brwLoadMoreAlbums),
                                        ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _ArtistList extends ConsumerStatefulWidget {
  const _ArtistList({
    required this.artists,
    required this.sortMode,
    required this.onSortChanged,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
  });

  final List<Artist> artists;
  final ArtistSortMode sortMode;
  final ValueChanged<ArtistSortMode> onSortChanged;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;

  @override
  ConsumerState<_ArtistList> createState() => _ArtistListState();
}

class _ArtistListState extends ConsumerState<_ArtistList> {
  static const double _itemExtent = 72.0;
  static const double _topPad = 4.0;

  final ScrollController _scrollCtrl = ScrollController();
  String? _activeScrubBucket;

  List<Artist>? _cachedSource;
  ArtistSortMode? _cachedSort;
  String? _cachedQuery;
  List<Artist> _cachedSorted = const [];
  Map<String, int> _cachedBuckets = const {};

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  (List<Artist>, Map<String, int>) _filteredAndSorted() {
    if (identical(_cachedSource, widget.artists) &&
        _cachedSort == widget.sortMode &&
        _cachedQuery == widget.filterQuery) {
      return (_cachedSorted, _cachedBuckets);
    }
    final q = widget.filterQuery.trim().toLowerCase();
    final keyed = <({Artist item, String name})>[];
    for (final a in widget.artists) {
      final nameLower = a.name.toLowerCase();
      if (q.isEmpty || nameLower.contains(q)) {
        keyed.add((item: a, name: nameLower));
      }
    }
    keyed.sort((a, b) => switch (widget.sortMode) {
      ArtistSortMode.nameAsc => a.name.compareTo(b.name),
      ArtistSortMode.nameDesc => b.name.compareTo(a.name),
      ArtistSortMode.releasesDesc =>
        b.item.albumCount != a.item.albumCount
            ? b.item.albumCount.compareTo(a.item.albumCount)
            : a.name.compareTo(b.name),
    });
    final copy = [for (final k in keyed) k.item];
    final showAlphabetRail =
        q.isEmpty && widget.sortMode != ArtistSortMode.releasesDesc;
    final buckets =
        showAlphabetRail ? _buildBucketOffsets(copy) : const <String, int>{};
    _cachedSource = widget.artists;
    _cachedSort = widget.sortMode;
    _cachedQuery = widget.filterQuery;
    _cachedSorted = copy;
    _cachedBuckets = buckets;
    return (copy, buckets);
  }

  Map<String, int> _buildBucketOffsets(List<Artist> list) {
    final map = <String, int>{};
    for (var i = 0; i < list.length; i++) {
      final bucket = artistAlphabetBucket(list[i].name);
      map.putIfAbsent(bucket, () => i);
    }
    return map;
  }

  void _jumpToBucket(
    String bucket,
    Map<String, int> bucketIndexes,
  ) {
    if (bucketIndexes.isEmpty || !_scrollCtrl.hasClients) return;
    int? targetIdx = bucketIndexes[bucket];
    if (targetIdx == null) {
      final start = kAlphabetBuckets.indexOf(bucket);
      for (var d = 1; d < kAlphabetBuckets.length; d++) {
        if (start + d < kAlphabetBuckets.length) {
          targetIdx = bucketIndexes[kAlphabetBuckets[start + d]];
          if (targetIdx != null) break;
        }
        if (start - d >= 0) {
          targetIdx = bucketIndexes[kAlphabetBuckets[start - d]];
          if (targetIdx != null) break;
        }
      }
    }
    if (targetIdx == null) return;
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    final targetOffset = (_topPad + targetIdx * _itemExtent).clamp(0.0, maxScroll);
    _scrollCtrl.jumpTo(targetOffset);
  }

  void _handleScrubAt(
    double localY,
    double totalHeight,
    Map<String, int> bucketIndexes,
  ) {
    if (totalHeight <= 0) return;
    final slot = ((localY / totalHeight) * kAlphabetBuckets.length)
        .floor()
        .clamp(0, kAlphabetBuckets.length - 1);
    final letter = kAlphabetBuckets[slot];
    if (_activeScrubBucket != letter) {
      AppHaptics.selection();
      setState(() => _activeScrubBucket = letter);
    }
    _jumpToBucket(letter, bucketIndexes);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    if (widget.artists.isEmpty) {
      return Center(
        child: Text(l10n.brwNoArtists, style: TextStyle(color: c.dim)),
      );
    }
    final (sorted, bucketIndexes) = _filteredAndSorted();
    final isFiltering = widget.filterQuery.trim().isNotEmpty;
    final showAlphabetRail =
        !isFiltering && widget.sortMode != ArtistSortMode.releasesDesc;

    return Column(
      children: [
        _LibraryToolbar<ArtistSortMode>(
          countLabel: isFiltering
              ? l10n.brwFilteredArtistsCount(
                  sorted.length,
                  widget.artists.length,
                )
              : l10n.brwArtistsCount(sorted.length),
          sortMode: widget.sortMode,
          sortOptions: ArtistSortMode.values,
          labelOf: (m) => m.localizedLabel(context),
          onSortChanged: widget.onSortChanged,
          filterController: widget.filterController,
          filterHint: l10n.brwFilterArtistsHint,
          onFilterChanged: widget.onFilterChanged,
          onClearFilter: widget.onClearFilter,
        ),
        Expanded(
          child: sorted.isEmpty
              ? Center(
                  child: Text(
                    l10n.brwNoArtistsMatch(widget.filterQuery),
                    style: TextStyle(color: c.dim),
                  ),
                )
              : Stack(
            children: [
              ListView.builder(
                controller: _scrollCtrl,
                itemExtent: _itemExtent,
                padding: EdgeInsets.fromLTRB(
                  AppTokens.spaceLg,
                  _topPad,
                  showAlphabetRail ? 40 : AppTokens.spaceLg,
                  AppTokens.spaceLg,
                ),
                itemCount: sorted.length,
                itemBuilder: (context, idx) {
                  final a = sorted[idx];
                  return GestureDetector(
                    onSecondaryTapDown: (d) =>
                        showArtistContextMenu(context, ref, a, d.globalPosition),
                    onLongPressStart: (d) =>
                        showArtistContextMenu(context, ref, a, d.globalPosition),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        ),
                        leading: CoverArtView(
                          coverIdOrUrl: a.preferredCoverId,
                          size: CoverSizes.list,
                          isCircular: true,
                          fallbackIcon: LucideIcons.user,
                        ),
                        title: Text(
                          a.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          l10n.brwReleasesCount(a.albumCount),
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                        onTap: () => context.push('/artist/${Uri.encodeComponent(a.id)}'),
                      ),
                    ),
                  );
                },
              ),
              if (showAlphabetRail)
                Positioned(
                  right: 6,
                  top: 6,
                  bottom: 10,
                  width: 26,
                  child: LayoutBuilder(
                    builder: (context, railBox) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _handleScrubAt(
                        d.localPosition.dy,
                        railBox.maxHeight,
                        bucketIndexes,
                      ),
                      onTapUp: (_) => setState(() => _activeScrubBucket = null),
                      onVerticalDragStart: (d) => _handleScrubAt(
                        d.localPosition.dy,
                        railBox.maxHeight,
                        bucketIndexes,
                      ),
                      onVerticalDragUpdate: (d) => _handleScrubAt(
                        d.localPosition.dy,
                        railBox.maxHeight,
                        bucketIndexes,
                      ),
                      onVerticalDragEnd: (_) =>
                          setState(() => _activeScrubBucket = null),
                      onVerticalDragCancel: () =>
                          setState(() => _activeScrubBucket = null),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _activeScrubBucket != null
                              ? c.elevated.withValues(alpha: 0.92)
                              : c.elevated.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: c.line.withValues(alpha: 0.6),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final ch in kAlphabetBuckets)
                              Expanded(
                                child: Center(
                                  child: Text(
                                    ch,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      height: 1.0,
                                      fontWeight: _activeScrubBucket == ch
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: _activeScrubBucket == ch
                                          ? c.accent
                                          : bucketIndexes.containsKey(ch)
                                              ? c.text.withValues(alpha: 0.78)
                                              : c.faint.withValues(alpha: 0.32),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_activeScrubBucket != null)
                Positioned(
                  right: 44,
                  top: 24,
                  child: IgnorePointer(
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Text(
                        _activeScrubBucket!,
                        style: TextStyle(
                          color: c.onAccent,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrackList extends ConsumerStatefulWidget {
  const _TrackList({
    required this.tracks,
    required this.sortMode,
    required this.onSortChanged,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
    this.serverFiltered = false,
    required this.loadingInitial,
    required this.hasMore,
    required this.loadingMore,
    this.loadMoreError,
    required this.onLoadMore,
    required this.onRetryInitial,
  });

  final List<Track> tracks;
  final TrackSortMode sortMode;
  final ValueChanged<TrackSortMode> onSortChanged;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final bool serverFiltered;
  final bool loadingInitial;
  final bool hasMore;
  final bool loadingMore;
  final String? loadMoreError;
  final Future<void> Function() onLoadMore;
  final Future<void> Function() onRetryInitial;

  @override
  ConsumerState<_TrackList> createState() => _TrackListState();
}

class _TrackListState extends ConsumerState<_TrackList> {
  final TrackSelectionController _selection = TrackSelectionController();
  List<Track>? _cachedSource;
  TrackSortMode? _cachedSort;
  String? _cachedQuery;
  bool? _cachedServerFiltered;
  List<Track> _cachedResult = const [];

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  List<Track> _filteredAndSorted() {
    if (identical(_cachedSource, widget.tracks) &&
        _cachedSort == widget.sortMode &&
        _cachedQuery == widget.filterQuery &&
        _cachedServerFiltered == widget.serverFiltered) {
      return _cachedResult;
    }
    final q = widget.serverFiltered ? '' : widget.filterQuery.trim().toLowerCase();
    final keyed = <({Track item, String title, String artist, String album})>[];
    for (final t in widget.tracks) {
      final titleLower = t.title.toLowerCase();
      final artistLower = t.formattedArtist.toLowerCase();
      final albumLower = t.album.toLowerCase();
      if (q.isEmpty ||
          titleLower.contains(q) ||
          artistLower.contains(q) ||
          albumLower.contains(q)) {
        keyed.add((
          item: t,
          title: titleLower,
          artist: artistLower,
          album: albumLower,
        ));
      }
    }
    keyed.sort((a, b) => switch (widget.sortMode) {
      TrackSortMode.titleAsc => a.title.compareTo(b.title),
      TrackSortMode.titleDesc => b.title.compareTo(a.title),
      TrackSortMode.artistAsc =>
        a.artist != b.artist
            ? a.artist.compareTo(b.artist)
            : a.title.compareTo(b.title),
      TrackSortMode.albumAsc =>
        a.album != b.album
            ? a.album.compareTo(b.album)
            : a.title.compareTo(b.title),
    });
    final copy = [for (final k in keyed) k.item];
    _cachedSource = widget.tracks;
    _cachedSort = widget.sortMode;
    _cachedQuery = widget.filterQuery;
    _cachedServerFiltered = widget.serverFiltered;
    _cachedResult = copy;
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final sorted = _filteredAndSorted();
    final isFiltering = widget.filterQuery.trim().isNotEmpty;
    final showFooter =
        widget.hasMore || widget.loadingMore || widget.loadMoreError != null;
    final countLabel = widget.loadingInitial
        ? l10n.brwLoadingTracks
        : isFiltering && !widget.serverFiltered
        ? (widget.hasMore
              ? l10n.brwFilteredTracksCountPlus(
                  sorted.length,
                  widget.tracks.length,
                )
              : l10n.brwFilteredTracksCount(
                  sorted.length,
                  widget.tracks.length,
                ))
        : (widget.hasMore
              ? l10n.brwTracksCountPlus(sorted.length)
              : l10n.brwTracksCountPlain(sorted.length));

    return Stack(
      children: [
        Column(
          children: [
            _LibraryToolbar<TrackSortMode>(
              countLabel: countLabel,
              sortMode: widget.sortMode,
              sortOptions: TrackSortMode.values,
              labelOf: (m) => m.localizedLabel(context),
              onSortChanged: widget.onSortChanged,
              filterController: widget.filterController,
              filterHint: l10n.detailFilterTracks,
              onFilterChanged: widget.onFilterChanged,
              onClearFilter: widget.onClearFilter,
              trailing: sorted.isNotEmpty
                  ? BulkSelectToggleButton(controller: _selection)
                  : null,
              compactTrailing: sorted.isNotEmpty
                  ? BulkSelectToggleButton(controller: _selection, compact: true)
                  : null,
            ),
            Expanded(
              child: widget.loadingInitial && widget.tracks.isEmpty
                  ? const SkeletonTrackList()
                  : widget.tracks.isEmpty && widget.loadMoreError != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppTokens.spaceXl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.brwCouldNotLoadLibraryTracks,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.loadMoreError!,
                              style: TextStyle(color: c.dim, fontSize: 12.5),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppTokens.spaceMd),
                            FilledButton.icon(
                              onPressed: () =>
                                  unawaited(widget.onRetryInitial()),
                              icon: const Icon(LucideIcons.refreshCw, size: 15),
                              label: Text(l10n.commonRetry),
                            ),
                          ],
                        ),
                      ),
                    )
                  : sorted.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isFiltering
                                ? l10n.brwNoTracksMatch(widget.filterQuery)
                                : l10n.brwNoTracksInLibrary,
                            style: TextStyle(color: c.dim),
                          ),
                          if (widget.hasMore) ...[
                            const SizedBox(height: AppTokens.spaceMd),
                            OutlinedButton.icon(
                              onPressed: widget.loadingMore
                                  ? null
                                  : () => unawaited(widget.onLoadMore()),
                              icon: const Icon(
                                LucideIcons.chevronDown,
                                size: 15,
                              ),
                              label: Text(l10n.brwLoadMoreTracks),
                            ),
                          ],
                        ],
                      ),
                    )
                  : NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (widget.hasMore &&
                            !widget.loadingMore &&
                            widget.loadMoreError == null &&
                            n.metrics.extentAfter < 360) {
                          unawaited(widget.onLoadMore());
                        }
                        return false;
                      },
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              AppTokens.spaceLg,
                              4,
                              AppTokens.spaceLg,
                              showFooter ? 0 : AppTokens.spaceXl * 2,
                            ),
                            sliver: SliverFixedExtentList.builder(
                              itemExtent: 68.0,
                              itemCount: sorted.length,
                              itemBuilder: (context, idx) => SelectableTrackRow(
                                controller: _selection,
                                track: sorted[idx],
                                trackList: sorted,
                                listIndex: idx,
                                showCover: true,
                                includeAlbumAction: true,
                              ),
                            ),
                          ),
                          if (showFooter)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(
                                AppTokens.spaceLg,
                                AppTokens.spaceLg,
                                AppTokens.spaceLg,
                                AppTokens.spaceXl * 2,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: Center(
                                  child: widget.loadingMore
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                          ),
                                        )
                                      : widget.loadMoreError != null
                                      ? OutlinedButton.icon(
                                          onPressed: () =>
                                              unawaited(widget.onLoadMore()),
                                          icon: const Icon(
                                            LucideIcons.refreshCw,
                                            size: 15,
                                          ),
                                          label: Text(
                                            l10n.brwRetryLoadingTracks,
                                          ),
                                        )
                                      : OutlinedButton.icon(
                                          onPressed: () =>
                                              unawaited(widget.onLoadMore()),
                                          icon: const Icon(
                                            LucideIcons.chevronDown,
                                            size: 15,
                                          ),
                                          label: Text(
                                            l10n.brwLoadMoreTracks,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
        if (sorted.isNotEmpty)
          BulkTrackActionBar(controller: _selection, tracks: sorted),
      ],
    );
  }
}

class _FavoritesView extends ConsumerStatefulWidget {
  const _FavoritesView({
    required this.starred,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
  });

  final SearchResult starred;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;

  @override
  ConsumerState<_FavoritesView> createState() => _FavoritesViewState();
}

class _FavoritesViewState extends ConsumerState<_FavoritesView> {
  final TrackSelectionController _selection = TrackSelectionController();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    if (widget.starred.isEmpty) {
      return Center(
        child: Text(l10n.brwNoFavoritesYet, style: TextStyle(color: c.dim)),
      );
    }
    final q = widget.filterQuery.trim().toLowerCase();
    final artists = q.isEmpty
        ? widget.starred.artists
        : widget.starred.artists
              .where((a) => a.name.toLowerCase().contains(q))
              .toList();
    final albums = q.isEmpty
        ? widget.starred.albums
        : widget.starred.albums
              .where(
                (a) =>
                    a.name.toLowerCase().contains(q) ||
                    a.formattedArtist.toLowerCase().contains(q),
              )
              .toList();
    final songs = q.isEmpty
        ? widget.starred.songs
        : widget.starred.songs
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
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceLg,
                4,
                AppTokens.spaceLg,
                8,
              ),
              child: _InlineFilterField(
                controller: widget.filterController,
                hintText: l10n.brwFilterFavoritesHint,
                onChanged: widget.onFilterChanged,
                onClear: widget.onClearFilter,
              ),
            ),
            Expanded(
              child: artists.isEmpty && albums.isEmpty && songs.isEmpty
                  ? Center(
                      child: Text(
                        l10n.brwNoFavoritesMatch(widget.filterQuery),
                        style: TextStyle(color: c.dim),
                      ),
                    )
                  : CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            AppTokens.spaceLg,
                            4,
                            AppTokens.spaceLg,
                            songs.isEmpty ? AppTokens.spaceLg : 0,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (artists.isNotEmpty) ...[
                                  SectionHeader(title: l10n.brwStarredArtists),
                                  SizedBox(
                                    height:
                                        112 +
                                        MediaQuery.textScalerOf(context).scale(28),
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: artists.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(width: AppTokens.spaceMd),
                                      itemBuilder: (context, idx) {
                                        final ar = artists[idx];
                                        return SizedBox(
                                          width: 96,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              AppTokens.radiusMd,
                                            ),
                                            onTap: () =>
                                                context.push('/artist/${Uri.encodeComponent(ar.id)}'),
                                            child: Column(
                                              children: [
                                                CoverArtView(
                                                  coverIdOrUrl: ar.preferredCoverId,
                                                  size: 88,
                                                  radius: 44,
                                                  fallbackIcon: LucideIcons.user,
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  ar.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: c.text,
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.spaceLg),
                                ],
                                if (albums.isNotEmpty) ...[
                                  SectionHeader(title: l10n.brwStarredAlbums),
                                  SizedBox(
                                    height:
                                        CoverSizes.homeCard +
                                        MediaQuery.textScalerOf(context).scale(46) +
                                        10,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: albums.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(width: AppTokens.spaceMd),
                                      itemBuilder: (context, idx) {
                                        final al = albums[idx];
                                        return AlbumCard(
                                          album: al,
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
                                              showAlbumContextMenu(
                                                context,
                                                ref,
                                                al,
                                                pos,
                                              ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.spaceLg),
                                ],
                                if (songs.isNotEmpty)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SectionHeader(
                                          title: l10n.brwStarredSongs,
                                        ),
                                      ),
                                      BulkSelectToggleButton(
                                        controller: _selection,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (songs.isNotEmpty)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppTokens.spaceLg,
                              0,
                              AppTokens.spaceLg,
                              AppTokens.spaceXl * 2,
                            ),
                            sliver: SliverList.builder(
                              itemCount: songs.length,
                              itemBuilder: (context, i) => SelectableTrackRow(
                                controller: _selection,
                                track: songs[i],
                                trackList: songs,
                                listIndex: i,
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
        if (songs.isNotEmpty)
          BulkTrackActionBar(controller: _selection, tracks: songs),
      ],
    );
  }
}

class _PlaylistsView extends ConsumerStatefulWidget {
  const _PlaylistsView({
    required this.playlists,
    required this.sortMode,
    required this.onSortChanged,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.isTableView,
    required this.onToggleViewMode,
  });

  final List<Playlist> playlists;
  final PlaylistSortMode sortMode;
  final ValueChanged<PlaylistSortMode> onSortChanged;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final bool isTableView;
  final VoidCallback onToggleViewMode;

  @override
  ConsumerState<_PlaylistsView> createState() => _PlaylistsViewState();
}

class _PlaylistsViewState extends ConsumerState<_PlaylistsView> {
  List<Playlist>? _cachedSource;
  PlaylistSortMode? _cachedSort;
  String? _cachedQuery;
  List<Playlist> _cachedResult = const [];

  List<Playlist> _filteredAndSorted() {
    if (identical(_cachedSource, widget.playlists) &&
        _cachedSort == widget.sortMode &&
        _cachedQuery == widget.filterQuery) {
      return _cachedResult;
    }
    final q = widget.filterQuery.trim().toLowerCase();
    final keyed = <({Playlist item, String name})>[];
    for (final pl in widget.playlists) {
      final nameLower = pl.name.toLowerCase();
      if (q.isEmpty ||
          nameLower.contains(q) ||
          pl.comment.toLowerCase().contains(q) ||
          pl.owner.toLowerCase().contains(q)) {
        keyed.add((item: pl, name: nameLower));
      }
    }
    keyed.sort((a, b) => switch (widget.sortMode) {
      PlaylistSortMode.nameAsc => a.name.compareTo(b.name),
      PlaylistSortMode.nameDesc => b.name.compareTo(a.name),
      PlaylistSortMode.tracksDesc =>
        b.item.songCount != a.item.songCount
            ? b.item.songCount.compareTo(a.item.songCount)
            : a.name.compareTo(b.name),
    });
    final copy = [for (final k in keyed) k.item];
    _cachedSource = widget.playlists;
    _cachedSort = widget.sortMode;
    _cachedQuery = widget.filterQuery;
    _cachedResult = copy;
    return copy;
  }

  Future<void> _importLocalM3u() async {
    final client = ref.read(subsonicClientProvider);
    if (client is! LocalLibraryClient) return;
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(
            label: context.l10n.brwM3uPlaylistsFileTypeSimple,
            extensions: const ['m3u', 'm3u8'],
          ),
        ],
      );
      if (file == null || file.path.trim().isEmpty || !mounted) return;
      final playlist = await client.importM3uFile(file.path);
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: playlist.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.brwImportedLocalM3u(
              playlist.name,
              playlist.songCount,
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.brwFailedImportM3u(e.toString()))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final isOnzoku = ref.watch(
      activeServerProvider.select((s) => s?.isOnzoku ?? false),
    );
    final isLocal = ref.watch(
      activeServerProvider.select((s) => s?.isLocal ?? false),
    );
    final sorted = _filteredAndSorted();
    final isFiltering = widget.filterQuery.trim().isNotEmpty;
    return Column(
      children: [
        _LibraryToolbar<PlaylistSortMode>(
          countLabel: isFiltering
              ? l10n.brwFilteredPlaylistsCount(
                  sorted.length,
                  widget.playlists.length,
                )
              : l10n.brwPlaylistsCount(sorted.length),
          sortMode: widget.sortMode,
          sortOptions: PlaylistSortMode.values,
          labelOf: (m) => m.localizedLabel(context),
          onSortChanged: widget.onSortChanged,
          filterController: widget.filterController,
          filterHint: l10n.brwFilterPlaylistsHint,
          onFilterChanged: widget.onFilterChanged,
          onClearFilter: widget.onClearFilter,
          isTableView: widget.isTableView,
          onToggleViewMode: widget.onToggleViewMode,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLocal) ...[
                OutlinedButton.icon(
                  key: const Key('library-playlists-import-m3u-button'),
                  onPressed: () => unawaited(_importLocalM3u()),
                  icon: const Icon(LucideIcons.upload, size: 15),
                  label: Text(l10n.brwImportM3u),
                ),
                const SizedBox(width: 8),
              ],
              if (isOnzoku) ...[
                OutlinedButton.icon(
                  onPressed: () => showImportM3U8Dialog(context, ref),
                  icon: const Icon(LucideIcons.upload, size: 15),
                  label: Text(l10n.brwImportM3u8),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => showSmartPlaylistDialog(context, ref),
                  icon: const Icon(LucideIcons.sparkles, size: 15),
                  label: Text(l10n.brwNewSmartPlaylistLower),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.tonalIcon(
                onPressed: () => showCreatePlaylistDialog(context, ref),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(l10n.actionCreatePlaylist),
              ),
            ],
          ),
          compactTrailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLocal) ...[
                IconButton.outlined(
                  tooltip: l10n.brwImportM3u,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => unawaited(_importLocalM3u()),
                  icon: const Icon(LucideIcons.upload, size: 15),
                ),
                const SizedBox(width: 6),
              ],
              if (isOnzoku) ...[
                IconButton.outlined(
                  tooltip: l10n.brwImportM3u8,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => showImportM3U8Dialog(context, ref),
                  icon: const Icon(LucideIcons.upload, size: 15),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  tooltip: l10n.brwNewSmartPlaylistLower,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => showSmartPlaylistDialog(context, ref),
                  icon: const Icon(LucideIcons.sparkles, size: 15),
                ),
                const SizedBox(width: 6),
              ],
              IconButton.filledTonal(
                tooltip: l10n.actionCreatePlaylist,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => showCreatePlaylistDialog(context, ref),
                icon: const Icon(LucideIcons.plus, size: 16),
              ),
            ],
          ),
        ),
        Expanded(
          child: sorted.isEmpty
              ? Center(
                  child: isFiltering
                      ? Text(
                          l10n.brwNoPlaylistsMatch(widget.filterQuery),
                          style: TextStyle(color: c.dim),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.brwNoPlaylistsYet,
                              style: TextStyle(color: c.dim),
                            ),
                            const SizedBox(height: AppTokens.spaceMd),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.icon(
                                  onPressed: () =>
                                      showCreatePlaylistDialog(context, ref),
                                  icon: const Icon(LucideIcons.plus, size: 16),
                                  label: Text(l10n.brwCreatePlaylist),
                                ),
                                if (isLocal)
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        unawaited(_importLocalM3u()),
                                    icon: const Icon(
                                      LucideIcons.upload,
                                      size: 15,
                                    ),
                                    label: Text(l10n.brwImportM3u),
                                  ),
                                if (isOnzoku) ...[
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        showSmartPlaylistDialog(context, ref),
                                    icon: const Icon(
                                      LucideIcons.sparkles,
                                      size: 15,
                                    ),
                                    label: Text(l10n.brwNewSmartPlaylistLower),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        showImportM3U8Dialog(context, ref),
                                    icon: const Icon(
                                      LucideIcons.upload,
                                      size: 15,
                                    ),
                                    label: Text(l10n.brwImportM3u8),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                )
              : widget.isTableView
              ? _PlaylistTableView(
                  playlists: sorted,
                  sortMode: widget.sortMode,
                  onSortChanged: widget.onSortChanged,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    4,
                    AppTokens.spaceLg,
                    AppTokens.spaceLg,
                  ),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTokens.spaceXs),
                  itemBuilder: (context, idx) {
                    final pl = sorted[idx];
                    return GestureDetector(
                      onSecondaryTapDown: (d) =>
                          showPlaylistContextMenu(context, ref, pl, d.globalPosition),
                      onLongPressStart: (d) =>
                          showPlaylistContextMenu(context, ref, pl, d.globalPosition),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                        ),
                        leading: PlaylistCoverArt(
                          playlist: pl,
                          size: CoverSizes.list,
                          borderRadius: AppTokens.radiusMd,
                        ),
                        title: Row(
                          children: [
                            if (pl.id.startsWith('smart:')) ...[
                              Tooltip(
                                message: l10n.brwSmartPlaylistTooltip,
                                child: Icon(
                                  LucideIcons.sparkles,
                                  size: 14,
                                  color: c.accent,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                pl.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          l10n.trackCountLabel(pl.songCount),
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                        trailing: Builder(
                          builder: (btnCtx) => IconButton(
                            tooltip: l10n.brwPlaylistActions,
                            icon: Icon(
                              LucideIcons.ellipsisVertical,
                              size: 16,
                              color: c.dim,
                            ),
                            onPressed: () {
                              final box =
                                  btnCtx.findRenderObject() as RenderBox?;
                              final pos = box != null
                                  ? box.localToGlobal(
                                      box.size.center(Offset.zero),
                                    )
                                  : Offset.zero;
                              showPlaylistContextMenu(context, ref, pl, pos);
                            },
                          ),
                        ),
                        onTap: () => context.push('/playlist/${Uri.encodeComponent(pl.id)}'),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _TableHeaderCell extends StatelessWidget {
  const _TableHeaderCell({
    required this.label,
    this.active = false,
    this.ascending = true,
    this.alignRight = false,
    this.onTap,
  });

  final String label;
  final bool active;
  final bool ascending;
  final bool alignRight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment:
          alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: active ? c.accent : c.dim,
            ),
          ),
        ),
        if (active) ...[
          const SizedBox(width: 3),
          Icon(
            ascending ? LucideIcons.chevronUp : LucideIcons.chevronDown,
            size: 12,
            color: c.accent,
          ),
        ],
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: content,
      ),
    );
  }
}

class _AlbumTableView extends ConsumerWidget {
  const _AlbumTableView({
    required this.albums,
    required this.sortMode,
    required this.onSortChanged,
    required this.hasMore,
    required this.loadingMore,
    this.loadMoreError,
    required this.onLoadMore,
  });

  final List<Album> albums;
  final AlbumSortMode sortMode;
  final ValueChanged<AlbumSortMode> onSortChanged;
  final bool hasMore;
  final bool loadingMore;
  final String? loadMoreError;
  final Future<void> Function() onLoadMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final showFooter = hasMore || loadingMore || loadMoreError != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showYear = constraints.maxWidth >= 580;
        final showTime = constraints.maxWidth >= 500;

        return Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    flex: 3,
                    child: _TableHeaderCell(
                      label: context.l10n.librarySortTitle.toUpperCase(),
                      active:
                          sortMode == AlbumSortMode.nameAsc ||
                          sortMode == AlbumSortMode.nameDesc,
                      ascending: sortMode == AlbumSortMode.nameAsc,
                      onTap: () => onSortChanged(
                        sortMode == AlbumSortMode.nameAsc
                            ? AlbumSortMode.nameDesc
                            : AlbumSortMode.nameAsc,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _TableHeaderCell(
                      label: context.l10n.librarySortArtist.toUpperCase(),
                      active: sortMode == AlbumSortMode.artistAsc,
                      ascending: true,
                      onTap: () => onSortChanged(AlbumSortMode.artistAsc),
                    ),
                  ),
                  if (showYear) ...[
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 64,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _TableHeaderCell(
                          label: context.l10n.librarySortYear.toUpperCase(),
                          active:
                              sortMode == AlbumSortMode.yearDesc ||
                              sortMode == AlbumSortMode.yearAsc,
                          ascending: sortMode == AlbumSortMode.yearAsc,
                          alignRight: true,
                          onTap: () => onSortChanged(
                            sortMode == AlbumSortMode.yearDesc
                                ? AlbumSortMode.yearAsc
                                : AlbumSortMode.yearDesc,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (showTime) ...[
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 66,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _TableHeaderCell(
                          label: context.l10n.brwTableHeaderTime,
                          alignRight: true,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 36),
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (hasMore &&
                      !loadingMore &&
                      loadMoreError == null &&
                      n.metrics.extentAfter < 320) {
                    unawaited(onLoadMore());
                  }
                  return false;
                },
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        AppTokens.spaceLg,
                        2,
                        AppTokens.spaceLg,
                        showFooter ? 0 : AppTokens.spaceLg,
                      ),
                      sliver: SliverFixedExtentList.builder(
                        itemExtent: 54.0,
                        itemCount: albums.length,
                        itemBuilder: (context, idx) {
                          final al = albums[idx];
                          return _AlbumTableRow(
                            album: al,
                            showYear: showYear,
                            showTime: showTime,
                            onTap: () => context.push('/album/${Uri.encodeComponent(al.id)}'),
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
                        },
                      ),
                    ),
                    if (showFooter)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          AppTokens.spaceLg,
                          AppTokens.spaceLg,
                          AppTokens.spaceLg,
                          AppTokens.spaceXl,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Center(
                            child: loadingMore
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : loadMoreError != null
                                ? OutlinedButton.icon(
                                    onPressed: () => unawaited(onLoadMore()),
                                    icon: const Icon(
                                      LucideIcons.refreshCw,
                                      size: 15,
                                    ),
                                    label: Text(
                                      context.l10n.brwRetryLoadingAlbums,
                                    ),
                                  )
                                : OutlinedButton.icon(
                                    onPressed: () => unawaited(onLoadMore()),
                                    icon: const Icon(
                                      LucideIcons.chevronDown,
                                      size: 15,
                                    ),
                                    label: Text(
                                      context.l10n.brwLoadMoreAlbums,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AlbumTableRow extends StatefulWidget {
  const _AlbumTableRow({
    required this.album,
    required this.showYear,
    required this.showTime,
    required this.onTap,
    required this.onPlay,
    required this.onContextMenu,
  });

  final Album album;
  final bool showYear;
  final bool showTime;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final ValueChanged<Offset> onContextMenu;

  @override
  State<_AlbumTableRow> createState() => _AlbumTableRowState();
}

class _AlbumTableRowState extends State<_AlbumTableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final al = widget.album;
    final coverId = al.coverArt.isNotEmpty ? al.coverArt : al.id;
    final supportsHover = isDesktopOS || kIsWeb;
    final showHoverPlay = supportsHover && _hovered;

    final row = GestureDetector(
      onSecondaryTapDown: (d) => widget.onContextMenu(d.globalPosition),
      onLongPressStart: (d) {
        AppHaptics.medium();
        widget.onContextMenu(d.globalPosition);
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _hovered ? c.elevated.withValues(alpha: 0.72) : null,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverArtView(
                      coverIdOrUrl: coverId,
                      size: 36,
                      radius: 6,
                    ),
                    if (showHoverPlay)
                      Material(
                        color: Colors.black.withValues(alpha: 0.54),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            AppHaptics.light();
                            widget.onPlay();
                          },
                          child: const Center(
                            child: Icon(
                              Icons.play_arrow_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        al.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _hovered ? c.accent : c.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (al.isExplicit) ...[
                      const SizedBox(width: 6),
                      const ExplicitBadge(compact: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: Text(
                  al.formattedArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                ),
              ),
              if (widget.showYear) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 64,
                  child: Text(
                    al.year > 0 ? '${al.year}' : '—',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: c.dim,
                      fontSize: 12.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              if (widget.showTime) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 66,
                  child: Text(
                    _formatTotalDuration(al.duration),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: c.dim,
                      fontSize: 12.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              SizedBox(
                width: 36,
                child: Builder(
                  builder: (btnCtx) => IconButton(
                    tooltip: context.l10n.brwAlbumOptions,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      LucideIcons.ellipsisVertical,
                      size: 16,
                      color: c.dim,
                    ),
                    onPressed: () {
                      final box = btnCtx.findRenderObject() as RenderBox?;
                      final pos = box != null
                          ? box.localToGlobal(box.size.center(Offset.zero))
                          : Offset.zero;
                      widget.onContextMenu(pos);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!supportsHover) return row;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: row,
    );
  }
}

class _PlaylistTableView extends ConsumerWidget {
  const _PlaylistTableView({
    required this.playlists,
    required this.sortMode,
    required this.onSortChanged,
  });

  final List<Playlist> playlists;
  final PlaylistSortMode sortMode;
  final ValueChanged<PlaylistSortMode> onSortChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showOwner = constraints.maxWidth >= 580;
        final showTime = constraints.maxWidth >= 500;

        return Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    flex: 3,
                    child: _TableHeaderCell(
                      label: context.l10n.librarySortTitle.toUpperCase(),
                      active:
                          sortMode == PlaylistSortMode.nameAsc ||
                          sortMode == PlaylistSortMode.nameDesc,
                      ascending: sortMode == PlaylistSortMode.nameAsc,
                      onTap: () => onSortChanged(
                        sortMode == PlaylistSortMode.nameAsc
                            ? PlaylistSortMode.nameDesc
                            : PlaylistSortMode.nameAsc,
                      ),
                    ),
                  ),
                  if (showOwner) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _TableHeaderCell(
                        label: context.l10n.brwTableHeaderOwner,
                      ),
                    ),
                  ],
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 68,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _TableHeaderCell(
                        label: context.l10n.brwSectionTracks,
                        active: sortMode == PlaylistSortMode.tracksDesc,
                        ascending: false,
                        alignRight: true,
                        onTap: () => onSortChanged(PlaylistSortMode.tracksDesc),
                      ),
                    ),
                  ),
                  if (showTime) ...[
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 66,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _TableHeaderCell(
                          label: context.l10n.brwTableHeaderTime,
                          alignRight: true,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 36),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.spaceLg,
                  2,
                  AppTokens.spaceLg,
                  AppTokens.spaceLg,
                ),
                itemCount: playlists.length,
                itemBuilder: (context, idx) {
                  final pl = playlists[idx];
                  return _PlaylistTableRow(
                    playlist: pl,
                    showOwner: showOwner,
                    showTime: showTime,
                    onTap: () => context.push('/playlist/${Uri.encodeComponent(pl.id)}'),
                    onPlay: () => unawaited(
                      playPlaylistById(
                        context,
                        ref,
                        pl.id,
                        playlistName: pl.name,
                        prefetchedTracks: pl.entries,
                      ),
                    ),
                    onContextMenu: (pos) =>
                        showPlaylistContextMenu(context, ref, pl, pos),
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

class _PlaylistTableRow extends StatefulWidget {
  const _PlaylistTableRow({
    required this.playlist,
    required this.showOwner,
    required this.showTime,
    required this.onTap,
    required this.onPlay,
    required this.onContextMenu,
  });

  final Playlist playlist;
  final bool showOwner;
  final bool showTime;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final ValueChanged<Offset> onContextMenu;

  @override
  State<_PlaylistTableRow> createState() => _PlaylistTableRowState();
}

class _PlaylistTableRowState extends State<_PlaylistTableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pl = widget.playlist;
    final supportsHover = isDesktopOS || kIsWeb;
    final showHoverPlay = supportsHover && _hovered;

    final row = GestureDetector(
      onSecondaryTapDown: (d) => widget.onContextMenu(d.globalPosition),
      onLongPressStart: (d) {
        AppHaptics.medium();
        widget.onContextMenu(d.globalPosition);
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _hovered ? c.elevated.withValues(alpha: 0.72) : null,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PlaylistCoverArt(
                      playlist: pl,
                      size: 36,
                      borderRadius: 6,
                    ),
                    if (showHoverPlay)
                      Material(
                        color: Colors.black.withValues(alpha: 0.54),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            AppHaptics.light();
                            widget.onPlay();
                          },
                          child: const Center(
                            child: Icon(
                              Icons.play_arrow_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    if (pl.id.startsWith('smart:')) ...[
                      Tooltip(
                        message: context.l10n.brwSmartPlaylistTooltip,
                        child: Icon(
                          LucideIcons.sparkles,
                          size: 13.5,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        pl.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _hovered ? c.accent : c.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.showOwner) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Text(
                    pl.owner.isNotEmpty ? pl.owner : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.dim, fontSize: 12.5),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              SizedBox(
                width: 68,
                child: Text(
                  '${pl.songCount}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: c.dim,
                    fontSize: 12.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (widget.showTime) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 66,
                  child: Text(
                    _formatTotalDuration(pl.duration),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: c.dim,
                      fontSize: 12.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              SizedBox(
                width: 36,
                child: Builder(
                  builder: (btnCtx) => IconButton(
                    tooltip: context.l10n.brwPlaylistActions,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      LucideIcons.ellipsisVertical,
                      size: 16,
                      color: c.dim,
                    ),
                    onPressed: () {
                      final box = btnCtx.findRenderObject() as RenderBox?;
                      final pos = box != null
                          ? box.localToGlobal(box.size.center(Offset.zero))
                          : Offset.zero;
                      widget.onContextMenu(pos);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!supportsHover) return row;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: row,
    );
  }
}

class _LibraryQuickLinkChip extends StatelessWidget {
  const _LibraryQuickLinkChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: c.accent),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: c.text,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
