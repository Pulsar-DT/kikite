import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Locale;

import 'package:audio_service/audio_service.dart' as asvc;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' as ja;

import '../../l10n/l10n.dart';
import '../api/subsonic_auth.dart';
import '../api/subsonic_models.dart';
import '../lifecycle/power_lifecycle.dart';
import '../logging/app_logger.dart';
import '../mobile/android_auto_service.dart';
import 'equalizer.dart';
import 'playback_quality.dart';
import 'player_service.dart';
import 'queue_engine.dart';

export 'playback_quality.dart' show computeReplayGainScale;

/// Builds a `just_audio` [ja.AudioSource] for a [PlaybackTrackSource],
/// routing Android SAF `content://` URIs through `AudioSource.uri(Uri.parse(...))`
/// while regular filesystem paths use `AudioSource.file(...)`.
ja.AudioSource buildMobileAudioSource(
  PlaybackTrackSource src, {
  Object? tag,
}) {
  if (src.isLocalFile) {
    final path = src.localPath!;
    if (path.startsWith('content://')) {
      return ja.AudioSource.uri(Uri.parse(path), tag: tag);
    }
    return ja.AudioSource.file(path, tag: tag);
  }
  final parsed = Uri.parse(src.uri);
  if (parsed.scheme == 'file') {
    return ja.AudioSource.file(parsed.toFilePath(), tag: tag);
  }
  return ja.AudioSource.uri(
    parsed,
    headers: src.headers.isEmpty ? null : src.headers,
    tag: tag,
  );
}

/// Singleton background audio handler registered with Android `audio_service`.
class KikiteMobileAudioHandler extends asvc.BaseAudioHandler
    with asvc.QueueHandler, asvc.SeekHandler {
  KikiteMobileAudioHandler({
    this._localeCode,
    @visibleForTesting ja.AudioPlayer? player,
    @visibleForTesting ja.AndroidEqualizer? androidEqualizer,
    @visibleForTesting ja.AndroidLoudnessEnhancer? androidLoudnessEnhancer,
  }) {
    if (player != null) {
      _player = player;
      _androidEqualizer = androidEqualizer;
      _androidLoudnessEnhancer = androidLoudnessEnhancer;
    } else {
      final isAndroid = !kIsWeb && Platform.isAndroid;
      final eq = androidEqualizer ?? (isAndroid ? ja.AndroidEqualizer() : null);
      final enhancer =
          androidLoudnessEnhancer ??
          (isAndroid ? ja.AndroidLoudnessEnhancer() : null);
      _androidEqualizer = eq;
      _androidLoudnessEnhancer = enhancer;
      final effects = <ja.AndroidAudioEffect>[
        ?eq,
        ?enhancer,
      ];
      _player = ja.AudioPlayer(
        audioPipeline: effects.isNotEmpty
            ? ja.AudioPipeline(androidAudioEffects: effects)
            : null,
        audioLoadConfiguration: loadConfig,
        handleInterruptions: false,
      );
    }
    _bindPlayerEvents(_player);
  }

  static const ja.AudioLoadConfiguration loadConfig =
      ja.AudioLoadConfiguration(
        androidLoadControl: ja.AndroidLoadControl(
          minBufferDuration: Duration(seconds: 30),
          maxBufferDuration: Duration(seconds: 120),
          bufferForPlaybackDuration: Duration(milliseconds: 350),
          bufferForPlaybackAfterRebufferDuration: Duration(milliseconds: 1000),
        ),
        darwinLoadControl: ja.DarwinLoadControl(
          preferredForwardBufferDuration: Duration(seconds: 60),
        ),
      );

  late ja.AudioPlayer _player;
  ja.AndroidEqualizer? _androidEqualizer;
  ja.AndroidEqualizer? get androidEqualizer => _androidEqualizer;
  ja.AndroidLoudnessEnhancer? _androidLoudnessEnhancer;
  ja.AndroidLoudnessEnhancer? get androidLoudnessEnhancer =>
      _androidLoudnessEnhancer;
  bool singleItemMode = false;
  int logicalIndex = -1;
  bool Function()? onSingleItemCompleted;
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
  Future<void> Function()? _onPlayRequested;
  Future<void> Function()? get onPlayRequested => _onPlayRequested;
  set onPlayRequested(Future<void> Function()? hook) {
    _onPlayRequested = hook;
    if (hook != null) {
      final pending = _playHookReady;
      if (pending != null && !pending.isCompleted) {
        pending.complete(hook);
      }
      _playHookReady = null;
    }
  }

  Completer<Future<void> Function()>? _playHookReady;
  Future<void> Function()? onPrepareRequested;
  Future<void> Function()? onPauseRequested;
  Future<void> Function(Duration position)? onSeekRequested;
  Future<void> Function()? onNextRequested;
  Future<void> Function()? onPreviousRequested;
  Future<void> Function(int index)? onSkipToQueueItemRequested;
  Future<void> Function(RepeatMode mode)? onSetRepeatModeRequested;
  Future<void> Function(bool enabled)? onSetShuffleModeRequested;
  Future<void> Function(Duration position)? onSeekBeforeOffset;
  void Function(double multiplier)? onDuckMultiplierChanged;
  AndroidAutoBrowseDelegate? browseDelegate;
  Completer<AndroidAutoBrowseDelegate>? _browseDelegateReady;
  AppLogger? logger;
  String? _localeCode;

  void setLocaleCode(String? code) {
    if (_localeCode == code) return;
    _localeCode = code;
    _rebroadcastPlaybackState();
  }

  AppLocalizations _resolveL10n() {
    final locale = parseAppLocaleCode(_localeCode) ?? const Locale('en');
    return lookupAppLocalizations(locale);
  }

  void _logInfo(String message) {
    final l = logger;
    if (l != null) {
      l.info(message);
    } else {
      debugPrint(message);
    }
  }

  void _logWarn(String message) {
    final l = logger;
    if (l != null) {
      l.warn(message);
    } else {
      debugPrint(message);
    }
  }

  void _logError(String message) {
    final l = logger;
    if (l != null) {
      l.error(message);
    } else {
      debugPrint(message);
    }
  }

  static const int maxQueueWindowSize = 100;
  static const int _queueWindowLookbehind = 20;
  static const int _queueWindowLookahead = 80;

  int _queueWindowStart = 0;
  int get queueWindowStart => _queueWindowStart;
  int get queueWindowEnd => _queueWindowStart + queue.value.length;

  ja.AudioPlayer get player => _player;
  Duration _activeStartOffset = Duration.zero;
  Duration get activeStartOffset => _activeStartOffset;
  final Map<String, Duration> _offsetByUid = {};
  bool suppressOffsetSync = false;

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
  bool _inInterruptionPause = false;
  bool suppressStreamEvents = false;

  void clearPlayInterrupted({bool fromPause = false}) {
    if (!fromPause || !_inInterruptionPause) {
      _playInterrupted = false;
    }
  }
  double _duckMultiplier = 1.0;
  double get duckMultiplier => _duckMultiplier;
  bool _isCurrentTrackStarred = false;
  final Map<String, bool> _starredOverridesByTrackId = {};
  int? _lastEmittedIndex;
  String? _lastEmittedUid;
  RepeatMode _repeatMode = RepeatMode.off;
  bool _shuffleEnabled = false;
  static const MethodChannel _mediaWidgetChannel =
      MethodChannel('com.pulsar.kikite/media_widget');
  String? _lastWidgetSignature;

  static String? _mediaItemUid(asvc.MediaItem? item) =>
      item?.extras?['uid'] as String?;

  static bool _isSameMediaItem(asvc.MediaItem? a, asvc.MediaItem b) {
    if (a == null) return false;
    final aUid = _mediaItemUid(a);
    final bUid = _mediaItemUid(b);
    if (aUid != null && bUid != null) {
      return aUid == bUid && a.id == b.id;
    }
    return a.id == b.id;
  }

  static bool _mediaItemsEquivalent(asvc.MediaItem? a, asvc.MediaItem b) {
    if (a == null) return false;
    return a.id == b.id &&
        a.title == b.title &&
        a.artist == b.artist &&
        a.album == b.album &&
        a.duration == b.duration &&
        a.artUri == b.artUri &&
        mapEquals(a.extras, b.extras);
  }

  void resetIndexTracking() {
    _lastEmittedIndex = null;
    _lastEmittedUid = null;
  }

  void clearTrackStarredOverrides() {
    _starredOverridesByTrackId.clear();
  }

  void setTrackStarredOverride(String trackId, bool starred) {
    if (trackId.isEmpty) return;
    _starredOverridesByTrackId[trackId] = starred;
    if (mediaItem.value?.id == trackId) {
      setCurrentTrackStarred(starred);
    }
  }

  static asvc.AudioServiceRepeatMode _mapRepeatMode(RepeatMode mode) =>
      switch (mode) {
        RepeatMode.off => asvc.AudioServiceRepeatMode.none,
        RepeatMode.one => asvc.AudioServiceRepeatMode.one,
        RepeatMode.all => asvc.AudioServiceRepeatMode.all,
      };

  void _rebroadcastPlaybackState() {
    if (_disposed) return;
    _broadcastPlaybackState(_player.playbackEvent, _player);
  }

  void _syncAndroidHomeWidget({bool forceClear = false}) {
    if (_disposed || kIsWeb || !Platform.isAndroid) return;
    final item = forceClear ? null : mediaItem.value;
    final hasTrack = item != null;
    final title = item?.title ?? '';
    final artist = item?.artist ?? '';
    final album = item?.album ?? '';
    final artUri = item?.artUri?.toString() ?? '';
    final playing = !forceClear && _player.playing;
    final signature = '$hasTrack|${item?.id ?? ''}|$title|$artist|$album|$artUri|$playing';
    if (signature == _lastWidgetSignature) return;
    _lastWidgetSignature = signature;
    unawaited(
      _mediaWidgetChannel
          .invokeMethod<void>('updateWidget', <String, Object?>{
            'hasTrack': hasTrack,
            'title': title,
            'artist': artist,
            'album': album,
            'playing': playing,
            'artUri': artUri,
          })
          .catchError((_) {}),
    );
  }

  /// Re-emits the current [mediaItem] and [playbackState] so `AudioService`
  /// re-posts its foreground notification (e.g., immediately after Android 13+
  /// `POST_NOTIFICATIONS` permission is granted mid-playback).
  void refreshMediaNotification() {
    if (_disposed) return;
    final current = mediaItem.value;
    if (current != null) {
      mediaItem.add(current);
    }
    _rebroadcastPlaybackState();
  }

  void setActiveMediaItem(
    asvc.MediaItem item, {
    bool fromEngineTag = false,
  }) {
    final current = mediaItem.value;
    final sameItem = _isSameMediaItem(current, item);
    final bool? resolvedStarred;
    if (fromEngineTag) {
      if (_starredOverridesByTrackId.containsKey(item.id)) {
        resolvedStarred = _starredOverridesByTrackId[item.id];
      } else if (sameItem) {
        resolvedStarred = _isCurrentTrackStarred;
      } else {
        final raw = item.extras?['starred'];
        resolvedStarred = raw is bool ? raw : null;
      }
    } else {
      final raw = item.extras?['starred'];
      resolvedStarred = raw is bool ? raw : null;
      if (resolvedStarred != null && item.id.isNotEmpty) {
        _starredOverridesByTrackId[item.id] = resolvedStarred;
      }
    }
    var starredChanged = false;
    if (resolvedStarred != null && _isCurrentTrackStarred != resolvedStarred) {
      _isCurrentTrackStarred = resolvedStarred;
      starredChanged = true;
    }
    final effectiveItem =
        (resolvedStarred != null && item.extras?['starred'] != resolvedStarred)
            ? item.copyWith(
                extras: <String, dynamic>{
                  ...?item.extras,
                  'starred': resolvedStarred,
                },
              )
            : item;
    if (!_mediaItemsEquivalent(current, effectiveItem)) {
      mediaItem.add(effectiveItem);
    }
    _syncAndroidHomeWidget();
    if (starredChanged || !sameItem) {
      _rebroadcastPlaybackState();
    }
  }

  void setCurrentTrackStarred(bool starred) {
    final changed = _isCurrentTrackStarred != starred;
    _isCurrentTrackStarred = starred;
    final current = mediaItem.value;
    if (current != null && current.extras?['starred'] != starred) {
      mediaItem.add(
        current.copyWith(
          extras: <String, dynamic>{...?current.extras, 'starred': starred},
        ),
      );
    }
    if (changed) {
      _rebroadcastPlaybackState();
    }
  }

  void updateRepeatMode(RepeatMode mode) {
    if (_repeatMode == mode) return;
    _repeatMode = mode;
    _rebroadcastPlaybackState();
  }

  void setShuffleModeEnabled(bool enabled) {
    if (_shuffleEnabled == enabled) return;
    _shuffleEnabled = enabled;
    _rebroadcastPlaybackState();
  }

  void setBrowseDelegate(AndroidAutoBrowseDelegate? delegate) {
    if (identical(browseDelegate, delegate)) return;
    browseDelegate = delegate;
    if (delegate != null) {
      final pending = _browseDelegateReady;
      if (pending != null && !pending.isCompleted) {
        pending.complete(delegate);
      }
      _browseDelegateReady = null;
    }
    _rebroadcastPlaybackState();
  }

  Future<AndroidAutoBrowseDelegate?> _waitForBrowseDelegate({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final existing = browseDelegate;
    if (existing != null) return existing;
    if (_disposed) return null;
    final completer = _browseDelegateReady ??=
        Completer<AndroidAutoBrowseDelegate>();
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      return browseDelegate;
    }
  }

  Future<Future<void> Function()?> _waitForPlayHook({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final existing = _onPlayRequested;
    if (existing != null) return existing;
    if (_disposed) return null;
    final completer = _playHookReady ??= Completer<Future<void> Function()>();
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      return _onPlayRequested;
    }
  }

  void emitActivePositionSnapshot() {
    if (!_positionController.isClosed) {
      _positionController.add(effectivePosition);
    }
    if (!_bufferController.isClosed) {
      _bufferController.add(effectiveBufferedPosition);
    }
  }

  void syncSourceOffsetsByUid(
    Map<String, Duration> offsets, {
    String? activeUid,
  }) {
    _offsetByUid
      ..clear()
      ..addAll(offsets);
    if (activeUid != null) {
      _activeStartOffset = _offsetByUid[activeUid] ?? Duration.zero;
    } else if (!suppressOffsetSync) {
      resolveActiveOffsetFromPlayer();
    }
  }

  void putSourceOffset(String uid, Duration offset) {
    _offsetByUid[uid] = offset;
  }

  void removeSourceOffset(String uid) {
    _offsetByUid.remove(uid);
  }

  void resolveActiveOffsetFromPlayer({int? index}) {
    final idx = index ?? _player.currentIndex;
    if (idx == null || idx < 0) return;
    final seq = _player.sequence;
    String? uid;
    if (idx < seq.length) {
      final tag = seq[idx].tag;
      if (tag is asvc.MediaItem) {
        uid = tag.extras?['uid'] as String?;
      }
    }
    if (uid != null && _offsetByUid.containsKey(uid)) {
      _activeStartOffset = _offsetByUid[uid]!;
    } else {
      _activeStartOffset = Duration.zero;
    }
  }

  void _bindPlayerEvents(ja.AudioPlayer target) {
    for (final s in _playerSubs) {
      unawaited(s.cancel());
    }
    _playerSubs.clear();

    _playerSubs.add(
      target.playingStream.listen((v) {
        if (!_playingController.isClosed) _playingController.add(v);
        _rebroadcastPlaybackState();
      }),
    );

    _playerSubs.add(
      target.positionStream.listen((pos) {
        if (target.processingState == ja.ProcessingState.idle) return;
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
          final source = target.sequenceState.currentSource;
          final tag = source?.tag;
          if (tag is asvc.MediaItem && !_isSameMediaItem(mediaItem.value, tag)) {
            setActiveMediaItem(tag, fromEngineTag: true);
          }
          _broadcastPlaybackState(event, target);
        },
        onError: (Object err, StackTrace _) {
          _logError('[mobile-audio] Engine playback error: $err');
          if (!_errorController.isClosed) {
            _errorController.add(err.toString());
          }
        },
      ),
    );

    _playerSubs.add(
      target.currentIndexStream.listen((idx) {
        handleEngineIndexEvent(idx, sequence: target.sequence);
      }),
    );

    _playerSubs.add(
      target.playerStateStream.listen((ps) {
        if (ps.processingState == ja.ProcessingState.completed) {
          if (singleItemMode && onSingleItemCompleted?.call() == true) {
            return;
          }
          if (!_completedController.isClosed) {
            _completedController.add(true);
          }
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

  void emitLogicalIndexTransition(int index, PlaybackTrackSource src) {
    logicalIndex = index;
    if (_indexController.isClosed) return;
    final item = toMediaItem(src);
    _lastEmittedIndex = index;
    _lastEmittedUid = src.uid;
    setActiveMediaItem(item, fromEngineTag: true);
    if (!suppressOffsetSync) {
      _activeStartOffset =
          _offsetByUid.containsKey(src.uid)
              ? _offsetByUid[src.uid]!
              : src.startOffset;
    }
    _indexController.add(EngineIndexEvent(index: index, uid: src.uid));
  }

  @visibleForTesting
  void handleEngineIndexEvent(
    int? idx, {
    required List<ja.IndexedAudioSource> sequence,
  }) {
    if (singleItemMode) return;
    if (idx == null || _indexController.isClosed) return;
    String? uid;
    asvc.MediaItem? tagItem;
    if (idx >= 0 && idx < sequence.length) {
      final tag = sequence[idx].tag;
      if (tag is asvc.MediaItem) {
        tagItem = tag;
        uid = tag.extras?['uid'] as String?;
      }
    }
    if (_lastEmittedIndex == idx && _lastEmittedUid == uid) {
      return;
    }
    _lastEmittedIndex = idx;
    _lastEmittedUid = uid;
    if (tagItem != null) {
      setActiveMediaItem(tagItem, fromEngineTag: true);
    }
    if (!suppressOffsetSync) {
      _activeStartOffset =
          (uid != null && _offsetByUid.containsKey(uid))
              ? _offsetByUid[uid]!
              : Duration.zero;
    }
    _logInfo(
      '[mobile-audio] Engine index transition -> $idx/${sequence.length}'
      '${uid != null ? ' (uid=$uid)' : ''}',
    );
    _indexController.add(EngineIndexEvent(index: idx, uid: uid));
  }

  void bindAudioSession(AudioSession session) {
    if (_session != null) return;
    _session = session;
    _sessionSubs.add(
      session.becomingNoisyEventStream.listen((_) {
        if (_player.playing) {
          _logInfo(
            '[mobile-audio] Audio becoming noisy (output disconnected) -> pausing',
          );
          _playInterrupted = false;
          final hook = onPauseRequested;
          if (hook != null) {
            unawaited(
              hook().catchError((Object e) {
                _logWarn(
                  '[mobile-audio] Becoming noisy pause hook failed: $e',
                );
              }),
            );
          } else {
            unawaited(_player.pause());
          }
        }
      }),
    );
    _sessionSubs.add(
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (_player.playing && _duckMultiplier >= 1.0) {
                _duckMultiplier = 0.35;
                _logInfo(
                  '[mobile-audio] Audio interruption begin (duck): '
                  'duckMultiplier -> ${_duckMultiplier.toStringAsFixed(2)}',
                );
                final hook = onDuckMultiplierChanged;
                if (hook != null) {
                  hook(_duckMultiplier);
                } else {
                  unawaited(
                    _player.setVolume(
                      (_player.volume * _duckMultiplier).clamp(0.0, 1.0),
                    ),
                  );
                }
              }
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (_player.playing) {
                _logInfo(
                  '[mobile-audio] Audio interruption begin (${event.type.name}) -> pausing',
                );
                _playInterrupted = true;
                final hook = onPauseRequested;
                if (hook != null) {
                  _inInterruptionPause = true;
                  unawaited(
                    hook()
                        .catchError((Object e) {
                          _logWarn(
                            '[mobile-audio] Interruption pause hook failed: $e',
                          );
                        })
                        .whenComplete(() {
                          _inInterruptionPause = false;
                        }),
                  );
                } else {
                  unawaited(_player.pause());
                }
              }
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (_duckMultiplier < 1.0) {
                _duckMultiplier = 1.0;
                _logInfo(
                  '[mobile-audio] Audio interruption end (duck): '
                  'duckMultiplier -> 1.00',
                );
                final hook = onDuckMultiplierChanged;
                if (hook != null) {
                  hook(_duckMultiplier);
                } else {
                  unawaited(_player.setVolume(1.0));
                }
              }
            case AudioInterruptionType.pause:
              if (_playInterrupted) {
                _logInfo(
                  '[mobile-audio] Audio interruption end (pause) -> resuming',
                );
                _playInterrupted = false;
                final hook = _onPlayRequested;
                if (hook != null) {
                  unawaited(
                    hook().catchError((Object e) {
                      _logWarn(
                        '[mobile-audio] Interruption resume play hook failed: $e',
                      );
                    }),
                  );
                } else {
                  unawaited(
                    _player.play().catchError((Object e) {
                      _logWarn(
                        '[mobile-audio] Interruption resume play failed: $e',
                      );
                    }),
                  );
                }
              } else {
                _logInfo('[mobile-audio] Audio interruption end (pause)');
              }
            case AudioInterruptionType.unknown:
              _logInfo('[mobile-audio] Audio interruption end (unknown)');
              _playInterrupted = false;
          }
        }
      }),
    );
  }

  void _broadcastPlaybackState(ja.PlaybackEvent event, ja.AudioPlayer target) {
    final playing = target.playing;
    final hasPreparedQueue =
        mediaItem.value != null && queue.value.isNotEmpty;
    final proc = switch (target.processingState) {
      ja.ProcessingState.idle =>
        hasPreparedQueue
            ? asvc.AudioProcessingState.ready
            : asvc.AudioProcessingState.idle,
      ja.ProcessingState.loading => asvc.AudioProcessingState.loading,
      ja.ProcessingState.buffering => asvc.AudioProcessingState.buffering,
      ja.ProcessingState.ready => asvc.AudioProcessingState.ready,
      ja.ProcessingState.completed => asvc.AudioProcessingState.completed,
    };

    final rawIndex = singleItemMode
        ? (logicalIndex >= 0 ? logicalIndex : null)
        : event.currentIndex;
    final winLen = queue.value.length;
    final windowedIndex =
        (rawIndex != null &&
            rawIndex >= _queueWindowStart &&
            rawIndex < _queueWindowStart + winLen)
        ? rawIndex - _queueWindowStart
        : null;

    final l10n = _resolveL10n();
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          asvc.MediaControl.skipToPrevious,
          playing ? asvc.MediaControl.pause : asvc.MediaControl.play,
          asvc.MediaControl.skipToNext,
          if (browseDelegate != null) ...[
            asvc.MediaControl.custom(
              androidIcon: _isCurrentTrackStarred
                  ? 'drawable/ic_media_favorite'
                  : 'drawable/ic_media_favorite_border',
              label: _isCurrentTrackStarred
                  ? l10n.coreCMobileUnfavorite
                  : l10n.wsActionFavorite,
              name: AndroidAutoCustomActions.toggleFavorite,
            ),
            asvc.MediaControl.custom(
              androidIcon: 'drawable/ic_media_mix',
              label: l10n.coreCMobileStartMix,
              name: AndroidAutoCustomActions.startMix,
            ),
          ],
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
        queueIndex: windowedIndex,
        repeatMode: _mapRepeatMode(_repeatMode),
        shuffleMode: _shuffleEnabled
            ? asvc.AudioServiceShuffleMode.all
            : asvc.AudioServiceShuffleMode.none,
      ),
    );
    _syncAndroidHomeWidget();
  }

  Future<bool> swapToPreparedPlayer(
    ja.AudioPlayer nextPlayer,
    List<PlaybackTrackSource> sources, {
    required int activeIndex,
    required bool shouldPlay,
    List<asvc.MediaItem>? prebuiltItems,
    ja.AndroidEqualizer? equalizer,
    ja.AndroidLoudnessEnhancer? loudnessEnhancer,
    double? targetVolume,
    bool Function()? isCancelled,
  }) async {
    if (_disposed || isCancelled?.call() == true) {
      unawaited(
        nextPlayer.dispose().catchError((Object e) {
          _logWarn('[mobile-audio] Dispose of rejected swap player failed: $e');
        }),
      );
      return false;
    }
    final oldPlayer = _player;
    final resolvedVolume = (targetVolume ?? oldPlayer.volume).clamp(0.0, 1.0);

    await nextPlayer.setVolume(resolvedVolume);
    if (_disposed || isCancelled?.call() == true) {
      unawaited(
        nextPlayer.dispose().catchError((Object e) {
          _logWarn('[mobile-audio] Dispose of rejected swap player failed: $e');
        }),
      );
      return false;
    }

    _offsetByUid
      ..clear()
      ..addEntries(sources.map((s) => MapEntry(s.uid, s.startOffset)));
    _activeStartOffset =
        (activeIndex >= 0 && activeIndex < sources.length)
            ? sources[activeIndex].startOffset
            : Duration.zero;
    logicalIndex = activeIndex;
    syncQueueMediaItems(
      sources,
      currentIndex: activeIndex,
      prebuiltItems: prebuiltItems,
    );
    if (activeIndex >= 0 && activeIndex < sources.length) {
      setActiveMediaItem(
        (prebuiltItems != null && activeIndex < prebuiltItems.length)
            ? prebuiltItems[activeIndex]
            : toMediaItem(sources[activeIndex]),
      );
    }

    resetIndexTracking();
    _player = nextPlayer;
    _androidEqualizer = equalizer;
    _androidLoudnessEnhancer = loudnessEnhancer;
    _bindPlayerEvents(nextPlayer);

    if (shouldPlay &&
        !nextPlayer.playing &&
        !_disposed &&
        isCancelled?.call() != true) {
      unawaited(
        nextPlayer.play().catchError((Object e) {
          _logWarn('[mobile-audio] Player swap play failed: $e');
        }),
      );
    }
    if (!_positionController.isClosed) {
      _positionController.add(effectivePosition);
    }
    if (!_bufferController.isClosed) {
      _bufferController.add(effectiveBufferedPosition);
    }
    try {
      await oldPlayer.pause();
    } catch (e) {
      // Old player is being retired; log and proceed with disposal.
      _logWarn('[mobile-audio] Pause during player swap failed: $e');
    }
    unawaited(
      oldPlayer.dispose().catchError((Object e) {
        // Ignore teardown error from retired player after logging.
        _logWarn('[mobile-audio] Dispose during player swap failed: $e');
      }),
    );
    return true;
  }

  asvc.MediaItem toMediaItem(PlaybackTrackSource src) {
    final track = src.track;
    final srv = getActiveServer?.call();
    Uri? artUri;
    if (src.localCoverPath != null && src.localCoverPath!.isNotEmpty) {
      artUri = src.localCoverPath!.startsWith('content://')
          ? Uri.parse(src.localCoverPath!)
          : Uri.file(src.localCoverPath!);
    } else {
      final coverId = track.coverArt.isNotEmpty
          ? track.coverArt
          : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
      if (srv != null && coverId.isNotEmpty) {
        artUri = buildCoverArtUri(srv, coverId, size: 512);
      }
    }
    if (!kIsWeb && Platform.isAndroid && artUri != null) {
      artUri = buildAndroidAutoArtUri(artUri) ?? artUri;
    }
    return asvc.MediaItem(
      id: track.id,
      title: track.title,
      artist: track.formattedArtist,
      album: track.album,
      duration: track.duration > 0 ? Duration(seconds: track.duration) : null,
      artUri: artUri,
      extras: {'uid': src.uid, 'starred': track.starred.isNotEmpty},
    );
  }

  ja.AudioSource toAudioSource(
    PlaybackTrackSource src, {
    asvc.MediaItem? item,
  }) {
    final tag = item ?? toMediaItem(src);
    return buildMobileAudioSource(src, tag: tag);
  }

  void syncQueueMediaItems(
    List<PlaybackTrackSource> sources, {
    int? currentIndex,
    List<asvc.MediaItem>? prebuiltItems,
  }) {
    if (sources.isEmpty) {
      _queueWindowStart = 0;
      queue.add(const []);
      return;
    }
    final len = sources.length;
    final cur = (currentIndex ?? _player.currentIndex ?? 0).clamp(0, len - 1);
    var start = cur - _queueWindowLookbehind;
    var end = cur + _queueWindowLookahead;
    if (start < 0) {
      end = (end - start).clamp(0, len);
      start = 0;
    }
    if (end > len) {
      start = (start - (end - len)).clamp(0, len);
      end = len;
    }
    _queueWindowStart = start;
    final items = [
      for (var i = start; i < end; i++)
        if (prebuiltItems != null && i < prebuiltItems.length)
          prebuiltItems[i]
        else
          toMediaItem(sources[i]),
    ];
    queue.add(items);
  }

  @override
  Future<void> prepare() async {
    await _waitForPlayHook();
    final hook = onPrepareRequested;
    if (hook != null) {
      await hook();
    }
    _rebroadcastPlaybackState();
  }

  @override
  Future<void> play() async {
    clearPlayInterrupted();
    final hook = await _waitForPlayHook();
    if (hook != null) {
      await hook();
      return;
    }
    // just_audio's AudioPlayer.play() does not resolve until playback pauses,
    // stops, or finishes; fire unawaited so audio_service callers don't stall.
    unawaited(
      _player.play().catchError((Object e) {
        _logWarn('[mobile-audio] Play failed: $e');
      }),
    );
  }

  @override
  Future<void> pause() async {
    clearPlayInterrupted(fromPause: true);
    final hook = onPauseRequested;
    if (hook != null) {
      await hook();
      return;
    }
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    clearPlayInterrupted();
    _activeStartOffset = Duration.zero;
    resetIndexTracking();
    _syncAndroidHomeWidget(forceClear: true);
    try {
      await _player.stop().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Never let a stalled ExoPlayer stop prevent AudioService teardown.
    }
    try {
      await super.stop().timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!_player.playing) {
      await stop();
    }
  }

  Future<void> seekLocal(Duration position) async {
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
  Future<void> seek(Duration position) async {
    final hook = onSeekRequested;
    if (hook != null) {
      await hook(position);
      return;
    }
    await seekLocal(position);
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
    final realIndex = _queueWindowStart + index;
    final hook = onSkipToQueueItemRequested;
    if (hook != null) {
      if (realIndex < 0) return;
      await hook(realIndex);
      return;
    }
    if (realIndex < 0 || realIndex >= _player.audioSources.length) return;
    await _player.seek(Duration.zero, index: realIndex);
    if (!_player.playing) {
      unawaited(
        _player.play().catchError((Object e) {
          _logWarn('[mobile-audio] Queue item play failed: $e');
        }),
      );
    }
  }

  @override
  Future<void> setRepeatMode(asvc.AudioServiceRepeatMode repeatMode) async {
    final mapped = switch (repeatMode) {
      asvc.AudioServiceRepeatMode.none => RepeatMode.off,
      asvc.AudioServiceRepeatMode.one => RepeatMode.one,
      asvc.AudioServiceRepeatMode.all ||
      asvc.AudioServiceRepeatMode.group => RepeatMode.all,
    };
    final hook = onSetRepeatModeRequested;
    if (hook != null) {
      await hook(mapped);
      return;
    }
    updateRepeatMode(mapped);
  }

  @override
  Future<void> setShuffleMode(asvc.AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode != asvc.AudioServiceShuffleMode.none;
    final hook = onSetShuffleModeRequested;
    if (hook != null) {
      await hook(enabled);
      return;
    }
    setShuffleModeEnabled(enabled);
  }

  @override
  Future<List<asvc.MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    final delegate = await _waitForBrowseDelegate();
    if (delegate == null) {
      return super.getChildren(parentMediaId, options);
    }
    return delegate.getChildren(parentMediaId, options);
  }

  @override
  Future<asvc.MediaItem?> getMediaItem(String mediaId) async {
    final delegate = await _waitForBrowseDelegate();
    if (delegate == null) {
      return super.getMediaItem(mediaId);
    }
    return delegate.getMediaItem(mediaId);
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    final delegate = await _waitForBrowseDelegate();
    if (delegate == null) {
      return super.playFromMediaId(mediaId, extras);
    }
    await delegate.playFromMediaId(mediaId, extras);
  }

  @override
  Future<List<asvc.MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final delegate = await _waitForBrowseDelegate();
    if (delegate == null) {
      return super.search(query, extras);
    }
    return delegate.search(query, extras);
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final delegate = await _waitForBrowseDelegate();
    if (delegate == null) {
      return super.playFromSearch(query, extras);
    }
    await delegate.playFromSearch(query, extras);
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    final delegate = await _waitForBrowseDelegate();
    if (delegate == null) {
      return super.customAction(name, extras);
    }
    final activeTrackId =
        (extras?['trackId'] as String?) ?? mediaItem.value?.id;
    final mergedExtras = <String, dynamic>{
      ...?extras,
      if (activeTrackId != null && activeTrackId.isNotEmpty)
        'trackId': activeTrackId,
    };
    await delegate.handleCustomAction(name, mergedExtras);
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
    AppLogger? logger,
    String? localeCode,
    AppPowerLifecycle? powerLifecycle,
    @visibleForTesting this._isAndroidOverride,
    @visibleForTesting this._isIosOverride,
    @visibleForTesting this._standbyPlayerFactory,
  }) : _handler = handler ?? _sharedHandler ?? KikiteMobileAudioHandler(),
       _powerLifecycle = powerLifecycle ?? AppPowerLifecycle.instance {
    if (logger != null) {
      _handler.logger = logger;
    }
    if (localeCode != null) {
      _handler.setLocaleCode(localeCode);
    } else if (_pendingLocaleCode != null) {
      _handler.setLocaleCode(_pendingLocaleCode);
    }
    _handler.getActiveServer = getActiveServer;
    _ownsHandler = _sharedHandler == null && handler == null;
    _handler._logInfo(
      '[mobile-audio] Player service bound (sharedHandler=${!_ownsHandler})',
    );
    _duckMultiplier = _handler.duckMultiplier;
    _handler.singleItemMode = !_gaplessEnabled;
    _handler.onSingleItemCompleted = _handleSingleItemCompleted;
    _handler.onDuckMultiplierChanged = (multiplier) {
      _duckMultiplier = multiplier;
      unawaited(
        _applyEffectiveVolume().catchError((Object e) {
          _handler._logWarn('[mobile-audio] Duck volume update failed: $e');
        }),
      );
      if (_crossfadePlayer != null) {
        unawaited(
          _applyStandbyEffectiveVolume().catchError((Object _) {}),
        );
      }
    };
    _indexSub = _handler.indexStream.listen((event) {
      if (_isMutatingQueue) return;
      if (_sources.length > KikiteMobileAudioHandler.maxQueueWindowSize &&
          (event.index < _handler.queueWindowStart + 5 ||
              event.index >= _handler.queueWindowEnd - 5)) {
        _handler.syncQueueMediaItems(_sources, currentIndex: event.index);
      }
      final idx = event.index;
      unawaited(
        _applyEffectiveVolume(index: idx).catchError((Object e) {
          _handler._logWarn(
            '[mobile-audio] ReplayGain volume update failed: $e',
          );
        }),
      );
    });
    _playingSub = _handler.playingStream.listen(_onPlayingChangedForVisualizer);
    _powerLifecycle.addListener(_onPowerLifecycleChanged);
    if (_isAndroid) {
      _visualizerCtrlChannel.setMethodCallHandler(_handleNativeVisualizerCall);
    }
  }

  Future<dynamic> _handleNativeVisualizerCall(MethodCall call) async {
    if (call.method == 'reattach') {
      if (_disposed || !_visualizerEnabled || !_isAndroid) return null;
      final gen = ++_visualizerGeneration;
      unawaited(
        _enqueueVisualizerOp(() async {
          if (gen != _visualizerGeneration || _disposed || !_visualizerEnabled) {
            return;
          }
          _activeVisualizerSessionId = null;
          _nativeVisualizerStarted = false;
          _visualizerPaused = false;
          _visualizerUnavailable = false;
          try {
            await _nativeVisualizerSub?.cancel();
          } catch (_) {}
          _nativeVisualizerSub = null;
          _startNativeVisualizerEventStream();
          await _bindAndroidSessionForVisualizerLocked(gen);
        }),
      );
    }
    return null;
  }

  static KikiteMobileAudioHandler? _sharedHandler;
  static AndroidAutoBrowseDelegate? _pendingBrowseDelegate;
  static String? _pendingLocaleCode;
  static Future<void>? _initFuture;

  static String? lastInitError;

  static AndroidAutoBrowseDelegate? get sharedBrowseDelegate =>
      _sharedHandler?.browseDelegate ?? _pendingBrowseDelegate;

  static void attachSharedBrowseDelegate(AndroidAutoBrowseDelegate? delegate) {
    _pendingBrowseDelegate = delegate;
    _sharedHandler?.setBrowseDelegate(delegate);
  }

  static void setSharedLocaleCode(String? code) {
    _pendingLocaleCode = code;
    _sharedHandler?.setLocaleCode(code);
  }

  void setLocaleCode(String? code) {
    _handler.setLocaleCode(code);
  }

  static Future<void> ensureInitialized({String? localeCode}) {
    if (kIsWeb) return Future<void>.value();
    if (!Platform.isAndroid && !Platform.isIOS) return Future<void>.value();
    final existing = _initFuture;
    if (existing != null) return existing;
    final future = _initialize(localeCode: localeCode);
    _initFuture = future;
    return future;
  }

  static Future<void> _initialize({String? localeCode}) async {
    final effectiveLocaleCode = localeCode ?? _pendingLocaleCode;
    final l10n = lookupAppLocalizations(
      parseAppLocaleCode(effectiveLocaleCode) ?? const Locale('en'),
    );
    AudioSession? session;
    try {
      session = await AudioSession.instance.timeout(
        const Duration(seconds: 4),
      );
      await session
          .configure(
            const AudioSessionConfiguration.music().copyWith(
              avAudioSessionRouteSharingPolicy:
                  AVAudioSessionRouteSharingPolicy.longFormAudio,
            ),
          )
          .timeout(const Duration(seconds: 4));
      _sharedHandler = await asvc.AudioService.init(
        builder: () => KikiteMobileAudioHandler(
          localeCode: effectiveLocaleCode,
        ),
        config: asvc.AudioServiceConfig(
          androidNotificationChannelId: 'com.pulsar.kikite.channel.audio',
          androidNotificationChannelName:
              l10n.coreCMobileNotificationChannelName,
          androidNotificationChannelDescription:
              l10n.coreCMobileNotificationChannelDesc,
          androidNotificationIcon: 'drawable/ic_stat_kikite',
          notificationColor: const Color(0xFF2DD4BF),
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          androidBrowsableRootExtras: const <String, dynamic>{
            asvc.AndroidContentStyle.supportedKey: true,
            asvc.AndroidContentStyle.browsableHintKey:
                asvc.AndroidContentStyle.listItemHintValue,
            asvc.AndroidContentStyle.playableHintKey:
                asvc.AndroidContentStyle.listItemHintValue,
            'android.media.browse.SEARCH_SUPPORTED': true,
          },
        ),
      ).timeout(const Duration(seconds: 5));
      _sharedHandler?.bindAudioSession(session);
      if (_pendingBrowseDelegate != null) {
        _sharedHandler?.setBrowseDelegate(_pendingBrowseDelegate);
      }
      if (_pendingLocaleCode != null) {
        _sharedHandler?.setLocaleCode(_pendingLocaleCode);
      }
      debugPrint('[mobile-audio] Initialized AudioSession + AudioService');
    } catch (e, st) {
      lastInitError = '$e\n$st';
      debugPrint(
        '[mobile-audio] AudioService initialization failed, '
        'falling back to direct AudioPlayer: $e',
      );
      // Fall back to direct in-process AudioPlayer if running headless/unhosted.
      _sharedHandler ??= KikiteMobileAudioHandler(
        localeCode: effectiveLocaleCode,
      );
      if (session != null) {
        _sharedHandler?.bindAudioSession(session);
      }
      if (_pendingBrowseDelegate != null) {
        _sharedHandler?.setBrowseDelegate(_pendingBrowseDelegate);
      }
      if (_pendingLocaleCode != null) {
        _sharedHandler?.setLocaleCode(_pendingLocaleCode);
      }
    }
  }

  static const MethodChannel _notificationsChannel =
      MethodChannel('com.pulsar.kikite/notifications');
  static const MethodChannel _androidLifecycleChannel =
      MethodChannel('com.pulsar.kikite/android_lifecycle');
  static Future<bool>? _notificationPermissionRequest;
  static bool _notificationPermissionChecked = false;
  static bool _notificationPermissionGranted = false;

  @visibleForTesting
  static void resetNotificationPermissionCacheForTest() {
    _notificationPermissionRequest = null;
    _notificationPermissionChecked = false;
    _notificationPermissionGranted = false;
  }

  /// Ensures Android 13+ `POST_NOTIFICATIONS` runtime permission has been
  /// requested so `AudioService`'s media controls notification can appear.
  ///
  /// Safe to call repeatedly: once granted (or once a non-forced check has
  /// completed), subsequent calls short-circuit without re-prompting.
  static Future<bool> ensureAndroidNotificationPermission({
    bool force = false,
    @visibleForTesting bool? isAndroidOverride,
  }) async {
    final isAndroid = isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);
    if (!isAndroid) return true;
    if (_notificationPermissionGranted) return true;
    if (!force && _notificationPermissionChecked) return false;
    final inFlight = _notificationPermissionRequest;
    if (inFlight != null) return inFlight;

    final future = () async {
      try {
        final raw = await _notificationsChannel.invokeMethod<dynamic>(
          'ensureNotificationPermission',
          <String, Object>{'force': force},
        );
        final granted = raw == true;
        _notificationPermissionChecked = true;
        if (granted) {
          _notificationPermissionGranted = true;
        }
        return granted;
      } on MissingPluginException {
        // Headless/test host or channel not yet attached; do not cache failure.
        return false;
      } on PlatformException catch (e) {
        debugPrint('[mobile-audio] Notification permission check failed: $e');
        return false;
      } catch (_) {
        return false;
      } finally {
        _notificationPermissionRequest = null;
      }
    }();
    _notificationPermissionRequest = future;
    return future;
  }

  void _requestAndroidNotificationPermissionIfNeeded() {
    if (kIsWeb || !Platform.isAndroid) return;
    if (_notificationPermissionGranted || _notificationPermissionChecked) {
      return;
    }
    unawaited(
      ensureAndroidNotificationPermission().then((granted) {
        if (granted && _player.playing) {
          _handler.refreshMediaNotification();
        }
      }),
    );
  }

  static const MethodChannel _visualizerCtrlChannel =
      MethodChannel('kikite/visualizer_ctrl');
  static const MethodChannel _iosAudioDspChannel =
      MethodChannel('kikite/audio_dsp');
  static const EventChannel _visualizerEventChannel =
      EventChannel('kikite/visualizer');
  static final List<double> _zeroVisualizerBands = List<double>.unmodifiable(
    List<double>.filled(24, 0.0),
  );

  final KikiteMobileAudioHandler _handler;
  late final bool _ownsHandler;
  final List<PlaybackTrackSource> _sources = [];
  final StreamController<List<double>> _visualizerController =
      StreamController<List<double>>.broadcast();
  ReplayGainMode _replayGainMode = ReplayGainMode.auto;
  double _replayGainPreAmpDb = 0.0;
  double _replayGainFallbackPreAmpDb = 0.0;
  bool _preferAlbumReplayGain = false;
  double _userVolume = 1.0;
  double _crossfadeMultiplier = 1.0;
  double _duckMultiplier = 1.0;
  bool _gaplessEnabled = true;
  int _logicalIndex = -1;
  bool _advancingSingleItem = false;
  double _playbackSpeed = 1.0;
  ja.LoopMode _lastSentLoopMode = ja.LoopMode.off;
  double? _lastSentVolume;
  bool? _lastSentEnhancerEnabled;
  double? _lastSentEnhancerGainDb;
  double _lastSentIosReplayGainBoostDb = 0.0;
  AudioDspConfig _dspConfig = const AudioDspConfig();

  final ja.AudioPlayer Function()? _standbyPlayerFactory;
  ja.AudioPlayer? _crossfadePlayer;
  ja.AndroidEqualizer? _crossfadeEqualizer;
  ja.AndroidLoudnessEnhancer? _crossfadeLoudnessEnhancer;
  List<PlaybackTrackSource> _crossfadeSources = const [];
  int _crossfadeIndex = -1;
  double _crossfadeStandbyMultiplier = 0.0;
  double? _lastSentStandbyVolume;
  int _crossfadePrepareGen = 0;

  bool get gaplessEnabled => _gaplessEnabled;
  double? _lastLoggedRgScale;
  int? _lastLoggedRgIndex;
  StreamSubscription<EngineIndexEvent>? _indexSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<int?>? _androidSessionSub;
  StreamSubscription<dynamic>? _nativeVisualizerSub;
  bool _visualizerEnabled = false;
  bool _visualizerUnavailable = false;
  bool _visualizerPaused = false;
  bool _nativeVisualizerStarted = false;
  Future<bool>? _visualizerPermissionRequest;
  int? _activeVisualizerSessionId;
  Future<void> _visualizerOpChain = Future<void>.value();
  int _visualizerGeneration = 0;
  final bool? _isAndroidOverride;
  final bool? _isIosOverride;
  final AppPowerLifecycle _powerLifecycle;
  EqualizerConfig _equalizerConfig = const EqualizerConfig.flat();
  int _equalizerGeneration = 0;
  ja.AndroidEqualizer? _boundEqualizer;
  ja.AndroidEqualizerParameters? _boundEqualizerParams;
  int _mutatingQueueDepth = 0;
  bool _disposed = false;

  bool get _isAndroid => _isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);
  bool get _isIos => _isIosOverride ?? (!kIsWeb && Platform.isIOS);
  int _playlistGen = 0;
  int _jumpGen = 0;
  int _playIntentGen = 0;
  Future<void> _mutationTail = Future<void>.value();

  bool get _isMutatingQueue => _mutatingQueueDepth > 0;

  /// Serializes all playlist-mutating and index-jumping operations on `_player`
  /// so concurrent `just_audio` mutations never interleave or race.
  Future<T> _runPlaylistMutation<T>(Future<T> Function() fn) {
    final prev = _mutationTail;
    final completer = Completer<void>();
    _mutationTail = completer.future;

    Future<T> run() async {
      try {
        await prev;
      } catch (_) {
        // Previous mutation failed; still run subsequent queued mutations.
      }
      _mutatingQueueDepth++;
      try {
        return await fn();
      } finally {
        _mutatingQueueDepth--;
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    }

    return run();
  }

  ja.AudioPlayer get _player => _handler.player;

  double _currentReplayGainScale({
    int? index,
    List<PlaybackTrackSource>? sourcesOverride,
  }) {
    final srcs = sourcesOverride ?? _sources;
    final idx = index ?? currentIndex;
    final info = (idx >= 0 && idx < srcs.length)
        ? srcs[idx].track.replayGain
        : null;
    return computeReplayGainScale(
      info,
      _replayGainMode,
      preferAlbum: _preferAlbumReplayGain,
      preAmpDb: _replayGainPreAmpDb,
      fallbackPreAmpDb: _replayGainFallbackPreAmpDb,
      maxScale: (_isAndroid || _isIos) ? kMaxPositiveReplayGainScale : 1.0,
    );
  }

  Future<bool> _applyAndroidLoudnessEnhancer(
    ja.AndroidLoudnessEnhancer? enhancer, {
    required bool enabled,
    required double gainDb,
    bool cacheOnPrimary = true,
  }) async {
    if (enhancer == null) return false;
    final unchanged = cacheOnPrimary &&
        _lastSentEnhancerEnabled == enabled &&
        _lastSentEnhancerGainDb != null &&
        (gainDb - _lastSentEnhancerGainDb!).abs() < 0.01;
    if (unchanged) return true;
    try {
      await enhancer.setEnabled(enabled);
      if (enabled) {
        await enhancer.setTargetGain(gainDb);
      }
      if (cacheOnPrimary) {
        _lastSentEnhancerEnabled = enabled;
        _lastSentEnhancerGainDb = gainDb;
      }
      return true;
    } catch (e) {
      _handler._logWarn('[mobile-audio] LoudnessEnhancer update failed: $e');
      return false;
    }
  }

  Future<void> _syncIosAudioDsp({double? replayGainBoostDb}) async {
    if (!_isIos) return;
    final boost = replayGainBoostDb ?? _lastSentIosReplayGainBoostDb;
    _lastSentIosReplayGainBoostDb = boost;
    try {
      await _iosAudioDspChannel.invokeMethod<void>(
        'updateDsp',
        <String, Object?>{
          'eqEnabled': _equalizerConfig.enabled,
          'bandGainsDb': _equalizerConfig.bandGainsDb,
          'preampDb': _equalizerConfig.enabled
              ? _equalizerConfig.preampDb
              : 0.0,
          'replayGainBoostDb': boost,
          'monoDownmix': _dspConfig.monoDownmix,
          'stereoBalance': _dspConfig.stereoBalance,
        },
      );
    } on MissingPluginException {
      // iOS channel not attached (e.g. headless/test environment); ignore.
    } on PlatformException catch (e) {
      _handler._logWarn('[mobile-audio] iOS audio DSP update failed: $e');
    } catch (_) {}
  }

  Future<void> _applySkipSilenceToPlayer(
    ja.AudioPlayer player,
    bool enabled,
  ) async {
    if (!_isAndroid) return;
    try {
      await player.setSkipSilenceEnabled(enabled);
    } catch (e) {
      _handler._logWarn('[mobile-audio] setSkipSilenceEnabled failed: $e');
    }
  }

  Future<void> _applyPitchToPlayer(
    ja.AudioPlayer player,
    double semitones,
  ) async {
    if (!_isAndroid && !_isIos) return;
    final pitch = pitchRatioFromSemitones(semitones);
    try {
      await player.setPitch(pitch);
    } catch (e) {
      _handler._logWarn('[mobile-audio] setPitch failed: $e');
    }
  }

  Future<void> _applyEffectiveVolume({int? index}) async {
    final idx = index ?? currentIndex;
    final rgScale = _currentReplayGainScale(index: idx);
    final double effective;
    if (_isAndroid) {
      final plan = computeAndroidGainPlan(
        userVolume: _userVolume,
        replayGainScale: rgScale,
        crossfadeMultiplier: _crossfadeMultiplier,
        duckMultiplier: _duckMultiplier,
        eqEnabled: _equalizerConfig.enabled,
        eqPreampDb: _equalizerConfig.preampDb,
      );
      effective = plan.playerVolume;
      await _applyAndroidLoudnessEnhancer(
        _handler.androidLoudnessEnhancer,
        enabled: plan.loudnessEnhancerEnabled,
        gainDb: plan.loudnessEnhancerGainDb,
        cacheOnPrimary: true,
      );
    } else if (_isIos) {
      final boostDb = computePositiveReplayGainBoostDb(rgScale);
      if ((boostDb - _lastSentIosReplayGainBoostDb).abs() >= 0.01) {
        unawaited(_syncIosAudioDsp(replayGainBoostDb: boostDb));
      }
      effective =
          (_userVolume *
                  rgScale.clamp(0.0, 1.0) *
                  _crossfadeMultiplier *
                  _duckMultiplier)
              .clamp(0.0, 1.0);
    } else {
      effective =
          (_userVolume *
                  rgScale.clamp(0.0, 1.0) *
                  _crossfadeMultiplier *
                  _duckMultiplier)
              .clamp(0.0, 1.0);
    }
    if (rgScale != _lastLoggedRgScale || idx != _lastLoggedRgIndex) {
      _lastLoggedRgScale = rgScale;
      _lastLoggedRgIndex = idx;
      _handler._logInfo(
        '[mobile-audio] ReplayGain applied '
        '(mode=${_replayGainMode.id}, index=$idx, '
        'scale=${rgScale.toStringAsFixed(3)}, '
        'effectiveVol=${effective.toStringAsFixed(3)})',
      );
    }
    if (_lastSentVolume != null &&
        (effective - _lastSentVolume!).abs() < 1e-4 &&
        !(effective == 0.0 && _lastSentVolume != 0.0) &&
        !(effective == 1.0 && _lastSentVolume != 1.0)) {
      return;
    }
    _lastSentVolume = effective;
    await _player.setVolume(effective);
  }

  void _syncOffsets({String? activeUid}) => _handler.syncSourceOffsetsByUid(
    {for (final s in _sources) s.uid: s.startOffset},
    activeUid: activeUid,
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
  Stream<List<double>> get visualizerBandsStream =>
      _visualizerController.stream;

  @override
  List<AudioOutputDevice> get audioDevices => const [];

  @override
  Stream<List<AudioOutputDevice>> get audioDevicesStream =>
      const Stream.empty();

  @override
  String get selectedAudioDeviceId => AudioOutputDevice.auto.id;

  @override
  bool get supportsRealVisualizer =>
      !kIsWeb &&
      (Platform.isAndroid || Platform.isIOS) &&
      !_visualizerUnavailable;

  @override
  bool get supportsDualDeckCrossfade => true;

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
  int get currentIndex =>
      _gaplessEnabled ? (_player.currentIndex ?? -1) : _logicalIndex;

  @override
  double get volume => _userVolume;

  @override
  bool get isStreamSeekable =>
      _handler._activeStartOffset == Duration.zero &&
      (_player.duration ?? Duration.zero) > Duration.zero;

  @override
  void bindMediaControls({
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
    Future<void> Function(Duration position)? onSeek,
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(int index)? onSkipToQueueItem,
    Future<void> Function(RepeatMode mode)? onSetRepeatMode,
    Future<void> Function(bool enabled)? onSetShuffleMode,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {
    _handler.onPlayRequested = onPlay;
    _handler.onPauseRequested = onPause;
    _handler.onSeekRequested = onSeek;
    _handler.onNextRequested = onNext;
    _handler.onPreviousRequested = onPrevious;
    _handler.onSkipToQueueItemRequested = onSkipToQueueItem;
    _handler.onSetRepeatModeRequested = onSetRepeatMode;
    _handler.onSetShuffleModeRequested = onSetShuffleMode;
    _handler.onSeekBeforeOffset = onSeekBeforeOffset;
  }

  void setBrowseDelegate(AndroidAutoBrowseDelegate? delegate) {
    _handler.setBrowseDelegate(delegate);
  }

  void setOnPrepareRequested(Future<void> Function()? callback) {
    _handler.onPrepareRequested = callback;
  }

  @override
  void setCurrentTrackStarred(bool starred) {
    _handler.setCurrentTrackStarred(starred);
  }

  void updateTrackStarred(String trackId, bool starred) {
    _handler.setTrackStarredOverride(trackId, starred);
  }

  @override
  void setShuffleModeEnabled(bool enabled) {
    _handler.setShuffleModeEnabled(enabled);
  }

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) {
    final gen = ++_playlistGen;
    ++_jumpGen;
    if (!play) {
      ++_playIntentGen;
    }
    final playIntentGen = _playIntentGen;
    return _runPlaylistMutation(() {
      if (gen != _playlistGen) return Future<void>.value();
      return _openPlaylistUnlocked(
        sources,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
        play: play,
        expectedPlaylistGen: gen,
        expectedPlayIntentGen: play ? playIntentGen : null,
      );
    });
  }

  Future<void> _openPlaylistUnlocked(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
    int? expectedPlaylistGen,
    int? expectedPlayIntentGen,
  }) async {
    if (_disposed) return;
    await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
    if (_disposed) return;
    if (sources.isEmpty) {
      _sources.clear();
      _logicalIndex = -1;
      _handler.logicalIndex = -1;
      _handler.resetIndexTracking();
      _handler.clearTrackStarredOverrides();
      _handler.syncSourceOffsetsByUid(const {}, activeUid: '');
      await _player.stop();
      if (_disposed) return;
      await _player.clearAudioSources();
      if (_disposed) return;
      _handler.syncQueueMediaItems(const []);
      return;
    }
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    final prevOffset = _handler._activeStartOffset;
    final nextOffset = sources[safeIdx].startOffset;
    final switchingOffset = prevOffset > Duration.zero || nextOffset > Duration.zero;
    _handler.suppressStreamEvents = true;
    _handler.suppressOffsetSync = true;
    try {
      _handler.resetIndexTracking();
      _handler.clearTrackStarredOverrides();
      if (switchingOffset) {
        await _player.stop();
        if (_disposed) return;
      }
      _sources
        ..clear()
        ..addAll(sources);
      _logicalIndex = safeIdx;
      _handler.logicalIndex = safeIdx;
      _handler.singleItemMode = !_gaplessEnabled;
      _syncOffsets(activeUid: sources[safeIdx].uid);
      final mediaItems = [
        for (final s in sources) _handler.toMediaItem(s),
      ];
      _handler.syncQueueMediaItems(
        sources,
        currentIndex: safeIdx,
        prebuiltItems: mediaItems,
      );
      _handler.setActiveMediaItem(mediaItems[safeIdx]);
      await _applyEffectiveVolume(index: safeIdx);
      if ((_playbackSpeed - 1.0).abs() > 0.001) {
        await _player.setSpeed(_playbackSpeed);
      }
      if (_dspConfig.skipSilence && _isAndroid) {
        await _applySkipSilenceToPlayer(_player, true);
      }
      if (_dspConfig.pitchSemitones.abs() > 0.01 && (_isAndroid || _isIos)) {
        await _applyPitchToPlayer(_player, _dspConfig.pitchSemitones);
      }
      final safeInitialPos =
          (nextOffset > Duration.zero || initialPosition.isNegative)
          ? Duration.zero
          : initialPosition;
      if (_gaplessEnabled) {
        final audioSources = [
          for (var i = 0; i < sources.length; i++)
            _handler.toAudioSource(sources[i], item: mediaItems[i]),
        ];
        await _player
            .setAudioSources(
              audioSources,
              initialIndex: safeIdx,
              initialPosition: safeInitialPos,
              preload: false,
            )
            .timeout(const Duration(seconds: 20));
      } else {
        final singleSource = _handler.toAudioSource(
          sources[safeIdx],
          item: mediaItems[safeIdx],
        );
        await _player
            .setAudioSources(
              [singleSource],
              initialIndex: 0,
              initialPosition: safeInitialPos,
              preload: false,
            )
            .timeout(const Duration(seconds: 20));
        _handler.emitLogicalIndexTransition(safeIdx, sources[safeIdx]);
      }
      if (_disposed) return;
      if (play) {
        if ((expectedPlaylistGen == null ||
                expectedPlaylistGen == _playlistGen) &&
            (expectedPlayIntentGen == null ||
                expectedPlayIntentGen == _playIntentGen)) {
          _requestAndroidNotificationPermissionIfNeeded();
          unawaited(
            _player.play().catchError((Object e) {
              _handler._logWarn('[mobile-audio] Open playlist play failed: $e');
            }),
          );
        }
      } else {
        if (_player.playing) {
          await _player.pause();
        }
        if (!_disposed) {
          _handler._rebroadcastPlaybackState();
        }
      }
    } finally {
      _handler.suppressOffsetSync = false;
      if (!_disposed) {
        _handler.resolveActiveOffsetFromPlayer(
          index: _gaplessEnabled ? safeIdx : 0,
        );
      }
      _handler.suppressStreamEvents = false;
      if (switchingOffset && !_disposed) {
        _handler.emitActivePositionSnapshot();
      }
    }
  }

  bool _handleSingleItemCompleted() {
    if (_gaplessEnabled || _advancingSingleItem || _sources.isEmpty) {
      return false;
    }
    if (_lastSentLoopMode == ja.LoopMode.one) {
      return false;
    }
    var nextIdx = _logicalIndex + 1;
    if (nextIdx >= _sources.length) {
      if (_lastSentLoopMode == ja.LoopMode.all) {
        nextIdx = 0;
      } else {
        return false;
      }
    }
    _advancingSingleItem = true;
    unawaited(
      _advanceSingleItemTo(nextIdx).whenComplete(() {
        _advancingSingleItem = false;
      }),
    );
    return true;
  }

  Future<void> _advanceSingleItemTo(int nextIdx) {
    final myGen = ++_jumpGen;
    final playIntentGen = _playIntentGen;
    return _runPlaylistMutation(() async {
      if (_disposed || myGen != _jumpGen || _gaplessEnabled) return;
      if (nextIdx < 0 || nextIdx >= _sources.length) return;
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      if (_disposed || myGen != _jumpGen || _gaplessEnabled) return;
      if (nextIdx < 0 || nextIdx >= _sources.length) return;
      final src = _sources[nextIdx];
      _logicalIndex = nextIdx;
      _handler.logicalIndex = nextIdx;
      final item = _handler.toMediaItem(src);
      _handler.syncQueueMediaItems(_sources, currentIndex: nextIdx);
      _handler.setActiveMediaItem(item);
      // Apply ReplayGain strictly BEFORE loading & starting the next track.
      await _applyEffectiveVolume(index: nextIdx);
      if (_disposed || myGen != _jumpGen || _gaplessEnabled) return;
      await _player
          .setAudioSources(
            [_handler.toAudioSource(src, item: item)],
            initialIndex: 0,
            initialPosition: Duration.zero,
            preload: false,
          )
          .timeout(const Duration(seconds: 20));
      if (_disposed || myGen != _jumpGen) return;
      _handler.emitLogicalIndexTransition(nextIdx, src);
      if (playIntentGen == _playIntentGen) {
        _requestAndroidNotificationPermissionIfNeeded();
        unawaited(
          _player.play().catchError((Object e) {
            _handler._logWarn('[mobile-audio] Single-item advance play failed: $e');
          }),
        );
      }
    });
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) {
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      _sources.add(source);
      _handler.putSourceOffset(source.uid, source.startOffset);
      if (_gaplessEnabled) {
        await _player.addAudioSource(_handler.toAudioSource(source));
      }
      _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
    });
  }

  @override
  Future<void> appendSources(List<PlaybackTrackSource> sources) {
    if (sources.isEmpty) return Future<void>.value();
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      _sources.addAll(sources);
      final audioSources = <ja.AudioSource>[];
      for (final source in sources) {
        _handler.putSourceOffset(source.uid, source.startOffset);
        if (_gaplessEnabled) {
          audioSources.add(_handler.toAudioSource(source));
        }
      }
      if (_gaplessEnabled) {
        await _player.addAudioSources(audioSources);
      }
      _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
    });
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) {
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      if (!_gaplessEnabled) {
        final clamped = index.clamp(0, _sources.length);
        _sources.insert(clamped, source);
        if (_logicalIndex >= clamped) {
          _logicalIndex++;
          _handler.logicalIndex = _logicalIndex;
        }
        _handler.putSourceOffset(source.uid, source.startOffset);
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
        return;
      }
      final len = _player.audioSources.length;
      final clamped = index.clamp(0, len);
      _sources.insert(clamped.clamp(0, _sources.length), source);
      _handler.putSourceOffset(source.uid, source.startOffset);
      await _player.insertAudioSource(clamped, _handler.toAudioSource(source));
      _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
    });
  }

  @override
  Future<void> insertSources(
    int index,
    List<PlaybackTrackSource> sources,
  ) {
    if (sources.isEmpty) return Future<void>.value();
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      if (!_gaplessEnabled) {
        final clamped = index.clamp(0, _sources.length);
        _sources.insertAll(clamped, sources);
        if (_logicalIndex >= clamped) {
          _logicalIndex += sources.length;
          _handler.logicalIndex = _logicalIndex;
        }
        for (final source in sources) {
          _handler.putSourceOffset(source.uid, source.startOffset);
        }
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
        return;
      }
      final len = _player.audioSources.length;
      final clamped = index.clamp(0, len);
      _sources.insertAll(clamped.clamp(0, _sources.length), sources);
      final audioSources = <ja.AudioSource>[];
      for (final source in sources) {
        _handler.putSourceOffset(source.uid, source.startOffset);
        audioSources.add(_handler.toAudioSource(source));
      }
      await _player.insertAudioSources(clamped, audioSources);
      _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
    });
  }

  @override
  Future<void> removeSourceAt(int index) {
    final gen = _playlistGen;
    final playIntentGen = _playIntentGen;
    return _runPlaylistMutation(() async {
      if (_disposed || gen != _playlistGen) return;
      if (!_gaplessEnabled) {
        if (index < 0 || index >= _sources.length) return;
        final removed = _sources.removeAt(index);
        _handler.removeSourceOffset(removed.uid);
        if (_sources.isEmpty) {
          _logicalIndex = -1;
          _handler.logicalIndex = -1;
          await _player.stop();
          if (_disposed || gen != _playlistGen) return;
          await _player.clearAudioSources();
          if (_disposed || gen != _playlistGen) return;
        } else if (index < _logicalIndex) {
          _logicalIndex--;
          _handler.logicalIndex = _logicalIndex;
        } else if (index == _logicalIndex) {
          _logicalIndex = _logicalIndex.clamp(0, _sources.length - 1);
          _handler.logicalIndex = _logicalIndex;
          final wasPlaying = _player.playing;
          final nextSrc = _sources[_logicalIndex];
          await _applyEffectiveVolume(index: _logicalIndex);
          if (_disposed || gen != _playlistGen) return;
          await _player.setAudioSources(
            [_handler.toAudioSource(nextSrc)],
            initialIndex: 0,
            initialPosition: Duration.zero,
            preload: false,
          );
          if (_disposed || gen != _playlistGen) return;
          _handler.emitLogicalIndexTransition(_logicalIndex, nextSrc);
          if (wasPlaying && playIntentGen == _playIntentGen) {
            unawaited(_player.play().catchError((Object _) {}));
          }
        }
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
        return;
      }
      if (index < 0 || index >= _player.audioSources.length) return;
      _handler.suppressOffsetSync = true;
      try {
        if (index < _sources.length) {
          final removed = _sources.removeAt(index);
          _handler.removeSourceOffset(removed.uid);
        }
        await _player.removeAudioSourceAt(index);
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
      } finally {
        _handler.suppressOffsetSync = false;
        _handler.resolveActiveOffsetFromPlayer();
      }
    });
  }

  @override
  Future<void> moveSource(int oldIndex, int targetIndex) {
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      if (!_gaplessEnabled) {
        if (oldIndex < 0 ||
            oldIndex >= _sources.length ||
            targetIndex < 0 ||
            targetIndex >= _sources.length ||
            oldIndex == targetIndex) {
          return;
        }
        final moved = _sources.removeAt(oldIndex);
        _sources.insert(targetIndex, moved);
        if (_logicalIndex == oldIndex) {
          _logicalIndex = targetIndex;
        } else if (oldIndex < _logicalIndex && targetIndex >= _logicalIndex) {
          _logicalIndex--;
        } else if (oldIndex > _logicalIndex && targetIndex <= _logicalIndex) {
          _logicalIndex++;
        }
        _handler.logicalIndex = _logicalIndex;
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
        _syncOffsets();
        return;
      }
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
      _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
      _syncOffsets();
    });
  }

  @override
  Future<void> clearAfter(int index) {
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      if (!_gaplessEnabled) {
        if (index + 1 < _sources.length) {
          for (var i = index + 1; i < _sources.length; i++) {
            _handler.removeSourceOffset(_sources[i].uid);
          }
          _sources.removeRange(index + 1, _sources.length);
          if (_logicalIndex >= _sources.length) {
            _logicalIndex = _sources.length - 1;
            _handler.logicalIndex = _logicalIndex;
          }
          _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
          _syncOffsets();
        }
        return;
      }
      final len = _player.audioSources.length;
      if (index + 1 < len) {
        if (index + 1 < _sources.length) {
          for (var i = index + 1; i < _sources.length; i++) {
            _handler.removeSourceOffset(_sources[i].uid);
          }
          _sources.removeRange(index + 1, _sources.length);
        }
        await _player.removeAudioSourceRange(index + 1, len);
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
        _syncOffsets();
      }
    });
  }

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) {
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      if (!_gaplessEnabled) {
        if (index < 0 || index >= _sources.length) return;
        if (index == _logicalIndex && playing) return;
        final prev = _sources[index];
        if (prev.uid != source.uid) {
          _handler.removeSourceOffset(prev.uid);
        }
        _sources[index] = source;
        _handler.putSourceOffset(source.uid, source.startOffset);
        if (index == _logicalIndex) {
          await _player.setAudioSources(
            [_handler.toAudioSource(source)],
            initialIndex: 0,
            initialPosition: Duration.zero,
            preload: false,
          );
        }
        _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
        _syncOffsets();
        return;
      }
      final len = _player.audioSources.length;
      if (index < 0 || index >= len) return;
      if (index == currentIndex && playing) return;
      if (index < _sources.length) {
        final prev = _sources[index];
        if (prev.uid != source.uid) {
          _handler.removeSourceOffset(prev.uid);
        }
        _sources[index] = source;
      }
      _handler.putSourceOffset(source.uid, source.startOffset);
      final next = _handler.toAudioSource(source);
      await _player.insertAudioSource(index, next);
      await _player.removeAudioSourceAt(index + 1);
      _handler.syncQueueMediaItems(_sources, currentIndex: currentIndex);
      _syncOffsets();
    });
  }

  @override
  Future<void> updateTrackMetadata(int index, Track track) {
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen) return;
      if (index < 0 || index >= _sources.length) return;
      final prev = _sources[index];
      _sources[index] = PlaybackTrackSource(
        uid: prev.uid,
        track: track,
        uri: prev.uri,
        quality: prev.quality,
        startOffset: prev.startOffset,
        localPath: prev.localPath,
        localCoverPath: prev.localCoverPath,
      );
      if (index == currentIndex) {
        await _applyEffectiveVolume(index: index);
      }
    });
  }

  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) {
    final gen = ++_playlistGen;
    ++_jumpGen;
    final playIntentGen = _playIntentGen;
    return _runPlaylistMutation(() async {
      if (gen != _playlistGen || _disposed) return;
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      if (gen != _playlistGen || _disposed) return;
      final len = _player.audioSources.length;
      final oldIdx = currentIndex;
      if (nextSources.isEmpty) {
        await _openPlaylistUnlocked(
          nextSources,
          initialIndex: nextCurrentIndex,
          play: false,
          expectedPlaylistGen: gen,
          expectedPlayIntentGen: playIntentGen,
        );
        return;
      }
      final safeNextIdx = nextCurrentIndex.clamp(0, nextSources.length - 1);
      if (!_gaplessEnabled) {
        if (len == 0 || oldIdx < 0 || oldIdx >= _sources.length) {
          await _openPlaylistUnlocked(
            nextSources,
            initialIndex: nextCurrentIndex,
            play: _player.playing,
            expectedPlaylistGen: gen,
            expectedPlayIntentGen: playIntentGen,
          );
          return;
        }
        _sources
          ..clear()
          ..addAll(nextSources);
        _logicalIndex = safeNextIdx;
        _handler.logicalIndex = safeNextIdx;
        _syncOffsets(activeUid: nextSources[safeNextIdx].uid);
        _handler.syncQueueMediaItems(nextSources, currentIndex: safeNextIdx);
        await _applyEffectiveVolume(index: safeNextIdx);
        return;
      }
      if (len == 0 || oldIdx < 0 || oldIdx >= len) {
        await _openPlaylistUnlocked(
          nextSources,
          initialIndex: nextCurrentIndex,
          play: _player.playing,
          expectedPlaylistGen: gen,
          expectedPlayIntentGen: playIntentGen,
        );
        return;
      }
      _handler.suppressOffsetSync = true;
      try {
        _sources
          ..clear()
          ..addAll(nextSources);
        _syncOffsets(activeUid: nextSources[safeNextIdx].uid);
        if (oldIdx + 1 < len) {
          await _player.removeAudioSourceRange(oldIdx + 1, len);
        }
        if (oldIdx > 0) {
          await _player.removeAudioSourceRange(0, oldIdx);
        }
        final mediaItems = [
          for (final s in nextSources) _handler.toMediaItem(s),
        ];
        if (safeNextIdx > 0) {
          await _player.insertAudioSources(0, [
            for (var i = 0; i < safeNextIdx; i++)
              _handler.toAudioSource(nextSources[i], item: mediaItems[i]),
          ]);
        }
        if (safeNextIdx + 1 < nextSources.length) {
          await _player.addAudioSources([
            for (var i = safeNextIdx + 1; i < nextSources.length; i++)
              _handler.toAudioSource(nextSources[i], item: mediaItems[i]),
          ]);
        }
        _handler.syncQueueMediaItems(
          nextSources,
          currentIndex: safeNextIdx,
          prebuiltItems: mediaItems,
        );
      } finally {
        _handler.suppressOffsetSync = false;
        if (!_disposed) {
          _syncOffsets(activeUid: nextSources[safeNextIdx].uid);
          await _applyEffectiveVolume(index: safeNextIdx);
        }
      }
    });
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
    if (_disposed || sources.isEmpty || isCancelled?.call() == true) {
      return false;
    }
    final playIntentGen = _playIntentGen;
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    _handler._logInfo(
      '[mobile-audio] Handoff started '
      '(index=$safeIdx/${sources.length}, pos=${streamPosition.inSeconds}s)',
    );
    final standbyEq = _isAndroid ? ja.AndroidEqualizer() : null;
    final standbyEnhancer = _isAndroid ? ja.AndroidLoudnessEnhancer() : null;
    final standbyEffects = <ja.AndroidAudioEffect>[
      ?standbyEq,
      ?standbyEnhancer,
    ];
    final standby = ja.AudioPlayer(
      audioPipeline: standbyEffects.isNotEmpty
          ? ja.AudioPipeline(androidAudioEffects: standbyEffects)
          : null,
      audioLoadConfiguration: KikiteMobileAudioHandler.loadConfig,
      handleInterruptions: false,
      androidApplyAudioAttributes: true,
      handleAudioSessionActivation: true,
    );
    if (standbyEq != null) {
      unawaited(
        standbyEq.setEnabled(_equalizerConfig.enabled).catchError((_) {}),
      );
    }
    try {
      await standby.setLoopMode(_player.loopMode);
      await standby.setVolume(0.0);
      if ((_playbackSpeed - 1.0).abs() > 0.001) {
        await standby.setSpeed(_playbackSpeed);
      }
      if (_dspConfig.skipSilence && _isAndroid) {
        await _applySkipSilenceToPlayer(standby, true);
      }
      if (_dspConfig.pitchSemitones.abs() > 0.01 && (_isAndroid || _isIos)) {
        await _applyPitchToPlayer(standby, _dspConfig.pitchSemitones);
      }
      final mediaItems = [
        for (final s in sources) _handler.toMediaItem(s),
      ];
      final gaplessAtStart = _gaplessEnabled;
      if (gaplessAtStart) {
        final audioSources = [
          for (var i = 0; i < sources.length; i++)
            _handler.toAudioSource(sources[i], item: mediaItems[i]),
        ];
        await standby
            .setAudioSources(
              audioSources,
              initialIndex: safeIdx,
              initialPosition: streamPosition,
            )
            .timeout(const Duration(seconds: 15));
      } else {
        await standby
            .setAudioSources(
              [_handler.toAudioSource(sources[safeIdx], item: mediaItems[safeIdx])],
              initialIndex: 0,
              initialPosition: streamPosition,
            )
            .timeout(const Duration(seconds: 15));
      }

      if (standby.processingState != ja.ProcessingState.ready) {
        await standby.processingStateStream
            .firstWhere(
              (s) =>
                  s == ja.ProcessingState.ready ||
                  s == ja.ProcessingState.completed ||
                  _disposed ||
                  isCancelled?.call() == true,
            )
            .timeout(const Duration(seconds: 15));
      }
      if (_disposed ||
          isCancelled?.call() == true ||
          standby.processingState == ja.ProcessingState.idle) {
        _handler._logWarn(
          '[mobile-audio] Handoff cancelled/idle before swap (index=$safeIdx)',
        );
        await standby.dispose();
        return false;
      }

      if (handoffAt != null && play && _player.playing) {
        final targetMargin = handoffAt - const Duration(milliseconds: 45);
        final actualNow = position;
        if (actualNow < targetMargin) {
          final waitLimit =
              (handoffAt - actualNow) + const Duration(milliseconds: 900);
          await positionStream
              .firstWhere(
                (p) =>
                    p >= targetMargin ||
                    !_player.playing ||
                    _disposed ||
                    isCancelled?.call() == true,
              )
              .timeout(waitLimit, onTimeout: () => position);
        } else if (sources[safeIdx].startOffset > Duration.zero &&
            actualNow > handoffAt + const Duration(seconds: 2)) {
          _handler._logWarn(
            '[mobile-audio] Aborting stale transcoded handoff '
            '(actualNow=${actualNow.inMilliseconds}ms, '
            'handoffAt=${handoffAt.inMilliseconds}ms, index=$safeIdx)',
          );
          await standby.stop();
          await standby.dispose();
          return false;
        } else if (sources[safeIdx].startOffset == Duration.zero) {
          final drift = actualNow - streamPosition;
          if (drift > const Duration(milliseconds: 350)) {
            await standby.seek(actualNow);
          }
        }
      }

      if (_disposed || isCancelled?.call() == true) {
        _handler._logWarn(
          '[mobile-audio] Handoff cancelled after wait (index=$safeIdx)',
        );
        await standby.dispose();
        return false;
      }

      var standbyConsumedBySwap = false;
      final swapped = await _runPlaylistMutation(() async {
        if (_disposed ||
            isCancelled?.call() == true ||
            _gaplessEnabled != gaplessAtStart) {
          return false;
        }
        final standbyRgScale = _currentReplayGainScale(
          index: safeIdx,
          sourcesOverride: sources,
        );
        final double standbyVol;
        bool? enhancerEnabled;
        double? enhancerGainDb;
        var enhancerApplied = false;
        if (_isAndroid) {
          final plan = computeAndroidGainPlan(
            userVolume: _userVolume,
            replayGainScale: standbyRgScale,
            crossfadeMultiplier: _crossfadeMultiplier,
            duckMultiplier: _duckMultiplier,
            eqEnabled: _equalizerConfig.enabled,
            eqPreampDb: _equalizerConfig.preampDb,
          );
          enhancerEnabled = plan.loudnessEnhancerEnabled;
          enhancerGainDb = plan.loudnessEnhancerGainDb;
          standbyVol = plan.playerVolume;
          enhancerApplied = await _applyAndroidLoudnessEnhancer(
            standbyEnhancer,
            enabled: plan.loudnessEnhancerEnabled,
            gainDb: plan.loudnessEnhancerGainDb,
            cacheOnPrimary: false,
          );
        } else {
          standbyVol =
              (_userVolume *
                      standbyRgScale.clamp(0.0, 1.0) *
                      _crossfadeMultiplier *
                      _duckMultiplier)
                  .clamp(0.0, 1.0);
        }
        await standby.setLoopMode(_lastSentLoopMode);
        await standby.setVolume(standbyVol);
        if (_disposed || isCancelled?.call() == true) {
          return false;
        }
        await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
        if (_disposed ||
            isCancelled?.call() == true ||
            (play && playIntentGen != _playIntentGen)) {
          return false;
        }
        final activeStillPlaying = play && _player.playing;
        standbyConsumedBySwap = true;
        final didSwap = await _handler.swapToPreparedPlayer(
          standby,
          List<PlaybackTrackSource>.unmodifiable(sources),
          activeIndex: safeIdx,
          shouldPlay: activeStillPlaying,
          prebuiltItems: mediaItems,
          equalizer: standbyEq,
          loudnessEnhancer: standbyEnhancer,
          targetVolume: standbyVol,
          isCancelled: () =>
              _disposed ||
              isCancelled?.call() == true ||
              (activeStillPlaying && playIntentGen != _playIntentGen),
        );
        if (!didSwap) {
          return false;
        }
        _sources
          ..clear()
          ..addAll(sources);
        _logicalIndex = safeIdx;
        if (_isAndroid) {
          if (enhancerApplied) {
            _lastSentEnhancerEnabled = enhancerEnabled;
            _lastSentEnhancerGainDb = enhancerGainDb;
          } else {
            _lastSentEnhancerEnabled = null;
            _lastSentEnhancerGainDb = null;
          }
        }
        if (standbyEq != null) {
          unawaited(_applyEqualizerToCurrentLocked(_equalizerGeneration));
        }
        _lastSentVolume = standbyVol;
        if (_visualizerEnabled && !kIsWeb && Platform.isAndroid) {
          final gen = _visualizerGeneration;
          unawaited(
            _enqueueVisualizerOp(
              () => _bindAndroidSessionForVisualizerLocked(gen),
            ),
          );
        }
        _handler._logInfo(
          '[mobile-audio] Handoff completed -> swapped to standby player '
          '(index=$safeIdx, play=$activeStillPlaying)',
        );
        return true;
      });
      if (!swapped) {
        _handler._logWarn(
          '[mobile-audio] Handoff cancelled at swap (index=$safeIdx)',
        );
        if (!standbyConsumedBySwap) {
          await standby.dispose();
        }
        return false;
      }
      return true;
    } catch (e) {
      _handler._logWarn('[mobile-audio] Handoff failed: $e');
      unawaited(
        standby.dispose().catchError((Object disposeErr) {
          // Ignore teardown error from aborted standby player.
          _handler._logWarn(
            '[mobile-audio] Standby dispose failed: $disposeErr',
          );
        }),
      );
      return false;
    }
  }

  Future<void> _applyStandbyEffectiveVolume() async {
    final standby = _crossfadePlayer;
    if (standby == null) return;
    final idx = _crossfadeIndex;
    final rgScale = _currentReplayGainScale(
      index: idx,
      sourcesOverride: _crossfadeSources,
    );
    final double vol;
    if (_isAndroid) {
      final plan = computeAndroidGainPlan(
        userVolume: _userVolume,
        replayGainScale: rgScale,
        crossfadeMultiplier: _crossfadeStandbyMultiplier,
        duckMultiplier: _duckMultiplier,
        eqEnabled: _equalizerConfig.enabled,
        eqPreampDb: _equalizerConfig.preampDb,
      );
      vol = plan.playerVolume;
      await _applyAndroidLoudnessEnhancer(
        _crossfadeLoudnessEnhancer,
        enabled: plan.loudnessEnhancerEnabled,
        gainDb: plan.loudnessEnhancerGainDb,
        cacheOnPrimary: false,
      );
    } else {
      vol =
          (_userVolume *
                  rgScale.clamp(0.0, 1.0) *
                  _crossfadeStandbyMultiplier *
                  _duckMultiplier)
              .clamp(0.0, 1.0);
    }
    if (_lastSentStandbyVolume != null &&
        (vol - _lastSentStandbyVolume!).abs() < 1e-4 &&
        !(vol == 0.0 && _lastSentStandbyVolume != 0.0) &&
        !(vol == 1.0 && _lastSentStandbyVolume != 1.0)) {
      return;
    }
    _lastSentStandbyVolume = vol;
    await standby.setVolume(vol);
  }

  Future<void> _disposeCrossfadeStandbyUnlocked({bool bumpGen = false}) async {
    if (bumpGen) {
      ++_crossfadePrepareGen;
    }
    final standby = _crossfadePlayer;
    _crossfadePlayer = null;
    _crossfadeEqualizer = null;
    _crossfadeLoudnessEnhancer = null;
    _crossfadeSources = const [];
    _crossfadeIndex = -1;
    _crossfadeStandbyMultiplier = 0.0;
    _lastSentStandbyVolume = null;
    if (standby != null) {
      try {
        await standby.pause();
      } catch (_) {}
      try {
        await standby.dispose();
      } catch (_) {}
    }
  }

  @override
  Future<bool> prepareCrossfadeDeck(
    List<PlaybackTrackSource> sources, {
    required int nextIndex,
  }) async {
    if (_disposed ||
        sources.isEmpty ||
        nextIndex < 0 ||
        nextIndex >= sources.length) {
      return false;
    }
    final myGen = ++_crossfadePrepareGen;
    await _disposeCrossfadeStandbyUnlocked();
    if (_disposed || myGen != _crossfadePrepareGen) {
      return false;
    }

    final standbyEq = (_standbyPlayerFactory == null && _isAndroid)
        ? ja.AndroidEqualizer()
        : null;
    final standbyEnhancer = (_standbyPlayerFactory == null && _isAndroid)
        ? ja.AndroidLoudnessEnhancer()
        : null;
    final standbyEffects = <ja.AndroidAudioEffect>[
      ?standbyEq,
      ?standbyEnhancer,
    ];
    final standby =
        _standbyPlayerFactory?.call() ??
        ja.AudioPlayer(
          audioPipeline: standbyEffects.isNotEmpty
              ? ja.AudioPipeline(androidAudioEffects: standbyEffects)
              : null,
          audioLoadConfiguration: KikiteMobileAudioHandler.loadConfig,
          handleInterruptions: false,
          androidApplyAudioAttributes: true,
          handleAudioSessionActivation: false,
        );
    try {
      await standby.setLoopMode(_lastSentLoopMode);
      // Configure ReplayGain / LoudnessEnhancer and silent initial volume
      // strictly BEFORE opening or starting standby playback.
      await standby.setVolume(0.0);
      if (standbyEq != null) {
        unawaited(
          standbyEq.setEnabled(_equalizerConfig.enabled).catchError((_) {}),
        );
      }
      if (standbyEnhancer != null) {
        final nextRgScale = _currentReplayGainScale(
          index: nextIndex,
          sourcesOverride: sources,
        );
        final plan = computeAndroidGainPlan(
          userVolume: _userVolume,
          replayGainScale: nextRgScale,
          crossfadeMultiplier: 0.0,
          duckMultiplier: _duckMultiplier,
          eqEnabled: _equalizerConfig.enabled,
          eqPreampDb: _equalizerConfig.preampDb,
        );
        await _applyAndroidLoudnessEnhancer(
          standbyEnhancer,
          enabled: plan.loudnessEnhancerEnabled,
          gainDb: plan.loudnessEnhancerGainDb,
          cacheOnPrimary: false,
        );
      }
      if ((_playbackSpeed - 1.0).abs() > 0.001) {
        await standby.setSpeed(_playbackSpeed);
      }
      if (_dspConfig.skipSilence && _isAndroid) {
        await _applySkipSilenceToPlayer(standby, true);
      }
      if (_dspConfig.pitchSemitones.abs() > 0.01 && (_isAndroid || _isIos)) {
        await _applyPitchToPlayer(standby, _dspConfig.pitchSemitones);
      }

      final mediaItems = [
        for (final s in sources) _handler.toMediaItem(s),
      ];
      if (_gaplessEnabled) {
        final audioSources = [
          for (var i = 0; i < sources.length; i++)
            _handler.toAudioSource(sources[i], item: mediaItems[i]),
        ];
        await standby
            .setAudioSources(
              audioSources,
              initialIndex: nextIndex,
              initialPosition: Duration.zero,
              preload: true,
            )
            .timeout(const Duration(seconds: 15));
      } else {
        await standby
            .setAudioSources(
              [
                _handler.toAudioSource(
                  sources[nextIndex],
                  item: mediaItems[nextIndex],
                ),
              ],
              initialIndex: 0,
              initialPosition: Duration.zero,
              preload: true,
            )
            .timeout(const Duration(seconds: 15));
      }

      if (!_disposed &&
          standby.processingState != ja.ProcessingState.ready &&
          myGen == _crossfadePrepareGen) {
        await standby.processingStateStream
            .firstWhere(
              (s) =>
                  s == ja.ProcessingState.ready ||
                  s == ja.ProcessingState.completed ||
                  _disposed ||
                  myGen != _crossfadePrepareGen,
            )
            .timeout(
              const Duration(seconds: 10),
              onTimeout: () => standby.processingState,
            );
      }
      if (_disposed || myGen != _crossfadePrepareGen) {
        unawaited(standby.dispose().catchError((Object _) {}));
        return false;
      }
      if (standbyEq != null && _equalizerConfig.enabled) {
        unawaited(
          standbyEq.parameters
              .then((p) => applyEqualizerToAndroidParams(p, _equalizerConfig))
              .catchError((Object _) {}),
        );
      }
      _crossfadePlayer = standby;
      _crossfadeEqualizer = standbyEq;
      _crossfadeLoudnessEnhancer = standbyEnhancer;
      _crossfadeSources = List<PlaybackTrackSource>.of(sources);
      _crossfadeIndex = nextIndex;
      _crossfadeStandbyMultiplier = 0.0;
      _lastSentStandbyVolume = 0.0;
      _handler._logInfo(
        '[mobile-audio] Crossfade standby deck ready '
        '(index=$nextIndex/${sources.length})',
      );
      return true;
    } catch (e) {
      _handler._logWarn('[mobile-audio] Crossfade standby prepare failed: $e');
      unawaited(standby.dispose().catchError((Object _) {}));
      return false;
    }
  }

  @override
  Future<bool> startCrossfadeOverlap({
    double outgoingMultiplier = 1.0,
    double incomingMultiplier = 0.0,
  }) async {
    final standby = _crossfadePlayer;
    if (_disposed || standby == null) return false;
    final playIntentGen = _playIntentGen;
    // Apply ReplayGain + initial overlap gains BEFORE starting standby playback.
    await setDualDeckCrossfadeMultipliers(
      outgoingMultiplier: outgoingMultiplier,
      incomingMultiplier: incomingMultiplier,
    );
    if (_disposed ||
        playIntentGen != _playIntentGen ||
        !identical(_crossfadePlayer, standby)) {
      return false;
    }
    unawaited(
      standby.play().catchError((Object e) {
        _handler._logWarn('[mobile-audio] Crossfade standby play failed: $e');
      }),
    );
    return true;
  }

  @override
  Future<void> setDualDeckCrossfadeMultipliers({
    required double outgoingMultiplier,
    required double incomingMultiplier,
  }) async {
    _crossfadeMultiplier =
        outgoingMultiplier.isFinite ? outgoingMultiplier.clamp(0.0, 1.0) : 1.0;
    _crossfadeStandbyMultiplier =
        incomingMultiplier.isFinite ? incomingMultiplier.clamp(0.0, 1.0) : 0.0;
    await Future.wait<void>([
      _applyEffectiveVolume(),
      _applyStandbyEffectiveVolume(),
    ]);
  }

  @override
  Future<bool> commitCrossfadeSwap() async {
    if (_disposed || _crossfadePlayer == null) return false;
    ++_jumpGen;
    final playIntentGen = _playIntentGen;
    return _runPlaylistMutation(() async {
      if (_disposed || playIntentGen != _playIntentGen) {
        await _disposeCrossfadeStandbyUnlocked();
        return false;
      }
      final standby = _crossfadePlayer;
      if (standby == null) return false;
      final standbyEq = _crossfadeEqualizer;
      final standbyEnhancer = _crossfadeLoudnessEnhancer;
      final nextSources = _crossfadeSources;
      final nextIdx = nextSources.isEmpty
          ? 0
          : _crossfadeIndex.clamp(0, nextSources.length - 1);

      _crossfadePlayer = null;
      _crossfadeEqualizer = null;
      _crossfadeLoudnessEnhancer = null;
      _crossfadeSources = const [];
      _crossfadeIndex = -1;
      _crossfadeStandbyMultiplier = 0.0;
      _lastSentStandbyVolume = null;

      var swapped = false;
      try {
        final targetSources = nextSources.isNotEmpty
            ? nextSources
            : List<PlaybackTrackSource>.of(_sources);
        final nextRgScale = _currentReplayGainScale(
          index: nextIdx,
          sourcesOverride: targetSources,
        );
        final double targetVol;
        bool? enhancerEnabled;
        double? enhancerGainDb;
        var enhancerApplied = false;
        if (_isAndroid) {
          final plan = computeAndroidGainPlan(
            userVolume: _userVolume,
            replayGainScale: nextRgScale,
            crossfadeMultiplier: 1.0,
            duckMultiplier: _duckMultiplier,
            eqEnabled: _equalizerConfig.enabled,
            eqPreampDb: _equalizerConfig.preampDb,
          );
          enhancerEnabled = plan.loudnessEnhancerEnabled;
          enhancerGainDb = plan.loudnessEnhancerGainDb;
          targetVol = plan.playerVolume;
          enhancerApplied = await _applyAndroidLoudnessEnhancer(
            standbyEnhancer,
            enabled: plan.loudnessEnhancerEnabled,
            gainDb: plan.loudnessEnhancerGainDb,
            cacheOnPrimary: false,
          );
        } else {
          targetVol =
              (_userVolume * nextRgScale.clamp(0.0, 1.0) * _duckMultiplier)
                  .clamp(0.0, 1.0);
        }

        final mediaItems = [
          for (final s in targetSources) _handler.toMediaItem(s),
        ];
        await standby.setLoopMode(_lastSentLoopMode);
        if (_disposed || playIntentGen != _playIntentGen) {
          unawaited(standby.dispose().catchError((Object _) {}));
          return false;
        }
        swapped = await _handler.swapToPreparedPlayer(
          standby,
          List<PlaybackTrackSource>.unmodifiable(targetSources),
          activeIndex: nextIdx,
          shouldPlay: true,
          prebuiltItems: mediaItems,
          equalizer: standbyEq,
          loudnessEnhancer: standbyEnhancer,
          targetVolume: targetVol,
          isCancelled: () => _disposed || playIntentGen != _playIntentGen,
        );
        if (!swapped) {
          return false;
        }
        if (nextSources.isNotEmpty) {
          _sources
            ..clear()
            ..addAll(nextSources);
        }
        _logicalIndex = nextIdx;
        _crossfadeMultiplier = 1.0;
        _lastSentVolume = targetVol;
        if (_isAndroid) {
          if (enhancerApplied) {
            _lastSentEnhancerEnabled = enhancerEnabled;
            _lastSentEnhancerGainDb = enhancerGainDb;
          } else {
            _lastSentEnhancerEnabled = null;
            _lastSentEnhancerGainDb = null;
          }
        } else if (_isIos) {
          final boostDb = computePositiveReplayGainBoostDb(nextRgScale);
          unawaited(_syncIosAudioDsp(replayGainBoostDb: boostDb));
        }
        if (standbyEq != null) {
          unawaited(_applyEqualizerToCurrentLocked(_equalizerGeneration));
        }
        if (!_gaplessEnabled && nextIdx >= 0 && nextIdx < _sources.length) {
          _handler.emitLogicalIndexTransition(nextIdx, _sources[nextIdx]);
        }
        if (_visualizerEnabled && _isAndroid) {
          final gen = _visualizerGeneration;
          unawaited(
            _enqueueVisualizerOp(
              () => _bindAndroidSessionForVisualizerLocked(gen),
            ),
          );
        }
        _handler._logInfo(
          '[mobile-audio] Dual-deck crossfade swap completed (index=$nextIdx)',
        );
        return true;
      } catch (e, st) {
        _handler._logWarn(
          '[mobile-audio] Dual-deck crossfade swap failed: $e\n$st',
        );
        if (!swapped) {
          unawaited(standby.dispose().catchError((Object _) {}));
        }
        return false;
      }
    });
  }

  @override
  Future<void> cancelCrossfadeDeck({double crossfadeMultiplier = 1.0}) async {
    await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
    await setCrossfadeMultiplier(crossfadeMultiplier);
  }

  @override
  Future<void> jumpToIndex(int index, {bool? play}) {
    final myGen = ++_jumpGen;
    if (play == false) {
      ++_playIntentGen;
    }
    final playIntentGen = _playIntentGen;
    return _runPlaylistMutation(() async {
      if (_disposed || myGen != _jumpGen) return;
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      if (_disposed || myGen != _jumpGen) return;
      if (!_gaplessEnabled) {
        if (index < 0 || index >= _sources.length) return;
        final src = _sources[index];
        _logicalIndex = index;
        _handler.logicalIndex = index;
        final item = _handler.toMediaItem(src);
        _handler.syncQueueMediaItems(_sources, currentIndex: index);
        _handler.setActiveMediaItem(item);
        await _applyEffectiveVolume(index: index);
        if (_disposed || myGen != _jumpGen) return;
        await _player
            .setAudioSources(
              [_handler.toAudioSource(src, item: item)],
              initialIndex: 0,
              initialPosition: Duration.zero,
              preload: false,
            )
            .timeout(const Duration(seconds: 20));
        if (_disposed || myGen != _jumpGen) return;
        _handler.emitLogicalIndexTransition(index, src);
        if (play == true && !_player.playing) {
          if (playIntentGen == _playIntentGen) {
            _requestAndroidNotificationPermissionIfNeeded();
            unawaited(
              _player.play().catchError((Object e) {
                _handler._logWarn('[mobile-audio] Jump play failed: $e');
              }),
            );
          }
        } else if (play == false && _player.playing) {
          await _player.pause();
        }
        return;
      }
      if (index < 0 || index >= _player.audioSources.length) return;
      if (_player.processingState == ja.ProcessingState.loading) {
        try {
          await _player.processingStateStream
              .firstWhere((s) => s != ja.ProcessingState.loading)
              .timeout(const Duration(milliseconds: 120));
        } catch (_) {
          // Proceed with seek even if loading did not settle within 120ms.
        }
      }
      if (myGen != _jumpGen || _disposed) return;
      if (index < 0 || index >= _player.audioSources.length) return;
      await _applyEffectiveVolume(index: index);
      if (myGen != _jumpGen || _disposed) return;
      await _player.seek(Duration.zero, index: index);
      if (myGen != _jumpGen || _disposed) return;
      if (_player.currentIndex != index &&
          index >= 0 &&
          index < _player.audioSources.length) {
        await _player.seek(Duration.zero, index: index);
      }
      if (myGen != _jumpGen || _disposed) return;
      if (play == true && !_player.playing) {
        if (playIntentGen == _playIntentGen) {
          _requestAndroidNotificationPermissionIfNeeded();
          unawaited(
            _player.play().catchError((Object e) {
              _handler._logWarn('[mobile-audio] Jump play failed: $e');
            }),
          );
        }
      } else if (play == false && _player.playing) {
        await _player.pause();
      }
    });
  }

  @override
  Future<void> play() async {
    final playIntentGen = _playIntentGen;
    _handler.clearPlayInterrupted();
    _requestAndroidNotificationPermissionIfNeeded();
    if (_player.processingState == ja.ProcessingState.idle &&
        _sources.isNotEmpty) {
      final gen = _playlistGen;
      final reopened = await _runPlaylistMutation<bool>(() async {
        if (_disposed ||
            gen != _playlistGen ||
            playIntentGen != _playIntentGen ||
            _player.processingState != ja.ProcessingState.idle ||
            _sources.isEmpty) {
          return false;
        }
        try {
          if (_player.audioSources.isNotEmpty) {
            await _player.load().timeout(const Duration(seconds: 15));
            return false;
          } else {
            final safeIdx = currentIndex.clamp(0, _sources.length - 1);
            await _openPlaylistUnlocked(
              List<PlaybackTrackSource>.of(_sources),
              initialIndex: safeIdx,
              play: true,
              expectedPlaylistGen: gen,
              expectedPlayIntentGen: playIntentGen,
            );
            return true;
          }
        } catch (_) {
          // Fall through to _player.play() so normal retry handling still fires.
          return false;
        }
      });
      if (reopened ||
          _disposed ||
          gen != _playlistGen ||
          playIntentGen != _playIntentGen) {
        return;
      }
    }
    if (_sources.isNotEmpty) {
      await _applyEffectiveVolume(
        index: currentIndex.clamp(0, _sources.length - 1),
      );
    }
    if (_disposed || _playIntentGen != playIntentGen) return;
    // just_audio's AudioPlayer.play() sets playing=true synchronously and then
    // awaits playback completion/pause. Never await it here, or callers like
    // PlaybackController and SharedSessionController deadlock for the entire
    // duration of the track.
    unawaited(
      _player.play().catchError((Object e) {
        _handler._logWarn('[mobile-audio] Play failed: $e');
      }),
    );
  }

  @override
  Future<void> pause() async {
    ++_playIntentGen;
    _handler.clearPlayInterrupted(fromPause: true);
    await Future.wait<void>([
      _player.pause(),
      _disposeCrossfadeStandbyUnlocked(bumpGen: true),
    ]);
  }

  @override
  Future<void> stop() {
    ++_playIntentGen;
    _handler.clearPlayInterrupted();
    ++_playlistGen;
    ++_jumpGen;
    return _runPlaylistMutation(() async {
      if (_disposed) return;
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      if (_disposed) return;
      _handler._activeStartOffset = Duration.zero;
      _handler.resetIndexTracking();
      await _player.stop();
    });
  }

  @override
  Future<void> seek(Duration position) async {
    if (_crossfadePlayer != null) {
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
    }
    await _handler.seekLocal(position);
  }

  @override
  Future<void> setVolume(double volume01) async {
    _userVolume = volume01.clamp(0.0, 1.0);
    await _applyEffectiveVolume();
    if (_crossfadePlayer != null) {
      await _applyStandbyEffectiveVolume();
    }
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    _handler.updateRepeatMode(mode);
    final loopMode = switch (mode) {
      RepeatMode.off => ja.LoopMode.off,
      RepeatMode.one => ja.LoopMode.one,
      RepeatMode.all => ja.LoopMode.all,
    };
    if (_lastSentLoopMode == loopMode) return;
    _lastSentLoopMode = loopMode;
    await _player.setLoopMode(loopMode);
    final standby = _crossfadePlayer;
    if (standby != null) {
      await standby.setLoopMode(loopMode);
    }
  }

  @override
  Future<void> setReplayGain(
    ReplayGainMode mode, {
    double preAmpDb = 0.0,
    double fallbackPreAmpDb = 0.0,
    bool preferAlbum = false,
    bool deferApply = false,
  }) {
    final clampedPreAmp = preAmpDb.isFinite
        ? preAmpDb.clamp(kReplayGainMinPreAmpDb, kReplayGainMaxPreAmpDb)
        : 0.0;
    final clampedFallback = fallbackPreAmpDb.isFinite
        ? fallbackPreAmpDb.clamp(
            kReplayGainMinFallbackPreAmpDb,
            kReplayGainMaxFallbackPreAmpDb,
          )
        : 0.0;
    final unchanged =
        _replayGainMode == mode &&
        (_replayGainPreAmpDb - clampedPreAmp).abs() < 1e-6 &&
        (_replayGainFallbackPreAmpDb - clampedFallback).abs() < 1e-6 &&
        _preferAlbumReplayGain == preferAlbum;
    _replayGainMode = mode;
    _replayGainPreAmpDb = clampedPreAmp;
    _replayGainFallbackPreAmpDb = clampedFallback;
    _preferAlbumReplayGain = preferAlbum;
    if (deferApply || _sources.isEmpty) {
      return Future<void>.value();
    }
    if (unchanged && _lastSentVolume != null) {
      return Future<void>.value();
    }
    _handler._logInfo(
      '[mobile-audio] ReplayGain -> mode=${mode.id}, '
      'preAmp=${_replayGainPreAmpDb.toStringAsFixed(1)}dB, '
      'fallback=${_replayGainFallbackPreAmpDb.toStringAsFixed(1)}dB, '
      'preferAlbum=$_preferAlbumReplayGain',
    );
    return _applyEffectiveVolume();
  }

  @override
  Future<void> setGapless(bool enabled) async {
    if (_gaplessEnabled == enabled) return;
    await _runPlaylistMutation(() async {
      if (_disposed || _gaplessEnabled == enabled) return;
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      if (_disposed || _gaplessEnabled == enabled) return;
      final prevIdx = currentIndex;
      _gaplessEnabled = enabled;
      _handler.singleItemMode = !enabled;
      if (_sources.isEmpty || prevIdx < 0 || prevIdx >= _sources.length) {
        _handler._logInfo('[mobile-audio] Gapless -> $enabled (queue empty)');
        return;
      }
      _logicalIndex = prevIdx;
      _handler.logicalIndex = prevIdx;
      final len = _player.audioSources.length;
      if (len == 0) return;

      _handler.suppressOffsetSync = true;
      try {
        if (enabled) {
          // Single-item -> gapless: surround active item (currently at 0) with
          // the rest of the logical queue without interrupting playback.
          final mediaItems = [
            for (final s in _sources) _handler.toMediaItem(s),
          ];
          if (prevIdx > 0) {
            await _player.insertAudioSources(0, [
              for (var i = 0; i < prevIdx; i++)
                _handler.toAudioSource(_sources[i], item: mediaItems[i]),
            ]);
          }
          if (prevIdx + 1 < _sources.length) {
            await _player.addAudioSources([
              for (var i = prevIdx + 1; i < _sources.length; i++)
                _handler.toAudioSource(_sources[i], item: mediaItems[i]),
            ]);
          }
        } else {
          // Gapless -> single-item: trim surrounding sources while keeping the
          // active track playing uninterrupted.
          if (prevIdx + 1 < len) {
            await _player.removeAudioSourceRange(prevIdx + 1, len);
          }
          if (prevIdx > 0) {
            await _player.removeAudioSourceRange(0, prevIdx);
          }
        }
        _handler.syncQueueMediaItems(_sources, currentIndex: prevIdx);
        _handler._logInfo(
          '[mobile-audio] Gapless -> $enabled (activeIndex=$prevIdx/${_sources.length})',
        );
      } catch (e) {
        _handler._logWarn('[mobile-audio] Gapless mode transition failed: $e');
      } finally {
        _handler.suppressOffsetSync = false;
        _syncOffsets(activeUid: _sources[prevIdx].uid);
      }
    });
  }

  Future<void> _enqueueVisualizerOp(Future<void> Function() op) {
    final next = _visualizerOpChain.then((_) => op());
    _visualizerOpChain = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<void> setVisualizerEnabled(bool enabled) async {
    if (!_isAndroid && !_isIos) return;
    if (_visualizerEnabled == enabled) return;
    _visualizerEnabled = enabled;
    final gen = ++_visualizerGeneration;
    await _enqueueVisualizerOp(() async {
      if (gen != _visualizerGeneration) return;
      if (enabled) {
        _visualizerUnavailable = false;
        _startNativeVisualizerEventStream();
        if (_powerLifecycle.isBackgrounded) {
          if (gen == _visualizerGeneration && !_visualizerController.isClosed) {
            _visualizerController.add(_zeroVisualizerBands);
          }
          return;
        }
        if (_isAndroid) {
          await _bindAndroidSessionForVisualizerLocked(gen);
        } else if (_isIos && _player.playing) {
          await _invokeStartNativeVisualizerLocked(generation: gen);
        }
        if (gen == _visualizerGeneration &&
            !_player.playing &&
            !_visualizerController.isClosed) {
          _visualizerController.add(_zeroVisualizerBands);
        }
      } else {
        await _stopNativeVisualizerLocked(generation: gen);
        if (gen == _visualizerGeneration && !_visualizerController.isClosed) {
          _visualizerController.add(_zeroVisualizerBands);
        }
      }
    });
  }

  void _onPowerLifecycleChanged() {
    if (_disposed || !_visualizerEnabled || _visualizerController.isClosed) {
      return;
    }
    final gen = _visualizerGeneration;
    if (_powerLifecycle.isBackgrounded) {
      _visualizerController.add(_zeroVisualizerBands);
      if (_nativeVisualizerStarted && !_visualizerPaused) {
        unawaited(
          _enqueueVisualizerOp(
            () => _pauseNativeVisualizerLocked(generation: gen),
          ),
        );
      }
    } else if (_player.playing) {
      _onPlayingChangedForVisualizer(true);
    }
  }

  void _onPlayingChangedForVisualizer(bool playing) {
    if (_isAndroid) {
      unawaited(
        _androidLifecycleChannel
            .invokeMethod<void>('setPlaybackActive', <String, Object>{
              'playing': playing,
            })
            .catchError((_) {}),
      );
    }
    if (!_visualizerEnabled || _visualizerController.isClosed) return;
    final gen = _visualizerGeneration;
    if (!playing || _powerLifecycle.isBackgrounded) {
      _visualizerController.add(_zeroVisualizerBands);
      if (_nativeVisualizerStarted && !_visualizerPaused) {
        unawaited(
          _enqueueVisualizerOp(
            () => _pauseNativeVisualizerLocked(generation: gen),
          ),
        );
      }
    } else if (_isAndroid) {
      final sid = _player.androidAudioSessionId;
      if (sid != null &&
          sid > 0 &&
          (_activeVisualizerSessionId != sid ||
              !_nativeVisualizerStarted ||
              _visualizerPaused)) {
        unawaited(
          _enqueueVisualizerOp(
            () => _invokeStartNativeVisualizerLocked(
              sessionId: sid,
              generation: gen,
            ),
          ),
        );
      }
    } else if (_isIos && (!_nativeVisualizerStarted || _visualizerPaused)) {
      unawaited(
        _enqueueVisualizerOp(
          () => _invokeStartNativeVisualizerLocked(generation: gen),
        ),
      );
    }
  }

  Future<void> _pauseNativeVisualizerLocked({required int generation}) async {
    if (generation != _visualizerGeneration || !_visualizerEnabled) return;
    try {
      await _visualizerCtrlChannel.invokeMethod<void>('pause');
      if (generation == _visualizerGeneration && _visualizerEnabled) {
        _visualizerPaused = true;
      }
    } on MissingPluginException {
      // Native channel does not implement `pause`; fall back cleanly.
    } on PlatformException {
      // Ignore unsupported/transient pause error.
    } catch (_) {
      // Ignore teardown/channel errors.
    }
  }

  Future<bool> _ensureAndroidVisualizerPermission() async {
    final inFlight = _visualizerPermissionRequest;
    if (inFlight != null) return inFlight;
    final completer = Completer<bool>();
    _visualizerPermissionRequest = completer.future;
    try {
      final granted = await _visualizerCtrlChannel.invokeMethod<dynamic>(
        'requestPermission',
      );
      final ok = granted == true;
      completer.complete(ok);
      return ok;
    } on MissingPluginException {
      // Channel does not implement `requestPermission`; proceed to `start`.
      completer.complete(true);
      return true;
    } on PlatformException catch (e) {
      _handler._logWarn(
        '[mobile-audio] Native visualizer permission request failed: $e',
      );
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _visualizerPermissionRequest = null;
    }
  }

  Future<void> _bindAndroidSessionForVisualizerLocked(int generation) async {
    await _androidSessionSub?.cancel();
    _androidSessionSub = null;
    if (generation != _visualizerGeneration || !_visualizerEnabled) return;
    _androidSessionSub = _player.androidAudioSessionIdStream.listen((sid) {
      if (generation != _visualizerGeneration ||
          !_visualizerEnabled ||
          _visualizerUnavailable) {
        return;
      }
      if (sid != null && sid > 0 && sid != _activeVisualizerSessionId) {
        unawaited(
          _enqueueVisualizerOp(
            () => _invokeStartNativeVisualizerLocked(
              sessionId: sid,
              generation: generation,
            ),
          ),
        );
      }
    });
    final currentSid = _player.androidAudioSessionId;
    if (currentSid != null && currentSid > 0) {
      await _invokeStartNativeVisualizerLocked(
        sessionId: currentSid,
        generation: generation,
      );
    }
  }

  void _startNativeVisualizerEventStream() {
    if (_nativeVisualizerSub != null) return;
    try {
      _nativeVisualizerSub = _visualizerEventChannel
          .receiveBroadcastStream()
          .listen(
            (dynamic raw) {
              if (!_visualizerEnabled ||
                  _visualizerController.isClosed ||
                  !_player.playing) {
                return;
              }
              if (raw is List) {
                final bands = List<double>.generate(
                  raw.length,
                  (i) {
                    final v = raw[i];
                    if (v is num && v.isFinite) {
                      return v.toDouble().clamp(0.0, 1.0);
                    }
                    return 0.0;
                  },
                  growable: false,
                );
                _visualizerController.add(bands);
              }
            },
            onError: (Object err) {
              _handler._logWarn('[mobile-audio] Native visualizer stream error: $err');
            },
          );
    } catch (e) {
      _handler._logWarn('[mobile-audio] Native visualizer event channel failed: $e');
    }
  }

  Future<void> _invokeStartNativeVisualizerLocked({
    int? sessionId,
    required int generation,
  }) async {
    if (generation != _visualizerGeneration ||
        _visualizerUnavailable ||
        !_visualizerEnabled ||
        !_player.playing) {
      return;
    }
    final isAndroid = _isAndroid;
    if (!isAndroid && _nativeVisualizerStarted && !_visualizerPaused) {
      return;
    }
    final hasValidSession =
        !isAndroid || (sessionId != null && sessionId > 0);
    if (isAndroid && !hasValidSession) return;
    if (isAndroid) {
      final hasPerm = await _ensureAndroidVisualizerPermission();
      if (generation != _visualizerGeneration ||
          !_visualizerEnabled ||
          _visualizerUnavailable) {
        return;
      }
      if (!hasPerm) {
        _visualizerUnavailable = true;
        await _stopNativeVisualizerLocked(generation: generation);
        return;
      }
    }
    try {
      final args = sessionId != null ? <String, Object>{'sessionId': sessionId} : null;
      final raw = await _visualizerCtrlChannel.invokeMethod<dynamic>('start', args);
      if (generation != _visualizerGeneration || !_visualizerEnabled) {
        return;
      }
      if (raw == 'needs_permission') {
        // Native plugin requested RECORD_AUDIO permission and will auto-start
        // via onRequestPermissionsResult once granted. Keep event stream open.
        _activeVisualizerSessionId = null;
        _nativeVisualizerStarted = false;
        return;
      }
      final started = raw == true || raw == 'ok';
      if (!started) {
        final isPermanent = raw == 'denied' || raw == 'unsupported';
        if (isPermanent) {
          _visualizerUnavailable = true;
          await _stopNativeVisualizerLocked(generation: generation);
        } else {
          _activeVisualizerSessionId = null;
          _nativeVisualizerStarted = false;
        }
        if (generation == _visualizerGeneration &&
            !_visualizerController.isClosed) {
          _visualizerController.add(const <double>[]);
        }
        return;
      }
      _visualizerPaused = false;
      _nativeVisualizerStarted = true;
      _activeVisualizerSessionId = sessionId;
    } on MissingPluginException {
      if (generation == _visualizerGeneration) {
        _visualizerUnavailable = true;
        await _stopNativeVisualizerLocked(generation: generation);
      }
    } on PlatformException catch (e) {
      _handler._logWarn('[mobile-audio] Native visualizer start failed: $e');
      if (generation != _visualizerGeneration) return;
      final code = e.code.toLowerCase();
      final msg = (e.message ?? '').toLowerCase();
      final isPermanent =
          code.contains('permission') ||
          code.contains('denied') ||
          code.contains('unsupported') ||
          code.contains('unavailable') ||
          msg.contains('permission') ||
          msg.contains('denied');
      if (isPermanent) {
        _visualizerUnavailable = true;
        await _stopNativeVisualizerLocked(generation: generation);
      } else {
        // Transient error: keep _androidSessionSub alive so future sessions can retry.
        _activeVisualizerSessionId = null;
        _nativeVisualizerStarted = false;
      }
    } catch (e) {
      _handler._logWarn('[mobile-audio] Native visualizer start error: $e');
    }
  }

  Future<void> _stopNativeVisualizerLocked({required int generation}) async {
    if (generation != _visualizerGeneration) return;
    _activeVisualizerSessionId = null;
    _nativeVisualizerStarted = false;
    _visualizerPaused = false;
    await _androidSessionSub?.cancel();
    _androidSessionSub = null;
    try {
      await _nativeVisualizerSub?.cancel();
    } catch (_) {
      // Ignore PlatformException("No active stream to cancel") when the native
      // EventChannel stream is already torn down.
    }
    _nativeVisualizerSub = null;
    if (generation != _visualizerGeneration) return;
    try {
      await _visualizerCtrlChannel.invokeMethod<void>('stop');
    } catch (_) {
      // Ignore teardown error if channel is unavailable or detached.
    }
  }

  @override
  Future<void> setAudioDevice(String deviceId) async {}

  /// Interpolates 10-band EQ gains ([kEqualizerFrequenciesHz]) smoothly in
  /// log-frequency space for an arbitrary hardware band center frequency.
  @visibleForTesting
  static double mapGainDbAtFrequencyHz(
    double centerFrequencyHz,
    List<double> gains10Band,
  ) {
    if (!centerFrequencyHz.isFinite || centerFrequencyHz <= 0) {
      return 0.0;
    }
    final normalized = EqualizerConfig.normalizeGains(gains10Band);
    const freqs = kEqualizerBandFrequenciesHz;
    if (centerFrequencyHz <= freqs.first) {
      return normalized.first;
    }
    if (centerFrequencyHz >= freqs.last) {
      return normalized.last;
    }
    for (var i = 0; i < freqs.length - 1; i++) {
      final low = freqs[i];
      final high = freqs[i + 1];
      if (centerFrequencyHz <= high) {
        final t = math.log(centerFrequencyHz / low) / math.log(high / low);
        return normalized[i] + (normalized[i + 1] - normalized[i]) * t;
      }
    }
    return normalized.last;
  }

  /// Applies [config] to Android hardware equalizer [params], mapping
  /// Kikite's 10-band gains smoothly to each device band and clamping to
  /// hardware decibel bounds.
  @visibleForTesting
  static Future<void> applyEqualizerToAndroidParams(
    ja.AndroidEqualizerParameters params,
    EqualizerConfig config,
  ) async {
    final minDb = params.minDecibels;
    final maxDb = params.maxDecibels;
    final hasRange = minDb.isFinite && maxDb.isFinite && maxDb >= minDb;
    for (final band in params.bands) {
      double targetFreq = band.centerFrequency;
      if ((!targetFreq.isFinite || targetFreq <= 0) &&
          band.lowerFrequency > 0 &&
          band.upperFrequency > band.lowerFrequency) {
        targetFreq = math.sqrt(band.lowerFrequency * band.upperFrequency);
      }
      var gain = config.enabled
          ? mapGainDbAtFrequencyHz(targetFreq, config.bandGainsDb)
          : 0.0;
      if (hasRange) {
        gain = gain.clamp(minDb, maxDb).toDouble();
      }
      await band.setGain(gain);
    }
  }

  Future<void> _applyEqualizerToCurrentLocked(int gen) async {
    if (!_isAndroid) return;
    final eq = _handler.androidEqualizer;
    if (eq == null) return;
    if (!identical(_boundEqualizer, eq)) {
      _boundEqualizer = eq;
      _boundEqualizerParams = null;
      unawaited(
        eq.parameters.then((params) async {
          if (!identical(_boundEqualizer, eq)) return;
          _boundEqualizerParams = params;
          await applyEqualizerToAndroidParams(params, _equalizerConfig);
        }).catchError((Object e) {
          _handler._logWarn('[mobile-audio] Equalizer parameters failed: $e');
        }),
      );
    }
    final config = _equalizerConfig;
    try {
      await eq.setEnabled(config.enabled);
    } catch (e) {
      _handler._logWarn('[mobile-audio] Equalizer setEnabled failed: $e');
      return;
    }
    if (gen != _equalizerGeneration) return;
    final params = _boundEqualizerParams;
    if (params != null) {
      try {
        await applyEqualizerToAndroidParams(params, config);
      } catch (e) {
        _handler._logWarn('[mobile-audio] Equalizer band update failed: $e');
      }
    }
  }

  @override
  Future<void> setEqualizer(EqualizerConfig config) async {
    _equalizerConfig = config;
    if (_isIos) {
      _handler._logInfo(
        '[mobile-audio] iOS Equalizer -> enabled=${config.enabled}, '
        'preset=${config.presetName}, preamp=${config.preampDb.toStringAsFixed(1)}dB',
      );
      await _syncIosAudioDsp();
      return;
    }
    if (!_isAndroid) return;
    final gen = ++_equalizerGeneration;
    _handler._logInfo(
      '[mobile-audio] Equalizer -> enabled=${config.enabled}, '
      'preset=${config.presetName}, preamp=${config.preampDb.toStringAsFixed(1)}dB',
    );
    await _applyEqualizerToCurrentLocked(gen);
    await _applyEffectiveVolume();
    final standbyEq = _crossfadeEqualizer;
    if (standbyEq != null) {
      unawaited(
        standbyEq
            .setEnabled(config.enabled)
            .then((_) => standbyEq.parameters)
            .then((p) => applyEqualizerToAndroidParams(p, config))
            .catchError((Object _) {}),
      );
    }
    if (_crossfadePlayer != null) {
      await _applyStandbyEffectiveVolume();
    }
  }

  @override
  Future<void> setDspConfig(AudioDspConfig config) async {
    if (_dspConfig == config) return;
    final prev = _dspConfig;
    _dspConfig = config;
    _handler._logInfo(
      '[mobile-audio] DSP -> skipSilence=${config.skipSilence}, '
      'mono=${config.monoDownmix}, '
      'balance=${config.stereoBalance.toStringAsFixed(2)}, '
      'pitch=${config.pitchSemitones.toStringAsFixed(1)}st',
    );
    if (_isAndroid && prev.skipSilence != config.skipSilence) {
      await _applySkipSilenceToPlayer(_player, config.skipSilence);
      final standby = _crossfadePlayer;
      if (standby != null) {
        await _applySkipSilenceToPlayer(standby, config.skipSilence);
      }
    }
    if ((_isAndroid || _isIos) &&
        (prev.pitchSemitones - config.pitchSemitones).abs() > 1e-4) {
      await _applyPitchToPlayer(_player, config.pitchSemitones);
      final standby = _crossfadePlayer;
      if (standby != null) {
        await _applyPitchToPlayer(standby, config.pitchSemitones);
      }
    }
    if (_isIos) {
      await _syncIosAudioDsp();
    }
  }

  @override
  Future<void> setCrossfadeMultiplier(double multiplier) {
    final next = multiplier.isFinite ? multiplier.clamp(0.0, 1.0) : 1.0;
    if ((next - _crossfadeMultiplier).abs() < 0.001 &&
        next != 0.0 &&
        next != 1.0) {
      return Future.value();
    }
    _crossfadeMultiplier = next;
    return _applyEffectiveVolume();
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.isFinite ? speed.clamp(0.5, 2.0) : 1.0;
    if ((clamped - _playbackSpeed).abs() < 1e-6) {
      return;
    }
    _playbackSpeed = clamped;
    _handler._logInfo(
      '[mobile-audio] Playback speed -> ${clamped.toStringAsFixed(2)}x',
    );
    await _player.setSpeed(clamped);
    final standby = _crossfadePlayer;
    if (standby != null) {
      await standby.setSpeed(clamped);
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _powerLifecycle.removeListener(_onPowerLifecycleChanged);
    ++_playlistGen;
    ++_jumpGen;
    ++_playIntentGen;
    if (_isAndroid) {
      _visualizerCtrlChannel.setMethodCallHandler(null);
    }
    await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
    _handler.onSingleItemCompleted = null;
    await _indexSub?.cancel();
    _indexSub = null;
    await _playingSub?.cancel();
    _playingSub = null;
    _visualizerEnabled = false;
    final disposeGen = ++_visualizerGeneration;
    await _enqueueVisualizerOp(
      () => _stopNativeVisualizerLocked(generation: disposeGen),
    );
    await _visualizerController.close();
    _handler.onPlayRequested = null;
    _handler.onPrepareRequested = null;
    _handler.onPauseRequested = null;
    _handler.onSeekRequested = null;
    _handler.onNextRequested = null;
    _handler.onPreviousRequested = null;
    _handler.onSkipToQueueItemRequested = null;
    _handler.onSetRepeatModeRequested = null;
    _handler.onSetShuffleModeRequested = null;
    _handler.onSeekBeforeOffset = null;
    _handler.onDuckMultiplierChanged = null;
    if (_ownsHandler) {
      await _handler.shutdown();
    }
  }
}
