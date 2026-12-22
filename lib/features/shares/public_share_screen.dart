import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/logging/app_logger.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/web/web_settings.dart';
import '../../l10n/l10n.dart';
import '../detail/detail_screens.dart';
import '../player/player_widgets.dart';
import '../upload/upload_sheet.dart';

typedef PublicShareLoader = Future<ShareInfo> Function(
  String baseUrl,
  String shareId, {
  String? password,
});

/// Renders a shared playlist, album, or track inside Kikite's app shell.
///
/// Works without an authenticated server account using public `/rest/getShare.view`,
/// `/rest/shareStream.view`, `/rest/publicCover.view`, and `/rest/shareLyrics.view`.
class PublicShareScreen extends ConsumerStatefulWidget {
  const PublicShareScreen({
    super.key,
    required this.shareId,
    this.kindHint,
    this.initialPassword,
    this.serverUrl,
    this.shareLoader,
    this.shareHttpClient,
    this.showOpenInAppPrompt,
    this.onOpenInApp,
  });

  final String shareId;
  final String? kindHint;
  final String? initialPassword;
  final String? serverUrl;
  final PublicShareLoader? shareLoader;
  final http.Client? shareHttpClient;
  final bool? showOpenInAppPrompt;
  final ValueChanged<String>? onOpenInApp;

  @override
  ConsumerState<PublicShareScreen> createState() => _PublicShareScreenState();
}

class _PublicShareScreenState extends ConsumerState<PublicShareScreen> {
  final TextEditingController _passCtrl = TextEditingController();
  late final PublicShareSessionNotifier _shareSessionNotifier;
  late final PlaybackController _playbackController;
  bool _hasPublishedSession = false;
  bool _loading = true;
  bool _needsPassword = false;
  bool _wrongPassword = false;
  bool _appPromptDismissed = false;
  bool _missingServerUrl = false;
  String? _errorMessage;
  ShareInfo? _share;
  String _activePassword = '';
  String _lastCoverKey = '';
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _shareSessionNotifier = ref.read(publicShareSessionProvider.notifier);
    _playbackController = ref.read(playbackControllerProvider);
    _activePassword = (widget.initialPassword ?? '').trim();
    if (_activePassword.isNotEmpty) {
      _passCtrl.text = _activePassword;
    }
    unawaited(_loadShare());
  }

  @override
  void didUpdateWidget(covariant PublicShareScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shareId != widget.shareId ||
        oldWidget.serverUrl != widget.serverUrl ||
        oldWidget.initialPassword != widget.initialPassword) {
      _activePassword = (widget.initialPassword ?? '').trim();
      if (_activePassword.isNotEmpty) {
        _passCtrl.text = _activePassword;
      }
      _lastCoverKey = '';
      unawaited(_loadShare());
    }
  }

  @override
  void dispose() {
    _loadSeq++;
    _passCtrl.dispose();
    if (_hasPublishedSession) {
      final shareTrackIds =
          _share?.entries.map((t) => t.id).toSet() ?? const <String>{};
      final queueHasShareTrack =
          shareTrackIds.isNotEmpty &&
          _playbackController.state.queue.items.any(
            (item) => shareTrackIds.contains(item.track.id),
          );
      if (!queueHasShareTrack) {
        final notifier = _shareSessionNotifier;
        final shareId = widget.shareId;
        Future.microtask(() {
          try {
            notifier.clearSessionIfMatches(shareId);
          } catch (_) {
            // Ignore if ProviderContainer was already disposed.
          }
        });
      }
    }
    super.dispose();
  }

  String _resolveBaseUrl() {
    final webSettings = ref.read(webSettingsProvider);
    if (!webSettings.serverLock) {
      final explicit = (widget.serverUrl ?? '').trim();
      if (explicit.isNotEmpty) {
        final parsed = Uri.tryParse(explicit);
        if (parsed != null &&
            (parsed.scheme == 'http' || parsed.scheme == 'https') &&
            parsed.host.isNotEmpty &&
            parsed.userInfo.isEmpty) {
          return explicit;
        }
      }
    }
    final active = ref.read(activeServerProvider)?.baseUrl.trim() ?? '';
    if (active.isNotEmpty) return active;
    final webUrl = webSettings.effectiveServerUrl.trim();
    if (webUrl.isNotEmpty) return webUrl;
    if (kIsWeb) return Uri.base.origin;
    return '';
  }

  Future<void> _loadShare({String? passwordOverride}) async {
    final seq = ++_loadSeq;
    final pass = (passwordOverride ?? _activePassword).trim();
    final baseUrl = _resolveBaseUrl();
    setState(() {
      _loading = true;
      _missingServerUrl = false;
      _errorMessage = null;
      if (passwordOverride != null) {
        _wrongPassword = false;
      }
    });

    if (baseUrl.isEmpty) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loading = false;
        _missingServerUrl = true;
      });
      return;
    }

    try {
      final loader = widget.shareLoader ?? SubsonicClient.fetchPublicShare;
      final share = await loader(
        baseUrl,
        widget.shareId,
        password: pass.isEmpty ? null : pass,
      );
      if (!mounted || seq != _loadSeq) return;
      _activePassword = pass;
      _shareSessionNotifier.setSession(
            PublicShareSession(
              shareId: widget.shareId,
              baseUrl: baseUrl,
              password: pass,
              trackIds: {for (final t in share.entries) t.id},
            ),
          );
      _hasPublishedSession = true;
      setState(() {
        _loading = false;
        _needsPassword = false;
        _wrongPassword = false;
        _errorMessage = null;
        _share = share;
      });
    } on SubsonicException catch (e) {
      if (!mounted || seq != _loadSeq) return;
      if (e.code == 10) {
        setState(() {
          _loading = false;
          _needsPassword = true;
          _wrongPassword = pass.isNotEmpty;
          _errorMessage = null;
          _share = null;
        });
      } else {
        setState(() {
          _loading = false;
          _needsPassword = false;
          _errorMessage = e.message;
          _share = null;
        });
      }
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loading = false;
        _errorMessage = AppLogger.redactText(e.toString());
        _share = null;
      });
    }
  }

  void _syncHeroCover(String coverIdOrUrl) {
    if (coverIdOrUrl.isEmpty || _lastCoverKey == coverIdOrUrl) return;
    _lastCoverKey = coverIdOrUrl;
    syncDetailAmbience(
      ref,
      ref.read(activeServerProvider),
      coverIdOrUrl,
      () => mounted,
      cacheScope: 'share::${widget.shareId}',
      context: context,
    );
  }

  String _formatExpiry(String raw, AppLocalizations l10n) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return l10n.miscExpiresDate('$y-$m-$d');
  }

  String _shareAttribution(ShareInfo share, AppLocalizations l10n) {
    final parts = <String>[
      if (share.username.trim().isNotEmpty)
        l10n.miscSharedBy(share.username.trim()),
      if (share.expires.trim().isNotEmpty)
        _formatExpiry(share.expires.trim(), l10n),
    ].where((p) => p.isNotEmpty).toList();
    return parts.join(' · ');
  }

  String _buildOpenInAppUri() {
    final baseUrl = _resolveBaseUrl();
    // Intentionally omit share passwords from the kikite:// handoff URI so
    // secrets are not exposed to OS URI handlers or system intent logs.
    final qp = <String, String>{
      if (baseUrl.isNotEmpty) 'server': baseUrl,
      if ((widget.kindHint ?? '').trim().isNotEmpty)
        'kind': widget.kindHint!.trim(),
    };
    return Uri(
      scheme: 'kikite',
      host: 'share',
      pathSegments: [widget.shareId],
      queryParameters: qp.isEmpty ? null : qp,
    ).toString();
  }

  @override
  Widget build(BuildContext context) {
    final showBanner =
        (widget.showOpenInAppPrompt ?? kIsWeb) && !_appPromptDismissed;

    Widget wrapWithBanner(Widget body) {
      if (!showBanner) return body;
      return Column(
        children: [
          _OpenInAppBanner(
            onOpen: () {
              final uri = _buildOpenInAppUri();
              if (widget.onOpenInApp != null) {
                widget.onOpenInApp!(uri);
              } else {
                openExternalUrl(uri);
              }
            },
            onDismiss: () => setState(() => _appPromptDismissed = true),
          ),
          Expanded(child: body),
        ],
      );
    }

    if (_loading) {
      return wrapWithBanner(const Center(child: CircularProgressIndicator()));
    }
    if (_needsPassword) {
      return wrapWithBanner(
        _SharePasswordGate(
          controller: _passCtrl,
          wrongPassword: _wrongPassword,
          onUnlock: () => unawaited(_loadShare(passwordOverride: _passCtrl.text)),
          onSignIn: () => context.go('/onboarding'),
        ),
      );
    }
    final l10n = context.l10n;
    final share = _share;
    if (_missingServerUrl || _errorMessage != null || share == null) {
      return wrapWithBanner(
        _ShareErrorState(
          message: _missingServerUrl
              ? l10n.miscShareNoServerUrl
              : (_errorMessage ?? l10n.miscShareLoadFailed),
          onRetry: () => unawaited(_loadShare()),
          onSignIn: () => context.go('/onboarding'),
        ),
      );
    }
    if (share.entries.isEmpty) {
      return wrapWithBanner(
        _ShareErrorState(
          message: l10n.miscShareNoPlayableTracks,
          onRetry: () => unawaited(_loadShare()),
          onSignIn: () => context.go('/onboarding'),
        ),
      );
    }

    final heroCover = share.entries
        .map(trackCoverId)
        .firstWhere((c) => c.isNotEmpty, orElse: () => '');
    _syncHeroCover(heroCover);

    final kind = inferShareKind(share, kindHint: widget.kindHint);
    final activeSrv = ref.watch(activeServerProvider);
    final supportsUpload =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;
    final shareBaseUrl = _resolveBaseUrl();
    final isDifferentServer =
        activeSrv != null &&
        shareBaseUrl.isNotEmpty &&
        normalizeServerUrl(activeSrv.baseUrl) !=
            normalizeServerUrl(shareBaseUrl);
    final uploadTargetName =
        (isDifferentServer && supportsUpload) ? activeSrv.name : null;
    final onUploadToServer = (isDifferentServer && supportsUpload)
        ? () => unawaited(
            showShareUploadDialog(
              context,
              ref,
              share: share,
              kind: kind,
              shareBaseUrl: shareBaseUrl,
              sharePassword: _activePassword,
              httpClient: widget.shareHttpClient,
            ),
          )
        : null;

    final attribution = _shareAttribution(share, l10n);
    return wrapWithBanner(switch (kind) {
      ShareKind.track => _SharedTrackView(
          share: share,
          track: share.entries.first,
          attribution: attribution,
          uploadTargetName: uploadTargetName,
          onUploadToServer: onUploadToServer,
        ),
      ShareKind.album => _SharedAlbumView(
          share: share,
          attribution: attribution,
          uploadTargetName: uploadTargetName,
          onUploadToServer: onUploadToServer,
        ),
      ShareKind.playlist => _SharedPlaylistView(
          share: share,
          heroCover: heroCover,
          attribution: attribution,
          uploadTargetName: uploadTargetName,
          onUploadToServer: onUploadToServer,
        ),
    });
  }
}

class _OpenInAppBanner extends StatelessWidget {
  const _OpenInAppBanner({required this.onOpen, required this.onDismiss});

  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppTokens.spaceMd,
        AppTokens.spaceSm,
        AppTokens.spaceMd,
        0,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.elevated.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.accentLine.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const KikiteLogo(size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.miscOpenInKikite,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                Text(
                  l10n.miscPlayInInstalledApp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.dim),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onOpen,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(l10n.miscOpenApp, style: const TextStyle(fontSize: 12.5)),
          ),
          IconButton(
            tooltip: l10n.miscDismiss,
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(LucideIcons.x, size: 15, color: c.dim),
          ),
        ],
      ),
    );
  }
}

class _SharePasswordGate extends StatelessWidget {
  const _SharePasswordGate({
    required this.controller,
    required this.wrongPassword,
    required this.onUnlock,
    required this.onSignIn,
  });

  final TextEditingController controller;
  final bool wrongPassword;
  final VoidCallback onUnlock;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Card(
          margin: const EdgeInsets.all(AppTokens.spaceLg),
          color: c.elevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            side: BorderSide(color: c.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceXl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(LucideIcons.lock, size: 32, color: c.accent),
                const SizedBox(height: AppTokens.spaceMd),
                Text(
                  l10n.miscProtectedShare,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  wrongPassword
                      ? l10n.miscIncorrectPasswordRetry
                      : l10n.miscEnterSharePassword,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: wrongPassword ? c.err : c.dim,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                TextField(
                  controller: controller,
                  obscureText: true,
                  autofocus: true,
                  onSubmitted: (_) => onUnlock(),
                  decoration: InputDecoration(
                    labelText: l10n.miscSharePassword,
                    prefixIcon: const Icon(LucideIcons.keyRound, size: 17),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                FilledButton(
                  onPressed: onUnlock,
                  child: Text(l10n.miscUnlock),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                TextButton(
                  onPressed: onSignIn,
                  child: Text(l10n.miscSignInToServerGeneric),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareErrorState extends StatelessWidget {
  const _ShareErrorState({
    required this.message,
    required this.onRetry,
    required this.onSignIn,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.link2Off, size: 36, color: c.dim),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                l10n.miscShareUnavailable,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: TextStyle(color: c.dim, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTokens.spaceLg),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(LucideIcons.refreshCw, size: 15),
                    label: Text(l10n.commonRetry),
                  ),
                  OutlinedButton(
                    onPressed: onSignIn,
                    child: Text(l10n.onboardingSignIn),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SharedPlaylistView extends ConsumerWidget {
  const _SharedPlaylistView({
    required this.share,
    required this.heroCover,
    required this.attribution,
    this.uploadTargetName,
    this.onUploadToServer,
  });

  final ShareInfo share;
  final String heroCover;
  final String attribution;
  final String? uploadTargetName;
  final VoidCallback? onUploadToServer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final entries = share.entries;
    final totalSecs = entries.fold<int>(0, (acc, t) => acc + t.duration);
    final durLabel = formatTotalDuration(totalSecs);
    final title = share.description.trim().isNotEmpty
        ? share.description.trim()
        : l10n.miscSharedPlaylist;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isWide ? AppTokens.spaceXl : AppTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CoverArtView(
                coverIdOrUrl: heroCover,
                size: isWide ? 160 : 104,
                radius: AppTokens.radiusLg,
                fallbackIcon: LucideIcons.listMusic,
              ),
              SizedBox(width: isWide ? AppTokens.spaceXl : AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: isWide
                          ? Theme.of(context).textTheme.headlineMedium
                          : Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        l10n.miscTracksCountRaw(entries.length),
                        if (durLabel.isNotEmpty) durLabel,
                        if (attribution.isNotEmpty) attribution,
                      ].join(' · '),
                      style: TextStyle(color: c.faint, fontSize: 12),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ActionPills(
                          onPlay: () => ref
                              .read(playbackControllerProvider)
                              .playTracks(entries, startIndex: 0),
                          onShuffle: () => ref
                              .read(playbackControllerProvider)
                              .playTracks(
                                entries,
                                shuffle: true,
                                pickRandomStart: true,
                              ),
                        ),
                        if (uploadTargetName != null && onUploadToServer != null)
                          _UploadToServerButton(
                            serverName: uploadTargetName!,
                            onPressed: onUploadToServer!,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceXl),
          const TrackTableHeader(),
          for (var i = 0; i < entries.length; i++)
            buildPlayableTrackRow(
              context: context,
              ref: ref,
              track: entries[i],
              trackList: entries,
              listIndex: i,
              displayIndex: i + 1,
              showCover: true,
              includeAlbumAction: false,
            ),
        ],
      ),
    );
  }
}

class _SharedAlbumView extends ConsumerWidget {
  const _SharedAlbumView({
    required this.share,
    required this.attribution,
    this.uploadTargetName,
    this.onUploadToServer,
  });

  final ShareInfo share;
  final String attribution;
  final String? uploadTargetName;
  final VoidCallback? onUploadToServer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final entries = share.entries;
    final first = entries.first;
    final coverId = entries
        .map(trackCoverId)
        .firstWhere((id) => id.isNotEmpty, orElse: () => '');

    final albumTitle = first.album.trim().isNotEmpty
        ? first.album.trim()
        : (share.description.trim().isNotEmpty
              ? share.description.trim()
              : l10n.miscSharedAlbum);
    final artistName = first.formattedArtist.trim();
    final totalSecs = entries.fold<int>(0, (acc, t) => acc + t.duration);
    final durLabel = formatTotalDuration(totalSecs);
    final metaParts = <String>[
      if (first.year > 0) '${first.year}',
      if (first.genre.trim().isNotEmpty) first.genre.trim(),
      l10n.miscTracksCountRaw(entries.length),
      if (durLabel.isNotEmpty) durLabel,
    ];

    final discs = <int>{
      for (final t in entries)
        if (t.discNumber > 0) t.discNumber,
    };
    final multiDisc = discs.length > 1;

    final trackWidgets = <Widget>[const TrackTableHeader()];
    int? lastDisc;
    for (var i = 0; i < entries.length; i++) {
      final t = entries[i];
      if (multiDisc && t.discNumber > 0 && t.discNumber != lastDisc) {
        lastDisc = t.discNumber;
        trackWidgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceMd,
              AppTokens.spaceMd,
              AppTokens.spaceMd,
              4,
            ),
            child: Text(
              l10n.miscDiscNumberUpper(t.discNumber),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        );
      }
      trackWidgets.add(
        buildPlayableTrackRow(
          context: context,
          ref: ref,
          track: t,
          trackList: entries,
          listIndex: i,
          displayIndex: t.track > 0 ? t.track : i + 1,
          showCover: false,
          includeAlbumAction: false,
        ),
      );
    }

    void onPlay() =>
        ref.read(playbackControllerProvider).playTracks(entries, startIndex: 0);
    void onShuffle() => ref.read(playbackControllerProvider).playTracks(
      entries,
      shuffle: true,
      pickRandomStart: true,
    );

    if (isWide) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: (width * 0.23).clamp(236.0, 296.0),
              child: Column(
                children: [
                  CoverArtView(
                    coverIdOrUrl: coverId,
                    size: (width * 0.16).clamp(172.0, 224.0),
                    radius: AppTokens.radiusLg,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  Text(
                    albumTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (artistName.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      artistName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (metaParts.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      metaParts.join(' · '),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                  if (attribution.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      attribution,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.faint, fontSize: 11.5),
                    ),
                  ],
                  const SizedBox(height: AppTokens.spaceMd),
                  ActionPills(
                    centered: true,
                    onPlay: onPlay,
                    onShuffle: onShuffle,
                  ),
                  if (uploadTargetName != null && onUploadToServer != null) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    _UploadToServerButton(
                      serverName: uploadTargetName!,
                      onPressed: onUploadToServer!,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppTokens.spaceXl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: trackWidgets,
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: CoverArtView(
              coverIdOrUrl: coverId,
              size: 196,
              radius: AppTokens.radiusLg,
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            albumTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          if (artistName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              artistName,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.accent,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (metaParts.isNotEmpty || attribution.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [...metaParts, if (attribution.isNotEmpty) attribution].join(' · '),
              textAlign: TextAlign.center,
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          ActionPills(
            centered: true,
            onPlay: onPlay,
            onShuffle: onShuffle,
          ),
          if (uploadTargetName != null && onUploadToServer != null) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Center(
              child: _UploadToServerButton(
                serverName: uploadTargetName!,
                onPressed: onUploadToServer!,
              ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceLg),
          ...trackWidgets,
        ],
      ),
    );
  }
}

class _SharedTrackView extends ConsumerStatefulWidget {
  const _SharedTrackView({
    required this.share,
    required this.track,
    required this.attribution,
    this.uploadTargetName,
    this.onUploadToServer,
  });

  final ShareInfo share;
  final Track track;
  final String attribution;
  final String? uploadTargetName;
  final VoidCallback? onUploadToServer;

  @override
  ConsumerState<_SharedTrackView> createState() => _SharedTrackViewState();
}

class _SharedTrackViewState extends ConsumerState<_SharedTrackView> {
  Future<void> _playAndExpand({bool expand = false}) async {
    AppHaptics.light();
    final ctrl = ref.read(playbackControllerProvider);
    final pb = ref.read(playbackProvider);
    if (pb.currentTrack?.id != widget.track.id) {
      await ctrl.playTracks([widget.track], startIndex: 0);
    } else if (!pb.playing) {
      await ctrl.togglePlayPause();
    } else if (!expand) {
      await ctrl.togglePlayPause();
    }
    if (!mounted) return;
    if (expand) {
      ref.read(playerSurfaceProvider.notifier).openExpanded();
    }
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final attribution = widget.attribution;
    final uploadTargetName = widget.uploadTargetName;
    final onUploadToServer = widget.onUploadToServer;
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final isActive = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id == track.id),
    );
    final isPlaying = isActive &&
        ref.watch(playbackProvider.select((s) => s.playing));
    final artistLine = [
      if (track.formattedArtist.trim().isNotEmpty) track.formattedArtist.trim(),
      if (track.album.trim().isNotEmpty) track.album.trim(),
    ].join(' · ');
    final metaLine = [
      if (track.year > 0) '${track.year}',
      if (track.genre.trim().isNotEmpty) track.genre.trim(),
      if (track.duration > 0) track.formattedDuration,
      if (track.suffix.trim().isNotEmpty) track.suffix.trim().toUpperCase(),
      if (track.bitRate > 0) '${track.bitRate} kbps',
    ].join(' · ');

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isWide ? AppTokens.spaceXl : AppTokens.spaceLg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 28,
                      spreadRadius: -2,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: CoverArtView(
                  coverIdOrUrl: trackCoverId(track),
                  size: isWide ? 248 : 204,
                  radius: AppTokens.radiusXl,
                  fallbackIcon: LucideIcons.music,
                ),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              Text(
                track.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (artistLine.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  artistLine,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (metaLine.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  metaLine,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                ),
              ],
              if (attribution.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  attribution,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.faint, fontSize: 11.5),
                ),
              ],
              const SizedBox(height: AppTokens.spaceLg),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: () => unawaited(_playAndExpand()),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                      ),
                      icon: Icon(
                        isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 21,
                      ),
                      label: Text(
                        isPlaying
                            ? context.l10n.commonPause
                            : context.l10n.commonPlay,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => unawaited(_playAndExpand(expand: true)),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: c.elevated.withValues(alpha: 0.72),
                        foregroundColor: c.text,
                        side: BorderSide(color: c.text.withValues(alpha: 0.16)),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      icon: const Icon(LucideIcons.maximize2, size: 16),
                      label: Text(context.l10n.miscFullPlayer),
                    ),
                  ),
                  if (uploadTargetName != null && onUploadToServer != null)
                    _UploadToServerButton(
                      serverName: uploadTargetName,
                      height: 44,
                      onPressed: onUploadToServer,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UploadToServerButton extends StatelessWidget {
  const _UploadToServerButton({
    required this.serverName,
    required this.onPressed,
    this.height = 42,
  });

  final String serverName;
  final VoidCallback onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: height,
      child: OutlinedButton.icon(
        onPressed: () {
          AppHaptics.light();
          onPressed();
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: c.elevated.withValues(alpha: 0.72),
          foregroundColor: c.text,
          side: BorderSide(color: c.text.withValues(alpha: 0.16)),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          minimumSize: Size(0, height),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: const Icon(LucideIcons.uploadCloud, size: 16),
        label: Text(context.l10n.miscUploadToServer(serverName)),
      ),
    );
  }
}
