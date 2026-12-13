import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../cast/cast_bridge.dart';
import '../cast/cast_controller.dart';
import '../logging/app_logger.dart';
import '../mix/mix_engine.dart';
import '../web/web_audio_preload.dart';
import 'playback_quality.dart';
import 'player_service.dart';
import 'queue_engine.dart';
import 'scrobble_tracker.dart';

enum SleepTimerMode { off, timed, endOfTrack }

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
    this.effectiveQuality,
    this.measuredAudioBitrate,
    this.lastError,
    this.retryAttempt = 0,
    this.buildingMix = false,
    this.autoExtendAdded = false,
    this.sleepTimerMode = SleepTimerMode.off,
    this.sleepRemaining,
  });

  final QueueState queue;
  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
  final Duration buffer;
  final double volume;
  final ResolvedQuality? effectiveQuality;
  final double? measuredAudioBitrate;
  final String? lastError;
  final int retryAttempt;
  final bool buildingMix;
  final bool autoExtendAdded;
  final SleepTimerMode sleepTimerMode;
  final Duration? sleepRemaining;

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
    ResolvedQuality? effectiveQuality,
    double? measuredAudioBitrate,
    String? lastError,
    bool clearError = false,
    bool clearEffectiveQuality = false,
    int? retryAttempt,
    bool? buildingMix,
    bool? autoExtendAdded,
    SleepTimerMode? sleepTimerMode,
    Duration? sleepRemaining,
    bool clearSleepRemaining = false,
  }) => PlaybackState(
    queue: queue ?? this.queue,
    playing: playing ?? this.playing,
    buffering: buffering ?? this.buffering,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    buffer: buffer ?? this.buffer,
    volume: volume ?? this.volume,
    effectiveQuality: clearEffectiveQuality
        ? null
        : (effectiveQuality ?? this.effectiveQuality),
    measuredAudioBitrate: measuredAudioBitrate ?? this.measuredAudioBitrate,
    lastError: clearError ? null : (lastError ?? this.lastError),
    retryAttempt: retryAttempt ?? this.retryAttempt,
    buildingMix: buildingMix ?? this.buildingMix,
    autoExtendAdded: autoExtendAdded ?? this.autoExtendAdded,
    sleepTimerMode: sleepTimerMode ?? this.sleepTimerMode,
    sleepRemaining: clearSleepRemaining
        ? null
        : (sleepRemaining ?? this.sleepRemaining),
  );
}

class PlaybackController {
  PlaybackController({
    required this._player,
    required this._getServer,
    required this._getClient,
    required this._getQualityPreset,
    AudioQualityPreset Function()? getMobileQualityPreset,
    required this._getReplayGainMode,
    required this._getGaplessEnabled,
    bool Function()? getAdaptiveQuality,
    NetworkCondition Function()? getNetworkCondition,
    bool Function()? getAutoExtendEnabled,
    bool Function()? getSonicSimilarityEnabled,
    bool Function()? getIndexBasedQueueEnabled,
    bool Function()? getPlaybackReportEnabled,
    bool Function()? getTranscodeOffsetEnabled,
    this._getLocalAudioPath,
    this._getLocalCoverPath,
    this._onLocalTrackPlayed,
    this._getPublicStreamUrl,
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
    this._onStateChanged,
  }) : _getMobileQualityPreset = getMobileQualityPreset ?? _defaultMobileQuality,
       _getAdaptiveQuality = getAdaptiveQuality ?? _defaultFalse,
       _getNetworkCondition = getNetworkCondition ?? _defaultWifi,
       _getAutoExtendEnabled = getAutoExtendEnabled ?? _defaultFalse,
       _getSonicSimilarityEnabled = getSonicSimilarityEnabled ?? _defaultTrue,
       _getIndexBasedQueueEnabled = getIndexBasedQueueEnabled ?? _defaultTrue,
       _getPlaybackReportEnabled = getPlaybackReportEnabled ?? _defaultTrue,
       _getTranscodeOffsetEnabled = getTranscodeOffsetEnabled ?? _defaultTrue,
       _cast = castController,
       _queueEngine = queueEngine ?? QueueEngine(),
       _scrobbleTracker = scrobbleTracker ?? ScrobbleTracker() {
    _bindStreams();
    _player.bindMediaControls(
      onNext: () => next(),
      onPrevious: () => previous(),
      onSeekBeforeOffset: _handleSeekBeforeOffset,
    );
  }

  static bool _defaultFalse() => false;
  static bool _defaultTrue() => true;
  static AudioQualityPreset _defaultMobileQuality() => AudioQualityPreset.opus192;
  static NetworkCondition _defaultWifi() => NetworkCondition.wifi;

  final PlayerService _player;
  final ServerConfig? Function() _getServer;
  final SubsonicClient? Function() _getClient;
  final AudioQualityPreset Function() _getQualityPreset;
  final AudioQualityPreset Function() _getMobileQualityPreset;
  final ReplayGainMode Function() _getReplayGainMode;
  final bool Function() _getGaplessEnabled;
  final bool Function() _getAdaptiveQuality;
  final NetworkCondition Function() _getNetworkCondition;
  final bool Function() _getAutoExtendEnabled;
  final bool Function() _getSonicSimilarityEnabled;
  final bool Function() _getIndexBasedQueueEnabled;
  final bool Function() _getPlaybackReportEnabled;
  final bool Function() _getTranscodeOffsetEnabled;
  final String? Function(String trackId)? _getLocalAudioPath;
  final String? Function(Track track)? _getLocalCoverPath;
  final void Function(String trackId)? _onLocalTrackPlayed;
  final String? Function(Track track)? _getPublicStreamUrl;
  final CastController? _cast;
  final Duration mixTimeout;
  final QueueEngine _queueEngine;
  final ScrobbleTracker _scrobbleTracker;
  final AppLogger? _logger;
  final List<Duration> retryBackoffs;
  final void Function(PlaybackState state)? _onStateChanged;

  PlaybackState _state = const PlaybackState();
  PlaybackState get state => _state;

  final StreamController<PlaybackState> _stateCtrl =
      StreamController<PlaybackState>.broadcast();
  Stream<PlaybackState> get stream => _stateCtrl.stream;

  final List<StreamSubscription<Object?>> _subs = [];
  final Map<String, ResolvedQuality> _resolvedQualityByUid = {};
  final Set<String> _preResolvedNextUids = {};

  bool _suppressNextIndexSync = false;
  bool _recoveringError = false;
  bool _wasCastConnected = false;
  Duration _lastCastPosition = Duration.zero;
  bool _lastCastWasPlaying = false;
  int? _lastCastTrackIndex;
  int _retryCount = 0;
  String? _retryTrackUid;
  bool _disposed = false;
  int _mixRequestId = 0;
  int _qualityHandoffGen = 0;
  Duration _activeStartOffset = Duration.zero;
  Duration _lastObservedPosition = Duration.zero;
  bool _reanchoringSeek = false;
  Duration? _queuedReanchorTarget;
  String? _queuedReanchorUid;
  DateTime? _suppressInterruptedErrorsUntil;
  bool _extendingQueue = false;
  bool _queueDirtyForServerSync = false;
  Duration? _pendingResumePos;
  Timer? _sleepTimer;
  Timer? _queueSyncTimer;
  Timer? _periodicSyncTimer;

  bool get _isCasting => _cast?.state.isConnected == true;

  void _emit(PlaybackState next) {
    if (_disposed) return;
    _state = next;
    if (!_stateCtrl.isClosed) {
      _stateCtrl.add(next);
    }
    _onStateChanged?.call(next);
  }

  void _bindStreams() {
    _subs.add(
      _player.playingStream.listen((playing) {
        if (_isCasting) return;
        _emit(_state.copyWith(playing: playing));
        if (playing) {
          _retryCount = 0;
          _retryTrackUid = null;
          if (_state.retryAttempt != 0) {
            _emit(_state.copyWith(retryAttempt: 0));
          }
          if (_pendingResumePos != null && _state.duration > Duration.zero) {
            final pending = _pendingResumePos!;
            final canApplyNow = _player.isStreamSeekable ||
                (pending.inSeconds > 0 &&
                    _isCurrentTrackTranscoded() &&
                    _canUseTranscodeOffset());
            if (canApplyNow) {
              _pendingResumePos = null;
              final clamped = pending > _state.duration ? _state.duration : pending;
              unawaited(_player.seek(clamped));
            }
          }
          _handleProgressTick(playing: true, position: _state.position);
          _ensurePeriodicQueueSync();
        } else if (_queueDirtyForServerSync || _state.queue.items.isNotEmpty) {
          unawaited(syncQueueToServer());
        }
      }),
    );

    _subs.add(
      _player.bufferingStream.listen((buffering) {
        if (_isCasting) return;
        _emit(_state.copyWith(buffering: buffering));
      }),
    );

    _subs.add(
      _player.durationStream.listen((dur) {
        if (_isCasting) return;
        final trackDur = _state.currentTrack != null
            ? _trackDuration(_state.currentTrack!)
            : Duration.zero;
        final effectiveDur =
            ((_activeStartOffset > Duration.zero || _isCurrentTrackTranscoded()) &&
                    trackDur > Duration.zero)
                ? trackDur
                : (dur > Duration.zero ? dur : trackDur);
        if (effectiveDur > Duration.zero) {
          _scrobbleTracker.updateDuration(effectiveDur);
          final pending = _pendingResumePos;
          if (pending != null) {
            final canApplyNow = _player.isStreamSeekable ||
                (pending.inSeconds > 0 &&
                    _isCurrentTrackTranscoded() &&
                    _canUseTranscodeOffset());
            if (canApplyNow) {
              _pendingResumePos = null;
              final clamped = pending > effectiveDur ? effectiveDur : pending;
              _emit(_state.copyWith(duration: effectiveDur, position: clamped));
              unawaited(() async {
                try {
                  await _player.seek(clamped);
                } catch (_) {}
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
        if (_isCasting || _reanchoringSeek) return;
        _emit(_state.copyWith(buffer: buf));
      }),
    );

    _subs.add(
      _player.positionStream.listen((pos) {
        if (_isCasting || _reanchoringSeek) return;
        final pending = _pendingResumePos;
        if (pending != null && !_state.playing && pos < pending) {
          return;
        }
        final prevPos = _lastObservedPosition;
        _lastObservedPosition = pos;
        if (_state.queue.repeatMode == RepeatMode.one &&
            _activeStartOffset > Duration.zero &&
            _state.playing &&
            _state.duration > _activeStartOffset + const Duration(seconds: 10) &&
            prevPos >= _state.duration - const Duration(seconds: 3) &&
            pos >= _activeStartOffset &&
            pos < _activeStartOffset + const Duration(seconds: 2)) {
          unawaited(_handleSeekBeforeOffset(Duration.zero));
          return;
        }
        _emit(_state.copyWith(position: pos));
        _handleProgressTick(playing: _state.playing, position: pos);
        if (kIsWeb &&
            _state.playing &&
            _state.duration > Duration.zero &&
            (_state.duration - pos).inSeconds <= 12) {
          _preloadNextWebTrack();
        }
        _maybePreResolveNext(pos);
      }),
    );

    _subs.add(
      _player.audioBitrateStream.listen((kbps) {
        _emit(_state.copyWith(measuredAudioBitrate: kbps));
      }),
    );

    _subs.add(
      _player.indexStream.listen((event) {
        if (_suppressNextIndexSync) return;
        _onEngineIndexChanged(event);
      }),
    );

    _subs.add(
      _player.completedStream.listen((completed) {
        if (completed &&
            _state.sleepTimerMode == SleepTimerMode.endOfTrack) {
          unawaited(_triggerEndOfTrackSleep());
          return;
        }
        if (completed &&
            _state.queue.repeatMode == RepeatMode.one &&
            _state.currentTrack != null) {
          _scrobbleTracker.startTrack(
            _state.currentTrack!.id,
            _trackDuration(_state.currentTrack!),
          );
          if (_activeStartOffset > Duration.zero && !_isCasting) {
            unawaited(_handleSeekBeforeOffset(Duration.zero));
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
    if (cast == null || !cast.state.isSupported) return false;
    ++_qualityHandoffGen;
    final resumePos = _state.position;
    final startIdx = _state.queue.currentIndex;
    final wasPlaying = _state.playing;
    await _player.pause();
    final sources = [
      for (final item in _state.queue.items) _buildSource(item),
    ].whereType<PlaybackTrackSource>().toList(growable: false);
    final entries = await cast.buildQueueEntries(
      sources: sources,
      server: _getServer(),
      localRelayBindHost: localRelayBindHost,
    );
    _lastCastPosition = resumePos;
    _lastCastTrackIndex = startIdx >= 0 ? startIdx : 0;
    _lastCastWasPlaying = wasPlaying;
    final ok = await cast.connectAndLoad(
      device,
      entries: entries,
      startIndex: startIdx >= 0 ? startIdx : 0,
      startPosition: resumePos,
      repeatMode: _state.queue.repeatMode,
    );
    if (!ok) {
      return false;
    }
    _wasCastConnected = true;
    _emit(
      _state.copyWith(
        playing: true,
        buffering: false,
        position: resumePos,
        volume: cast.state.remoteVolume,
      ),
    );
    return true;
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
      final resumeIdx = _lastCastTrackIndex ?? _state.queue.currentIndex;
      final resumePos = _lastCastPosition;
      final resumePlay = _lastCastWasPlaying;
      unawaited(_resumeLocalAfterCast(resumeIdx, resumePos, resumePlay));
    }
  }

  Future<void> _resumeLocalAfterCast(
    int trackIndex,
    Duration position,
    bool resumePlay,
  ) async {
    if (_disposed || _state.queue.isEmpty) return;
    final clampedIdx = trackIndex.clamp(0, _state.queue.items.length - 1);
    final nextQueue = _state.queue.copyWith(currentIndex: clampedIdx);
    final item = nextQueue.currentItem;
    _pendingResumePos = position > Duration.zero ? position : null;
    _emit(
      _state.copyWith(
        queue: nextQueue,
        playing: resumePlay,
        position: position,
        duration: item == null ? Duration.zero : _trackDuration(item.track),
      ),
    );
    await _runSuppressedIndexSync(() async {
      await _player.jumpToIndex(clampedIdx);
      if (position > Duration.zero) {
        try {
          await _player.seek(position);
        } catch (_) {}
      }
      if (resumePlay) {
        await _player.play();
      }
    });
  }

  /// Plays a list of tracks replacing the active queue.
  Future<void> playTracks(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
    bool pickRandomStart = false,
  }) async {
    if (tracks.isEmpty) return;
    final nextQueue = _queueEngine.replaceQueue(
      tracks,
      startIndex: startIndex,
      shuffle: shuffle,
      pickRandomStart: pickRandomStart,
      existing: _state.queue,
    );
    _resolvedQualityByUid.clear();
    _preResolvedNextUids.clear();
    ++_qualityHandoffGen;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;

    final sources = [
      for (final item in nextQueue.items) _buildSource(item),
    ].whereType<PlaybackTrackSource>().toList(growable: false);

    if (sources.isEmpty) {
      _emit(
        _state.copyWith(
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
      ),
    );

    if (_isCasting) {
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
      _maybeAutoExtend();
      return;
    }

    await _applyEngineSettings();
    _markQueueDirtyAndScheduleSync();
    await _runSuppressedIndexSync(
      () => _player.openPlaylist(
        sources,
        initialIndex: nextQueue.currentIndex,
        play: true,
      ),
    );
    _maybeAutoExtend();
  }

  Future<void> playTrack(Track track) => playTracks([track]);

  Future<void> togglePlayPause() async {
    if (!_state.hasTrack) return;
    if (_isCasting) {
      if (_state.playing) {
        await _cast!.pause();
      } else {
        await _cast!.play();
      }
      return;
    }
    if (_state.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration position) async {
    if (!_state.hasTrack) return;
    _pendingResumePos = null;
    final clamped = position < Duration.zero
        ? Duration.zero
        : (_state.duration > Duration.zero && position > _state.duration
              ? _state.duration
              : position);
    _scrobbleTracker.onSeek(clamped);
    final activeItem = _state.queue.currentItem;
    final curQuality = activeItem == null
        ? _state.effectiveQuality
        : (_resolvedQualityByUid[activeItem.uid] ?? _state.effectiveQuality);
    final isTranscodedStream = curQuality != null &&
        curQuality.source == PlaybackSource.stream &&
        (curQuality.requestFormat ?? '').isNotEmpty &&
        curQuality.requestFormat != 'raw';
    final needsReanchor = !_isCasting &&
        (_activeStartOffset > Duration.zero ||
            (_canUseTranscodeOffset() &&
                isTranscodedStream &&
                !_player.isStreamSeekable));
    if (_isCasting) {
      _emit(_state.copyWith(position: clamped));
      await _cast!.seek(clamped);
    } else if (needsReanchor) {
      await _handleSeekBeforeOffset(clamped);
    } else {
      _emit(_state.copyWith(position: clamped));
      await _player.seek(clamped);
    }
    _markQueueDirtyAndScheduleSync();
  }

  Future<void> next({bool autoAdvance = false, bool clearError = true}) async {
    final res = _queueEngine.next(_state.queue, autoAdvance: autoAdvance);
    if (res.ended) {
      if (_isCasting) {
        await _cast!.pause();
      } else {
        await _player.pause();
      }
      return;
    }
    if (res.shouldSeekZero) {
      await seek(Duration.zero);
      if (_isCasting) {
        await _cast!.play();
      } else {
        await _player.play();
      }
      return;
    }
    if (res.trackChanged) {
      if (_isCasting) {
        await _cast!.next();
      }
      await _jumpQueueState(res.state, clearError: clearError);
    }
  }

  Future<void> previous() async {
    final res = _queueEngine.previous(_state.queue, _state.position);
    if (res.shouldSeekZero) {
      await seek(Duration.zero);
      return;
    }
    if (res.trackChanged) {
      if (_isCasting) {
        await _cast!.previous();
      }
      await _jumpQueueState(res.state);
    }
  }

  Future<void> jumpToQueueIndex(int index) async {
    final res = _queueEngine.jumpTo(_state.queue, index);
    if (res.shouldSeekZero) {
      await seek(Duration.zero);
      await _player.play();
      return;
    }
    if (res.trackChanged) {
      await _jumpQueueState(res.state);
    }
  }

  /// Adds [tracks] at the end of the queue without interrupting playback.
  Future<void> addToQueue(List<Track> tracks) async {
    final res = _queueEngine.addToQueue(_state.queue, tracks);
    if (res.trackChanged) {
      await playTracks(tracks);
      return;
    }
    final oldLen = _state.queue.items.length;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    for (var i = oldLen; i < res.state.items.length; i++) {
      final src = _buildSource(res.state.items[i]);
      if (src != null) {
        await _player.appendSource(src);
      }
    }
  }

  /// Inserts [tracks] immediately after the current track without interrupting active playback.
  Future<void> playNext(List<Track> tracks) async {
    final res = _queueEngine.playNext(_state.queue, tracks);
    if (res.trackChanged) {
      await playTracks(tracks);
      return;
    }
    final insertStart = (_state.queue.currentIndex + 1).clamp(
      0,
      res.state.items.length,
    );
    final addedCount = res.state.items.length - _state.queue.items.length;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    for (var offset = 0; offset < addedCount; offset++) {
      final idx = insertStart + offset;
      final src = _buildSource(res.state.items[idx]);
      if (src != null) {
        await _player.insertSource(idx, src);
      }
    }
  }

  /// Removes item at [index] without disturbing other playing tracks.
  Future<void> removeQueueItem(int index) async {
    final res = _queueEngine.removeAt(_state.queue, index);
    if (res.state == _state.queue) return;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();

    if (res.state.isEmpty) {
      _resolvedQualityByUid.clear();
      _preResolvedNextUids.clear();
      _emit(
        _state.copyWith(
          playing: false,
          position: Duration.zero,
          buffer: Duration.zero,
          duration: Duration.zero,
          clearEffectiveQuality: true,
        ),
      );
      await _player.stop();
      return;
    }

    if (res.trackChanged) {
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

    await _runSuppressedIndexSync(() async {
      await _player.removeSourceAt(index);
      if (res.trackChanged) {
        await _player.jumpToIndex(res.state.currentIndex);
      }
    });
    _maybeAutoExtend();
  }

  /// Reorders a queue entry (`ReorderableListView` semantics) without interrupting active playback.
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    final res = _queueEngine.reorder(_state.queue, oldIndex, newIndex);
    if (res.state == _state.queue) return;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    await _runSuppressedIndexSync(
      () => _player.moveSource(oldIndex, newIndex),
    );
  }

  /// Clears everything after the current track without interrupting playback.
  Future<void> clearUpNext() async {
    final curIdx = _state.queue.currentIndex;
    final res = _queueEngine.clearUpNext(_state.queue);
    if (res.state == _state.queue) return;
    _emit(_state.copyWith(queue: res.state));
    _markQueueDirtyAndScheduleSync();
    await _runSuppressedIndexSync(() => _player.clearAfter(curIdx));
  }

  /// Toggles shuffle while keeping the currently playing track uninterrupted.
  Future<void> toggleShuffle() async {
    final res = _queueEngine.toggleShuffle(_state.queue);
    _emit(_state.copyWith(queue: res.state));
    if (res.state.items.isEmpty) return;
    _markQueueDirtyAndScheduleSync();

    final nextSources = [
      for (final item in res.state.items) _buildSource(item),
    ].whereType<PlaybackTrackSource>().toList(growable: false);
    if (nextSources.length != res.state.items.length) return;

    await _runSuppressedIndexSync(
      () => _player.reconcileQueueKeepingCurrent(
        nextSources,
        res.state.currentIndex,
      ),
    );
  }

  Future<void> cycleRepeatMode() async {
    final nextMode = _state.queue.repeatMode.next;
    _emit(_state.copyWith(queue: _state.queue.copyWith(repeatMode: nextMode)));
    await _player.setRepeatMode(nextMode);
  }

  Future<void> setVolume(double volume01) async {
    final v = volume01.clamp(0.0, 1.0);
    _emit(_state.copyWith(volume: v));
    if (_isCasting) {
      await _cast!.setVolume(v);
    } else {
      await _player.setVolume(v);
    }
  }

  Future<void> applyPlaybackPreferences({bool qualityChanged = false}) async {
    await _applyEngineSettings();
    if (qualityChanged && _state.queue.items.isNotEmpty) {
      _preResolvedNextUids.clear();
      await _refreshInactiveQueueSources();
      if (_disposed || _isCasting) return;
      final activeItem = _state.queue.currentItem;
      if (activeItem == null) return;
      final expected = _expectedQualityFor(activeItem.track);
      final current = _resolvedQualityByUid[activeItem.uid];
      final gen = ++_qualityHandoffGen;
      if (expected == null || expected == current) return;
      if (expected.source == PlaybackSource.download) return;
      final publicUrl = _getPublicStreamUrl?.call(activeItem.track);
      if (publicUrl != null && publicUrl.isNotEmpty) return;
      unawaited(_handoffActiveQuality(gen, activeItem, expected));
    }
  }

  Future<void> _handoffActiveQuality(
    int gen,
    QueueItem activeItem,
    ResolvedQuality expectedQuality,
  ) async {
    if (_disposed || _isCasting || gen != _qualityHandoffGen) return;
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
    final rebuilt = <PlaybackTrackSource>[];
    for (var i = 0; i < items.length; i++) {
      final src = i == curIdx
          ? _buildSource(items[i], timeOffsetSeconds: offsetSec)
          : _buildSource(items[i]);
      if (src == null) {
        if (prevQuality != null) {
          _resolvedQualityByUid[activeItem.uid] = prevQuality;
        }
        return;
      }
      rebuilt.add(src);
    }
    final activeSource = rebuilt[curIdx];
    final targetQuality = activeSource.quality;
    if (prevQuality != null) {
      _resolvedQualityByUid[activeItem.uid] = prevQuality;
    }

    var ok = false;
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
            gen != _qualityHandoffGen ||
            _state.queue.currentItem?.uid != activeItem.uid,
      );
    });
    if (!ok ||
        _disposed ||
        _isCasting ||
        gen != _qualityHandoffGen ||
        _state.queue.currentItem?.uid != activeItem.uid) {
      return;
    }
    _resolvedQualityByUid[activeItem.uid] = targetQuality;
    _activeStartOffset = activeSource.startOffset;
    if (handoffAt != null) {
      _lastObservedPosition = handoffAt;
    }
    _emit(_state.copyWith(effectiveQuality: targetQuality));
  }

  bool _isCurrentTrackTranscoded() {
    final activeItem = _state.queue.currentItem;
    final curQuality = activeItem == null
        ? _state.effectiveQuality
        : (_resolvedQualityByUid[activeItem.uid] ?? _state.effectiveQuality);
    return curQuality != null &&
        curQuality.source == PlaybackSource.stream &&
        (curQuality.requestFormat ?? '').isNotEmpty &&
        curQuality.requestFormat != 'raw';
  }

  Future<void> _handleSeekBeforeOffset(Duration target) async {
    if (_disposed || _isCasting) return;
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
      _lastObservedPosition = firstTarget;
      _emit(_state.copyWith(position: firstTarget, buffer: firstTarget));
      return;
    }

    _reanchoringSeek = true;
    _queuedReanchorTarget = firstTarget;
    _queuedReanchorUid = initialItem.uid;
    try {
      while (_queuedReanchorTarget != null && !_disposed && !_isCasting) {
        final nextTarget = _queuedReanchorTarget!;
        final targetUid = _queuedReanchorUid;
        _queuedReanchorTarget = null;
        _queuedReanchorUid = null;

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
        final wasPlaying = _state.playing;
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
        await _runSuppressedIndexSync(() async {
          await _player.openPlaylist(
            rebuilt,
            initialIndex: curIdx,
            play: wasPlaying,
          );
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
    }
  }

  void dismissError() {
    _emit(_state.copyWith(clearError: true));
  }

  Future<void> _jumpQueueState(
    QueueState nextQueue, {
    bool clearError = true,
  }) async {
    ++_qualityHandoffGen;
    _queuedReanchorTarget = null;
    _queuedReanchorUid = null;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _pendingResumePos = null;
    final item = nextQueue.currentItem;
    if (item != null) {
      final expectedQuality = _expectedQualityFor(item.track);
      if (expectedQuality != null &&
          _resolvedQualityByUid[item.uid] != expectedQuality) {
        final refreshed = _buildSource(item);
        if (refreshed != null) {
          await _runSuppressedIndexSync(
            () => _player.replaceSourceAt(nextQueue.currentIndex, refreshed),
          );
        }
      }
      _scrobbleTracker.startTrack(item.track.id, _trackDuration(item.track));
      if (_resolvedQualityByUid[item.uid]?.source == PlaybackSource.download) {
        _onLocalTrackPlayed?.call(item.track.id);
      }
      _retryCount = 0;
      _retryTrackUid = null;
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
    }
    if (_isCasting) {
      await _cast!.jumpToItemAt(nextQueue.currentIndex);
      return;
    }
    await _runSuppressedIndexSync(
      () => _player.jumpToIndex(nextQueue.currentIndex),
    );
  }

  void _onEngineIndexChanged(EngineIndexEvent event) {
    final nativeIndex = event.index;
    if (nativeIndex < 0 || nativeIndex >= _state.queue.items.length) return;
    final activeUid = _state.queue.currentItem?.uid;
    if (event.uid != null && event.uid == activeUid) {
      return;
    }
    if (nativeIndex == _state.queue.currentIndex) return;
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
    ++_qualityHandoffGen;
    _queuedReanchorTarget = null;
    _queuedReanchorUid = null;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    if (_state.sleepTimerMode == SleepTimerMode.endOfTrack) {
      unawaited(_triggerEndOfTrackSleep());
    }
    final nextQueue = _state.queue.copyWith(currentIndex: nextIndex);
    final item = nextQueue.currentItem;
    if (item != null) {
      _scrobbleTracker.startTrack(item.track.id, _trackDuration(item.track));
      if (_resolvedQualityByUid[item.uid]?.source == PlaybackSource.download) {
        _onLocalTrackPlayed?.call(item.track.id);
      }
    }
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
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
    _maybeAutoExtend();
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
        (_getPublicStreamUrl?.call(activeTrack) ?? '').isNotEmpty;
    if (isPublicTrack) return;
    if (events.sendPlayNow) {
      unawaited(_sendScrobble(activeTrack.id, submission: false));
    }
    if (events.sendSubmission) {
      unawaited(_sendScrobble(activeTrack.id, submission: true));
    }
  }

  Future<void> _maybePreResolveNext(Duration position) async {
    final dur = _state.duration;
    if (dur <= Duration.zero || position.inMilliseconds < dur.inMilliseconds / 2) {
      return;
    }
    final nextIdx = _state.queue.currentIndex + 1;
    if (nextIdx >= _state.queue.items.length) return;
    final nextItem = _state.queue.items[nextIdx];
    if (_preResolvedNextUids.contains(nextItem.uid)) return;
    _preResolvedNextUids.add(nextItem.uid);

    final src = _buildSource(nextItem);
    if (src != null) {
      await _runSuppressedIndexSync(() => _player.replaceSourceAt(nextIdx, src));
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
        final src = _buildSource(
          item,
          timeOffsetSeconds: _activeStartOffset.inSeconds > 0
              ? _activeStartOffset.inSeconds
              : null,
        );
        if (prevQuality != null) {
          _resolvedQualityByUid[item.uid] = prevQuality;
        }
        if (src != null) rebuilt.add(src);
      } else {
        final src = _buildSource(item);
        if (src != null) rebuilt.add(src);
      }
    }
    if (rebuilt.length == items.length) {
      await _runSuppressedIndexSync(
        () => _player.reconcileQueueKeepingCurrent(rebuilt, cur),
      );
    }
  }

  static bool isAutoplayBlockedError(String message) {
    final low = message.toLowerCase();
    return low.contains("didn't interact") ||
        low.contains('user interaction') ||
        low.contains('notallowederror') ||
        low.contains('autoplay');
  }

  void _preloadNextWebTrack() {
    if (!_getGaplessEnabled()) {
      clearWebAudioPreload();
      return;
    }
    final q = _state.queue;
    if (q.items.isEmpty || q.repeatMode == RepeatMode.one) return;
    final nextIdx = q.currentIndex + 1 < q.items.length
        ? q.currentIndex + 1
        : (q.repeatMode == RepeatMode.all ? 0 : -1);
    if (nextIdx < 0 || nextIdx >= q.items.length) return;
    final src = _buildSource(q.items[nextIdx]);
    if (src != null) {
      preloadWebAudio(src.uri.toString());
    }
  }

  Future<void> _handlePlaybackError(String rawMessage) async {
    if (_recoveringError || _disposed) return;
    final lowerMsg = rawMessage.toLowerCase();
    if (_reanchoringSeek ||
        (_suppressInterruptedErrorsUntil != null &&
            DateTime.now().isBefore(_suppressInterruptedErrorsUntil!) &&
            (lowerMsg.contains('interrupted') || lowerMsg.contains('abort')))) {
      return;
    }
    if (isAutoplayBlockedError(rawMessage)) {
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
      _emit(_state.copyWith(lastError: rawMessage));
      return;
    }

    if (_retryTrackUid != activeItem.uid) {
      _retryTrackUid = activeItem.uid;
      _retryCount = 0;
    }

    if (_retryCount < 3) {
      _recoveringError = true;
      var attempt = _retryCount + 1;
      _retryCount = attempt;
      _emit(_state.copyWith(retryAttempt: attempt));
      _logger?.warn(
        '[player] Playback error on "${activeItem.track.title}" '
        '(attempt $attempt/3): $rawMessage',
      );
      final backoff = retryBackoffs[min(attempt - 1, retryBackoffs.length - 1)];
      await Future<void>.delayed(backoff);
      _recoveringError = false;

      if (_disposed || _state.queue.currentItem?.uid != activeItem.uid) {
        return;
      }
      final resumePos =
          _state.position > Duration.zero ? _state.position : Duration.zero;
      final resumeSec = resumePos.inSeconds > 0 ? resumePos.inSeconds : null;
      final refreshed = _buildSource(activeItem, timeOffsetSeconds: resumeSec);
      if (refreshed != null) {
        ++_qualityHandoffGen;
        _activeStartOffset = refreshed.startOffset;
        _lastObservedPosition = resumePos;
        if (refreshed.startOffset == Duration.zero && resumePos > Duration.zero) {
          _pendingResumePos = resumePos;
        }
        await _runSuppressedIndexSync(() async {
          final sources = [
            for (var i = 0; i < _state.queue.items.length; i++)
              i == _state.queue.currentIndex
                  ? refreshed
                  : _buildSource(_state.queue.items[i]),
          ].whereType<PlaybackTrackSource>().toList(growable: false);
          await _player.openPlaylist(
            sources,
            initialIndex: _state.queue.currentIndex,
            play: true,
          );
        });
      }
      return;
    }

    final errText =
        'Playback failed for "${activeItem.track.title}" after 3 retries: $rawMessage';
    _logger?.error('[player] $errText');
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    _emit(_state.copyWith(lastError: errText, retryAttempt: 0));
    await next(autoAdvance: true, clearError: false);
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
    final client = _getClient();
    if (client == null || trackId.isEmpty) return;
    try {
      await client.scrobble(
        id: trackId,
        submission: submission,
        timeMs: DateTime.now().millisecondsSinceEpoch,
      );
      if (_canUsePlaybackReport()) {
        await client.reportPlayback(
          mediaId: trackId,
          state: submission ? 'stopped' : 'playing',
          positionMs: _state.position.inMilliseconds,
          ignoreScrobble: true,
        );
      }
    } catch (e) {
      _logger?.warn(
        '[scrobble] Scrobble (${submission ? 'submit' : 'nowPlaying'}) failed for $trackId: $e',
      );
    }
  }

  Future<void> _applyEngineSettings() async {
    await _player.setRepeatMode(_state.queue.repeatMode);
    await _player.setReplayGain(_getReplayGainMode());
    await _player.setGapless(_getGaplessEnabled());
  }

  ResolvedQuality? _expectedQualityFor(Track track) {
    final localPath = _getLocalAudioPath?.call(track.id);
    if (localPath != null && localPath.isNotEmpty) {
      return resolveEffectiveQuality(
        _getQualityPreset(),
        track,
        mobilePreset: _getMobileQualityPreset(),
        adaptiveQuality: _getAdaptiveQuality(),
        network: _getNetworkCondition(),
        isDownloaded: true,
      );
    }
    final publicUrl = _getPublicStreamUrl?.call(track);
    if (publicUrl != null && publicUrl.isNotEmpty) {
      return resolveEffectiveQuality(AudioQualityPreset.max, track);
    }
    if (_getServer() == null) return null;
    return resolveEffectiveQuality(
      _getQualityPreset(),
      track,
      mobilePreset: _getMobileQualityPreset(),
      adaptiveQuality: _getAdaptiveQuality(),
      network: _getNetworkCondition(),
    );
  }

  PlaybackTrackSource? _buildSource(
    QueueItem item, {
    int? timeOffsetSeconds,
  }) {
    final localPath = _getLocalAudioPath?.call(item.track.id);
    if (localPath != null && localPath.isNotEmpty) {
      final quality = resolveEffectiveQuality(
        _getQualityPreset(),
        item.track,
        mobilePreset: _getMobileQualityPreset(),
        adaptiveQuality: _getAdaptiveQuality(),
        network: _getNetworkCondition(),
        isDownloaded: true,
      );
      _resolvedQualityByUid[item.uid] = quality;
      return PlaybackTrackSource(
        uid: item.uid,
        track: item.track,
        uri: Uri.file(localPath).toString(),
        quality: quality,
        localPath: localPath,
        localCoverPath: _getLocalCoverPath?.call(item.track),
      );
    }
    final publicUrl = _getPublicStreamUrl?.call(item.track);
    if (publicUrl != null && publicUrl.isNotEmpty) {
      final quality = resolveEffectiveQuality(
        AudioQualityPreset.max,
        item.track,
      );
      _resolvedQualityByUid[item.uid] = quality;
      return PlaybackTrackSource(
        uid: item.uid,
        track: item.track,
        uri: publicUrl,
        quality: quality,
      );
    }
    final server = _getServer();
    if (server == null) return null;
    final quality = resolveEffectiveQuality(
      _getQualityPreset(),
      item.track,
      mobilePreset: _getMobileQualityPreset(),
      adaptiveQuality: _getAdaptiveQuality(),
      network: _getNetworkCondition(),
    );
    final isTranscoded =
        (quality.requestFormat ?? '').isNotEmpty && quality.requestFormat != 'raw';
    final effectiveOffsetSec =
        (isTranscoded &&
                _canUseTranscodeOffset() &&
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
    );
  }

  Future<void> startRadio(
    Track seed, {
    List<Track> fallbackPool = const [],
  }) async {
    final mixId = ++_mixRequestId;
    _emit(_state.copyWith(buildingMix: true, autoExtendAdded: false));
    await playTracks([seed]);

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
      limit: 35,
    );
    if (resolved.isEmpty && fallbackPool.isNotEmpty) {
      resolved = buildLocalHeuristicMix(seed, fallbackPool, limit: 30);
    }

    if (resolved.isNotEmpty && mixId == _mixRequestId && !_disposed) {
      await addToQueue(resolved);
    }
    if (mixId == _mixRequestId && !_disposed) {
      _emit(_state.copyWith(buildingMix: false));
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
      } catch (_) {}
    }
    try {
      return await client.getSimilarSongs2(seedId, count: count);
    } catch (_) {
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
    final client = _getClient();
    if (client == null) return;

    _extendingQueue = true;
    unawaited(() async {
      try {
        var cands = await _fetchSimilarTracks(client, seed.id, count: 20)
            .timeout(mixTimeout, onTimeout: () => const <Track>[]);
        if (cands.isEmpty) {
          cands = await client
              .getRandomSongs(size: 15)
              .timeout(mixTimeout, onTimeout: () => const <Track>[]);
        }
        if (_disposed) return;
        final existingIds = {for (final i in _state.queue.items) i.track.id};
        final filtered = dedupeMixTracks(
          cands,
          excludeIds: existingIds,
          limit: 15,
        );
        if (filtered.isNotEmpty) {
          await addToQueue(filtered);
          _emit(_state.copyWith(autoExtendAdded: true));
        }
      } catch (e) {
        _logger?.warn('[queue] Auto-extend failed: $e');
      } finally {
        _extendingQueue = false;
      }
    }());
  }

  /// Clears local playback queue when switching active servers.
  Future<void> onServerSwitched() async {
    _queueSyncTimer?.cancel();
    _sleepTimer?.cancel();
    _queueDirtyForServerSync = false;
    _resolvedQualityByUid.clear();
    _preResolvedNextUids.clear();
    ++_qualityHandoffGen;
    _activeStartOffset = Duration.zero;
    _lastObservedPosition = Duration.zero;
    _retryCount = 0;
    _retryTrackUid = null;
    _pendingResumePos = null;
    try {
      await _runSuppressedIndexSync(() => _player.pause());
    } catch (_) {
    }
    _emit(
      PlaybackState(
        volume: _state.volume,
        queue: const QueueState(),
      ),
    );
  }

  /// Queue sync: loads the server-side play queue on startup/server switch if local queue is currently empty.
  Future<bool> loadServerQueueOnLaunch() =>
      loadServerQueueFromServer(force: false);

  /// Loads the server-persisted play queue.
  Future<bool> loadServerQueueFromServer({bool force = false}) async {
    if (!force && !_state.queue.isEmpty) return false;
    final client = _getClient();
    if (client == null) return false;
    try {
      ServerPlayQueue? byIndexQueue;
      final useByIndex = _canUseIndexBasedQueue();
      if (useByIndex) {
        try {
          byIndexQueue = await client.getPlayQueueByIndex();
        } catch (_) {}
      }
      final pq = byIndexQueue ?? await client.getPlayQueue();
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
      _resolvedQualityByUid.clear();
      _preResolvedNextUids.clear();
      ++_qualityHandoffGen;
      _activeStartOffset = Duration.zero;
      _lastObservedPosition = Duration.zero;
      final restored = _queueEngine.replaceQueue(
        pq.entries,
        startIndex: idx,
      );
      final sources = [
        for (final item in restored.items) _buildSource(item),
      ].whereType<PlaybackTrackSource>().toList(growable: false);
      if (sources.isEmpty) return false;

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
      await _runSuppressedIndexSync(() async {
        await _player.openPlaylist(sources, initialIndex: idx, play: false);
        if (resumePos > Duration.zero && _player.isStreamSeekable) {
          _pendingResumePos = null;
          try {
            await _player.seek(resumePos);
          } catch (_) {}
        }
      });
      return true;
    } catch (e) {
      _logger?.warn('[queue] Load server playQueue skipped: $e');
      if (force) rethrow;
      return false;
    }
  }

  /// Persists the active queue and playhead position to the server.
  Future<bool> syncQueueToServer({
    bool force = false,
    bool throwOnError = false,
  }) async {
    final client = _getClient();
    if (client == null) return false;
    if (!force && _state.queue.isEmpty && !_queueDirtyForServerSync) {
      return false;
    }
    try {
      final ids = [for (final item in _state.queue.items) item.track.id];
      if (_canUseIndexBasedQueue()) {
        await client.savePlayQueueByIndex(
          trackIds: ids,
          currentIndex: _state.queue.currentIndex,
          positionMs: _state.position.inMilliseconds,
        );
      } else {
        await client.savePlayQueue(
          trackIds: ids,
          currentTrackId: _state.currentTrack?.id,
          positionMs: _state.position.inMilliseconds,
        );
      }
      _queueDirtyForServerSync = false;
      return true;
    } catch (e) {
      _logger?.warn('[queue] Save playQueue failed: $e');
      if (throwOnError) rethrow;
      return false;
    }
  }

  void _markQueueDirtyAndScheduleSync() {
    _queueDirtyForServerSync = true;
    _queueSyncTimer?.cancel();
    _queueSyncTimer = Timer(const Duration(seconds: 2), () {
      if (!_disposed) unawaited(syncQueueToServer());
    });
  }

  void _ensurePeriodicQueueSync() {
    _periodicSyncTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_disposed && !_state.queue.isEmpty) {
        unawaited(syncQueueToServer());
      }
    });
  }

  /// Sleep timer: pauses playback after [duration].
  void setSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    if (duration <= Duration.zero) {
      cancelSleepTimer();
      return;
    }
    _emit(
      _state.copyWith(
        sleepTimerMode: SleepTimerMode.timed,
        sleepRemaining: duration,
      ),
    );
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      final rem = (_state.sleepRemaining ?? Duration.zero) -
          const Duration(seconds: 1);
      if (rem <= Duration.zero) {
        _sleepTimer?.cancel();
        _emit(
          _state.copyWith(
            sleepTimerMode: SleepTimerMode.off,
            clearSleepRemaining: true,
          ),
        );
        unawaited(_player.pause());
      } else {
        _emit(_state.copyWith(sleepRemaining: rem));
      }
    });
  }

  void setSleepEndOfTrack() {
    _sleepTimer?.cancel();
    _emit(
      _state.copyWith(
        sleepTimerMode: SleepTimerMode.endOfTrack,
        clearSleepRemaining: true,
      ),
    );
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _emit(
      _state.copyWith(
        sleepTimerMode: SleepTimerMode.off,
        clearSleepRemaining: true,
      ),
    );
  }

  Future<void> _triggerEndOfTrackSleep() async {
    _sleepTimer?.cancel();
    _emit(
      _state.copyWith(
        sleepTimerMode: SleepTimerMode.off,
        clearSleepRemaining: true,
      ),
    );
    await _player.pause();
  }

  Duration _trackDuration(Track track) =>
      track.duration > 0 ? Duration(seconds: track.duration) : Duration.zero;

  Future<void> _runSuppressedIndexSync(Future<void> Function() action) async {
    _suppressNextIndexSync = true;
    try {
      await action();
    } finally {
      _suppressNextIndexSync = false;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    ++_qualityHandoffGen;
    if (kIsWeb) {
      clearWebAudioPreload();
    }
    _sleepTimer?.cancel();
    _queueSyncTimer?.cancel();
    _periodicSyncTimer?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _stateCtrl.close();
  }
}
