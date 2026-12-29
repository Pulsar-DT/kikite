import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../cache/audio_stream_cache.dart';
import '../cast/cast_bridge.dart';
import '../cast/cast_controller.dart';
import '../lifecycle/power_lifecycle.dart';
import '../logging/app_logger.dart';
import '../mix/mix_engine.dart';
import '../sessions/shared_session_controller.dart';
import '../sessions/shared_session_models.dart';
import '../web/web_audio_preload.dart';
import 'adaptive_quality.dart';
import 'crossfade_engine.dart';
import 'equalizer.dart';
import 'longform_engine.dart';
import 'media_kit_player_service.dart';
import 'mobile_audio_player_service.dart';
import 'playback_quality.dart';
import 'player_service.dart';
import 'queue_engine.dart';
import 'scrobble_tracker.dart';
import 'sleep_timer.dart';

export 'adaptive_quality.dart';
export 'longform_engine.dart';
export 'sleep_timer.dart';

/// Persisted failed or offline scrobble awaiting upload on connectivity restore.
@immutable
class PendingScrobbleEntry {
  const PendingScrobbleEntry({
    required this.id,
    required this.serverId,
    required this.trackId,
    required this.timestampMs,
    this.submission = true,
  });

  final int id;
  final String serverId;
  final String trackId;
  final int timestampMs;
  final bool submission;
}

/// Full reactive snapshot of playback state consumed by UI and unit tests.
@immutable
class PlaybackState {
  const PlaybackState({
    this.queue = const QueueState(),
    this.playing = false,
    this.buffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffer = Duration.zero,
    this.volume = 1.0,
    this.playbackSpeed = 1.0,
    this.isPlaybackSpeedLockedBySession = false,
    this.effectiveQuality,
    this.measuredAudioBitrate,
    this.lastError,
    this.retryAttempt = 0,
    this.buildingMix = false,
    this.autoExtendAdded = false,
    this.sleepTimer = const SleepTimerState.off(),
    this.abLoopStart,
    this.abLoopEnd,
  });

  final QueueState queue;
  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
  final Duration buffer;
  final double volume;
  final double playbackSpeed;
  final bool isPlaybackSpeedLockedBySession;
  final ResolvedQuality? effectiveQuality;
  final double? measuredAudioBitrate;
  final String? lastError;
  final int retryAttempt;
  final bool buildingMix;
  final bool autoExtendAdded;
  final SleepTimerState sleepTimer;
  final Duration? abLoopStart;
  final Duration? abLoopEnd;

  SleepTimerMode get sleepTimerMode => sleepTimer.mode;
  Duration? get sleepRemaining => sleepTimer.remaining;

  bool get hasAbLoopStart => abLoopStart != null;
  bool get isAbLoopActive =>
      abLoopStart != null && abLoopEnd != null && abLoopEnd! > abLoopStart!;

  Track? get currentTrack => queue.currentTrack;
  bool get hasTrack => queue.currentTrack != null;

  String get qualityChipLabel => effectiveQuality?.chipLabel ?? 'MAX';

  PlaybackState copyWith({
    QueueState? queue,
    bool? playing,
    bool? buffering,
    Duration? position,
    Duration? duration,
    Duration? buffer,
    double? volume,
    double? playbackSpeed,
    bool? isPlaybackSpeedLockedBySession,
    ResolvedQuality? effectiveQuality,
    double? measuredAudioBitrate,
    String? lastError,
    bool clearError = false,
    bool clearEffectiveQuality = false,
    int? retryAttempt,
    bool? buildingMix,
    bool? autoExtendAdded,
    SleepTimerState? sleepTimer,
    Duration? abLoopStart,
    Duration? abLoopEnd,
    bool clearAbLoopStart = false,
    bool clearAbLoopEnd = false,
  }) => PlaybackState(
    queue: queue ?? this.queue,
    playing: playing ?? this.playing,
    buffering: buffering ?? this.buffering,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    buffer: buffer ?? this.buffer,
    volume: volume ?? this.volume,
    playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    isPlaybackSpeedLockedBySession:
        isPlaybackSpeedLockedBySession ?? this.isPlaybackSpeedLockedBySession,
    effectiveQuality: clearEffectiveQuality
        ? null
        : (effectiveQuality ?? this.effectiveQuality),
    measuredAudioBitrate: measuredAudioBitrate ?? this.measuredAudioBitrate,
    lastError: clearError ? null : (lastError ?? this.lastError),
    retryAttempt: retryAttempt ?? this.retryAttempt,
    buildingMix: buildingMix ?? this.buildingMix,
    autoExtendAdded: autoExtendAdded ?? this.autoExtendAdded,
    sleepTimer: sleepTimer ?? this.sleepTimer,
    abLoopStart: clearAbLoopStart ? null : (abLoopStart ?? this.abLoopStart),
    abLoopEnd: clearAbLoopEnd ? null : (abLoopEnd ?? this.abLoopEnd),
  );
}

class PlaybackController {
  PlaybackController({
    required this._player,
    required this._getServer,
    required this._getClient,
    required this._getQualityPreset,
    AudioQualityPreset Function()? getMobileQualityPreset,
    this._getServerTranscodeProfile,
    this._getMobileServerTranscodeProfile,
    required this._getReplayGainMode,
    double Function()? getReplayGainPreAmpDb,
    double Function()? getReplayGainFallbackPreAmpDb,
    required this._getGaplessEnabled,
    bool Function()? getSmartAlbumCrossfadeEnabled,
    bool Function()? getAdaptiveQuality,
    NetworkCondition Function()? getNetworkCondition,
    bool Function()? getAutoExtendEnabled,
    bool Function()? getSonicSimilarityEnabled,
    bool Function()? getIndexBasedQueueEnabled,
    bool Function()? getPlaybackReportEnabled,
    bool Function()? getTranscodeOffsetEnabled,
    this._getLocalAudioPath,
    this._getLocalTrackMetadata,
    this._getLocalCoverPath,
    this._prefetchCoverArt,
    this._precacheCoverImage,
    this._getCachedAudioPath,
    this._prefetchAudioStream,
    this._setProtectedAudioCacheKeys,
    this._prefetchLyrics,
    this._onLocalTrackPlayed,
    this._getPublicStreamUrl,
    this._loadLocalQueueJson,
    this._saveLocalQueueJson,
    this._clearLocalQueueJson,
    bool Function()? isOffline,
    this._enqueuePendingScrobble,
    this._loadPendingScrobbles,
    this._deletePendingScrobble,
    CastController? castController,
    this.mixTimeout = const Duration(seconds: 4),
    QueueEngine? queueEngine,
    ScrobbleTracker? scrobbleTracker,
    this._logger,
    this.retryBackoffs = const [
      Duration(milliseconds: 400),
      Duration(milliseconds: 800),
      Duration(milliseconds: 1500),
    ],
    this.stallWatchdogTimeout = const Duration(seconds: 14),
    this._onStateChanged,
    this.onQueueUndoAvailable,
    int queueUndoMaxEntries = QueueUndoBuffer.defaultMaxEntries,
    AdaptiveQualityMonitor? adaptiveQualityMonitor,
    LongFormEngine? longFormEngine,
    AppPowerLifecycle? powerLifecycle,
  }) : _getMobileQualityPreset = getMobileQualityPreset ?? _defaultMobileQuality,
       _getReplayGainPreAmpDb = getReplayGainPreAmpDb ?? _defaultZero,
       _getReplayGainFallbackPreAmpDb =
           getReplayGainFallbackPreAmpDb ?? _defaultReplayGainFallbackPreAmpDb,
       _getSmartAlbumCrossfadeEnabled =
           getSmartAlbumCrossfadeEnabled ?? _defaultTrue,
       _queueUndoBuffer = QueueUndoBuffer(maxEntries: queueUndoMaxEntries),
       _adaptiveQuality =
           adaptiveQualityMonitor ??
           AdaptiveQualityMonitor(targetPreset: _getQualityPreset()),
       _longFormEngine = longFormEngine ?? LongFormEngine(),
       _powerLifecycle = powerLifecycle ?? AppPowerLifecycle.instance,
       _getAdaptiveQuality = getAdaptiveQuality ?? _defaultFalse,
       _getNetworkCondition = getNetworkCondition ?? _defaultWifi,
       _getAutoExtendEnabled = getAutoExtendEnabled ?? _defaultFalse,
       _getSonicSimilarityEnabled = getSonicSimilarityEnabled ?? _defaultTrue,
       _getIndexBasedQueueEnabled = getIndexBasedQueueEnabled ?? _defaultTrue,
       _getPlaybackReportEnabled = getPlaybackReportEnabled ?? _defaultTrue,
       _getTranscodeOffsetEnabled = getTranscodeOffsetEnabled ?? _defaultTrue,
       _isOffline = isOffline ?? _defaultFalse,
       _cast = castController,
       _queueEngine = queueEngine ?? QueueEngine(),
       _scrobbleTracker = scrobbleTracker ?? ScrobbleTracker() {
    _bindStreams();
    if (_player is MobileAudioPlayerService) {
      _player.setOnPrepareRequested(() async {
        await ensureQueuePreparedForExternalResume();
      });
    }
    if (_player is MediaKitPlayerService && _logger != null) {
      _player.attachLogger(_logger);
    }
    if (_player is MobileAudioPlayerService) {
      _player.bindMediaControls(
        onPlay: _handleMediaPlay,
        onPause: () => pause(),
        onSeek: (pos) => seek(pos),
        onNext: () => next(),
        onPrevious: () => previous(),
        onSkipToQueueItem: (index) => jumpToQueueIndex(index),
        onSetRepeatMode: (mode) => setRepeatMode(mode),
        onSetShuffleMode: (enabled) async {
          if (_state.queue.shuffled != enabled) {
            await toggleShuffle();
          }
        },
        onSeekBeforeOffset: _handleSeekBeforeOffset,
      );
    } else {
      _player.bindMediaControls(
        onNext: () => next(),
        onPrevious: () => previous(),
        onSeekBeforeOffset: _handleSeekBeforeOffset,
      );
    }
  }

  static bool _defaultFalse() => false;
  static bool _defaultTrue() => true;
  static double _defaultZero() => 0.0;
  static double _defaultReplayGainFallbackPreAmpDb() =>
      kReplayGainDefaultFallbackPreAmpDb;
  static AudioQualityPreset _defaultMobileQuality() => AudioQualityPreset.opus192;
  static NetworkCondition _defaultWifi() => NetworkCondition.wifi;

  static const int _maxRetries = 3;

  final PlayerService _player;
  final ServerConfig? Function() _getServer;
  final SubsonicClient? Function() _getClient;
  final AudioQualityPreset Function() _getQualityPreset;
  final AudioQualityPreset Function() _getMobileQualityPreset;
  final TranscodeProfileSelection? Function()? _getServerTranscodeProfile;
  final TranscodeProfileSelection? Function()? _getMobileServerTranscodeProfile;
  final ReplayGainMode Function() _getReplayGainMode;
  final double Function() _getReplayGainPreAmpDb;
  final double Function() _getReplayGainFallbackPreAmpDb;
  final bool Function() _getGaplessEnabled;
  final bool Function() _getSmartAlbumCrossfadeEnabled;
  final void Function(QueueUndoEvent event)? onQueueUndoAvailable;
  final QueueUndoBuffer _queueUndoBuffer;
  final AdaptiveQualityMonitor _adaptiveQuality;
  final LongFormEngine _longFormEngine;
  final AppPowerLifecycle _powerLifecycle;
  DateTime? _lastCleanPlaybackSampleAt;

  /// Throughput & stall-aware adaptive quality monitor (`#K-12`).
  AdaptiveQualityMonitor get adaptiveQualityMonitor => _adaptiveQuality;

  /// Long-form / audiobook auto-bookmarking & smart-rewind engine (`#K-11`).
  LongFormEngine get longFormEngine => _longFormEngine;

  final StreamController<QueueUndoEvent> _queueUndoCtrl =
      StreamController<QueueUndoEvent>.broadcast();

  /// Broadcast stream of [QueueUndoEvent]s fired whenever a destructive queue
  /// change pushes a snapshot onto the undo ring buffer.
  Stream<QueueUndoEvent> get queueUndoStream => _queueUndoCtrl.stream;

  /// Whether at least one previous queue snapshot is available to restore.
  bool get canUndoQueueChange => _queueUndoBuffer.canUndo;

  /// Number of snapshots currently stored in the bounded queue undo buffer.
  int get queueUndoDepth => _queueUndoBuffer.length;

  /// Read-only view of stored undo snapshots (oldest first, newest last).
  List<QueueSnapshot> get queueUndoHistory => _queueUndoBuffer.entries;
  final bool Function() _getAdaptiveQuality;
  final NetworkCondition Function() _getNetworkCondition;
  final bool Function() _getAutoExtendEnabled;
  final bool Function() _getSonicSimilarityEnabled;
  final bool Function() _getIndexBasedQueueEnabled;
  final bool Function() _getPlaybackReportEnabled;
  final bool Function() _getTranscodeOffsetEnabled;
  final String? Function(String trackId)? _getLocalAudioPath;
  final Track? Function(String trackId)? _getLocalTrackMetadata;
  final String? Function(Track track)? _getLocalCoverPath;
  final Future<void> Function(Uri uri, int sizeBucket)? _prefetchCoverArt;
  final Future<void> Function(String localFilePath)? _precacheCoverImage;
  final String? Function(
    String serverId,
    String trackId,
    String format,
    int maxBitRate,
  )? _getCachedAudioPath;
  final Future<String?> Function(
    String serverId,
    String trackId,
    String format,
    int maxBitRate,
    Uri uri,
    String fileExtension,
  )? _prefetchAudioStream;
  final void Function(Set<String> keys)? _setProtectedAudioCacheKeys;
  final Future<void> Function(Track track)? _prefetchLyrics;
  final void Function(String trackId)? _onLocalTrackPlayed;
  final String? Function(Track track)? _getPublicStreamUrl;
  final Future<String?> Function()? _loadLocalQueueJson;
  final Future<void> Function(String json)? _saveLocalQueueJson;
  final Future<void> Function()? _clearLocalQueueJson;
  final bool Function() _isOffline;
  final Future<void> Function({
    required String serverId,
    required String trackId,
    required int timestampMs,
    required bool submission,
  })? _enqueuePendingScrobble;
  final Future<List<PendingScrobbleEntry>> Function(String serverId)?
  _loadPendingScrobbles;
  final Future<void> Function(int id)? _deletePendingScrobble;
  final CastController? _cast;
  final Duration mixTimeout;
  final QueueEngine _queueEngine;
  final ScrobbleTracker _scrobbleTracker;
  final AppLogger? _logger;
  final List<Duration> retryBackoffs;
  final Duration stallWatchdogTimeout;
  final void Function(PlaybackState state)? _onStateChanged;

  PlaybackState _state = const PlaybackState();
  PlaybackState get state => _state;

  final StreamController<PlaybackState> _stateCtrl =
      StreamController<PlaybackState>.broadcast();
  Stream<PlaybackState> get stream => _stateCtrl.stream;

  Stream<List<double>> get visualizerBandsStream =>
      _player.visualizerBandsStream;
  bool get supportsRealVisualizer => _player.supportsRealVisualizer;
  Future<void> setVisualizerEnabled(bool enabled) {
    _visualizerReleaseTimer?.cancel();
    _visualizerReleaseTimer = null;
    _visualizerActive = enabled;
    return _player.setVisualizerEnabled(enabled);
  }

  int _visualizerRefCount = 0;
  bool _visualizerActive = false;
  Timer? _visualizerReleaseTimer;

  Future<void> acquireVisualizer() {
    _visualizerReleaseTimer?.cancel();
    _visualizerReleaseTimer = null;
    _visualizerRefCount++;
    if (!_visualizerActive) {
      _visualizerActive = true;
      return _player.setVisualizerEnabled(true);
    }
    return Future<void>.value();
  }

  Future<void> releaseVisualizer() {
    if (_visualizerRefCount <= 0) {
      _visualizerRefCount = 0;
      return Future<void>.value();
    }
    _visualizerRefCount--;
    if (_visualizerRefCount == 0 && _visualizerActive) {
      _visualizerReleaseTimer?.cancel();
      _visualizerReleaseTimer = Timer(const Duration(milliseconds: 250), () {
        _visualizerReleaseTimer = null;
        if (_disposed || _visualizerRefCount > 0 || !_visualizerActive) return;
        _visualizerActive = false;
        unawaited(_player.setVisualizerEnabled(false));
      });
    }
    return Future<void>.value();
  }

  List<AudioOutputDevice> get audioDevices => _player.audioDevices;
  Stream<List<AudioOutputDevice>> get audioDevicesStream =>
      _player.audioDevicesStream;
  String get selectedAudioDeviceId => _player.selectedAudioDeviceId;
  Future<void> setAudioDevice(String deviceId) =>
      _player.setAudioDevice(deviceId);

  EqualizerConfig _equalizerConfig = const EqualizerConfig.flat();
  EqualizerConfig get equalizerConfig => _equalizerConfig;
  Future<void> setEqualizer(EqualizerConfig config) {
    _equalizerConfig = config;
    return _player.setEqualizer(config);
  }

  AudioDspConfig _dspConfig = const AudioDspConfig();
  AudioDspConfig get dspConfig => _dspConfig;
  Future<void> setDspConfig(AudioDspConfig config) {
    _dspConfig = config;
    return _player.setDspConfig(config);
  }

  DateTime? _lastAbLoopSeekAt;

  /// Advances the 3-state A-B loop toggle at the current playback position:
  /// 1st tap sets point A, 2nd tap sets point B (swapping if B < A) and
  /// activates looping, 3rd tap clears the A-B loop.
  void toggleAbLoopPoint() {
    if (!_state.hasTrack) return;
    final next = computeNextAbLoopToggle(
      currentStart: _state.abLoopStart,
      currentEnd: _state.abLoopEnd,
      position: _state.position,
      duration: _state.duration,
    );
    setAbLoop(next.start, next.end);
  }

  /// Sets explicit A-B loop bounds (normalizing/swapping if needed) or clears
  /// the loop when both are `null`.
  void setAbLoop(Duration? start, Duration? end) {
    if (start == null && end == null) {
      clearAbLoop();
      return;
    }
    Duration? nextStart = start;
    Duration? nextEnd = end;
    if (start != null && end != null) {
      final normalized = normalizeAbLoopBounds(
        start,
        end,
        duration: _state.duration,
      );
      nextStart = normalized.start;
      nextEnd = normalized.end;
      _cancelDualDeckCrossfade();
    } else if (start != null) {
      nextStart = start.isNegative ? Duration.zero : start;
      nextEnd = null;
    }
    _lastAbLoopSeekAt = null;
    _emit(
      _state.copyWith(
        abLoopStart: nextStart,
        abLoopEnd: nextEnd,
        clearAbLoopStart: nextStart == null,
        clearAbLoopEnd: nextEnd == null,
      ),
    );
  }

  /// Clears any active or pending A-B loop points.
  void clearAbLoop() {
    _lastAbLoopSeekAt = null;
    if (_state.abLoopStart == null && _state.abLoopEnd == null) return;
    _emit(
      _state.copyWith(
        clearAbLoopStart: true,
        clearAbLoopEnd: true,
      ),
    );
  }

  void _maybeTriggerAbLoop(Duration pos) {
    if (!_state.playing || !_state.isAbLoopActive) return;
    final start = _state.abLoopStart!;
    final end = _state.abLoopEnd!;
    if (pos < end) return;
    final now = DateTime.now();
    if (_lastAbLoopSeekAt != null &&
        now.difference(_lastAbLoopSeekAt!) < const Duration(milliseconds: 250)) {
      return;
    }
    _lastAbLoopSeekAt = now;
    unawaited(seek(start));
  }

  final CrossfadeEngine _crossfadeEngine = CrossfadeEngine();
  double _crossfadeMultiplier = 1.0;
  double _sleepFadeMultiplier = 1.0;
  double _lastAppliedVolumeMultiplier = 1.0;
  Timer? _crossfadeRampTimer;
  DateTime? _crossfadeAnchorAt;
  Duration _crossfadeAnchorPos = Duration.zero;
  DateTime? _autoAdvanceAt;
  Duration _autoAdvancePrevPos = Duration.zero;
  DateTime? _lastRepeatOneWrapAt;
  String? _lastPreloadedWebUid;
  String? _dualDeckPreparedUid;
  String? _dualDeckPreparingUid;
  String? _dualDeckFailedUid;
  int _dualDeckPreparedIndex = -1;
  bool _dualDeckOverlapActive = false;
  bool _dualDeckCommitting = false;
  int _dualDeckGen = 0;
  bool _mayHavePendingScrobbles = true;
  Future<int>? _flushScrobblesInFlight;
  final Map<String, ReplayGainInfo> _replayGainCache = {};
  final Set<String> _replayGainCheckedIds = {};
  final Map<String, Future<ReplayGainInfo?>> _replayGainInFlight = {};
  static const int _maxReplayGainCacheEntries = 2000;
  static const Duration _replayGainFetchTimeout = Duration(milliseconds: 1500);
  Future<void>? _pendingHydration;
  int _jumpOpSeq = 0;
  bool _resumingServerQueueSync = false;
  int get crossfadeSeconds => _crossfadeEngine.crossfadeSeconds;
  bool? _smartAlbumCrossfadeOverride;
  bool get smartAlbumCrossfadeEnabled =>
      _smartAlbumCrossfadeOverride ?? _getSmartAlbumCrossfadeEnabled();

  /// Enables or disables album-aware smart crossfade (auto-bypassing
  /// crossfade between consecutive tracks of the same album).
  Future<void> setSmartAlbumCrossfadeEnabled(bool enabled) async {
    _smartAlbumCrossfadeOverride = enabled;
    if (_crossfadeEngine.isEnabled) {
      if (!_hasNextTrackForCrossfade()) {
        _cancelDualDeckCrossfade(resetActiveMultiplier: false);
        if (_crossfadeEngine.isFadingOut) {
          _stopCrossfadeRampTimer();
          _crossfadeMultiplier = _crossfadeEngine.reset();
        }
      } else if (_state.playing && !_isCasting) {
        _updateCrossfadeForPosition(_state.position);
      }
      await _syncEffectiveVolumeMultiplierAsync();
    }
  }
  Future<void> setCrossfadeSeconds(int seconds) async {
    _crossfadeMultiplier = _crossfadeEngine.setCrossfadeSeconds(seconds);
    if (seconds <= 0) {
      _cancelDualDeckCrossfade(resetActiveMultiplier: false);
    }
    if (seconds > 0) {
      if (_canUseDualDeckCrossfade) {
        _stopCrossfadeRampTimer();
        if (_state.playing) {
          _updateCrossfadeForPosition(_state.position);
        }
      } else {
        _crossfadeMultiplier = _crossfadeEngine.computeMultiplier(
          position: _state.position,
          duration: _state.duration,
          allowFadeOut: _hasNextTrackForCrossfade(),
        );
        if ((_crossfadeEngine.isFadingIn || _crossfadeEngine.isFadingOut) &&
            _state.playing &&
            !_state.buffering &&
            !_isCasting) {
          _crossfadeAnchorPos = _state.position;
          _crossfadeAnchorAt = DateTime.now();
          _ensureCrossfadeRampTimer();
        } else {
          _stopCrossfadeRampTimer();
        }
      }
    } else {
      _stopCrossfadeRampTimer();
    }
    await _syncEffectiveVolumeMultiplierAsync();
  }

  /// User's chosen playback speed (`0.5`..`2.0`, default `1.0`), preserved
  /// while multi-device shared sessions temporarily lock effective speed to `1.0x`.
  double _userPlaybackSpeed = 1.0;

  /// Effective playback speed (`0.5`..`2.0`, default `1.0`).
  double get playbackSpeed => _state.playbackSpeed;

  /// True when an active multi-device shared session (`totalListenerCount > 1`)
  /// locks playback speed to `1.0x`.
  bool get isPlaybackSpeedLockedBySession =>
      _state.isPlaybackSpeedLockedBySession;

  bool get _shouldLockPlaybackSpeed =>
      (_sharedSession?.state.session?.totalListenerCount ?? 0) > 1;

  Future<void> _syncSessionPlaybackSpeedLock() async {
    if (_disposed) return;
    final shouldLock = _shouldLockPlaybackSpeed;
    final targetSpeed = shouldLock ? 1.0 : _userPlaybackSpeed;
    final needsPllReset = !shouldLock && (_pllAppliedSpeed - 1.0).abs() > 1e-4;
    final stateChanged =
        _state.isPlaybackSpeedLockedBySession != shouldLock ||
        (_state.playbackSpeed - targetSpeed).abs() >= 1e-6;
    if (stateChanged || needsPllReset) {
      if (needsPllReset || !shouldLock) {
        _syncDriftPllTimer?.cancel();
        _syncDriftPllTimer = null;
        _pllSmoothedDriftMs = null;
        _pllAppliedSpeed = 1.0;
      }
      if (stateChanged) {
        _emit(
          _state.copyWith(
            playbackSpeed: targetSpeed,
            isPlaybackSpeedLockedBySession: shouldLock,
          ),
        );
      }
      if (!_isCasting) {
        _pllAppliedSpeed = shouldLock ? 1.0 : _pllAppliedSpeed;
        await _player.setPlaybackSpeed(targetSpeed);
      }
    }
  }

  /// Sets playback speed clamped to `0.5x`..`2.0x`.
  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.isFinite ? speed.clamp(0.5, 2.0) : 1.0;
    if (_shouldLockPlaybackSpeed) {
      await _syncSessionPlaybackSpeedLock();
      return;
    }
    _userPlaybackSpeed = clamped;
    if ((clamped - _state.playbackSpeed).abs() < 1e-6) return;
    _logger?.info('[player] Playback speed -> ${clamped.toStringAsFixed(2)}x');
    _emit(_state.copyWith(playbackSpeed: clamped));
    if (!_disposed && !_isCasting) {
      await _player.setPlaybackSpeed(clamped);
    }
  }

  SleepTimerState get sleepTimerState => _state.sleepTimer;

  late final SleepTimer _sleepTimer = SleepTimer(
    onStateChanged: (next) {
      _emit(_state.copyWith(sleepTimer: next));
    },
    onFadeMultiplierChanged: (mult) {
      _sleepFadeMultiplier = mult;
      _syncEffectiveVolumeMultiplier();
    },
    onExpired: _onSleepTimerExpired,
  );

  final List<StreamSubscription<Object?>> _subs = [];
  final Map<String, ResolvedQuality> _resolvedQualityByUid = {};
  final Set<String> _preResolvedNextUids = {};
  final Set<String> _offsetSourceUids = {};
  final Set<String> _cachedAudioUids = {};
  final Map<String, String> _audioCacheKeyByUid = {};
  Set<String> _lastProtectedAudioCacheKeys = const <String>{};
  final Set<String> _prefetchedLyricsTrackIds = {};
  Timer? _audioPrefetchTimer;
  bool _audioPrefetchDeferredForBuffering = false;

  int _suppressIndexSyncDepth = 0;
  String? _pendingJumpTargetUid;
  String? _pendingJumpPrevUid;
  DateTime? _pendingJumpSetAt;
  static const Duration _pendingJumpGuardWindow = Duration(seconds: 2);
  bool _recoveringError = false;
  bool _inRetryOpenPlaylist = false;
  String? _deferredRecoveryError;
  bool _wasCastConnected = false;
  bool _localPlayerHasQueue = false;
  bool _castQueueDirtyForLocal = false;
  Duration _lastCastPosition = Duration.zero;
  bool _lastCastWasPlaying = false;
  int? _lastCastTrackIndex;
  int _retryCount = 0;
  String? _retryTrackUid;
  bool _disposed = false;
  int _mixRequestId = 0;
  int _serverEpoch = 0;
  int _queueMutationSeq = 0;
  int _qualityHandoffGen = 0;
  Duration _activeStartOffset = Duration.zero;
  Duration _lastObservedPosition = Duration.zero;
  bool _reanchoringSeek = false;
  Completer<void>? _reanchorDone;
  bool _directSeekInFlight = false;
  Duration? _pendingSeekTarget;
  DateTime? _pendingSeekAt;
  String? _pendingSeekTrackId;
  Duration? _queuedReanchorTarget;
  String? _queuedReanchorUid;
  bool? _queuedReanchorPlayOverride;
  DateTime? _suppressInterruptedErrorsUntil;
  bool _extendingQueue = false;
  bool _queueDirtyForServerSync = false;
  Duration? _pendingResumePos;
  Timer? _queueSyncTimer;
  LifecycleAwarePeriodicTimer? _periodicSyncTimer;
  Timer? _stallWatchdogTimer;
  Duration _stallLastPos = Duration.zero;
  SharedSessionController? _sharedSession;
  StreamSubscription<SharedSessionState>? _sharedSessionSub;
  int _applyingSharedSessionDepth = 0;
  bool get _applyingSharedSession => _applyingSharedSessionDepth > 0;
  bool _inForeignSharedSession = false;
  double? _localVolumeBeforeRemote;
  double? _localVolumeBeforeCast;
  double? _lastKnownServerDeviceVolume;
  String? _lastKnownServerDeviceVolumeSessionId;
  Timer? _remoteSessionPosTimer;
  Timer? _scheduledPlayTimer;
  Timer? _autoAdvanceSessionFallbackTimer;
  Timer? _syncDriftPllTimer;
  double _pllAppliedSpeed = 1.0;
  double? _pllSmoothedDriftMs;
  DateTime? _lastPositionTickAt;
  DateTime? _pllWarmupUntil;
  int _scheduledPlayRev = 0;
  int _applySharedSessionSeq = 0;
  int _latestAppliedSessionRev = -1;
  String? _latestAppliedSessionId;
  bool? _lastLocalSessionPlaying;
  DateTime? _lastLocalSessionPlayingAt;
  bool? _lastSentSessionPlaying;
  bool _userPausedDuringSessionStart = false;
  int _coordinatingSessionStartDepth = 0;
  bool _reconcilingShuffleQueue = false;
  ({QueueState queue, List<PlaybackTrackSource> sources, int seq})?
  _pendingShuffleReconcile;
  Completer<void>? _shuffleReconcileDone;

  bool _needsMultiDeviceSync(SharedSession? s) =>
      s != null &&
      (s.activeOutputDevices.length > 1 ||
          s.isFederated ||
          s.remoteDeviceCount > 0);

  bool get _isInPlaceLoopMode =>
      _state.queue.repeatMode == RepeatMode.one ||
      (_state.queue.repeatMode == RepeatMode.all &&
          _state.queue.items.length == 1);

  bool get _shouldCoordinateMultiDeviceStart =>
      _inSharedSession &&
      !_applyingSharedSession &&
      !_isRemoteSessionControlling &&
      !_isCasting &&
      _needsMultiDeviceSync(_sharedSession?.state.session);

  bool get _isCasting => _cast?.state.isConnected == true;
  bool get _isRemoteSessionControlling =>
      _sharedSession?.state.isRemoteControlling == true;

  /// The device's own local playback volume, preserved even while displaying
  /// another device's or Cast receiver's volume.
  double get localVolume =>
      _localVolumeBeforeCast ?? _localVolumeBeforeRemote ?? _state.volume;
  bool get _inSharedSession => _sharedSession?.state.isInSession == true;
  bool get _isGuestSharedSession =>
      _sharedSession?.state.isGuestSession == true;

  /// Prefix for standalone local audio files opened directly from disk
  /// ("Open With" / local file picker).
  static const String localTrackIdPrefix = 'local:';

  /// Returns `true` when [trackId] refers to a standalone local audio file
  /// that is not backed by a Subsonic server.
  static bool isLocalFileTrackId(String trackId) =>
      trackId.startsWith(localTrackIdPrefix);

  /// Common audio file extensions recognized for standalone local playback.
  static const Set<String> supportedLocalAudioExtensions = {
    'mp3',
    'flac',
    'ogg',
    'oga',
    'opus',
    'm4a',
    'm4b',
    'aac',
    'wav',
    'aif',
    'aiff',
    'alac',
    'wma',
    'wv',
    'ape',
    'dsf',
    'dff',
    'mp4',
    'webm',
    'mka',
  };

  /// Returns `true` if [pathOrUri] looks like a supported local audio file path.
  static bool isSupportedLocalAudioPath(String pathOrUri) {
    final normalized = normalizeLocalFilePath(pathOrUri);
    if (normalized.isEmpty) return false;
    final ext = _extractExtension(normalized);
    return ext.isNotEmpty && supportedLocalAudioExtensions.contains(ext);
  }

  /// Normalizes a local file path or `file://` URI into a clean filesystem path.
  static String normalizeLocalFilePath(String rawPath) {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('file://')) {
      try {
        return Uri.parse(trimmed).toFilePath();
      } catch (_) {
        return trimmed.substring('file://'.length);
      }
    }
    return trimmed;
  }

  static String _extractExtension(String path) {
    final slash = max(path.lastIndexOf('/'), path.lastIndexOf('\\'));
    final base = slash >= 0 ? path.substring(slash + 1) : path;
    final dot = base.lastIndexOf('.');
    if (dot <= 0 || dot == base.length - 1) return '';
    return base.substring(dot + 1).toLowerCase();
  }

  /// Builds a lightweight [Track] representing a standalone local audio file.
  static Track buildLocalFileTrack(String rawPath) {
    final normalized = normalizeLocalFilePath(rawPath);
    final slash = max(normalized.lastIndexOf('/'), normalized.lastIndexOf('\\'));
    final fileName = slash >= 0 ? normalized.substring(slash + 1) : normalized;
    final dot = fileName.lastIndexOf('.');
    final title = (dot > 0 ? fileName.substring(0, dot) : fileName).trim();
    final ext = (dot > 0 && dot < fileName.length - 1)
        ? fileName.substring(dot + 1).toLowerCase()
        : '';
    var parentFolder = '';
    if (slash > 0) {
      final parentPath = normalized.substring(0, slash);
      final parentSlash = max(
        parentPath.lastIndexOf('/'),
        parentPath.lastIndexOf('\\'),
      );
      parentFolder = parentSlash >= 0
          ? parentPath.substring(parentSlash + 1)
          : parentPath;
    }
    return Track(
      id: '$localTrackIdPrefix$normalized',
      title: title.isNotEmpty ? title : normalized,
      artist: 'Local File',
      album: parentFolder,
      suffix: ext,
      duration: 0,
    );
  }

  /// External direct stream URLs registered for live streams such as
  /// Internet Radio stations (`radio:<stationId>`).
  final Map<String, String> _externalStreamUrlByTrackId = {};

  /// Standalone local audio file paths registered for `local:<path>` tracks.
  final Map<String, String> _localFilePathByTrackId = {};

  String? _resolveStandaloneLocalPath(Track track) {
    if (kIsWeb || !isLocalFileTrackId(track.id)) return null;
    final registered = _localFilePathByTrackId[track.id];
    if (registered != null && registered.isNotEmpty) return registered;
    final derived = track.id.substring(localTrackIdPrefix.length).trim();
    return derived.isNotEmpty ? derived : null;
  }

  /// Resolves an external (non-saved-server) stream URL for [track], preferring
  /// active Temporary Guest Listen-Along session streams, then registered
  /// direct streams (e.g. Internet Radio), then public share links.
  String? _resolveExternalStreamUrl(Track track) {
    final guestState = _sharedSession?.state;
    if (guestState != null && guestState.isGuestSession) {
      final guestUri = guestState.guestStreamUriForTrack(track.id);
      if (guestUri != null) return guestUri.toString();
    }
    final registered = _externalStreamUrlByTrackId[track.id];
    if (registered != null && registered.isNotEmpty) return registered;
    return _getPublicStreamUrl?.call(track);
  }
  bool get _canControlSharedPlayback =>
      !_inSharedSession ||
      _applyingSharedSession ||
      (_sharedSession?.state.canControlPlayback ?? true);
  bool get _canEditSharedQueue =>
      !_inSharedSession ||
      _applyingSharedSession ||
      (_sharedSession?.state.canEditQueue ?? true);

  /// Updates the `starred` state of any matching track in the active queue
  /// so external surfaces (CarPlay, Android Auto, player UI) reflect toggles
  /// without reloading playback.
  void updateTrackStarred(String trackId, bool starred) {
    if (_disposed || trackId.isEmpty) return;
    var changed = false;
    Track updateTrack(Track t) {
      if (t.id != trackId) return t;
      final nextStarred = starred
          ? (t.starred.isNotEmpty
                ? t.starred
                : DateTime.now().toUtc().toIso8601String())
          : '';
      if (nextStarred == t.starred) return t;
      changed = true;
      return t.copyWith(starred: nextStarred);
    }

    final nextItems = [
      for (final item in _state.queue.items)
        QueueItem(uid: item.uid, track: updateTrack(item.track)),
    ];
    final nextOriginal = [
      for (final item in _state.queue.originalItems)
        QueueItem(uid: item.uid, track: updateTrack(item.track)),
    ];
    if (!changed) return;
    if (_player is MobileAudioPlayerService) {
      _player.updateTrackStarred(trackId, starred);
    }
    _emit(
      _state.copyWith(
        queue: _state.queue.copyWith(
          items: List<QueueItem>.unmodifiable(nextItems),
          originalItems: List<QueueItem>.unmodifiable(nextOriginal),
        ),
      ),
    );
  }

  /// Updates the `userRating` (0..5) of any matching track in the active queue.
  void updateTrackRating(String trackId, int rating) {
    if (_disposed || trackId.isEmpty) return;
    final clamped = rating.clamp(0, 5);
    final nextRating = clamped > 0 ? clamped : null;
    var changed = false;
    Track updateTrack(Track t) {
      if (t.id != trackId) return t;
      if (t.userRating == nextRating) return t;
      changed = true;
      return nextRating == null
          ? t.copyWith(clearUserRating: true)
          : t.copyWith(userRating: nextRating);
    }

    final nextItems = [
      for (final item in _state.queue.items)
        QueueItem(uid: item.uid, track: updateTrack(item.track)),
    ];
    final nextOriginal = [
      for (final item in _state.queue.originalItems)
        QueueItem(uid: item.uid, track: updateTrack(item.track)),
    ];
    if (!changed) return;
    _emit(
      _state.copyWith(
        queue: _state.queue.copyWith(
          items: List<QueueItem>.unmodifiable(nextItems),
          originalItems: List<QueueItem>.unmodifiable(nextOriginal),
        ),
      ),
    );
  }

  /// Attaches or detaches the [SharedSessionController] for bidirectional
  /// session sync and remote-control mode.
  void attachSharedSession(SharedSessionController? session) {
    if (identical(_sharedSession, session)) return;
    unawaited(_sharedSessionSub?.cancel());
    _sharedSessionSub = null;
    _sharedSession?.unbindPlaybackBridge();
    _remoteSessionPosTimer?.cancel();
    _remoteSessionPosTimer = null;
    _cancelSharedSessionDriftTimers();
    _inForeignSharedSession = false;
    final restoredLocalVol = _localVolumeBeforeRemote;
    _localVolumeBeforeRemote = null;
    _lastKnownServerDeviceVolume = null;
    _lastKnownServerDeviceVolumeSessionId = null;
    _sharedSession = session;
    session?.bindPlaybackBridge(
      onApplyRemoteSession: _applySharedSessionState,
      onSessionLeft: _onSharedSessionLeft,
      onRecoverAutoSession: () => ensureAutoSessionForLocalPlayback(),
    );
    if (session != null) {
      _sharedSessionSub = session.stream.listen((_) {
        unawaited(_syncSessionPlaybackSpeedLock());
      });
    }
    if (!_disposed &&
        !_isCasting &&
        ((!_player.playing && _state.playing) || restoredLocalVol != null)) {
      _emit(
        _state.copyWith(
          playing: !_player.playing && _state.playing ? false : _state.playing,
          volume: restoredLocalVol ?? _state.volume,
        ),
      );
    }
    unawaited(_syncSessionPlaybackSpeedLock());
  }

  static String _repeatModeToWire(RepeatMode mode) => switch (mode) {
    RepeatMode.off => 'off',
    RepeatMode.one => 'one',
    RepeatMode.all => 'all',
  };

  static RepeatMode _repeatModeFromWire(String mode) =>
      switch (mode.trim().toLowerCase()) {
        'one' => RepeatMode.one,
        'all' => RepeatMode.all,
        _ => RepeatMode.off,
      };

  void _syncProtectedAudioCacheKeys() {
    final setter = _setProtectedAudioCacheKeys;
    if (setter == null || _disposed) return;
    final keys = <String>{};
    final queue = _state.queue;
    final currentItem = queue.currentItem;
    final server = _getServer();

    void addForItem(QueueItem item) {
      final recorded = _audioCacheKeyByUid[item.uid];
      if (recorded != null && recorded.isNotEmpty) {
        keys.add(recorded);
      }
      if (server != null) {
        final quality =
            _resolvedQualityByUid[item.uid] ??
            resolveEffectiveQuality(
              _getQualityPreset(),
              item.track,
              mobilePreset: _getMobileQualityPreset(),
              serverProfile: _getServerTranscodeProfile?.call(),
              mobileServerProfile: _getMobileServerTranscodeProfile?.call(),
              adaptiveQuality: _getAdaptiveQuality(),
              network: _getNetworkCondition(),
            );
        if (quality.source == PlaybackSource.stream) {
          final reqFormat = (quality.requestFormat ?? '').isNotEmpty
              ? quality.requestFormat!
              : 'raw';
          final reqBitrate = quality.requestMaxBitRate ?? 0;
          keys.add(
            AudioStreamCache.computeCacheKey(
              serverId: server.id,
              trackId: item.track.id,
              format: reqFormat,
              maxBitRate: reqBitrate,
            ),
          );
        }
      }
    }

    if (currentItem != null) {
      addForItem(currentItem);
      final idx = queue.currentIndex;
      final total = queue.items.length;
      if (idx >= 0 && total > 1) {
        final nextIdx = idx + 1 < total
            ? idx + 1
            : (queue.repeatMode == RepeatMode.all ? 0 : -1);
        if (nextIdx >= 0 && nextIdx != idx) {
          final nextItem = queue.items[nextIdx];
          if (_audioCacheKeyByUid.containsKey(nextItem.uid) ||
              _preResolvedNextUids.contains(nextItem.uid)) {
            addForItem(nextItem);
          }
        }
      }
    }

    if (setEquals(_lastProtectedAudioCacheKeys, keys)) return;
    _lastProtectedAudioCacheKeys = keys;
    setter(keys);
  }

  void _emit(PlaybackState next) {
    if (_disposed) return;
    final prevTrackId = _state.currentTrack?.id;
    final prevItemUid = _state.queue.currentItem?.uid;
    final prevStarred = _state.currentTrack?.starred.isNotEmpty ?? false;
    final prevShuffled = _state.queue.shuffled;
    final nextTrackId = next.currentTrack?.id;
    final nextItemUid = next.queue.currentItem?.uid;
    final trackChanged =
        (prevItemUid != null && nextItemUid != prevItemUid) ||
        (prevTrackId != null && nextTrackId != prevTrackId);
    final effectiveNext =
        (trackChanged && (next.abLoopStart != null || next.abLoopEnd != null))
            ? next.copyWith(clearAbLoopStart: true, clearAbLoopEnd: true)
            : next;
    if (trackChanged) {
      _lastAbLoopSeekAt = null;
    }
    _state = effectiveNext;
    final nextStarred = effectiveNext.currentTrack?.starred.isNotEmpty ?? false;
    final nextShuffled = effectiveNext.queue.shuffled;
    if (nextTrackId != prevTrackId || nextStarred != prevStarred) {
      _player.setCurrentTrackStarred(nextStarred);
    }
    if (nextItemUid != prevItemUid || nextTrackId != prevTrackId) {
      _syncProtectedAudioCacheKeys();
    }
    if (nextShuffled != prevShuffled) {
      _player.setShuffleModeEnabled(nextShuffled);
    }
    if (!_stateCtrl.isClosed) {
      _stateCtrl.add(effectiveNext);
    }
    _onStateChanged?.call(effectiveNext);
  }

  void _bindStreams() {
    _subs.add(
      _player.playingStream.listen((playing) {
        if (_isCasting || _isRemoteSessionControlling || _reanchoringSeek) {
          return;
        }
        final wasPlaying = _state.playing;
        _emit(_state.copyWith(playing: playing));
        if (playing != wasPlaying) {
          _logger?.info(
            '[player] State -> ${playing ? 'playing' : 'paused'} '
            '(track=${_state.currentTrack?.id ?? 'none'}, '
            'pos=${_formatDuration(_state.position)})',
          );
          if (_inSharedSession &&
              !_applyingSharedSession &&
              !_isRemoteSessionControlling &&
              _canControlSharedPlayback &&
              _suppressIndexSyncDepth == 0 &&
              _coordinatingSessionStartDepth == 0 &&
              !_reanchoringSeek &&
              !_recoveringError) {
            final recentlySentSame =
                _lastLocalSessionPlaying == playing &&
                _lastLocalSessionPlayingAt != null &&
                DateTime.now().difference(_lastLocalSessionPlayingAt!) <
                    const Duration(milliseconds: 500);
            final serverPlaying = _sharedSession?.state.session?.playing;
            final needsSync =
                serverPlaying != playing ||
                (_lastSentSessionPlaying != null &&
                    _lastSentSessionPlaying != playing);
            if (!recentlySentSame && needsSync) {
              _lastLocalSessionPlaying = playing;
              _lastLocalSessionPlayingAt = DateTime.now();
              _lastSentSessionPlaying = playing;
              unawaited(
                _sharedSession!.sendCommand(playing ? 'play' : 'pause'),
              );
            }
          }
        }
        if (playing) {
          // Do NOT reset `_retryCount` here when `playing` transitions to true:
          // libmpv / media_kit emits `playing=true` synchronously when
          // `openPlaylist(..., play: true)` begins, *before* the HTTP stream
          // headers or audio format are probed. Resetting `_retryCount` here
          // turns fatal stream errors (e.g. HTTP 401/403 or Subsonic error JSON)
          // into an infinite 1-second retry loop. Recovery is confirmed in
          // `positionStream` once actual audio playback advances.
          if (_pendingResumePos != null && _state.duration > Duration.zero) {
            final pending = _pendingResumePos!;
            final useReanchor =
                pending.inSeconds > 0 &&
                _isCurrentTrackTranscoded() &&
                _canUseTranscodeOffset();
            final canApplyNow = useReanchor || _player.isStreamSeekable;
            if (canApplyNow) {
              _pendingResumePos = null;
              final liveSession = _sharedSession?.state.session;
              final liveTarget =
                  (_inSharedSession &&
                      liveSession != null &&
                      liveSession.playing &&
                      (_sharedSession?.state.isOutputActive ?? false))
                  ? _freshSessionPosition(
                      liveSession,
                      _state.duration,
                      _sharedSession!.currentEstimatedServerNowMs(),
                    )
                  : pending;
              final clamped =
                  liveTarget > _state.duration ? _state.duration : liveTarget;
              if (useReanchor) {
                unawaited(_handleSeekBeforeOffset(clamped));
              } else {
                unawaited(_player.seek(clamped));
              }
            }
          }
          _queueDirtyForServerSync = true;
          _handleProgressTick(playing: true, position: _state.position);
          _ensurePeriodicQueueSync();
          _syncStallWatchdog();
          _syncSharedSessionPll();
        } else {
          _stopCrossfadeRampTimer();
          _cancelDualDeckCrossfade();
          _cancelPeriodicQueueSync();
          _cancelStallWatchdog();
          _resetSharedSessionPll();
          if (_queueDirtyForServerSync) {
            unawaited(syncQueueToServer());
          }
        }
      }),
    );

    _subs.add(
      _player.bufferingStream.listen((buffering) {
        if (_isCasting || _isRemoteSessionControlling) return;
        if (buffering) {
          _stopCrossfadeRampTimer();
        }
        _emit(_state.copyWith(buffering: buffering));
        _syncStallWatchdog();
        if (!buffering && _audioPrefetchDeferredForBuffering) {
          _audioPrefetchDeferredForBuffering = false;
          _audioPrefetchTimer?.cancel();
          _audioPrefetchTimer = null;
          final curQueue = _state.queue;
          _runAudioPrefetch(curQueue);
          _prefetchUpcomingLyrics(curQueue);
        }
      }),
    );

    _subs.add(
      _player.durationStream.listen((dur) {
        if (_isCasting || _isRemoteSessionControlling) return;
        final trackDur = _state.currentTrack != null
            ? _trackDuration(_state.currentTrack!)
            : Duration.zero;
        final Duration effectiveDur;
        if (_activeStartOffset > Duration.zero && trackDur > Duration.zero) {
          effectiveDur = trackDur;
        } else if (_activeStartOffset == Duration.zero &&
            dur > Duration.zero &&
            (trackDur == Duration.zero ||
                (dur - trackDur).abs() <= const Duration(seconds: 5))) {
          effectiveDur = dur;
        } else if (_isCurrentTrackTranscoded() && trackDur > Duration.zero) {
          effectiveDur = trackDur;
        } else {
          effectiveDur = dur > Duration.zero ? dur : trackDur;
        }
        if (effectiveDur > Duration.zero) {
          _scrobbleTracker.updateDuration(effectiveDur);
          final pending = _pendingResumePos;
          if (pending != null) {
            final useReanchor =
                pending.inSeconds > 0 &&
                _isCurrentTrackTranscoded() &&
                _canUseTranscodeOffset();
            final canApplyNow = useReanchor || _player.isStreamSeekable;
            if (canApplyNow) {
              _pendingResumePos = null;
              final liveSession = _sharedSession?.state.session;
              final liveTarget =
                  (_inSharedSession &&
                      liveSession != null &&
                      liveSession.playing &&
                      (_sharedSession?.state.isOutputActive ?? false))
                  ? _freshSessionPosition(
                      liveSession,
                      effectiveDur,
                      _sharedSession!.currentEstimatedServerNowMs(),
                    )
                  : pending;
              final clamped =
                  liveTarget > effectiveDur ? effectiveDur : liveTarget;
              _emit(_state.copyWith(duration: effectiveDur, position: clamped));
              unawaited(() async {
                try {
                  if (useReanchor) {
                    await _handleSeekBeforeOffset(clamped);
                  } else {
                    await _player.seek(clamped);
                  }
                } catch (e) {
                  _logger?.warn('[player] Pending resume seek failed: $e');
                }
              }());
              return;
            }
          }
        }
        _emit(_state.copyWith(duration: effectiveDur));
      }),
    );

    _subs.add(
      _player.bufferStream.listen((buf) {
        if (_isCasting || _isRemoteSessionControlling || _reanchoringSeek) return;
        _emit(_state.copyWith(buffer: buf));
      }),
    );

    _subs.add(
      _player.positionStream.listen((pos) {
        if (_isCasting ||
            _isRemoteSessionControlling ||
            _reanchoringSeek ||
            _recoveringError) {
          return;
        }
        if (_state.playing &&
            !_inRetryOpenPlaylist &&
            pos > Duration.zero &&
            _retryCount > 0) {
          final recoveredRetries = _retryCount;
          _retryCount = 0;
          _retryTrackUid = null;
          _logger?.info(
            '[player] Playback recovered after $recoveredRetries retry attempt(s)',
          );
          if (_state.retryAttempt != 0) {
            _emit(_state.copyWith(retryAttempt: 0));
          }
        }
        if (_autoAdvanceAt != null) {
          if (DateTime.now().difference(_autoAdvanceAt!) <
                  const Duration(milliseconds: 1200) &&
              _autoAdvancePrevPos > const Duration(seconds: 4) &&
              pos >= const Duration(seconds: 3) &&
              (pos - _autoAdvancePrevPos).abs() < const Duration(seconds: 3)) {
            return;
          }
          _autoAdvanceAt = null;
        }
        final seekTarget = _pendingSeekTarget;
        if (seekTarget != null) {
          final sameTrack = _pendingSeekTrackId == _state.currentTrack?.id;
          final nearTarget =
              (pos - seekTarget).abs() <= const Duration(milliseconds: 1500);
          final expired =
              !_directSeekInFlight &&
              _pendingSeekAt != null &&
              DateTime.now().difference(_pendingSeekAt!) >
                  const Duration(milliseconds: 800);
          if (!sameTrack || nearTarget || expired) {
            _pendingSeekTarget = null;
            _pendingSeekAt = null;
            _pendingSeekTrackId = null;
          } else {
            return;
          }
        }
        final pending = _pendingResumePos;
        if (pending != null) {
          if (pos >= pending - const Duration(milliseconds: 250)) {
            _pendingResumePos = null;
          } else {
            if (_state.playing &&
                pending.inSeconds > 0 &&
                _isCurrentTrackTranscoded() &&
                _canUseTranscodeOffset()) {
              _pendingResumePos = null;
              final clamped =
                  _state.duration > Duration.zero && pending > _state.duration
                      ? _state.duration
                      : pending;
              unawaited(_handleSeekBeforeOffset(clamped));
            }
            return;
          }
        }
        final prevPos = _lastObservedPosition;
        _lastObservedPosition = pos;
        _lastPositionTickAt = DateTime.now();
        if (pos != _stallLastPos) {
          _stallLastPos = pos;
          if (_stallWatchdogTimer != null) {
            _cancelStallWatchdog();
            _syncStallWatchdog();
          }
        }
        if (_isInPlaceLoopMode &&
            _activeStartOffset > Duration.zero &&
            _state.playing &&
            _state.duration > _activeStartOffset + const Duration(seconds: 10) &&
            prevPos >= _state.duration - const Duration(seconds: 3) &&
            pos >= _activeStartOffset &&
            pos < _activeStartOffset + const Duration(seconds: 2)) {
          _onInPlaceTrackLooped();
          unawaited(_handleSeekBeforeOffset(Duration.zero));
          return;
        }
        if (_isInPlaceLoopMode &&
            _state.playing &&
            _state.duration > const Duration(seconds: 2) &&
            _pendingSeekTarget == null &&
            !_directSeekInFlight &&
            prevPos >= _state.duration - const Duration(seconds: 4) &&
            prevPos > pos + const Duration(seconds: 1) &&
            pos < const Duration(seconds: 2)) {
          _onInPlaceTrackLooped();
        }
        _emit(_state.copyWith(position: pos));
        _maybeTriggerAbLoop(pos);
        _updateCrossfadeForPosition(pos);
        _handleProgressTick(playing: _state.playing, position: pos);
        _recordAdaptiveCleanPlaybackTick();
        final activeLongFormTrack = _state.currentTrack;
        if (activeLongFormTrack != null && _state.playing) {
          unawaited(
            _longFormEngine.onTrackPositionUpdated(
              activeLongFormTrack,
              pos,
              knownDuration: _state.duration,
            ),
          );
        }
        final inSyncedSession =
            _sharedSession?.state.shouldShowStatusStrip == true;
        if (kIsWeb &&
            _state.playing &&
            (inSyncedSession ||
                pos.inSeconds >= 3 ||
                (_state.duration > Duration.zero &&
                    (_state.duration - pos).inSeconds <= 15))) {
          _preloadNextWebTrack();
        }
        _maybePreResolveNext(pos);
      }),
    );

    _subs.add(
      _player.audioBitrateStream.listen((kbps) {
        _emit(_state.copyWith(measuredAudioBitrate: kbps));
        if (kbps != null && kbps > 0 && _canApplyAdaptiveQuality()) {
          final transition = _adaptiveQuality.recordThroughputSample(kbps);
          if (transition.changed) {
            _logger?.warn(
              '[adaptive-quality] Throughput downgrade '
              '${transition.previousPreset.id} -> ${transition.nextPreset.id} '
              '(measured=${kbps.toStringAsFixed(0)}kbps)',
            );
            unawaited(applyPlaybackPreferences(qualityChanged: true));
          }
        }
      }),
    );

    _subs.add(
      _player.indexStream.listen((event) {
        if (_suppressIndexSyncDepth > 0) return;
        _onEngineIndexChanged(event);
      }),
    );

    _subs.add(
      _player.completedStream.listen((completed) {
        if (completed && _state.currentTrack != null) {
          unawaited(
            _longFormEngine.onTrackCompleted(
              _state.currentTrack!,
              knownDuration: _state.duration,
            ),
          );
        }
        if (completed &&
            _state.sleepTimerMode == SleepTimerMode.endOfTrack) {
          unawaited(_triggerEndOfTrackSleep());
          return;
        }
        if (completed &&
            _state.sleepTimerMode == SleepTimerMode.endOfAlbum) {
          final nextTrack = _nextTrackForAlbumCheck();
          if (_isEndOfAlbumTransition(_state.currentTrack, nextTrack)) {
            unawaited(_triggerEndOfAlbumSleep());
            return;
          }
        }
        if (completed && _dualDeckOverlapActive && !_dualDeckCommitting) {
          final target = _nextCrossfadeTarget();
          if (target != null) {
            _stopCrossfadeRampTimer();
            unawaited(_commitDualDeckCrossfade(target));
            return;
          }
        }
        if (kIsWeb &&
            completed &&
            _crossfadeEngine.isEnabled &&
            _crossfadeEngine.isFadingOut &&
            _hasNextTrackForCrossfade()) {
          _applyCrossfadeMultiplier(0.0);
        }
        if (completed &&
            _isInPlaceLoopMode &&
            _state.currentTrack != null) {
          _onInPlaceTrackLooped();
          if (_activeStartOffset > Duration.zero && !_isCasting) {
            unawaited(_handleSeekBeforeOffset(Duration.zero));
          }
          return;
        }
        if (completed &&
            _state.queue.repeatMode == RepeatMode.off &&
            _state.queue.items.isNotEmpty &&
            _state.queue.currentIndex >= _state.queue.items.length - 1 &&
            _inSharedSession &&
            !_applyingSharedSession &&
            !_isRemoteSessionControlling &&
            _canControlSharedPlayback) {
          if (_sharedSession?.state.session?.playing != false) {
            _lastLocalSessionPlaying = false;
            _lastLocalSessionPlayingAt = DateTime.now();
            _lastSentSessionPlaying = false;
            unawaited(_sharedSession!.sendCommand('pause'));
          }
        }
      }),
    );

    _subs.add(
      _player.errorStream.listen((message) {
        if (message.trim().isNotEmpty) {
          unawaited(_handlePlaybackError(message.trim()));
        }
      }),
    );

    if (_cast != null) {
      _subs.add(_cast.stream.listen(_onCastStateChanged));
    }
  }

  /// Connects to [device], pauses local playback, and hands off the current
  /// queue and playhead position to the Cast receiver.
  Future<bool> connectCastDevice(
    CastDeviceInfo device, {
    String? localRelayBindHost,
  }) async {
    final cast = _cast;
    if (_disposed || cast == null || !cast.state.isSupported) return false;
    ++_qualityHandoffGen;
    _cancelSharedSessionDriftTimers();
    final resumePos = _state.position;
    final wasPlaying = _state.playing;
    await _player.pause();
    if (_disposed) return false;
    _resetCrossfade();
    final queueAtBuild = _state.queue;
    final mutationSeq = _queueMutationSeq;
    final built = _buildSourcesForQueue(queueAtBuild);
    final sources = built.sources;
    final startIdx = built.queue.currentIndex;
    final entries = await cast.buildQueueEntries(
      sources: sources,
      server: _getServer(),
      localRelayBindHost: localRelayBindHost,
    );
    if (_disposed) return false;
    _lastCastPosition = resumePos;
    _lastCastTrackIndex = startIdx >= 0 ? startIdx : 0;
    _lastCastWasPlaying = wasPlaying;
    _logger?.info(
      '[cast] Handoff Local -> Cast "${device.name}" '
      '(tracks=${entries.length}, index=${startIdx >= 0 ? startIdx : 0}, '
      'pos=${_formatDuration(resumePos)})',
    );
    final ok = await cast.connectAndLoad(
      device,
      entries: entries,
      startIndex: startIdx >= 0 ? startIdx : 0,
      startPosition: resumePos,
      repeatMode: built.queue.repeatMode,
      autoPlay: wasPlaying,
    );
    if (_disposed) {
      if (ok) {
        try {
          await cast.disconnect(stopCasting: true);
        } catch (_) {}
      }
      return false;
    }
    if (!ok) {
      _logger?.warn('[cast] Handoff Local -> Cast "${device.name}" failed');
      return false;
    }
    _cancelSharedSessionDriftTimers();
    _resetCrossfade();
    _wasCastConnected = true;
    _localVolumeBeforeCast ??= localVolume;
    final queueMutated = _queueMutationSeq != mutationSeq;
    _castQueueDirtyForLocal = queueMutated;
    _emit(
      _state.copyWith(
        queue: !queueMutated && !identical(built.queue, queueAtBuild)
            ? built.queue
            : null,
        playing: wasPlaying && entries.isNotEmpty,
        buffering: false,
        position: resumePos,
        volume: cast.state.remoteVolume,
      ),
    );
    return true;
  }

  Future<void> _syncQueueToCast(QueueState queue) async {
    final cast = _cast;
    if (cast == null || !cast.state.isConnected || queue.items.isEmpty) return;
    final built = _buildSourcesForQueue(queue);
    if (built.sources.isEmpty) return;
    if (!identical(built.queue, _state.queue)) {
      _emit(_state.copyWith(queue: built.queue));
    }
    final entries = await cast.buildQueueEntries(
      sources: built.sources,
      server: _getServer(),
    );
    await cast.loadQueue(
      entries,
      startIndex: built.queue.currentIndex >= 0 ? built.queue.currentIndex : 0,
      startPosition: _state.position,
      repeatMode: built.queue.repeatMode,
      autoPlay: _state.playing,
    );
  }

  /// Disconnects the Cast session and resumes local playback at the remote
  /// receiver's track and position.
  Future<void> disconnectCast({bool stopCasting = true}) async {
    final cast = _cast;
    if (cast == null) return;
    await cast.disconnect(stopCasting: stopCasting);
  }

  void _onCastStateChanged(CastState next) {
    if (_disposed) return;
    if (next.isConnected) {
      _wasCastConnected = true;
      _localVolumeBeforeCast ??= localVolume;
      _lastCastPosition = next.remotePosition;
      _lastCastWasPlaying = next.remotePlaying;
      if (next.remoteTrackIndex != null) {
        _lastCastTrackIndex = next.remoteTrackIndex;
      }
      final remoteIdx = next.remoteTrackIndex;
      if (remoteIdx != null &&
          remoteIdx >= 0 &&
          remoteIdx < _state.queue.items.length &&
          remoteIdx != _state.queue.currentIndex) {
        _applyEngineTrackSwitch(remoteIdx);
      }
      _emit(
        _state.copyWith(
          playing: next.remotePlaying,
          buffering: next.remoteBuffering,
          position: next.remotePosition,
          volume: next.remoteVolume,
        ),
      );
      _handleProgressTick(
        playing: next.remotePlaying,
        position: next.remotePosition,
      );
      return;
    }

    if (_wasCastConnected) {
      _wasCastConnected = false;
      final restoredLocalVol = _localVolumeBeforeCast;
      _localVolumeBeforeCast = null;
      final resumeIdx = _lastCastTrackIndex ?? _state.queue.currentIndex;
      final resumePos = _lastCastPosition;
      final resumePlay = _lastCastWasPlaying;
      unawaited(
        _resumeLocalAfterCast(
          resumeIdx,
          resumePos,
          resumePlay,
          restoredLocalVolume: restoredLocalVol,
        ),
      );
    }
  }

  Future<void> _resumeLocalAfterCast(
    int trackIndex,
    Duration position,
    bool resumePlay, {
    double? restoredLocalVolume,
  }) async {
    if (_disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        _state.queue.isEmpty) {
      if (!_disposed &&
          !_isCasting &&
          !_isRemoteSessionControlling &&
          restoredLocalVolume != null) {
        _emit(_state.copyWith(volume: restoredLocalVolume));
      }
      return;
    }
    final epoch = _serverEpoch;
    final seq = _queueMutationSeq;
    bool isStale() =>
        _disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        _serverEpoch != epoch ||
        _queueMutationSeq != seq;
    _resetCrossfade();
    final clampedIdx = trackIndex.clamp(0, _state.queue.items.length - 1);
    var nextQueue = _state.queue.copyWith(currentIndex: clampedIdx);
    final item = nextQueue.currentItem;
    _logger?.info(
      '[cast] Handoff Cast -> Local '
      '(index=$clampedIdx, pos=${_formatDuration(position)}, resumePlay=$resumePlay)',
    );
    _pendingResumePos = position > Duration.zero ? position : null;
    _emit(
      _state.copyWith(
        queue: nextQueue,
        playing: resumePlay,
        position: position,
        duration: item == null ? Duration.zero : _trackDuration(item.track),
        volume: restoredLocalVolume,
      ),
    );
    final needsReload = _castQueueDirtyForLocal || !_localPlayerHasQueue;
    await _runSuppressedIndexSync(() async {
      var usedTranscodeOffset = false;
      if (needsReload) {
        PlaybackTrackSource? activeOverride;
        final currentItem = nextQueue.currentItem;
        if (currentItem != null &&
            position > Duration.zero &&
            position.inSeconds > 0 &&
            _isCurrentTrackTranscoded() &&
            _canUseTranscodeOffset()) {
          activeOverride = _buildSource(
            currentItem,
            timeOffsetSeconds: position.inSeconds,
          );
        }
        final built = _buildSourcesForQueue(
          nextQueue,
          overrideIndex: activeOverride != null ? nextQueue.currentIndex : null,
          overrideSource: activeOverride,
        );
        if (built.sources.isEmpty) return;
        if (!identical(built.queue, nextQueue)) {
          nextQueue = built.queue;
          final updatedItem = nextQueue.currentItem;
          _emit(
            _state.copyWith(
              queue: nextQueue,
              duration: updatedItem == null
                  ? Duration.zero
                  : _trackDuration(updatedItem.track),
            ),
          );
        }
        await _applyEngineSettings();
        if (isStale()) return;
        final activeSource =
            nextQueue.currentIndex >= 0 &&
                nextQueue.currentIndex < built.sources.length
            ? built.sources[nextQueue.currentIndex]
            : null;
        _activeStartOffset = activeSource?.startOffset ?? Duration.zero;
        usedTranscodeOffset = _activeStartOffset > Duration.zero;
        if (usedTranscodeOffset) {
          _pendingResumePos = null;
          _lastObservedPosition = position;
        }
        await _player.openPlaylist(
          built.sources,
          initialIndex: built.queue.currentIndex,
          play: false,
        );
        if (isStale()) return;
        _recordPlaylistOffsetSources(built.sources);
        _localPlayerHasQueue = true;
        _castQueueDirtyForLocal = false;
      } else {
        await _player.jumpToIndex(clampedIdx, play: resumePlay);
        if (isStale()) return;
      }
      await _player.setRepeatMode(nextQueue.repeatMode);
      if (isStale()) return;
      if (position > Duration.zero && !usedTranscodeOffset) {
        if (_isCurrentTrackTranscoded() && _canUseTranscodeOffset()) {
          if (position.inSeconds > 0) {
            await _handleSeekBeforeOffset(position, playOverride: false);
            if (isStale()) return;
            _pendingResumePos = null;
          }
        } else {
          try {
            await _player.seek(position);
            if (isStale()) return;
            _pendingResumePos = null;
          } catch (e) {
            _logger?.warn('[cast] Local resume seek failed: $e');
            if (isStale()) return;
          }
        }
      }
      if (resumePlay) {
        await _player.play();
      }
    });
    if (isStale()) return;
    await _syncReplayGain(nextQueue);
  }

  /// Plays a list of tracks replacing the active queue.
  Future<void> playTracks(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
    bool pickRandomStart = false,
    bool autoPlay = true,
  }) => _playTracksInternal(
    tracks,
    startIndex: startIndex,
    shuffle: shuffle,
    pickRandomStart: pickRandomStart,
    autoPlay: autoPlay,
    cancelActiveMix: true,
  );

  Future<void> _playTracksInternal(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
    bool pickRandomStart = false,
    bool autoPlay = true,
    required bool cancelActiveMix,
  }) async {
    if (tracks.isEmpty) return;
    if (!_canEditSharedQueue) return;
    _cacheTracksReplayGain(tracks);
    _sharedSession?.cacheTracks(tracks);
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      final rawRemote = _queueEngine.replaceQueue(
        tracks,
        startIndex: startIndex,
        shuffle: shuffle,
        pickRandomStart: pickRandomStart,
        existing: _state.queue,
      );
      await _sharedSession!.sendCommand(
        'setQueue',
        trackIds: [for (final item in rawRemote.items) item.track.id],
        currentIndex: rawRemote.currentIndex,
        playing: autoPlay,
        positionMs: 0,
        applyResponse: true,
      );
      return;
    }
    if (cancelActiveMix) {
      ++_mixRequestId;
    }
    _recordQueueUndoSnapshot(reason: 'replaceQueue');
    final hydratedInput = [
      for (final t in tracks) _applyCachedReplayGainSync(t),
    ];
    var rawQueue = _queueEngine.replaceQueue(
      hydratedInput,
      startIndex: startIndex,
      shuffle: shuffle,
      pickRandomStart: pickRandomStart,
      existing: _state.queue,
    );
    _resolvedQualityByUid.clear();
    _preResolvedNextUids.clear();
    _offsetSourceUids.clear();
    _cachedAudioUids.clear();
    _prefetchedLyricsTrackIds.clear();
    // Preserve _replayGainCache / _replayGainCheckedIds / _replayGainInFlight
    // across queues on the same server (cleared in onServerSwitched) so
    // switching queues never re-blocks on getSong for already-known tracks.
    _pendingHydration = null;
    _cancelAudioPrefetch();
    ++_qualityHandoffGen;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _autoAdvanceAt = null;
    _lastPreloadedWebUid = null;
    _resetCrossfade();
    _cancelStallWatchdog();
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    _lastLocalSessionPlaying = null;
    _lastLocalSessionPlayingAt = null;
    _lastSentSessionPlaying = null;
    _userPausedDuringSessionStart = false;

    final myMutationSeq = ++_queueMutationSeq;
    final targetIdx = rawQueue.currentIndex;
    var targetItem = rawQueue.currentItem;

    // IMPERATIVE: Ensure ReplayGain metadata is resolved BEFORE starting audio
    // so loud tracks never briefly blare out on start. When ReplayGain is
    // already present on the Track, local download metadata, or cache, this
    // resolves synchronously with 0ms delay.
    if (targetItem != null &&
        !_isCasting &&
        _needsReplayGainFetch(targetItem.track)) {
      _emit(
        _state.copyWith(
          queue: rawQueue,
          position: Duration.zero,
          buffer: Duration.zero,
          duration: _trackDuration(targetItem.track),
          clearError: true,
          retryAttempt: 0,
          buildingMix: cancelActiveMix ? false : _state.buildingMix,
        ),
      );
      final enriched = await _ensureTrackReplayGain(targetItem.track);
      if (_disposed || myMutationSeq != _queueMutationSeq) return;
      if (enriched.replayGain.hasAny) {
        rawQueue = _replaceTrackInQueuePreservingUid(
          rawQueue,
          targetIdx,
          enriched,
        );
        targetItem = rawQueue.currentItem;
      }
    }

    // Fast-startup path: for larger queues (albums, playlists, mixes), open
    // and play the target track immediately (1-item playlist) with ReplayGain
    // locked in, then hydrate the surrounding tracks and non-critical engine
    // settings/sync in the background. Small queues (<= 4 tracks) open in a
    // single call to avoid unnecessary playlist-mutation round-trips.
    final useFastStartup =
        !_isCasting &&
        autoPlay &&
        rawQueue.items.length > 4 &&
        targetItem != null;
    if (useFastStartup) {
      final targetSource = _buildSource(targetItem);
      if (targetSource != null) {
        final nextQueue = rawQueue;
        _scrobbleTracker.startTrack(
          targetItem.track.id,
          _trackDuration(targetItem.track),
        );
        if (_resolvedQualityByUid[targetItem.uid]?.source ==
            PlaybackSource.download) {
          _onLocalTrackPlayed?.call(targetItem.track.id);
        }
        final currentQuality = _resolvedQualityByUid[targetItem.uid];
        _logger?.info(
          '[player] Fast-start track (${_formatTrackMeta(targetItem.track, quality: currentQuality, isCast: false)}, '
          'queue=${nextQueue.items.length}, index=${nextQueue.currentIndex}, '
          'shuffle=${nextQueue.shuffled})',
        );
        _emit(
          _state.copyWith(
            queue: nextQueue,
            position: Duration.zero,
            buffer: Duration.zero,
            duration: _trackDuration(targetItem.track),
            effectiveQuality: currentQuality,
            clearError: true,
            retryAttempt: 0,
            buildingMix: cancelActiveMix ? false : _state.buildingMix,
          ),
        );

        _player.setShuffleModeEnabled(nextQueue.shuffled);
        _player.setCurrentTrackStarred(targetItem.track.starred.isNotEmpty);
        await _syncReplayGainForOpen(nextQueue);
        final effectiveSpeed =
            _shouldLockPlaybackSpeed ? 1.0 : _userPlaybackSpeed;
        if ((effectiveSpeed - 1.0).abs() > 0.001 || _shouldLockPlaybackSpeed) {
          await _player.setPlaybackSpeed(effectiveSpeed);
        }
        if (_disposed || myMutationSeq != _queueMutationSeq) return;

        if (_inSharedSession && !_applyingSharedSession) {
          _lastLocalSessionPlaying = true;
          _lastLocalSessionPlayingAt = DateTime.now();
          _lastSentSessionPlaying = true;
        }
        await _runSuppressedIndexSync(
          () => _player.openPlaylist(
            [targetSource],
            initialIndex: 0,
            play: true,
          ),
        );
        if (_disposed || myMutationSeq != _queueMutationSeq) return;
        _recordSingleOffsetSource(targetSource);
        _localPlayerHasQueue = true;
        _castQueueDirtyForLocal = false;

        _markQueueDirtyAndScheduleSync();
        _syncLocalPlayStartToSession(
          nextQueue,
          playing: true,
          position: Duration.zero,
        );
        _prefetchUpcomingCovers(nextQueue);
        _prefetchUpcomingReplayGain(nextQueue);
        _maybeAutoExtend();
        _startBackgroundQueueHydration(
          queue: nextQueue,
          targetIndex: targetIdx,
          mutationSeq: myMutationSeq,
        );
        return;
      }
    }

    final built = _buildSourcesForQueue(rawQueue);
    final nextQueue = built.queue;
    final sources = built.sources;

    if (sources.isEmpty) {
      _logger?.error(
        '[player] Failed to load "${tracks.first.title}" (id=${tracks.first.id}): '
        'no active server available',
      );
      _emit(
        _state.copyWith(
          buildingMix: cancelActiveMix ? false : _state.buildingMix,
          lastError: 'No active server available to stream "${tracks.first.title}".',
        ),
      );
      return;
    }

    final currentItem = nextQueue.currentItem;
    if (currentItem != null) {
      _scrobbleTracker.startTrack(
        currentItem.track.id,
        _trackDuration(currentItem.track),
      );
      if (_resolvedQualityByUid[currentItem.uid]?.source ==
          PlaybackSource.download) {
        _onLocalTrackPlayed?.call(currentItem.track.id);
      }
    }

    final currentQuality =
        currentItem == null ? null : _resolvedQualityByUid[currentItem.uid];
    if (currentItem != null) {
      _logger?.info(
        '[player] Load track (${_formatTrackMeta(currentItem.track, quality: currentQuality, isCast: _isCasting)}, '
        'queue=${nextQueue.items.length}, index=${nextQueue.currentIndex}, '
        'shuffle=${nextQueue.shuffled})',
      );
    }

    _emit(
      _state.copyWith(
        queue: nextQueue,
        position: Duration.zero,
        buffer: Duration.zero,
        duration: currentItem == null
            ? Duration.zero
            : _trackDuration(currentItem.track),
        effectiveQuality: currentQuality,
        clearError: true,
        retryAttempt: 0,
        buildingMix: cancelActiveMix ? false : _state.buildingMix,
      ),
    );

    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      _prefetchUpcomingCovers(nextQueue);
      final cast = _cast!;
      final entries = await cast.buildQueueEntries(
        sources: sources,
        server: _getServer(),
      );
      await cast.loadQueue(
        entries,
        startIndex: nextQueue.currentIndex,
        repeatMode: nextQueue.repeatMode,
      );
      if (!autoPlay) {
        await cast.pause();
      }
      _maybeAutoExtend();
      return;
    }

    if (autoPlay) {
      // Apply imperative ReplayGain (and non-1x speed) before opening audio;
      // defer repeat/gapless settings until right after openPlaylist starts.
      _player.setShuffleModeEnabled(nextQueue.shuffled);
      _player.setCurrentTrackStarred(
        currentItem?.track.starred.isNotEmpty ?? false,
      );
      await _syncReplayGainForOpen(nextQueue);
      final effectiveSpeed =
          _shouldLockPlaybackSpeed ? 1.0 : _userPlaybackSpeed;
      if ((effectiveSpeed - 1.0).abs() > 0.001 || _shouldLockPlaybackSpeed) {
        await _player.setPlaybackSpeed(effectiveSpeed);
      }
    } else {
      await _applyEngineSettings();
    }
    if (_disposed || myMutationSeq != _queueMutationSeq) return;
    _markQueueDirtyAndScheduleSync();
    if (_inSharedSession && !_applyingSharedSession) {
      _lastLocalSessionPlaying = autoPlay;
      _lastLocalSessionPlayingAt = DateTime.now();
      _lastSentSessionPlaying = autoPlay;
    }
    await _runSuppressedIndexSync(
      () => _player.openPlaylist(
        sources,
        initialIndex: nextQueue.currentIndex,
        play: autoPlay,
      ),
    );
    if (_disposed || myMutationSeq != _queueMutationSeq) return;
    _recordPlaylistOffsetSources(sources);
    _localPlayerHasQueue = true;
    _castQueueDirtyForLocal = false;
    if (autoPlay) {
      unawaited(
        Future.wait<void>([
          _player.setRepeatMode(nextQueue.repeatMode),
          _player.setGapless(_getGaplessEnabled()),
        ]).catchError((Object _) => const <void>[]),
      );
    }
    _prefetchUpcomingCovers(nextQueue);
    _prefetchUpcomingReplayGain(nextQueue);
    _scheduleAudioPrefetch(nextQueue);
    _maybeAutoExtend();
    _syncLocalPlayStartToSession(
      nextQueue,
      playing: autoPlay,
      position: Duration.zero,
    );
  }

  Future<void> playTrack(Track track, {bool autoPlay = true}) =>
      playTracks([track], autoPlay: autoPlay);

  /// Plays a live [InternetRadioStation] directly from its [station.streamUrl]
  /// without triggering Subsonic ReplayGain, scrobbling, or server queue sync.
  Future<void> playInternetRadioStation(
    InternetRadioStation station, {
    bool autoPlay = true,
  }) async {
    final streamUrl = station.streamUrl.trim();
    if (streamUrl.isEmpty) return;
    final trackId = 'radio:${station.id.isNotEmpty ? station.id : streamUrl}';
    _externalStreamUrlByTrackId[trackId] = streamUrl;
    final stationTrack = Track(
      id: trackId,
      title: station.name.trim().isNotEmpty ? station.name.trim() : streamUrl,
      artist: 'Internet Radio',
      album: station.homePageUrl.trim(),
      coverArt: station.coverArt.trim(),
      duration: 0,
    );
    await playTrack(stationTrack, autoPlay: autoPlay);
  }

  /// Plays one or more standalone local audio files directly from disk without
  /// requiring an active server, skipping Subsonic scrobbling and server queue
  /// sync cleanly.
  Future<void> playLocalFiles(
    List<String> filePaths, {
    int startIndex = 0,
    bool autoPlay = true,
  }) async {
    final tracks = <Track>[];
    for (final raw in filePaths) {
      final normalized = normalizeLocalFilePath(raw);
      if (normalized.isEmpty) continue;
      final track = buildLocalFileTrack(normalized);
      _localFilePathByTrackId[track.id] = normalized;
      tracks.add(track);
    }
    if (tracks.isEmpty) return;
    final safeStart = startIndex.clamp(0, tracks.length - 1);
    await playTracks(tracks, startIndex: safeStart, autoPlay: autoPlay);
  }

  /// Handles an external media-session Play command (e.g. Android Auto plug-in
  /// auto-resume or Bluetooth headset play), restoring the saved queue first if
  /// none is currently loaded.
  Future<void> handleExternalMediaPlay() => _handleMediaPlay();

  Future<void> _handleMediaPlay() async {
    if (_disposed) return;
    if (!_state.hasTrack) {
      await ensureQueuePreparedForExternalResume();
      if (_disposed || !_state.hasTrack) return;
    }
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand('play', applyResponse: true);
      return;
    }
    if (_isCasting) {
      await _cast!.play();
      return;
    }
    if (!_applyingSharedSession) {
      _cancelScheduledPlay();
      _userPausedDuringSessionStart = false;
    }
    if (_inSharedSession && !_applyingSharedSession) {
      _lastLocalSessionPlaying = true;
      _lastLocalSessionPlayingAt = DateTime.now();
      _lastSentSessionPlaying = true;
    }
    final resumePos = _pendingResumePos;
    if (!_localPlayerHasQueue && _state.queue.items.isNotEmpty) {
      final loaded = await _ensureLocalPlayerLoadedFromState(
        play: true,
        overridePosition: resumePos,
      );
      if (!loaded ||
          _disposed ||
          !_state.hasTrack ||
          _isCasting ||
          _isRemoteSessionControlling ||
          (!_applyingSharedSession && _userPausedDuringSessionStart)) {
        return;
      }
    } else {
      await _ensureCurrentTrackReplayGainBeforePlay();
      if (_disposed ||
          !_state.hasTrack ||
          _isCasting ||
          _isRemoteSessionControlling ||
          (!_applyingSharedSession && _userPausedDuringSessionStart)) {
        return;
      }
      await _player.play();
      if (_disposed ||
          !_state.hasTrack ||
          _isCasting ||
          _isRemoteSessionControlling ||
          (!_applyingSharedSession && _userPausedDuringSessionStart)) {
        return;
      }
      final pendingResume = _pendingResumePos;
      if (pendingResume != null && pendingResume > Duration.zero) {
        final clamped = _state.duration > Duration.zero
            ? _clampToDuration(pendingResume, _state.duration)
            : pendingResume;
        final useReanchor =
            clamped.inSeconds > 0 &&
            _isCurrentTrackTranscoded() &&
            _canUseTranscodeOffset();
        if (useReanchor) {
          _pendingResumePos = null;
          unawaited(_handleSeekBeforeOffset(clamped, playOverride: true));
        } else if (_player.isStreamSeekable) {
          _pendingResumePos = null;
          try {
            await _player.seek(clamped);
          } catch (e) {
            _logger?.warn('[queue] Resume seek on media play failed: $e');
          }
        }
      }
    }
    if (_disposed ||
        !_state.hasTrack ||
        _isCasting ||
        _isRemoteSessionControlling ||
        (!_applyingSharedSession && _userPausedDuringSessionStart)) {
      return;
    }
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(_sharedSession!.sendCommand('play'));
    } else if (!_applyingSharedSession) {
      _syncLocalPlayStartToSession(
        _state.queue,
        playing: true,
        position: _state.position,
      );
    }
  }

  bool _isAtOrPastTrackEnd(Duration pos, Duration dur) {
    if (dur <= const Duration(seconds: 1)) return false;
    return pos >= dur - const Duration(milliseconds: 500);
  }

  Future<void> togglePlayPause() async {
    if (!_state.hasTrack) return;
    if (!_canControlSharedPlayback) return;
    final dur = _state.duration;
    final serverPosMs = _inSharedSession
        ? (_sharedSession?.state.session?.positionMs ?? 0)
        : 0;
    final restartFromBeginning =
        !_state.playing &&
        (_isAtOrPastTrackEnd(_state.position, dur) ||
            (!_isRemoteSessionControlling &&
                !_isCasting &&
                _localPlayerHasQueue &&
                _isAtOrPastTrackEnd(_player.position, dur)) ||
            (_inSharedSession &&
                dur > const Duration(seconds: 1) &&
                serverPosMs >= dur.inMilliseconds - 500));
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      if (restartFromBeginning) {
        _emit(_state.copyWith(position: Duration.zero));
        await _sharedSession!.sendCommand(
          'seek',
          positionMs: 0,
          applyResponse: false,
        );
        if (_disposed || !_isRemoteSessionControlling) return;
      }
      await _sharedSession!.sendCommand(
        _state.playing ? 'pause' : 'play',
        applyResponse: true,
      );
      return;
    }
    if (_isCasting) {
      _logger?.info(
        '[player] Cast ${_state.playing ? 'pause' : 'play'} requested '
        '(track=${_state.currentTrack?.id ?? 'none'})',
      );
      if (_state.playing) {
        await _cast!.pause();
      } else {
        if (restartFromBeginning) {
          _emit(_state.copyWith(position: Duration.zero));
          await _cast!.seek(Duration.zero);
        }
        await _cast!.play();
      }
      return;
    }
    if (!_applyingSharedSession) {
      _cancelScheduledPlay();
    }
    if (_state.playing) {
      if (!_applyingSharedSession) {
        _userPausedDuringSessionStart = true;
      }
      if (_inSharedSession && !_applyingSharedSession) {
        _lastLocalSessionPlaying = false;
        _lastLocalSessionPlayingAt = DateTime.now();
        _lastSentSessionPlaying = false;
      }
      _lastCleanPlaybackSampleAt = null;
      final pausingTrack = _state.currentTrack;
      if (pausingTrack != null) {
        unawaited(
          _longFormEngine.onTrackPaused(
            pausingTrack,
            _state.position,
            knownDuration: _state.duration,
          ),
        );
      }
      await _player.pause();
      _stopCrossfadeRampTimer();
      _cancelDualDeckCrossfade();
      if (_inSharedSession && !_applyingSharedSession) {
        unawaited(_sharedSession!.sendCommand('pause'));
      }
    } else {
      if (!_applyingSharedSession) {
        _userPausedDuringSessionStart = false;
      }
      if (_inSharedSession && !_applyingSharedSession) {
        _lastLocalSessionPlaying = true;
        _lastLocalSessionPlayingAt = DateTime.now();
        _lastSentSessionPlaying = true;
      }
      Duration? smartRewindPos;
      if (restartFromBeginning) {
        _pendingResumePos = null;
      } else if (_state.currentTrack != null && !_applyingSharedSession) {
        smartRewindPos = _longFormEngine.onTrackResumed(
          _state.currentTrack!,
          _state.position,
          knownDuration: _state.duration,
        );
      }
      final coordinateStart = _shouldCoordinateMultiDeviceStart;
      if (!_localPlayerHasQueue && _state.queue.items.isNotEmpty) {
        final loaded = await _ensureLocalPlayerLoadedFromState(
          play: !coordinateStart,
          overridePosition: restartFromBeginning
              ? Duration.zero
              : smartRewindPos,
        );
        if (!loaded ||
            _disposed ||
            !_state.hasTrack ||
            _isCasting ||
            _isRemoteSessionControlling ||
            (!_applyingSharedSession && _userPausedDuringSessionStart)) {
          return;
        }
      } else {
        await _ensureCurrentTrackReplayGainBeforePlay();
        if (_disposed ||
            !_state.hasTrack ||
            _isCasting ||
            _isRemoteSessionControlling ||
            (!_applyingSharedSession && _userPausedDuringSessionStart)) {
          return;
        }
        if (restartFromBeginning) {
          _lastObservedPosition = Duration.zero;
          _emit(_state.copyWith(position: Duration.zero));
          if (_usesTranscodeOffsetSeeking) {
            await _handleSeekBeforeOffset(Duration.zero, playOverride: false);
          } else {
            await _player.seek(Duration.zero);
          }
          if (_disposed ||
              !_state.hasTrack ||
              _isCasting ||
              _isRemoteSessionControlling ||
              (!_applyingSharedSession && _userPausedDuringSessionStart)) {
            return;
          }
        } else if (smartRewindPos != null && smartRewindPos < _state.position) {
          _lastObservedPosition = smartRewindPos;
          _emit(_state.copyWith(position: smartRewindPos));
          if (_usesTranscodeOffsetSeeking &&
              smartRewindPos < _activeStartOffset) {
            await _handleSeekBeforeOffset(smartRewindPos, playOverride: false);
          } else {
            await _player.seek(smartRewindPos - _activeStartOffset);
          }
          if (_disposed ||
              !_state.hasTrack ||
              _isCasting ||
              _isRemoteSessionControlling ||
              (!_applyingSharedSession && _userPausedDuringSessionStart)) {
            return;
          }
        }
        if (!coordinateStart) {
          await _player.play();
          if (_disposed ||
              !_state.hasTrack ||
              _isCasting ||
              _isRemoteSessionControlling ||
              (!_applyingSharedSession && _userPausedDuringSessionStart)) {
            return;
          }
        }
      }
      if (_inSharedSession && !_applyingSharedSession) {
        if (restartFromBeginning) {
          await _sharedSession!.sendCommand(
            'seek',
            positionMs: 0,
            applyResponse: false,
          );
          if (_disposed ||
              (!_applyingSharedSession && _userPausedDuringSessionStart)) {
            return;
          }
          if (!_inSharedSession) {
            if (coordinateStart &&
                !_disposed &&
                _state.hasTrack &&
                !_isCasting &&
                !_isRemoteSessionControlling &&
                !_userPausedDuringSessionStart &&
                !_player.playing) {
              await _player.play();
            }
            if (!_disposed && !_applyingSharedSession) {
              _syncLocalPlayStartToSession(
                _state.queue,
                playing: true,
                position: Duration.zero,
              );
            }
            return;
          }
        }
        if (coordinateStart) {
          final updated = await _sharedSession!.sendCommand(
            'play',
            applyResponse: true,
          );
          if (updated == null &&
              !_disposed &&
              _state.hasTrack &&
              !_isCasting &&
              !_isRemoteSessionControlling &&
              !_userPausedDuringSessionStart &&
              !_player.playing) {
            await _player.play();
          }
        } else {
          unawaited(_sharedSession!.sendCommand('play'));
        }
      } else if (!_applyingSharedSession) {
        if (coordinateStart &&
            !_disposed &&
            _state.hasTrack &&
            !_isCasting &&
            !_isRemoteSessionControlling &&
            !_userPausedDuringSessionStart &&
            !_player.playing) {
          await _player.play();
        }
        _syncLocalPlayStartToSession(
          _state.queue,
          playing: true,
          position: restartFromBeginning ? Duration.zero : _state.position,
        );
      }
    }
  }

  /// Pauses active playback on either the Cast receiver or the local player.
  Future<void> pause() async {
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand('pause', applyResponse: true);
      return;
    }
    if (_isCasting) {
      _logger?.info(
        '[player] Cast pause requested (track=${_state.currentTrack?.id ?? 'none'})',
      );
      await _cast!.pause();
      return;
    }
    if (!_applyingSharedSession) {
      _cancelScheduledPlay();
      _userPausedDuringSessionStart = true;
    }
    if (_inSharedSession && !_applyingSharedSession) {
      _lastLocalSessionPlaying = false;
      _lastLocalSessionPlayingAt = DateTime.now();
      _lastSentSessionPlaying = false;
    }
    _lastCleanPlaybackSampleAt = null;
    final pausingTrack = _state.currentTrack;
    if (pausingTrack != null) {
      unawaited(
        _longFormEngine.onTrackPaused(
          pausingTrack,
          _state.position,
          knownDuration: _state.duration,
        ),
      );
    }
    await _player.pause();
    _stopCrossfadeRampTimer();
    _cancelDualDeckCrossfade();
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(_sharedSession!.sendCommand('pause'));
    }
  }

  Future<void> seek(Duration position) async {
    if (!_state.hasTrack) return;
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      final clampedRemote = position < Duration.zero
          ? Duration.zero
          : (_state.duration > Duration.zero && position > _state.duration
                ? _state.duration
                : position);
      _emit(_state.copyWith(position: clampedRemote));
      await _sharedSession!.sendCommand(
        'seek',
        positionMs: clampedRemote.inMilliseconds,
        applyResponse: true,
      );
      return;
    }
    ++_qualityHandoffGen;
    _pendingResumePos = null;
    _pendingJumpTargetUid = null;
    _pendingJumpPrevUid = null;
    _pendingJumpSetAt = null;
    _autoAdvanceAt = null;
    _resetCrossfade();
    final clamped = position < Duration.zero
        ? Duration.zero
        : (_state.duration > Duration.zero && position > _state.duration
              ? _state.duration
              : position);
    _scrobbleTracker.onSeek(clamped);
    final isTranscodedStream = _isCurrentTrackTranscoded();
    final needsReanchor = !_isCasting &&
        (_activeStartOffset > Duration.zero ||
            (_canUseTranscodeOffset() && isTranscodedStream));
    _logger?.info(
      '[player] Seek ${_formatDuration(_state.position)} -> ${_formatDuration(clamped)} '
      '(track=${_state.currentTrack?.id ?? 'none'}, '
      'mode=${_isCasting ? 'cast' : (needsReanchor ? 'transcode-reanchor' : 'direct')})',
    );
    if (_isCasting) {
      _emit(_state.copyWith(position: clamped));
      await _cast!.seek(clamped);
    } else if (needsReanchor) {
      _pendingSeekTarget = null;
      _pendingSeekAt = null;
      _pendingSeekTrackId = null;
      await _handleSeekBeforeOffset(clamped);
    } else if (!_localPlayerHasQueue && _state.queue.items.isNotEmpty) {
      _pendingSeekTarget = null;
      _pendingSeekAt = null;
      _pendingSeekTrackId = null;
      _lastObservedPosition = clamped;
      _emit(_state.copyWith(position: clamped));
    } else {
      _pendingSeekTarget = clamped;
      _pendingSeekAt = DateTime.now();
      _pendingSeekTrackId = _state.currentTrack?.id;
      _directSeekInFlight = true;
      _lastObservedPosition = clamped;
      _emit(_state.copyWith(position: clamped));
      try {
        await _player.seek(clamped);
      } finally {
        _directSeekInFlight = false;
      }
    }
    _markQueueDirtyAndScheduleSync();
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'seek',
          positionMs: clamped.inMilliseconds,
        ),
      );
    }
  }

  Future<void> next({bool autoAdvance = false, bool clearError = true}) async {
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand('next', applyResponse: true);
      return;
    }
    final res = _queueEngine.next(_state.queue, autoAdvance: autoAdvance);
    if (res.ended) {
      _logger?.info(
        '[player] Queue ended -> paused (track=${_state.currentTrack?.id ?? 'none'})',
      );
      if (_isCasting) {
        await _cast!.pause();
      } else {
        if (_inSharedSession && !_applyingSharedSession) {
          _lastLocalSessionPlaying = false;
          _lastLocalSessionPlayingAt = DateTime.now();
          _lastSentSessionPlaying = false;
        }
        await _player.pause();
      }
      if (_inSharedSession && !_applyingSharedSession) {
        unawaited(_sharedSession!.sendCommand('pause'));
      }
      return;
    }
    if (res.shouldSeekZero) {
      if (!_applyingSharedSession) {
        _cancelScheduledPlay();
        _userPausedDuringSessionStart = false;
      }
      if (!_isCasting &&
          !_localPlayerHasQueue &&
          _state.queue.items.isNotEmpty) {
        final loaded = await _ensureLocalPlayerLoadedFromState(
          play: true,
          overridePosition: Duration.zero,
        );
        if (!loaded ||
            _disposed ||
            !_state.hasTrack ||
            _isCasting ||
            _isRemoteSessionControlling ||
            (!_applyingSharedSession && _userPausedDuringSessionStart)) {
          return;
        }
        if (_inSharedSession && !_applyingSharedSession) {
          _lastLocalSessionPlaying = true;
          _lastLocalSessionPlayingAt = DateTime.now();
          _lastSentSessionPlaying = true;
          unawaited(
            _sharedSession!.sendCommand(
              'seek',
              positionMs: 0,
              applyResponse: false,
            ),
          );
          unawaited(_sharedSession!.sendCommand('play'));
        } else if (!_applyingSharedSession) {
          _syncLocalPlayStartToSession(
            _state.queue,
            playing: true,
            position: Duration.zero,
          );
        }
        return;
      }
      await seek(Duration.zero);
      if (_disposed ||
          !_state.hasTrack ||
          _isRemoteSessionControlling ||
          (!_applyingSharedSession && _userPausedDuringSessionStart)) {
        return;
      }
      if (_isCasting) {
        await _cast!.play();
      } else {
        await _player.play();
      }
      return;
    }
    if (res.trackChanged) {
      final wasPlaying = _state.playing;
      final coordinateStart = _shouldCoordinateMultiDeviceStart && wasPlaying;
      if (coordinateStart) {
        _userPausedDuringSessionStart = false;
        _coordinatingSessionStartDepth++;
      }
      try {
        final applied = await _jumpQueueState(
          res.state,
          clearError: clearError,
          sendCastJump: false,
          playOverride: coordinateStart ? false : null,
        );
        if (!applied || _disposed || _isRemoteSessionControlling) return;
        if (_isCasting) {
          await _cast!.next();
        }
        if (_inSharedSession && !_applyingSharedSession) {
          if (coordinateStart) {
            final updated = await _sharedSession!.sendCommand(
              'next',
              applyResponse: true,
            );
            if (updated == null &&
                !_disposed &&
                _state.hasTrack &&
                !_isCasting &&
                !_isRemoteSessionControlling &&
                !_userPausedDuringSessionStart &&
                wasPlaying &&
                !_player.playing) {
              await _player.play();
            }
          } else {
            unawaited(_sharedSession!.sendCommand('next'));
          }
        } else if (!_applyingSharedSession) {
          if (coordinateStart &&
              !_disposed &&
              _state.hasTrack &&
              !_isCasting &&
              !_isRemoteSessionControlling &&
              !_userPausedDuringSessionStart &&
              wasPlaying &&
              !_player.playing) {
            await _player.play();
          }
        }
      } finally {
        if (coordinateStart) {
          _coordinatingSessionStartDepth--;
        }
      }
    }
  }

  Future<void> previous() async {
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand('previous', applyResponse: true);
      return;
    }
    final res = _queueEngine.previous(_state.queue, _state.position);
    if (res.shouldSeekZero) {
      await seek(Duration.zero);
      return;
    }
    if (res.trackChanged) {
      final wasPlaying = _state.playing;
      final coordinateStart = _shouldCoordinateMultiDeviceStart && wasPlaying;
      if (coordinateStart) {
        _userPausedDuringSessionStart = false;
        _coordinatingSessionStartDepth++;
      }
      try {
        final applied = await _jumpQueueState(
          res.state,
          sendCastJump: false,
          playOverride: coordinateStart ? false : null,
        );
        if (!applied || _disposed || _isRemoteSessionControlling) return;
        if (_isCasting) {
          await _cast!.previous();
        }
        if (_inSharedSession && !_applyingSharedSession) {
          if (coordinateStart) {
            final updated = await _sharedSession!.sendCommand(
              'previous',
              applyResponse: true,
            );
            if (updated == null &&
                !_disposed &&
                _state.hasTrack &&
                !_isCasting &&
                !_isRemoteSessionControlling &&
                !_userPausedDuringSessionStart &&
                wasPlaying &&
                !_player.playing) {
              await _player.play();
            }
          } else {
            unawaited(_sharedSession!.sendCommand('previous'));
          }
        } else if (!_applyingSharedSession) {
          if (coordinateStart &&
              !_disposed &&
              _state.hasTrack &&
              !_isCasting &&
              !_isRemoteSessionControlling &&
              !_userPausedDuringSessionStart &&
              wasPlaying &&
              !_player.playing) {
            await _player.play();
          }
        }
      } finally {
        if (coordinateStart) {
          _coordinatingSessionStartDepth--;
        }
      }
    }
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand(
        'jump',
        index: index,
        applyResponse: true,
      );
      return;
    }
    final res = _queueEngine.jumpTo(_state.queue, index);
    if (res.shouldSeekZero) {
      if (!_applyingSharedSession) {
        _cancelScheduledPlay();
        _userPausedDuringSessionStart = false;
      }
      if (!_isCasting &&
          !_localPlayerHasQueue &&
          _state.queue.items.isNotEmpty) {
        final loaded = await _ensureLocalPlayerLoadedFromState(
          play: true,
          overridePosition: Duration.zero,
        );
        if (!loaded ||
            _disposed ||
            !_state.hasTrack ||
            _isCasting ||
            _isRemoteSessionControlling ||
            (!_applyingSharedSession && _userPausedDuringSessionStart)) {
          return;
        }
        if (_inSharedSession && !_applyingSharedSession) {
          _lastLocalSessionPlaying = true;
          _lastLocalSessionPlayingAt = DateTime.now();
          _lastSentSessionPlaying = true;
          unawaited(
            _sharedSession!.sendCommand(
              'seek',
              positionMs: 0,
              applyResponse: false,
            ),
          );
          unawaited(_sharedSession!.sendCommand('play'));
        }
      } else {
        await seek(Duration.zero);
        if (_disposed ||
            !_state.hasTrack ||
            _isRemoteSessionControlling ||
            (!_applyingSharedSession && _userPausedDuringSessionStart)) {
          return;
        }
        if (_isCasting) {
          await _cast!.play();
        } else {
          await _player.play();
        }
      }
      if (!_inSharedSession && !_applyingSharedSession) {
        _syncLocalPlayStartToSession(
          _state.queue,
          playing: true,
          position: Duration.zero,
        );
      }
      return;
    }
    if (res.trackChanged) {
      final wasPlaying = _state.playing;
      final coordinateStart = _shouldCoordinateMultiDeviceStart && wasPlaying;
      if (coordinateStart) {
        _userPausedDuringSessionStart = false;
        _coordinatingSessionStartDepth++;
      }
      try {
        final applied = await _jumpQueueState(
          res.state,
          playOverride: coordinateStart ? false : null,
        );
        if (!applied || _disposed || _isRemoteSessionControlling) return;
        if (!_applyingSharedSession) {
          if (_inSharedSession) {
            if (coordinateStart) {
              final updated = await _sharedSession!.sendCommand(
                'jump',
                index: res.state.currentIndex,
                applyResponse: true,
              );
              if (updated == null &&
                  !_disposed &&
                  _state.hasTrack &&
                  !_isCasting &&
                  !_isRemoteSessionControlling &&
                  !_userPausedDuringSessionStart &&
                  wasPlaying &&
                  !_player.playing) {
                await _player.play();
              }
            } else {
              unawaited(
                _sharedSession!.sendCommand(
                  'jump',
                  index: res.state.currentIndex,
                ),
              );
            }
          } else {
            if (coordinateStart &&
                !_disposed &&
                _state.hasTrack &&
                !_isCasting &&
                !_isRemoteSessionControlling &&
                !_userPausedDuringSessionStart &&
                wasPlaying &&
                !_player.playing) {
              await _player.play();
            }
            _syncLocalPlayStartToSession(
              res.state,
              playing: _player.playing || _state.playing,
              position: Duration.zero,
            );
          }
        }
      } finally {
        if (coordinateStart) {
          _coordinatingSessionStartDepth--;
        }
      }
    }
  }

  /// Adds [tracks] at the end of the queue without interrupting playback.
  Future<void> addToQueue(List<Track> tracks) async {
    if (!_canEditSharedQueue) return;
    _cacheTracksReplayGain(tracks);
    _sharedSession?.cacheTracks(tracks);
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      if (tracks.isEmpty) return;
      await _sharedSession!.sendCommand(
        'enqueue',
        trackIds: [for (final t in tracks) t.id],
        mode: 'end',
        applyResponse: true,
      );
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    final hydratedTracks = [
      for (final t in tracks) _applyCachedReplayGainSync(t),
    ];
    final res = _queueEngine.addToQueue(_state.queue, hydratedTracks);
    if (res.trackChanged) {
      await playTracks(tracks);
      return;
    }
    final oldLen = _state.queue.items.length;
    final appendedItems = <QueueItem>[];
    final appendedSources = <PlaybackTrackSource>[];
    for (var i = oldLen; i < res.state.items.length; i++) {
      final item = res.state.items[i];
      final src = _buildSource(item);
      if (src != null) {
        appendedItems.add(item);
        appendedSources.add(src);
      }
    }
    if (appendedItems.isEmpty) return;

    final QueueState nextQueue;
    if (appendedItems.length == res.state.items.length - oldLen) {
      nextQueue = res.state;
    } else {
      final keptUids = {
        for (final item in _state.queue.items) item.uid,
        for (final item in appendedItems) item.uid,
      };
      nextQueue = res.state.copyWith(
        items: List<QueueItem>.unmodifiable([
          ..._state.queue.items,
          ...appendedItems,
        ]),
        originalItems: List<QueueItem>.unmodifiable([
          for (final item in res.state.originalItems)
            if (keptUids.contains(item.uid)) item,
        ]),
      );
    }

    ++_queueMutationSeq;
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: nextQueue));
    _markQueueDirtyAndScheduleSync();
    _logger?.info(
      '[queue] Enqueued ${appendedItems.length} track(s) at end (total=${nextQueue.items.length})',
    );
    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      await _syncQueueToCast(nextQueue);
      _prefetchUpcomingCovers(nextQueue);
      return;
    }
    await _player.appendSources(appendedSources);
    _syncDualDeckAfterQueueMutation();
    await _syncReplayGain();
    _prefetchUpcomingCovers(nextQueue);
    _prefetchUpcomingReplayGain(nextQueue);
    _scheduleAudioPrefetch(nextQueue);
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'enqueue',
          trackIds: [for (final item in appendedItems) item.track.id],
          mode: 'end',
        ),
      );
    }
  }

  /// Inserts [tracks] immediately after the current track without interrupting active playback.
  Future<void> playNext(List<Track> tracks) async {
    if (!_canEditSharedQueue) return;
    _cacheTracksReplayGain(tracks);
    _sharedSession?.cacheTracks(tracks);
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      if (tracks.isEmpty) return;
      await _sharedSession!.sendCommand(
        'enqueue',
        trackIds: [for (final t in tracks) t.id],
        mode: 'next',
        applyResponse: true,
      );
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    final hydratedTracks = [
      for (final t in tracks) _applyCachedReplayGainSync(t),
    ];
    final res = _queueEngine.playNext(_state.queue, hydratedTracks);
    if (res.trackChanged) {
      await playTracks(tracks);
      return;
    }
    final insertStart = (_state.queue.currentIndex + 1).clamp(
      0,
      res.state.items.length,
    );
    final addedCount = res.state.items.length - _state.queue.items.length;
    final insertedItems = <QueueItem>[];
    final insertedSources = <PlaybackTrackSource>[];
    for (var offset = 0; offset < addedCount; offset++) {
      final item = res.state.items[insertStart + offset];
      final src = _buildSource(item);
      if (src != null) {
        insertedItems.add(item);
        insertedSources.add(src);
      }
    }
    if (insertedItems.isEmpty) return;

    final QueueState nextQueue;
    if (insertedItems.length == addedCount) {
      nextQueue = res.state;
    } else {
      final keptUids = {
        for (final item in _state.queue.items) item.uid,
        for (final item in insertedItems) item.uid,
      };
      nextQueue = res.state.copyWith(
        items: List<QueueItem>.unmodifiable([
          ..._state.queue.items.sublist(0, insertStart),
          ...insertedItems,
          ..._state.queue.items.sublist(insertStart),
        ]),
        originalItems: List<QueueItem>.unmodifiable([
          for (final item in res.state.originalItems)
            if (keptUids.contains(item.uid)) item,
        ]),
      );
    }

    ++_queueMutationSeq;
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: nextQueue));
    _markQueueDirtyAndScheduleSync();
    _logger?.info(
      '[queue] Inserted ${insertedItems.length} track(s) as play-next at index=$insertStart '
      '(total=${nextQueue.items.length})',
    );
    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      await _syncQueueToCast(nextQueue);
      _prefetchUpcomingCovers(nextQueue);
      return;
    }
    await _player.insertSources(insertStart, insertedSources);
    _syncDualDeckAfterQueueMutation();
    await _syncReplayGain();
    _prefetchUpcomingCovers(nextQueue);
    _prefetchUpcomingReplayGain(nextQueue);
    _scheduleAudioPrefetch(nextQueue);
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'enqueue',
          trackIds: [for (final item in insertedItems) item.track.id],
          mode: 'next',
        ),
      );
    }
  }

  /// Removes item at [index] without disturbing other playing tracks.
  Future<void> removeQueueItem(int index) async {
    if (!_canEditSharedQueue) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand(
        'removeAt',
        index: index,
        applyResponse: true,
      );
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    final removedUid =
        index >= 0 && index < _state.queue.items.length
            ? _state.queue.items[index].uid
            : null;
    final res = _queueEngine.removeAt(_state.queue, index);
    if (res.state == _state.queue) return;
    if (removedUid != null) {
      _offsetSourceUids.remove(removedUid);
      _cachedAudioUids.remove(removedUid);
    }
    ++_queueMutationSeq;
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    _logger?.info(
      '[queue] Removed item at index=$index '
      '(remaining=${res.state.items.length}, trackChanged=${res.trackChanged})',
    );

    if (res.state.isEmpty) {
      ++_qualityHandoffGen;
      _queuedReanchorTarget = null;
      _queuedReanchorUid = null;
      _queuedReanchorPlayOverride = null;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      _pendingResumePos = null;
      _cancelStallWatchdog();
      _resolvedQualityByUid.clear();
      _preResolvedNextUids.clear();
      _offsetSourceUids.clear();
      _resetCrossfade();
      _logger?.info('[player] State -> stopped (queue emptied)');
      _emit(
        _state.copyWith(
          playing: false,
          position: Duration.zero,
          buffer: Duration.zero,
          duration: Duration.zero,
          clearEffectiveQuality: true,
        ),
      );
      if (_isCasting) {
        _castQueueDirtyForLocal = true;
        await _cast!.pause();
        return;
      }
      _localPlayerHasQueue = false;
      await _player.stop();
      if (_inSharedSession && !_applyingSharedSession) {
        unawaited(_sharedSession!.sendCommand('removeAt', index: index));
      }
      return;
    }

    if (res.trackChanged) {
      ++_qualityHandoffGen;
      _queuedReanchorTarget = null;
      _queuedReanchorUid = null;
      _queuedReanchorPlayOverride = null;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      _pendingResumePos = null;
      _cancelStallWatchdog();
      _resetCrossfade();
      final cur = res.state.currentItem!;
      _scrobbleTracker.startTrack(cur.track.id, _trackDuration(cur.track));
      _emit(
        _state.copyWith(
          position: Duration.zero,
          duration: _trackDuration(cur.track),
          effectiveQuality: _resolvedQualityByUid[cur.uid],
        ),
      );
    }

    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      await _syncQueueToCast(res.state);
      _prefetchUpcomingCovers(res.state);
      _maybeAutoExtend();
      return;
    }

    final shouldPlay = _state.playing;
    await _runSuppressedIndexSync(() async {
      if (res.trackChanged) {
        final nextItem = res.state.currentItem;
        if (nextItem != null && _offsetSourceUids.contains(nextItem.uid)) {
          final cleanSource = _buildSource(nextItem);
          if (cleanSource != null) {
            final nextPreRemoveIdx =
                res.state.currentIndex >= index
                    ? res.state.currentIndex + 1
                    : res.state.currentIndex;
            await _player.replaceSourceAt(nextPreRemoveIdx, cleanSource);
            _recordSingleOffsetSource(cleanSource);
          }
        }
      }
      await _player.removeSourceAt(index);
      if (res.trackChanged) {
        await _player.jumpToIndex(
          res.state.currentIndex,
          play: shouldPlay,
        );
      }
    });
    _syncDualDeckAfterQueueMutation();
    await _syncReplayGain();
    _prefetchUpcomingCovers(res.state);
    _scheduleAudioPrefetch(res.state);
    _maybeAutoExtend();
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(_sharedSession!.sendCommand('removeAt', index: index));
    }
  }

  /// Reorders a queue entry to final target index [newIndex] without interrupting active playback.
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (!_canEditSharedQueue) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      final maxIdx = _state.queue.items.length - 1;
      if (maxIdx < 0) return;
      await _sharedSession!.sendCommand(
        'move',
        fromIndex: oldIndex,
        toIndex: newIndex.clamp(0, maxIdx),
        applyResponse: true,
      );
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    final res = _queueEngine.reorder(_state.queue, oldIndex, newIndex);
    if (res.state == _state.queue) return;
    ++_queueMutationSeq;
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    _logger?.info('[queue] Reordered item $oldIndex -> $newIndex');
    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      await _syncQueueToCast(res.state);
      _prefetchUpcomingCovers(res.state);
      return;
    }
    await _runSuppressedIndexSync(
      () => _player.moveSource(oldIndex, newIndex),
    );
    _syncDualDeckAfterQueueMutation();
    await _syncReplayGain();
    _prefetchUpcomingCovers(res.state);
    _scheduleAudioPrefetch(res.state);
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'move',
          fromIndex: oldIndex,
          toIndex: newIndex.clamp(0, res.state.items.length - 1),
        ),
      );
    }
  }

  /// Clears everything after the current track without interrupting playback.
  Future<void> clearUpNext() async {
    if (!_canEditSharedQueue) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      final kept = _queueEngine.clearUpNext(_state.queue).state;
      await _sharedSession!.sendCommand(
        'setQueue',
        trackIds: [for (final item in kept.items) item.track.id],
        currentIndex: kept.currentIndex,
        applyResponse: true,
      );
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    final curIdx = _state.queue.currentIndex;
    final res = _queueEngine.clearUpNext(_state.queue);
    if (res.state == _state.queue) return;
    _recordQueueUndoSnapshot(
      reason: 'clearUpNext',
      removedCount: _state.queue.items.length - res.state.items.length,
    );
    ++_queueMutationSeq;
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    _logger?.info(
      '[queue] Cleared up-next after index=$curIdx (remaining=${res.state.items.length})',
    );
    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      await _syncQueueToCast(res.state);
      return;
    }
    await _runSuppressedIndexSync(() => _player.clearAfter(curIdx));
    _syncDualDeckAfterQueueMutation();
    await _syncReplayGain();
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'setQueue',
          trackIds: [for (final item in res.state.items) item.track.id],
          currentIndex: res.state.currentIndex,
        ),
      );
    }
  }

  /// Stops playback completely and empties the entire playback queue.
  Future<void> stopAndClearQueue() async {
    if (!_canEditSharedQueue || !_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand(
        'setQueue',
        trackIds: const [],
        currentIndex: -1,
        applyResponse: true,
      );
      await _sharedSession!.sendCommand('pause', applyResponse: true);
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    if (_state.queue.items.isEmpty && !_state.playing) return;
    _recordQueueUndoSnapshot(reason: 'clearQueue');
    ++_mixRequestId;
    ++_queueMutationSeq;
    ++_qualityHandoffGen;
    _retryCount = 0;
    _retryTrackUid = null;
    _queuedReanchorTarget = null;
    _queuedReanchorUid = null;
    _queuedReanchorPlayOverride = null;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _pendingResumePos = null;
    _lastPreloadedWebUid = null;
    _cancelStallWatchdog();
    _resolvedQualityByUid.clear();
    _preResolvedNextUids.clear();
    _offsetSourceUids.clear();
    _resetCrossfade();
    final emptyQueue = QueueState(repeatMode: _state.queue.repeatMode);
    _emit(
      _state.copyWith(
        queue: emptyQueue,
        playing: false,
        buffering: false,
        buildingMix: false,
        position: Duration.zero,
        buffer: Duration.zero,
        duration: Duration.zero,
        retryAttempt: 0,
        clearError: true,
        clearEffectiveQuality: true,
      ),
    );
    _markQueueDirtyAndScheduleSync();
    _logger?.info('[queue] Stopped playback and cleared queue');
    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      await _cast!.pause();
      return;
    }
    _localPlayerHasQueue = false;
    await _runSuppressedIndexSync(() => _player.stop());
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'setQueue',
          trackIds: const [],
          currentIndex: -1,
        ),
      );
      unawaited(_sharedSession!.sendCommand('pause'));
    }
  }

  void _recordQueueUndoSnapshot({
    required String reason,
    int? removedCount,
  }) {
    if (_state.queue.items.isEmpty) return;
    final snapshot = QueueSnapshot(
      queue: _state.queue,
      position: _state.position,
      wasPlaying: _state.playing,
      reason: reason,
      timestamp: DateTime.now(),
    );
    _queueUndoBuffer.push(snapshot);
    final count = removedCount ?? snapshot.trackCount;
    final event = QueueUndoEvent(
      replacedTrackCount: count,
      reason: reason,
      snapshot: snapshot,
      shouldPromptUser: reason == 'clearQueue' || count >= 2,
    );
    if (!_queueUndoCtrl.isClosed) {
      _queueUndoCtrl.add(event);
    }
    onQueueUndoAvailable?.call(event);
  }

  /// Restores the most recent queue snapshot (tracks, current index, shuffle,
  /// repeat mode, and playback position) from the bounded undo ring buffer.
  ///
  /// Returns `true` if a snapshot was restored, or `false` if the undo buffer
  /// is empty or queue editing is disallowed.
  Future<bool> undoQueueChange() async {
    if (_disposed || !_canEditSharedQueue) return false;
    final snapshot = _queueUndoBuffer.pop();
    if (snapshot == null || snapshot.queue.isEmpty) return false;

    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand(
        'setQueue',
        trackIds: [for (final item in snapshot.queue.items) item.track.id],
        currentIndex: snapshot.queue.currentIndex,
        playing: snapshot.wasPlaying,
        positionMs: snapshot.position.inMilliseconds,
        applyResponse: true,
      );
      return true;
    }

    ++_mixRequestId;
    final myMutationSeq = ++_queueMutationSeq;
    ++_qualityHandoffGen;
    _resolvedQualityByUid.clear();
    _preResolvedNextUids.clear();
    _offsetSourceUids.clear();
    _cachedAudioUids.clear();
    _prefetchedLyricsTrackIds.clear();
    _pendingHydration = null;
    _cancelAudioPrefetch();
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = snapshot.position;
    _autoAdvanceAt = null;
    _lastPreloadedWebUid = null;
    _resetCrossfade();
    _cancelStallWatchdog();
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    _lastLocalSessionPlaying = null;
    _lastLocalSessionPlayingAt = null;
    _lastSentSessionPlaying = null;
    _userPausedDuringSessionStart = false;

    final built = _buildSourcesForQueue(snapshot.queue);
    final restoredQueue = built.queue;
    final sources = built.sources;
    if (sources.isEmpty) return false;

    final currentItem = restoredQueue.currentItem;
    if (currentItem != null) {
      _scrobbleTracker.startTrack(
        currentItem.track.id,
        _trackDuration(currentItem.track),
      );
      if (snapshot.position > Duration.zero) {
        _scrobbleTracker.onSeek(snapshot.position);
      }
    }

    final currentQuality =
        currentItem == null ? null : _resolvedQualityByUid[currentItem.uid];
    _emit(
      _state.copyWith(
        queue: restoredQueue,
        playing: snapshot.wasPlaying,
        position: snapshot.position,
        buffer: Duration.zero,
        duration: currentItem == null
            ? Duration.zero
            : _trackDuration(currentItem.track),
        effectiveQuality: currentQuality,
        clearError: true,
        retryAttempt: 0,
        buildingMix: false,
      ),
    );
    _markQueueDirtyAndScheduleSync();
    _logger?.info(
      '[queue] Undid ${snapshot.reason} '
      '(restored=${restoredQueue.items.length} tracks, '
      'index=${restoredQueue.currentIndex}, '
      'pos=${snapshot.position.inMilliseconds}ms)',
    );

    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      _prefetchUpcomingCovers(restoredQueue);
      final cast = _cast!;
      final entries = await cast.buildQueueEntries(
        sources: sources,
        server: _getServer(),
      );
      await cast.loadQueue(
        entries,
        startIndex: restoredQueue.currentIndex,
        repeatMode: restoredQueue.repeatMode,
      );
      if (snapshot.position > Duration.zero) {
        await cast.seek(snapshot.position);
      }
      if (!snapshot.wasPlaying) {
        await cast.pause();
      }
      return true;
    }

    _player.setShuffleModeEnabled(restoredQueue.shuffled);
    _player.setCurrentTrackStarred(
      currentItem?.track.starred.isNotEmpty ?? false,
    );
    await _syncReplayGainForOpen(restoredQueue);
    final effectiveSpeed =
        _shouldLockPlaybackSpeed ? 1.0 : _userPlaybackSpeed;
    if ((effectiveSpeed - 1.0).abs() > 0.001 || _shouldLockPlaybackSpeed) {
      await _player.setPlaybackSpeed(effectiveSpeed);
    }
    if (_disposed || myMutationSeq != _queueMutationSeq) return false;

    await _runSuppressedIndexSync(
      () => _player.openPlaylist(
        sources,
        initialIndex: restoredQueue.currentIndex,
        initialPosition: snapshot.position,
        play: snapshot.wasPlaying,
      ),
    );
    if (_disposed || myMutationSeq != _queueMutationSeq) return false;
    _localPlayerHasQueue = true;
    _castQueueDirtyForLocal = false;
    await _player.setRepeatMode(restoredQueue.repeatMode);
    await _player.setGapless(_getGaplessEnabled());
    _prefetchUpcomingCovers(restoredQueue);
    _scheduleAudioPrefetch(restoredQueue);
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'setQueue',
          trackIds: [for (final item in restoredQueue.items) item.track.id],
          currentIndex: restoredQueue.currentIndex,
          playing: snapshot.wasPlaying,
          positionMs: snapshot.position.inMilliseconds,
        ),
      );
    }
    return true;
  }

  /// Toggles shuffle while keeping the currently playing track uninterrupted.
  Future<void> toggleShuffle() async {
    if (!_canControlSharedPlayback) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      final res = _queueEngine.toggleShuffle(_state.queue);
      await _sharedSession!.sendCommand(
        'setShuffle',
        shuffle: res.state.shuffled,
        trackIds: [for (final item in res.state.items) item.track.id],
        currentIndex: res.state.currentIndex,
        applyResponse: true,
      );
      return;
    }
    await _awaitPendingHydration();
    if (_disposed) return;
    final res = _queueEngine.toggleShuffle(_state.queue);
    if (res.state.items.isEmpty) {
      ++_queueMutationSeq;
      _emit(_state.copyWith(queue: res.state));
      _logger?.info(
        '[queue] Shuffle -> ${res.state.shuffled ? 'on' : 'off'} '
        '(items=0)',
      );
      return;
    }

    PlaybackTrackSource? activeOverride;
    final activeItem = res.state.currentItem;
    if (_activeStartOffset > Duration.zero && activeItem != null) {
      final prevQuality = _resolvedQualityByUid[activeItem.uid];
      activeOverride = _buildSource(
        activeItem,
        timeOffsetSeconds: _activeStartOffset.inSeconds,
      );
      if (prevQuality != null) {
        _resolvedQualityByUid[activeItem.uid] = prevQuality;
      }
    }
    final built = _buildSourcesForQueue(
      res.state,
      overrideIndex: activeOverride != null ? res.state.currentIndex : null,
      overrideSource: activeOverride,
    );
    if (built.sources.isEmpty) return;

    final mutationSeq = ++_queueMutationSeq;
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: built.queue));
    _logger?.info(
      '[queue] Shuffle -> ${built.queue.shuffled ? 'on' : 'off'} '
      '(items=${built.queue.items.length})',
    );
    _markQueueDirtyAndScheduleSync();

    if (_isCasting) {
      _castQueueDirtyForLocal = true;
      final cast = _cast!;
      final entries = await cast.buildQueueEntries(
        sources: built.sources,
        server: _getServer(),
      );
      await cast.loadQueue(
        entries,
        startIndex: built.queue.currentIndex >= 0 ? built.queue.currentIndex : 0,
        startPosition: _state.position,
        repeatMode: built.queue.repeatMode,
        autoPlay: _state.playing,
      );
      _prefetchUpcomingCovers(built.queue);
      return;
    }

    await _enqueueShuffleReconcile(built.queue, built.sources, mutationSeq);
    _syncDualDeckAfterQueueMutation();
    _prefetchUpcomingCovers(built.queue);
    _scheduleAudioPrefetch(built.queue);
  }

  Future<void> _enqueueShuffleReconcile(
    QueueState queue,
    List<PlaybackTrackSource> sources,
    int seq,
  ) async {
    _pendingShuffleReconcile = (queue: queue, sources: sources, seq: seq);
    if (_reconcilingShuffleQueue) {
      await _shuffleReconcileDone?.future;
      return;
    }
    _reconcilingShuffleQueue = true;
    final done = Completer<void>();
    _shuffleReconcileDone = done;
    try {
      while (_pendingShuffleReconcile != null && !_disposed) {
        final target = _pendingShuffleReconcile!;
        _pendingShuffleReconcile = null;
        if (target.seq != _queueMutationSeq) continue;

        await _runSuppressedIndexSync(
          () => _player.reconcileQueueKeepingCurrent(
            target.sources,
            target.queue.currentIndex,
          ),
        );
        if (_disposed) break;
        _recordPlaylistOffsetSources(target.sources);
        await _syncReplayGain();
        if (_pendingShuffleReconcile == null &&
            target.seq == _queueMutationSeq &&
            _inSharedSession &&
            !_applyingSharedSession) {
          unawaited(
            _sharedSession!.sendCommand(
              'setShuffle',
              shuffle: target.queue.shuffled,
              trackIds: [for (final item in target.queue.items) item.track.id],
              currentIndex: target.queue.currentIndex,
              positionMs: _state.position.inMilliseconds,
            ),
          );
        }
      }
    } finally {
      _reconcilingShuffleQueue = false;
      if (!done.isCompleted) {
        done.complete();
      }
      if (identical(_shuffleReconcileDone, done)) {
        _shuffleReconcileDone = null;
      }
    }
  }

  Future<void> cycleRepeatMode() async =>
      setRepeatMode(_state.queue.repeatMode.next);

  Future<void> setRepeatMode(RepeatMode nextMode) async {
    if (!_canControlSharedPlayback) return;
    if (_state.queue.repeatMode == nextMode) return;
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      await _sharedSession!.sendCommand(
        'setRepeat',
        repeatMode: _repeatModeToWire(nextMode),
        applyResponse: true,
      );
      return;
    }
    final nextQueue = _state.queue.copyWith(repeatMode: nextMode);
    _lastPreloadedWebUid = null;
    _emit(_state.copyWith(queue: nextQueue));
    _logger?.info('[queue] Repeat mode -> ${nextMode.name}');
    if (_isCasting) {
      await _syncQueueToCast(nextQueue);
      return;
    }
    await _player.setRepeatMode(nextMode);
    _syncDualDeckAfterQueueMutation();
    if (_inSharedSession && !_applyingSharedSession) {
      unawaited(
        _sharedSession!.sendCommand(
          'setRepeat',
          repeatMode: _repeatModeToWire(nextMode),
        ),
      );
    }
  }

  Future<void> setVolume(double volume01) async {
    final v = volume01.clamp(0.0, 1.0);
    _emit(_state.copyWith(volume: v));
    if (_isRemoteSessionControlling && !_applyingSharedSession) {
      final target = _sharedSession?.state.primaryRemoteOutputDevice;
      if (target != null) {
        unawaited(_sharedSession!.setDeviceVolume(target.deviceId, v));
      }
      return;
    }
    if (_isCasting) {
      await _cast!.setVolume(v);
    } else {
      _localVolumeBeforeCast = null;
      _localVolumeBeforeRemote = null;
      await _player.setVolume(v);
      if (_inSharedSession &&
          !_applyingSharedSession &&
          _sharedSession!.state.deviceId.isNotEmpty) {
        _lastKnownServerDeviceVolumeSessionId = _sharedSession!.state.session?.id;
        _lastKnownServerDeviceVolume = v;
        unawaited(
          _sharedSession!.setDeviceVolume(_sharedSession!.state.deviceId, v),
        );
      }
    }
  }

  Future<void> applyPlaybackPreferences({bool qualityChanged = false}) async {
    _smartAlbumCrossfadeOverride = null;
    await _applyEngineSettings();
    _logger?.info(
      '[player] Applied preferences '
      '(replayGain=${_getReplayGainMode().id}, '
      'preAmp=${_getReplayGainPreAmpDb().toStringAsFixed(1)}dB, '
      'fallback=${_getReplayGainFallbackPreAmpDb().toStringAsFixed(1)}dB, '
      'gapless=${_getGaplessEnabled()}, '
      'smartAlbumCrossfade=$smartAlbumCrossfadeEnabled, '
      'qualityChanged=$qualityChanged)',
    );
    if (qualityChanged && _state.queue.items.isNotEmpty) {
      if (_disposed ||
          _isCasting ||
          _isRemoteSessionControlling ||
          !_localPlayerHasQueue) {
        return;
      }
      _preResolvedNextUids.clear();
      _lastPreloadedWebUid = null;
      await _refreshInactiveQueueSources();
      if (_disposed || _isCasting || _isRemoteSessionControlling) return;
      final activeItem = _state.queue.currentItem;
      if (activeItem == null) return;
      final expected = _expectedQualityFor(activeItem.track);
      final current = _resolvedQualityByUid[activeItem.uid];
      final gen = ++_qualityHandoffGen;
      if (expected == null || expected == current) return;
      if (expected.source == PlaybackSource.download) return;
      final publicUrl = _resolveExternalStreamUrl(activeItem.track);
      if (publicUrl != null && publicUrl.isNotEmpty) return;
      unawaited(_handoffActiveQuality(gen, activeItem, expected));
    }
  }

  Future<void> _handoffActiveQuality(
    int gen,
    QueueItem activeItem,
    ResolvedQuality expectedQuality,
  ) async {
    if (_disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        gen != _qualityHandoffGen) {
      return;
    }
    final mutationSeq = _queueMutationSeq;
    final items = _state.queue.items;
    final curIdx = _state.queue.currentIndex;
    if (curIdx < 0 || curIdx >= items.length) return;
    if (items[curIdx].uid != activeItem.uid) return;

    final trackDur = _state.duration > Duration.zero
        ? _state.duration
        : _trackDuration(activeItem.track);
    final curPos =
        _state.position < Duration.zero ? Duration.zero : _state.position;
    if (_state.playing &&
        trackDur > Duration.zero &&
        trackDur - curPos <= const Duration(seconds: 6)) {
      return;
    }

    final isTranscoded =
        (expectedQuality.requestFormat ?? '').isNotEmpty &&
        expectedQuality.requestFormat != 'raw';
    if (isTranscoded &&
        curPos >= const Duration(seconds: 2) &&
        !_canUseTranscodeOffset()) {
      return;
    }
    final wasPlaying = _state.playing;

    int? offsetSec;
    Duration streamPos;
    Duration? handoffAt;
    if (!wasPlaying || curPos < const Duration(seconds: 2)) {
      if (isTranscoded && curPos > Duration.zero) {
        offsetSec = curPos.inSeconds;
        streamPos = curPos - Duration(seconds: offsetSec);
      } else {
        offsetSec = null;
        streamPos = curPos;
      }
      handoffAt = null;
    } else if (isTranscoded) {
      var targetSec = curPos.inSeconds + 3;
      if (Duration(seconds: targetSec) - curPos < const Duration(seconds: 2)) {
        targetSec += 1;
      }
      final maxSec =
          trackDur > const Duration(seconds: 2)
              ? trackDur.inSeconds - 2
              : targetSec;
      if (targetSec > maxSec) return;
      offsetSec = targetSec;
      streamPos = Duration.zero;
      handoffAt = Duration(seconds: targetSec);
    } else {
      final ahead = curPos + const Duration(seconds: 3);
      final maxTarget = trackDur > const Duration(seconds: 2)
          ? trackDur - const Duration(seconds: 2)
          : ahead;
      final target = ahead > maxTarget ? maxTarget : ahead;
      if (target <= curPos) return;
      offsetSec = null;
      streamPos = target;
      handoffAt = target;
    }

    final prevQuality = _resolvedQualityByUid[activeItem.uid];
    final prevCached = _cachedAudioUids.contains(activeItem.uid);
    final prevCacheKey = _audioCacheKeyByUid[activeItem.uid];
    var targetCached = prevCached;
    String? targetCacheKey = prevCacheKey;
    void restoreActiveMeta() {
      if (prevQuality != null) {
        _resolvedQualityByUid[activeItem.uid] = prevQuality;
      }
      if (prevCached) {
        _cachedAudioUids.add(activeItem.uid);
      } else {
        _cachedAudioUids.remove(activeItem.uid);
      }
      if (prevCacheKey != null) {
        _audioCacheKeyByUid[activeItem.uid] = prevCacheKey;
      } else {
        _audioCacheKeyByUid.remove(activeItem.uid);
      }
    }

    final rebuilt = <PlaybackTrackSource>[];
    for (var i = 0; i < items.length; i++) {
      final src = i == curIdx
          ? _buildSource(items[i], timeOffsetSeconds: offsetSec)
          : _buildSource(items[i]);
      if (i == curIdx) {
        targetCached = _cachedAudioUids.contains(activeItem.uid);
        targetCacheKey = _audioCacheKeyByUid[activeItem.uid];
        restoreActiveMeta();
      }
      if (src == null) {
        restoreActiveMeta();
        return;
      }
      rebuilt.add(src);
    }
    final activeSource = rebuilt[curIdx];
    final targetQuality = activeSource.quality;

    var ok = false;
    _logger?.info(
      '[player] Quality handoff started for id=${activeItem.track.id}: '
      '${prevQuality?.chipLabel ?? 'none'} -> ${targetQuality.chipLabel} '
      '(offsetSec=${offsetSec ?? 0})',
    );
    await _runSuppressedIndexSync(() async {
      ok = await _player.handoffActivePlaylist(
        rebuilt,
        initialIndex: curIdx,
        streamPosition: streamPos,
        handoffAt: handoffAt,
        play: wasPlaying,
        isCancelled: () =>
            _disposed ||
            _isCasting ||
            _isRemoteSessionControlling ||
            gen != _qualityHandoffGen ||
            mutationSeq != _queueMutationSeq ||
            _state.queue.currentItem?.uid != activeItem.uid ||
            _state.playing != wasPlaying,
      );
    });
    if (!ok ||
        _disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        gen != _qualityHandoffGen ||
        mutationSeq != _queueMutationSeq ||
        _state.queue.currentItem?.uid != activeItem.uid ||
        _state.playing != wasPlaying) {
      if (!ok) {
        _logger?.warn(
          '[player] Quality handoff aborted/failed for id=${activeItem.track.id} '
          '(target=${targetQuality.chipLabel})',
        );
      }
      return;
    }
    _resolvedQualityByUid[activeItem.uid] = targetQuality;
    if (targetCached) {
      _cachedAudioUids.add(activeItem.uid);
    } else {
      _cachedAudioUids.remove(activeItem.uid);
    }
    if (targetCacheKey != null) {
      _audioCacheKeyByUid[activeItem.uid] = targetCacheKey;
    } else {
      _audioCacheKeyByUid.remove(activeItem.uid);
    }
    _activeStartOffset = activeSource.startOffset;
    _recordPlaylistOffsetSources(rebuilt);
    if (handoffAt != null) {
      _lastObservedPosition = handoffAt;
    }
    _logger?.info(
      '[player] Quality handoff completed for id=${activeItem.track.id} -> '
      '${targetQuality.chipLabel}',
    );
    _emit(_state.copyWith(effectiveQuality: targetQuality));
  }

  bool _isCurrentTrackTranscoded() {
    final activeItem = _state.queue.currentItem;
    if (activeItem != null && _cachedAudioUids.contains(activeItem.uid)) {
      return false;
    }
    final curQuality = activeItem == null
        ? _state.effectiveQuality
        : (_resolvedQualityByUid[activeItem.uid] ?? _state.effectiveQuality);
    return curQuality != null &&
        curQuality.source == PlaybackSource.stream &&
        (curQuality.requestFormat ?? '').isNotEmpty &&
        curQuality.requestFormat != 'raw';
  }

  bool get _usesTranscodeOffsetSeeking =>
      _activeStartOffset > Duration.zero ||
      (_isCurrentTrackTranscoded() && _canUseTranscodeOffset());

  Future<void> _handleSeekBeforeOffset(
    Duration target, {
    bool? playOverride,
  }) async {
    if (_disposed || _isCasting || _isRemoteSessionControlling) return;
    await _awaitPendingHydration();
    if (_disposed || _isCasting || _isRemoteSessionControlling) return;
    final initialItem = _state.queue.currentItem;
    if (initialItem == null) return;

    final trackDur = _trackDuration(initialItem.track);
    final effectiveDur = _state.duration > Duration.zero ? _state.duration : trackDur;
    final firstTarget = target < Duration.zero
        ? Duration.zero
        : (effectiveDur > Duration.zero && target > effectiveDur
              ? effectiveDur
              : target);

    final canReanchorTranscode =
        _activeStartOffset > Duration.zero ||
        (_isCurrentTrackTranscoded() && _canUseTranscodeOffset());
    if (!canReanchorTranscode) {
      _lastObservedPosition = firstTarget;
      if (_player.isStreamSeekable) {
        _pendingResumePos = null;
        _emit(_state.copyWith(position: firstTarget));
        await _player.seek(firstTarget);
      } else {
        _pendingResumePos = firstTarget > Duration.zero ? firstTarget : null;
        _emit(_state.copyWith(position: firstTarget, buffer: firstTarget));
      }
      return;
    }

    if (_reanchoringSeek) {
      _queuedReanchorTarget = firstTarget;
      _queuedReanchorUid = initialItem.uid;
      _queuedReanchorPlayOverride = playOverride;
      _lastObservedPosition = firstTarget;
      _emit(_state.copyWith(position: firstTarget, buffer: firstTarget));
      await _reanchorDone?.future;
      if (_disposed) return;
      return;
    }

    _reanchoringSeek = true;
    final done = Completer<void>();
    _reanchorDone = done;
    _queuedReanchorTarget = firstTarget;
    _queuedReanchorUid = initialItem.uid;
    _queuedReanchorPlayOverride = playOverride;
    try {
      while (_queuedReanchorTarget != null &&
          !_disposed &&
          !_isCasting &&
          !_isRemoteSessionControlling) {
        final nextTarget = _queuedReanchorTarget!;
        final targetUid = _queuedReanchorUid;
        final nextPlayOverride = _queuedReanchorPlayOverride;
        _queuedReanchorTarget = null;
        _queuedReanchorUid = null;
        _queuedReanchorPlayOverride = null;

        final activeItem = _state.queue.currentItem;
        final items = _state.queue.items;
        final curIdx = _state.queue.currentIndex;
        if (activeItem == null ||
            activeItem.uid != targetUid ||
            curIdx < 0 ||
            curIdx >= items.length) {
          break;
        }

        final gen = ++_qualityHandoffGen;
        final wasPlaying = nextPlayOverride ?? _state.playing;
        final curTrackDur = _trackDuration(activeItem.track);
        final durBound = curTrackDur > Duration.zero ? curTrackDur : _state.duration;
        final clampedTarget = nextTarget < Duration.zero
            ? Duration.zero
            : (durBound > Duration.zero && nextTarget > durBound
                  ? durBound
                  : nextTarget);
        final int? offsetSec =
            clampedTarget.inSeconds > 0 ? clampedTarget.inSeconds : null;

        final rebuilt = <PlaybackTrackSource>[];
        for (var i = 0; i < items.length; i++) {
          final src = i == curIdx
              ? _buildSource(items[i], timeOffsetSeconds: offsetSec)
              : _buildSource(items[i]);
          if (src == null) break;
          rebuilt.add(src);
        }
        if (rebuilt.length != items.length || gen != _qualityHandoffGen || _disposed) {
          continue;
        }

        final activeSource = rebuilt[curIdx];
        final isAlignedTranscode =
            offsetSec != null && activeSource.startOffset > Duration.zero;
        final emitPos = isAlignedTranscode
            ? activeSource.startOffset
            : clampedTarget;
        _activeStartOffset = activeSource.startOffset;
        _lastObservedPosition = emitPos;
        _logger?.info(
          '[player] Transcode seek reanchor to ${_formatDuration(emitPos)} '
          '(offsetSec=${offsetSec ?? 0}, track=${activeItem.track.id})',
        );
        _emit(
          _state.copyWith(
            position: emitPos,
            buffer: emitPos,
            duration: durBound > Duration.zero ? durBound : null,
            effectiveQuality: activeSource.quality,
          ),
        );
        _suppressInterruptedErrorsUntil =
            DateTime.now().add(const Duration(seconds: 2));
        final myMutationSeq = _queueMutationSeq;
        await _runSuppressedIndexSync(() async {
          await _player.openPlaylist(
            rebuilt,
            initialIndex: curIdx,
            play: wasPlaying,
          );
          if (_disposed ||
              _isCasting ||
              _isRemoteSessionControlling ||
              gen != _qualityHandoffGen ||
              myMutationSeq != _queueMutationSeq ||
              _state.queue.currentItem?.uid != activeItem.uid) {
            return;
          }
          _recordPlaylistOffsetSources(rebuilt);
          _localPlayerHasQueue = true;
          _castQueueDirtyForLocal = false;
          if (!isAlignedTranscode && emitPos > Duration.zero) {
            if (_player.isStreamSeekable) {
              await _player.seek(emitPos);
            } else {
              _pendingResumePos = emitPos;
            }
          }
        });
      }
    } finally {
      _reanchoringSeek = false;
      _queuedReanchorTarget = null;
      _queuedReanchorUid = null;
      _queuedReanchorPlayOverride = null;
      if (!_disposed && !_isCasting && !_isRemoteSessionControlling) {
        final actualPlaying = _player.playing;
        if (_state.playing != actualPlaying) {
          _emit(_state.copyWith(playing: actualPlaying));
        }
      }
      if (!done.isCompleted) {
        done.complete();
      }
      if (identical(_reanchorDone, done)) {
        _reanchorDone = null;
      }
    }
  }

  void dismissError() {
    _emit(_state.copyWith(clearError: true));
  }

  void _recordPlaylistOffsetSources(List<PlaybackTrackSource> sources) {
    _offsetSourceUids
      ..clear()
      ..addAll(
        sources
            .where((s) => s.startOffset > Duration.zero)
            .map((s) => s.uid),
      );
  }

  void _recordSingleOffsetSource(PlaybackTrackSource source) {
    if (source.startOffset > Duration.zero) {
      _offsetSourceUids.add(source.uid);
    } else {
      _offsetSourceUids.remove(source.uid);
    }
  }

  Future<void> _cleanOffsetSourceForUid(
    String? uid, {
    int? excludeIndex,
  }) async {
    if (uid == null || _isCasting || _disposed) return;
    if (!_offsetSourceUids.contains(uid)) return;
    final items = _state.queue.items;
    final idx = items.indexWhere((i) => i.uid == uid);
    if (idx < 0) {
      _offsetSourceUids.remove(uid);
      return;
    }
    if (idx == excludeIndex || idx == _state.queue.currentIndex) return;
    final cleanSource = _buildSource(items[idx]);
    if (cleanSource == null) return;
    await _runSuppressedIndexSync(
      () => _player.replaceSourceAt(idx, cleanSource),
    );
    _recordSingleOffsetSource(cleanSource);
  }

  Future<bool> _jumpQueueState(
    QueueState nextQueue, {
    bool clearError = true,
    bool sendCastJump = true,
    bool? playOverride,
  }) async {
    final myJumpSeq = ++_jumpOpSeq;
    final myMutationSeq = _queueMutationSeq;
    if (_pendingHydration != null) {
      await _awaitPendingHydration();
    }
    if (_disposed ||
        _isRemoteSessionControlling ||
        myJumpSeq != _jumpOpSeq ||
        myMutationSeq != _queueMutationSeq) {
      return false;
    }
    final prevUid = _state.queue.currentItem?.uid;
    ++_qualityHandoffGen;
    _queuedReanchorTarget = null;
    _queuedReanchorUid = null;
    _queuedReanchorPlayOverride = null;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _pendingResumePos = null;
    _pendingJumpTargetUid = null;
    _pendingJumpPrevUid = null;
    _pendingJumpSetAt = null;
    _autoAdvanceAt = null;
    _resetCrossfade();
    _cancelStallWatchdog();
    var item = nextQueue.currentItem;
    var replayGainEnriched = false;
    if (item != null) {
      final cachedTrack = _applyCachedReplayGainSync(item.track);
      if (!identical(cachedTrack, item.track)) {
        nextQueue = _replaceTrackInQueuePreservingUid(
          nextQueue,
          nextQueue.currentIndex,
          cachedTrack,
        );
        item = nextQueue.currentItem;
        replayGainEnriched = true;
      }
      // IMPERATIVE: Fetch missing ReplayGain BEFORE jumping to the track so
      // loud tracks never blare out for the first fraction of a second.
      if (item != null && !_isCasting && _needsReplayGainFetch(item.track)) {
        _emit(
          _state.copyWith(
            queue: nextQueue,
            position: Duration.zero,
            buffer: Duration.zero,
            duration: _trackDuration(item.track),
            effectiveQuality: _resolvedQualityByUid[item.uid],
            clearError: clearError,
            retryAttempt: 0,
          ),
        );
        final enriched = await _ensureTrackReplayGain(item.track);
        if (_disposed ||
            _isRemoteSessionControlling ||
            myJumpSeq != _jumpOpSeq ||
            myMutationSeq != _queueMutationSeq) {
          return false;
        }
        if (enriched.replayGain.hasAny) {
          nextQueue = _replaceTrackInQueuePreservingUid(
            nextQueue,
            nextQueue.currentIndex,
            enriched,
          );
          item = nextQueue.currentItem;
          replayGainEnriched = true;
        }
      }
    }
    if (item != null) {
      _pendingJumpTargetUid = item.uid;
      _pendingJumpPrevUid = prevUid != item.uid ? prevUid : null;
      _pendingJumpSetAt = DateTime.now();
      PlaybackTrackSource? refreshed;
      if (!_isCasting && _localPlayerHasQueue) {
        final expectedQuality = _expectedQualityFor(item.track);
        final needsQualityRefresh = expectedQuality != null &&
            _resolvedQualityByUid[item.uid] != expectedQuality;
        final needsOffsetCleanup = _offsetSourceUids.contains(item.uid);
        if (needsQualityRefresh || needsOffsetCleanup) {
          refreshed = _buildSource(item);
        }
      }
      _scrobbleTracker.startTrack(item.track.id, _trackDuration(item.track));
      if (_resolvedQualityByUid[item.uid]?.source == PlaybackSource.download) {
        _onLocalTrackPlayed?.call(item.track.id);
      }
      _retryCount = 0;
      _retryTrackUid = null;
      _logger?.info(
        '[player] Track switch (${_formatTrackMeta(item.track, quality: _resolvedQualityByUid[item.uid], isCast: _isCasting)}, '
        'index=${nextQueue.currentIndex}/${nextQueue.items.length})',
      );
      _emit(
        _state.copyWith(
          queue: nextQueue,
          position: Duration.zero,
          buffer: Duration.zero,
          duration: _trackDuration(item.track),
          effectiveQuality: _resolvedQualityByUid[item.uid],
          clearError: clearError,
          retryAttempt: 0,
        ),
      );
      _markQueueDirtyAndScheduleSync();
      _prefetchUpcomingCovers(nextQueue);
      _prefetchUpcomingReplayGain(nextQueue);
      _scheduleAudioPrefetch(nextQueue);
      if (refreshed != null) {
        final toReplace = refreshed;
        await _runSuppressedIndexSync(
          () => _player.replaceSourceAt(nextQueue.currentIndex, toReplace),
        );
        _recordSingleOffsetSource(toReplace);
      } else if (replayGainEnriched && !_isCasting && _localPlayerHasQueue) {
        await _player.updateTrackMetadata(nextQueue.currentIndex, item.track);
      }
    }
    if (_disposed ||
        _isRemoteSessionControlling ||
        myJumpSeq != _jumpOpSeq ||
        myMutationSeq != _queueMutationSeq) {
      return false;
    }
    if (_isCasting) {
      if (sendCastJump) {
        await _cast!.jumpToItemAt(nextQueue.currentIndex);
        if (_disposed ||
            _isRemoteSessionControlling ||
            myJumpSeq != _jumpOpSeq ||
            myMutationSeq != _queueMutationSeq) {
          return false;
        }
      }
      return true;
    }
    if (!_localPlayerHasQueue) {
      final loaded = await _ensureLocalPlayerLoadedFromState(
        play: playOverride ?? _state.playing,
        overridePosition: Duration.zero,
      );
      return loaded &&
          !_disposed &&
          !_isCasting &&
          !_isRemoteSessionControlling &&
          myJumpSeq == _jumpOpSeq;
    }
    await _syncReplayGain(nextQueue);
    if (_disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        myJumpSeq != _jumpOpSeq ||
        myMutationSeq != _queueMutationSeq) {
      return false;
    }
    await _runSuppressedIndexSync(
      () => _player.jumpToIndex(nextQueue.currentIndex, play: playOverride),
    );
    if (prevUid != null && prevUid != item?.uid) {
      unawaited(
        _cleanOffsetSourceForUid(
          prevUid,
          excludeIndex: nextQueue.currentIndex,
        ).catchError((Object _) {}),
      );
    }
    return !_disposed &&
        !_isCasting &&
        !_isRemoteSessionControlling &&
        myJumpSeq == _jumpOpSeq &&
        myMutationSeq == _queueMutationSeq;
  }

  void _onEngineIndexChanged(EngineIndexEvent event) {
    if (_dualDeckOverlapActive || _dualDeckCommitting) {
      if (_dualDeckOverlapActive && !_dualDeckCommitting) {
        final target = _nextCrossfadeTarget();
        if (target != null) {
          _stopCrossfadeRampTimer();
          unawaited(_commitDualDeckCrossfade(target));
        }
      }
      return;
    }
    final nativeIndex = event.index;
    if (nativeIndex < 0 || nativeIndex >= _state.queue.items.length) return;
    final pendingUid = _pendingJumpTargetUid;
    final pendingPrevUid = _pendingJumpPrevUid;
    final pendingAt = _pendingJumpSetAt;
    if (pendingUid != null && pendingAt != null) {
      if (DateTime.now().difference(pendingAt) < _pendingJumpGuardWindow) {
        final eventUid = event.uid ?? _state.queue.items[nativeIndex].uid;
        if (eventUid == pendingUid) {
          _pendingJumpTargetUid = null;
          _pendingJumpPrevUid = null;
          _pendingJumpSetAt = null;
        } else if (pendingPrevUid != null && eventUid == pendingPrevUid) {
          // Ignore stale async engine index events for the previous track
          // arriving right after an explicit queue jump.
          return;
        } else {
          // Genuine advance/jump to a new track — clear the guard and accept.
          _pendingJumpTargetUid = null;
          _pendingJumpPrevUid = null;
          _pendingJumpSetAt = null;
        }
      } else {
        _pendingJumpTargetUid = null;
        _pendingJumpPrevUid = null;
        _pendingJumpSetAt = null;
      }
    }
    final activeUid = _state.queue.currentItem?.uid;
    if (event.uid != null && event.uid == activeUid) {
      if (_isInPlaceLoopMode &&
          _state.playing &&
          _state.duration > const Duration(seconds: 2) &&
          _lastObservedPosition >=
              _state.duration - const Duration(seconds: 4)) {
        _lastObservedPosition = Duration.zero;
        _onInPlaceTrackLooped();
      }
      return;
    }
    if (nativeIndex == _state.queue.currentIndex) {
      if (_isInPlaceLoopMode &&
          _state.playing &&
          _state.duration > const Duration(seconds: 2) &&
          _lastObservedPosition >=
              _state.duration - const Duration(seconds: 4)) {
        _lastObservedPosition = Duration.zero;
        _onInPlaceTrackLooped();
      }
      return;
    }
    if (event.uid != null && _state.queue.items[nativeIndex].uid != event.uid) {
      final resolvedIdx = _state.queue.items.indexWhere(
        (i) => i.uid == event.uid,
      );
      if (resolvedIdx < 0 || resolvedIdx == _state.queue.currentIndex) return;
      _applyEngineTrackSwitch(resolvedIdx);
      return;
    }
    _applyEngineTrackSwitch(nativeIndex);
  }

  void _applyEngineTrackSwitch(int nextIndex) {
    final prevItem = _state.queue.currentItem;
    final prevUid = prevItem?.uid;
    final nextItem =
        nextIndex >= 0 && nextIndex < _state.queue.items.length
            ? _state.queue.items[nextIndex]
            : null;
    final bypassCrossfade = prevItem != null &&
        nextItem != null &&
        _shouldBypassCrossfadeForTransition(prevItem.track, nextItem.track);
    ++_qualityHandoffGen;
    _queuedReanchorTarget = null;
    _queuedReanchorUid = null;
    _queuedReanchorPlayOverride = null;
    _activeStartOffset = Duration.zero;
    _autoAdvancePrevPos = _lastObservedPosition;
    _autoAdvanceAt = DateTime.now();
    _lastObservedPosition = Duration.zero;
    _lastPreloadedWebUid = null;
    _cancelStallWatchdog();
    if (_state.sleepTimerMode == SleepTimerMode.endOfTrack) {
      _resetCrossfade();
      unawaited(_triggerEndOfTrackSleep());
    } else if (_state.sleepTimerMode == SleepTimerMode.endOfAlbum &&
        _isEndOfAlbumTransition(prevItem?.track, nextItem?.track)) {
      _resetCrossfade();
      unawaited(_triggerEndOfAlbumSleep());
    } else {
      _applyCrossfadeMultiplier(
        _crossfadeEngine.onTrackAutoAdvanced(allowFadeIn: !bypassCrossfade),
      );
    }
    final nextQueue = _state.queue.copyWith(currentIndex: nextIndex);
    final item = nextQueue.currentItem;
    if (item != null) {
      _pendingJumpTargetUid = null;
      _pendingJumpPrevUid = null;
      _pendingJumpSetAt = null;
      _scrobbleTracker.startTrack(item.track.id, _trackDuration(item.track));
      if (_resolvedQualityByUid[item.uid]?.source == PlaybackSource.download) {
        _onLocalTrackPlayed?.call(item.track.id);
      }
      _logger?.info(
        '[player] Auto-advance track (${_formatTrackMeta(item.track, quality: _resolvedQualityByUid[item.uid], isCast: _isCasting)}, '
        'index=$nextIndex/${nextQueue.items.length})',
      );
    }
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    _lastLocalSessionPlaying = null;
    _lastLocalSessionPlayingAt = null;
    _lastSentSessionPlaying = null;
    _userPausedDuringSessionStart = false;
    _emit(
      _state.copyWith(
        queue: nextQueue,
        position: Duration.zero,
        buffer: Duration.zero,
        duration: item == null ? Duration.zero : _trackDuration(item.track),
        effectiveQuality: item == null ? null : _resolvedQualityByUid[item.uid],
        retryAttempt: 0,
      ),
    );
    _markQueueDirtyAndScheduleSync();
    _reportSessionAutoLoopOrAdvance(
      isSameTrackLoop: false,
      targetIndex: nextIndex,
    );
    unawaited(_syncReplayGain(nextQueue));
    if (prevUid != null && prevUid != item?.uid) {
      unawaited(
        _cleanOffsetSourceForUid(prevUid, excludeIndex: nextIndex),
      );
    }
    _prefetchUpcomingCovers(nextQueue);
    _prefetchUpcomingReplayGain(nextQueue);
    _scheduleAudioPrefetch(nextQueue);
    _maybeAutoExtend();
  }

  static const int _coverPrefetchLookahead = 3;
  static const int _coverPrefetchSizeBucket = 640;
  static const int _audioPrefetchLookahead = 2;
  static const int _lyricsPrefetchLookahead = 2;
  static const int _maxPrefetchedLyricsTrackIds = 200;
  static const Duration _audioPrefetchDebounce = Duration(milliseconds: 300);
  static const Duration _audioPrefetchBufferingGrace =
      Duration(milliseconds: 900);

  void _prefetchUpcomingCovers(QueueState queue) {
    final prefetch = _prefetchCoverArt;
    final precacheLocal = _precacheCoverImage;
    if ((prefetch == null && precacheLocal == null) ||
        _disposed ||
        queue.items.isEmpty) {
      return;
    }
    final isOffline = _getNetworkCondition() == NetworkCondition.offline;
    final server = _getServer();

    final start = queue.currentIndex;
    if (start < 0 || start >= queue.items.length) return;

    final items = queue.items;
    final total = items.length;
    final maxCount = min(1 + _coverPrefetchLookahead, total);
    final seenCoverIds = <String>{};
    final seenLocalPaths = <String>{};

    for (var offset = 0; offset < maxCount; offset++) {
      final int idx;
      if (start + offset < total) {
        idx = start + offset;
      } else if (queue.repeatMode == RepeatMode.all) {
        idx = (start + offset) % total;
      } else {
        break;
      }
      final track = items[idx].track;
      final localCoverPath = _getLocalCoverPath?.call(track);
      if (localCoverPath != null && localCoverPath.isNotEmpty) {
        if (precacheLocal != null && seenLocalPaths.add(localCoverPath)) {
          unawaited(precacheLocal(localCoverPath).catchError((Object _) {}));
        }
        continue;
      }
      if (prefetch == null || isOffline || server == null) continue;
      final coverId = track.coverArt.isNotEmpty
          ? track.coverArt
          : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : track.id);
      if (coverId.isEmpty || !seenCoverIds.add(coverId)) continue;
      final uri = buildCoverArtUri(
        server,
        coverId,
        size: _coverPrefetchSizeBucket,
      );
      if (uri == null) continue;
      unawaited(prefetch(uri, _coverPrefetchSizeBucket).catchError((Object _) {}));
    }
  }

  void _cancelAudioPrefetch() {
    _audioPrefetchTimer?.cancel();
    _audioPrefetchTimer = null;
    _audioPrefetchDeferredForBuffering = false;
  }

  void _scheduleAudioPrefetch(QueueState queue) {
    _cancelAudioPrefetch();
    final canPrefetchAudio =
        _prefetchAudioStream != null && !kIsWeb && !_isCasting;
    final canPrefetchLyrics = _prefetchLyrics != null;
    if ((!canPrefetchAudio && !canPrefetchLyrics) ||
        _disposed ||
        queue.items.isEmpty ||
        _getNetworkCondition() == NetworkCondition.offline ||
        _getServer() == null) {
      return;
    }
    _audioPrefetchTimer = Timer(_audioPrefetchDebounce, () {
      _audioPrefetchTimer = null;
      if (_disposed) return;
      if ((_player.buffering || _state.buffering) &&
          !_audioPrefetchDeferredForBuffering) {
        // Hold off heavy background audio/lyrics prefetch while the active
        // track is still establishing its initial buffer; bufferingStream
        // fires prefetch immediately once buffering settles, or after the
        // grace timer as a fallback.
        _audioPrefetchDeferredForBuffering = true;
        _audioPrefetchTimer = Timer(_audioPrefetchBufferingGrace, () {
          _audioPrefetchTimer = null;
          _audioPrefetchDeferredForBuffering = false;
          if (_disposed) return;
          final curQueue = _state.queue;
          _runAudioPrefetch(curQueue);
          _prefetchUpcomingLyrics(curQueue);
        });
        return;
      }
      final curQueue = _state.queue;
      _runAudioPrefetch(curQueue);
      _prefetchUpcomingLyrics(curQueue);
    });
  }

  void _prefetchUpcomingLyrics(QueueState queue) {
    final prefetch = _prefetchLyrics;
    if (prefetch == null ||
        _disposed ||
        queue.items.isEmpty ||
        _getNetworkCondition() == NetworkCondition.offline ||
        _getServer() == null) {
      return;
    }

    final start = queue.currentIndex;
    final items = queue.items;
    final total = items.length;
    if (start < 0 || start >= total) return;

    for (var offset = 1; offset <= _lyricsPrefetchLookahead; offset++) {
      final int idx;
      if (start + offset < total) {
        idx = start + offset;
      } else if (queue.repeatMode == RepeatMode.all && total > 1) {
        idx = (start + offset) % total;
      } else {
        break;
      }
      if (idx == start) continue;
      final track = items[idx].track;
      if (track.id.isEmpty) continue;
      if (ScrobbleTracker.isFederatedTrackId(track.id)) continue;
      if ((_resolveExternalStreamUrl(track) ?? '').isNotEmpty) continue;
      if (_prefetchedLyricsTrackIds.contains(track.id)) continue;
      while (_prefetchedLyricsTrackIds.length >= _maxPrefetchedLyricsTrackIds) {
        _prefetchedLyricsTrackIds.remove(_prefetchedLyricsTrackIds.first);
      }
      _prefetchedLyricsTrackIds.add(track.id);
      unawaited(prefetch(track).catchError((Object _) {}));
    }
  }

  void _runAudioPrefetch(QueueState queue) {
    final prefetch = _prefetchAudioStream;
    if (prefetch == null ||
        _disposed ||
        kIsWeb ||
        _isCasting ||
        queue.items.isEmpty ||
        _getNetworkCondition() == NetworkCondition.offline) {
      return;
    }
    final server = _getServer();
    if (server == null) return;

    final start = queue.currentIndex;
    final items = queue.items;
    final total = items.length;
    if (start < 0 || start >= total) return;

    final seenUids = <String>{};
    for (var offset = 1; offset <= _audioPrefetchLookahead; offset++) {
      final int idx;
      if (start + offset < total) {
        idx = start + offset;
      } else if (queue.repeatMode == RepeatMode.all && total > 1) {
        idx = (start + offset) % total;
      } else {
        break;
      }
      if (idx == start) continue;
      final item = items[idx];
      if (!seenUids.add(item.uid)) continue;
      final track = item.track;
      if ((_getLocalAudioPath?.call(track.id) ?? '').isNotEmpty) continue;
      if ((_resolveExternalStreamUrl(track) ?? '').isNotEmpty) continue;

      final quality = resolveEffectiveQuality(
        _getQualityPreset(),
        track,
        mobilePreset: _getMobileQualityPreset(),
        serverProfile: _getServerTranscodeProfile?.call(),
        mobileServerProfile: _getMobileServerTranscodeProfile?.call(),
        adaptiveQuality: _getAdaptiveQuality(),
        network: _getNetworkCondition(),
      );
      final reqFormat = (quality.requestFormat ?? '').isNotEmpty
          ? quality.requestFormat!
          : 'raw';
      final reqBitrate = quality.requestMaxBitRate ?? 0;
      final existingCached = _getCachedAudioPath?.call(
        server.id,
        track.id,
        reqFormat,
        reqBitrate,
      );
      if (existingCached != null && existingCached.isNotEmpty) continue;

      final uri = buildStreamUri(
        server,
        track.id,
        maxBitRate: quality.requestMaxBitRate,
        format: quality.requestFormat,
      );
      if (uri == null) continue;
      final ext = quality.effectiveFormat.isNotEmpty
          ? quality.effectiveFormat
          : (track.suffix.isNotEmpty ? track.suffix : 'audio');

      unawaited(
        _prefetchAndUpgradeAudio(
          item: item,
          serverId: server.id,
          reqFormat: reqFormat,
          reqBitrate: reqBitrate,
          uri: uri,
          fileExtension: ext,
        ),
      );
    }
  }

  Future<void> _prefetchAndUpgradeAudio({
    required QueueItem item,
    required String serverId,
    required String reqFormat,
    required int reqBitrate,
    required Uri uri,
    required String fileExtension,
  }) async {
    final prefetch = _prefetchAudioStream;
    if (prefetch == null || _disposed) return;
    String? cachedPath;
    try {
      cachedPath = await prefetch(
        serverId,
        item.track.id,
        reqFormat,
        reqBitrate,
        uri,
        fileExtension,
      );
    } catch (_) {
      return;
    }
    if (_disposed || _isCasting) return;
    if (cachedPath == null || cachedPath.isEmpty) return;

    final curQueue = _state.queue;
    final idx = curQueue.items.indexWhere((i) => i.uid == item.uid);
    if (idx < 0 || idx == curQueue.currentIndex) return;
    if (_cachedAudioUids.contains(item.uid)) return;

    final isImmediateNext =
        idx == curQueue.currentIndex + 1 ||
        (curQueue.repeatMode == RepeatMode.all &&
            curQueue.currentIndex == curQueue.items.length - 1 &&
            idx == 0);
    if (isImmediateNext &&
        _state.duration > Duration.zero &&
        (_state.duration - _state.position) < const Duration(seconds: 4)) {
      return;
    }

    final localSrc = _buildSource(curQueue.items[idx]);
    if (localSrc == null || !localSrc.isLocalFile) return;
    try {
      await _runSuppressedIndexSync(
        () => _player.replaceSourceAt(idx, localSrc),
      );
      _syncProtectedAudioCacheKeys();
    } catch (_) {
      _cachedAudioUids.remove(item.uid);
      _audioCacheKeyByUid.remove(item.uid);
    }
  }

  void _handleProgressTick({
    required bool playing,
    required Duration position,
  }) {
    final activeTrack = _state.currentTrack;
    if (activeTrack == null) return;
    final events = _scrobbleTracker.onProgress(
      playing: playing,
      position: position,
    );
    final isPublicTrack =
        (_resolveExternalStreamUrl(activeTrack) ?? '').isNotEmpty;
    if (isPublicTrack || ScrobbleTracker.isFederatedTrackId(activeTrack.id)) {
      return;
    }
    if (events.sendPlayNow) {
      unawaited(_sendScrobble(activeTrack.id, submission: false));
    }
    if (events.sendSubmission) {
      unawaited(_sendScrobble(activeTrack.id, submission: true));
    }
  }

  Future<void> _maybePreResolveNext(Duration position) async {
    if (_pendingHydration != null || _isCasting || _disposed) return;
    final dur = _state.duration;
    if (dur <= Duration.zero || position.inMilliseconds < dur.inMilliseconds / 2) {
      return;
    }
    final nextIdx = _state.queue.currentIndex + 1;
    if (nextIdx >= _state.queue.items.length) return;
    final nextItem = _state.queue.items[nextIdx];
    if (_preResolvedNextUids.contains(nextItem.uid)) return;
    _preResolvedNextUids.add(nextItem.uid);

    final prevQuality = _resolvedQualityByUid[nextItem.uid];
    final src = _buildSource(nextItem);
    if (src != null) {
      if (prevQuality != null && prevQuality == src.quality) {
        return;
      }
      await _runSuppressedIndexSync(() => _player.replaceSourceAt(nextIdx, src));
      _recordSingleOffsetSource(src);
    }
  }

  Future<void> _refreshInactiveQueueSources() async {
    final items = _state.queue.items;
    final cur = _state.queue.currentIndex;
    if (items.isEmpty || cur < 0 || cur >= items.length) return;

    final rebuilt = <PlaybackTrackSource>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (i == cur) {
        final prevQuality = _resolvedQualityByUid[item.uid];
        final prevCached = _cachedAudioUids.contains(item.uid);
        final prevCacheKey = _audioCacheKeyByUid[item.uid];
        final src = _buildSource(
          item,
          timeOffsetSeconds: _activeStartOffset.inSeconds > 0
              ? _activeStartOffset.inSeconds
              : null,
        );
        if (prevQuality != null) {
          _resolvedQualityByUid[item.uid] = prevQuality;
        }
        if (prevCached) {
          _cachedAudioUids.add(item.uid);
        } else {
          _cachedAudioUids.remove(item.uid);
        }
        if (prevCacheKey != null) {
          _audioCacheKeyByUid[item.uid] = prevCacheKey;
        } else {
          _audioCacheKeyByUid.remove(item.uid);
        }
        if (src != null) rebuilt.add(src);
      } else {
        final src = _buildSource(item);
        if (src != null) rebuilt.add(src);
      }
    }
    if (rebuilt.length == items.length) {
      ++_queueMutationSeq;
      _pendingHydration = null;
      await _runSuppressedIndexSync(
        () => _player.reconcileQueueKeepingCurrent(rebuilt, cur),
      );
      _recordPlaylistOffsetSources(rebuilt);
    }
  }

  static bool isAutoplayBlockedError(String message) {
    final low = message.toLowerCase();
    return low.contains("didn't interact") ||
        low.contains('user interaction') ||
        low.contains('notallowederror') ||
        low.contains('autoplay');
  }

  bool _isWebPreloadCorsSafe(String raw) {
    final srv = _getServer();
    if (srv == null || srv.isOnzoku) return true;
    if (raw.startsWith('blob:') ||
        raw.startsWith('data:') ||
        raw.startsWith('/')) {
      return true;
    }
    if (kIsWeb) {
      final pageUri = Uri.base;
      final uri = Uri.tryParse(raw);
      if (uri != null &&
          uri.scheme == pageUri.scheme &&
          uri.host == pageUri.host &&
          uri.port == pageUri.port) {
        return true;
      }
      final srvUri = Uri.tryParse(srv.baseUrl);
      if (srvUri != null &&
          srvUri.scheme == pageUri.scheme &&
          srvUri.host == pageUri.host &&
          srvUri.port == pageUri.port) {
        return true;
      }
    }
    return false;
  }

  void _preloadNextWebTrack() {
    if (!_getGaplessEnabled()) {
      _lastPreloadedWebUid = null;
      clearWebAudioPreload();
      return;
    }
    final q = _state.queue;
    if (q.items.isEmpty || q.repeatMode == RepeatMode.one) return;
    final nextIdx = q.currentIndex + 1 < q.items.length
        ? q.currentIndex + 1
        : (q.repeatMode == RepeatMode.all ? 0 : -1);
    if (nextIdx < 0 || nextIdx >= q.items.length) return;
    final nextItem = q.items[nextIdx];
    if (_lastPreloadedWebUid == nextItem.uid) return;
    final src = _buildSource(nextItem);
    if (src != null) {
      _lastPreloadedWebUid = nextItem.uid;
      preloadWebAudio(
        src.uri,
        corsAnonymous: _isWebPreloadCorsSafe(src.uri),
      );
    }
  }

  Future<void> _handlePlaybackError(String rawMessage) async {
    if (_recoveringError ||
        _disposed ||
        _isCasting ||
        _isRemoteSessionControlling) {
      if (_inRetryOpenPlaylist && !_disposed) {
        _deferredRecoveryError ??= rawMessage;
      }
      return;
    }
    final lowerMsg = rawMessage.toLowerCase();
    if (_reanchoringSeek ||
        (_suppressInterruptedErrorsUntil != null &&
            DateTime.now().isBefore(_suppressInterruptedErrorsUntil!) &&
            (lowerMsg.contains('interrupted') || lowerMsg.contains('abort')))) {
      return;
    }
    _resetCrossfade();
    if (isAutoplayBlockedError(rawMessage)) {
      _logger?.warn('[player] Autoplay blocked by browser: $rawMessage');
      _retryCount = 0;
      _retryTrackUid = null;
      await _player.pause();
      _emit(
        _state.copyWith(
          playing: false,
          retryAttempt: 0,
          lastError: 'Browser blocked autoplay — press Play to start audio.',
        ),
      );
      return;
    }
    final activeItem =
        _state.currentTrack == null ? null : _state.queue.currentItem;
    if (activeItem == null) {
      _logger?.error('[player] Playback error (no active track): $rawMessage');
      _emit(_state.copyWith(lastError: rawMessage));
      return;
    }

    if (_retryTrackUid != activeItem.uid) {
      _retryTrackUid = activeItem.uid;
      _retryCount = 0;
    }

    if (_retryCount < _maxRetries) {
      _recoveringError = true;
      final resumePos =
          _state.position > Duration.zero ? _state.position : Duration.zero;
      Object? retryError;
      try {
        var attempt = _retryCount + 1;
        _retryCount = attempt;
        _emit(_state.copyWith(retryAttempt: attempt));
        _logger?.warn(
          '[player] Playback error on "${activeItem.track.title}" '
          '(attempt $attempt/$_maxRetries): $rawMessage',
        );
        final backoff =
            retryBackoffs[min(attempt - 1, retryBackoffs.length - 1)];
        await Future<void>.delayed(backoff);

        if (_disposed ||
            _isCasting ||
            _isRemoteSessionControlling ||
            _state.queue.currentItem?.uid != activeItem.uid) {
          return;
        }
        final resumeSec = resumePos.inSeconds > 0 ? resumePos.inSeconds : null;
        final refreshed = _buildSource(activeItem, timeOffsetSeconds: resumeSec);
        if (refreshed == null) {
          retryError = 'Unable to build playback source';
        } else {
          ++_qualityHandoffGen;
          _activeStartOffset = refreshed.startOffset;
          _lastObservedPosition = resumePos;
          if (refreshed.startOffset == Duration.zero &&
              resumePos > Duration.zero) {
            _pendingResumePos = resumePos;
          }
          _deferredRecoveryError = null;
          _inRetryOpenPlaylist = true;
          try {
            await _runSuppressedIndexSync(() async {
              final built = _buildSourcesForQueue(
                _state.queue,
                overrideIndex: _state.queue.currentIndex,
                overrideSource: refreshed,
              );
              if (built.sources.isEmpty) {
                retryError = 'Unable to build playback source';
                return;
              }
              if (!identical(built.queue, _state.queue)) {
                _emit(_state.copyWith(queue: built.queue));
              }
              final epoch = _serverEpoch;
              final mySeq = ++_queueMutationSeq;
              _pendingHydration = null;
              await _player.openPlaylist(
                built.sources,
                initialIndex: built.queue.currentIndex,
                play: true,
              );
              if (_disposed ||
                  _isCasting ||
                  _isRemoteSessionControlling ||
                  _serverEpoch != epoch ||
                  _queueMutationSeq != mySeq) {
                return;
              }
              _recordPlaylistOffsetSources(built.sources);
              _localPlayerHasQueue = true;
              _castQueueDirtyForLocal = false;
            });
          } catch (e) {
            _logger?.warn(
              '[player] Retry openPlaylist failed for "${activeItem.track.title}": $e',
            );
            retryError = e;
          } finally {
            _inRetryOpenPlaylist = false;
          }
        }
      } finally {
        _recoveringError = false;
      }
      final nextError = retryError?.toString() ?? _deferredRecoveryError;
      _deferredRecoveryError = null;
      if (nextError != null &&
          !_disposed &&
          _state.queue.currentItem?.uid == activeItem.uid) {
        await _handlePlaybackError(nextError);
      }
      return;
    }

    final errText =
        'Playback failed for "${activeItem.track.title}" after 3 retries: $rawMessage';
    _logger?.error('[player] $errText');
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    _lastLocalSessionPlaying = null;
    _lastLocalSessionPlayingAt = null;
    _lastSentSessionPlaying = null;
    _userPausedDuringSessionStart = false;
    _emit(_state.copyWith(lastError: errText, retryAttempt: 0));
    if (_state.queue.items.length <= 1) {
      await pause();
    } else {
      await next(autoAdvance: false, clearError: false);
    }
  }

  bool _canUseTranscodeOffset() =>
      _getTranscodeOffsetEnabled() &&
      (_getServer()?.extensionEnabledFor(
            'transcodeOffset',
            fallbackWhenEmpty: true,
          ) ??
          true);

  bool _canUseIndexBasedQueue() =>
      _getIndexBasedQueueEnabled() &&
      (_getServer()?.supportsExtension('indexBasedQueue') ?? false);

  bool _canUsePlaybackReport() =>
      _getPlaybackReportEnabled() &&
      (_getServer()?.supportsExtension('playbackReport') ?? false);

  bool _canUseSonicSimilarity() =>
      _getSonicSimilarityEnabled() &&
      (_getServer()?.extensionEnabledFor(
            'sonicSimilarity',
            fallbackWhenEmpty: true,
          ) ??
          true);

  Future<void> _sendScrobble(String trackId, {required bool submission}) async {
    if (trackId.isEmpty ||
        isLocalFileTrackId(trackId) ||
        trackId.startsWith('radio:') ||
        ScrobbleTracker.isFederatedTrackId(trackId)) {
      return;
    }
    final timestampMs = DateTime.now().millisecondsSinceEpoch;
    final srv = _getServer();
    final client = _getClient();

    Future<void> enqueueIfSubmit() async {
      if (!submission) return;
      final enqueue = _enqueuePendingScrobble;
      final serverId = srv?.id.trim() ?? '';
      if (enqueue == null || serverId.isEmpty) return;
      try {
        _mayHavePendingScrobbles = true;
        await enqueue(
          serverId: serverId,
          trackId: trackId,
          timestampMs: timestampMs,
          submission: true,
        );
        _logger?.info(
          '[scrobble] Queued offline submission for track=$trackId (server=$serverId)',
        );
      } catch (e) {
        _logger?.warn(
          '[scrobble] Failed to enqueue offline submission for $trackId: $e',
        );
      }
    }

    if (client == null || (_isOffline() && !client.server.isLocal)) {
      await enqueueIfSubmit();
      return;
    }

    try {
      await client.scrobble(
        id: trackId,
        submission: submission,
        timeMs: timestampMs,
      );
      final usedReport = _canUsePlaybackReport();
      if (usedReport) {
        try {
          final stillPlayingSameTrack =
              _state.playing && _state.currentTrack?.id == trackId;
          await client.reportPlayback(
            mediaId: trackId,
            state: submission
                ? (stillPlayingSameTrack ? 'playing' : 'stopped')
                : 'playing',
            positionMs: _state.position.inMilliseconds,
            ignoreScrobble: true,
          );
        } catch (reportErr) {
          _logger?.warn(
            '[scrobble] playbackReport failed after scrobble for $trackId: $reportErr',
          );
        }
      }
      _logger?.info(
        '[scrobble] Sent ${submission ? 'submission' : 'nowPlaying'} '
        'for track=$trackId${usedReport ? ' (+playbackReport)' : ''}',
      );
      if (!_disposed && _mayHavePendingScrobbles) {
        unawaited(flushPendingScrobbles());
      }
    } catch (e) {
      _logger?.warn(
        '[scrobble] Scrobble (${submission ? 'submit' : 'nowPlaying'}) failed for $trackId: $e',
      );
      await enqueueIfSubmit();
    }
  }

  /// Flushes queued offline scrobbles on successful API activity.
  Future<int> notifyApiActivity() {
    if (_disposed || !_mayHavePendingScrobbles || _isOffline()) {
      return Future<int>.value(0);
    }
    return flushPendingScrobbles();
  }

  /// Uploads any persisted offline scrobbles for the active server in FIFO order.
  Future<int> flushPendingScrobbles() {
    if (_disposed ||
        !_mayHavePendingScrobbles ||
        _loadPendingScrobbles == null ||
        _deletePendingScrobble == null ||
        _isOffline()) {
      return Future<int>.value(0);
    }
    final inFlight = _flushScrobblesInFlight;
    if (inFlight != null) return inFlight;

    final future = _doFlushPendingScrobbles();
    _flushScrobblesInFlight = future;
    future.whenComplete(() {
      if (identical(_flushScrobblesInFlight, future)) {
        _flushScrobblesInFlight = null;
      }
    });
    return future;
  }

  Future<int> _doFlushPendingScrobbles() async {
    final load = _loadPendingScrobbles;
    final remove = _deletePendingScrobble;
    if (_disposed || load == null || remove == null || _isOffline()) {
      return 0;
    }
    final srv = _getServer();
    final serverId = srv?.id.trim() ?? '';
    final client = _getClient();
    if (serverId.isEmpty ||
        client == null ||
        client.server.id.trim() != serverId) {
      return 0;
    }

    final List<PendingScrobbleEntry> entries;
    try {
      entries = await load(serverId);
    } catch (e) {
      _logger?.warn('[scrobble] Failed to load pending scrobbles: $e');
      return 0;
    }
    if (entries.isEmpty) {
      _mayHavePendingScrobbles = false;
      return 0;
    }

    var flushed = 0;
    for (final entry in entries) {
      if (_disposed || _isOffline()) break;
      final activeSrv = _getServer();
      final activeClient = _getClient();
      if (activeSrv == null ||
          activeClient == null ||
          activeSrv.id.trim() != entry.serverId ||
          activeClient.server.id.trim() != entry.serverId) {
        break;
      }
      try {
        await activeClient.scrobble(
          id: entry.trackId,
          submission: entry.submission,
          timeMs: entry.timestampMs,
        );
        await remove(entry.id);
        flushed++;
      } catch (e) {
        final isTerminalPoison =
            e is SubsonicException &&
            !e.isNetworkError &&
            (e.code == 70 ||
                e.code == 10 ||
                e.code == 400 ||
                e.code == 404 ||
                e.code == 410);
        if (isTerminalPoison) {
          _logger?.warn(
            '[scrobble] Dropping unrecoverable queued scrobble id=${entry.id} '
            '(track=${entry.trackId}): $e',
          );
          try {
            await remove(entry.id);
          } catch (_) {}
          flushed++;
          continue;
        }
        _logger?.warn(
          '[scrobble] Failed flushing queued scrobble id=${entry.id} '
          '(track=${entry.trackId}): $e',
        );
        break;
      }
    }

    if (flushed == entries.length && !_disposed) {
      try {
        final remaining = await load(serverId);
        _mayHavePendingScrobbles = remaining.isNotEmpty;
      } catch (_) {}
    }
    if (flushed > 0) {
      _logger?.info(
        '[scrobble] Flushed $flushed offline scrobble(s) for server=$serverId',
      );
    }
    return flushed;
  }

  bool _shouldPreferAlbumReplayGain([QueueState? queue]) {
    final q = queue ?? _state.queue;
    if (q.shuffled) return false;
    final idx = q.currentIndex;
    if (idx < 0 || idx >= q.items.length) return false;
    final albumId = q.items[idx].track.albumId.trim();
    if (albumId.isEmpty) return false;
    final prevMatch =
        idx > 0 && q.items[idx - 1].track.albumId.trim() == albumId;
    final nextMatch =
        idx + 1 < q.items.length &&
        q.items[idx + 1].track.albumId.trim() == albumId;
    return prevMatch || nextMatch;
  }

  Future<void> _syncReplayGain([QueueState? queue]) =>
      _syncReplayGainInternal(queue, deferApply: false);

  Future<void> _syncReplayGainForOpen(QueueState queue) =>
      _syncReplayGainInternal(queue, deferApply: true);

  Future<void> _syncReplayGainInternal(
    QueueState? queue, {
    required bool deferApply,
  }) {
    if (_disposed || _isCasting) return Future.value();
    return _player.setReplayGain(
      _getReplayGainMode(),
      preAmpDb: _getReplayGainPreAmpDb(),
      fallbackPreAmpDb: _getReplayGainFallbackPreAmpDb(),
      preferAlbum: _shouldPreferAlbumReplayGain(queue),
      deferApply: deferApply,
    );
  }

  void _markReplayGainChecked(String trackId) {
    if (trackId.isEmpty) return;
    if (_replayGainCheckedIds.length >= _maxReplayGainCacheEntries &&
        !_replayGainCheckedIds.contains(trackId)) {
      _replayGainCheckedIds.remove(_replayGainCheckedIds.first);
    }
    _replayGainCheckedIds.add(trackId);
  }

  void _cacheTrackReplayGain(Track track) {
    if (!track.replayGain.hasAny || track.id.isEmpty) return;
    if (_replayGainCache.length >= _maxReplayGainCacheEntries &&
        !_replayGainCache.containsKey(track.id)) {
      _replayGainCache.remove(_replayGainCache.keys.first);
    }
    _replayGainCache[track.id] = track.replayGain;
    _markReplayGainChecked(track.id);
  }

  void _cacheTracksReplayGain(Iterable<Track> tracks) {
    for (final track in tracks) {
      if (track.replayGain.hasAny) {
        _cacheTrackReplayGain(track);
      }
    }
  }

  Track _applyCachedReplayGainSync(Track track) {
    if (track.replayGain.hasAny) {
      _cacheTrackReplayGain(track);
      return track;
    }
    final cached = _replayGainCache[track.id];
    if (cached != null && cached.hasAny) {
      return track.copyWith(replayGain: cached);
    }
    final localMeta = _getLocalTrackMetadata?.call(track.id);
    if (localMeta != null && localMeta.replayGain.hasAny) {
      _cacheTrackReplayGain(localMeta);
      return track.copyWith(replayGain: localMeta.replayGain);
    }
    return track;
  }

  bool _needsReplayGainFetch(Track track) {
    if (_getReplayGainMode() == ReplayGainMode.off) return false;
    if (track.id.isEmpty || track.replayGain.hasAny) return false;
    if (_replayGainCache.containsKey(track.id)) return false;
    if (_replayGainCheckedIds.contains(track.id)) return false;
    if (track.id.startsWith('fed:') ||
        isLocalFileTrackId(track.id) ||
        track.id.startsWith('radio:') ||
        (_resolveExternalStreamUrl(track) ?? '').isNotEmpty) {
      return false;
    }
    return _getClient() != null;
  }

  Future<Track> _ensureTrackReplayGain(Track track) async {
    final synced = _applyCachedReplayGainSync(track);
    if (synced.replayGain.hasAny || !_needsReplayGainFetch(synced)) {
      return synced;
    }
    final existing = _replayGainInFlight[synced.id];
    if (existing != null) {
      final rg = await existing;
      return rg != null && rg.hasAny ? synced.copyWith(replayGain: rg) : synced;
    }
    final client = _getClient();
    if (client == null) return synced;
    final epoch = _serverEpoch;
    final future = () async {
      try {
        final full = await client
            .getSong(synced.id)
            .timeout(_replayGainFetchTimeout);
        if (_disposed || _serverEpoch != epoch) return null;
        _markReplayGainChecked(synced.id);
        if (full.replayGain.hasAny) {
          _cacheTrackReplayGain(full);
          return full.replayGain;
        }
        return null;
      } catch (e) {
        _logger?.info('[replaygain] Lookup failed for id=${synced.id}: $e');
        return null;
      } finally {
        unawaited(_replayGainInFlight.remove(synced.id));
      }
    }();
    _replayGainInFlight[synced.id] = future;
    final rg = await future;
    return rg != null && rg.hasAny ? synced.copyWith(replayGain: rg) : synced;
  }

  QueueState _replaceTrackInQueuePreservingUid(
    QueueState queue,
    int index,
    Track updatedTrack,
  ) {
    if (index < 0 || index >= queue.items.length) return queue;
    final oldItem = queue.items[index];
    final replacement = QueueItem(uid: oldItem.uid, track: updatedTrack);
    final updatedItems = List<QueueItem>.of(queue.items);
    updatedItems[index] = replacement;
    List<QueueItem> updatedOriginal = queue.originalItems;
    if (queue.originalItems.isNotEmpty) {
      final origIdx = queue.originalItems.indexWhere(
        (item) => item.uid == oldItem.uid,
      );
      if (origIdx >= 0) {
        updatedOriginal = List<QueueItem>.of(queue.originalItems);
        updatedOriginal[origIdx] = replacement;
      }
    }
    return queue.copyWith(
      items: updatedItems,
      originalItems: updatedOriginal,
    );
  }

  Future<void> _ensureCurrentTrackReplayGainBeforePlay() async {
    if (_disposed || _isCasting) return;
    final curItem = _state.queue.currentItem;
    if (curItem == null) return;
    var track = _applyCachedReplayGainSync(curItem.track);
    if (_needsReplayGainFetch(track)) {
      track = await _ensureTrackReplayGain(track);
      if (_disposed) return;
    }
    if (track.replayGain.hasAny && !curItem.track.replayGain.hasAny) {
      final idx = _state.queue.items.indexWhere((i) => i.uid == curItem.uid);
      if (idx >= 0) {
        final updatedQueue = _replaceTrackInQueuePreservingUid(
          _state.queue,
          idx,
          track,
        );
        _emit(_state.copyWith(queue: updatedQueue));
        if (_localPlayerHasQueue) {
          await _awaitPendingHydration();
          if (_disposed) return;
          final hydratedIdx = _state.queue.items.indexWhere(
            (i) => i.uid == curItem.uid,
          );
          if (hydratedIdx >= 0) {
            await _player.updateTrackMetadata(hydratedIdx, track);
          }
        }
      }
    }
    await _syncReplayGain(_state.queue);
  }

  void _prefetchUpcomingReplayGain(QueueState queue) {
    if (_disposed || _isCasting || _getReplayGainMode() == ReplayGainMode.off) {
      return;
    }
    if (queue.items.isEmpty) return;
    final candidates = <QueueItem>[];
    for (var offset = 1; offset <= 3; offset++) {
      final idx = queue.currentIndex + offset;
      if (idx >= 0 && idx < queue.items.length) {
        final item = queue.items[idx];
        if (_needsReplayGainFetch(item.track)) {
          candidates.add(item);
        }
      }
    }
    if (candidates.isEmpty) return;
    final epoch = _serverEpoch;
    unawaited(() async {
      for (final item in candidates) {
        if (_disposed || _serverEpoch != epoch) return;
        final enriched = await _ensureTrackReplayGain(item.track);
        if (_disposed || _serverEpoch != epoch) return;
        if (!enriched.replayGain.hasAny) continue;
        final liveIdx = _state.queue.items.indexWhere((i) => i.uid == item.uid);
        if (liveIdx < 0) continue;
        if (!_state.queue.items[liveIdx].track.replayGain.hasAny) {
          final updatedQueue = _replaceTrackInQueuePreservingUid(
            _state.queue,
            liveIdx,
            enriched,
          );
          _emit(_state.copyWith(queue: updatedQueue));
        }
        if (_localPlayerHasQueue && _pendingHydration == null) {
          try {
            await _player.updateTrackMetadata(liveIdx, enriched);
          } catch (_) {}
        }
      }
    }());
  }

  Future<void> _awaitPendingHydration() async {
    final pending = _pendingHydration;
    if (pending == null) return;
    try {
      await pending;
    } catch (_) {}
  }

  void _startBackgroundQueueHydration({
    required QueueState queue,
    required int targetIndex,
    required int mutationSeq,
  }) {
    final epoch = _serverEpoch;
    const chunkSize = 10;

    late final Future<void> hydrationFuture;
    hydrationFuture = () async {
      try {
        bool isStale() =>
            _disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != mutationSeq ||
            _isCasting;

        if (isStale()) return;

        // 1. Append tracks after the currently playing track first so next/
        // auto-advance is ready almost immediately.
        final total = queue.items.length;
        for (var start = targetIndex + 1; start < total; start += chunkSize) {
          if (isStale()) return;
          final end = min(start + chunkSize, total);
          final chunkSources = <PlaybackTrackSource>[];
          for (var i = start; i < end; i++) {
            final liveItem = i < _state.queue.items.length &&
                    _state.queue.items[i].uid == queue.items[i].uid
                ? _state.queue.items[i]
                : queue.items[i];
            final enrichedTrack = _applyCachedReplayGainSync(liveItem.track);
            final src = _buildSource(
              identical(enrichedTrack, liveItem.track)
                  ? liveItem
                  : QueueItem(uid: liveItem.uid, track: enrichedTrack),
            );
            if (src != null) chunkSources.add(src);
          }
          if (chunkSources.isNotEmpty) {
            await _runSuppressedIndexSync(
              () => _player.appendSources(chunkSources),
            );
            for (final s in chunkSources) {
              _recordSingleOffsetSource(s);
            }
          }
          if (end < total) {
            await Future<void>.delayed(Duration.zero);
          }
        }

        // 2. Insert tracks before the currently playing track in chunks at the
        // growing prefix index so original order 0..targetIndex-1 is preserved.
        var insertedPrefix = 0;
        for (var start = 0; start < targetIndex; start += chunkSize) {
          if (isStale()) return;
          final end = min(start + chunkSize, targetIndex);
          final chunkSources = <PlaybackTrackSource>[];
          for (var i = start; i < end; i++) {
            final liveItem = i < _state.queue.items.length &&
                    _state.queue.items[i].uid == queue.items[i].uid
                ? _state.queue.items[i]
                : queue.items[i];
            final enrichedTrack = _applyCachedReplayGainSync(liveItem.track);
            final src = _buildSource(
              identical(enrichedTrack, liveItem.track)
                  ? liveItem
                  : QueueItem(uid: liveItem.uid, track: enrichedTrack),
            );
            if (src != null) chunkSources.add(src);
          }
          if (chunkSources.isNotEmpty) {
            final insertAt = insertedPrefix;
            await _runSuppressedIndexSync(
              () => _player.insertSources(insertAt, chunkSources),
            );
            insertedPrefix += chunkSources.length;
            for (final s in chunkSources) {
              _recordSingleOffsetSource(s);
            }
          }
          if (end < targetIndex) {
            await Future<void>.delayed(Duration.zero);
          }
        }

        if (isStale()) return;

        // 3. Apply deferred non-critical playback settings and start audio
        // prefetching once the playlist is hydrated.
        await Future.wait<void>([
          _player.setRepeatMode(_state.queue.repeatMode),
          _player.setGapless(_getGaplessEnabled()),
        ]).catchError((Object _) => const <void>[]);
        if (!isStale()) {
          _scheduleAudioPrefetch(_state.queue);
        }
      } catch (e) {
        _logger?.warn('[player] Background queue hydration error: $e');
      } finally {
        if (identical(_pendingHydration, hydrationFuture)) {
          _pendingHydration = null;
        }
      }
    }();
    _pendingHydration = hydrationFuture;
    unawaited(hydrationFuture);
  }

  Future<void> _applyEngineSettings() async {
    _player.setShuffleModeEnabled(_state.queue.shuffled);
    _player.setCurrentTrackStarred(
      _state.currentTrack?.starred.isNotEmpty ?? false,
    );
    final effectiveSpeed = _shouldLockPlaybackSpeed ? 1.0 : _userPlaybackSpeed;
    final applySpeed =
        (effectiveSpeed - 1.0).abs() > 0.001 || _shouldLockPlaybackSpeed;
    await Future.wait<void>([
      _player.setRepeatMode(_state.queue.repeatMode),
      _syncReplayGain(),
      _player.setGapless(_getGaplessEnabled()),
      if (applySpeed) _player.setPlaybackSpeed(effectiveSpeed),
    ]);
  }

  AudioQualityPreset _effectiveStreamingPreset([
    AudioQualityPreset? basePreset,
  ]) {
    final target = basePreset ?? _getQualityPreset();
    if (!_getAdaptiveQuality()) return target;
    if (_adaptiveQuality.targetPreset != target) {
      _adaptiveQuality.setTargetPreset(target, resetDowngrade: true);
    }
    return _adaptiveQuality.effectivePreset;
  }

  bool _canApplyAdaptiveQuality() {
    if (_disposed || _isCasting || _isRemoteSessionControlling) return false;
    if (!_getAdaptiveQuality()) return false;
    final item = _state.queue.currentItem;
    if (item == null) return false;
    final resolved = _resolvedQualityByUid[item.uid];
    if (resolved != null && resolved.source == PlaybackSource.download) {
      return false;
    }
    final localPath = _getLocalAudioPath?.call(item.track.id);
    if (localPath != null && localPath.isNotEmpty) return false;
    return true;
  }

  void _recordAdaptiveCleanPlaybackTick() {
    if (!_canApplyAdaptiveQuality() || !_state.playing || _state.buffering) {
      _lastCleanPlaybackSampleAt = null;
      return;
    }
    final now = DateTime.now();
    final prev = _lastCleanPlaybackSampleAt;
    _lastCleanPlaybackSampleAt = now;
    if (prev == null) return;
    final rawDelta = now.difference(prev);
    if (rawDelta <= Duration.zero) return;
    // Clamp individual tick deltas so system clock jumps never bypass recovery
    // hysteresis.
    final delta = rawDelta > const Duration(seconds: 5)
        ? const Duration(seconds: 5)
        : rawDelta;
    final transition = _adaptiveQuality.recordCleanPlayback(delta);
    if (transition.changed) {
      _logger?.info(
        '[adaptive-quality] Clean playback recovery '
        '${transition.previousPreset.id} -> ${transition.nextPreset.id}',
      );
      unawaited(applyPlaybackPreferences(qualityChanged: true));
    }
  }

  ResolvedQuality? _expectedQualityFor(Track track) {
    if (_isGuestSharedSession) {
      final guestUrl = _resolveExternalStreamUrl(track);
      if (guestUrl != null && guestUrl.isNotEmpty) {
        return resolveEffectiveQuality(AudioQualityPreset.max, track);
      }
    }
    final localPath = _getLocalAudioPath?.call(track.id);
    if (localPath != null && localPath.isNotEmpty) {
      return resolveEffectiveQuality(
        _getQualityPreset(),
        track,
        mobilePreset: _getMobileQualityPreset(),
        serverProfile: _getServerTranscodeProfile?.call(),
        mobileServerProfile: _getMobileServerTranscodeProfile?.call(),
        adaptiveQuality: _getAdaptiveQuality(),
        network: _getNetworkCondition(),
        isDownloaded: true,
      );
    }
    final publicUrl = _resolveExternalStreamUrl(track);
    if (publicUrl != null && publicUrl.isNotEmpty) {
      return resolveEffectiveQuality(AudioQualityPreset.max, track);
    }
    if (_getServer() == null) return null;
    return resolveEffectiveQuality(
      _effectiveStreamingPreset(),
      track,
      mobilePreset: _getMobileQualityPreset(),
      serverProfile: _adaptiveQuality.isDowngraded
          ? null
          : _getServerTranscodeProfile?.call(),
      mobileServerProfile: _adaptiveQuality.isDowngraded
          ? null
          : _getMobileServerTranscodeProfile?.call(),
      adaptiveQuality: _getAdaptiveQuality(),
      network: _getNetworkCondition(),
    );
  }

  ({QueueState queue, List<PlaybackTrackSource> sources}) _buildSourcesForQueue(
    QueueState queue, {
    int? overrideIndex,
    PlaybackTrackSource? overrideSource,
  }) {
    final snapshot = _captureSourceBuildSnapshot();
    final filteredItems = <QueueItem>[];
    final sources = <PlaybackTrackSource>[];
    var remappedIndex = -1;
    for (var i = 0; i < queue.items.length; i++) {
      final item = queue.items[i];
      final src = (overrideIndex != null && i == overrideIndex)
          ? overrideSource
          : _buildSource(item, snapshot: snapshot);
      if (src == null) continue;
      if (remappedIndex < 0 && i >= queue.currentIndex) {
        remappedIndex = filteredItems.length;
      }
      filteredItems.add(item);
      sources.add(src);
    }
    if (filteredItems.length == queue.items.length) {
      return (
        queue: queue,
        sources: List<PlaybackTrackSource>.unmodifiable(sources),
      );
    }
    if (filteredItems.isEmpty) {
      return (
        queue: queue.copyWith(
          items: const [],
          originalItems: const [],
          currentIndex: -1,
        ),
        sources: const <PlaybackTrackSource>[],
      );
    }
    final filteredUids = {for (final item in filteredItems) item.uid};
    final filteredOriginal = [
      for (final item in queue.originalItems)
        if (filteredUids.contains(item.uid)) item,
    ];
    final nextIndex =
        remappedIndex >= 0 ? remappedIndex : filteredItems.length - 1;
    return (
      queue: queue.copyWith(
        items: List<QueueItem>.unmodifiable(filteredItems),
        originalItems: List<QueueItem>.unmodifiable(filteredOriginal),
        currentIndex: nextIndex,
      ),
      sources: List<PlaybackTrackSource>.unmodifiable(sources),
    );
  }

  ({
    bool isGuestSharedSession,
    ServerConfig? server,
    AudioQualityPreset qualityPreset,
    AudioQualityPreset mobileQualityPreset,
    TranscodeProfileSelection? serverProfile,
    TranscodeProfileSelection? mobileServerProfile,
    bool adaptiveQuality,
    NetworkCondition network,
    bool canUseTranscodeOffset,
  }) _captureSourceBuildSnapshot() => (
    isGuestSharedSession: _isGuestSharedSession,
    server: _getServer(),
    qualityPreset: _getQualityPreset(),
    mobileQualityPreset: _getMobileQualityPreset(),
    serverProfile: _getServerTranscodeProfile?.call(),
    mobileServerProfile: _getMobileServerTranscodeProfile?.call(),
    adaptiveQuality: _getAdaptiveQuality(),
    network: _getNetworkCondition(),
    canUseTranscodeOffset: _canUseTranscodeOffset(),
  );

  PlaybackTrackSource? _buildSource(
    QueueItem item, {
    int? timeOffsetSeconds,
    ({
      bool isGuestSharedSession,
      ServerConfig? server,
      AudioQualityPreset qualityPreset,
      AudioQualityPreset mobileQualityPreset,
      TranscodeProfileSelection? serverProfile,
      TranscodeProfileSelection? mobileServerProfile,
      bool adaptiveQuality,
      NetworkCondition network,
      bool canUseTranscodeOffset,
    })? snapshot,
  }) {
    final isGuest = snapshot?.isGuestSharedSession ?? _isGuestSharedSession;
    if (isGuest) {
      final guestUrl = _resolveExternalStreamUrl(item.track);
      if (guestUrl != null && guestUrl.isNotEmpty) {
        final quality = resolveEffectiveQuality(
          AudioQualityPreset.max,
          item.track,
        );
        _resolvedQualityByUid[item.uid] = quality;
        _cachedAudioUids.remove(item.uid);
        return PlaybackTrackSource(
          uid: item.uid,
          track: item.track,
          uri: guestUrl,
          quality: quality,
        );
      }
    }
    final standaloneLocalPath = _resolveStandaloneLocalPath(item.track);
    if (standaloneLocalPath != null && standaloneLocalPath.isNotEmpty) {
      final quality = resolveEffectiveQuality(
        AudioQualityPreset.max,
        item.track,
        isDownloaded: true,
      );
      _resolvedQualityByUid[item.uid] = quality;
      _cachedAudioUids.remove(item.uid);
      return PlaybackTrackSource(
        uid: item.uid,
        track: item.track,
        uri: standaloneLocalPath.startsWith('content://')
            ? standaloneLocalPath
            : Uri.file(standaloneLocalPath).toString(),
        quality: quality,
        localPath: standaloneLocalPath,
        localCoverPath: _getLocalCoverPath?.call(item.track),
      );
    }
    final localPath = _getLocalAudioPath?.call(item.track.id);
    if (localPath != null && localPath.isNotEmpty) {
      final quality = resolveEffectiveQuality(
        snapshot?.qualityPreset ?? _getQualityPreset(),
        item.track,
        mobilePreset: snapshot?.mobileQualityPreset ?? _getMobileQualityPreset(),
        serverProfile: snapshot != null
            ? snapshot.serverProfile
            : _getServerTranscodeProfile?.call(),
        mobileServerProfile: snapshot != null
            ? snapshot.mobileServerProfile
            : _getMobileServerTranscodeProfile?.call(),
        adaptiveQuality: snapshot?.adaptiveQuality ?? _getAdaptiveQuality(),
        network: snapshot?.network ?? _getNetworkCondition(),
        isDownloaded: true,
      );
      _resolvedQualityByUid[item.uid] = quality;
      _cachedAudioUids.remove(item.uid);
      return PlaybackTrackSource(
        uid: item.uid,
        track: item.track,
        uri: localPath.startsWith('content://')
            ? localPath
            : Uri.file(localPath).toString(),
        quality: quality,
        localPath: localPath,
        localCoverPath: _getLocalCoverPath?.call(item.track),
      );
    }
    final publicUrl = _resolveExternalStreamUrl(item.track);
    if (publicUrl != null && publicUrl.isNotEmpty) {
      final quality = resolveEffectiveQuality(
        AudioQualityPreset.max,
        item.track,
      );
      _resolvedQualityByUid[item.uid] = quality;
      _cachedAudioUids.remove(item.uid);
      return PlaybackTrackSource(
        uid: item.uid,
        track: item.track,
        uri: publicUrl,
        quality: quality,
      );
    }
    final server = snapshot != null ? snapshot.server : _getServer();
    if (server == null) return null;
    final adaptiveDowngraded =
        (snapshot?.adaptiveQuality ?? _getAdaptiveQuality()) &&
        _adaptiveQuality.isDowngraded;
    final quality = resolveEffectiveQuality(
      _effectiveStreamingPreset(snapshot?.qualityPreset),
      item.track,
      mobilePreset: snapshot?.mobileQualityPreset ?? _getMobileQualityPreset(),
      serverProfile: adaptiveDowngraded
          ? null
          : (snapshot != null
                ? snapshot.serverProfile
                : _getServerTranscodeProfile?.call()),
      mobileServerProfile: adaptiveDowngraded
          ? null
          : (snapshot != null
                ? snapshot.mobileServerProfile
                : _getMobileServerTranscodeProfile?.call()),
      adaptiveQuality: snapshot?.adaptiveQuality ?? _getAdaptiveQuality(),
      network: snapshot?.network ?? _getNetworkCondition(),
    );
    if ((timeOffsetSeconds == null || timeOffsetSeconds <= 0) &&
        _getCachedAudioPath != null) {
      final reqFormat = (quality.requestFormat ?? '').isNotEmpty
          ? quality.requestFormat!
          : 'raw';
      final reqBitrate = quality.requestMaxBitRate ?? 0;
      final cachedPath = _getCachedAudioPath(
        server.id,
        item.track.id,
        reqFormat,
        reqBitrate,
      );
      if (cachedPath != null && cachedPath.isNotEmpty) {
        _resolvedQualityByUid[item.uid] = quality;
        _cachedAudioUids.add(item.uid);
        _audioCacheKeyByUid[item.uid] = AudioStreamCache.computeCacheKey(
          serverId: server.id,
          trackId: item.track.id,
          format: reqFormat,
          maxBitRate: reqBitrate,
        );
        if (item.uid == _state.queue.currentItem?.uid) {
          _syncProtectedAudioCacheKeys();
        }
        return PlaybackTrackSource(
          uid: item.uid,
          track: item.track,
          uri: Uri.file(cachedPath).toString(),
          quality: quality,
          localPath: cachedPath,
          localCoverPath: _getLocalCoverPath?.call(item.track),
        );
      }
    }
    _cachedAudioUids.remove(item.uid);
    _audioCacheKeyByUid.remove(item.uid);
    final isTranscoded =
        (quality.requestFormat ?? '').isNotEmpty && quality.requestFormat != 'raw';
    final canOffset =
        snapshot?.canUseTranscodeOffset ?? _canUseTranscodeOffset();
    final effectiveOffsetSec =
        (isTranscoded &&
                canOffset &&
                timeOffsetSeconds != null &&
                timeOffsetSeconds > 0)
            ? timeOffsetSeconds
            : null;
    final uri = buildStreamUri(
      server,
      item.track.id,
      maxBitRate: quality.requestMaxBitRate,
      format: quality.requestFormat,
      timeOffset: effectiveOffsetSec,
    );
    if (uri == null) return null;
    _resolvedQualityByUid[item.uid] = quality;
    return PlaybackTrackSource(
      uid: item.uid,
      track: item.track,
      uri: uri.toString(),
      quality: quality,
      startOffset: Duration(seconds: effectiveOffsetSec ?? 0),
      headers: server.customHeaders,
    );
  }

  Future<void> startRadio(
    Track seed, {
    List<Track> fallbackPool = const [],
    bool shuffleMix = false,
  }) async {
    if (!_canEditSharedQueue) return;
    final mixId = ++_mixRequestId;
    _logger?.info(
      '[mix] Radio started from seed id=${seed.id} title="${seed.title}"',
    );
    _emit(_state.copyWith(buildingMix: true, autoExtendAdded: false));
    try {
      await _playTracksInternal([seed], cancelActiveMix: false);
      if (mixId != _mixRequestId || _disposed) return;

      List<Track> similar = const [];
      final client = _getClient();
      if (client != null) {
        similar = await _fetchSimilarTracks(client, seed.id, count: 35)
            .timeout(mixTimeout, onTimeout: () => const <Track>[]);
      }
      if (mixId != _mixRequestId || _disposed) return;

      var resolved = dedupeMixTracks(
        similar,
        excludeIds: {seed.id},
        excludeTracks: [seed],
        limit: 35,
      );
      if (resolved.isEmpty && fallbackPool.isNotEmpty) {
        resolved = buildLocalHeuristicMix(seed, fallbackPool, limit: 30);
      }
      if (shuffleMix && resolved.length > 1) {
        resolved = List<Track>.of(resolved)..shuffle(Random());
      }

      if (resolved.isNotEmpty && mixId == _mixRequestId && !_disposed) {
        _logger?.info(
          '[mix] Radio populated ${resolved.length} track(s) '
          '(source=${similar.isNotEmpty ? 'server' : 'local-heuristic'})',
        );
        await addToQueue(resolved);
      }
    } finally {
      if (mixId == _mixRequestId && !_disposed) {
        _emit(_state.copyWith(buildingMix: false));
      }
    }
  }

  Future<List<Track>> _fetchSimilarTracks(
    SubsonicClient client,
    String seedId, {
    int count = 30,
  }) async {
    if (_canUseSonicSimilarity()) {
      try {
        final sonic = await client.getSonicSimilarTracks(seedId, count: count);
        if (sonic.isNotEmpty) return sonic;
      } catch (e) {
        // Fall back to standard Subsonic similar songs when sonic similarity fails.
        _logger?.info('[mix] Sonic similar tracks unavailable, falling back: $e');
      }
    }
    try {
      return await client.getSimilarSongs2(seedId, count: count);
    } catch (e) {
      _logger?.warn('[mix] Similar tracks lookup failed: $e');
      return const [];
    }
  }

  void _maybeAutoExtend() {
    if (!_getAutoExtendEnabled() ||
        _extendingQueue ||
        _state.buildingMix ||
        _state.queue.isEmpty) {
      return;
    }
    final remaining = _state.queue.items.length - 1 - _state.queue.currentIndex;
    if (remaining >= 2) return;
    final seed = _state.queue.items.last.track;
    final currentTrack = _state.currentTrack;
    if ((_resolveExternalStreamUrl(seed) ?? '').isNotEmpty ||
        (currentTrack != null &&
            (_resolveExternalStreamUrl(currentTrack) ?? '').isNotEmpty)) {
      return;
    }
    final client = _getClient();
    if (client == null) return;

    final epoch = _serverEpoch;
    final mutationSeq = _queueMutationSeq;
    _extendingQueue = true;
    unawaited(() async {
      try {
        var cands = await _fetchSimilarTracks(client, seed.id, count: 20)
            .timeout(mixTimeout, onTimeout: () => const <Track>[]);
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != mutationSeq) {
          return;
        }
        if (cands.isEmpty) {
          _logger?.warn(
            '[queue] Auto-extend similar tracks empty for seed=${seed.id}, '
            'falling back to random songs',
          );
          cands = await client
              .getRandomSongs(size: 15)
              .timeout(mixTimeout, onTimeout: () => const <Track>[]);
        }
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != mutationSeq) {
          return;
        }
        final existingTracks = [for (final i in _state.queue.items) i.track];
        final existingIds = {for (final t in existingTracks) t.id};
        final filtered = dedupeMixTracks(
          cands,
          excludeIds: existingIds,
          excludeTracks: existingTracks,
          limit: 15,
        );
        if (filtered.isNotEmpty) {
          if (_disposed ||
              _serverEpoch != epoch ||
              _queueMutationSeq != mutationSeq) {
            return;
          }
          _logger?.info(
            '[queue] Auto-extended queue with ${filtered.length} similar track(s) '
            '(seed=${seed.id})',
          );
          await addToQueue(filtered);
          if (_disposed || _serverEpoch != epoch) return;
          _emit(_state.copyWith(autoExtendAdded: true));
        }
      } catch (e) {
        _logger?.warn('[queue] Auto-extend failed: $e');
      } finally {
        if (_serverEpoch == epoch) {
          _extendingQueue = false;
        }
      }
    }());
  }

  /// Clears local playback queue when switching active servers.
  Future<void> onServerSwitched() async {
    _mayHavePendingScrobbles = true;
    _queueSyncTimer?.cancel();
    _cancelPeriodicQueueSync();
    _remoteSessionPosTimer?.cancel();
    _remoteSessionPosTimer = null;
    _cancelSharedSessionDriftTimers();
    _sleepTimer.cancel();
    _cancelStallWatchdog();
    _queueDirtyForServerSync = false;
    _localPlayerHasQueue = false;
    _castQueueDirtyForLocal = false;
    _resolvedQualityByUid.clear();
    _preResolvedNextUids.clear();
    _offsetSourceUids.clear();
    _cachedAudioUids.clear();
    _prefetchedLyricsTrackIds.clear();
    _replayGainCache.clear();
    _replayGainCheckedIds.clear();
    _replayGainInFlight.clear();
    _queueUndoBuffer.clear();
    _pendingHydration = null;
    _cancelAudioPrefetch();
    ++_mixRequestId;
    ++_serverEpoch;
    ++_queueMutationSeq;
    ++_qualityHandoffGen;
    _extendingQueue = false;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _autoAdvanceAt = null;
    _lastPreloadedWebUid = null;
    _resetCrossfade();
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    _lastLocalSessionPlaying = null;
    _lastLocalSessionPlayingAt = null;
    _lastSentSessionPlaying = null;
    _userPausedDuringSessionStart = false;
    final restoredLocalVol = localVolume;
    _localVolumeBeforeCast = null;
    _localVolumeBeforeRemote = null;
    _lastKnownServerDeviceVolume = null;
    _lastKnownServerDeviceVolumeSessionId = null;
    if (_isCasting) {
      _wasCastConnected = false;
      try {
        await _cast!.disconnect(stopCasting: true);
      } catch (e) {
        _logger?.warn('[cast] Disconnect on server switch failed: $e');
      }
    }
    try {
      await _runSuppressedIndexSync(() => _player.stop());
    } catch (e) {
      // Best-effort stop during server switch teardown.
      _logger?.warn('[player] Stop on server switch failed: $e');
    }
    _logger?.info('[player] Server switched -> cleared playback queue');
    _emit(
      PlaybackState(
        volume: restoredLocalVol,
        playbackSpeed: _state.playbackSpeed,
        queue: const QueueState(),
      ),
    );
  }

  /// Ensures a saved queue (local SQLite snapshot first, then server playQueue)
  /// is loaded and ready for external media controllers like Android Auto.
  Future<bool> ensureQueuePreparedForExternalResume() async {
    if (_state.hasTrack) return true;
    if (await restoreLocalQueueOnLaunch(force: false)) {
      return _state.hasTrack;
    }
    if (await loadServerQueueFromServer(force: false)) {
      return _state.hasTrack;
    }
    return _state.hasTrack;
  }

  /// Restores the last locally persisted play queue from SQLite without needing
  /// network access (e.g. instant Android Auto resume in a garage / cold start).
  Future<bool> restoreLocalQueueOnLaunch({bool force = false}) async {
    if (_disposed || _isCasting || _inSharedSession) return false;
    if (!force && !_state.queue.isEmpty) return false;
    final loader = _loadLocalQueueJson;
    if (loader == null) return false;
    final srv = _getServer();
    final epoch = _serverEpoch;
    final mutationSeq = _queueMutationSeq;
    try {
      final raw = await loader();
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != mutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      if (raw == null || raw.trim().isEmpty) return false;
      if (!force && !_state.queue.isEmpty) return false;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return false;
      final savedServerId = (decoded['serverId'] as String? ?? '').trim();
      if (srv != null &&
          savedServerId.isNotEmpty &&
          savedServerId != srv.id) {
        return false;
      }
      final rawTracks = decoded['tracks'];
      if (rawTracks is! List || rawTracks.isEmpty) return false;
      final tracks = <Track>[
        for (final entry in rawTracks)
          if (entry is Map<String, dynamic>)
            _applyCachedReplayGainSync(Track.fromJson(entry)),
      ];
      if (tracks.isEmpty) return false;
      final rawIdx = (decoded['currentIndex'] as num?)?.toInt() ?? 0;
      final idx = rawIdx.clamp(0, tracks.length - 1);
      final posMs = (decoded['positionMs'] as num?)?.toInt() ?? 0;
      final repeatName = (decoded['repeatMode'] as String? ?? '').trim();
      final repeatMode = RepeatMode.values.firstWhere(
        (m) => m.name == repeatName,
        orElse: () => RepeatMode.off,
      );

      final rawRestored = _queueEngine.replaceQueue(
        tracks,
        startIndex: idx,
        repeatMode: repeatMode,
      );
      final built = _buildSourcesForQueue(rawRestored);
      final restored = built.queue;
      final sources = built.sources;
      if (sources.isEmpty) return false;

      _resolvedQualityByUid
        ..clear()
        ..addEntries(sources.map((s) => MapEntry(s.uid, s.quality)));
      _preResolvedNextUids.clear();
      _offsetSourceUids.clear();
      ++_qualityHandoffGen;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      _autoAdvanceAt = null;
      _lastPreloadedWebUid = null;

      final resumePos = posMs > 0 ? Duration(milliseconds: posMs) : Duration.zero;
      final activeItem = restored.currentItem;
      if (activeItem != null) {
        _scrobbleTracker.startTrack(
          activeItem.track.id,
          _trackDuration(activeItem.track),
        );
        if (resumePos > Duration.zero) {
          _scrobbleTracker.onSeek(resumePos);
        }
      }
      final myMutationSeq = ++_queueMutationSeq;
      _localPlayerHasQueue = false;
      _pendingHydration = null;
      _emit(
        _state.copyWith(
          queue: restored,
          playing: false,
          position: resumePos,
          duration: activeItem == null
              ? Duration.zero
              : _trackDuration(activeItem.track),
          effectiveQuality: activeItem == null
              ? null
              : _resolvedQualityByUid[activeItem.uid],
        ),
      );
      _pendingResumePos = resumePos > Duration.zero ? resumePos : null;
      await _syncReplayGainForOpen(restored);
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != myMutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      await _runSuppressedIndexSync(() async {
        await _player.setRepeatMode(restored.repeatMode);
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != myMutationSeq ||
            _state.playing ||
            _isCasting ||
            _inSharedSession) {
          return;
        }
        await _player.openPlaylist(
          sources,
          initialIndex: restored.currentIndex,
          play: false,
        );
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != myMutationSeq ||
            _state.playing ||
            _isCasting ||
            _inSharedSession) {
          return;
        }
        _recordPlaylistOffsetSources(sources);
        _localPlayerHasQueue = true;
        _castQueueDirtyForLocal = false;
      });
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != myMutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      _prefetchUpcomingReplayGain(restored);
      _logger?.info(
        '[queue] Restored local playQueue (${tracks.length} track(s), '
        'index=$idx, pos=${_formatDuration(resumePos)})',
      );
      return true;
    } catch (e) {
      _logger?.warn('[queue] Restore local playQueue skipped: $e');
      return false;
    }
  }

  /// Persists the active queue and playhead locally to SQLite so Android Auto
  /// and cold starts can resume immediately even before network sync.
  Future<void> saveLocalQueueSnapshot() async {
    final saver = _saveLocalQueueJson;
    if (saver == null) return;
    final sessState = _sharedSession?.state;
    final sess = sessState?.session;
    final isNonSoloSharedSession =
        sess != null &&
        (!sessState!.isOwner ||
            sess.isFederated ||
            sessState.isRemoteControlling ||
            sess.totalListenerCount > 1);
    if (isNonSoloSharedSession ||
        _isGuestSharedSession ||
        _state.queue.items.any(
          (item) =>
              item.track.id.startsWith('fed:') ||
              (_resolveExternalStreamUrl(item.track) ?? '').isNotEmpty,
        )) {
      return;
    }
    if (_state.queue.isEmpty) {
      if (_queueDirtyForServerSync) {
        try {
          await _clearLocalQueueJson?.call();
        } catch (_) {}
      }
      return;
    }
    try {
      const maxLocalQueueTracks = 250;
      final items = _state.queue.items;
      var start = 0;
      var end = items.length;
      var savedIdx = _state.queue.currentIndex.clamp(0, items.length - 1);
      if (items.length > maxLocalQueueTracks) {
        start = savedIdx - (maxLocalQueueTracks ~/ 2);
        end = start + maxLocalQueueTracks;
        if (start < 0) {
          end = (end - start).clamp(0, items.length);
          start = 0;
        }
        if (end > items.length) {
          start = (start - (end - items.length)).clamp(0, items.length);
          end = items.length;
        }
        savedIdx = (savedIdx - start).clamp(0, end - start - 1);
      }
      final payload = <String, dynamic>{
        'serverId': _getServer()?.id ?? '',
        'currentIndex': savedIdx,
        'positionMs': _state.position.inMilliseconds,
        'repeatMode': _state.queue.repeatMode.name,
        'savedAtMs': DateTime.now().millisecondsSinceEpoch,
        'tracks': [
          for (var i = start; i < end; i++) items[i].track.toJson(),
        ],
      };
      await saver(jsonEncode(payload));
    } catch (e) {
      _logger?.warn('[queue] Save local playQueue failed: $e');
    }
  }

  /// Queue sync: loads the server-side play queue on startup/server switch if local queue is currently empty.
  Future<bool> loadServerQueueOnLaunch() =>
      loadServerQueueFromServer(force: false);

  /// Loads the server-persisted play queue.
  Future<bool> loadServerQueueFromServer({bool force = false}) async {
    if (_disposed || _isCasting || _inSharedSession) return false;
    if (!force && !_state.queue.isEmpty) return false;
    final client = _getClient();
    if (client == null || client.server.isLocal) return false;
    final epoch = _serverEpoch;
    final mutationSeq = _queueMutationSeq;
    try {
      ServerPlayQueue? byIndexQueue;
      final useByIndex = _canUseIndexBasedQueue();
      if (useByIndex) {
        try {
          byIndexQueue = await client.getPlayQueueByIndex();
        } catch (e) {
          // Fall back to legacy getPlayQueue when index-based queue fails.
          _logger?.info('[queue] getPlayQueueByIndex failed, falling back: $e');
        }
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != mutationSeq ||
            _state.playing ||
            _isCasting ||
            _inSharedSession) {
          return false;
        }
      }
      final pq = byIndexQueue ?? await client.getPlayQueue();
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != mutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      if (pq == null || pq.entries.isEmpty) return false;
      if (!force && !_state.queue.isEmpty) return false;
      var idx = 0;
      if (useByIndex &&
          pq.currentIndex >= 0 &&
          pq.currentIndex < pq.entries.length) {
        idx = pq.currentIndex;
      } else if (pq.currentId.isNotEmpty) {
        final found = pq.entries.indexWhere((t) => t.id == pq.currentId);
        if (found >= 0) idx = found;
      }
      final hydratedEntries = [
        for (final t in pq.entries) _applyCachedReplayGainSync(t),
      ];
      final rawRestored = _queueEngine.replaceQueue(
        hydratedEntries,
        startIndex: idx,
      );
      final built = _buildSourcesForQueue(rawRestored);
      final restored = built.queue;
      final sources = built.sources;
      if (sources.isEmpty) return false;

      _resolvedQualityByUid
        ..clear()
        ..addEntries(sources.map((s) => MapEntry(s.uid, s.quality)));
      _preResolvedNextUids.clear();
      _offsetSourceUids.clear();
      ++_qualityHandoffGen;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      _autoAdvanceAt = null;
      _lastPreloadedWebUid = null;

      final resumePos = pq.positionMs > 0
          ? Duration(milliseconds: pq.positionMs)
          : Duration.zero;
      final activeItem = restored.currentItem;
      if (activeItem != null) {
        _scrobbleTracker.startTrack(
          activeItem.track.id,
          _trackDuration(activeItem.track),
        );
        if (resumePos > Duration.zero) {
          _scrobbleTracker.onSeek(resumePos);
        }
      }
      final myMutationSeq = ++_queueMutationSeq;
      _localPlayerHasQueue = false;
      _emit(
        _state.copyWith(
          queue: restored,
          playing: false,
          position: resumePos,
          duration: activeItem == null
              ? Duration.zero
              : _trackDuration(activeItem.track),
          effectiveQuality: activeItem == null
              ? null
              : _resolvedQualityByUid[activeItem.uid],
        ),
      );
      _pendingResumePos = resumePos > Duration.zero ? resumePos : null;
      await _syncReplayGainForOpen(restored);
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != myMutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      await _runSuppressedIndexSync(() async {
        await _player.openPlaylist(
          sources,
          initialIndex: restored.currentIndex,
          play: false,
        );
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != myMutationSeq ||
            _state.playing ||
            _isCasting ||
            _inSharedSession) {
          return;
        }
        _recordPlaylistOffsetSources(sources);
        _localPlayerHasQueue = true;
        _castQueueDirtyForLocal = false;
        if (resumePos > Duration.zero) {
          if (_isCurrentTrackTranscoded() && _canUseTranscodeOffset()) {
            _pendingResumePos = null;
            await _handleSeekBeforeOffset(resumePos);
          } else if (_player.isStreamSeekable) {
            _pendingResumePos = null;
            try {
              await _player.seek(resumePos);
            } catch (e) {
              _logger?.warn('[queue] Initial playQueue resume seek failed: $e');
            }
          }
        }
      });
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != myMutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      _queueDirtyForServerSync = false;
      unawaited(saveLocalQueueSnapshot());
      _prefetchUpcomingCovers(restored);
      _prefetchUpcomingReplayGain(restored);
      _scheduleAudioPrefetch(restored);
      _logger?.info(
        '[queue] Loaded server playQueue (${pq.entries.length} track(s), '
        'index=$idx, pos=${_formatDuration(resumePos)}, '
        'mode=${byIndexQueue != null ? 'byIndex' : 'legacy'})',
      );
      return true;
    } catch (e) {
      if (_disposed || _serverEpoch != epoch) return false;
      _logger?.warn('[queue] Load server playQueue skipped: $e');
      if (force) rethrow;
      return false;
    }
  }

  /// Refreshes the paused/idle local queue from the server playQueue when the
  /// user returns to the app from background with "Prioritize server queue"
  /// enabled. Never interrupts active playback, casting, or shared sessions.
  Future<bool> syncFromServerQueueOnResume() async {
    if (_disposed ||
        _resumingServerQueueSync ||
        _state.playing ||
        _isCasting ||
        _inSharedSession ||
        _queueDirtyForServerSync) {
      return false;
    }
    final client = _getClient();
    if (client == null || client.server.isLocal) return false;
    _resumingServerQueueSync = true;
    final epoch = _serverEpoch;
    final mutationSeq = _queueMutationSeq;
    try {
      ServerPlayQueue? byIndexQueue;
      final useByIndex = _canUseIndexBasedQueue();
      if (useByIndex) {
        try {
          byIndexQueue = await client
              .getPlayQueueByIndex()
              .timeout(const Duration(seconds: 5));
        } catch (e) {
          _logger?.info(
            '[queue] Resume getPlayQueueByIndex failed, falling back: $e',
          );
        }
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != mutationSeq ||
            _state.playing ||
            _isCasting ||
            _inSharedSession) {
          return false;
        }
      }
      final pq = byIndexQueue ??
          await client.getPlayQueue().timeout(const Duration(seconds: 5));
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != mutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      if (pq == null || pq.entries.isEmpty) return false;
      var idx = 0;
      if (useByIndex &&
          pq.currentIndex >= 0 &&
          pq.currentIndex < pq.entries.length) {
        idx = pq.currentIndex;
      } else if (pq.currentId.isNotEmpty) {
        final found = pq.entries.indexWhere((t) => t.id == pq.currentId);
        if (found >= 0) idx = found;
      }
      final resumePos = pq.positionMs > 0
          ? Duration(milliseconds: pq.positionMs)
          : Duration.zero;
      final curItems = _state.queue.items;
      final sameLength = curItems.length == pq.entries.length;
      var sameOrder = sameLength && idx == _state.queue.currentIndex;
      if (sameOrder) {
        for (var i = 0; i < curItems.length; i++) {
          if (curItems[i].track.id != pq.entries[i].id) {
            sameOrder = false;
            break;
          }
        }
      }
      if (sameOrder &&
          (resumePos - _state.position).abs() < const Duration(seconds: 3)) {
        return false;
      }

      final hydratedEntries = [
        for (final t in pq.entries) _applyCachedReplayGainSync(t),
      ];
      final rawRestored = _queueEngine.replaceQueue(
        hydratedEntries,
        startIndex: idx,
      );
      final built = _buildSourcesForQueue(rawRestored);
      final restored = built.queue;
      final sources = built.sources;
      if (sources.isEmpty) return false;

      _resolvedQualityByUid
        ..clear()
        ..addEntries(sources.map((s) => MapEntry(s.uid, s.quality)));
      _preResolvedNextUids.clear();
      _offsetSourceUids.clear();
      ++_qualityHandoffGen;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      _autoAdvanceAt = null;
      _lastPreloadedWebUid = null;

      final activeItem = restored.currentItem;
      if (activeItem != null) {
        _scrobbleTracker.startTrack(
          activeItem.track.id,
          _trackDuration(activeItem.track),
        );
        if (resumePos > Duration.zero) {
          _scrobbleTracker.onSeek(resumePos);
        }
      }
      final myMutationSeq = ++_queueMutationSeq;
      _localPlayerHasQueue = false;
      _emit(
        _state.copyWith(
          queue: restored,
          playing: false,
          position: resumePos,
          duration: activeItem == null
              ? Duration.zero
              : _trackDuration(activeItem.track),
          effectiveQuality: activeItem == null
              ? null
              : _resolvedQualityByUid[activeItem.uid],
        ),
      );
      _pendingResumePos = resumePos > Duration.zero ? resumePos : null;
      await _syncReplayGainForOpen(restored);
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != myMutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      await _runSuppressedIndexSync(() async {
        await _player.openPlaylist(
          sources,
          initialIndex: restored.currentIndex,
          play: false,
        );
        if (_disposed ||
            _serverEpoch != epoch ||
            _queueMutationSeq != myMutationSeq ||
            _state.playing ||
            _isCasting ||
            _inSharedSession) {
          return;
        }
        _recordPlaylistOffsetSources(sources);
        _localPlayerHasQueue = true;
        _castQueueDirtyForLocal = false;
        if (resumePos > Duration.zero) {
          if (_isCurrentTrackTranscoded() && _canUseTranscodeOffset()) {
            _pendingResumePos = null;
            await _handleSeekBeforeOffset(resumePos);
          } else if (_player.isStreamSeekable) {
            _pendingResumePos = null;
            try {
              await _player.seek(resumePos);
            } catch (e) {
              _logger?.warn('[queue] Resume playQueue seek failed: $e');
            }
          }
        }
      });
      if (_disposed ||
          _serverEpoch != epoch ||
          _queueMutationSeq != myMutationSeq ||
          _state.playing ||
          _isCasting ||
          _inSharedSession) {
        return false;
      }
      _queueDirtyForServerSync = false;
      unawaited(saveLocalQueueSnapshot());
      _prefetchUpcomingCovers(restored);
      _prefetchUpcomingReplayGain(restored);
      _scheduleAudioPrefetch(restored);
      _logger?.info(
        '[queue] Refreshed server playQueue on app resume (${pq.entries.length} track(s), '
        'index=$idx, pos=${_formatDuration(resumePos)})',
      );
      return true;
    } catch (e) {
      if (_disposed || _serverEpoch != epoch) return false;
      _logger?.info('[queue] Resume server playQueue sync skipped: $e');
      return false;
    } finally {
      _resumingServerQueueSync = false;
    }
  }

  /// Persists the active queue and playhead position to the server.
  Future<bool> syncQueueToServer({
    bool force = false,
    bool throwOnError = false,
  }) async {
    await saveLocalQueueSnapshot();
    final client = _getClient();
    if (client == null || client.server.isLocal) return false;
    final sessState = _sharedSession?.state;
    final sess = sessState?.session;
    final isNonSoloSharedSession =
        sess != null &&
        (!sessState!.isOwner ||
            sess.isFederated ||
            sessState.isRemoteControlling ||
            sess.totalListenerCount > 1);
    if (isNonSoloSharedSession ||
        _state.queue.items.any((item) => item.track.id.startsWith('fed:'))) {
      // Never overwrite the user's personal server playQueue with a
      // listen-along, remote-controlled, federated, or multi-device session queue.
      return false;
    }
    if (_isGuestSharedSession ||
        _state.queue.items.any(
          (item) =>
              isLocalFileTrackId(item.track.id) ||
              item.track.id.startsWith('radio:') ||
              (_resolveExternalStreamUrl(item.track) ?? '').isNotEmpty,
        )) {
      return false;
    }
    if (!force && !_queueDirtyForServerSync) {
      return false;
    }
    try {
      final wasDirty = _queueDirtyForServerSync;
      final ids = [for (final item in _state.queue.items) item.track.id];
      final byIndex = _canUseIndexBasedQueue();
      final usesFormPost =
          client.preferFormPost && client.server.supportsExtension('formPost');
      const maxGetQueueTracks = 500;
      var syncIds = ids;
      var syncIndex = _state.queue.currentIndex;
      if (!usesFormPost && ids.length > maxGetQueueTracks) {
        final cur = syncIndex.clamp(0, ids.length - 1);
        var start = cur - (maxGetQueueTracks ~/ 2);
        var end = start + maxGetQueueTracks;
        if (start < 0) {
          end = (end - start).clamp(0, ids.length);
          start = 0;
        }
        if (end > ids.length) {
          start = (start - (end - ids.length)).clamp(0, ids.length);
          end = ids.length;
        }
        syncIds = ids.sublist(start, end);
        syncIndex = (cur - start).clamp(0, syncIds.length - 1);
      }
      if (byIndex) {
        await client.savePlayQueueByIndex(
          trackIds: syncIds,
          currentIndex: syncIndex,
          positionMs: _state.position.inMilliseconds,
        );
      } else {
        await client.savePlayQueue(
          trackIds: syncIds,
          currentTrackId: _state.currentTrack?.id,
          positionMs: _state.position.inMilliseconds,
        );
      }
      _queueDirtyForServerSync = false;
      if (force || wasDirty) {
        _logger?.info(
          '[queue] Synced playQueue to server (${syncIds.length} track(s), '
          'index=$syncIndex, '
          'pos=${_formatDuration(_state.position)}, '
          'mode=${byIndex ? 'byIndex' : 'legacy'})',
        );
      }
      return true;
    } catch (e) {
      _logger?.warn('[queue] Save playQueue failed: $e');
      if (throwOnError) rethrow;
      return false;
    }
  }

  void _markQueueDirtyAndScheduleSync() {
    if (_disposed) return;
    _queueDirtyForServerSync = true;
    _queueSyncTimer?.cancel();
    _queueSyncTimer = Timer(const Duration(seconds: 2), () {
      if (!_disposed) unawaited(syncQueueToServer());
    });
  }

  void _ensurePeriodicQueueSync() {
    if (_disposed) return;
    if (_periodicSyncTimer != null) return;
    final timer = LifecycleAwarePeriodicTimer(
      foregroundInterval: const Duration(seconds: 30),
      backgroundInterval: const Duration(minutes: 4),
      lifecycle: _powerLifecycle,
      onTick: () {
        if (!_disposed && _state.playing && !_state.queue.isEmpty) {
          _queueDirtyForServerSync = true;
          unawaited(syncQueueToServer());
        }
      },
    );
    timer.start();
    _periodicSyncTimer = timer;
  }

  void _cancelPeriodicQueueSync() {
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
  }

  /// Sleep timer: pauses playback after [duration] with a smooth 5s fade-out.
  void setSleepTimer(Duration duration) {
    if (duration <= Duration.zero) {
      cancelSleepTimer();
      return;
    }
    _logger?.info('[sleep] Timer set for ${_formatDuration(duration)}');
    _sleepTimer.startDuration(duration);
  }

  /// Extends an active timed sleep timer by [delta] (e.g. `+5m` or `+15m`),
  /// or starts a fresh timer for [delta] if inactive/non-timed.
  void extendSleepTimer(Duration delta) {
    if (delta <= Duration.zero) return;
    _logger?.info('[sleep] Timer extended by +${_formatDuration(delta)}');
    _sleepTimer.extend(delta);
  }

  void setSleepEndOfTrack() {
    _logger?.info('[sleep] Timer set to end of current track');
    _cancelDualDeckCrossfade();
    _sleepTimer.setEndOfTrack();
  }

  /// Pauses playback when the current album finishes (at the boundary to a
  /// different album or at the end of the queue).
  void setSleepEndOfAlbum() {
    _logger?.info('[sleep] Timer set to end of current album');
    final nextTrack = _nextTrackForAlbumCheck();
    if (_isEndOfAlbumTransition(_state.currentTrack, nextTrack)) {
      _cancelDualDeckCrossfade();
    }
    _sleepTimer.setEndOfAlbum();
  }

  void cancelSleepTimer() {
    if (_state.sleepTimer.isActive) {
      _logger?.info('[sleep] Timer cancelled');
    }
    _sleepTimer.cancel();
  }

  Future<void> _onSleepTimerExpired() async {
    if (_disposed) return;
    _logger?.info('[sleep] Timer triggered -> pausing playback');
    await pause();
    _sleepFadeMultiplier = 1.0;
    await _syncEffectiveVolumeMultiplierAsync();
  }

  Future<void> _triggerEndOfTrackSleep() async {
    _sleepTimer.consumeEndOfTrack();
    _resetCrossfade();
    _logger?.info('[sleep] End-of-track sleep triggered -> pausing playback');
    await pause();
    _sleepFadeMultiplier = 1.0;
    await _syncEffectiveVolumeMultiplierAsync();
  }

  Future<void> _triggerEndOfAlbumSleep() async {
    _sleepTimer.consumeEndOfAlbum();
    _resetCrossfade();
    _logger?.info('[sleep] End-of-album sleep triggered -> pausing playback');
    await pause();
    _sleepFadeMultiplier = 1.0;
    await _syncEffectiveVolumeMultiplierAsync();
  }

  Track? _nextTrackForAlbumCheck([QueueState? queue]) {
    final q = queue ?? _state.queue;
    if (q.items.isEmpty) return null;
    final cur = q.currentIndex;
    if (cur < 0 || cur >= q.items.length) return null;
    if (cur + 1 < q.items.length) {
      return q.items[cur + 1].track;
    }
    if (q.repeatMode == RepeatMode.all && q.items.length > 1) {
      return q.items[0].track;
    }
    return null;
  }

  static bool _isEndOfAlbumTransition(Track? current, Track? next) {
    if (current == null || next == null) return true;
    final curId = current.albumId.trim();
    final nextId = next.albumId.trim();
    if (curId.isNotEmpty && nextId.isNotEmpty) {
      return curId != nextId;
    }
    final curName = current.album.trim().toLowerCase();
    final nextName = next.album.trim().toLowerCase();
    if (curName.isEmpty && nextName.isEmpty) {
      return current.id != next.id;
    }
    return curName != nextName;
  }

  String _formatTrackMeta(
    Track track, {
    ResolvedQuality? quality,
    bool isCast = false,
  }) {
    final source = isCast
        ? 'cast'
        : (quality?.source == PlaybackSource.download ? 'local' : 'stream');
    final qualityLabel = quality == null
        ? 'unknown'
        : (quality.effectiveBitrate > 0
              ? '${quality.chipLabel}/${quality.effectiveBitrate}kbps'
              : quality.chipLabel);
    return 'id=${track.id} title="${track.title}" artist="${track.formattedArtist}" '
        'source=$source quality=$qualityLabel';
  }

  String _formatDuration(Duration d) {
    final totalSecs = d.isNegative ? 0 : d.inSeconds;
    final mins = totalSecs ~/ 60;
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Duration _trackDuration(Track track) =>
      track.duration > 0 ? Duration(seconds: track.duration) : Duration.zero;

  Future<void> _runSuppressedIndexSync(Future<void> Function() action) async {
    _suppressIndexSyncDepth++;
    try {
      await action();
    } finally {
      _suppressIndexSyncDepth--;
    }
  }

  bool get _canUseDualDeckCrossfade =>
      _player.supportsDualDeckCrossfade &&
      _crossfadeEngine.isEnabled &&
      !_isCasting &&
      !_isRemoteSessionControlling &&
      !_state.isAbLoopActive &&
      _state.queue.repeatMode != RepeatMode.one &&
      _state.sleepTimerMode != SleepTimerMode.endOfTrack;

  bool get _dualDeckHasActivity =>
      _dualDeckPreparingUid != null ||
      _dualDeckPreparedUid != null ||
      _dualDeckOverlapActive;

  bool _shouldBypassCrossfadeForTransition(
    Track current,
    Track next, {
    QueueState? queue,
  }) {
    if (!smartAlbumCrossfadeEnabled) return false;
    final q = queue ?? _state.queue;
    if (q.repeatMode == RepeatMode.one) return false;
    return CrossfadeEngine.isConsecutiveAlbumTransition(
      currentAlbumId: current.albumId,
      nextAlbumId: next.albumId,
      currentDiscNumber: current.discNumber,
      nextDiscNumber: next.discNumber,
      currentTrackNumber: current.track,
      nextTrackNumber: next.track,
      shuffled: q.shuffled,
    );
  }

  ({int index, QueueItem item})? _nextCrossfadeTarget([QueueState? queue]) {
    final q = queue ?? _state.queue;
    if (q.items.isEmpty) return null;
    if (_state.sleepTimerMode == SleepTimerMode.endOfTrack) return null;
    if (q.repeatMode == RepeatMode.one) return null;
    final cur = q.currentIndex;
    if (cur < 0 || cur >= q.items.length) return null;
    final curItem = q.items[cur];
    final ({int index, QueueItem item})? candidate;
    if (cur + 1 < q.items.length) {
      candidate = (index: cur + 1, item: q.items[cur + 1]);
    } else if (q.repeatMode == RepeatMode.all) {
      candidate = (index: 0, item: q.items[0]);
    } else {
      candidate = null;
    }
    if (candidate == null) return null;
    if (_state.sleepTimerMode == SleepTimerMode.endOfAlbum &&
        _isEndOfAlbumTransition(curItem.track, candidate.item.track)) {
      return null;
    }
    if (_shouldBypassCrossfadeForTransition(
      curItem.track,
      candidate.item.track,
      queue: q,
    )) {
      return null;
    }
    return candidate;
  }

  void _cancelDualDeckCrossfade({bool resetActiveMultiplier = true}) {
    final hadActivity = _dualDeckHasActivity;
    ++_dualDeckGen;
    _dualDeckPreparedUid = null;
    _dualDeckPreparingUid = null;
    _dualDeckFailedUid = null;
    _dualDeckPreparedIndex = -1;
    _dualDeckOverlapActive = false;
    if (hadActivity && _player.supportsDualDeckCrossfade && !_disposed) {
      final restoredMult = resetActiveMultiplier ? 1.0 : _crossfadeMultiplier;
      unawaited(
        _player.cancelCrossfadeDeck(crossfadeMultiplier: restoredMult).catchError(
          (Object _) {},
        ),
      );
    }
    if (resetActiveMultiplier && _crossfadeMultiplier != 1.0) {
      _applyCrossfadeMultiplier(1.0);
    }
  }

  void _syncDualDeckAfterQueueMutation() {
    if (!_dualDeckHasActivity) return;
    if (!_dualDeckOverlapActive) {
      _cancelDualDeckCrossfade();
      return;
    }
    final nextTarget = _nextCrossfadeTarget();
    if (nextTarget == null ||
        nextTarget.item.uid != _dualDeckPreparedUid ||
        nextTarget.index != _dualDeckPreparedIndex) {
      _cancelDualDeckCrossfade();
    }
  }

  void _maybePrepareDualDeckCrossfade(({int index, QueueItem item}) target) {
    if (!_canUseDualDeckCrossfade || _disposed) return;
    if (_dualDeckPreparedUid == target.item.uid &&
        _dualDeckPreparedIndex == target.index) {
      return;
    }
    if (_dualDeckPreparingUid == target.item.uid ||
        _dualDeckFailedUid == target.item.uid) {
      return;
    }
    unawaited(_prepareDualDeckTarget(target));
  }

  Future<void> _prepareDualDeckTarget(({int index, QueueItem item}) target) async {
    await _awaitPendingHydration();
    final gen = ++_dualDeckGen;
    final curItem = _state.queue.currentItem;
    final curUid = curItem?.uid;
    if (curItem == null || _disposed || !_canUseDualDeckCrossfade) return;
    _dualDeckPreparingUid = target.item.uid;
    _dualDeckPreparedUid = null;
    _dualDeckPreparedIndex = -1;

    final prevCurQuality = _resolvedQualityByUid[curItem.uid];
    final built = _buildSourcesForQueue(_state.queue);
    if (prevCurQuality != null) {
      _resolvedQualityByUid[curItem.uid] = prevCurQuality;
    }
    if (built.sources.isEmpty ||
        target.index < 0 ||
        target.index >= built.sources.length ||
        built.queue.items[target.index].uid != target.item.uid) {
      if (gen == _dualDeckGen) {
        _dualDeckPreparingUid = null;
        _dualDeckFailedUid = target.item.uid;
      }
      return;
    }

    var ok = false;
    try {
      ok = await _player.prepareCrossfadeDeck(
        built.sources,
        nextIndex: target.index,
      );
    } catch (e) {
      _logger?.warn('[crossfade] Standby prepare failed: $e');
      ok = false;
    }

    if (_disposed ||
        gen != _dualDeckGen ||
        _state.queue.currentItem?.uid != curUid ||
        !_canUseDualDeckCrossfade) {
      if (ok && !_disposed && _player.supportsDualDeckCrossfade) {
        unawaited(
          _player.cancelCrossfadeDeck(crossfadeMultiplier: _crossfadeMultiplier)
              .catchError((Object _) {}),
        );
      }
      if (gen == _dualDeckGen) {
        _dualDeckPreparingUid = null;
      }
      return;
    }

    _dualDeckPreparingUid = null;
    if (!ok) {
      _dualDeckFailedUid = target.item.uid;
      _updateCrossfadeForPosition(_state.position);
      return;
    }

    _dualDeckPreparedUid = target.item.uid;
    _dualDeckPreparedIndex = target.index;
    _updateCrossfadeForPosition(_state.position);
  }

  Future<void> _commitDualDeckCrossfade(({int index, QueueItem item}) target) async {
    if (_disposed || _dualDeckCommitting || !_dualDeckOverlapActive) return;
    final gen = _dualDeckGen;
    _dualDeckCommitting = true;
    _stopCrossfadeRampTimer();
    try {
      if (!_state.playing || _isCasting || _isRemoteSessionControlling) {
        _dualDeckCommitting = false;
        _cancelDualDeckCrossfade();
        return;
      }
      var ok = false;
      await _runSuppressedIndexSync(() async {
        ok = await _player.commitCrossfadeSwap();
      });
      if (_disposed || gen != _dualDeckGen) {
        return;
      }
      _dualDeckOverlapActive = false;
      _dualDeckPreparedUid = null;
      _dualDeckPreparingUid = null;
      _dualDeckFailedUid = null;
      _dualDeckPreparedIndex = -1;

      if (!ok) {
        _applyCrossfadeMultiplier(_crossfadeEngine.reset());
        return;
      }

      final prevUid = _state.queue.currentItem?.uid;
      ++_qualityHandoffGen;
      _queuedReanchorTarget = null;
      _queuedReanchorUid = null;
      _queuedReanchorPlayOverride = null;
      _activeStartOffset = Duration.zero;
      _autoAdvancePrevPos = _lastObservedPosition;
      _autoAdvanceAt = DateTime.now();
      final swappedPos =
          _player.position < Duration.zero ? Duration.zero : _player.position;
      _lastObservedPosition = swappedPos;
      _lastPreloadedWebUid = null;
      _cancelStallWatchdog();

      _crossfadeEngine.reset();
      _crossfadeMultiplier = 1.0;
      _lastAppliedVolumeMultiplier = _sleepFadeMultiplier;

      final nextQueue = _state.queue.copyWith(currentIndex: target.index);
      final item = nextQueue.currentItem;
      if (item != null) {
        _pendingJumpTargetUid = null;
        _pendingJumpPrevUid = null;
        _pendingJumpSetAt = null;
        _scrobbleTracker.startTrack(item.track.id, _trackDuration(item.track));
        if (swappedPos > Duration.zero) {
          _scrobbleTracker.onSeek(swappedPos);
        }
        if (_resolvedQualityByUid[item.uid]?.source == PlaybackSource.download) {
          _onLocalTrackPlayed?.call(item.track.id);
        }
        _logger?.info(
          '[player] Dual-deck crossfade completed -> '
          '${_formatTrackMeta(item.track, quality: _resolvedQualityByUid[item.uid])}, '
          'index=${target.index}/${nextQueue.items.length}, pos=${_formatDuration(swappedPos)}',
        );
      }
      _retryCount = 0;
      _retryTrackUid = null;
      _pendingResumePos = null;
      _lastLocalSessionPlaying = null;
      _lastLocalSessionPlayingAt = null;
      _lastSentSessionPlaying = null;
      _userPausedDuringSessionStart = false;
      final dur = _player.duration > Duration.zero
          ? _player.duration
          : (item == null ? Duration.zero : _trackDuration(item.track));
      _emit(
        _state.copyWith(
          queue: nextQueue,
          position: swappedPos,
          buffer: Duration.zero,
          duration: dur,
          effectiveQuality: item == null ? null : _resolvedQualityByUid[item.uid],
          retryAttempt: 0,
        ),
      );
      _handleProgressTick(playing: _state.playing, position: swappedPos);
      _markQueueDirtyAndScheduleSync();
      _reportSessionAutoLoopOrAdvance(
        isSameTrackLoop: prevUid != null && prevUid == item?.uid,
        targetIndex: target.index,
      );
      unawaited(_syncReplayGain(nextQueue));
      if (prevUid != null && prevUid != item?.uid) {
        unawaited(_cleanOffsetSourceForUid(prevUid, excludeIndex: target.index));
      }
      _prefetchUpcomingCovers(nextQueue);
      _scheduleAudioPrefetch(nextQueue);
      _maybeAutoExtend();
    } finally {
      _dualDeckCommitting = false;
    }
  }

  bool _hasNextTrackForCrossfade() {
    final q = _state.queue;
    if (q.items.isEmpty) return false;
    if (_state.sleepTimerMode == SleepTimerMode.endOfTrack) return false;
    if (q.repeatMode == RepeatMode.one) {
      return true;
    }
    final cur = q.currentIndex;
    if (cur < 0 || cur >= q.items.length) return false;
    final Track? nextTrack;
    if (cur + 1 < q.items.length) {
      nextTrack = q.items[cur + 1].track;
    } else if (q.repeatMode == RepeatMode.all) {
      nextTrack = q.items[0].track;
    } else {
      return false;
    }
    if (_state.sleepTimerMode == SleepTimerMode.endOfAlbum &&
        _isEndOfAlbumTransition(q.items[cur].track, nextTrack)) {
      return false;
    }
    if (_shouldBypassCrossfadeForTransition(
      q.items[cur].track,
      nextTrack,
      queue: q,
    )) {
      return false;
    }
    return true;
  }

  void _applyCrossfadeMultiplier(double multiplier) {
    _crossfadeMultiplier = multiplier.isFinite
        ? multiplier.clamp(0.0, 1.0)
        : 1.0;
    _syncEffectiveVolumeMultiplier();
  }

  void _syncEffectiveVolumeMultiplier() {
    final effective = (_crossfadeMultiplier * _sleepFadeMultiplier).clamp(
      0.0,
      1.0,
    );
    if (effective == _lastAppliedVolumeMultiplier) return;
    if ((effective - _lastAppliedVolumeMultiplier).abs() < 0.005 &&
        effective != 1.0 &&
        effective != 0.0) {
      return;
    }
    if (!_disposed && !_isCasting) {
      _lastAppliedVolumeMultiplier = effective;
      unawaited(_player.setCrossfadeMultiplier(effective));
    }
  }

  Future<void> _syncEffectiveVolumeMultiplierAsync() async {
    final effective = (_crossfadeMultiplier * _sleepFadeMultiplier).clamp(
      0.0,
      1.0,
    );
    if (effective == _lastAppliedVolumeMultiplier) return;
    if (!_disposed && !_isCasting) {
      _lastAppliedVolumeMultiplier = effective;
      await _player.setCrossfadeMultiplier(effective);
    }
  }

  void _stopCrossfadeRampTimer() {
    _crossfadeRampTimer?.cancel();
    _crossfadeRampTimer = null;
    _crossfadeAnchorAt = null;
  }

  void _ensureCrossfadeRampTimer() {
    if (_disposed || _crossfadeRampTimer != null) return;
    _crossfadeRampTimer = Timer.periodic(
      const Duration(milliseconds: 40),
      (_) => _onCrossfadeRampTick(),
    );
  }

  void _onCrossfadeRampTick() {
    if (_disposed ||
        !_crossfadeEngine.isEnabled ||
        !_state.playing ||
        _state.buffering ||
        _isCasting ||
        _dualDeckCommitting) {
      _stopCrossfadeRampTimer();
      return;
    }
    final anchorAt = _crossfadeAnchorAt;
    if (anchorAt == null) {
      _stopCrossfadeRampTimer();
      return;
    }
    final elapsedUs = DateTime.now().difference(anchorAt).inMicroseconds;
    final scaledUs = (elapsedUs * _state.playbackSpeed).round();
    final interpPos = _crossfadeAnchorPos + Duration(microseconds: scaledUs);

    if (_dualDeckOverlapActive) {
      final target = _nextCrossfadeTarget();
      final dur = _state.duration;
      final effectiveFadeMs = CrossfadeEngine.effectiveFadeMsFor(
        crossfadeSeconds,
        dur,
      );
      if (target == null || dur <= Duration.zero || effectiveFadeMs <= 0) {
        _stopCrossfadeRampTimer();
        _cancelDualDeckCrossfade();
        return;
      }
      final durMs = dur.inMilliseconds;
      final posMs = interpPos.inMilliseconds < 0 ? 0 : interpPos.inMilliseconds;
      final fadeOutStartMs = durMs - effectiveFadeMs;
      final progress = ((posMs - fadeOutStartMs) / effectiveFadeMs).clamp(0.0, 1.0);
      final gains = CrossfadeEngine.computeDualDeckGains(progress);
      final outGain = (gains.outgoing * _sleepFadeMultiplier).clamp(0.0, 1.0);
      final inGain = (gains.incoming * _sleepFadeMultiplier).clamp(0.0, 1.0);
      _crossfadeMultiplier = gains.outgoing;
      _lastAppliedVolumeMultiplier = outGain;
      unawaited(
        _player.setDualDeckCrossfadeMultipliers(
          outgoingMultiplier: outGain,
          incomingMultiplier: inGain,
        ),
      );
      if (progress >= 1.0 || posMs >= durMs - 60) {
        _stopCrossfadeRampTimer();
        unawaited(_commitDualDeckCrossfade(target));
      }
      return;
    }

    if (!_crossfadeEngine.isFadingIn && !_crossfadeEngine.isFadingOut) {
      _stopCrossfadeRampTimer();
      return;
    }
    final mult = _crossfadeEngine.computeMultiplier(
      position: interpPos,
      duration: _state.duration,
      allowFadeOut: _hasNextTrackForCrossfade(),
    );
    _applyCrossfadeMultiplier(mult);
    if (!_crossfadeEngine.isFadingIn && !_crossfadeEngine.isFadingOut) {
      _stopCrossfadeRampTimer();
    }
  }

  void _resetCrossfade() {
    _stopCrossfadeRampTimer();
    _cancelDualDeckCrossfade(resetActiveMultiplier: false);
    _applyCrossfadeMultiplier(_crossfadeEngine.reset());
  }

  void _updateCrossfadeForPosition(Duration pos) {
    if (!_crossfadeEngine.isEnabled || !_state.playing || _isCasting) {
      _stopCrossfadeRampTimer();
      return;
    }
    if (_canUseDualDeckCrossfade && !_dualDeckCommitting) {
      final target = _nextCrossfadeTarget();
      final dur = _state.duration;
      final effectiveFadeMs = CrossfadeEngine.effectiveFadeMsFor(
        crossfadeSeconds,
        dur,
      );
      if (target != null && dur > Duration.zero && effectiveFadeMs > 0) {
        if ((_dualDeckPreparedUid != null &&
                _dualDeckPreparedUid != target.item.uid) ||
            (_dualDeckPreparingUid != null &&
                _dualDeckPreparingUid != target.item.uid)) {
          _cancelDualDeckCrossfade();
        }
        if (_dualDeckFailedUid != target.item.uid) {
          final durMs = dur.inMilliseconds;
          final posMs = pos.inMilliseconds < 0 ? 0 : pos.inMilliseconds;
          final fadeOutStartMs = durMs - effectiveFadeMs;
          if (posMs >= fadeOutStartMs - 5000) {
            _maybePrepareDualDeckCrossfade(target);
          }
          if (_dualDeckOverlapActive) {
            final progress =
                ((posMs - fadeOutStartMs) / effectiveFadeMs).clamp(0.0, 1.0);
            final gains = CrossfadeEngine.computeDualDeckGains(progress);
            final outGain =
                (gains.outgoing * _sleepFadeMultiplier).clamp(0.0, 1.0);
            final inGain =
                (gains.incoming * _sleepFadeMultiplier).clamp(0.0, 1.0);
            _crossfadeMultiplier = gains.outgoing;
            _lastAppliedVolumeMultiplier = outGain;
            unawaited(
              _player.setDualDeckCrossfadeMultipliers(
                outgoingMultiplier: outGain,
                incomingMultiplier: inGain,
              ),
            );
            if (progress >= 1.0 || posMs >= durMs - 60) {
              _stopCrossfadeRampTimer();
              unawaited(_commitDualDeckCrossfade(target));
              return;
            }
            if (!_state.buffering) {
              _crossfadeAnchorPos = pos;
              _crossfadeAnchorAt = DateTime.now();
              _ensureCrossfadeRampTimer();
            } else {
              _stopCrossfadeRampTimer();
            }
            return;
          }
          if (posMs >= fadeOutStartMs &&
              _dualDeckPreparedUid == target.item.uid &&
              _dualDeckPreparedIndex == target.index) {
            final progress =
                ((posMs - fadeOutStartMs) / effectiveFadeMs).clamp(0.0, 1.0);
            final gains = CrossfadeEngine.computeDualDeckGains(progress);
            final outGain =
                (gains.outgoing * _sleepFadeMultiplier).clamp(0.0, 1.0);
            final inGain =
                (gains.incoming * _sleepFadeMultiplier).clamp(0.0, 1.0);
            _dualDeckOverlapActive = true;
            _crossfadeMultiplier = gains.outgoing;
            _lastAppliedVolumeMultiplier = outGain;
            _crossfadeAnchorPos = pos;
            _crossfadeAnchorAt = DateTime.now();
            _ensureCrossfadeRampTimer();
            final overlapGen = _dualDeckGen;
            unawaited(() async {
              final started = await _player.startCrossfadeOverlap(
                outgoingMultiplier: outGain,
                incomingMultiplier: inGain,
              );
              if (!started && !_disposed && overlapGen == _dualDeckGen) {
                _dualDeckOverlapActive = false;
                _dualDeckPreparedUid = null;
                _dualDeckPreparedIndex = -1;
                _dualDeckFailedUid = target.item.uid;
                _updateCrossfadeForPosition(_state.position);
              }
            }());
            return;
          }
          if (!_crossfadeEngine.isFadingIn || posMs >= effectiveFadeMs) {
            _stopCrossfadeRampTimer();
            return;
          }
        }
      }
    }
    final mult = _crossfadeEngine.computeMultiplier(
      position: pos,
      duration: _state.duration,
      allowFadeOut: _hasNextTrackForCrossfade(),
    );
    _applyCrossfadeMultiplier(mult);
    if ((_crossfadeEngine.isFadingIn || _crossfadeEngine.isFadingOut) &&
        _state.playing &&
        !_state.buffering &&
        !_isCasting) {
      _crossfadeAnchorPos = pos;
      _crossfadeAnchorAt = DateTime.now();
      _ensureCrossfadeRampTimer();
    } else {
      _stopCrossfadeRampTimer();
    }
  }

  void _syncStallWatchdog() {
    if (_disposed || _isCasting || !_state.playing || !_state.buffering) {
      _cancelStallWatchdog();
      return;
    }
    if (_stallWatchdogTimer != null) return;
    _stallLastPos = _state.position;
    _stallWatchdogTimer = Timer(stallWatchdogTimeout, _onStallWatchdogFired);
  }

  void _cancelStallWatchdog() {
    _stallWatchdogTimer?.cancel();
    _stallWatchdogTimer = null;
  }

  void _onStallWatchdogFired() {
    _stallWatchdogTimer = null;
    if (_disposed || _isCasting || !_state.playing || !_state.buffering) {
      return;
    }
    if (_state.position != _stallLastPos) {
      _syncStallWatchdog();
      return;
    }
    if (_canApplyAdaptiveQuality()) {
      final transition = _adaptiveQuality.recordStall(
        stallDuration: stallWatchdogTimeout,
      );
      if (transition.changed) {
        _logger?.warn(
          '[adaptive-quality] Stall watchdog triggered downgrade '
          '${transition.previousPreset.id} -> ${transition.nextPreset.id}',
        );
        unawaited(applyPlaybackPreferences(qualityChanged: true));
        return;
      }
    }
    if (_retryCount >= _maxRetries) {
      unawaited(_handlePlaybackError('Stream stalled while buffering'));
      return;
    }
    final stallPos = _state.position;
    _logger?.warn(
      '[player] Buffering stall detected at ${_formatDuration(stallPos)} '
      '(track=${_state.currentTrack?.id ?? 'none'}, '
      'retry=$_retryCount/$_maxRetries)',
    );
    if (_isCurrentTrackTranscoded() && _canUseTranscodeOffset()) {
      _retryCount += 1;
      _retryTrackUid = _state.queue.currentItem?.uid;
      _emit(_state.copyWith(retryAttempt: _retryCount));
      unawaited(_handleSeekBeforeOffset(stallPos));
    } else {
      unawaited(_handlePlaybackError('Stream stalled while buffering'));
    }
  }

  /// Ensures an auto-started listening session exists when local playback is
  /// already active (e.g. after Android Doze reaped a solo session, when
  /// server capabilities finish probing on startup, or when opening the
  /// Listening Sessions sheet).
  Future<void> ensureAutoSessionForLocalPlayback({
    bool requirePlaying = true,
  }) async {
    final sess = _sharedSession;
    if (_disposed ||
        sess == null ||
        sess.state.isInSession ||
        _applyingSharedSession ||
        _isRemoteSessionControlling ||
        _isCasting) {
      return;
    }
    if (!_state.hasTrack || _state.queue.items.isEmpty) return;
    if (requirePlaying && !_state.playing) return;
    await sess.ensureAutoSessionStarted(
      queue: [for (final item in _state.queue.items) item.track],
      currentIndex: _state.queue.currentIndex,
      playing: _state.playing,
      position: _state.position,
      shuffle: _state.queue.shuffled,
      repeatMode: _repeatModeToWire(_state.queue.repeatMode),
      volume: _state.volume,
    );
  }

  void _syncLocalPlayStartToSession(
    QueueState queue, {
    required bool playing,
    required Duration position,
  }) {
    final sess = _sharedSession;
    if (sess == null ||
        _applyingSharedSession ||
        _isCasting ||
        _isRemoteSessionControlling) {
      return;
    }
    if (queue.items.isEmpty) return;
    if (sess.state.isInSession) {
      _lastSentSessionPlaying = playing;
      unawaited(
        sess.sendCommand(
          'setQueue',
          trackIds: [for (final item in queue.items) item.track.id],
          currentIndex: queue.currentIndex,
          playing: playing,
          positionMs: position.inMilliseconds,
        ),
      );
    } else {
      unawaited(() async {
        await sess.ensureAutoSessionStarted(
          queue: [for (final item in queue.items) item.track],
          currentIndex: queue.currentIndex,
          playing: playing,
          position: position,
          shuffle: queue.shuffled,
          repeatMode: _repeatModeToWire(queue.repeatMode),
          volume: _state.volume,
        );
        if (_disposed || _applyingSharedSession || _isRemoteSessionControlling) {
          return;
        }
        final created = sess.state.session;
        if (created != null &&
            created.playing &&
            _userPausedDuringSessionStart &&
            !_state.playing) {
          _userPausedDuringSessionStart = false;
          _lastLocalSessionPlaying = false;
          _lastLocalSessionPlayingAt = DateTime.now();
          _lastSentSessionPlaying = false;
          await sess.sendCommand('pause');
        } else if (created != null) {
          _lastSentSessionPlaying = created.playing;
        }
      }());
    }
  }

  void _syncRemoteSessionPosTimer({required bool playing}) {
    _remoteSessionPosTimer?.cancel();
    _remoteSessionPosTimer = null;
    if (!playing || !_isRemoteSessionControlling || _disposed) return;
    _remoteSessionPosTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) {
        if (_disposed || !_isRemoteSessionControlling) {
          _remoteSessionPosTimer?.cancel();
          _remoteSessionPosTimer = null;
          return;
        }
        final sess = _sharedSession;
        if (sess == null || sess.state.session?.playing != true) return;
        final live = sess.state.livePosition();
        final dur = _state.duration;
        final Duration clamped;
        if (dur > Duration.zero && live > dur) {
          clamped = _isInPlaceLoopMode
              ? Duration(milliseconds: live.inMilliseconds % dur.inMilliseconds)
              : dur;
        } else {
          clamped = live;
        }
        if ((clamped - _state.position).abs() >= const Duration(milliseconds: 200)) {
          _emit(_state.copyWith(position: clamped));
        }
      },
    );
  }

  void _cancelAutoAdvanceSessionFallback() {
    _autoAdvanceSessionFallbackTimer?.cancel();
    _autoAdvanceSessionFallbackTimer = null;
  }

  void _onInPlaceTrackLooped() {
    final track = _state.currentTrack;
    if (track == null) return;
    final now = DateTime.now();
    final debounced = _lastRepeatOneWrapAt != null &&
        now.difference(_lastRepeatOneWrapAt!) < const Duration(seconds: 2);
    if (debounced) return;
    _lastRepeatOneWrapAt = now;
    _pllWarmupUntil = now.add(const Duration(milliseconds: 800));
    _pllSmoothedDriftMs = null;
    _applyCrossfadeMultiplier(_crossfadeEngine.onTrackAutoAdvanced());
    _scrobbleTracker.startTrack(track.id, _trackDuration(track));
    _logger?.info(
      '[player] In-place track loop (${_formatTrackMeta(track, isCast: _isCasting)}, '
      'repeat=${_state.queue.repeatMode.name})',
    );
    _reportSessionAutoLoopOrAdvance(
      isSameTrackLoop: true,
      targetIndex: _state.queue.currentIndex,
    );
  }

  bool _sessionAlreadyReflectsTransition(
    SharedSession session, {
    required bool isSameTrackLoop,
    required int targetIndex,
  }) {
    final serverNow = _sharedSession!.currentEstimatedServerNowMs();
    final liveMs = session.livePositionMs(serverNow);
    if (isSameTrackLoop) {
      return session.currentIndex == targetIndex &&
          session.positionMs < 4000 &&
          liveMs < 4000 &&
          (serverNow - session.positionUpdatedAtMs).abs() < 4000;
    }
    return session.currentIndex == targetIndex && liveMs < 4000;
  }

  bool _isAutoAdvanceSessionLeader(SharedSession session) {
    final myId = _sharedSession?.state.deviceId ?? '';
    if (myId.isEmpty) return true;
    // In a federated session hosted remotely, let the remote host lead and
    // fall back only if the remote host does not report the transition.
    if (session.isFederated && session.remoteDeviceCount > 0) {
      return false;
    }
    final activeOutputs = session.activeOutputDevices;
    if (activeOutputs.length <= 1) return true;
    final ownerActive = [
      for (final d in activeOutputs)
        if (session.ownerUsername.isNotEmpty &&
            d.username == session.ownerUsername &&
            !d.isGuest)
          d,
    ];
    final candidates = ownerActive.isNotEmpty ? ownerActive : activeOutputs;
    var leaderId = candidates.first.deviceId;
    for (final d in candidates.skip(1)) {
      if (d.deviceId.compareTo(leaderId) < 0) {
        leaderId = d.deviceId;
      }
    }
    return leaderId == myId;
  }

  void _reportSessionAutoLoopOrAdvance({
    required bool isSameTrackLoop,
    required int targetIndex,
  }) {
    if (!_inSharedSession ||
        _applyingSharedSession ||
        _isRemoteSessionControlling ||
        !_canControlSharedPlayback) {
      return;
    }
    final sessCtrl = _sharedSession;
    final session = sessCtrl?.state.session;
    if (sessCtrl == null || session == null) return;
    _cancelAutoAdvanceSessionFallback();
    if (_sessionAlreadyReflectsTransition(
      session,
      isSameTrackLoop: isSameTrackLoop,
      targetIndex: targetIndex,
    )) {
      return;
    }

    void dispatch() {
      if (_disposed ||
          !_inSharedSession ||
          _applyingSharedSession ||
          _isRemoteSessionControlling ||
          !_canControlSharedPlayback) {
        return;
      }
      final liveSession = sessCtrl.state.session;
      if (liveSession == null || liveSession.id != session.id) return;
      if (_sessionAlreadyReflectsTransition(
        liveSession,
        isSameTrackLoop: isSameTrackLoop,
        targetIndex: targetIndex,
      )) {
        return;
      }
      if (isSameTrackLoop) {
        unawaited(sessCtrl.sendCommand('seek', positionMs: 0));
      } else {
        unawaited(sessCtrl.sendCommand('jump', index: targetIndex));
      }
    }

    if (_isAutoAdvanceSessionLeader(session)) {
      dispatch();
    } else {
      // Secondary active output device: give the elected leader a short window
      // to report the transition/loop so devices never race or double-jump.
      final sessionId = session.id;
      final trackId = _state.currentTrack?.id;
      _autoAdvanceSessionFallbackTimer = Timer(
        const Duration(milliseconds: 1200),
        () {
          _autoAdvanceSessionFallbackTimer = null;
          if (_disposed ||
              _sharedSession?.state.session?.id != sessionId ||
              _state.currentTrack?.id != trackId ||
              !_state.playing) {
            return;
          }
          dispatch();
        },
      );
    }
  }

  /// Pure PLL playback-rate calculation for interruption-free multi-device
  /// audio synchronization. Positive [smoothedDriftMs] means the local player
  /// is behind the session clock (speed up slightly); negative means ahead.
  @visibleForTesting
  static double computePllPlaybackRate({
    required double smoothedDriftMs,
    required double currentRate,
  }) {
    final absDrift = smoothedDriftMs.abs();
    final isCurrentlyTrimming = (currentRate - 1.0).abs() >= 0.004;
    if (!isCurrentlyTrimming && absDrift <= 35.0) {
      return 1.0;
    }
    if (isCurrentlyTrimming && absDrift <= 15.0) {
      return 1.0;
    }
    // If sign flipped while trimming, snap cleanly to 1.0 to avoid overshoot.
    if (isCurrentlyTrimming &&
        ((currentRate > 1.0 && smoothedDriftMs < 0) ||
            (currentRate < 1.0 && smoothedDriftMs > 0))) {
      return 1.0;
    }
    final delta = (absDrift / 8000.0).clamp(0.010, 0.050);
    final rawTarget = smoothedDriftMs > 0 ? (1.0 + delta) : (1.0 - delta);
    // Quantize to 0.005 steps so we avoid noisy micro-updates to native engines.
    return (rawTarget * 200.0).round() / 200.0;
  }

  void _resetSharedSessionPll({bool restorePlayerRate = true}) {
    _syncDriftPllTimer?.cancel();
    _syncDriftPllTimer = null;
    _pllSmoothedDriftMs = null;
    if ((_pllAppliedSpeed - 1.0).abs() > 1e-4) {
      _pllAppliedSpeed = 1.0;
      if (restorePlayerRate && !_disposed && !_isCasting) {
        final target = _shouldLockPlaybackSpeed ? 1.0 : _userPlaybackSpeed;
        unawaited(_player.setPlaybackSpeed(target));
      }
    }
  }

  void _syncSharedSessionPll() {
    final session = _sharedSession?.state.session;
    final active =
        !_disposed &&
        _inSharedSession &&
        !_isRemoteSessionControlling &&
        !_isCasting &&
        _needsMultiDeviceSync(session) &&
        session!.playing &&
        _state.playing &&
        !_state.buffering &&
        _scheduledPlayTimer == null;
    if (!active) {
      _resetSharedSessionPll();
      return;
    }
    _syncDriftPllTimer ??= Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _onSharedSessionPllTick(),
    );
  }

  void _onSharedSessionPllTick() {
    if (_disposed ||
        !_inSharedSession ||
        _applyingSharedSession ||
        _isRemoteSessionControlling ||
        _isCasting ||
        _scheduledPlayTimer != null) {
      _resetSharedSessionPll();
      return;
    }
    final sessCtrl = _sharedSession;
    final session = sessCtrl?.state.session;
    if (sessCtrl == null ||
        session == null ||
        !_needsMultiDeviceSync(session) ||
        !session.playing ||
        !_state.playing ||
        !_player.playing ||
        _state.buffering) {
      _resetSharedSessionPll();
      return;
    }
    if (session.currentTrackId != _state.currentTrack?.id) {
      _resetSharedSessionPll();
      return;
    }
    final now = DateTime.now();
    // Require fresh live position ticks so paused/mocked players never drift-nudge.
    final lastTick = _lastPositionTickAt;
    if (lastTick == null ||
        now.difference(lastTick) > const Duration(milliseconds: 1500)) {
      return;
    }
    final warmupUntil = _pllWarmupUntil;
    if (warmupUntil != null && now.isBefore(warmupUntil)) {
      return;
    }
    final durMs = _state.duration.inMilliseconds;
    if (durMs <= 5000) return;

    final serverNow = sessCtrl.currentEstimatedServerNowMs();
    if (session.startAtMs > 0 && serverNow < session.startAtMs) {
      return;
    }
    final expectedMs = session.livePositionMs(serverNow);
    final localMs = _player.position.inMilliseconds;
    // Stay hands-off near track end so gapless auto-advance / loops run cleanly.
    if (expectedMs < 0 ||
        expectedMs >= durMs - 2500 ||
        localMs >= durMs - 2500) {
      if ((_pllAppliedSpeed - 1.0).abs() > 1e-4) {
        _pllSmoothedDriftMs = null;
        _pllAppliedSpeed = 1.0;
        unawaited(_player.setPlaybackSpeed(1.0));
      }
      return;
    }

    final rawDriftMs = (expectedMs - localMs).toDouble();
    // Ignore extreme un-reconciled jumps (> 10s) so PLL never runs wild if a
    // session snapshot is momentarily stale across a track switch.
    if (rawDriftMs.abs() > 10000) {
      return;
    }
    final prevSmoothed = _pllSmoothedDriftMs;
    final smoothed = prevSmoothed == null
        ? rawDriftMs
        : prevSmoothed * 0.45 + rawDriftMs * 0.55;
    _pllSmoothedDriftMs = smoothed;

    final nextRate = computePllPlaybackRate(
      smoothedDriftMs: smoothed,
      currentRate: _pllAppliedSpeed,
    );
    if ((nextRate - _pllAppliedSpeed).abs() >= 0.004) {
      _pllAppliedSpeed = nextRate;
      unawaited(_player.setPlaybackSpeed(nextRate));
    }
  }

  void _cancelScheduledPlay() {
    _scheduledPlayTimer?.cancel();
    _scheduledPlayTimer = null;
    _scheduledPlayRev = 0;
  }

  void _cancelSharedSessionDriftTimers() {
    _cancelScheduledPlay();
    _cancelAutoAdvanceSessionFallback();
    _resetSharedSessionPll();
  }

  Duration _clampToDuration(Duration raw, Duration trackDuration) {
    if (raw < Duration.zero) return Duration.zero;
    return trackDuration > Duration.zero && raw > trackDuration
        ? trackDuration
        : raw;
  }

  Duration _freshSessionPosition(
    SharedSession session,
    Duration trackDuration,
    int fallbackServerNowMs,
  ) {
    final serverNowMs =
        _sharedSession?.currentEstimatedServerNowMs() ?? fallbackServerNowMs;
    final raw = Duration(milliseconds: session.livePositionMs(serverNowMs));
    return _clampToDuration(raw, trackDuration);
  }

  Future<void> _finishScheduledStart(
    SharedSession session,
    Duration trackDuration,
    int fallbackServerNowMs,
  ) async {
    if (_disposed ||
        !_inSharedSession ||
        _sharedSession?.state.session?.id != session.id ||
        _latestAppliedSessionId != session.id ||
        _latestAppliedSessionRev > session.revision ||
        _sharedSession?.hasNewerPendingRevision(session.id, session.revision) ==
            true) {
      return;
    }

    final serverNow =
        _sharedSession?.currentEstimatedServerNowMs() ?? fallbackServerNowMs;
    final remainingMs = session.startAtMs - serverNow;

    if (remainingMs > 15) {
      _scheduledPlayRev = session.revision;
      _scheduledPlayTimer = Timer(Duration(milliseconds: remainingMs), () {
        _scheduledPlayTimer = null;
        unawaited(_fireScheduledPlay(session));
      });
      return;
    }

    // Pre-roll window already elapsed during priming: fall back cleanly.
    await _playScheduledFallback(session, trackDuration, fallbackServerNowMs);
  }

  Future<void> _fireScheduledPlay(SharedSession session) async {
    if (_disposed ||
        _isCasting ||
        _scheduledPlayRev != session.revision ||
        !_inSharedSession) {
      return;
    }
    final currentSession = _sharedSession?.state.session;
    if (currentSession == null ||
        currentSession.id != session.id ||
        !currentSession.playing ||
        !(_sharedSession?.state.isOutputActive ?? false)) {
      return;
    }
    _scheduledPlayRev = 0;
    _applyingSharedSessionDepth++;
    try {
      await _player.play();
      if (_disposed ||
          !_inSharedSession ||
          _latestAppliedSessionId != session.id ||
          _latestAppliedSessionRev > session.revision) {
        return;
      }
      _pllWarmupUntil = DateTime.now().add(const Duration(milliseconds: 600));
      _pllSmoothedDriftMs = null;
      _syncSharedSessionPll();
      if (kIsWeb && (_sharedSession?.state.shouldShowStatusStrip == true)) {
        _preloadNextWebTrack();
      }
    } finally {
      _applyingSharedSessionDepth--;
    }
  }

  Future<void> _playScheduledFallback(
    SharedSession session,
    Duration trackDuration,
    int fallbackServerNowMs,
  ) async {
    bool isStale() =>
        _disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        !_inSharedSession ||
        _latestAppliedSessionId != session.id ||
        _latestAppliedSessionRev > session.revision ||
        (_sharedSession?.state.session?.id != session.id) ||
        (_sharedSession?.state.session?.playing != true) ||
        (_sharedSession?.hasNewerPendingRevision(
              session.id,
              session.revision,
            ) ==
            true);
    if (isStale()) return;
    final projected = _freshSessionPosition(
      session,
      trackDuration,
      fallbackServerNowMs,
    );
    final drift = (_player.position - projected).abs();
    if (_usesTranscodeOffsetSeeking) {
      if (drift >= const Duration(milliseconds: 3000)) {
        await _handleSeekBeforeOffset(projected, playOverride: false);
        if (isStale()) return;
      }
    } else if (drift > const Duration(milliseconds: 120)) {
      await _player.seek(projected);
      if (isStale()) return;
      _emit(_state.copyWith(position: projected));
    }
    if (isStale()) return;
    await _player.play();
    if (isStale()) return;
    _pllWarmupUntil = DateTime.now().add(const Duration(milliseconds: 600));
    _pllSmoothedDriftMs = null;
    _syncSharedSessionPll();
    if (kIsWeb && (_sharedSession?.state.shouldShowStatusStrip == true)) {
      _preloadNextWebTrack();
    }
  }

  Future<void> _applySharedSessionState(
    SharedSession session,
    List<Track> resolvedTracks, {
    required int estimatedServerNowMs,
    required bool isOutputActive,
    SessionDevice? myDevice,
    SessionDevice? primaryRemoteOutput,
    bool isExplicitSeek = false,
    bool isInitialJoin = false,
  }) async {
    if (_disposed) return;
    final applySeq = ++_applySharedSessionSeq;
    _cancelScheduledPlay();
    _cancelAutoAdvanceSessionFallback();
    _latestAppliedSessionId = session.id;
    _latestAppliedSessionRev = session.revision;
    final sessState = _sharedSession?.state;
    if (sessState != null) {
      _inForeignSharedSession =
          !sessState.isOwner || session.isFederated || sessState.isGuestSession;
    }
    _applyingSharedSessionDepth++;
    bool isStale() =>
        _disposed ||
        !_inSharedSession ||
        _applySharedSessionSeq != applySeq ||
        _latestAppliedSessionId != session.id ||
        _latestAppliedSessionRev > session.revision ||
        (isOutputActive && _isCasting);
    try {
      await _syncSessionPlaybackSpeedLock();
      if (isStale()) return;
      if (session.playing) {
        _userPausedDuringSessionStart = false;
      }
      final serverNow =
          _sharedSession?.currentEstimatedServerNowMs() ?? estimatedServerNowMs;
      final multiDeviceSync = _needsMultiDeviceSync(session);
      final waitMs = session.startAtMs > 0 ? (session.startAtMs - serverNow) : 0;
      final isScheduledStart =
          multiDeviceSync &&
          isOutputActive &&
          session.playing &&
          waitMs > 15 &&
          waitMs <= 5000;
      final repeatMode = _repeatModeFromWire(session.repeatMode);
      final rawPos = Duration(
        milliseconds: session.livePositionMs(serverNow),
      );
      final clampedIdx = resolvedTracks.isEmpty
          ? -1
          : session.currentIndex.clamp(0, resolvedTracks.length - 1);

      if (!isOutputActive) {
        // Remote-control mode: pause local audio and mirror remote state in UI.
        _cancelSharedSessionDriftTimers();
        _localPlayerHasQueue = false;
        _localVolumeBeforeRemote ??= localVolume;
        if (myDevice != null) {
          _lastKnownServerDeviceVolumeSessionId = session.id;
          _lastKnownServerDeviceVolume = myDevice.volume;
        }
        if (_player.playing) {
          if (!_applyingSharedSession) {
            _cancelScheduledPlay();
          }
          await _player.pause();
          if (isStale()) return;
        }
        final nextQueue = resolvedTracks.isEmpty
            ? QueueState(
                shuffled: session.shuffle,
                repeatMode: repeatMode,
              )
            : _queueEngine
                  .replaceQueue(
                    resolvedTracks,
                    startIndex: clampedIdx,
                    shuffle: false,
                    existing: _state.queue,
                  )
                  .copyWith(
                    shuffled: session.shuffle,
                    repeatMode: repeatMode,
                  );
        final curTrack = nextQueue.currentTrack;
        if (curTrack != null && _needsReplayGainFetch(curTrack)) {
          // Pre-fetch ReplayGain while remote-controlling so clicking
          // "Listen on this device" starts immediately with 0ms ReplayGain wait.
          unawaited(_ensureTrackReplayGain(curTrack).catchError((Object _) => curTrack));
        }
        final dur = curTrack == null ? Duration.zero : _trackDuration(curTrack);
        final nextIsInPlaceLoop =
            repeatMode == RepeatMode.one ||
            (repeatMode == RepeatMode.all && nextQueue.items.length == 1);
        final clampedPos = dur > Duration.zero && rawPos > dur
            ? (nextIsInPlaceLoop
                  ? Duration(
                      milliseconds: rawPos.inMilliseconds % dur.inMilliseconds,
                    )
                  : dur)
            : rawPos;
        _emit(
          _state.copyWith(
            queue: nextQueue,
            playing: session.playing,
            buffering: false,
            position: clampedPos,
            duration: dur,
            volume: primaryRemoteOutput?.volume ?? _state.volume,
            clearError: true,
          ),
        );
        _syncRemoteSessionPosTimer(playing: session.playing);
        return;
      }

      // Local output active: stop remote timer, sync OS output, volume, queue, playing, and drift.
      if (_isCasting) {
        return;
      }
      _remoteSessionPosTimer?.cancel();
      _remoteSessionPosTimer = null;

      if (_localVolumeBeforeRemote != null) {
        final restoredLocalVol = _localVolumeBeforeRemote!;
        _localVolumeBeforeRemote = null;
        if ((_state.volume - restoredLocalVol).abs() > 0.001) {
          _emit(_state.copyWith(volume: restoredLocalVol));
        }
        await _player.setVolume(restoredLocalVol);
        if (isStale()) return;
      }

      if (myDevice != null &&
          myDevice.activeOutputId.isNotEmpty &&
          myDevice.activeOutputId != _player.selectedAudioDeviceId) {
        await _player.setAudioDevice(myDevice.activeOutputId);
        if (isStale()) return;
      }
      final isRemoteCommand =
          session.lastCommandDeviceId.isNotEmpty &&
          session.lastCommandDeviceId != _sharedSession?.state.deviceId;
      if (myDevice != null) {
        final sameTrackedSession =
            _lastKnownServerDeviceVolumeSessionId == session.id;
        final prevKnownServerVol = sameTrackedSession
            ? _lastKnownServerDeviceVolume
            : (isInitialJoin ? null : _state.volume);
        final serverVolumeChangedByRemote =
            isRemoteCommand &&
            prevKnownServerVol != null &&
            (myDevice.volume - prevKnownServerVol).abs() > 0.01;
        _lastKnownServerDeviceVolumeSessionId = session.id;
        _lastKnownServerDeviceVolume = myDevice.volume;
        if (serverVolumeChangedByRemote &&
            (myDevice.volume - _state.volume).abs() > 0.01) {
          _emit(_state.copyWith(volume: myDevice.volume));
          await _player.setVolume(myDevice.volume);
          if (isStale()) return;
        }
      }

      if (resolvedTracks.isEmpty) {
        _cancelSharedSessionDriftTimers();
        _localPlayerHasQueue = false;
        ++_queueMutationSeq;
        ++_mixRequestId;
        _pendingHydration = null;
        ++_qualityHandoffGen;
        _queuedReanchorTarget = null;
        _queuedReanchorUid = null;
        _queuedReanchorPlayOverride = null;
        _activeStartOffset = Duration.zero;
        _lastObservedPosition = Duration.zero;
        _autoAdvanceAt = null;
        _lastPreloadedWebUid = null;
        _pendingResumePos = null;
        _offsetSourceUids.clear();
        _cachedAudioUids.clear();
        _cancelAudioPrefetch();
        _resolvedQualityByUid.clear();
        _preResolvedNextUids.clear();
        _cancelStallWatchdog();
        _resetCrossfade();
        await _runSuppressedIndexSync(() => _player.stop());
        if (isStale()) return;
        _emit(
          _state.copyWith(
            queue: QueueState(
              shuffled: session.shuffle,
              repeatMode: repeatMode,
            ),
            playing: false,
            position: Duration.zero,
            buffer: Duration.zero,
            duration: Duration.zero,
            clearEffectiveQuality: true,
          ),
        );
        return;
      }

      final sameTrackOrder =
          _localPlayerHasQueue &&
          _state.queue.items.length == resolvedTracks.length &&
          List.generate(
            resolvedTracks.length,
            (i) =>
                _state.queue.items[i].track.id == resolvedTracks[i].id &&
                _state.queue.items[i].track.title == resolvedTracks[i].title,
          ).every((ok) => ok);

      var reconciledKeepingCurrent = false;
      if (!sameTrackOrder) {
        final keepCurrent =
            _localPlayerHasQueue &&
            _state.currentTrack != null &&
            clampedIdx >= 0 &&
            resolvedTracks[clampedIdx].id == _state.currentTrack!.id;
        if (keepCurrent) {
          var rawQueue = _queueEngine
              .replaceQueue(
                resolvedTracks,
                startIndex: clampedIdx,
                shuffle: false,
                existing: _state.queue,
              )
              .copyWith(shuffled: session.shuffle, repeatMode: repeatMode);
          final existingCurrentItem = _state.queue.currentItem;
          if (existingCurrentItem != null && clampedIdx < rawQueue.items.length) {
            final replacedUid = rawQueue.items[clampedIdx].uid;
            final incomingTrack = rawQueue.items[clampedIdx].track;
            final mergedTrack =
                !incomingTrack.replayGain.hasAny &&
                    existingCurrentItem.track.replayGain.hasAny
                ? existingCurrentItem.track
                : incomingTrack;
            final preservedItem = QueueItem(
              uid: existingCurrentItem.uid,
              track: mergedTrack,
            );
            rawQueue = rawQueue.copyWith(
              items: List<QueueItem>.unmodifiable([
                for (var i = 0; i < rawQueue.items.length; i++)
                  i == clampedIdx ? preservedItem : rawQueue.items[i],
              ]),
              originalItems: List<QueueItem>.unmodifiable([
                for (final item in rawQueue.originalItems)
                  item.uid == replacedUid ? preservedItem : item,
              ]),
            );
          }
          PlaybackTrackSource? activeOverride;
          final activeItem = rawQueue.currentItem;
          if (activeItem != null) {
            final prevQuality = _resolvedQualityByUid[activeItem.uid];
            activeOverride = _buildSource(
              activeItem,
              timeOffsetSeconds: _activeStartOffset.inSeconds > 0
                  ? _activeStartOffset.inSeconds
                  : null,
            );
            if (prevQuality != null) {
              _resolvedQualityByUid[activeItem.uid] = prevQuality;
            }
          }
          final built = _buildSourcesForQueue(
            rawQueue,
            overrideIndex: activeOverride != null ? rawQueue.currentIndex : null,
            overrideSource: activeOverride,
          );
          if (built.sources.isEmpty) return;
          final nextQueue = built.queue;
          ++_queueMutationSeq;
          _pendingHydration = null;
          _emit(
            _state.copyWith(
              queue: nextQueue,
              clearError: true,
            ),
          );
          await _runSuppressedIndexSync(
            () => _player.reconcileQueueKeepingCurrent(
              built.sources,
              nextQueue.currentIndex,
            ),
          );
          if (isStale()) return;
          _recordPlaylistOffsetSources(built.sources);
          await _player.setRepeatMode(repeatMode);
          if (isStale()) return;
          await _syncReplayGain(nextQueue);
          if (isStale()) return;
          _syncDualDeckAfterQueueMutation();
          reconciledKeepingCurrent = true;
        } else {
          ++_mixRequestId;
          ++_qualityHandoffGen;
          _queuedReanchorTarget = null;
          _queuedReanchorUid = null;
          _queuedReanchorPlayOverride = null;
          _pendingResumePos = null;
          var rawQueue = _queueEngine
              .replaceQueue(
                [for (final t in resolvedTracks) _applyCachedReplayGainSync(t)],
                startIndex: clampedIdx,
                shuffle: false,
                existing: _state.queue,
              )
              .copyWith(shuffled: session.shuffle, repeatMode: repeatMode);
          var rawCurItem = rawQueue.currentItem;
          if (session.playing &&
              !isScheduledStart &&
              rawCurItem != null &&
              _needsReplayGainFetch(rawCurItem.track)) {
            final enriched = await _ensureTrackReplayGain(rawCurItem.track);
            if (isStale()) return;
            if (enriched.replayGain.hasAny) {
              rawQueue = _replaceTrackInQueuePreservingUid(
                rawQueue,
                rawQueue.currentIndex,
                enriched,
              );
              rawCurItem = rawQueue.currentItem;
            }
          }
          final rawDur = rawCurItem == null
              ? Duration.zero
              : _trackDuration(rawCurItem.track);
          final startTargetPos = isScheduledStart
              ? _clampToDuration(
                  Duration(milliseconds: session.positionMs),
                  rawDur,
                )
              : _freshSessionPosition(session, rawDur, estimatedServerNowMs);
          PlaybackTrackSource? activeOverride;
          if (rawCurItem != null &&
              startTargetPos.inSeconds > 0 &&
              _canUseTranscodeOffset()) {
            activeOverride = _buildSource(
              rawCurItem,
              timeOffsetSeconds: startTargetPos.inSeconds,
            );
          }
          final built = _buildSourcesForQueue(
            rawQueue,
            overrideIndex: activeOverride != null ? rawQueue.currentIndex : null,
            overrideSource: activeOverride,
          );
          if (built.sources.isEmpty) return;
          final nextQueue = built.queue;
          final curItem = nextQueue.currentItem;
          final dur = curItem == null ? Duration.zero : _trackDuration(curItem.track);
          final activeSource =
              nextQueue.currentIndex >= 0 &&
                  nextQueue.currentIndex < built.sources.length
              ? built.sources[nextQueue.currentIndex]
              : null;
          final isAlignedTranscode =
              activeSource != null && activeSource.startOffset > Duration.zero;
          final initialPos = isAlignedTranscode
              ? activeSource.startOffset
              : _freshSessionPosition(
                  session,
                  dur,
                  estimatedServerNowMs,
                );
          _activeStartOffset = activeSource?.startOffset ?? Duration.zero;
          _lastObservedPosition = initialPos;
          if (curItem != null) {
            _scrobbleTracker.startTrack(curItem.track.id, dur);
          }
          _emit(
            _state.copyWith(
              queue: nextQueue,
              playing: isScheduledStart ? false : session.playing,
              position: initialPos,
              duration: dur,
              effectiveQuality: curItem == null
                  ? null
                  : _resolvedQualityByUid[curItem.uid],
              clearError: true,
            ),
          );
          await _applyEngineSettings();
          if (isStale()) return;
          final openInitialPos = isAlignedTranscode
              ? Duration.zero
              : (isScheduledStart
                    ? _clampToDuration(
                        Duration(milliseconds: session.positionMs),
                        dur,
                      )
                    : _freshSessionPosition(
                        session,
                        dur,
                        estimatedServerNowMs,
                      ));
          final useFastSessionStart =
              !isScheduledStart &&
              session.playing &&
              built.sources.length > 4 &&
              activeSource != null;
          if (useFastSessionStart) {
            final myMutationSeq = ++_queueMutationSeq;
            await _syncReplayGainForOpen(nextQueue);
            if (isStale()) return;
            await _runSuppressedIndexSync(() async {
              await _player.openPlaylist(
                [activeSource],
                initialIndex: 0,
                initialPosition: openInitialPos,
                play: true,
              );
              if (isStale()) return;
              _recordSingleOffsetSource(activeSource);
              _localPlayerHasQueue = true;
              await _player.setRepeatMode(repeatMode);
              if (isStale()) return;
              final freshPos = _freshSessionPosition(
                session,
                dur,
                estimatedServerNowMs,
              );
              if (!isAlignedTranscode && freshPos > Duration.zero) {
                if (_player.isStreamSeekable) {
                  _pendingResumePos = null;
                  if ((_player.position - freshPos).abs() >
                      const Duration(milliseconds: 250)) {
                    await _player.seek(freshPos);
                  }
                } else {
                  _pendingResumePos = freshPos;
                }
              }
            });
            if (isStale()) return;
            _pllWarmupUntil =
                DateTime.now().add(const Duration(milliseconds: 800));
            _pllSmoothedDriftMs = null;
            _syncSharedSessionPll();
            _startBackgroundQueueHydration(
              queue: nextQueue,
              targetIndex: nextQueue.currentIndex,
              mutationSeq: myMutationSeq,
            );
            if (kIsWeb &&
                (_sharedSession?.state.shouldShowStatusStrip == true)) {
              _preloadNextWebTrack();
            }
            return;
          }
          ++_queueMutationSeq;
          _pendingHydration = null;
          await _syncReplayGainForOpen(nextQueue);
          if (isStale()) return;
          await _runSuppressedIndexSync(() async {
            await _player.openPlaylist(
              built.sources,
              initialIndex: nextQueue.currentIndex,
              initialPosition: openInitialPos,
              play: !isScheduledStart && session.playing,
            );
            if (isStale()) return;
            _recordPlaylistOffsetSources(built.sources);
            _localPlayerHasQueue = true;
            await _player.setRepeatMode(repeatMode);
            if (isStale()) return;
            if (isScheduledStart) {
              if (!isAlignedTranscode) {
                final targetPos = _clampToDuration(
                  Duration(milliseconds: session.positionMs),
                  dur,
                );
                if ((_player.position - targetPos).abs() >
                        const Duration(milliseconds: 20) ||
                    (targetPos > Duration.zero &&
                        _player.position == Duration.zero)) {
                  await _player.seek(targetPos);
                }
              }
            } else {
              if (!isAlignedTranscode) {
                final freshPos = _freshSessionPosition(
                  session,
                  dur,
                  estimatedServerNowMs,
                );
                if (freshPos > Duration.zero &&
                    (_player.position - freshPos).abs() >
                        const Duration(milliseconds: 250)) {
                  await _player.seek(freshPos);
                }
              }
            }
          });
          if (isStale()) return;
          if (isScheduledStart) {
            await _finishScheduledStart(session, dur, estimatedServerNowMs);
            return;
          }
          _pllWarmupUntil =
              DateTime.now().add(const Duration(milliseconds: 800));
          _pllSmoothedDriftMs = null;
          _syncSharedSessionPll();
          if (kIsWeb &&
              session.playing &&
              (_sharedSession?.state.shouldShowStatusStrip == true)) {
            _preloadNextWebTrack();
          }
          return;
        }
      }

      // Same track order (or reconciled keeping current): reconcile repeat/shuffle, index, play/pause, and drift.
      var nextQueue = _state.queue;
      if (nextQueue.shuffled != session.shuffle ||
          nextQueue.repeatMode != repeatMode) {
        final repeatChanged = nextQueue.repeatMode != repeatMode;
        if (repeatChanged) {
          await _player.setRepeatMode(repeatMode);
          if (isStale()) return;
        }
        nextQueue = nextQueue.copyWith(
          shuffled: session.shuffle,
          repeatMode: repeatMode,
        );
        _emit(_state.copyWith(queue: nextQueue));
        if (repeatChanged) {
          _syncDualDeckAfterQueueMutation();
        }
      }

      final trackChanged =
          !reconciledKeepingCurrent && clampedIdx != nextQueue.currentIndex;
      if (trackChanged) {
        await _awaitPendingHydration();
        if (isStale()) return;
        nextQueue = _state.queue;
        if (nextQueue.items.isEmpty) return;
        final validIdx = clampedIdx.clamp(0, nextQueue.items.length - 1);
        final prevUid = nextQueue.currentItem?.uid;
        ++_qualityHandoffGen;
        _queuedReanchorTarget = null;
        _queuedReanchorUid = null;
        _queuedReanchorPlayOverride = null;
        _activeStartOffset = Duration.zero;
        _lastObservedPosition = Duration.zero;
        _pendingResumePos = null;
        nextQueue = nextQueue.copyWith(currentIndex: validIdx);
        var curItem = nextQueue.currentItem;
        if (curItem != null) {
          final cachedTrack = _applyCachedReplayGainSync(curItem.track);
          if (!identical(cachedTrack, curItem.track)) {
            nextQueue = _replaceTrackInQueuePreservingUid(
              nextQueue,
              validIdx,
              cachedTrack,
            );
            curItem = nextQueue.currentItem;
            await _player.updateTrackMetadata(validIdx, cachedTrack);
            if (isStale()) return;
          } else if (session.playing && _needsReplayGainFetch(curItem.track)) {
            final enriched = await _ensureTrackReplayGain(curItem.track);
            if (isStale()) return;
            if (enriched.replayGain.hasAny) {
              nextQueue = _replaceTrackInQueuePreservingUid(
                nextQueue,
                validIdx,
                enriched,
              );
              curItem = nextQueue.currentItem;
              await _player.updateTrackMetadata(validIdx, enriched);
              if (isStale()) return;
            }
          }
        }
        final dur = curItem == null ? Duration.zero : _trackDuration(curItem.track);
        if (curItem != null) {
          _scrobbleTracker.startTrack(curItem.track.id, dur);
        }
        final initialPos = _freshSessionPosition(
          session,
          dur,
          estimatedServerNowMs,
        );
        _emit(
          _state.copyWith(
            queue: nextQueue,
            position: initialPos,
            duration: dur,
            effectiveQuality: curItem == null
                ? null
                : _resolvedQualityByUid[curItem.uid],
          ),
        );
        await _syncReplayGain(nextQueue);
        if (isStale()) return;
        await _runSuppressedIndexSync(() async {
          if (isScheduledStart && _player.playing) {
            await _player.pause();
            if (isStale()) return;
          }
          if (curItem != null && _offsetSourceUids.contains(curItem.uid)) {
            final cleanSource = _buildSource(curItem);
            if (cleanSource != null) {
              await _player.replaceSourceAt(validIdx, cleanSource);
              if (isStale()) return;
              _recordSingleOffsetSource(cleanSource);
            }
          }
          await _player.jumpToIndex(validIdx, play: false);
          if (isStale()) return;
          if (prevUid != null &&
              prevUid != curItem?.uid &&
              _offsetSourceUids.contains(prevUid)) {
            final prevIdx = nextQueue.items.indexWhere((i) => i.uid == prevUid);
            if (prevIdx >= 0 && prevIdx != validIdx) {
              final cleanPrev = _buildSource(nextQueue.items[prevIdx]);
              if (cleanPrev != null) {
                await _player.replaceSourceAt(prevIdx, cleanPrev);
                if (isStale()) return;
                _recordSingleOffsetSource(cleanPrev);
              }
            } else if (prevIdx < 0) {
              _offsetSourceUids.remove(prevUid);
            }
          }
          if (!isScheduledStart) {
            final freshPos = _freshSessionPosition(
              session,
              dur,
              estimatedServerNowMs,
            );
            if (freshPos > Duration.zero) {
              if (_isCurrentTrackTranscoded() && _canUseTranscodeOffset()) {
                if (freshPos.inSeconds > 0) {
                  await _handleSeekBeforeOffset(freshPos, playOverride: false);
                }
              } else {
                await _player.seek(freshPos);
                if (isStale()) return;
                _lastObservedPosition = freshPos;
              }
            } else if (_player.position > Duration.zero) {
              await _player.seek(Duration.zero);
              if (isStale()) return;
              _lastObservedPosition = Duration.zero;
            }
          }
        });
        if (isStale()) return;
      }

      final curTrack = nextQueue.currentTrack;
      final dur = curTrack == null ? Duration.zero : _trackDuration(curTrack);
      // Never pause+wait a client that is already playing the same track;
      // if already playing the same track in a multi-device session, let the
      // drift check below catch up via seek only when drift exceeds threshold.
      final shouldWaitForScheduledStart =
          isScheduledStart && (trackChanged || !_player.playing);
      if (shouldWaitForScheduledStart) {
        if (_player.playing) {
          await _player.pause();
          if (isStale()) return;
        }
        final scheduledTargetPos = _clampToDuration(
          Duration(milliseconds: session.positionMs),
          dur,
        );
        final drift = (_player.position - scheduledTargetPos).abs();
        if (_usesTranscodeOffsetSeeking) {
          if (drift >= const Duration(milliseconds: 3000)) {
            await _handleSeekBeforeOffset(
              scheduledTargetPos,
              playOverride: false,
            );
            if (isStale()) return;
          }
        } else if (drift > const Duration(milliseconds: 20)) {
          await _player.seek(scheduledTargetPos);
          if (isStale()) return;
          _emit(_state.copyWith(position: scheduledTargetPos));
        }
        await _finishScheduledStart(session, dur, estimatedServerNowMs);
        return;
      }

      final clampedPos = _freshSessionPosition(
        session,
        dur,
        estimatedServerNowMs,
      );
      final usesTranscodeOffset = _usesTranscodeOffsetSeeking;

      if (session.playing && !_player.playing) {
        final effectiveStartPos = _isAtOrPastTrackEnd(clampedPos, dur)
            ? Duration.zero
            : clampedPos;
        final drift = (_player.position - effectiveStartPos).abs();
        if (usesTranscodeOffset) {
          if (drift >= const Duration(milliseconds: 3000)) {
            await _handleSeekBeforeOffset(
              effectiveStartPos,
              playOverride: false,
            );
            if (isStale()) return;
          }
        } else if (drift > const Duration(milliseconds: 120)) {
          await _player.seek(effectiveStartPos);
          if (isStale()) return;
          _emit(_state.copyWith(position: effectiveStartPos));
        }
        await _player.play();
        if (isStale()) return;
      } else if (!session.playing && _player.playing) {
        if (!_applyingSharedSession) {
          _cancelScheduledPlay();
        }
        await _player.pause();
        if (isStale()) return;
        final drift = (_player.position - clampedPos).abs();
        if (usesTranscodeOffset) {
          if (drift >= const Duration(milliseconds: 3000)) {
            await _handleSeekBeforeOffset(clampedPos, playOverride: false);
            if (isStale()) return;
          }
        } else if (drift > const Duration(milliseconds: 250)) {
          await _player.seek(clampedPos);
          if (isStale()) return;
          _emit(_state.copyWith(position: clampedPos));
        }
      } else if (!session.playing && !_player.playing) {
        final drift = (_player.position - clampedPos).abs();
        if (usesTranscodeOffset) {
          if (drift >= const Duration(milliseconds: 3000)) {
            await _handleSeekBeforeOffset(clampedPos, playOverride: false);
            if (isStale()) return;
          }
        } else if (drift > const Duration(milliseconds: 250)) {
          await _player.seek(clampedPos);
          if (isStale()) return;
          _emit(_state.copyWith(position: clampedPos));
        }
      } else if (session.playing &&
          _player.playing &&
          (isExplicitSeek || isInitialJoin)) {
        // Only reposition an actively playing client on the same track when
        // a user explicitly moved the playhead, on same-track loop restart,
        // or on initial session join.
        final driftMs =
            (_player.position.inMilliseconds - clampedPos.inMilliseconds).abs();
        if (usesTranscodeOffset) {
          if (driftMs >= 1000) {
            if (_isInPlaceLoopMode && clampedPos < const Duration(seconds: 2)) {
              _lastRepeatOneWrapAt = DateTime.now();
            }
            _lastObservedPosition = clampedPos;
            _pllWarmupUntil =
                DateTime.now().add(const Duration(milliseconds: 600));
            _pllSmoothedDriftMs = null;
            await _handleSeekBeforeOffset(clampedPos);
            if (isStale()) return;
          }
        } else if (driftMs > 120) {
          if (_isInPlaceLoopMode && clampedPos < const Duration(seconds: 2)) {
            _lastRepeatOneWrapAt = DateTime.now();
          }
          _lastObservedPosition = clampedPos;
          _pllWarmupUntil =
              DateTime.now().add(const Duration(milliseconds: 600));
          _pllSmoothedDriftMs = null;
          await _player.seek(clampedPos);
          if (isStale()) return;
          _emit(_state.copyWith(position: clampedPos));
        }
      }
      _syncSharedSessionPll();
      if (kIsWeb &&
          session.playing &&
          (_sharedSession?.state.shouldShowStatusStrip == true)) {
        _preloadNextWebTrack();
      }
    } finally {
      _applyingSharedSessionDepth--;
    }
  }

  Future<bool> _ensureLocalPlayerLoadedFromState({
    required bool play,
    Duration? overridePosition,
  }) async {
    final epoch = _serverEpoch;
    var queue = _state.queue;
    if (_disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        queue.items.isEmpty) {
      return false;
    }
    final seq = ++_queueMutationSeq;
    var curItem = queue.currentItem;
    if (curItem != null && !_isCasting) {
      var track = _applyCachedReplayGainSync(curItem.track);
      if (play && _needsReplayGainFetch(track)) {
        track = await _ensureTrackReplayGain(track);
        if (_disposed ||
            _isCasting ||
            _isRemoteSessionControlling ||
            _serverEpoch != epoch ||
            _queueMutationSeq != seq ||
            (!_applyingSharedSession && _userPausedDuringSessionStart)) {
          return false;
        }
      }
      if (!identical(track, curItem.track) && track.replayGain.hasAny) {
        queue = _replaceTrackInQueuePreservingUid(
          queue,
          queue.currentIndex,
          track,
        );
        curItem = queue.currentItem;
      }
    }
    final dur = curItem == null ? Duration.zero : _trackDuration(curItem.track);
    final targetPos = _clampToDuration(overridePosition ?? _state.position, dur);
    PlaybackTrackSource? activeOverride;
    if (curItem != null &&
        targetPos.inSeconds > 0 &&
        _canUseTranscodeOffset()) {
      activeOverride = _buildSource(
        curItem,
        timeOffsetSeconds: targetPos.inSeconds,
      );
    }
    final built = _buildSourcesForQueue(
      queue,
      overrideIndex: activeOverride != null ? queue.currentIndex : null,
      overrideSource: activeOverride,
    );
    if (built.sources.isEmpty) return false;
    final nextQueue = built.queue;
    final activeSource =
        nextQueue.currentIndex >= 0 &&
            nextQueue.currentIndex < built.sources.length
        ? built.sources[nextQueue.currentIndex]
        : null;
    final isAlignedTranscode =
        activeSource != null && activeSource.startOffset > Duration.zero;
    _activeStartOffset = activeSource?.startOffset ?? Duration.zero;
    _lastObservedPosition = targetPos;
    _emit(
      _state.copyWith(
        queue: nextQueue,
        position: targetPos,
        duration: dur,
        effectiveQuality: curItem == null
            ? null
            : _resolvedQualityByUid[curItem.uid],
        clearError: true,
      ),
    );
    await _applyEngineSettings();
    if (_disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        _serverEpoch != epoch ||
        _queueMutationSeq != seq) {
      return false;
    }
    var aborted = false;
    await _runSuppressedIndexSync(() async {
      await _player.openPlaylist(
        built.sources,
        initialIndex: nextQueue.currentIndex,
        initialPosition: isAlignedTranscode ? Duration.zero : targetPos,
        play: false,
      );
      if (_disposed ||
          _isCasting ||
          _isRemoteSessionControlling ||
          _serverEpoch != epoch ||
          _queueMutationSeq != seq) {
        aborted = true;
        return;
      }
      _recordPlaylistOffsetSources(built.sources);
      _localPlayerHasQueue = true;
      await _player.setRepeatMode(nextQueue.repeatMode);
      if (_disposed ||
          _isCasting ||
          _isRemoteSessionControlling ||
          _serverEpoch != epoch ||
          _queueMutationSeq != seq) {
        aborted = true;
        return;
      }
      if (!isAlignedTranscode && targetPos > Duration.zero) {
        if (_player.isStreamSeekable) {
          _pendingResumePos = null;
          if ((_player.position - targetPos).abs() >
              const Duration(milliseconds: 250)) {
            await _player.seek(targetPos);
          }
        } else {
          _pendingResumePos = targetPos;
        }
      } else {
        _pendingResumePos = null;
      }
      if (_disposed ||
          _isCasting ||
          _isRemoteSessionControlling ||
          _serverEpoch != epoch ||
          _queueMutationSeq != seq) {
        aborted = true;
        return;
      }
      if (play) {
        if (!_applyingSharedSession && _userPausedDuringSessionStart) {
          aborted = true;
          return;
        }
        await _player.play();
      }
    });
    if (aborted ||
        _disposed ||
        _isCasting ||
        _isRemoteSessionControlling ||
        _serverEpoch != epoch ||
        _queueMutationSeq != seq) {
      return false;
    }
    await _syncReplayGain(nextQueue);
    return !_disposed &&
        !_isCasting &&
        !_isRemoteSessionControlling &&
        _serverEpoch == epoch &&
        _queueMutationSeq == seq;
  }

  void _onSharedSessionLeft() {
    _remoteSessionPosTimer?.cancel();
    _remoteSessionPosTimer = null;
    _cancelSharedSessionDriftTimers();
    _lastLocalSessionPlaying = null;
    _lastLocalSessionPlayingAt = null;
    _lastSentSessionPlaying = null;
    _userPausedDuringSessionStart = false;
    final wasForeign = _inForeignSharedSession;
    _inForeignSharedSession = false;
    final restoredLocalVol = _localVolumeBeforeRemote;
    _localVolumeBeforeRemote = null;
    _lastKnownServerDeviceVolume = null;
    _lastKnownServerDeviceVolumeSessionId = null;
    if (_disposed) return;
    if (wasForeign) {
      ++_queueMutationSeq;
      ++_mixRequestId;
      _pendingHydration = null;
      ++_qualityHandoffGen;
      _queuedReanchorTarget = null;
      _queuedReanchorUid = null;
      _queuedReanchorPlayOverride = null;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      _autoAdvanceAt = null;
      _lastPreloadedWebUid = null;
      _pendingResumePos = null;
      _cancelStallWatchdog();
      _resetCrossfade();
      _queueSyncTimer?.cancel();
      _queueSyncTimer = null;
      _queueDirtyForServerSync = false;
      _resolvedQualityByUid.clear();
      _preResolvedNextUids.clear();
      _offsetSourceUids.clear();
      _localPlayerHasQueue = false;
      unawaited(_player.stop());
      _emit(
        _state.copyWith(
          queue: const QueueState(),
          playing: false,
          buffering: false,
          buildingMix: false,
          position: Duration.zero,
          buffer: Duration.zero,
          duration: Duration.zero,
          volume: (!_isCasting ? restoredLocalVol : null) ?? _state.volume,
          clearEffectiveQuality: true,
        ),
      );
    } else if (!_isCasting &&
        ((!_player.playing && _state.playing) || restoredLocalVol != null)) {
      _emit(
        _state.copyWith(
          playing: !_player.playing && _state.playing ? false : _state.playing,
          volume: restoredLocalVol ?? _state.volume,
        ),
      );
    }
    unawaited(_syncSessionPlaybackSpeedLock());
  }

  Future<void> dispose() async {
    _disposed = true;
    ++_qualityHandoffGen;
    _visualizerReleaseTimer?.cancel();
    _visualizerReleaseTimer = null;
    _remoteSessionPosTimer?.cancel();
    _remoteSessionPosTimer = null;
    _cancelSharedSessionDriftTimers();
    await _sharedSessionSub?.cancel();
    _sharedSessionSub = null;
    _sharedSession?.unbindPlaybackBridge();
    _sharedSession = null;
    if (kIsWeb) {
      clearWebAudioPreload();
    }
    _sleepTimer.dispose();
    _stopCrossfadeRampTimer();
    if (_dualDeckHasActivity && _player.supportsDualDeckCrossfade) {
      ++_dualDeckGen;
      unawaited(_player.cancelCrossfadeDeck().catchError((Object _) {}));
    }
    _queueSyncTimer?.cancel();
    _periodicSyncTimer?.cancel();
    _cancelAudioPrefetch();
    _audioCacheKeyByUid.clear();
    _lastProtectedAudioCacheKeys = const <String>{};
    _setProtectedAudioCacheKeys?.call(const <String>{});
    _prefetchedLyricsTrackIds.clear();
    _cancelStallWatchdog();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _queueUndoCtrl.close();
    await _stateCtrl.close();
  }
}
