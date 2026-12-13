import 'package:flutter/foundation.dart';

import '../audio/queue_engine.dart';
import 'cast_bridge_stub.dart'
    if (dart.library.io) 'cast_bridge_io.dart' as impl;

enum CastConnectionPhase {
  disconnected,
  connecting,
  connected,
  disconnecting,
}

enum CastMediaPlayerPhase {
  unknown,
  idle,
  loading,
  buffering,
  playing,
  paused,
}

@immutable
class CastDeviceInfo {
  const CastDeviceInfo({
    required this.id,
    required this.name,
    this.modelName,
  });

  final String id;
  final String name;
  final String? modelName;

  @override
  bool operator ==(Object other) =>
      other is CastDeviceInfo &&
      other.id == id &&
      other.name == name &&
      other.modelName == modelName;

  @override
  int get hashCode => Object.hash(id, name, modelName);
}

@immutable
class CastSessionSnapshot {
  const CastSessionSnapshot({
    required this.phase,
    this.device,
    this.volume = 1.0,
    this.muted = false,
  });

  final CastConnectionPhase phase;
  final CastDeviceInfo? device;
  final double volume;
  final bool muted;
}

@immutable
class CastMediaStatusSnapshot {
  const CastMediaStatusSnapshot({
    required this.playerState,
    this.activeTrackIndex,
    this.volume = 1.0,
    this.muted = false,
    this.idleFinished = false,
  });

  final CastMediaPlayerPhase playerState;
  final int? activeTrackIndex;
  final double volume;
  final bool muted;
  final bool idleFinished;
}

@immutable
class CastQueueEntry {
  const CastQueueEntry({
    required this.trackUid,
    required this.title,
    required this.artist,
    required this.album,
    required this.streamUrl,
    required this.contentType,
    this.artworkUrl,
    this.duration,
    this.trackNumber,
    this.discNumber,
    this.autoPlay = true,
  });

  final String trackUid;
  final String title;
  final String artist;
  final String album;
  final String streamUrl;
  final String contentType;
  final String? artworkUrl;
  final Duration? duration;
  final int? trackNumber;
  final int? discNumber;
  final bool autoPlay;

  CastQueueEntry copyWith({bool? autoPlay}) => CastQueueEntry(
    trackUid: trackUid,
    title: title,
    artist: artist,
    album: album,
    streamUrl: streamUrl,
    contentType: contentType,
    artworkUrl: artworkUrl,
    duration: duration,
    trackNumber: trackNumber,
    discNumber: discNumber,
    autoPlay: autoPlay ?? this.autoPlay,
  );
}

abstract class CastBridge {
  bool get isSupported;
  Stream<List<CastDeviceInfo>> get devicesStream;
  Stream<CastSessionSnapshot> get sessionStream;
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream;
  Stream<Duration> get positionStream;

  Future<void> initialize();
  Future<void> startDiscovery({bool activeScan = false});
  Future<void> stopDiscovery();
  Future<bool> connect(CastDeviceInfo device);
  Future<void> disconnect({bool stopCasting = true});
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> next();
  Future<void> previous();
  Future<void> jumpToItemAt(int index);
  Future<void> setVolume(double volume01);
  Future<void> dispose();
}

CastBridge createPlatformCastBridge() => impl.createPlatformCastBridge();
