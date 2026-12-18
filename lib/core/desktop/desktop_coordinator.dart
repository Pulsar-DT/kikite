import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../audio/playback_controller.dart';
import '../cache/cover_disk_cache.dart';
import '../routing/deep_link.dart';
import '../sessions/shared_session_controller.dart';
import 'desktop_media_controls.dart';
import 'discord_cover_resolver.dart';
import 'discord_rpc_service.dart';
import 'mpris_service.dart';
import 'wake_lock_service.dart';

/// Coordinates desktop OS integrations across playback and settings updates.
class DesktopIntegrationCoordinator {
  DesktopIntegrationCoordinator({
    required this.controller,
    required this.getActiveServer,
    this.getSubsonicClient,
    this.onRaiseRequested,
    this.onQuitRequested,
    this.onVolumeSaved,
    this.onOpenUriRequested,
    this.coverDiskCache,
    DesktopMediaControls? mediaControls,
    LinuxMprisService? mpris,
    DesktopWakeLockService? wakeLock,
    DiscordRpcService? discordRpc,
    DiscordCoverResolver? coverResolver,
    bool enabled = true,
  }) : _wakeLock = wakeLock ?? DesktopWakeLockService(),
       _discordRpc = discordRpc ?? DiscordRpcService(),
       _coverResolver = coverResolver ?? DiscordCoverResolver(),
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
  final Future<void> Function()? onRaiseRequested;
  final Future<void> Function()? onQuitRequested;
  final Future<void> Function(double volume01)? onVolumeSaved;
  final Future<void> Function(String uri)? onOpenUriRequested;
  final CoverDiskCache? coverDiskCache;

  late final DesktopMediaControls _mediaControls;
  final DesktopWakeLockService _wakeLock;
  final DiscordRpcService _discordRpc;
  final DiscordCoverResolver _coverResolver;
  final bool _enabled;

  // ignore: cancel_subscriptions - cancelled cleanly in dispose()
  StreamSubscription<PlaybackState>? _playbackSub;
  bool _wakeLockEnabled = false;
  DiscordRpcConfig _discordConfig = const DiscordRpcConfig();
  DiscordSessionInfo? _discordSession;
  Duration _lastPosition = Duration.zero;
  String? _lastTrackId;
  bool _lastPlaying = false;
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
  bool _disposed = false;
  DateTime _lastDiscordTick = DateTime.fromMillisecondsSinceEpoch(0);

  static bool get _isDesktopPlatform {
    if (kIsWeb) return false;
    return Platform.isLinux || Platform.isWindows || Platform.isMacOS;
  }

  /// Starts listening to playback changes and exports desktop OS media controls.
  Future<void> start() async {
    if (!_enabled || _disposed || _playbackSub != null) return;
    await _mediaControls.start();
    if (_disposed || _playbackSub != null) return;
    _playbackSub = controller.stream.listen(_onPlaybackState);
    _onPlaybackState(controller.state, forceDiscord: true);
  }

  /// Applies updated user preferences from Settings.
  Future<void> applySettings({
    required bool wakeLockEnabled,
    required DiscordRpcConfig discordConfig,
  }) async {
    final discordChanged = _discordConfig != discordConfig;
    _wakeLockEnabled = wakeLockEnabled;
    _discordConfig = discordConfig;
    if (!_enabled || _disposed) return;

    final state = controller.state;
    await _wakeLock.setActive(wakeLockEnabled && state.playing);
    if (discordChanged) {
      await _syncDiscord(state, force: true);
    }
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
    final volumeChanged = state.volume != _lastVolume;
    final speedChanged = state.playbackSpeed != _lastPlaybackSpeed;
    final shuffleChanged = state.queue.shuffled != _lastShuffled;
    final repeatChanged = state.queue.repeatMode != _lastRepeatMode;
    final durationChanged = state.duration != _lastDuration;
    final jumped = (state.position - _lastPosition).abs() >
        const Duration(seconds: 2);

    _lastTrackId = track?.id;
    _lastPlaying = state.playing;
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
        volumeChanged ||
        speedChanged ||
        shuffleChanged ||
        repeatChanged ||
        durationChanged ||
        jumped;
    if (mprisChanged) {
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

  String? _resolveArtUrl(Track? track) {
    if (track == null || track.coverArt.isEmpty) {
      _cachedArtServerId = null;
      _cachedArtTrackId = null;
      _cachedArtUrl = null;
      _resolvingMprisArtKey = null;
      return null;
    }
    final srv = getActiveServer();
    if (srv == null) return null;
    if (_cachedArtServerId == srv.id &&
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
      return cachedUrl;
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
    await _mediaControls.dispose();
    await _wakeLock.dispose();
    await _discordRpc.dispose();
    _coverResolver.dispose();
  }
}
