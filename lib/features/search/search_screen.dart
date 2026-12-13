import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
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
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).setQuery(val);
      }
    });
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
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: 'Search artists, albums, songs…',
              prefixIcon: Icon(LucideIcons.search, size: 18, color: c.dim),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _ctrl.clear();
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
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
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
                    return ListView(
                      padding: const EdgeInsets.all(AppTokens.spaceLg),
                      children: [
                        if (res.artists.isNotEmpty) ...[
                          const SectionHeader(title: 'Artists'),
                          SizedBox(
                            height: 120,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: res.artists.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: AppTokens.spaceMd),
                              itemBuilder: (context, idx) {
                                final a = res.artists[idx];
                                return SizedBox(
                                  width: 84,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusMd,
                                    ),
                                    onTap: () => context.push('/artist/${a.id}'),
                                    child: Column(
                                      children: [
                                        CoverArtView(
                                          coverIdOrUrl: a.preferredCoverId,
                                          size: 72,
                                          isCircular: true,
                                          fallbackIcon: LucideIcons.user,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          a.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 11.5,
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
                        if (res.albums.isNotEmpty) ...[
                          const SectionHeader(title: 'Albums'),
                          SizedBox(
                            height: CoverSizes.homeCard + 54,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: res.albums.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: AppTokens.spaceMd),
                              itemBuilder: (context, idx) {
                                final al = res.albums[idx];
                                return AlbumCard(
                                  album: al,
                                  onTap: () => context.push('/album/${al.id}'),
                                  onContextMenu: (pos) => showAlbumContextMenu(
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
                        if (res.songs.isNotEmpty) ...[
                          const SectionHeader(title: 'Songs'),
                          for (var i = 0; i < res.songs.length; i++)
                            buildPlayableTrackRow(
                              context: context,
                              ref: ref,
                              track: res.songs[i],
                              trackList: res.songs,
                              listIndex: i,
                              showCover: true,
                              includeAlbumAction: true,
                            ),
                        ],
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
