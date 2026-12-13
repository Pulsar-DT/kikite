import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

import '../logging/app_logger.dart';
import 'playback_quality.dart';
import 'player_service.dart';
import 'queue_engine.dart';

/// Desktop/Linux/Windows playback engine powered by `media_kit` (libmpv).
class MediaKitPlayerService implements PlayerService {
  MediaKitPlayerService({Player? player, this._logger})
    : _injectedPlayer = player != null,
      _player = _initAndCreatePlayer(player) {
    _logInfo('[media_kit] Player initialized (injected=$_injectedPlayer)');
    _bindPlayer(_player);
  }

  static void ensureInitialized() {
    if (!kIsWeb && Platform.isLinux) {
      final envPath = Platform.environment['LIBMPV_LIBRARY_PATH'];
      final user = Platform.environment['USER'] ?? '';
      final candidates = <String>[
        if (envPath != null && envPath.isNotEmpty) envPath,
        '/run/current-system/sw/lib/libmpv.so',
        '/run/current-system/sw/lib/libmpv.so.2',
        if (user.isNotEmpty) '/etc/profiles/per-user/$user/lib/libmpv.so',
        '/usr/lib/libmpv.so',
        '/usr/lib/x86_64-linux-gnu/libmpv.so.2',
        '/usr/local/lib/libmpv.so',
      ];
      for (final path in candidates) {
        if (File(path).existsSync()) {
          try {
            MediaKit.ensureInitialized(libmpv: path);
            debugPrint('[media_kit] Initialized libmpv from $path');
            return;
          } catch (e) {
            // Candidate libmpv path failed to load; try the next candidate.
            debugPrint('[media_kit] libmpv init failed for $path: $e');
          }
        }
      }
    }
    MediaKit.ensureInitialized();
    debugPrint('[media_kit] Initialized libmpv (default library path)');
  }

  static Player _initAndCreatePlayer(Player? injected) {
    if (injected != null) return injected;
    ensureInitialized();
    return Player(
      configuration: const PlayerConfiguration(
        title: 'Kikite',
        osc: false,
      ),
    );
  }

  final bool _injectedPlayer;
  final AppLogger? _logger;
  Player _player;
  final List<PlaybackTrackSource> _sources = [];
  Duration _activeStartOffset = Duration.zero;
  RepeatMode _repeatMode = RepeatMode.off;
  ReplayGainMode _replayGainMode = ReplayGainMode.auto;
  bool _gaplessEnabled = true;
  bool _suppressStreamEvents = false;
  int? _lastLoggedPlaylistIndex;
  Future<void> Function(Duration position)? _onSeekBeforeOffset;

  void _logInfo(String message) {
    final l = _logger;
    if (l != null) {
      l.info(message);
    } else {
      debugPrint(message);
    }
  }

  void _logWarn(String message) {
    final l = _logger;
    if (l != null) {
      l.warn(message);
    } else {
      debugPrint(message);
    }
  }

  void _logError(String message) {
    final l = _logger;
    if (l != null) {
      l.error(message);
    } else {
      debugPrint(message);
    }
  }

  final List<StreamSubscription<Object?>> _subs = [];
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
  final StreamController<bool> _completedController =
      StreamController<bool>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<double?> _bitrateController =
      StreamController<double?>.broadcast();

  void _syncActiveOffset({int? index}) {
    final idx = index ?? _player.state.playlist.index;
    _activeStartOffset = (idx >= 0 && idx < _sources.length)
        ? _sources[idx].startOffset
        : Duration.zero;
  }

  void _bindPlayer(Player target) {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();

    _subs.add(
      target.stream.playlist.listen((playlist) {
        _syncActiveOffset(index: playlist.index);
        String? uid;
        if (playlist.index >= 0 && playlist.index < playlist.medias.length) {
          uid = playlist.medias[playlist.index].extras?['uid'] as String?;
        }
        if (playlist.index != _lastLoggedPlaylistIndex &&
            playlist.medias.isNotEmpty) {
          _lastLoggedPlaylistIndex = playlist.index;
          _logInfo(
            '[media_kit] Playlist index transition -> '
            '${playlist.index}/${playlist.medias.length}'
            '${uid != null ? ' (uid=$uid)' : ''}',
          );
        }
        if (!_indexController.isClosed) {
          _indexController.add(EngineIndexEvent(index: playlist.index, uid: uid));
        }
      }),
    );
    _subs.add(
      target.stream.playing.listen((v) {
        if (!_playingController.isClosed) _playingController.add(v);
      }),
    );
    _subs.add(
      target.stream.position.listen((pos) {
        if (!_suppressStreamEvents && !_positionController.isClosed) {
          _positionController.add(pos + _activeStartOffset);
        }
      }),
    );
    _subs.add(
      target.stream.duration.listen((dur) {
        if (_activeStartOffset == Duration.zero &&
            !_durationController.isClosed &&
            dur > Duration.zero) {
          _durationController.add(dur);
        }
      }),
    );
    _subs.add(
      target.stream.buffer.listen((buf) {
        if (!_suppressStreamEvents && !_bufferController.isClosed) {
          _bufferController.add(buf + _activeStartOffset);
        }
      }),
    );
    _subs.add(
      target.stream.buffering.listen((v) {
        if (!_bufferingController.isClosed) _bufferingController.add(v);
      }),
    );
    _subs.add(
      target.stream.completed.listen((v) {
        if (!_completedController.isClosed) _completedController.add(v);
      }),
    );
    _subs.add(
      target.stream.error.listen((err) {
        final trimmed = err.trim();
        if (trimmed.isNotEmpty) {
          _logError('[media_kit] Engine error: $trimmed');
        }
        if (!_errorController.isClosed) _errorController.add(err);
      }),
    );
    _subs.add(
      target.stream.audioBitrate.listen((kbps) {
        if (!_bitrateController.isClosed) _bitrateController.add(kbps);
      }),
    );
  }

  Media _toMedia(PlaybackTrackSource src) => Media(
    src.uri,
    extras: {'uid': src.uid, 'trackId': src.track.id},
    httpHeaders: src.headers.isEmpty ? null : src.headers,
  );

  PlaylistMode _toPlaylistMode(RepeatMode mode) {
    switch (mode) {
      case RepeatMode.off:
        return PlaylistMode.none;
      case RepeatMode.all:
        return PlaylistMode.loop;
      case RepeatMode.one:
        return PlaylistMode.single;
    }
  }

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration> get durationStream => _durationController.stream;

  @override
  Stream<Duration> get bufferStream => _bufferController.stream;

  @override
  Stream<bool> get bufferingStream => _bufferingController.stream;

  @override
  Stream<EngineIndexEvent> get indexStream => _indexController.stream;

  @override
  Stream<bool> get completedStream => _completedController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  Stream<double?> get audioBitrateStream => _bitrateController.stream;

  @override
  bool get playing => _player.state.playing;

  @override
  Duration get position => _player.state.position + _activeStartOffset;

  @override
  Duration get duration =>
      _player.state.duration > Duration.zero
          ? _player.state.duration + _activeStartOffset
          : Duration.zero;

  @override
  Duration get buffer => _player.state.buffer + _activeStartOffset;

  @override
  bool get buffering => _player.state.buffering;

  @override
  int get currentIndex => _player.state.playlist.index;

  @override
  double get volume => (_player.state.volume / 100.0).clamp(0.0, 1.0);

  @override
  bool get isStreamSeekable =>
      _activeStartOffset == Duration.zero &&
      _player.state.duration > Duration.zero;

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    bool play = true,
  }) async {
    if (sources.isEmpty) {
      _sources.clear();
      _activeStartOffset = Duration.zero;
      await _player.stop();
      return;
    }
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    final switchingOffset =
        _activeStartOffset > Duration.zero ||
        sources[safeIdx].startOffset > Duration.zero;
    if (switchingOffset) {
      _suppressStreamEvents = true;
    }
    try {
      if (switchingOffset) {
        await _player.stop();
      }
      _sources
        ..clear()
        ..addAll(sources);
      _syncActiveOffset(index: safeIdx);
      final playlist = Playlist(
        sources.map(_toMedia).toList(growable: false),
        index: safeIdx,
      );
      await _player.open(playlist, play: play);
    } finally {
      if (switchingOffset) {
        _suppressStreamEvents = false;
        if (!_positionController.isClosed) _positionController.add(position);
        if (!_bufferController.isClosed) _bufferController.add(buffer);
      }
    }
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) async {
    _sources.add(source);
    await _player.add(_toMedia(source));
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) async {
    final len = _player.state.playlist.medias.length;
    final clamped = index.clamp(0, _sources.length);
    _sources.insert(clamped, source);
    await _player.add(_toMedia(source));
    if (index >= 0 && index < len) {
      await _player.move(len, index);
    }
  }

  @override
  Future<void> removeSourceAt(int index) async {
    if (index < 0 || index >= _player.state.playlist.medias.length) return;
    if (index < _sources.length) {
      _sources.removeAt(index);
    }
    _syncActiveOffset();
    await _player.remove(index);
  }

  @override
  Future<void> moveSource(int oldIndex, int targetIndex) async {
    if (oldIndex == targetIndex) return;
    if (oldIndex >= 0 &&
        oldIndex < _sources.length &&
        targetIndex >= 0 &&
        targetIndex < _sources.length) {
      final moved = _sources.removeAt(oldIndex);
      _sources.insert(targetIndex, moved);
    }
    final mpvTo = targetIndex > oldIndex ? targetIndex + 1 : targetIndex;
    await _player.move(oldIndex, mpvTo);
  }

  @override
  Future<void> clearAfter(int index) async {
    final len = _player.state.playlist.medias.length;
    if (index + 1 < _sources.length) {
      _sources.removeRange(index + 1, _sources.length);
    }
    for (var i = len - 1; i > index; i--) {
      await _player.remove(i);
    }
  }

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) async {
    final len = _player.state.playlist.medias.length;
    if (index < 0 || index >= len) return;
    if (index == _player.state.playlist.index) return;
    if (index < _sources.length) {
      _sources[index] = source;
    }
    await _player.add(_toMedia(source));
    await _player.move(len, index);
    await _player.remove(index + 1);
  }

  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) async {
    final len = _player.state.playlist.medias.length;
    final oldIdx = _player.state.playlist.index;
    if (len == 0 || oldIdx < 0 || oldIdx >= len || nextSources.isEmpty) {
      await openPlaylist(nextSources, initialIndex: nextCurrentIndex);
      return;
    }
    _sources
      ..clear()
      ..addAll(nextSources);
    _syncActiveOffset(index: nextCurrentIndex);
    for (var i = len - 1; i > oldIdx; i--) {
      await _player.remove(i);
    }
    for (var i = oldIdx - 1; i >= 0; i--) {
      await _player.remove(i);
    }
    for (var i = 0; i < nextCurrentIndex; i++) {
      final curLen = _player.state.playlist.medias.length;
      await _player.add(_toMedia(nextSources[i]));
      await _player.move(curLen, i);
    }
    for (var i = nextCurrentIndex + 1; i < nextSources.length; i++) {
      await _player.add(_toMedia(nextSources[i]));
    }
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
    if (_injectedPlayer || sources.isEmpty || isCancelled?.call() == true) {
      return false;
    }
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    _logInfo(
      '[media_kit] Handoff started '
      '(index=$safeIdx/${sources.length}, pos=${streamPosition.inSeconds}s)',
    );
    final standby = _initAndCreatePlayer(null);
    try {
      await standby.setVolume(0.0);
      await standby.setPlaylistMode(_toPlaylistMode(_repeatMode));
      await _setPlayerProperty(
        standby,
        'replaygain',
        _replayGainMode == ReplayGainMode.auto ? 'track' : 'no',
      );
      await _setPlayerProperty(
        standby,
        'gapless-audio',
        _gaplessEnabled ? 'yes' : 'no',
      );
      final playlist = Playlist(
        sources.map(_toMedia).toList(growable: false),
        index: safeIdx,
      );
      await standby.open(playlist, play: false).timeout(const Duration(seconds: 15));

      if (streamPosition > Duration.zero) {
        await standby.seek(streamPosition).timeout(const Duration(seconds: 10));
      }
      if (standby.state.buffering) {
        await standby.stream.buffering
            .firstWhere((b) => !b || isCancelled?.call() == true)
            .timeout(const Duration(seconds: 15), onTimeout: () => false);
      }
      if (isCancelled?.call() == true) {
        _logWarn('[media_kit] Handoff cancelled before swap (index=$safeIdx)');
        await standby.dispose();
        return false;
      }

      if (handoffAt != null && play && _player.state.playing) {
        final targetMargin = handoffAt - const Duration(milliseconds: 45);
        if (position < targetMargin) {
          final waitLimit =
              (handoffAt - position) + const Duration(milliseconds: 900);
          await positionStream
              .firstWhere(
                (p) =>
                    p >= targetMargin ||
                    !_player.state.playing ||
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
        _logWarn('[media_kit] Handoff cancelled after wait (index=$safeIdx)');
        await standby.dispose();
        return false;
      }

      final activeStillPlaying = play && _player.state.playing;
      final volPercent = _player.state.volume.clamp(0.0, 100.0);
      final oldPlayer = _player;

      _sources
        ..clear()
        ..addAll(sources);
      _syncActiveOffset(index: safeIdx);

      await standby.setVolume(volPercent);
      _player = standby;
      _bindPlayer(standby);

      if (activeStillPlaying) {
        await standby.play();
      }
      if (!_positionController.isClosed) {
        _positionController.add(position);
      }
      if (!_bufferController.isClosed) {
        _bufferController.add(buffer);
      }
      _logInfo(
        '[media_kit] Handoff completed -> swapped to standby player '
        '(index=$safeIdx, play=$activeStillPlaying)',
      );

      unawaited(
        oldPlayer
            .pause()
            .then((_) => oldPlayer.dispose())
            .catchError((Object e) {
              // Retired player teardown error; active playback already moved to standby.
              _logWarn('[media_kit] Old player teardown failed: $e');
            }),
      );
      return true;
    } catch (e) {
      _logWarn('[media_kit] Handoff failed: $e');
      unawaited(
        standby.dispose().catchError((Object disposeErr) {
          // Ignore teardown error from aborted standby player.
          _logWarn('[media_kit] Standby dispose failed: $disposeErr');
        }),
      );
      return false;
    }
  }

  @override
  Future<void> jumpToIndex(int index) async {
    if (index < 0 || index >= _player.state.playlist.medias.length) return;
    await _player.jump(index);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) async {
    if (_activeStartOffset > Duration.zero ||
        _player.state.duration <= Duration.zero) {
      final hook = _onSeekBeforeOffset;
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
  Future<void> setVolume(double volume01) =>
      _player.setVolume((volume01.clamp(0.0, 1.0)) * 100.0);

  @override
  Future<void> setRepeatMode(RepeatMode mode) {
    _repeatMode = mode;
    return _player.setPlaylistMode(_toPlaylistMode(mode));
  }

  Future<void> _setPlayerProperty(
    Player target,
    String key,
    String value,
  ) async {
    final platform = target.platform;
    if (!kIsWeb && platform is NativePlayer) {
      try {
        // ignore: avoid_dynamic_calls
        await (platform as dynamic).setProperty(key, value);
      } catch (e) {
        _logWarn('[media_kit] Property "$key"="$value" failed: $e');
      }
    }
  }

  @override
  Future<void> setReplayGain(ReplayGainMode mode) {
    _replayGainMode = mode;
    final val = mode == ReplayGainMode.auto ? 'track' : 'no';
    _logInfo('[media_kit] ReplayGain property -> $val (mode=${mode.id})');
    return _setPlayerProperty(_player, 'replaygain', val);
  }

  @override
  Future<void> setGapless(bool enabled) {
    _gaplessEnabled = enabled;
    final val = enabled ? 'yes' : 'no';
    _logInfo('[media_kit] Gapless property -> $val');
    return _setPlayerProperty(_player, 'gapless-audio', val);
  }

  @override
  void bindMediaControls({
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    Future<void> Function(Duration position)? onSeekBeforeOffset,
  }) {
    _onSeekBeforeOffset = onSeekBeforeOffset;
  }

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _playingController.close();
    await _positionController.close();
    await _durationController.close();
    await _bufferController.close();
    await _bufferingController.close();
    await _indexController.close();
    await _completedController.close();
    await _errorController.close();
    await _bitrateController.close();
    await _player.dispose();
  }
}
