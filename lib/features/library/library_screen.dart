import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../player/player_widgets.dart';
import '../playlists/playlist_dialogs.dart';
import '../shares/shares_sheet.dart';
import '../upload/upload_sheet.dart';

enum LibraryTab {
  albums('Albums'),
  artists('Artists'),
  tracks('Tracks'),
  favorites('Favorites'),
  playlists('Playlists');

  const LibraryTab(this.label);
  final String label;

  static LibraryTab fromId(String? id) => values.firstWhere(
    (e) => e.name == id,
    orElse: () => LibraryTab.albums,
  );
}

enum AlbumSortMode {
  nameAsc('Name (A–Z)'),
  nameDesc('Name (Z–A)'),
  yearDesc('Year (newest)'),
  yearAsc('Year (oldest)'),
  artistAsc('Artist (A–Z)'),
  playsDesc('Most played');

  const AlbumSortMode(this.label);
  final String label;
}

enum ArtistSortMode {
  nameAsc('Name (A–Z)'),
  nameDesc('Name (Z–A)'),
  releasesDesc('Most releases');

  const ArtistSortMode(this.label);
  final String label;
}

enum TrackSortMode {
  titleAsc('Title (A–Z)'),
  titleDesc('Title (Z–A)'),
  artistAsc('Artist (A–Z)'),
  albumAsc('Album (A–Z)');

  const TrackSortMode(this.label);
  final String label;
}

enum PlaylistSortMode {
  nameAsc('Name (A–Z)'),
  nameDesc('Name (Z–A)'),
  tracksDesc('Most tracks');

  const PlaylistSortMode(this.label);
  final String label;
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
  const LibraryScreen({super.key, this.initialTab = LibraryTab.albums});

  final LibraryTab initialTab;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late LibraryTab _tab;
  AlbumSortMode _albumSort = AlbumSortMode.nameAsc;
  ArtistSortMode _artistSort = ArtistSortMode.nameAsc;
  TrackSortMode _trackSort = TrackSortMode.titleAsc;
  PlaylistSortMode _playlistSort = PlaylistSortMode.nameAsc;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _tab = widget.initialTab;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final libAsync = ref.watch(libraryOverviewProvider);

    if (srv == null) {
      return Center(
        child: FilledButton(
          onPressed: () => context.push('/auth'),
          child: const Text('Connect a server'),
        ),
      );
    }

    final scanStatus = ref.watch(
      serversProvider.select((s) => s.scanStatus),
    );
    final supportsUpload =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SingleChildScrollView(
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
                                  setState(() => _tab = tab);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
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
                                    tab.label,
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
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (supportsUpload)
                IconButton(
                  tooltip: 'Upload music',
                  onPressed: () => showUploadDialog(context, ref),
                  icon: Icon(LucideIcons.upload, size: 17, color: c.dim),
                ),
              IconButton(
                tooltip: 'Manage shares',
                onPressed: () => showSharesManagerDialog(context, ref),
                icon: Icon(LucideIcons.share2, size: 17, color: c.dim),
              ),
              if (srv.isAdmin)
                IconButton(
                  tooltip: scanStatus?.scanning == true
                      ? 'Scanning (${scanStatus?.count ?? 0} tracks)…'
                      : 'Scan library',
                  onPressed: scanStatus?.scanning == true
                      ? null
                      : () async {
                          try {
                            await SubsonicClient(srv).startScan();
                            await ref
                                .read(serversProvider.notifier)
                                .refreshActiveStatus();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Library scan started'),
                                ),
                              );
                            }
                          } on SubsonicException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Scan failed: ${e.message}'),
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
            ],
          ),
        ),
        Expanded(
          child: libAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => NetworkErrorView(
              message: e.toString(),
              onRetry: () {
                ref
                    .read(serverCacheProvider)
                    .invalidate(srv.id, 'libraryOverview');
                ref.invalidate(libraryOverviewProvider);
              },
              onBrowseDownloads: () => context.go('/downloads'),
            ),
            data: (data) => switch (_tab) {
              LibraryTab.albums => _AlbumGrid(
                albums: data.albums,
                sortMode: _albumSort,
                onSortChanged: (m) => setState(() => _albumSort = m),
              ),
              LibraryTab.artists => _ArtistList(
                artists: data.artists,
                sortMode: _artistSort,
                onSortChanged: (m) => setState(() => _artistSort = m),
              ),
              LibraryTab.tracks => _TrackList(
                tracks: data.starred.songs,
                sortMode: _trackSort,
                onSortChanged: (m) => setState(() => _trackSort = m),
              ),
              LibraryTab.favorites => _FavoritesView(starred: data.starred),
              LibraryTab.playlists => _PlaylistsView(
                playlists: data.playlists,
                sortMode: _playlistSort,
                onSortChanged: (m) => setState(() => _playlistSort = m),
              ),
            },
          ),
        ),
      ],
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
    this.trailing,
  });

  final String countLabel;
  final T sortMode;
  final List<T> sortOptions;
  final String Function(T) labelOf;
  final ValueChanged<T> onSortChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        4,
        AppTokens.spaceLg,
        8,
      ),
      child: Row(
        children: [
          Text(
            countLabel,
            style: TextStyle(color: c.dim, fontSize: 12.5),
          ),
          const Spacer(),
          if (trailing != null) ...[
            trailing!,
            const SizedBox(width: 8),
          ],
          PopupMenuButton<T>(
            initialValue: sortMode,
            onSelected: onSortChanged,
            tooltip: 'Sort order',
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
          ),
        ],
      ),
    );
  }
}

class _AlbumGrid extends ConsumerWidget {
  const _AlbumGrid({
    required this.albums,
    required this.sortMode,
    required this.onSortChanged,
  });

  final List<Album> albums;
  final AlbumSortMode sortMode;
  final ValueChanged<AlbumSortMode> onSortChanged;

  List<Album> _sorted() {
    final copy = [...albums];
    int cmpText(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    copy.sort((a, b) => switch (sortMode) {
      AlbumSortMode.nameAsc => cmpText(a.name, b.name),
      AlbumSortMode.nameDesc => cmpText(b.name, a.name),
      AlbumSortMode.yearDesc =>
        b.year != a.year ? b.year.compareTo(a.year) : cmpText(a.name, b.name),
      AlbumSortMode.yearAsc =>
        a.year != b.year ? a.year.compareTo(b.year) : cmpText(a.name, b.name),
      AlbumSortMode.artistAsc =>
        cmpText(a.formattedArtist, b.formattedArtist) != 0
            ? cmpText(a.formattedArtist, b.formattedArtist)
            : cmpText(a.name, b.name),
      AlbumSortMode.playsDesc =>
        b.playCount != a.playCount
            ? b.playCount.compareTo(a.playCount)
            : cmpText(a.name, b.name),
    });
    return copy;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    if (albums.isEmpty) {
      return Center(child: Text('No albums', style: TextStyle(color: c.dim)));
    }
    final sorted = _sorted();
    return Column(
      children: [
        _LibraryToolbar<AlbumSortMode>(
          countLabel: '${sorted.length} albums',
          sortMode: sortMode,
          sortOptions: AlbumSortMode.values,
          labelOf: (m) => m.label,
          onSortChanged: onSortChanged,
        ),
        Expanded(
          child: GridView.builder(
            scrollCacheExtent: const ScrollCacheExtent.pixels(640),
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              4,
              AppTokens.spaceLg,
              AppTokens.spaceLg,
            ),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 205,
              mainAxisSpacing: AppTokens.spaceLg,
              crossAxisSpacing: AppTokens.spaceLg,
              childAspectRatio: 0.74,
            ),
            itemCount: sorted.length,
            itemBuilder: (context, idx) {
              final al = sorted[idx];
              return LayoutBuilder(
                builder: (context, box) => AlbumCard(
                  album: al,
                  coverSize: box.maxWidth,
                  onTap: () => context.push('/album/${al.id}'),
                  onContextMenu: (pos) =>
                      showAlbumContextMenu(context, ref, al, pos),
                ),
              );
            },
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
  });

  final List<Artist> artists;
  final ArtistSortMode sortMode;
  final ValueChanged<ArtistSortMode> onSortChanged;

  @override
  ConsumerState<_ArtistList> createState() => _ArtistListState();
}

class _ArtistListState extends ConsumerState<_ArtistList> {
  static const double _itemExtent = 72.0;
  static const double _topPad = 4.0;

  final ScrollController _scrollCtrl = ScrollController();
  String? _activeScrubBucket;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  List<Artist> _sorted() {
    final copy = [...widget.artists];
    int cmpText(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    copy.sort((a, b) => switch (widget.sortMode) {
      ArtistSortMode.nameAsc => cmpText(a.name, b.name),
      ArtistSortMode.nameDesc => cmpText(b.name, a.name),
      ArtistSortMode.releasesDesc =>
        b.albumCount != a.albumCount
            ? b.albumCount.compareTo(a.albumCount)
            : cmpText(a.name, b.name),
    });
    return copy;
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
    if (widget.artists.isEmpty) {
      return Center(child: Text('No artists', style: TextStyle(color: c.dim)));
    }
    final sorted = _sorted();
    final showAlphabetRail = widget.sortMode != ArtistSortMode.releasesDesc;
    final bucketIndexes =
        showAlphabetRail ? _buildBucketOffsets(sorted) : const <String, int>{};

    return Column(
      children: [
        _LibraryToolbar<ArtistSortMode>(
          countLabel: '${sorted.length} artists',
          sortMode: widget.sortMode,
          sortOptions: ArtistSortMode.values,
          labelOf: (m) => m.label,
          onSortChanged: widget.onSortChanged,
        ),
        Expanded(
          child: Stack(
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
                          '${a.albumCount} releases',
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                        onTap: () => context.push('/artist/${a.id}'),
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

class _TrackList extends ConsumerWidget {
  const _TrackList({
    required this.tracks,
    required this.sortMode,
    required this.onSortChanged,
  });

  final List<Track> tracks;
  final TrackSortMode sortMode;
  final ValueChanged<TrackSortMode> onSortChanged;

  List<Track> _sorted() {
    final copy = [...tracks];
    int cmpText(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    copy.sort((a, b) => switch (sortMode) {
      TrackSortMode.titleAsc => cmpText(a.title, b.title),
      TrackSortMode.titleDesc => cmpText(b.title, a.title),
      TrackSortMode.artistAsc =>
        cmpText(a.formattedArtist, b.formattedArtist) != 0
            ? cmpText(a.formattedArtist, b.formattedArtist)
            : cmpText(a.title, b.title),
      TrackSortMode.albumAsc =>
        cmpText(a.album, b.album) != 0
            ? cmpText(a.album, b.album)
            : cmpText(a.title, b.title),
    });
    return copy;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    if (tracks.isEmpty) {
      return Center(
        child: Text(
          'Star tracks or browse albums to play.',
          style: TextStyle(color: c.dim),
        ),
      );
    }
    final sorted = _sorted();
    return Column(
      children: [
        _LibraryToolbar<TrackSortMode>(
          countLabel: '${sorted.length} tracks',
          sortMode: sortMode,
          sortOptions: TrackSortMode.values,
          labelOf: (m) => m.label,
          onSortChanged: onSortChanged,
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              4,
              AppTokens.spaceLg,
              AppTokens.spaceLg,
            ),
            itemCount: sorted.length,
            itemBuilder: (context, idx) => buildPlayableTrackRow(
              context: context,
              ref: ref,
              track: sorted[idx],
              trackList: sorted,
              listIndex: idx,
              showCover: true,
              includeAlbumAction: true,
            ),
          ),
        ),
      ],
    );
  }
}

class _FavoritesView extends ConsumerWidget {
  const _FavoritesView({required this.starred});

  final SearchResult starred;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    if (starred.isEmpty) {
      return Center(
        child: Text('No favorites yet', style: TextStyle(color: c.dim)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (starred.albums.isNotEmpty) ...[
          const SectionHeader(title: 'Starred albums'),
          SizedBox(
            height: CoverSizes.homeCard + 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: starred.albums.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppTokens.spaceMd),
              itemBuilder: (context, idx) {
                final al = starred.albums[idx];
                return AlbumCard(
                  album: al,
                  onTap: () => context.push('/album/${al.id}'),
                  onContextMenu: (pos) =>
                      showAlbumContextMenu(context, ref, al, pos),
                );
              },
            ),
          ),
          const SizedBox(height: AppTokens.spaceLg),
        ],
        if (starred.songs.isNotEmpty) ...[
          const SectionHeader(title: 'Starred songs'),
          for (var i = 0; i < starred.songs.length; i++)
            buildPlayableTrackRow(
              context: context,
              ref: ref,
              track: starred.songs[i],
              trackList: starred.songs,
              listIndex: i,
              showCover: true,
              includeAlbumAction: true,
            ),
        ],
      ],
    );
  }
}

class _PlaylistsView extends ConsumerWidget {
  const _PlaylistsView({
    required this.playlists,
    required this.sortMode,
    required this.onSortChanged,
  });

  final List<Playlist> playlists;
  final PlaylistSortMode sortMode;
  final ValueChanged<PlaylistSortMode> onSortChanged;

  List<Playlist> _sorted() {
    final copy = [...playlists];
    int cmpText(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    copy.sort((a, b) => switch (sortMode) {
      PlaylistSortMode.nameAsc => cmpText(a.name, b.name),
      PlaylistSortMode.nameDesc => cmpText(b.name, a.name),
      PlaylistSortMode.tracksDesc =>
        b.songCount != a.songCount
            ? b.songCount.compareTo(a.songCount)
            : cmpText(a.name, b.name),
    });
    return copy;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sorted = _sorted();
    return Column(
      children: [
        _LibraryToolbar<PlaylistSortMode>(
          countLabel: '${sorted.length} playlists',
          sortMode: sortMode,
          sortOptions: PlaylistSortMode.values,
          labelOf: (m) => m.label,
          onSortChanged: onSortChanged,
          trailing: FilledButton.tonalIcon(
            onPressed: () => showCreatePlaylistDialog(context, ref),
            icon: const Icon(LucideIcons.plus, size: 15),
            label: const Text('New playlist'),
          ),
        ),
        Expanded(
          child: sorted.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'No playlists yet',
                        style: TextStyle(color: c.dim),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      FilledButton.icon(
                        onPressed: () => showCreatePlaylistDialog(context, ref),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Create playlist'),
                      ),
                    ],
                  ),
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
                        leading: CoverArtView(
                          coverIdOrUrl: pl.displayCoverArt,
                          size: CoverSizes.list,
                          fallbackIcon: LucideIcons.listMusic,
                        ),
                        title: Text(
                          pl.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${pl.songCount} tracks',
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                        trailing: Builder(
                          builder: (btnCtx) => IconButton(
                            tooltip: 'Playlist actions',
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
                        onTap: () => context.push('/playlist/${pl.id}'),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
