import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../audio/playback_controller.dart';
import '../audio/queue_engine.dart';
import '../cache/cover_disk_cache.dart';
import '../routing/deep_link.dart';
import '../sessions/shared_session_controller.dart';
import 'desktop_media_controls.dart';
import 'discord_cover_resolver.dart';
import 'discord_rpc_service.dart';
import 'kikite_ipc_server.dart';
import 'linux_sni_tray.dart';
import 'mpris_service.dart';
import 'wake_lock_service.dart';
import 'window_controls.dart';

/// Coordinates desktop OS integrations across playback and settings updates.
class DesktopIntegrationCoordinator {
  DesktopIntegrationCoordinator({
    required this.controller,
    required this.getActiveServer,
    this.getSubsonicClient,
    this.getLocalCoverPath,
    this.getTrackLyrics,
    this.onRaiseRequested,
    this.onToggleWindowRequested,
    this.onToggleFavoriteRequested,
    this.onQuitRequested,
    this.onVolumeSaved,
    this.onOpenUriRequested,
    this.coverDiskCache,
    this.getAppLocale,
    AppLocalizations? l10n,
    DesktopMediaControls? mediaControls,
    LinuxMprisService? mpris,
    LinuxSniTrayService? linuxSniTray,
    KikiteIpcServer? ipcServer,
    DesktopWakeLockService? wakeLock,
    DiscordRpcService? discordRpc,
    DiscordCoverResolver? coverResolver,
    bool enabled = true,
    this.enableIpcServer = true,
  }) : _wakeLock = wakeLock ?? DesktopWakeLockService(),
       _discordRpc = discordRpc ?? DiscordRpcService(),
       _coverResolver = coverResolver ?? DiscordCoverResolver(),
       _l10nOverride = l10n,
       _linuxSniTrayOverride = linuxSniTray,
       _ipcServerOverride = ipcServer,
       _enabled = enabled && !kIsWeb && _isDesktopPlatform {
    _mediaControls =
        mediaControls ?? mpris ?? _createDefaultMediaControls(_buildMprisHandlers());
  }

  static DesktopMediaControls _createDefaultMediaControls(
    MprisCommandHandlers handlers,
  ) {
    if (!kIsWeb && (Platform.isMacOS || Platform.isWindows)) {
      return ChannelDesktopMediaControls(handlers: handlers);
    }
    return LinuxMprisService(handlers: handlers);
  }

  final PlaybackController controller;
  final ServerConfig? Function() getActiveServer;
  final SubsonicClient? Function()? getSubsonicClient;
  final String? Function(Track track)? getLocalCoverPath;
  final Future<List<StructuredLyrics>> Function(String trackId)? getTrackLyrics;
  final Future<void> Function()? onRaiseRequested;
  final Future<void> Function()? onToggleWindowRequested;
  final Future<void> Function()? onToggleFavoriteRequested;
  final Future<void> Function()? onQuitRequested;
  final Future<void> Function(double volume01)? onVolumeSaved;
  final Future<void> Function(String uri)? onOpenUriRequested;
  final CoverDiskCache? coverDiskCache;
  final String? Function()? getAppLocale;

  late final DesktopMediaControls _mediaControls;
  final AppLocalizations? _l10nOverride;
  final LinuxSniTrayService? _linuxSniTrayOverride;
  LinuxSniTrayService? _linuxSniTray;
  final KikiteIpcServer? _ipcServerOverride;
  KikiteIpcServer? _ipcServer;
  final bool enableIpcServer;
  final DesktopWakeLockService _wakeLock;
  final DiscordRpcService _discordRpc;
  final DiscordCoverResolver _coverResolver;
  final bool _enabled;

  // ignore: cancel_subscriptions - cancelled cleanly in dispose()
  StreamSubscription<PlaybackState>? _playbackSub;
  // ignore: cancel_subscriptions - cancelled cleanly in dispose()
  StreamSubscription<bool>? _visibilitySub;
  bool _wakeLockEnabled = false;
  bool _minimizeToTray = false;
  bool _windowVisible = true;
  DiscordRpcConfig _discordConfig = const DiscordRpcConfig();
  DiscordSessionInfo? _discordSession;
  Duration _lastPosition = Duration.zero;
  int _lastPositionUpdatedAtMs = DateTime.now().millisecondsSinceEpoch;
  String? _lastTrackId;
  bool _lastPlaying = false;
  bool _lastStarred = false;
  double? _lastVolume;
  double? _lastPlaybackSpeed;
  bool? _lastShuffled;
  Object? _lastRepeatMode;
  Duration? _lastDuration;
  String? _cachedArtServerId;
  String? _cachedArtTrackId;
  String? _cachedArtUrl;
  String? _resolvingMprisArtKey;
  String? _lastResolvedTrackKey;
  String? _lastResolvedArtUrl;
  String? _resolvingTrackKey;
  String? _lastTrayNowPlaying;
  bool? _lastTrayHasTrack;
  bool? _lastTrayPlaying;
  bool? _lastTrayStarred;
  String? _lastTrayLocaleName;
  String? _appLocale;
  bool _disposed = false;
  DateTime _lastDiscordTick = DateTime.fromMillisecondsSinceEpoch(0);

  /// Bound TCP port of the desktop IPC server, or `null` if not running.
  int? get ipcBoundPort => _ipcServer?.boundPort;

  static bool get _isDesktopPlatform {
    if (kIsWeb) return false;
    return Platform.isLinux || Platform.isWindows || Platform.isMacOS;
  }

  /// Starts listening to playback changes and exports desktop OS media controls.
  Future<void> start() async {
    if (!_enabled || _disposed || _playbackSub != null) return;
    await _mediaControls.start();
    if (_disposed || _playbackSub != null) return;
    if (!kIsWeb && Platform.isLinux) {
      _visibilitySub = DesktopWindow.onVisibilityChanged.listen((visible) {
        _windowVisible = visible;
        unawaited(_syncTrayState(controller.state, force: true));
      });
    }
    _playbackSub = controller.stream.listen(_onPlaybackState);
    _onPlaybackState(controller.state, forceDiscord: true);
    if (enableIpcServer && !kIsWeb && _isDesktopPlatform) {
      _ipcServer =
          _ipcServerOverride ??
          KikiteIpcServer(
            stateProvider: _ipcState,
            controller: _IpcController(
              controller,
              onVolumeSaved: onVolumeSaved,
              onToggleFavoriteRequested: onToggleFavoriteRequested,
              onRaiseRequested: onRaiseRequested,
              onToggleWindowRequested: () async {
                if (onToggleWindowRequested != null) {
                  await onToggleWindowRequested!();
                } else {
                  _windowVisible = await DesktopWindow.toggleVisibility();
                  await _syncTrayState(controller.state, force: true);
                }
              },
            ),
            lyricsResolver: _resolveLyricsForIpc,
            coverResolver: _resolveCoverForIpc,
            searchResolver: _resolveSearchForIpc,
          );
      await _ipcServer!.start();
    }
    if (_minimizeToTray) {
      await _syncLinuxSniTray();
    }
  }

  /// Applies updated user preferences from Settings.
  Future<void> applySettings({
    required bool wakeLockEnabled,
    required DiscordRpcConfig discordConfig,
    bool? minimizeToTray,
    String? appLocale,
  }) async {
    final discordChanged = _discordConfig != discordConfig;
    final trayChanged =
        minimizeToTray != null && _minimizeToTray != minimizeToTray;
    final localeChanged = appLocale != null && _appLocale != appLocale;
    _wakeLockEnabled = wakeLockEnabled;
    _discordConfig = discordConfig;
    if (minimizeToTray != null) {
      _minimizeToTray = minimizeToTray;
    }
    if (appLocale != null) {
      _appLocale = appLocale;
    }
    if (!_enabled || _disposed) return;

    final state = controller.state;
    await _wakeLock.setActive(wakeLockEnabled && state.playing);
    if (discordChanged) {
      await _syncDiscord(state, force: true);
    }
    if (trayChanged) {
      await _syncLinuxSniTray();
      await _syncTrayState(state, force: true);
    } else if (localeChanged) {
      await _syncTrayState(state, force: true);
    }
  }

  /// Updates the active app display locale code (`null` for System default)
  /// and refreshes localized desktop tray labels.
  Future<void> updateAppLocale(String? appLocale) async {
    if (_appLocale == appLocale) return;
    _appLocale = appLocale;
    if (!_enabled || _disposed) return;
    await _syncTrayState(controller.state, force: true);
  }

  AppLocalizations _resolveL10n() {
    final explicit = _l10nOverride;
    if (explicit != null) return explicit;
    final code = getAppLocale?.call() ?? _appLocale;
    final locale =
        parseAppLocaleCode(code) ??
        resolveKikiteLocale(
          PlatformDispatcher.instance.locales,
          AppLocalizations.supportedLocales,
        );
    return lookupAppLocalizations(locale);
  }

  LinuxSniTrayService _ensureLinuxSniTray() {
    return _linuxSniTray ??=
        _linuxSniTrayOverride ??
        LinuxSniTrayService(
          l10n: _resolveL10n(),
          handlers: LinuxSniTrayHandlers(
            onPlayPause: () => controller.togglePlayPause(),
            onPrevious: () => controller.previous(),
            onNext: () => controller.next(),
            onToggleFavorite: () async {
              await onToggleFavoriteRequested?.call();
            },
            onToggleWindow: () async {
              if (onToggleWindowRequested != null) {
                await onToggleWindowRequested!();
              } else {
                _windowVisible = await DesktopWindow.toggleVisibility();
                await _syncTrayState(controller.state, force: true);
              }
            },
            onQuit: () async {
              await onQuitRequested?.call();
            },
          ),
        );
  }

  Future<void> _syncLinuxSniTray() async {
    if (!_enabled || _disposed || kIsWeb || !Platform.isLinux) return;
    if (_minimizeToTray) {
      final sni = _ensureLinuxSniTray();
      final started = await sni.start();
      if (_disposed) return;
      if (started) {
        // Suppress GTK GtkStatusIcon so Wayland / SNI hosts do not show a broken
        // or duplicate X11 status icon while keeping close-to-tray active.
        await DesktopWindow.setNativeTrayIconSuppressed(true);
        await _syncTrayState(controller.state, force: true);
      } else {
        await DesktopWindow.setNativeTrayIconSuppressed(false);
      }
    } else {
      await _linuxSniTray?.stop();
      await DesktopWindow.setNativeTrayIconSuppressed(false);
    }
  }

  static String formatNowPlayingLabel(Track? track, {AppLocalizations? l10n}) {
    final fallback = l10n?.coreATrayNotPlaying ?? 'Not Playing';
    if (track == null) return fallback;
    final title = track.title.trim();
    final artist = track.formattedArtist.trim().isNotEmpty
        ? track.formattedArtist.trim()
        : track.artist.trim();
    if (title.isNotEmpty && artist.isNotEmpty) {
      return '$title — $artist';
    }
    return title.isNotEmpty ? title : fallback;
  }

  Future<void> _syncTrayState(PlaybackState state, {bool force = false}) async {
    if (!_enabled || _disposed) return;
    final l10n = _resolveL10n();
    final track = state.currentTrack;
    final hasTrack = track != null;
    final nowPlaying = formatNowPlayingLabel(track, l10n: l10n);
    final playing = state.playing;
    final isStarred = track != null && track.starred.isNotEmpty;

    final changed =
        force ||
        nowPlaying != _lastTrayNowPlaying ||
        hasTrack != _lastTrayHasTrack ||
        playing != _lastTrayPlaying ||
        isStarred != _lastTrayStarred ||
        l10n.localeName != _lastTrayLocaleName;
    if (!changed) return;

    _lastTrayNowPlaying = nowPlaying;
    _lastTrayHasTrack = hasTrack;
    _lastTrayPlaying = playing;
    _lastTrayStarred = isStarred;
    _lastTrayLocaleName = l10n.localeName;

    final sni = _linuxSniTray;
    if (sni != null && sni.isRunning) {
      await sni.updateLabels(LinuxSniTrayLabels.fromL10n(l10n));
      await sni.updateState(
        LinuxSniTrayState(
          nowPlaying: nowPlaying,
          hasTrack: hasTrack,
          playing: playing,
          isStarred: isStarred,
          canStar: onToggleFavoriteRequested != null,
          windowVisible: _windowVisible,
        ),
      );
    }
    await DesktopWindow.updateTrayState(
      nowPlaying: nowPlaying,
      hasTrack: hasTrack,
      playing: playing,
      isStarred: isStarred,
    );
  }

  /// Derives Discord Rich Presence session info from the active listening session.
  static DiscordSessionInfo? buildDiscordSessionInfo(
    SharedSessionState state,
    ServerConfig? activeServer,
  ) {
    final s = state.session;
    if (s == null) return null;
    final count = s.totalListenerCount;
    final isShareableSolo =
        s.showInDiscordRpc && s.allowOthers && s.joinCode.isNotEmpty;
    if (count <= 1 && !s.isFederated && !isShareableSolo) return null;
    String? inviteUrl;
    if (s.allowOthers && s.joinCode.isNotEmpty) {
      final rawBase = (s.isFederated && s.remoteServer.isNotEmpty)
          ? s.remoteServer
          : (!s.isFederated && s.publicUrl.trim().isNotEmpty)
          ? s.publicUrl
          : (activeServer?.baseUrl ?? '');
      final base = normalizeServerUrl(rawBase);
      if (base.startsWith('https://')) {
        inviteUrl = '$base/session/${Uri.encodeComponent(s.joinCode)}';
      }
    }
    return DiscordSessionInfo(
      sessionId: s.id,
      listenerCount: count,
      isFederated: s.isFederated,
      showInDiscordRpc: s.showInDiscordRpc,
      inviteUrl: inviteUrl,
      remoteServerHost: s.remoteServerHost,
    );
  }

  /// Updates the active listening session info and refreshes Discord Rich Presence.
  Future<void> updateSession(DiscordSessionInfo? session) async {
    if (_discordSession == session) return;
    _discordSession = session;
    if (!_enabled || _disposed) return;
    _ipcServer?.broadcastState(_ipcState());
    await _syncDiscord(controller.state, force: true);
  }

  MprisCommandHandlers _buildMprisHandlers() {
    return MprisCommandHandlers(
      onPlay: () async {
        if (!controller.state.playing &&
            controller.state.currentTrack != null) {
          await controller.togglePlayPause();
        }
      },
      onPause: () async {
        if (controller.state.playing) {
          await controller.togglePlayPause();
        }
      },
      onPlayPause: () => controller.togglePlayPause(),
      onStop: () async {
        if (controller.state.playing) {
          await controller.togglePlayPause();
        }
        await controller.seek(Duration.zero);
      },
      onNext: () => controller.next(),
      onPrevious: () => controller.previous(),
      onSeekBy: (offset) async {
        final target = controller.state.position + offset;
        final dur = controller.state.duration;
        final clamped = target < Duration.zero
            ? Duration.zero
            : (dur > Duration.zero && target > dur ? dur : target);
        await controller.seek(clamped);
      },
      onSetPosition: (pos) => controller.seek(pos),
      onSetVolume: (vol) async {
        await controller.setVolume(vol);
        await onVolumeSaved?.call(vol);
      },
      onSetShuffle: (shuffled) async {
        if (controller.state.queue.shuffled != shuffled) {
          await controller.toggleShuffle();
        }
      },
      onSetLoopStatus: (mode) async {
        var guard = 0;
        while (controller.state.queue.repeatMode != mode && guard++ < 4) {
          await controller.cycleRepeatMode();
        }
      },
      onSetRate: (rate) => controller.setPlaybackSpeed(rate),
      onToggleFavorite: onToggleFavoriteRequested,
      onRaise: onRaiseRequested,
      onQuit: onQuitRequested,
      onOpenUri: handleOpenUri,
    );
  }

  /// Handles an inbound MPRIS `OpenUri` handoff URI.
  Future<void> handleOpenUri(String uri) async {
    final action = parseDeepLinkString(uri);
    if (action is PlayTrackDeepLink) {
      final client = getSubsonicClient?.call();
      if (client != null) {
        try {
          final track = await client.getSong(action.trackId);
          await controller.playTrack(track, autoPlay: action.autoPlay);
          if (action.positionMs != null && action.positionMs! > 0) {
            await controller.seek(Duration(milliseconds: action.positionMs!));
          }
        } catch (_) {
          // Ignore malformed or unreachable track handoffs from D-Bus callers.
        }
        return;
      }
    }
    if (action != null && onOpenUriRequested != null) {
      await onOpenUriRequested!(uri);
    }
  }

  void _onPlaybackState(
    PlaybackState state, {
    bool forceDiscord = false,
  }) {
    if (!_enabled || _disposed) return;

    final track = state.currentTrack;
    final trackChanged = track?.id != _lastTrackId;
    final playingChanged = state.playing != _lastPlaying;
    final starred = track != null && track.starred.isNotEmpty;
    final starredChanged = starred != _lastStarred;
    final volumeChanged = state.volume != _lastVolume;
    final speedChanged = state.playbackSpeed != _lastPlaybackSpeed;
    final shuffleChanged = state.queue.shuffled != _lastShuffled;
    final repeatChanged = state.queue.repeatMode != _lastRepeatMode;
    final durationChanged = state.duration != _lastDuration;
    final positionChanged = state.position != _lastPosition;
    final jumped = (state.position - _lastPosition).abs() >
        const Duration(seconds: 2);

    if (forceDiscord || positionChanged || playingChanged || trackChanged) {
      _lastPositionUpdatedAtMs = DateTime.now().millisecondsSinceEpoch;
    }

    _lastTrackId = track?.id;
    _lastPlaying = state.playing;
    _lastStarred = starred;
    _lastPosition = state.position;
    _lastVolume = state.volume;
    _lastPlaybackSpeed = state.playbackSpeed;
    _lastShuffled = state.queue.shuffled;
    _lastRepeatMode = state.queue.repeatMode;
    _lastDuration = state.duration;

    final artUrl = _resolveArtUrl(track);
    final mprisChanged =
        forceDiscord ||
        trackChanged ||
        playingChanged ||
        starredChanged ||
        volumeChanged ||
        speedChanged ||
        shuffleChanged ||
        repeatChanged ||
        durationChanged ||
        jumped;
    if (mprisChanged) {
      _ipcServer?.broadcastState(_ipcState());
      unawaited(
        _mediaControls.updateSnapshot(
          MprisPlayerSnapshot(
            track: track,
            playing: state.playing,
            position: state.position,
            duration: state.duration,
            volume: state.volume,
            playbackSpeed: state.playbackSpeed,
            shuffled: state.queue.shuffled,
            repeatMode: state.queue.repeatMode,
            artUrl: artUrl,
          ),
          seeked: jumped || trackChanged,
        ),
      );
    }

    if (forceDiscord || trackChanged || playingChanged || starredChanged) {
      unawaited(_syncTrayState(state, force: forceDiscord));
    }

    if (playingChanged || forceDiscord) {
      unawaited(_wakeLock.setActive(_wakeLockEnabled && state.playing));
    }

    if (forceDiscord || trackChanged || playingChanged || jumped) {
      unawaited(_syncDiscord(state, force: true, artUrl: artUrl));
    } else if (_discordConfig.enabled) {
      final now = DateTime.now();
      if (now.difference(_lastDiscordTick) >= const Duration(seconds: 15)) {
        unawaited(_syncDiscord(state, force: false, artUrl: artUrl));
      }
    }
  }

  Future<void> _syncDiscord(
    PlaybackState state, {
    required bool force,
    String? artUrl,
  }) async {
    if (!force && !_discordConfig.enabled) return;
    _lastDiscordTick = DateTime.now();
    final track = state.currentTrack;
    final priority = _discordConfig.imagePriority;
    final server = getActiveServer();
    final trackKey = track == null
        ? null
        : '${priority.id}|${server?.id ?? ''}|${track.id}';

    String? resolvedArt;
    if (_discordConfig.enabled && track != null) {
      if (priority == DiscordImagePriority.none) {
        _lastResolvedTrackKey = trackKey;
        _lastResolvedArtUrl = null;
      } else if (_lastResolvedTrackKey == trackKey) {
        resolvedArt = _lastResolvedArtUrl;
      } else if (trackKey != null && _resolvingTrackKey != trackKey) {
        _resolvingTrackKey = trackKey;
        unawaited(
          _resolveAndPushDiscordArt(
            track: track,
            trackKey: trackKey,
            priority: priority,
            server: server,
          ),
        );
      }
    }
    if (_disposed) return;
    final current = controller.state;
    await _discordRpc.update(
      config: _discordConfig,
      track: current.currentTrack,
      playing: current.playing,
      position: current.position,
      duration: current.duration,
      artUrl: resolvedArt,
      session: _discordSession,
    );
  }

  Future<void> _resolveAndPushDiscordArt({
    required Track track,
    required String trackKey,
    required DiscordImagePriority priority,
    required ServerConfig? server,
  }) async {
    String? resolvedArt;
    try {
      resolvedArt = await _coverResolver.resolveCoverUrl(
        track: track,
        priority: priority,
        server: server,
        client: getSubsonicClient?.call(),
      );
    } finally {
      if (_resolvingTrackKey == trackKey) {
        _resolvingTrackKey = null;
      }
    }
    if (_disposed || !_discordConfig.enabled) return;
    final current = controller.state;
    if (current.currentTrack?.id != track.id) return;
    if (_discordConfig.imagePriority != priority) return;
    if (getActiveServer()?.id != server?.id) return;

    _lastResolvedTrackKey = trackKey;
    _lastResolvedArtUrl = resolvedArt;

    if (resolvedArt != null) {
      await _discordRpc.update(
        config: _discordConfig,
        track: current.currentTrack,
        playing: current.playing,
        position: current.position,
        duration: current.duration,
        artUrl: resolvedArt,
        session: _discordSession,
      );
    }
  }

  /// Cover art size bucket shared with player UI and queue prefetching.
  static const int mprisCoverSizeBucket = 640;

  String? _resolveLocalDownloadCoverUrl(Track track) {
    final localPath = getLocalCoverPath?.call(track)?.trim();
    if (localPath == null || localPath.isEmpty) return null;
    try {
      if (File(localPath).existsSync()) {
        return Uri.file(localPath).toString();
      }
    } catch (_) {}
    return null;
  }

  String? _resolveArtUrl(Track? track) {
    if (track == null) {
      _cachedArtServerId = null;
      _cachedArtTrackId = null;
      _cachedArtUrl = null;
      _resolvingMprisArtKey = null;
      return null;
    }
    final srv = getActiveServer();
    final serverId = srv?.id ?? '';
    if (_cachedArtServerId == serverId &&
        _cachedArtTrackId == track.id &&
        _cachedArtUrl != null) {
      final cachedUrl = _cachedArtUrl!;
      if (cachedUrl.startsWith('file://')) {
        return cachedUrl;
      }
      final localPath = coverDiskCache?.getCachedPathSync(
        cachedUrl,
        mprisCoverSizeBucket,
      );
      if (localPath != null) {
        final fileUrl = Uri.file(localPath).toString();
        _cachedArtUrl = fileUrl;
        return fileUrl;
      }
      final downloadFileUrl = _resolveLocalDownloadCoverUrl(track);
      if (downloadFileUrl != null) {
        _cachedArtUrl = downloadFileUrl;
        return downloadFileUrl;
      }
      return cachedUrl;
    }

    // Prefer downloaded local cover art immediately when present (works offline
    // and avoids unnecessary authenticated HTTP requests over D-Bus/SMTC).
    final downloadFileUrl = _resolveLocalDownloadCoverUrl(track);
    if (downloadFileUrl != null) {
      _cachedArtServerId = serverId;
      _cachedArtTrackId = track.id;
      _cachedArtUrl = downloadFileUrl;
      return downloadFileUrl;
    }

    if (srv == null || track.coverArt.isEmpty) {
      _cachedArtServerId = null;
      _cachedArtTrackId = null;
      _cachedArtUrl = null;
      _resolvingMprisArtKey = null;
      return null;
    }

    final uri = buildCoverArtUri(
      srv,
      track.coverArt,
      size: mprisCoverSizeBucket,
    );
    if (uri == null) {
      _cachedArtServerId = null;
      _cachedArtTrackId = null;
      _cachedArtUrl = null;
      return null;
    }

    final cache = coverDiskCache;
    if (cache != null) {
      final localPath = cache.getCachedPathSync(
        uri.toString(),
        mprisCoverSizeBucket,
      );
      if (localPath != null) {
        final fileUrl = Uri.file(localPath).toString();
        _cachedArtServerId = srv.id;
        _cachedArtTrackId = track.id;
        _cachedArtUrl = fileUrl;
        return fileUrl;
      }
      if (cache.isSupported) {
        final artKey = '${srv.id}|${track.id}';
        if (_resolvingMprisArtKey != artKey) {
          _resolvingMprisArtKey = artKey;
          unawaited(
            _fetchAndPushMprisArt(
              track: track,
              serverId: srv.id,
              artKey: artKey,
              uri: uri,
            ),
          );
        }
      }
    }

    final resolved = uri.toString();
    _cachedArtServerId = srv.id;
    _cachedArtTrackId = track.id;
    _cachedArtUrl = resolved;
    return resolved;
  }

  Future<void> _fetchAndPushMprisArt({
    required Track track,
    required String serverId,
    required String artKey,
    required Uri uri,
  }) async {
    String? localPath;
    try {
      localPath = await coverDiskCache?.getOrFetch(uri, mprisCoverSizeBucket);
    } catch (_) {
      localPath = null;
    } finally {
      if (_resolvingMprisArtKey == artKey) {
        _resolvingMprisArtKey = null;
      }
    }
    if (_disposed || localPath == null) return;
    final current = controller.state;
    if (current.currentTrack?.id != track.id) return;
    if (getActiveServer()?.id != serverId) return;

    final fileUrl = Uri.file(localPath).toString();
    _cachedArtServerId = serverId;
    _cachedArtTrackId = track.id;
    _cachedArtUrl = fileUrl;
    _ipcServer?.broadcastState(_ipcState());

    await _mediaControls.updateSnapshot(
      MprisPlayerSnapshot(
        track: current.currentTrack,
        playing: current.playing,
        position: current.position,
        duration: current.duration,
        volume: current.volume,
        playbackSpeed: current.playbackSpeed,
        shuffled: current.queue.shuffled,
        repeatMode: current.queue.repeatMode,
        artUrl: fileUrl,
      ),
      seeked: false,
    );
  }

  /// Shuts down all desktop integrations cleanly.
  Future<void> dispose() async {
    _disposed = true;
    await _playbackSub?.cancel();
    _playbackSub = null;
    await _visibilitySub?.cancel();
    _visibilitySub = null;
    await _linuxSniTray?.dispose();
    _linuxSniTray = null;
    await _ipcServer?.dispose();
    _ipcServer = null;
    await _mediaControls.dispose();
    await _wakeLock.dispose();
    await _discordRpc.dispose();
    _coverResolver.dispose();
  }

  String? _ipcCoverPath(Track? track) {
    if (track == null) return null;
    final dlPath = getLocalCoverPath?.call(track);
    if (dlPath != null && dlPath.isNotEmpty) {
      try {
        if (File(dlPath).existsSync()) return dlPath;
      } catch (_) {}
    }
    final cached = _cachedArtUrl;
    if (_cachedArtTrackId == track.id &&
        cached != null &&
        cached.startsWith('file://')) {
      try {
        final path = Uri.parse(cached).toFilePath();
        if (File(path).existsSync()) return path;
      } catch (_) {}
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _resolveLyricsForIpc(
    String trackId,
  ) async {
    try {
      List<StructuredLyrics> items;
      if (getTrackLyrics != null) {
        items = await getTrackLyrics!(trackId);
      } else {
        final client = getSubsonicClient?.call();
        if (client == null) return const [];
        items = await client.getLyricsBySongId(trackId);
      }
      return [for (final item in items) item.toJson()];
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _resolveSearchForIpc(String query) async {
    try {
      final client = getSubsonicClient?.call();
      if (client == null) return const [];
      final result = await client.search3(query, songCount: 20);
      return [
        for (final track in result.songs.take(20))
          {
            'id': track.id,
            'title': track.title,
            'artist': track.artist,
            'album': track.album,
            'coverArt': track.coverArt,
          },
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<KikiteIpcCover?> _resolveCoverForIpc(String? requestedTrackId) async {
    final state = controller.state;
    Track? track;
    if (requestedTrackId == null ||
        requestedTrackId.isEmpty ||
        requestedTrackId == state.currentTrack?.id) {
      track = state.currentTrack;
    } else {
      for (final item in state.queue.items) {
        if (item.track.id == requestedTrackId) {
          track = item.track;
          break;
        }
      }
    }
    if (track == null) return null;

    var localPath = _ipcCoverPath(track);
    if (localPath == null && track.coverArt.isNotEmpty) {
      final srv = getActiveServer();
      final cache = coverDiskCache;
      if (srv != null && cache != null) {
        final uri = buildCoverArtUri(
          srv,
          track.coverArt,
          size: mprisCoverSizeBucket,
        );
        if (uri != null) {
          localPath = cache.getCachedPathSync(
            uri.toString(),
            mprisCoverSizeBucket,
          );
          if (localPath == null && cache.isSupported) {
            try {
              localPath = await cache.getOrFetch(uri, mprisCoverSizeBucket);
            } catch (_) {
              localPath = null;
            }
          }
        }
      }
    }
    if (localPath == null || localPath.isEmpty) return null;

    try {
      final file = File(localPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return KikiteIpcCover(
        bytes: bytes,
        contentType: _sniffImageMimeType(bytes, localPath),
      );
    } catch (_) {
      return null;
    }
  }

  static String _sniffImageMimeType(List<int> bytes, String path) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return 'image/gif';
    }
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Map<String, dynamic> _ipcState() {
    final state = controller.state;
    final track = state.currentTrack;
    final starred = track != null && track.starred.isNotEmpty;
    final coverPath = _ipcCoverPath(track);
    return {
      'protocolVersion': KikiteIpcServer.protocolVersion,
      'playing': state.playing,
      'positionMs': state.position.inMilliseconds,
      'positionUpdatedAtMs': _lastPositionUpdatedAtMs,
      'durationMs': state.duration.inMilliseconds,
      'volume': state.volume,
      'speed': state.playbackSpeed,
      'shuffled': state.queue.shuffled,
      'repeatMode': state.queue.repeatMode.name,
      'starred': starred,
      if (track != null)
        'track': {
          'id': track.id,
          'title': track.title,
          'artist': track.formattedArtist,
          'artists': [for (final a in track.artists) a.name],
          'album': track.album,
          if (track.albumId.isNotEmpty) 'albumId': track.albumId,
          'durationMs': track.duration > 0
              ? track.duration * 1000
              : state.duration.inMilliseconds,
          'coverArt': track.coverArt,
          'coverPath': ?coverPath,
          'hasCover': coverPath != null || track.coverArt.isNotEmpty,
          'starred': starred,
        },
      if (_discordSession != null)
        'session': {
          'id': _discordSession!.sessionId,
          'listeners': _discordSession!.listenerCount,
          'federated': _discordSession!.isFederated,
        },
    };
  }
}

class _IpcController implements KikiteIpcController {
  _IpcController(
    this._controller, {
    this.onVolumeSaved,
    this.onToggleFavoriteRequested,
    this.onRaiseRequested,
    this.onToggleWindowRequested,
  });

  final PlaybackController _controller;
  final Future<void> Function(double volume01)? onVolumeSaved;
  final Future<void> Function()? onToggleFavoriteRequested;
  final Future<void> Function()? onRaiseRequested;
  final Future<void> Function()? onToggleWindowRequested;

  @override
  bool apply(Map<String, dynamic> command) {
    switch (command['action']) {
      case 'play':
        if (!_controller.state.playing &&
            _controller.state.currentTrack != null) {
          unawaited(_controller.togglePlayPause());
        }
        return true;
      case 'pause':
        if (_controller.state.playing) {
          unawaited(_controller.pause());
        }
        return true;
      case 'togglePlayPause':
        unawaited(_controller.togglePlayPause());
        return true;
      case 'stop':
        unawaited(() async {
          if (_controller.state.playing) {
            await _controller.pause();
          }
          await _controller.seek(Duration.zero);
        }());
        return true;
      case 'next':
        unawaited(_controller.next());
        return true;
      case 'previous':
        unawaited(_controller.previous());
        return true;
      case 'seek':
        final ms = command['value'];
        if (ms is num && ms.isFinite && ms >= 0) {
          unawaited(_controller.seek(Duration(milliseconds: ms.round())));
          return true;
        }
        return false;
      case 'seekRelative':
        final deltaMs = command['value'];
        if (deltaMs is num && deltaMs.isFinite) {
          final target =
              _controller.state.position +
              Duration(milliseconds: deltaMs.round());
          final dur = _controller.state.duration;
          final clamped = target < Duration.zero
              ? Duration.zero
              : (dur > Duration.zero && target > dur ? dur : target);
          unawaited(_controller.seek(clamped));
          return true;
        }
        return false;
      case 'volume':
        final vol = command['value'];
        if (vol is num && vol.isFinite && vol >= 0 && vol <= 1) {
          final v = vol.toDouble();
          unawaited(() async {
            await _controller.setVolume(v);
            await onVolumeSaved?.call(v);
          }());
          return true;
        }
        return false;
      case 'shuffle':
        final value = command['value'];
        if (value == null) {
          unawaited(_controller.toggleShuffle());
          return true;
        }
        if (value is bool) {
          if (_controller.state.queue.shuffled != value) {
            unawaited(_controller.toggleShuffle());
          }
          return true;
        }
        return false;
      case 'repeat':
        final value = command['value'];
        if (value == null) {
          unawaited(_controller.cycleRepeatMode());
          return true;
        }
        if (value is String) {
          final mode = switch (value.trim().toLowerCase()) {
            'off' => RepeatMode.off,
            'all' => RepeatMode.all,
            'one' => RepeatMode.one,
            _ => null,
          };
          if (mode == null) return false;
          unawaited(_controller.setRepeatMode(mode));
          return true;
        }
        return false;
      case 'speed':
        final speed = command['value'];
        if (speed is num && speed.isFinite && speed >= 0.5 && speed <= 2.0) {
          unawaited(_controller.setPlaybackSpeed(speed.toDouble()));
          return true;
        }
        return false;
      case 'toggleStar':
        if (onToggleFavoriteRequested == null) return false;
        unawaited(onToggleFavoriteRequested!());
        return true;
      case 'playTrack':
        final trackId = command['trackId'];
        if (trackId is! String || trackId.trim().isEmpty) return false;
        final wanted = trackId.trim();
        for (final item in _controller.state.queue.items) {
          if (item.track.id == wanted) {
            unawaited(_controller.playTrack(item.track));
            return true;
          }
        }
        return false;
      case 'raiseWindow':
        if (onRaiseRequested == null) return false;
        unawaited(onRaiseRequested!());
        return true;
      case 'toggleWindow':
        if (onToggleWindowRequested == null) return false;
        unawaited(onToggleWindowRequested!());
        return true;
      default:
        return false;
    }
  }
}
