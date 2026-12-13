import 'dart:async';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:audio_service/audio_service.dart' as asvc;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;

import '../api/subsonic_auth.dart';
import '../api/subsonic_models.dart';
import 'playback_quality.dart';
import 'player_service.dart';
import 'queue_engine.dart';

/// Singleton background audio handler registered with Android `audio_service`.
class KikiteMobileAudioHandler extends asvc.BaseAudioHandler
    with asvc.QueueHandler, asvc.SeekHandler {
  KikiteMobileAudioHandler() {
    _bindPlayerEvents(_player);
  }

  ja.AudioPlayer _player = ja.AudioPlayer();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _bufferController =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _bufferingController =
      StreamController<bool>.broadcast();
  final StreamController<EngineIndexEvent> _indexController =
      StreamController<EngineIndexEvent>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<bool> _completedController =
      StreamController<bool>.broadcast();
  final StreamController<double?> _bitrateController =
      StreamController<double?>.broadcast();

  ServerConfig? Function()? getActiveServer;
  Future<void> Function()? onNextRequested;
  Future<void> Function()? onPreviousRequested;
  Future<void> Function(Duration position)? onSeekBeforeOffset;

  ja.AudioPlayer get player => _player;
  Duration _activeStartOffset = Duration.zero;
  Duration get activeStartOffset => _activeStartOffset;
  List<Duration> _sourceOffsets = const [];

  Stream<bool> get playingStream => _playingController.stream;
  Stream<Duration> get positionStream => _positionController.stream;
  Stream<Duration> get durationStream => _durationController.stream;
  Stream<Duration> get bufferStream => _bufferController.stream;
  Stream<bool> get bufferingStream => _bufferingController.stream;
  Stream<EngineIndexEvent> get indexStream => _indexController.stream;
  Stream<String> get errorStream => _errorController.stream;
  Stream<bool> get completedStream => _completedController.stream;
  Stream<double?> get bitrateStream => _bitrateController.stream;

  Duration get effectivePosition => _player.position + _activeStartOffset;
  Duration get effectiveBufferedPosition =>
      _player.bufferedPosition + _activeStartOffset;

  final List<StreamSubscription<Object?>> _playerSubs = [];
  final List<StreamSubscription<Object?>> _sessionSubs = [];
  AudioSession? _session;
  bool _disposed = false;
  bool _playInterrupted = false;
  bool suppressStreamEvents = false;
  double? _preDuckVolume;

  void emitActivePositionSnapshot() {
    if (!_positionController.isClosed) {
      _positionController.add(effectivePosition);
    }
    if (!_bufferController.isClosed) {
      _bufferController.add(effectiveBufferedPosition);
    }
  }

  void syncSourceOffsets(List<Duration> offsets, {int? activeIndex}) {
    _sourceOffsets = List<Duration>.unmodifiable(offsets);
    final idx = activeIndex ?? _player.currentIndex ?? -1;
    _activeStartOffset =
        (idx >= 0 && idx < _sourceOffsets.length) ? _sourceOffsets[idx] : Duration.zero;
  }

  void _bindPlayerEvents(ja.AudioPlayer target) {
    for (final s in _playerSubs) {
      unawaited(s.cancel());
    }
    _playerSubs.clear();

    _playerSubs.add(
      target.playingStream.listen((v) {
        if (!_playingController.isClosed) _playingController.add(v);
      }),
    );

    _playerSubs.add(
      target.positionStream.listen((pos) {
        if (!suppressStreamEvents && !_positionController.isClosed) {
          _positionController.add(pos + _activeStartOffset);
        }
      }),
    );

    _playerSubs.add(
      target.durationStream.listen((dur) {
        if (_activeStartOffset == Duration.zero &&
            !_durationController.isClosed &&
            dur != null &&
            dur > Duration.zero) {
          _durationController.add(dur);
        }
      }),
    );

    _playerSubs.add(
      target.bufferedPositionStream.listen((buf) {
        if (!suppressStreamEvents && !_bufferController.isClosed) {
          _bufferController.add(buf + _activeStartOffset);
        }
      }),
    );

    _playerSubs.add(
      target.processingStateStream.listen((state) {
        if (!_bufferingController.isClosed) {
          _bufferingController.add(
            state == ja.ProcessingState.loading ||
                state == ja.ProcessingState.buffering,
          );
        }
      }),
    );

    _playerSubs.add(
      target.playbackEventStream.listen(
        (event) {
          _broadcastPlaybackState(event, target);
          final source = target.sequenceState.currentSource;
          final tag = source?.tag;
          if (tag is asvc.MediaItem && mediaItem.value?.id != tag.id) {
            mediaItem.add(tag);
          }
        },
        onError: (Object err, StackTrace _) {
          if (!_errorController.isClosed) {
            _errorController.add(err.toString());
          }
        },
      ),
    );

    _playerSubs.add(
      target.currentIndexStream.listen((idx) {
        if (idx == null || _indexController.isClosed) return;
        _activeStartOffset = (idx >= 0 && idx < _sourceOffsets.length)
            ? _sourceOffsets[idx]
            : Duration.zero;
        final seq = target.sequence;
        String? uid;
        if (idx >= 0 && idx < seq.length) {
          final tag = seq[idx].tag;
          if (tag is asvc.MediaItem) {
            uid = tag.extras?['uid'] as String?;
            mediaItem.add(tag);
          }
        }
        _indexController.add(EngineIndexEvent(index: idx, uid: uid));
      }),
    );

    _playerSubs.add(
      target.playerStateStream.listen((ps) {
        if (ps.processingState == ja.ProcessingState.completed &&
            !_completedController.isClosed) {
          _completedController.add(true);
        }
      }),
    );

    _playerSubs.add(
      target.icyMetadataStream.listen((meta) {
        final kbps = meta?.headers?.bitrate?.toDouble();
        if (kbps != null && kbps > 0 && !_bitrateController.isClosed) {
          _bitrateController.add(kbps);
        }
      }),
    );
  }

  void bindAudioSession(AudioSession session) {
    if (_session != null) return;
    _session = session;
    _sessionSubs.add(
      session.becomingNoisyEventStream.listen((_) {
        if (_player.playing) {
          _playInterrupted = false;
          unawaited(_player.pause());
        }
      }),
    );
    _sessionSubs.add(
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (_player.playing && _preDuckVolume == null) {
                _preDuckVolume = _player.volume;
                unawaited(_player.setVolume((_preDuckVolume! * 0.35).clamp(0.05, 1.0)));
              }
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (_player.playing) {
                _playInterrupted = true;
                unawaited(_player.pause());
              }
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              final restore = _preDuckVolume;
              _preDuckVolume = null;
              if (restore != null) {
                unawaited(_player.setVolume(restore));
              }
            case AudioInterruptionType.pause:
              if (_playInterrupted) {
                _playInterrupted = false;
                unawaited(_player.play());
              }
            case AudioInterruptionType.unknown:
              _playInterrupted = false;
          }
        }
      }),
    );
  }

  void _broadcastPlaybackState(ja.PlaybackEvent event, ja.AudioPlayer target) {
    final playing = target.playing;
    final proc = switch (target.processingState) {
      ja.ProcessingState.idle => asvc.AudioProcessingState.idle,
      ja.ProcessingState.loading => asvc.AudioProcessingState.loading,
      ja.ProcessingState.buffering => asvc.AudioProcessingState.buffering,
      ja.ProcessingState.ready => asvc.AudioProcessingState.ready,
      ja.ProcessingState.completed => asvc.AudioProcessingState.completed,
    };

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          asvc.MediaControl.skipToPrevious,
          playing ? asvc.MediaControl.pause : asvc.MediaControl.play,
          asvc.MediaControl.skipToNext,
        ],
        systemActions: const {
          asvc.MediaAction.seek,
          asvc.MediaAction.seekForward,
          asvc.MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: proc,
        playing: playing,
        updatePosition: target.position + _activeStartOffset,
        bufferedPosition: target.bufferedPosition + _activeStartOffset,
        speed: target.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }

  Future<void> swapToPreparedPlayer(
    ja.AudioPlayer nextPlayer,
    List<PlaybackTrackSource> sources, {
    required int activeIndex,
    required bool shouldPlay,
  }) async {
    final oldPlayer = _player;
    final targetVolume = oldPlayer.volume.clamp(0.0, 1.0);
    _sourceOffsets = List<Duration>.unmodifiable([for (final s in sources) s.startOffset]);
    _activeStartOffset = (activeIndex >= 0 && activeIndex < _sourceOffsets.length)
        ? _sourceOffsets[activeIndex]
        : Duration.zero;
    syncQueueMediaItems(sources);
    if (activeIndex >= 0 && activeIndex < sources.length) {
      mediaItem.add(toMediaItem(sources[activeIndex]));
    }

    await nextPlayer.setVolume(targetVolume);
    _player = nextPlayer;
    _bindPlayerEvents(nextPlayer);

    if (shouldPlay && !nextPlayer.playing) {
      unawaited(nextPlayer.play());
    }
    if (!_positionController.isClosed) {
      _positionController.add(effectivePosition);
    }
    if (!_bufferController.isClosed) {
      _bufferController.add(effectiveBufferedPosition);
    }
    try {
      await oldPlayer.pause();
    } catch (_) {}
    unawaited(oldPlayer.dispose().catchError((_) {}));
  }

  asvc.MediaItem toMediaItem(PlaybackTrackSource src) {
    final track = src.track;
    final srv = getActiveServer?.call();
    Uri? artUri;
    if (src.localCoverPath != null &&
        src.localCoverPath!.isNotEmpty &&
        File(src.localCoverPath!).existsSync()) {
      artUri = Uri.file(src.localCoverPath!);
    } else {
      final coverId = track.coverArt.isNotEmpty
          ? track.coverArt
          : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
      if (srv != null && coverId.isNotEmpty) {
        artUri = buildCoverArtUri(srv, coverId, size: 512);
      }
    }
    return asvc.MediaItem(
      id: track.id,
      title: track.title,
      artist: track.formattedArtist,
      album: track.album,
      duration: track.duration > 0 ? Duration(seconds: track.duration) : null,
      artUri: artUri,
      extras: {'uid': src.uid},
    );
  }

  ja.AudioSource toAudioSource(PlaybackTrackSource src) {
    final item = toMediaItem(src);
    if (src.isLocalFile) {
      return ja.AudioSource.file(src.localPath!, tag: item);
    }
    final parsed = Uri.parse(src.uri);
    if (parsed.scheme == 'file') {
      return ja.AudioSource.file(parsed.toFilePath(), tag: item);
    }
    return ja.AudioSource.uri(
      parsed,
      headers: src.headers.isEmpty ? null : src.headers,
      tag: item,
    );
  }

  void syncQueueMediaItems(List<PlaybackTrackSource> sources) {
    final items = [for (final s in sources) toMediaItem(s)];
    queue.add(items);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    final hasKnownDur = (_player.duration ?? Duration.zero) > Duration.zero;
    if (_activeStartOffset > Duration.zero || !hasKnownDur) {
      final hook = onSeekBeforeOffset;
      if (hook != null) {
        await hook(position);
        return;
      }
      await _player.seek(Duration.zero);
      return;
    }
    await _player.seek(position.isNegative ? Duration.zero : position);
  }

  @override
  Future<void> skipToNext() async {
    final hook = onNextRequested;
    if (hook != null) {
      await hook();
    } else if (_player.hasNext) {
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    final hook = onPreviousRequested;
    if (hook != null) {
      await hook();
    } else if (_player.hasPrevious) {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _player.audioSources.length) return;
    await _player.seek(Duration.zero, index: index);
  }

  Future<void> shutdown() async {
    if (_disposed) return;
    _disposed = true;
    for (final s in _playerSubs) {
      await s.cancel();
    }
    _playerSubs.clear();
    for (final s in _sessionSubs) {
      await s.cancel();
    }
    _sessionSubs.clear();
    await _player.dispose();
    await _playingController.close();
    await _positionController.close();
    await _durationController.close();
    await _bufferController.close();
    await _bufferingController.close();
    await _indexController.close();
    await _errorController.close();
    await _completedController.close();
    await _bitrateController.close();
  }
}

/// Mobile (`Android` / `iOS`) [PlayerService] implementation powered by `just_audio` + `audio_service` + `audio_session`.
class MobileAudioPlayerService implements PlayerService {
  MobileAudioPlayerService({
    required ServerConfig? Function() getActiveServer,
    KikiteMobileAudioHandler? handler,
  }) : _handler = handler ?? _sharedHandler ?? KikiteMobileAudioHandler() {
    _handler.getActiveServer = getActiveServer;
    _ownsHandler = _sharedHandler == null && handler == null;
  }

  static KikiteMobileAudioHandler? _sharedHandler;
  static bool _initAttempted = false;

  static String? lastInitError;

  static Future<void> ensureInitialized() async {
    if (_initAttempted || kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;
    _initAttempted = true;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _sharedHandler = await asvc.AudioService.init(
        builder: KikiteMobileAudioHandler.new,
        config: const asvc.AudioServiceConfig(
          androidNotificationChannelId: 'com.kikite.kikite.channel.audio',
          androidNotificationChannelName: 'Kikite Playback',
          androidNotificationChannelDescription:
              'Media playback controls and lock screen controls',
          androidNotificationIcon: 'drawable/ic_stat_kikite',
          notificationColor: Color(0xFF2DD4BF),
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: true,
        ),
      );
      _sharedHandler?.bindAudioSession(session);
    } catch (e, st) {
      lastInitError = '$e\n$st';
      // Fall back to direct in-process AudioPlayer if running headless/unhosted.
      _sharedHandler ??= KikiteMobileAudioHandler();
    }
  }

  final KikiteMobileAudioHandler _handler;
  late final bool _ownsHandler;
  final List<PlaybackTrackSource> _sources = [];

  ja.AudioPlayer get _player => _handler.player;

  void _syncOffsets({int? activeIndex}) => _handler.syncSourceOffsets(
    [for (final s in _sources) s.startOffset],
    activeIndex: activeIndex,
  );

  @override
  Stream<bool> get playingStream => _handler.playingStream;

  @override
  Stream<Duration> get positionStream => _handler.positionStream;

  @override
  Stream<Duration> get durationStream => _handler.durationStream;

  @override
  Stream<Duration> get bufferStream => _handler.bufferStream;

  @override
  Stream<bool> get bufferingStream => _handler.bufferingStream;

  @override
  Stream<EngineIndexEvent> get indexStream => _handler.indexStream;

  @override
  Stream<bool> get completedStream => _handler.completedStream;

  @override
  Stream<String> get errorStream => _handler.errorStream;

  @override
  Stream<double?> get audioBitrateStream => _handler.bitrateStream;

  @override
  bool get playing => _player.playing;

  @override
  Duration get position => _handler.effectivePosition;

  @override
  Duration get duration =>
      (_player.duration != null && _player.duration! > Duration.zero)
          ? _player.duration! + _handler._activeStartOffset
          : Duration.zero;

  @override
  Duration get buffer => _handler.effectiveBufferedPosition;

  @override
  bool get buffering =>
      _player.processingState == ja.ProcessingState.loading ||
      _player.processingState == ja.ProcessingState.buffering;

  @override
  int get currentIndex => _player.currentIndex ?? -1;

  @override
  double get volume => _player.volume.clamp(0.0, 1.0);

  @override
  bool get isStreamSeekable =>
      _handler._activeStartOffset == Duration.zero &&
      (_player.duration ?? Duration.zero) > Duration.zero;

  @override
  void bindMediaControls({
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {
    _handler.onNextRequested = onNext;
    _handler.onPreviousRequested = onPrevious;
    _handler.onSeekBeforeOffset = onSeekBeforeOffset;
  }

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    bool play = true,
  }) async {
    if (sources.isEmpty) {
      _sources.clear();
      _syncOffsets(activeIndex: -1);
      await _player.stop();
      await _player.clearAudioSources();
      _handler.syncQueueMediaItems(const []);
      return;
    }
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    final prevOffset = _handler._activeStartOffset;
    final nextOffset = sources[safeIdx].startOffset;
    final switchingOffset = prevOffset > Duration.zero || nextOffset > Duration.zero;
    if (switchingOffset) {
      _handler.suppressStreamEvents = true;
    }
    try {
      if (switchingOffset) {
        await _player.stop();
      }
      _sources
        ..clear()
        ..addAll(sources);
      _syncOffsets(activeIndex: safeIdx);
      final audioSources = [
        for (final s in sources) _handler.toAudioSource(s),
      ];
      _handler.syncQueueMediaItems(sources);
      _handler.mediaItem.add(_handler.toMediaItem(sources[safeIdx]));
      await _player.setAudioSources(
        audioSources,
        initialIndex: safeIdx,
        initialPosition: Duration.zero,
      );
      if (play) {
        unawaited(_handler.play());
      }
    } finally {
      if (switchingOffset) {
        _handler.suppressStreamEvents = false;
        _handler.emitActivePositionSnapshot();
      }
    }
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) async {
    _sources.add(source);
    _syncOffsets();
    await _player.addAudioSource(_handler.toAudioSource(source));
    await _handler.addQueueItem(_handler.toMediaItem(source));
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) async {
    final len = _player.audioSources.length;
    final clamped = index.clamp(0, len);
    _sources.insert(clamped.clamp(0, _sources.length), source);
    _syncOffsets();
    await _player.insertAudioSource(clamped, _handler.toAudioSource(source));
    await _handler.insertQueueItem(clamped, _handler.toMediaItem(source));
  }

  @override
  Future<void> removeSourceAt(int index) async {
    if (index < 0 || index >= _player.audioSources.length) return;
    if (index < _sources.length) {
      _sources.removeAt(index);
    }
    _syncOffsets();
    await _player.removeAudioSourceAt(index);
    await _handler.removeQueueItemAt(index);
  }

  @override
  Future<void> moveSource(int oldIndex, int targetIndex) async {
    final len = _player.audioSources.length;
    if (oldIndex < 0 ||
        oldIndex >= len ||
        targetIndex < 0 ||
        targetIndex >= len ||
        oldIndex == targetIndex) {
      return;
    }
    if (oldIndex < _sources.length && targetIndex < _sources.length) {
      final moved = _sources.removeAt(oldIndex);
      _sources.insert(targetIndex, moved);
    }
    await _player.moveAudioSource(oldIndex, targetIndex);
    _handler.syncQueueMediaItems(_sources);
    _syncOffsets();
  }

  @override
  Future<void> clearAfter(int index) async {
    final len = _player.audioSources.length;
    if (index + 1 < len) {
      if (index + 1 < _sources.length) {
        _sources.removeRange(index + 1, _sources.length);
      }
      await _player.removeAudioSourceRange(index + 1, len);
      _handler.syncQueueMediaItems(_sources);
      _syncOffsets();
    }
  }

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) async {
    final len = _player.audioSources.length;
    if (index < 0 || index >= len) return;
    if (index == currentIndex && playing) return;
    if (index < _sources.length) {
      _sources[index] = source;
    }
    final next = _handler.toAudioSource(source);
    await _player.insertAudioSource(index, next);
    await _player.removeAudioSourceAt(index + 1);
    _handler.syncQueueMediaItems(_sources);
    _syncOffsets();
  }

  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) async {
    final len = _player.audioSources.length;
    final oldIdx = currentIndex;
    if (len == 0 || oldIdx < 0 || oldIdx >= len || nextSources.isEmpty) {
      await openPlaylist(nextSources, initialIndex: nextCurrentIndex);
      return;
    }
    _sources
      ..clear()
      ..addAll(nextSources);
    if (oldIdx + 1 < len) {
      await _player.removeAudioSourceRange(oldIdx + 1, len);
    }
    if (oldIdx > 0) {
      await _player.removeAudioSourceRange(0, oldIdx);
    }
    if (nextCurrentIndex > 0) {
      await _player.insertAudioSources(0, [
        for (final s in nextSources.sublist(0, nextCurrentIndex))
          _handler.toAudioSource(s),
      ]);
    }
    if (nextCurrentIndex + 1 < nextSources.length) {
      await _player.addAudioSources([
        for (final s in nextSources.sublist(nextCurrentIndex + 1))
          _handler.toAudioSource(s),
      ]);
    }
    _handler.syncQueueMediaItems(nextSources);
    _syncOffsets(activeIndex: nextCurrentIndex);
  }

  @override
  Future<bool> handoffActivePlaylist(
    List<PlaybackTrackSource> sources, {
    required int initialIndex,
    required Duration streamPosition,
    Duration? handoffAt,
    bool play = true,
    bool Function()? isCancelled,
  }) async {
    if (sources.isEmpty || isCancelled?.call() == true) return false;
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    final standby = ja.AudioPlayer(
      handleInterruptions: false,
      androidApplyAudioAttributes: false,
      handleAudioSessionActivation: false,
    );
    try {
      await standby.setLoopMode(_player.loopMode);
      await standby.setVolume(0.0);
      final audioSources = [
        for (final s in sources) _handler.toAudioSource(s),
      ];
      await standby
          .setAudioSources(
            audioSources,
            initialIndex: safeIdx,
            initialPosition: streamPosition,
          )
          .timeout(const Duration(seconds: 15));

      if (standby.processingState != ja.ProcessingState.ready) {
        await standby.processingStateStream
            .firstWhere(
              (s) =>
                  s == ja.ProcessingState.ready ||
                  s == ja.ProcessingState.completed ||
                  isCancelled?.call() == true,
            )
            .timeout(const Duration(seconds: 15));
      }
      if (isCancelled?.call() == true ||
          standby.processingState == ja.ProcessingState.idle) {
        await standby.dispose();
        return false;
      }

      if (handoffAt != null && play && _player.playing) {
        final targetMargin = handoffAt - const Duration(milliseconds: 45);
        if (position < targetMargin) {
          final waitLimit =
              (handoffAt - position) + const Duration(milliseconds: 900);
          await positionStream
              .firstWhere(
                (p) =>
                    p >= targetMargin ||
                    !_player.playing ||
                    isCancelled?.call() == true,
              )
              .timeout(waitLimit, onTimeout: () => position);
        } else if (sources[safeIdx].startOffset == Duration.zero) {
          final drift = position - streamPosition;
          if (drift > const Duration(milliseconds: 350)) {
            await standby.seek(position);
          }
        }
      }

      if (isCancelled?.call() == true) {
        await standby.dispose();
        return false;
      }

      final activeStillPlaying = play && _player.playing;
      _sources
        ..clear()
        ..addAll(sources);
      await _handler.swapToPreparedPlayer(
        standby,
        List<PlaybackTrackSource>.unmodifiable(_sources),
        activeIndex: safeIdx,
        shouldPlay: activeStillPlaying,
      );
      return true;
    } catch (_) {
      unawaited(standby.dispose().catchError((_) {}));
      return false;
    }
  }

  @override
  Future<void> jumpToIndex(int index) async {
    if (index < 0 || index >= _player.audioSources.length) return;
    await _player.seek(Duration.zero, index: index);
    if (!_player.playing) {
      unawaited(_handler.play());
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _handler.seek(position);

  @override
  Future<void> setVolume(double volume01) =>
      _player.setVolume(volume01.clamp(0.0, 1.0));

  @override
  Future<void> setRepeatMode(RepeatMode mode) => _player.setLoopMode(
    switch (mode) {
      RepeatMode.off => ja.LoopMode.off,
      RepeatMode.one => ja.LoopMode.one,
      RepeatMode.all => ja.LoopMode.all,
    },
  );

  @override
  Future<void> setReplayGain(ReplayGainMode mode) async {}

  @override
  Future<void> setGapless(bool enabled) async {}

  @override
  Future<void> dispose() async {
    _handler.onNextRequested = null;
    _handler.onPreviousRequested = null;
    _handler.onSeekBeforeOffset = null;
    if (_ownsHandler) {
      await _handler.shutdown();
    }
  }
}
