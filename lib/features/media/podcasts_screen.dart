import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../../l10n/l10n.dart';

enum _PodcastTab {
  channels,
  newest;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    _PodcastTab.channels => l10n.miscPodcastTabChannels,
    _PodcastTab.newest => l10n.miscPodcastTabNewestEpisodes,
  };
}

/// Podcasts screen (`/podcasts`) backed by `getPodcasts.view`,
/// `getNewestPodcasts.view`, and Subsonic podcast management endpoints.
class PodcastsScreen extends ConsumerStatefulWidget {
  const PodcastsScreen({super.key});

  @override
  ConsumerState<PodcastsScreen> createState() => _PodcastsScreenState();
}

class _PodcastsScreenState extends ConsumerState<PodcastsScreen> {
  _PodcastTab _tab = _PodcastTab.channels;
  List<PodcastChannel> _channels = const [];
  List<PodcastEpisode> _newest = const [];
  final Set<String> _expandedChannelIds = {};
  final Set<String> _busyEpisodeIds = {};
  bool _loading = true;
  bool _refreshingAll = false;
  String? _error;
  bool _noActiveServer = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
          _noActiveServer = true;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _noActiveServer = false;
    });
    try {
      final (channels, newest) = await (
        client.getPodcasts(includeEpisodes: true),
        client.getNewestPodcasts(count: 30).catchError((_) => const <PodcastEpisode>[]),
      ).wait;
      if (!mounted) return;
      setState(() {
        _channels = channels;
        _newest = newest;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _refreshAllServer() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _refreshingAll) return;
    setState(() => _refreshingAll = true);
    try {
      await client.refreshPodcasts();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscPodcastRefreshRequested)),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscPodcastRefreshFailed('$e'))),
      );
    } finally {
      if (mounted) setState(() => _refreshingAll = false);
    }
  }

  Future<void> _subscribeDialog() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    final url = await showDialog<String>(
      context: context,
      builder: (_) => const _SubscribePodcastDialog(),
    );
    if (url == null || url.isEmpty) return;

    try {
      await client.createPodcastChannel(url);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscPodcastSubscribed)),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscPodcastSubscriptionFailed('$e')),
        ),
      );
    }
  }

  Future<void> _deleteChannel(PodcastChannel channel) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final l10n = dialogCtx.l10n;
        return AlertDialog(
          backgroundColor: dialogCtx.colors.elevated,
          title: Text(l10n.podcastsUnsubscribe),
          content: Text(
            l10n.miscPodcastDeleteChannelBody(
              channel.title.isNotEmpty ? channel.title : channel.url,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(l10n.commonDelete),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    try {
      await client.deletePodcastChannel(channel.id);
      if (!mounted) return;
      setState(() {
        _channels = _channels
            .where((c) => c.id != channel.id)
            .toList(growable: false);
        _newest = _newest
            .where((e) => e.channelId != channel.id)
            .toList(growable: false);
        _expandedChannelIds.remove(channel.id);
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscPodcastChannelDeleted)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscPodcastCouldNotDeleteChannel('$e')),
        ),
      );
    }
  }

  Future<void> _downloadEpisode(PodcastEpisode episode) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyEpisodeIds.contains(episode.id)) return;
    setState(() => _busyEpisodeIds.add(episode.id));
    try {
      await client.downloadPodcastEpisode(episode.id);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.miscPodcastDownloadRequested(episode.title),
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscPodcastDownloadRequestFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyEpisodeIds.remove(episode.id));
    }
  }

  Future<void> _deleteEpisode(PodcastEpisode episode) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyEpisodeIds.contains(episode.id)) return;
    setState(() => _busyEpisodeIds.add(episode.id));
    try {
      await client.deletePodcastEpisode(episode.id);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscPodcastEpisodeDeleted(episode.title)),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscPodcastCouldNotDeleteEpisode('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyEpisodeIds.remove(episode.id));
    }
  }

  Future<void> _playEpisode(PodcastEpisode episode) async {
    if (episode.streamId.isEmpty) return;
    await ref.read(playbackControllerProvider).playTrack(episode.track);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final effectiveError =
        _error ?? (_noActiveServer ? l10n.miscNoActiveServerConnected : null);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final hPad = isWide ? AppTokens.spaceXl : AppTokens.spaceMd;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: AppTokens.spaceLg,
        ),
        children: [
          Row(
            children: [
              if (GoRouter.maybeOf(context)?.canPop() ?? false) ...[
                IconButton(
                  tooltip: l10n.commonBack,
                  onPressed: () => context.pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 22),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.podcastsTitle,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.podcastsSubtitle,
                      style: TextStyle(color: c.dim, fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => unawaited(_subscribeDialog()),
                icon: const Icon(LucideIcons.rss, size: 15),
                label: Text(l10n.podcastsSubscribe),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: l10n.podcastsRefreshAll,
                onPressed: _refreshingAll
                    ? null
                    : () => unawaited(_refreshAllServer()),
                icon: _refreshingAll
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.refreshCw, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tab in _PodcastTab.values)
                ChoiceChip(
                  label: Text(
                    tab == _PodcastTab.channels
                        ? '${tab.localizedLabel(l10n)} (${_channels.length})'
                        : '${tab.localizedLabel(l10n)} (${_newest.length})',
                  ),
                  selected: _tab == tab,
                  onSelected: (_) => setState(() => _tab = tab),
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (effectiveError != null)
            NetworkErrorView(
              message: effectiveError,
              onRetry: () => unawaited(_load()),
              onBrowseDownloads: () => context.go('/downloads'),
            )
          else if (_tab == _PodcastTab.channels)
            _buildChannelsTab(context)
          else
            _buildNewestTab(context),
          const SizedBox(height: AppTokens.space2xl),
        ],
      ),
    );
  }

  Widget _buildChannelsTab(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    if (_channels.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: c.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.podcast, size: 36, color: c.dim),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              l10n.podcastsNoSubscriptions,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.miscPodcastNoSubscriptionsHint,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.dim, fontSize: 13),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            FilledButton.icon(
              onPressed: () => unawaited(_subscribeDialog()),
              icon: const Icon(LucideIcons.rss, size: 15),
              label: Text(l10n.miscPodcastSubscribeRssFeed),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < _channels.length; i++) ...[
          if (i > 0) const SizedBox(height: AppTokens.spaceMd),
          _PodcastChannelCard(
            channel: _channels[i],
            expanded: _expandedChannelIds.contains(_channels[i].id),
            busyEpisodeIds: _busyEpisodeIds,
            onToggleExpand: () {
              setState(() {
                final id = _channels[i].id;
                if (!_expandedChannelIds.remove(id)) {
                  _expandedChannelIds.add(id);
                }
              });
            },
            onDeleteChannel: () => unawaited(_deleteChannel(_channels[i])),
            onPlayEpisode: (ep) => unawaited(_playEpisode(ep)),
            onDownloadEpisode: (ep) => unawaited(_downloadEpisode(ep)),
            onDeleteEpisode: (ep) => unawaited(_deleteEpisode(ep)),
          ),
        ],
      ],
    );
  }

  Widget _buildNewestTab(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    if (_newest.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: c.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.podcast, size: 36, color: c.dim),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              l10n.podcastsNoRecentEpisodes,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _newest.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.line),
            _PodcastEpisodeTile(
              episode: _newest[i],
              busy: _busyEpisodeIds.contains(_newest[i].id),
              onPlay: () => unawaited(_playEpisode(_newest[i])),
              onDownload: () => unawaited(_downloadEpisode(_newest[i])),
              onDelete: () => unawaited(_deleteEpisode(_newest[i])),
            ),
          ],
        ],
      ),
    );
  }
}

class _PodcastChannelCard extends StatelessWidget {
  const _PodcastChannelCard({
    required this.channel,
    required this.expanded,
    required this.busyEpisodeIds,
    required this.onToggleExpand,
    required this.onDeleteChannel,
    required this.onPlayEpisode,
    required this.onDownloadEpisode,
    required this.onDeleteEpisode,
  });

  final PodcastChannel channel;
  final bool expanded;
  final Set<String> busyEpisodeIds;
  final VoidCallback onToggleExpand;
  final VoidCallback onDeleteChannel;
  final ValueChanged<PodcastEpisode> onPlayEpisode;
  final ValueChanged<PodcastEpisode> onDownloadEpisode;
  final ValueChanged<PodcastEpisode> onDeleteEpisode;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final coverArt = channel.coverArt.isNotEmpty
        ? channel.coverArt
        : channel.originalImageUrl;

    return Container(
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggleExpand,
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CoverArtView(
                    coverIdOrUrl: coverArt,
                    size: 56,
                    radius: AppTokens.radiusMd,
                    fallbackIcon: LucideIcons.podcast,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                channel.title.isNotEmpty
                                    ? channel.title
                                    : channel.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (channel.status.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              _StatusBadge(status: channel.status),
                            ],
                          ],
                        ),
                        if (channel.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            channel.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.dim, fontSize: 12.5),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          l10n.miscPodcastEpisodeCount(channel.episodes.length),
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: l10n.podcastsDeleteChannel,
                    onPressed: onDeleteChannel,
                    icon: Icon(LucideIcons.trash2, size: 16, color: c.dim),
                  ),
                  IconButton(
                    tooltip: expanded
                        ? l10n.miscPodcastCollapseEpisodes
                        : l10n.miscPodcastShowEpisodes,
                    onPressed: onToggleExpand,
                    icon: Icon(
                      expanded
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 18,
                      color: c.dim,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: c.line),
            if (channel.episodes.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                child: Text(
                  l10n.podcastsNoEpisodes,
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                ),
              )
            else
              for (var i = 0; i < channel.episodes.length; i++) ...[
                if (i > 0) Divider(height: 1, color: c.line),
                _PodcastEpisodeTile(
                  episode: channel.episodes[i],
                  busy: busyEpisodeIds.contains(channel.episodes[i].id),
                  onPlay: () => onPlayEpisode(channel.episodes[i]),
                  onDownload: () => onDownloadEpisode(channel.episodes[i]),
                  onDelete: () => onDeleteEpisode(channel.episodes[i]),
                ),
              ],
          ],
        ],
      ),
    );
  }
}

class _PodcastEpisodeTile extends StatelessWidget {
  const _PodcastEpisodeTile({
    required this.episode,
    required this.busy,
    required this.onPlay,
    required this.onDownload,
    required this.onDelete,
  });

  final PodcastEpisode episode;
  final bool busy;
  final VoidCallback onPlay;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  bool get _canPlay => episode.streamId.isNotEmpty;

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[(local.month - 1).clamp(0, 11)]} ${local.day}, ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final metaParts = <String>[
      if (episode.publishDate != null) _formatDate(episode.publishDate),
      if (episode.duration > 0)
        formatDuration(Duration(seconds: episode.duration)),
    ];
    final statusLower = episode.status.trim().toLowerCase();
    final canDownload =
        !busy && statusLower != 'completed' && statusLower != 'downloading';
    final canDelete =
        !busy && (statusLower == 'completed' || episode.streamId.isNotEmpty);

    return InkWell(
      onTap: _canPlay ? onPlay : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceMd,
          vertical: 11,
        ),
        child: Row(
          children: [
            CoverArtView(
              coverIdOrUrl: episode.coverArt,
              size: CoverSizes.row,
              radius: AppTokens.radiusSm,
              fallbackIcon: LucideIcons.podcast,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    episode.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (episode.status.isNotEmpty)
                        _StatusBadge(status: episode.status),
                      if (metaParts.isNotEmpty)
                        Text(
                          metaParts.join(' · '),
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (busy)
              const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else ...[
              if (_canPlay)
                IconButton(
                  tooltip: l10n.podcastsPlayEpisode,
                  onPressed: onPlay,
                  icon: Icon(
                    Icons.play_arrow_rounded,
                    size: 20,
                    color: c.accent,
                  ),
                ),
              if (canDownload)
                IconButton(
                  tooltip: l10n.podcastsDownloadEpisode,
                  onPressed: onDownload,
                  icon: Icon(LucideIcons.download, size: 16, color: c.dim),
                ),
              if (canDelete)
                IconButton(
                  tooltip: l10n.podcastsDeleteEpisode,
                  onPressed: onDelete,
                  icon: Icon(LucideIcons.trash2, size: 16, color: c.dim),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final lower = status.trim().toLowerCase();
    final Color fg;
    final Color bg;
    final String label;
    switch (lower) {
      case 'completed':
        fg = c.ok;
        bg = c.ok.withValues(alpha: 0.14);
        label = l10n.miscPodcastStatusCompleted;
      case 'downloading':
        fg = c.accent;
        bg = c.accentDim;
        label = l10n.miscPodcastStatusDownloading;
      case 'error':
        fg = c.err;
        bg = c.err.withValues(alpha: 0.14);
        label = l10n.miscPodcastStatusError;
      case 'skipped':
        fg = c.warn;
        bg = c.warn.withValues(alpha: 0.14);
        label = l10n.miscPodcastStatusSkipped;
      default:
        fg = c.dim;
        bg = c.line.withValues(alpha: 0.45);
        label = lower;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SubscribePodcastDialog extends StatefulWidget {
  const _SubscribePodcastDialog();

  @override
  State<_SubscribePodcastDialog> createState() =>
      _SubscribePodcastDialogState();
}

class _SubscribePodcastDialogState extends State<_SubscribePodcastDialog> {
  final TextEditingController _urlCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_urlCtrl.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: context.colors.elevated,
      title: Text(l10n.podcastsSubscribeTitle),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: TextFormField(
              controller: _urlCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.podcastsRssFeedUrl,
                hintText: 'https://example.com/podcast/feed.xml',
              ),
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (trimmed.isEmpty) return l10n.miscFieldRequired;
                final uri = Uri.tryParse(trimmed);
                if (uri == null ||
                    (!uri.isScheme('http') && !uri.isScheme('https'))) {
                  return l10n.miscPodcastInvalidRssUrl;
                }
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.podcastsSubscribe),
        ),
      ],
    );
  }
}
