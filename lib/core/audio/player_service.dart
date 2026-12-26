import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';
import 'equalizer.dart';
import 'playback_quality.dart';
import 'queue_engine.dart';

/// Resolved stream/file source passed to [PlayerService].
@immutable
class PlaybackTrackSource {
  const PlaybackTrackSource({
    required this.uid,
    required this.track,
    required this.uri,
    required this.quality,
    this.headers = const {},
    this.localPath,
    this.localCoverPath,
    this.startOffset = Duration.zero,
  });

  final String uid;
  final Track track;
  final String uri;
  final ResolvedQuality quality;
  final Map<String, String> headers;
  final String? localPath;
  final String? localCoverPath;
  final Duration startOffset;

  bool get isLocalFile => localPath != null && localPath!.isNotEmpty;
}

@immutable
class EngineIndexEvent {
  const EngineIndexEvent({required this.index, this.uid});

  final int index;
  final String? uid;
}

/// Platform-agnostic descriptor for an audio output device.
@immutable
class AudioOutputDevice {
  const AudioOutputDevice({
    required this.id,
    required this.description,
    this.isAuto = false,
  });

  static const AudioOutputDevice auto = AudioOutputDevice(
    id: 'auto',
    description: 'System Default',
    isAuto: true,
  );

  final String id;
  final String description;
  final bool isAuto;

  String get label => description.trim().isNotEmpty ? description : id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioOutputDevice &&
          other.id == id &&
          other.description == description &&
          other.isAuto == isAuto;

  @override
  int get hashCode => Object.hash(id, description, isAuto);

  @override
  String toString() =>
      'AudioOutputDevice(id: $id, description: $description, isAuto: $isAuto)';
}

/// Default no-op dual-deck crossfade methods for backends and test fakes that
/// implement [PlayerService] without dual-deck overlap support.
mixin NoOpDualDeckCrossfadeMixin {
  bool get supportsDualDeckCrossfade => false;

  Future<bool> prepareCrossfadeDeck(
    List<PlaybackTrackSource> sources, {
    required int nextIndex,
  }) async => false;

  Future<bool> startCrossfadeOverlap({
    double outgoingMultiplier = 1.0,
    double incomingMultiplier = 0.0,
  }) async => false;

  Future<void> setDualDeckCrossfadeMultipliers({
    required double outgoingMultiplier,
    required double incomingMultiplier,
  }) async {}

  Future<bool> commitCrossfadeSwap() async => false;

  Future<void> cancelCrossfadeDeck({double crossfadeMultiplier = 1.0}) async {}

  Future<void> updateTrackMetadata(int index, Track track) async {}
}

/// Abstract playback engine boundary.
abstract class PlayerService {
  Stream<bool> get playingStream;
  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<Duration> get bufferStream;
  Stream<bool> get bufferingStream;
  Stream<EngineIndexEvent> get indexStream;
  Stream<bool> get completedStream;
  Stream<String> get errorStream;
  Stream<double?> get audioBitrateStream;
  Stream<List<double>> get visualizerBandsStream => const Stream.empty();
  List<AudioOutputDevice> get audioDevices => const [];
  Stream<List<AudioOutputDevice>> get audioDevicesStream =>
      const Stream.empty();
  String get selectedAudioDeviceId => AudioOutputDevice.auto.id;

  bool get playing;
  Duration get position;
  Duration get duration;
  Duration get buffer;
  bool get buffering;
  int get currentIndex;
  double get volume;
  bool get isStreamSeekable => true;
  bool get supportsRealVisualizer => false;

  /// Whether this player backend supports overlapping dual-deck crossfades.
  bool get supportsDualDeckCrossfade => false;

  /// Pre-opens [sources] at [nextIndex] on a standby deck (muted and paused)
  /// so an overlapping dual-deck crossfade can start without buffer stall.
  Future<bool> prepareCrossfadeDeck(
    List<PlaybackTrackSource> sources, {
    required int nextIndex,
  }) async => false;

  /// Starts playback on the prepared standby crossfade deck while applying
  /// initial equal-power gains to both decks.
  Future<bool> startCrossfadeOverlap({
    double outgoingMultiplier = 1.0,
    double incomingMultiplier = 0.0,
  }) async => false;

  /// Updates overlapping outgoing (Deck A) and incoming (Deck B) volume
  /// multipliers during an active dual-deck crossfade.
  Future<void> setDualDeckCrossfadeMultipliers({
    required double outgoingMultiplier,
    required double incomingMultiplier,
  }) async {}

  /// Promotes the overlapping standby deck to the active player and retires
  /// the outgoing deck cleanly.
  Future<bool> commitCrossfadeSwap() async => false;

  /// Cancels and disposes any prepared or overlapping crossfade standby deck,
  /// restoring the active deck's crossfade multiplier to [crossfadeMultiplier].
  Future<void> cancelCrossfadeDeck({double crossfadeMultiplier = 1.0}) async {}

  /// Opens a full playlist at [initialIndex], optionally starting at [initialPosition].
  Future<void> openPlaylist(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  });

  /// Non-interrupting queue mutations: never restart or re-seek active audio.
  Future<void> appendSource(PlaybackTrackSource source);
  Future<void> appendSources(List<PlaybackTrackSource> sources);
  Future<void> insertSource(int index, PlaybackTrackSource source);
  Future<void> insertSources(int index, List<PlaybackTrackSource> sources);
  Future<void> removeSourceAt(int index);
  Future<void> moveSource(int oldIndex, int newIndex);
  Future<void> clearAfter(int index);
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source);
  /// Updates in-memory [Track] metadata (e.g. ReplayGain tags) at [index]
  /// without interrupting or reloading the active audio stream.
  Future<void> updateTrackMetadata(int index, Track track) async {}
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  );

  /// Pre-buffers [sources] at [initialIndex] and [streamPosition] in a standby
  /// engine while active playback continues, then swaps seamlessly once ready
  /// (waiting up to [handoffAt] if provided) unless [isCancelled] returns true.
  Future<bool> handoffActivePlaylist(
    List<PlaybackTrackSource> sources, {
    required int initialIndex,
    required Duration streamPosition,
    Duration? handoffAt,
    bool play = true,
    bool Function()? isCancelled,
  });

  Future<void> jumpToIndex(int index, {bool? play});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume01);
  Future<void> setRepeatMode(RepeatMode mode);
  Future<void> setReplayGain(
    ReplayGainMode mode, {
    double preAmpDb = 0.0,
    double fallbackPreAmpDb = 0.0,
    bool preferAlbum = false,
    bool deferApply = false,
  });
  Future<void> setGapless(bool enabled);
  Future<void> setVisualizerEnabled(bool enabled) async {}
  Future<void> setAudioDevice(String deviceId) async {}
  Future<void> setEqualizer(EqualizerConfig config) async {}
  Future<void> setDspConfig(AudioDspConfig config) async {}
  Future<void> setCrossfadeMultiplier(double multiplier) async {}
  Future<void> setPlaybackSpeed(double speed) async {}

  /// Syncs the current track's starred state with OS media notifications.
  void setCurrentTrackStarred(bool starred) {}

  /// Syncs the queue's shuffle state with OS media notifications.
  void setShuffleModeEnabled(bool enabled) {}

  /// Optional callback binding used by OS media notification and lock-screen engines.
  void bindMediaControls({
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {}

  Future<void> dispose();
}
