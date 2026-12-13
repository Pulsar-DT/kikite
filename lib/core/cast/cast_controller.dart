import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/subsonic_auth.dart';
import '../api/subsonic_models.dart';
import '../audio/player_service.dart';
import '../audio/queue_engine.dart';
import '../logging/app_logger.dart';
import 'cast_bridge.dart';
import 'local_cast_server.dart';

@immutable
class CastState {
  const CastState({
    this.isSupported = false,
    this.discovering = false,
    this.devices = const [],
    this.connectionPhase = CastConnectionPhase.disconnected,
    this.connectedDevice,
    this.remotePlaying = false,
    this.remoteBuffering = false,
    this.remotePosition = Duration.zero,
    this.remoteVolume = 1.0,
    this.remoteTrackIndex,
    this.relayUri,
    this.lastError,
  });

  final bool isSupported;
  final bool discovering;
  final List<CastDeviceInfo> devices;
  final CastConnectionPhase connectionPhase;
  final CastDeviceInfo? connectedDevice;
  final bool remotePlaying;
  final bool remoteBuffering;
  final Duration remotePosition;
  final double remoteVolume;
  final int? remoteTrackIndex;
  final Uri? relayUri;
  final String? lastError;

  bool get isConnected => connectionPhase == CastConnectionPhase.connected;
  bool get isConnecting => connectionPhase == CastConnectionPhase.connecting;

  CastState copyWith({
    bool? isSupported,
    bool? discovering,
    List<CastDeviceInfo>? devices,
    CastConnectionPhase? connectionPhase,
    CastDeviceInfo? connectedDevice,
    bool clearConnectedDevice = false,
    bool? remotePlaying,
    bool? remoteBuffering,
    Duration? remotePosition,
    double? remoteVolume,
    int? remoteTrackIndex,
    bool clearRemoteTrackIndex = false,
    Uri? relayUri,
    bool clearRelayUri = false,
    String? lastError,
    bool clearError = false,
  }) => CastState(
    isSupported: isSupported ?? this.isSupported,
    discovering: discovering ?? this.discovering,
    devices: devices ?? this.devices,
    connectionPhase: connectionPhase ?? this.connectionPhase,
    connectedDevice: clearConnectedDevice
        ? null
        : (connectedDevice ?? this.connectedDevice),
    remotePlaying: remotePlaying ?? this.remotePlaying,
    remoteBuffering: remoteBuffering ?? this.remoteBuffering,
    remotePosition: remotePosition ?? this.remotePosition,
    remoteVolume: remoteVolume ?? this.remoteVolume,
    remoteTrackIndex: clearRemoteTrackIndex
        ? null
        : (remoteTrackIndex ?? this.remoteTrackIndex),
    relayUri: clearRelayUri ? null : (relayUri ?? this.relayUri),
    lastError: clearError ? null : (lastError ?? this.lastError),
  );
}

class CastController {
  CastController({
    CastBridge? bridge,
    LocalCastServer? relayServer,
    this._logger,
    this.onStateChanged,
  }) : _bridge = bridge ?? createPlatformCastBridge(),
       _relayServer = relayServer ?? LocalCastServer() {
    _state = CastState(isSupported: _bridge.isSupported);
    _bindStreams();
  }

  final CastBridge _bridge;
  final LocalCastServer _relayServer;
  final AppLogger? _logger;
  final void Function(CastState state)? onStateChanged;

  late CastState _state;
  CastState get state => _state;

  final StreamController<CastState> _stateCtrl =
      StreamController<CastState>.broadcast();
  Stream<CastState> get stream => _stateCtrl.stream;

  final List<StreamSubscription<Object?>> _subs = [];
  bool _disposed = false;

  void _bindStreams() {
    _subs.add(
      _bridge.devicesStream.listen((devices) {
        _emit(_state.copyWith(devices: devices));
      }),
    );
    _subs.add(
      _bridge.sessionStream.listen((snap) {
        final disconnected = snap.phase == CastConnectionPhase.disconnected;
        if (disconnected) {
          _relayServer.clearRegistry();
          unawaited(_relayServer.stop());
        }
        _emit(
          _state.copyWith(
            connectionPhase: snap.phase,
            connectedDevice: snap.device,
            clearConnectedDevice: disconnected && snap.device == null,
            remoteVolume: snap.volume,
            clearRelayUri: disconnected,
            clearRemoteTrackIndex: disconnected,
            remotePlaying: disconnected ? false : _state.remotePlaying,
            remoteBuffering: disconnected ? false : _state.remoteBuffering,
            remotePosition: disconnected ? Duration.zero : _state.remotePosition,
          ),
        );
      }),
    );
    _subs.add(
      _bridge.mediaStatusStream.listen((status) {
        if (status == null) return;
        final playing = status.playerState == CastMediaPlayerPhase.playing;
        final buffering =
            status.playerState == CastMediaPlayerPhase.buffering ||
            status.playerState == CastMediaPlayerPhase.loading;
        _emit(
          _state.copyWith(
            remotePlaying: playing,
            remoteBuffering: buffering,
            remoteTrackIndex: status.activeTrackIndex,
          ),
        );
      }),
    );
    _subs.add(
      _bridge.positionStream.listen((pos) {
        _emit(_state.copyWith(remotePosition: pos));
      }),
    );
  }

  Future<void> startDiscovery({bool activeScan = true}) async {
    if (!_bridge.isSupported) return;
    try {
      await _bridge.initialize();
      await _bridge.startDiscovery(activeScan: activeScan);
      _emit(_state.copyWith(discovering: true, clearError: true));
    } catch (e) {
      _logger?.warn('[cast] Discovery start failed: $e');
      _emit(_state.copyWith(discovering: false, lastError: e.toString()));
    }
  }

  Future<void> stopDiscovery() async {
    if (!_bridge.isSupported) return;
    try {
      await _bridge.stopDiscovery();
    } catch (_) {}
    _emit(_state.copyWith(discovering: false));
  }

  /// Prepares queue entries for Cast playback, starting the local HTTP relay
  /// whenever any queued item uses a local file or local cached artwork.
  Future<List<CastQueueEntry>> buildQueueEntries({
    required List<PlaybackTrackSource> sources,
    required ServerConfig? server,
    String? localRelayBindHost,
  }) async {
    final needsRelay = sources.any(
      (s) => s.localPath != null || s.localCoverPath != null,
    );
    Uri? relayBase;
    if (needsRelay && _relayServer.isSupported) {
      relayBase = await _relayServer.start(bindHost: localRelayBindHost);
      _emit(_state.copyWith(relayUri: relayBase));
    }

    final entries = <CastQueueEntry>[];
    for (final src in sources) {
      String streamUrl = src.uri;
      if (src.localPath != null &&
          src.localPath!.isNotEmpty &&
          relayBase != null) {
        final relayed = _relayServer.registerFile(
          src.localPath!,
          contentType: mimeTypeForAudioFormat(
            src.quality.effectiveFormat.isNotEmpty
                ? src.quality.effectiveFormat
                : src.localPath,
          ),
        );
        if (relayed != null) {
          streamUrl = relayed.toString();
        }
      }

      String? artworkUrl;
      if (src.localCoverPath != null &&
          src.localCoverPath!.isNotEmpty &&
          relayBase != null) {
        final relayedCover = _relayServer.registerFile(
          src.localCoverPath!,
          contentType: mimeTypeForImagePath(src.localCoverPath),
        );
        if (relayedCover != null) {
          artworkUrl = relayedCover.toString();
        }
      }
      final coverKey = src.track.coverArt.isNotEmpty
          ? src.track.coverArt
          : (src.track.albumId.isNotEmpty
                ? 'al-${src.track.albumId}'
                : src.track.id);
      artworkUrl ??= buildCoverArtUri(
        server,
        coverKey,
        size: 512,
      )?.toString();

      entries.add(
        CastQueueEntry(
          trackUid: src.uid,
          title: src.track.title,
          artist: src.track.formattedArtist,
          album: src.track.album,
          streamUrl: streamUrl,
          contentType: mimeTypeForAudioFormat(
            src.quality.effectiveFormat.isNotEmpty
                ? src.quality.effectiveFormat
                : src.track.suffix,
          ),
          artworkUrl: artworkUrl,
          duration: src.track.duration > 0
              ? Duration(seconds: src.track.duration)
              : null,
          trackNumber: src.track.track > 0 ? src.track.track : null,
          discNumber: src.track.discNumber > 0 ? src.track.discNumber : null,
        ),
      );
    }
    return entries;
  }

  Future<bool> connectAndLoad(
    CastDeviceInfo device, {
    required List<CastQueueEntry> entries,
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    if (!_bridge.isSupported) return false;
    _emit(
      _state.copyWith(
        connectionPhase: CastConnectionPhase.connecting,
        connectedDevice: device,
        clearError: true,
      ),
    );
    try {
      final ok = await _bridge.connect(device);
      if (!ok) {
        _emit(
          _state.copyWith(
            connectionPhase: CastConnectionPhase.disconnected,
            clearConnectedDevice: true,
            lastError: 'Could not connect to ${device.name}.',
          ),
        );
        return false;
      }
      _emit(
        _state.copyWith(
          connectionPhase: CastConnectionPhase.connected,
          connectedDevice: device,
          remotePosition: startPosition,
          remoteTrackIndex: startIndex,
        ),
      );
      if (entries.isNotEmpty) {
        await _bridge.loadQueue(
          entries,
          startIndex: startIndex,
          startPosition: startPosition,
          repeatMode: repeatMode,
        );
      }
      return true;
    } catch (e) {
      _logger?.warn('[cast] Connect failed: $e');
      _emit(
        _state.copyWith(
          connectionPhase: CastConnectionPhase.disconnected,
          clearConnectedDevice: true,
          lastError: e.toString(),
        ),
      );
      return false;
    }
  }

  Future<void> loadQueue(
    List<CastQueueEntry> entries, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    if (!_state.isConnected || entries.isEmpty) return;
    await _bridge.loadQueue(
      entries,
      startIndex: startIndex,
      startPosition: startPosition,
      repeatMode: repeatMode,
    );
  }

  Future<void> disconnect({bool stopCasting = true}) async {
    await _bridge.disconnect(stopCasting: stopCasting);
    _relayServer.clearRegistry();
    await _relayServer.stop();
    _emit(
      _state.copyWith(
        connectionPhase: CastConnectionPhase.disconnected,
        clearConnectedDevice: true,
        remotePlaying: false,
        remoteBuffering: false,
        clearRelayUri: true,
      ),
    );
  }

  Future<void> play() => _bridge.play();
  Future<void> pause() => _bridge.pause();
  Future<void> seek(Duration position) => _bridge.seek(position);
  Future<void> next() => _bridge.next();
  Future<void> previous() => _bridge.previous();
  Future<void> jumpToItemAt(int index) => _bridge.jumpToItemAt(index);
  Future<void> setVolume(double volume01) => _bridge.setVolume(volume01);

  void dismissError() => _emit(_state.copyWith(clearError: true));

  void _emit(CastState next) {
    if (_disposed) return;
    _state = next;
    if (!_stateCtrl.isClosed) {
      _stateCtrl.add(next);
    }
    onStateChanged?.call(next);
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _relayServer.stop();
    await _bridge.dispose();
    await _stateCtrl.close();
  }
}
