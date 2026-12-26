import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/star_rating.dart';
import 'player_widgets.dart';

/// Opens the Track Info, Audio Specifications & Credits / Liner Notes sheet.
Future<void> showTrackInfoSheet(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  VoidCallback? onNavigateAway,
}) async {
  final c = context.colors;
  final isCompact =
      MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax;

  if (isCompact) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: _TrackInfoBody(
            initialTrack: track,
            onNavigateAway: onNavigateAway,
          ),
        ),
      ),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: c.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
          child: _TrackInfoBody(
            initialTrack: track,
            onNavigateAway: onNavigateAway,
          ),
        ),
      ),
    );
  }
}

class _TrackInfoBody extends ConsumerStatefulWidget {
  const _TrackInfoBody({
    required this.initialTrack,
    this.onNavigateAway,
  });

  final Track initialTrack;
  final VoidCallback? onNavigateAway;

  @override
  ConsumerState<_TrackInfoBody> createState() => _TrackInfoBodyState();
}

class _TrackInfoBodyState extends ConsumerState<_TrackInfoBody> {
  late Track _track = widget.initialTrack;
  bool _hydrating = false;
  int? _ratingOverride;
  bool? _starredOverride;

  @override
  void initState() {
    super.initState();
    unawaited(_hydrateTrack());
  }

  Future<void> _hydrateTrack() async {
    final activeSrv = ref.read(activeServerProvider);
    final publicShare = ref.read(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, _track.id);
    if (!hasAccount || _track.id.startsWith('fed:')) return;

    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() => _hydrating = true);
    try {
      final fresh = await client.getSong(_track.id);
      if (!mounted) return;
      setState(() {
        _track = fresh;
        _hydrating = false;
      });
    } catch (_) {
      if (mounted) setState(() => _hydrating = false);
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _formatSampleRate(int hz) {
    final khz = hz / 1000.0;
    final formatted = khz == khz.roundToDouble()
        ? khz.toInt().toString()
        : khz.toStringAsFixed(1);
    return '$formatted kHz';
  }

  String _formatChannels(AppLocalizations l10n, int count) => switch (count) {
    1 => l10n.plrChannelsMono,
    2 => l10n.plrChannelsStereo,
    _ => l10n.plrChannelsMultichannel(count),
  };

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  String _roleLabel(AppLocalizations l10n, String role) {
    if (role.trim().isEmpty) return l10n.plrCreditContributor;
    final clean = role.trim().replaceAll('_', ' ');
    return clean[0].toUpperCase() + clean.substring(1);
  }

  void _copyValue(String label, String value) {
    unawaited(Clipboard.setData(ClipboardData(text: value)));
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(context.l10n.plrCopiedValue(label)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, _track.id);
    final t = _track;
    final currentRating = _ratingOverride ?? t.userRating ?? 0;
    final currentStarred = _starredOverride ?? isTrackStarred(ref, t);

    // Group contributors by role
    final groupedContributors = <String, List<TrackContributor>>{};
    for (final contrib in t.contributors) {
      final key = _roleLabel(l10n, contrib.role);
      groupedContributors.putIfAbsent(key, () => []).add(contrib);
    }

    final formatBits = <String>[
      if (t.suffix.isNotEmpty) t.suffix.toUpperCase(),
      if (t.contentType.isNotEmpty) t.contentType,
    ];
    final resolutionParts = <String>[
      if (t.bitDepth != null && t.bitDepth! > 0) l10n.plrBitDepth(t.bitDepth!),
      if (t.samplingRate != null && t.samplingRate! > 0)
        _formatSampleRate(t.samplingRate!),
    ];
    final effectiveGenres = t.genres.isNotEmpty
        ? t.genres
        : (t.genre.isNotEmpty ? [t.genre] : const <String>[]);
    final trackDiscLabel = [
      if (t.track > 0) l10n.plrTrackNumber(t.track),
      if (t.discNumber > 0) l10n.plrDiscNumber(t.discNumber),
    ].join(' · ');

    final hasCredits =
        groupedContributors.isNotEmpty ||
        (t.displayComposer?.isNotEmpty ?? false) ||
        t.works.isNotEmpty ||
        t.movements.isNotEmpty ||
        t.groupings.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceSm,
            AppTokens.spaceSm,
          ),
          child: Row(
            children: [
              Icon(LucideIcons.info, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.trackInfoTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_hydrating)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: c.line),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header: artwork + title/artist/album + rating + favorite
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CoverArtView(
                      coverIdOrUrl: trackCoverId(t),
                      size: 72,
                      radius: AppTokens.radiusMd,
                    ),
                    const SizedBox(width: AppTokens.spaceMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (t.isExplicit) ...[
                                const SizedBox(width: 6),
                                const ExplicitBadge(),
                              ],
                            ],
                          ),
                          if (t.formattedArtist.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            GestureDetector(
                              onTap: (hasAccount &&
                                      t.navigableArtists
                                          .any((a) => a.id.isNotEmpty))
                                  ? () => unawaited(
                                        navigateToArtistOrPick(
                                          context,
                                          t.navigableArtists,
                                          onBeforeNavigate: () {
                                            if (Navigator.of(context)
                                                .canPop()) {
                                              Navigator.of(context).pop();
                                            }
                                            widget.onNavigateAway?.call();
                                          },
                                        ),
                                      )
                                  : null,
                              child: Text(
                                t.formattedArtist,
                                style: TextStyle(
                                  color: c.accent,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (t.album.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            GestureDetector(
                              onTap: (hasAccount && t.albumId.isNotEmpty)
                                  ? () {
                                      final router = GoRouter.of(context);
                                      Navigator.of(context).pop();
                                      widget.onNavigateAway?.call();
                                      unawaited(
                                        router.push(
                                          '/album/${Uri.encodeComponent(t.albumId)}',
                                        ),
                                      );
                                    }
                                  : null,
                              child: Text(
                                t.album,
                                style: TextStyle(color: c.dim, fontSize: 12.5),
                              ),
                            ),
                          ],
                          if (hasAccount) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: StarRatingBar(
                                      rating: currentRating,
                                      size: 20,
                                      showClearButton: true,
                                      onChanged: (next) async {
                                        final prev = currentRating;
                                        setState(() => _ratingOverride = next);
                                        final ok = await submitItemRating(
                                          context,
                                          ref,
                                          itemId: t.id,
                                          rating: next,
                                          isTrack: true,
                                          albumId: t.albumId.isNotEmpty
                                              ? t.albumId
                                              : null,
                                          artistId: t.artistId.isNotEmpty
                                              ? t.artistId
                                              : null,
                                          showToast: false,
                                        );
                                        if (!ok && mounted) {
                                          setState(
                                            () => _ratingOverride = prev,
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: currentStarred
                                      ? l10n.plrRemoveFavorite
                                      : l10n.plrFavoriteTrack,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    final prev = currentStarred;
                                    setState(() => _starredOverride = !prev);
                                    final res = await toggleTrackStar(
                                      context,
                                      ref,
                                      t,
                                      currentStarred: prev,
                                    );
                                    if (res == null && mounted) {
                                      setState(() => _starredOverride = prev);
                                    }
                                  },
                                  icon: Icon(
                                    currentStarred
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 20,
                                    color: currentStarred ? c.accent : c.dim,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppTokens.spaceLg),
                _SectionTitle(
                  icon: LucideIcons.audioWaveform,
                  title: l10n.trackInfoAudioSpecs,
                ),
                const SizedBox(height: AppTokens.spaceXs),
                _InfoCard(
                  children: [
                    if (formatBits.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoFormat,
                        value: formatBits.join(' · '),
                      ),
                    if (t.bitRate > 0)
                      _InfoRow(
                        label: l10n.trackInfoBitrate,
                        value: '${t.bitRate} kbps',
                      ),
                    if (resolutionParts.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoResolution,
                        value: resolutionParts.join(' / '),
                      ),
                    if (t.channelCount != null && t.channelCount! > 0)
                      _InfoRow(
                        label: l10n.trackInfoChannels,
                        value: _formatChannels(l10n, t.channelCount!),
                      ),
                    if (t.duration > 0)
                      _InfoRow(
                        label: l10n.trackInfoDuration,
                        value: t.formattedDuration,
                      ),
                    if (t.size > 0)
                      _InfoRow(
                        label: l10n.trackInfoFileSize,
                        value: _formatFileSize(t.size),
                      ),
                    if (t.replayGain.trackGain != null)
                      _InfoRow(
                        label: l10n.trackInfoReplayGainTrack,
                        value: t.replayGain.trackPeak != null
                            ? l10n.plrReplayGainWithPeak(
                                t.replayGain.trackGain!.toStringAsFixed(2),
                                t.replayGain.trackPeak!.toStringAsFixed(4),
                              )
                            : '${t.replayGain.trackGain!.toStringAsFixed(2)} dB',
                      ),
                    if (t.replayGain.albumGain != null)
                      _InfoRow(
                        label: l10n.trackInfoReplayGainAlbum,
                        value: t.replayGain.albumPeak != null
                            ? l10n.plrReplayGainWithPeak(
                                t.replayGain.albumGain!.toStringAsFixed(2),
                                t.replayGain.albumPeak!.toStringAsFixed(4),
                              )
                            : '${t.replayGain.albumGain!.toStringAsFixed(2)} dB',
                      ),
                    if (t.path != null && t.path!.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoFilePath,
                        value: t.path!,
                        selectable: true,
                        onCopy: () =>
                            _copyValue(l10n.plrFilePathLower, t.path!),
                      ),
                  ],
                ),

                const SizedBox(height: AppTokens.spaceLg),
                _SectionTitle(
                  icon: LucideIcons.tag,
                  title: l10n.trackInfoMetadata,
                ),
                const SizedBox(height: AppTokens.spaceXs),
                _InfoCard(
                  children: [
                    if (trackDiscLabel.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoTrackDisc,
                        value: trackDiscLabel,
                      ),
                    if (t.year > 0)
                      _InfoRow(
                        label: l10n.trackInfoYear,
                        value: t.year.toString(),
                      ),
                    if (effectiveGenres.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoGenres,
                        value: effectiveGenres.join(', '),
                      ),
                    if (t.moods.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoMoods,
                        value: t.moods.join(', '),
                      ),
                    if (t.bpm != null && t.bpm! > 0)
                      _InfoRow(label: l10n.trackInfoBpm, value: '${t.bpm}'),
                    if (t.isrc.isNotEmpty)
                      _InfoRow(
                        label: 'ISRC',
                        value: t.isrc.join(', '),
                        selectable: true,
                        onCopy: () => _copyValue('ISRC', t.isrc.join(', ')),
                      ),
                    if (t.musicBrainzId != null && t.musicBrainzId!.isNotEmpty)
                      _InfoRow(
                        label: l10n.plrTrackInfoMusicBrainzId,
                        value: t.musicBrainzId!,
                        selectable: true,
                        onCopy: () => _copyValue(
                          l10n.plrTrackInfoMusicBrainzId,
                          t.musicBrainzId!,
                        ),
                      ),
                    if (t.averageRating != null && t.averageRating! > 0)
                      _InfoRow(
                        label: l10n.trackInfoAverageRating,
                        value: '${t.averageRating!.toStringAsFixed(1)} / 5',
                      ),
                    _InfoRow(
                      label: l10n.trackInfoPlayCount,
                      value: '${t.playCount}',
                    ),
                    if (t.played != null)
                      _InfoRow(
                        label: l10n.trackInfoLastPlayed,
                        value: _formatDate(t.played!),
                      ),
                    if (t.comment != null && t.comment!.isNotEmpty)
                      _InfoRow(
                        label: l10n.trackInfoComment,
                        value: t.comment!,
                        selectable: true,
                      ),
                  ],
                ),

                if (hasCredits) ...[
                  const SizedBox(height: AppTokens.spaceLg),
                  _SectionTitle(
                    icon: LucideIcons.users,
                    title: l10n.trackInfoCredits,
                  ),
                  const SizedBox(height: AppTokens.spaceXs),
                  _InfoCard(
                    children: [
                      if (t.displayComposer != null &&
                          t.displayComposer!.isNotEmpty)
                        _InfoRow(
                          label: l10n.trackInfoComposer,
                          value: t.displayComposer!,
                        ),
                      for (final entry in groupedContributors.entries)
                        _ContributorsRow(
                          role: entry.key,
                          contributors: entry.value,
                          canNavigate: hasAccount,
                          onArtistTap: (artistId) {
                            final router = GoRouter.of(context);
                            Navigator.of(context).pop();
                            widget.onNavigateAway?.call();
                            unawaited(
                              router.push(
                                '/artist/${Uri.encodeComponent(artistId)}',
                              ),
                            );
                          },
                        ),
                      if (t.works.isNotEmpty)
                        _InfoRow(
                          label: l10n.plrTrackInfoWorks,
                          value: t.works.join(', '),
                        ),
                      if (t.movements.isNotEmpty)
                        _InfoRow(
                          label: l10n.plrTrackInfoMovements,
                          value: t.movements.join(', '),
                        ),
                      if (t.groupings.isNotEmpty)
                        _InfoRow(
                          label: l10n.plrTrackInfoGroupings,
                          value: t.groupings.join(', '),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(icon, size: 15, color: c.accent),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            color: c.text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (children.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: c.line),
        ),
        child: Text(
          context.l10n.trackInfoNoDetails,
          style: TextStyle(color: c.dim, fontSize: 12.5),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.selectable = false,
    this.onCopy,
  });

  final String label;
  final String value;
  final bool selectable;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
        vertical: 9,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: TextStyle(
                color: c.dim,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: selectable
                ? SelectableText(
                    value,
                    style: TextStyle(color: c.text, fontSize: 12.5),
                  )
                : Text(
                    value,
                    style: TextStyle(color: c.text, fontSize: 12.5),
                  ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: context.l10n.plrCopyValueTooltip(label),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: Icon(LucideIcons.copy, size: 13.5, color: c.dim),
            ),
        ],
      ),
    );
  }
}

class _ContributorsRow extends StatelessWidget {
  const _ContributorsRow({
    required this.role,
    required this.contributors,
    required this.canNavigate,
    required this.onArtistTap,
  });

  final String role;
  final List<TrackContributor> contributors;
  final bool canNavigate;
  final ValueChanged<String> onArtistTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
        vertical: 9,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              role,
              style: TextStyle(
                color: c.dim,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < contributors.length; i++)
                  Builder(
                    builder: (_) {
                      final item = contributors[i];
                      final suffix = item.subRole.isNotEmpty
                          ? ' (${item.subRole})'
                          : '';
                      final label = '${item.artistName}$suffix';
                      final comma = i < contributors.length - 1 ? ',' : '';
                      if (canNavigate && item.artistId.isNotEmpty) {
                        return InkWell(
                          borderRadius: BorderRadius.circular(4),
                          onTap: () => onArtistTap(item.artistId),
                          child: Text(
                            '$label$comma',
                            style: TextStyle(
                              color: c.accent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              decoration: TextDecoration.underline,
                              decorationColor: c.accent.withValues(alpha: 0.45),
                            ),
                          ),
                        );
                      }
                      return Text(
                        '$label$comma',
                        style: TextStyle(color: c.text, fontSize: 12.5),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
