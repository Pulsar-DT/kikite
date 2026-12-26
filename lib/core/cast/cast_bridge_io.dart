import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_chrome_cast/flutter_chrome_cast.dart';

import '../audio/queue_engine.dart';
import 'cast_bridge.dart';
import 'cast_bridge_stub.dart';

CastBridge createPlatformCastBridge() {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return UnsupportedCastBridge();
  }
  return MobileCastBridge();
}

class MobileCastBridge implements CastBridge {
  final Map<String, GoogleCastDevice> _devicesById = {};
  final StreamController<List<CastDeviceInfo>> _devicesCtrl =
      StreamController<List<CastDeviceInfo>>.broadcast();
  final StreamController<CastSessionSnapshot> _sessionCtrl =
      StreamController<CastSessionSnapshot>.broadcast();
  final StreamController<CastMediaStatusSnapshot?> _mediaCtrl =
      StreamController<CastMediaStatusSnapshot?>.broadcast();

  static const MethodChannel _permissionsChannel = MethodChannel(
    'com.pulsar.kikite/cast_permissions',
  );
  static const Duration _connectTimeout = Duration(seconds: 15);

  final List<StreamSubscription<Object?>> _subs = [];
  List<String> _loadedTrackUids = const [];
  List<GoogleCastQueueItem> _latestRemoteQueue = const [];
  CastConnectionPhase _latestPhase = CastConnectionPhase.disconnected;
  String? _latestDeviceId;
  bool _initialized = false;
  bool _disposed = false;
  Future<void>? _initFuture;

  @override
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => _devicesCtrl.stream;

  @override
  Stream<CastSessionSnapshot> get sessionStream => _sessionCtrl.stream;

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream => _mediaCtrl.stream;

  @override
  Stream<Duration> get positionStream =>
      GoogleCastRemoteMediaClient.instance.playerPositionStream;

  @override
  Future<void> initialize() {
    if (_disposed || _initialized) return Future<void>.value();
    final existing = _initFuture;
    if (existing != null) return existing;
    final future = _doInitialize();
    _initFuture = future;
    return future;
  }

  Future<void> _doInitialize() async {
    try {
      const appId = GoogleCastDiscoveryCriteria.kDefaultApplicationId;
      final options = Platform.isAndroid
          ? GoogleCastOptionsAndroid(
              appId: appId,
              stopCastingOnAppTerminated: false,
            )
          : IOSGoogleCastOptions(
              GoogleCastDiscoveryCriteria.initialize(
                GoogleCastDiscoveryCriteriaInitialize.initWithApplicationID(
                  appId,
                ),
              ),
              suspendSessionsWhenBackgrounded: false,
            );
      await GoogleCastContext.instance.setSharedInstanceWithOptions(options);
      if (_disposed) {
        _initFuture = null;
        return;
      }

      _subs.add(
        GoogleCastDiscoveryManager.instance.devicesStream.listen((devices) {
          _devicesById.clear();
          final mapped = <CastDeviceInfo>[];
          for (final d in devices) {
            final id = d.uniqueID.isNotEmpty ? d.uniqueID : d.deviceID;
            _devicesById[id] = d;
            mapped.add(
              CastDeviceInfo(
                id: id,
                name: d.friendlyName.isNotEmpty
                    ? d.friendlyName
                    : 'Cast device',
                modelName: d.modelName,
              ),
            );
          }
          if (!_devicesCtrl.isClosed) {
            _devicesCtrl.add(mapped);
          }
        }),
      );

      _subs.add(
        GoogleCastSessionManager.instance.currentSessionStream.listen((
          session,
        ) {
          final dev = session?.device;
          final mappedDevice = dev == null
              ? null
              : CastDeviceInfo(
                  id: dev.uniqueID.isNotEmpty ? dev.uniqueID : dev.deviceID,
                  name: dev.friendlyName.isNotEmpty
                      ? dev.friendlyName
                      : 'Cast device',
                  modelName: dev.modelName,
                );
          final phase = _mapConnectionState(session?.connectionState);
          _latestPhase = phase;
          _latestDeviceId = mappedDevice?.id;
          if (!_sessionCtrl.isClosed) {
            _sessionCtrl.add(
              CastSessionSnapshot(
                phase: phase,
                device: mappedDevice,
                volume: (session?.currentDeviceVolume ?? 1.0).clamp(0.0, 1.0),
                muted: session?.currentDeviceMuted ?? false,
              ),
            );
          }
        }),
      );

      _subs.add(
        GoogleCastRemoteMediaClient.instance.queueItemsStream.listen((items) {
          _latestRemoteQueue = items;
        }),
      );

      _subs.add(
        GoogleCastRemoteMediaClient.instance.mediaStatusStream.listen((status) {
          if (_mediaCtrl.isClosed) return;
          if (status == null) {
            _mediaCtrl.add(null);
            return;
          }
          final activeIdx = _resolveActiveIndex(status);
          final phase = _mapPlayerState(status.playerState);
          final finished = status.playerState == CastMediaPlayerState.idle &&
              status.idleReason == GoogleCastMediaIdleReason.finished;
          _mediaCtrl.add(
            CastMediaStatusSnapshot(
              playerState: phase,
              activeTrackIndex: activeIdx,
              volume: status.volume.toDouble().clamp(0.0, 1.0),
              muted: status.isMuted,
              idleFinished: finished,
            ),
          );
        }),
      );

      _initialized = true;
    } catch (_) {
      _initFuture = null;
      rethrow;
    }
  }

  int? _resolveActiveIndex(GoggleCastMediaStatus status) {
    final contentId = status.mediaInformation?.contentId;
    if (contentId != null && contentId.isNotEmpty) {
      final idx = _loadedTrackUids.indexOf(contentId);
      if (idx >= 0) return idx;
    }
    final itemId = status.currentItemId;
    if (itemId != null) {
      for (final qi in _latestRemoteQueue) {
        if (qi.itemId == itemId) {
          final uid = qi.mediaInformation.contentId;
          final idx = _loadedTrackUids.indexOf(uid);
          if (idx >= 0) return idx;
        }
      }
    }
    return null;
  }

  Future<bool> _ensureAndroidNearbyWifiPermission() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted = await _permissionsChannel.invokeMethod<bool>(
        'ensureNearbyWifiPermission',
      );
      return granted ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {
    await initialize();
    if (Platform.isAndroid) {
      final granted = await _ensureAndroidNearbyWifiPermission();
      if (!granted) {
        throw StateError(
          'Nearby Wi-Fi devices permission is required to discover Cast devices.',
        );
      }
    }
    await GoogleCastDiscoveryManager.instance.startDiscovery(
      activeScan: activeScan,
    );
  }

  @override
  Future<void> stopDiscovery() async {
    if (!_initialized) return;
    await GoogleCastDiscoveryManager.instance.stopDiscovery();
  }

  @override
  Future<bool> connect(CastDeviceInfo device) async {
    await initialize();
    final raw = _devicesById[device.id];
    if (raw == null) return false;
    if (_latestPhase == CastConnectionPhase.connected &&
        _latestDeviceId == device.id) {
      return true;
    }

    final completer = Completer<bool>();
    var sawConnecting = false;
    final sub = _sessionCtrl.stream.listen(
      (snap) {
        if (completer.isCompleted) return;
        if (snap.phase == CastConnectionPhase.connected) {
          completer.complete(true);
        } else if (snap.phase == CastConnectionPhase.connecting) {
          sawConnecting = true;
        } else if (snap.phase == CastConnectionPhase.disconnected &&
            sawConnecting) {
          completer.complete(false);
        }
      },
      onError: (_) {
        if (!completer.isCompleted) {
          completer.complete(false);
        }
      },
    );

    try {
      final started =
          await GoogleCastSessionManager.instance.startSessionWithDevice(raw);
      if (!started) return false;
      if (_latestPhase == CastConnectionPhase.connected &&
          _latestDeviceId == device.id) {
        return true;
      }
      return await completer.future.timeout(
        _connectTimeout,
        onTimeout: () => false,
      );
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> disconnect({bool stopCasting = true}) async {
    if (!_initialized) return;
    if (stopCasting) {
      await GoogleCastSessionManager.instance.endSessionAndStopCasting();
    } else {
      await GoogleCastSessionManager.instance.endSession();
    }
  }

  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    if (items.isEmpty) return;
    _loadedTrackUids = [for (final item in items) item.trackUid];
    final clampedStart = startIndex.clamp(0, items.length - 1);

    final castItems = [
      for (final item in items)
        GoogleCastQueueItem(
          autoPlay: item.autoPlay,
          mediaInformation: GoogleCastMediaInformation(
            contentId: item.trackUid,
            streamType: CastMediaStreamType.buffered,
            contentType: item.contentType,
            contentUrl: Uri.tryParse(item.streamUrl),
            duration: item.duration,
            metadata: GoogleCastMusicMediaMetadata(
              title: item.title,
              artist: item.artist,
              albumName: item.album,
              trackNumber: item.trackNumber,
              discNumber: item.discNumber,
              images: [
                if (item.artworkUrl != null && item.artworkUrl!.isNotEmpty)
                  if (Uri.tryParse(item.artworkUrl!) != null)
                    GoogleCastImage(url: Uri.parse(item.artworkUrl!)),
              ],
            ),
          ),
        ),
    ];

    await GoogleCastRemoteMediaClient.instance.queueLoadItems(
      castItems,
      options: GoogleCastQueueLoadOptions(
        startIndex: clampedStart,
        playPosition: startPosition,
        repeatMode: switch (repeatMode) {
          RepeatMode.off => GoogleCastMediaRepeatMode.off,
          RepeatMode.one => GoogleCastMediaRepeatMode.single,
          RepeatMode.all => GoogleCastMediaRepeatMode.all,
        },
      ),
    );
  }

  @override
  Future<void> play() => GoogleCastRemoteMediaClient.instance.play();

  @override
  Future<void> pause() => GoogleCastRemoteMediaClient.instance.pause();

  @override
  Future<void> seek(Duration position) =>
      GoogleCastRemoteMediaClient.instance.seek(
        GoogleCastMediaSeekOption(position: position),
      );

  @override
  Future<void> next() =>
      GoogleCastRemoteMediaClient.instance.queueNextItem();

  @override
  Future<void> previous() =>
      GoogleCastRemoteMediaClient.instance.queuePrevItem();

  @override
  Future<void> jumpToItemAt(int index) async {
    if (index < 0 || index >= _loadedTrackUids.length) return;
    final targetUid = _loadedTrackUids[index];
    for (final qi in _latestRemoteQueue) {
      if (qi.mediaInformation.contentId == targetUid && qi.itemId != null) {
        await GoogleCastRemoteMediaClient.instance.queueJumpToItemWithId(
          qi.itemId!,
        );
        return;
      }
    }
  }

  @override
  Future<void> setVolume(double volume01) async {
    GoogleCastSessionManager.instance.setDeviceVolume(volume01.clamp(0.0, 1.0));
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _initFuture = null;
    _initialized = false;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _devicesCtrl.close();
    await _sessionCtrl.close();
    await _mediaCtrl.close();
  }

  static CastConnectionPhase _mapConnectionState(GoogleCastConnectState? s) =>
      switch (s) {
        GoogleCastConnectState.connecting => CastConnectionPhase.connecting,
        GoogleCastConnectState.connected => CastConnectionPhase.connected,
        GoogleCastConnectState.disconnecting =>
          CastConnectionPhase.disconnecting,
        _ => CastConnectionPhase.disconnected,
      };

  static CastMediaPlayerPhase _mapPlayerState(CastMediaPlayerState s) =>
      switch (s) {
        CastMediaPlayerState.playing => CastMediaPlayerPhase.playing,
        CastMediaPlayerState.paused => CastMediaPlayerPhase.paused,
        CastMediaPlayerState.buffering => CastMediaPlayerPhase.buffering,
        CastMediaPlayerState.loading => CastMediaPlayerPhase.loading,
        CastMediaPlayerState.idle => CastMediaPlayerPhase.idle,
        CastMediaPlayerState.unknown => CastMediaPlayerPhase.unknown,
      };
}
