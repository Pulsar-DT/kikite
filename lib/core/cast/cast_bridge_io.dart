import 'dart:async';
import 'dart:io';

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

  final List<StreamSubscription<Object?>> _subs = [];
  List<String> _loadedTrackUids = const [];
  List<GoogleCastQueueItem> _latestRemoteQueue = const [];
  bool _initialized = false;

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
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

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
              name: d.friendlyName.isNotEmpty ? d.friendlyName : 'Cast device',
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
      GoogleCastSessionManager.instance.currentSessionStream.listen((session) {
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
        if (!_sessionCtrl.isClosed) {
          _sessionCtrl.add(
            CastSessionSnapshot(
              phase: _mapConnectionState(session?.connectionState),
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

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {
    await initialize();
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
    return GoogleCastSessionManager.instance.startSessionWithDevice(raw);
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

    if (castItems.length == 1) {
      await GoogleCastRemoteMediaClient.instance.loadMedia(
        castItems.first.mediaInformation,
        playPosition: startPosition,
      );
      return;
    }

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
