import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/subsonic_auth.dart';
import '../api/subsonic_models.dart';
import '../audio/player_service.dart';
import '../audio/queue_engine.dart';
import '../downloads/download_folder_service.dart';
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
    Future<String?> Function(String contentUri, {String? fileExtension})?
    stageContentUri,
    Future<void> Function(String tempPath)? deleteStagedTempFile,
    this._logger,
    this.onStateChanged,
    this.connectTimeout = const Duration(seconds: 15),
  }) : _bridge = bridge ?? createPlatformCastBridge(),
       _relayServer = relayServer ?? LocalCastServer(),
       _stageContentUri =
           stageContentUri ?? DownloadFolderService.copyUriToTemp,
       _deleteStagedTempFile =
           deleteStagedTempFile ?? DownloadFolderService.deleteTempFile {
    _state = CastState(isSupported: _bridge.isSupported);
    _bindStreams();
  }

  final CastBridge _bridge;
  final LocalCastServer _relayServer;
  final Future<String?> Function(String contentUri, {String? fileExtension})
  _stageContentUri;
  final Future<void> Function(String tempPath) _deleteStagedTempFile;
  final AppLogger? _logger;
  final void Function(CastState state)? onStateChanged;
  final Duration connectTimeout;
  final Set<String> _stagedTempFiles = <String>{};

  Future<void> _cleanupStagedTempFiles() async {
    if (_stagedTempFiles.isEmpty) return;
    final paths = List<String>.of(_stagedTempFiles);
    _stagedTempFiles.clear();
    for (final path in paths) {
      try {
        await _deleteStagedTempFile(path);
      } catch (_) {}
    }
  }

  Future<String?> _resolveRelayFilePath(
    String? rawPath, {
    String? fileExtension,
  }) async {
    if (rawPath == null || rawPath.isEmpty) return null;
    if (!rawPath.startsWith('content://')) return rawPath;
    final staged = await _stageContentUri(
      rawPath,
      fileExtension: fileExtension,
    );
    if (staged != null && staged.isNotEmpty) {
      _stagedTempFiles.add(staged);
      return staged;
    }
    return null;
  }

  static const Set<String> _unsupportedCastFormats = {
    'alac',
    'dsf',
    'dff',
    'wma',
    'ape',
    'wv',
    'aiff',
    'aif',
  };

  static String _normalizeFormat(String? formatOrPath) {
    final norm = (formatOrPath ?? '').trim().toLowerCase();
    if (norm.isEmpty) return '';
    final dotIdx = norm.lastIndexOf('.');
    if (dotIdx >= 0 && dotIdx < norm.length - 1) {
      return norm.substring(dotIdx + 1);
    }
    return norm;
  }

  static String? _castSafeTranscodeFormat(String format) {
    if (!_unsupportedCastFormats.contains(format)) return null;
    if (format == 'wma') return 'mp3';
    return 'flac';
  }

  static String? _applyCastSafeFormatToUrl(
    String rawUrl, {
    required String targetFormat,
    required ServerConfig? server,
    required String trackId,
  }) {
    final parsed = Uri.tryParse(rawUrl);
    if (parsed != null && (parsed.scheme == 'http' || parsed.scheme == 'https')) {
      final params = Map<String, String>.from(parsed.queryParameters);
      params['format'] = targetFormat;
      return parsed.replace(queryParameters: params).toString();
    }
    return buildStreamUri(server, trackId, format: targetFormat)?.toString();
  }

  static List<CastQueueEntry> _applyAutoPlay(
    List<CastQueueEntry> entries, {
    required int startIndex,
    required bool autoPlay,
  }) {
    if (autoPlay || entries.isEmpty) return entries;
    final clamped = startIndex.clamp(0, entries.length - 1);
    return [
      for (var i = 0; i < entries.length; i++)
        i == clamped ? entries[i].copyWith(autoPlay: false) : entries[i],
    ];
  }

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
        if (devices.length != _state.devices.length) {
          _logger?.info('[cast] Discovered ${devices.length} Cast device(s)');
        }
        _emit(_state.copyWith(devices: devices));
      }),
    );
    _subs.add(
      _bridge.sessionStream.listen((snap) {
        final prevPhase = _state.connectionPhase;
        final disconnected = snap.phase == CastConnectionPhase.disconnected;
        if (snap.phase != prevPhase) {
          _logger?.info(
            '[cast] Session phase ${prevPhase.name} -> '
            '${snap.phase.name}'
            '${snap.device != null ? ' ("${snap.device!.name}")' : ''}',
          );
        }
        if (disconnected &&
            (prevPhase == CastConnectionPhase.connected ||
                prevPhase == CastConnectionPhase.disconnecting)) {
          _relayServer.clearRegistry();
          unawaited(_relayServer.stop());
          unawaited(_cleanupStagedTempFiles());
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
      _logger?.info('[cast] Discovery started (activeScan=$activeScan)');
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
      _logger?.info('[cast] Discovery stopped');
    } catch (e) {
      _logger?.warn('[cast] Discovery stop failed: $e');
    }
    _emit(_state.copyWith(discovering: false));
  }

  /// Prepares queue entries for Cast playback, starting the local HTTP relay
  /// whenever any queued item uses a local file (including Android SAF
  /// `content://` downloads) or local cached artwork.
  Future<List<CastQueueEntry>> buildQueueEntries({
    required List<PlaybackTrackSource> sources,
    required ServerConfig? server,
    String? localRelayBindHost,
  }) async {
    _relayServer.clearRegistry();
    await _cleanupStagedTempFiles();
    final needsRelay = sources.any(
      (s) =>
          (s.localPath != null && s.localPath!.isNotEmpty) ||
          (s.localCoverPath != null && s.localCoverPath!.isNotEmpty),
    );
    Uri? relayBase;
    if (needsRelay && _relayServer.isSupported) {
      try {
        relayBase = await _relayServer.start(bindHost: localRelayBindHost);
        if (relayBase != null) {
          _logger?.info(
            '[cast] Local HTTP relay started for ${sources.length} track(s)',
          );
        }
        _emit(_state.copyWith(relayUri: relayBase));
      } catch (e) {
        relayBase = null;
        _logger?.warn(
          '[cast] Local HTTP relay start failed, falling back to remote URLs: $e',
        );
        if (_state.relayUri != null) {
          _emit(_state.copyWith(clearRelayUri: true));
        }
      }
    } else if (!needsRelay) {
      await _relayServer.stop();
      if (_state.relayUri != null) {
        _emit(_state.copyWith(clearRelayUri: true));
      }
    }

    final entries = <CastQueueEntry>[];
    for (final src in sources) {
      final rawFormat = src.quality.effectiveFormat.isNotEmpty
          ? src.quality.effectiveFormat
          : (src.track.suffix.isNotEmpty ? src.track.suffix : src.localPath);
      final normFormat = _normalizeFormat(rawFormat);
      final transcodeFormat = _castSafeTranscodeFormat(normFormat);

      String streamUrl = src.uri;
      String effectiveContentType = mimeTypeForAudioFormat(
        src.quality.effectiveFormat.isNotEmpty
            ? src.quality.effectiveFormat
            : src.track.suffix,
      );

      final relayAudioPath = relayBase != null
          ? await _resolveRelayFilePath(
              src.localPath,
              fileExtension: normFormat.isNotEmpty ? normFormat : src.track.suffix,
            )
          : null;
      final hasLocalFile = relayAudioPath != null && relayAudioPath.isNotEmpty;
      if (transcodeFormat != null) {
        final transcodedUrl = _applyCastSafeFormatToUrl(
          src.uri,
          targetFormat: transcodeFormat,
          server: server,
          trackId: src.track.id,
        );
        if (transcodedUrl != null && transcodedUrl.isNotEmpty) {
          streamUrl = transcodedUrl;
          effectiveContentType = mimeTypeForAudioFormat(transcodeFormat);
        } else if (hasLocalFile && relayBase != null) {
          final relayed = _relayServer.registerFile(
            relayAudioPath,
            contentType: mimeTypeForAudioFormat(
              src.quality.effectiveFormat.isNotEmpty
                  ? src.quality.effectiveFormat
                  : relayAudioPath,
            ),
          );
          if (relayed != null) {
            streamUrl = relayed.toString();
          }
        }
      } else if (hasLocalFile && relayBase != null) {
        final relayed = _relayServer.registerFile(
          relayAudioPath,
          contentType: mimeTypeForAudioFormat(
            src.quality.effectiveFormat.isNotEmpty
                ? src.quality.effectiveFormat
                : relayAudioPath,
          ),
        );
        if (relayed != null) {
          streamUrl = relayed.toString();
        }
      }

      if (streamUrl.startsWith('content://')) {
        final fallbackUri = buildStreamUri(
          server,
          src.track.id,
          maxBitRate: src.quality.requestMaxBitRate,
          format: transcodeFormat ?? src.quality.requestFormat,
        );
        if (fallbackUri != null) {
          streamUrl = fallbackUri.toString();
        }
      }

      String? artworkUrl;
      if (src.localCoverPath != null &&
          src.localCoverPath!.isNotEmpty &&
          relayBase != null) {
        final relayCoverPath = await _resolveRelayFilePath(
          src.localCoverPath,
          fileExtension: 'jpg',
        );
        if (relayCoverPath != null && relayCoverPath.isNotEmpty) {
          final relayedCover = _relayServer.registerFile(
            relayCoverPath,
            contentType: mimeTypeForImagePath(relayCoverPath),
          );
          if (relayedCover != null) {
            artworkUrl = relayedCover.toString();
          }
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
          contentType: effectiveContentType,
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
    bool autoPlay = true,
  }) async {
    if (!_bridge.isSupported) return false;
    _logger?.info(
      '[cast] Connecting to "${device.name}" '
      '(id=${device.id}, entries=${entries.length}, '
      'startIndex=$startIndex, pos=${startPosition.inSeconds}s, '
      'autoPlay=$autoPlay)',
    );
    _emit(
      _state.copyWith(
        connectionPhase: CastConnectionPhase.connecting,
        connectedDevice: device,
        clearError: true,
      ),
    );
    var connected = false;
    final sessionReady = Completer<bool>();
    var sawConnecting = false;
    final waitSub = _bridge.sessionStream.listen(
      (snap) {
        if (sessionReady.isCompleted) return;
        if (snap.phase == CastConnectionPhase.connected) {
          sessionReady.complete(true);
        } else if (snap.phase == CastConnectionPhase.connecting) {
          sawConnecting = true;
        } else if (snap.phase == CastConnectionPhase.disconnected &&
            sawConnecting) {
          sessionReady.complete(false);
        }
      },
      onError: (_) {
        if (!sessionReady.isCompleted) {
          sessionReady.complete(false);
        }
      },
    );
    try {
      final ok = await _bridge.connect(device);
      if (!ok) {
        _logger?.warn('[cast] Connection rejected/failed for "${device.name}"');
        _relayServer.clearRegistry();
        await _relayServer.stop();
        await _cleanupStagedTempFiles();
        _emit(
          _state.copyWith(
            connectionPhase: CastConnectionPhase.disconnected,
            clearConnectedDevice: true,
            clearRelayUri: true,
            lastError: 'Could not connect to ${device.name}.',
          ),
        );
        return false;
      }
      final isActiveSession =
          _state.isConnected ||
          await sessionReady.future.timeout(
            connectTimeout,
            onTimeout: () => false,
          );
      if (!isActiveSession) {
        _logger?.warn(
          '[cast] Session did not reach connected state for "${device.name}"',
        );
        _relayServer.clearRegistry();
        await _relayServer.stop();
        await _cleanupStagedTempFiles();
        _emit(
          _state.copyWith(
            connectionPhase: CastConnectionPhase.disconnected,
            clearConnectedDevice: true,
            clearRelayUri: true,
            lastError: 'Timed out connecting to ${device.name}.',
          ),
        );
        return false;
      }
      connected = true;
      _emit(
        _state.copyWith(
          connectionPhase: CastConnectionPhase.connected,
          connectedDevice: device,
          remotePosition: startPosition,
          remoteTrackIndex: entries.isNotEmpty ? startIndex : null,
          clearRemoteTrackIndex: entries.isEmpty,
        ),
      );
      if (entries.isNotEmpty) {
        final prepared = _applyAutoPlay(
          entries,
          startIndex: startIndex,
          autoPlay: autoPlay,
        );
        await _bridge.loadQueue(
          prepared,
          startIndex: startIndex,
          startPosition: startPosition,
          repeatMode: repeatMode,
        );
      }
      _logger?.info(
        '[cast] Connected to "${device.name}"'
        '${entries.isNotEmpty ? ' (loaded ${entries.length} track(s))' : ''}',
      );
      return true;
    } catch (e) {
      _logger?.error('[cast] Connect to "${device.name}" failed: $e');
      if (connected) {
        try {
          await _bridge.disconnect(stopCasting: true);
        } catch (_) {}
      }
      _relayServer.clearRegistry();
      await _relayServer.stop();
      await _cleanupStagedTempFiles();
      _emit(
        _state.copyWith(
          connectionPhase: CastConnectionPhase.disconnected,
          clearConnectedDevice: true,
          clearRelayUri: true,
          lastError: e.toString(),
        ),
      );
      return false;
    } finally {
      await waitSub.cancel();
    }
  }

  Future<void> loadQueue(
    List<CastQueueEntry> entries, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
    bool autoPlay = true,
  }) async {
    if (!_state.isConnected || entries.isEmpty) return;
    final prepared = _applyAutoPlay(
      entries,
      startIndex: startIndex,
      autoPlay: autoPlay,
    );
    await _runRemote('loadQueue', () async {
      await _bridge.loadQueue(
        prepared,
        startIndex: startIndex,
        startPosition: startPosition,
        repeatMode: repeatMode,
      );
      _logger?.info(
        '[cast] Loaded remote queue (${entries.length} track(s), startIndex=$startIndex, autoPlay=$autoPlay)',
      );
    });
  }

  Future<void> disconnect({bool stopCasting = true}) async {
    final deviceName = _state.connectedDevice?.name ?? 'device';
    _logger?.info(
      '[cast] Disconnecting from "$deviceName" (stopCasting=$stopCasting)',
    );
    try {
      await _bridge.disconnect(stopCasting: stopCasting);
    } catch (e) {
      _logger?.error('[cast] Disconnect from "$deviceName" failed: $e');
      rethrow;
    } finally {
      _relayServer.clearRegistry();
      await _relayServer.stop();
      await _cleanupStagedTempFiles();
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
  }

  Future<void> _runRemote(String op, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      _logger?.error('[cast] Remote $op failed: $e');
      rethrow;
    }
  }

  Future<void> play() => _runRemote('play', _bridge.play);
  Future<void> pause() => _runRemote('pause', _bridge.pause);
  Future<void> seek(Duration position) =>
      _runRemote('seek(${position.inSeconds}s)', () => _bridge.seek(position));
  Future<void> next() => _runRemote('next', _bridge.next);
  Future<void> previous() => _runRemote('previous', _bridge.previous);
  Future<void> jumpToItemAt(int index) =>
      _runRemote('jumpToItemAt($index)', () => _bridge.jumpToItemAt(index));
  Future<void> setVolume(double volume01) {
    final clamped = volume01.clamp(0.0, 1.0);
    _emit(_state.copyWith(remoteVolume: clamped));
    return _runRemote(
      'setVolume(${clamped.toStringAsFixed(2)})',
      () => _bridge.setVolume(clamped),
    );
  }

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
    await _cleanupStagedTempFiles();
    await _relayServer.stop();
    await _bridge.dispose();
    await _stateCtrl.close();
  }
}
