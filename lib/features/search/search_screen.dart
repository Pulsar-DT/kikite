import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../player/player_widgets.dart';

/// Debounced OpenSubsonic `search3` screen.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _ctrl;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final initial = (widget.initialQuery ?? '').trim();
    if (initial.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(searchQueryProvider.notifier).setQuery(initial);
        }
      });
    }
    _ctrl = TextEditingController(
      text: initial.isNotEmpty ? initial : ref.read(searchQueryProvider),
    );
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
        }
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String val) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).setQuery(val);
      }
    });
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
            SnackBar(content: Text('Failed to load album: $e')),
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final query = ref.watch(searchQueryProvider);
    final resAsync = ref.watch(searchResultsProvider);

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
            autofocus: isDesktopOS,
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: 'Search artists, albums, songs…',
              prefixIcon: Icon(LucideIcons.search, size: 18, color: c.dim),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _debounce?.cancel();
                        _ctrl.clear();
                        setState(() {});
                        ref.read(searchQueryProvider.notifier).setQuery('');
                      },
                      icon: Icon(LucideIcons.x, size: 16, color: c.dim),
                    )
                  : null,
            ),
          ),
        ),
        Expanded(
          child: query.trim().isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.search, size: 36, color: c.faint),
                      const SizedBox(height: AppTokens.spaceSm),
                      Text(
                        'Search your library',
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                    ],
                  ),
                )
              : resAsync.when(
                  loading: () => const SkeletonTrackList(),
                  error: (e, _) => NetworkErrorView(
                    message: e.toString(),
                    onRetry: () => ref.invalidate(searchResultsProvider),
                    onBrowseDownloads: () => context.go('/downloads'),
                  ),
                  data: (res) {
                    if (res.isEmpty) {
                      return Center(
                        child: Text(
                          'No results for "$query"',
                          style: TextStyle(color: c.dim),
                        ),
                      );
                    }
                    return CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            AppTokens.spaceLg,
                            AppTokens.spaceLg,
                            AppTokens.spaceLg,
                            res.songs.isEmpty ? AppTokens.spaceLg : 0,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (res.artists.isNotEmpty) ...[
                                  const SectionHeader(title: 'Artists'),
                                  SizedBox(
                                    height:
                                        72 +
                                        6 +
                                        MediaQuery.textScalerOf(context)
                                            .scale(18) +
                                        8,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: res.artists.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(width: AppTokens.spaceMd),
                                      itemBuilder: (context, idx) {
                                        final a = res.artists[idx];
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
                                              onTap: () => context.push(
                                                '/artist/${a.id}',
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
                                if (res.albums.isNotEmpty) ...[
                                  const SectionHeader(title: 'Albums'),
                                  Builder(
                                    builder: (context) {
                                      final cardSize = responsiveCardSize(
                                        MediaQuery.sizeOf(context).width,
                                      );
                                      return SizedBox(
                                        height:
                                            cardSize +
                                            MediaQuery.textScalerOf(context)
                                                .scale(46) +
                                            10,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: res.albums.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(
                                                width: AppTokens.spaceMd,
                                              ),
                                          itemBuilder: (context, idx) {
                                            final al = res.albums[idx];
                                            return AlbumCard(
                                              album: al,
                                              coverSize: cardSize,
                                              onTap: () => context.push(
                                                '/album/${al.id}',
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
                                if (res.songs.isNotEmpty)
                                  const SectionHeader(title: 'Songs'),
                              ],
                            ),
                          ),
                        ),
                        if (res.songs.isNotEmpty)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppTokens.spaceLg,
                              0,
                              AppTokens.spaceLg,
                              AppTokens.spaceLg,
                            ),
                            sliver: SliverList.builder(
                              itemCount: res.songs.length,
                              itemBuilder: (context, i) => buildPlayableTrackRow(
                                context: context,
                                ref: ref,
                                track: res.songs[i],
                                trackList: res.songs,
                                listIndex: i,
                                showCover: true,
                                includeAlbumAction: true,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
