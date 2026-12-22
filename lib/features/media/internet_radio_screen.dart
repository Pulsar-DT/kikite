import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';

/// Internet Radio screen (`/radio`) backed by `getInternetRadioStations.view`
/// and Subsonic CRUD endpoints.
class InternetRadioScreen extends ConsumerStatefulWidget {
  const InternetRadioScreen({super.key});

  @override
  ConsumerState<InternetRadioScreen> createState() =>
      _InternetRadioScreenState();
}

class _InternetRadioScreenState extends ConsumerState<InternetRadioScreen> {
  List<InternetRadioStation> _stations = const [];
  bool _loading = true;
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
      final list = await client.getInternetRadioStations();
      if (!mounted) return;
      setState(() {
        _stations = list;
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

  Future<void> _showStationDialog({InternetRadioStation? existing}) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    final result = await showDialog<({String name, String streamUrl, String homepageUrl})>(
      context: context,
      builder: (_) => _StationEditorDialog(existing: existing),
    );
    if (result == null) return;
    final name = result.name;
    final streamUrl = result.streamUrl;
    final homepageUrl = result.homepageUrl;

    try {
      if (existing == null) {
        await client.createInternetRadioStation(
          name: name,
          streamUrl: streamUrl,
          homepageUrl: homepageUrl.isNotEmpty ? homepageUrl : null,
        );
      } else {
        await client.updateInternetRadioStation(
          id: existing.id,
          name: name,
          streamUrl: streamUrl,
          homepageUrl: homepageUrl,
        );
      }
      if (!mounted) return;
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? l10n.miscRadioAddedStation(name)
                : l10n.miscRadioUpdatedStation(name),
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscRadioCouldNotSaveStation('$e')),
        ),
      );
    }
  }

  Future<void> _deleteStation(InternetRadioStation station) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final l10n = dialogCtx.l10n;
        return AlertDialog(
          backgroundColor: dialogCtx.colors.elevated,
          title: Text(l10n.radioDeleteStation),
          content: Text(l10n.miscRadioDeleteConfirmBody(station.name)),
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
      await client.deleteInternetRadioStation(station.id);
      if (!mounted) return;
      setState(() {
        _stations = _stations
            .where((s) => s.id != station.id)
            .toList(growable: false);
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscRadioDeletedStation(station.name))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.miscRadioCouldNotDeleteStation('$e')),
        ),
      );
    }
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
    final activeTrackId = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id),
    );
    final isPlaying = ref.watch(playbackProvider.select((s) => s.playing));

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
                      l10n.radioTitle,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.radioSubtitle,
                      style: TextStyle(color: c.dim, fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => unawaited(_showStationDialog()),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text(l10n.radioAddStation),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: l10n.radioRefreshStations,
                onPressed: _loading ? null : () => unawaited(_load()),
                icon: const Icon(LucideIcons.refreshCw, size: 18),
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
          else if (_stations.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppTokens.spaceXl),
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: c.line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.radio, size: 36, color: c.dim),
                  const SizedBox(height: AppTokens.spaceMd),
                  Text(
                    l10n.radioNoStations,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.radioNoStationsHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  FilledButton.icon(
                    onPressed: () => unawaited(_showStationDialog()),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: Text(l10n.radioAddStation),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: c.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < _stations.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: c.line),
                    _RadioStationTile(
                      station: _stations[i],
                      isCurrent: activeTrackId == 'radio:${_stations[i].id}',
                      isPlaying:
                          activeTrackId == 'radio:${_stations[i].id}' &&
                          isPlaying,
                      onPlay: () => unawaited(
                        ref
                            .read(playbackControllerProvider)
                            .playInternetRadioStation(_stations[i]),
                      ),
                      onEdit: () =>
                          unawaited(_showStationDialog(existing: _stations[i])),
                      onDelete: () => unawaited(_deleteStation(_stations[i])),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppTokens.space2xl),
        ],
      ),
    );
  }
}

class _RadioStationTile extends StatelessWidget {
  const _RadioStationTile({
    required this.station,
    required this.isCurrent,
    required this.isPlaying,
    required this.onPlay,
    required this.onEdit,
    required this.onDelete,
  });

  final InternetRadioStation station;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return InkWell(
      onTap: onPlay,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceMd,
          vertical: 12,
        ),
        child: Row(
          children: [
            if (station.coverArt.isNotEmpty)
              CoverArtView(
                coverIdOrUrl: station.coverArt,
                size: CoverSizes.row + 4,
                radius: AppTokens.radiusSm,
                fallbackIcon: LucideIcons.radio,
              )
            else
              Container(
                width: CoverSizes.row + 4,
                height: CoverSizes.row + 4,
                decoration: BoxDecoration(
                  color: isCurrent ? c.accentDim : c.card,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: isCurrent ? c.accentLine : c.line,
                  ),
                ),
                child: Icon(
                  LucideIcons.radio,
                  size: 20,
                  color: isCurrent ? c.accent : c.dim,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          station.name.isNotEmpty
                              ? station.name
                              : station.streamUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isCurrent ? c.accent : c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (isPlaying) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.accentDim,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            l10n.radioLiveBadge,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: c.accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    station.streamUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                  if (station.homePageUrl.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      station.homePageUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.accent.withValues(alpha: 0.8),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: l10n.radioPlayStation,
              onPressed: onPlay,
              icon: Icon(
                Icons.play_arrow_rounded,
                size: 20,
                color: c.accent,
              ),
            ),
            IconButton(
              tooltip: l10n.radioEditStation,
              onPressed: onEdit,
              icon: Icon(LucideIcons.pencil, size: 15, color: c.dim),
            ),
            IconButton(
              tooltip: l10n.miscRadioDeleteStationTooltip,
              onPressed: onDelete,
              icon: Icon(LucideIcons.trash2, size: 15, color: c.dim),
            ),
          ],
        ),
      ),
    );
  }
}

class _StationEditorDialog extends StatefulWidget {
  const _StationEditorDialog({this.existing});

  final InternetRadioStation? existing;

  @override
  State<_StationEditorDialog> createState() => _StationEditorDialogState();
}

class _StationEditorDialogState extends State<_StationEditorDialog> {
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _streamCtrl = TextEditingController(
    text: widget.existing?.streamUrl ?? '',
  );
  late final TextEditingController _homeCtrl = TextEditingController(
    text: widget.existing?.homePageUrl ?? '',
  );
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _streamCtrl.dispose();
    _homeCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop((
        name: _nameCtrl.text.trim(),
        streamUrl: _streamCtrl.text.trim(),
        homepageUrl: _homeCtrl.text.trim(),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(
        widget.existing == null
            ? l10n.miscRadioAddStationTitle
            : l10n.miscRadioEditStationTitle,
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.radioStationName,
                    hintText: l10n.miscRadioStationNameHint,
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.miscFieldRequired
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _streamCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.radioStreamUrl,
                    hintText: 'https://ice1.somafm.com/groovesalad-128-mp3',
                  ),
                  validator: (v) {
                    final trimmed = v?.trim() ?? '';
                    if (trimmed.isEmpty) return l10n.miscFieldRequired;
                    final uri = Uri.tryParse(trimmed);
                    if (uri == null ||
                        (!uri.isScheme('http') && !uri.isScheme('https'))) {
                      return l10n.miscRadioInvalidStreamUrl;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _homeCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.radioHomepageUrl,
                    hintText: 'https://somafm.com',
                  ),
                  onFieldSubmitted: (_) => _submit(),
                ),
              ],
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
          child: Text(
            widget.existing == null ? l10n.commonAdd : l10n.commonSave,
          ),
        ),
      ],
    );
  }
}
