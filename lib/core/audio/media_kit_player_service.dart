import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

import '../logging/app_logger.dart';
import 'equalizer.dart';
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
    unawaited(_configureNetworkProperties(_player));
  }

  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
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
            _initialized = true;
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
    _initialized = true;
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
  final Map<String, Duration> _offsetByUid = {};
  Duration _activeStartOffset = Duration.zero;
  RepeatMode _repeatMode = RepeatMode.off;
  ReplayGainMode _replayGainMode = ReplayGainMode.auto;
  double _replayGainPreAmpDb = 0.0;
  bool _preferAlbumReplayGain = false;
  double _userVolume = 1.0;
  double _crossfadeMultiplier = 1.0;
  double _playbackSpeed = 1.0;
  EqualizerConfig _equalizerConfig = const EqualizerConfig.flat();
  String _selectedAudioDeviceId = AudioOutputDevice.auto.id;
  bool _gaplessEnabled = true;
  bool _suppressStreamEvents = false;
  bool _mutatingQueue = false;
  bool _visualizerEnabled = false;
  bool _pollingVisualizer = false;
  int _visualizerTick = 0;
  Timer? _visualizerTimer;
  int? _lastLoggedPlaylistIndex;
  Future<void> Function(Duration position)? _onSeekBeforeOffset;

  static const String _spectralFilter =
      '@astats:lavfi=[astats=metadata=1:reset=1:length=0.04,'
      'aspectralstats=win_size=1024:measure=centroid+spread+rolloff+flux+flatness]';
  static const String _astatsOnlyFilter =
      '@astats:lavfi=[astats=metadata=1:reset=1:length=0.04]';
  String _activeVisualizerFilter = _spectralFilter;
  int _emptyVisualizerPolls = 0;
  final VisualizerEnvelopeState _visualizerEnvelope = VisualizerEnvelopeState();
  static final List<double> _zeroVisualizerBands = List<double>.unmodifiable(
    List<double>.filled(24, 0.0),
  );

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
  final StreamController<List<double>> _visualizerController =
      StreamController<List<double>>.broadcast();
  final StreamController<List<AudioOutputDevice>> _audioDevicesController =
      StreamController<List<AudioOutputDevice>>.broadcast();

  static List<AudioOutputDevice> _mapAudioDevices(List<AudioDevice> raw) {
    final mapped = <AudioOutputDevice>[AudioOutputDevice.auto];
    final seen = <String>{AudioOutputDevice.auto.id};
    for (final device in raw) {
      final id = device.name.trim();
      if (id.isEmpty || seen.contains(id)) continue;
      seen.add(id);
      final desc = device.description.trim();
      mapped.add(
        AudioOutputDevice(
          id: id,
          description: desc.isNotEmpty ? desc : id,
          isAuto: false,
        ),
      );
    }
    return List<AudioOutputDevice>.unmodifiable(mapped);
  }

  void _rebuildOffsetMap(List<PlaybackTrackSource> sources) {
    _offsetByUid
      ..clear()
      ..addEntries(sources.map((s) => MapEntry(s.uid, s.startOffset)));
  }

  void _syncActiveOffset({String? uid, int? index, Playlist? playlist}) {
    if (_mutatingQueue) return;
    final pl = playlist ?? _player.state.playlist;
    final idx = index ?? pl.index;
    if (idx < 0) return;
    String? resolvedUid = uid;
    if (resolvedUid == null && idx < pl.medias.length) {
      resolvedUid = pl.medias[idx].extras?['uid'] as String?;
    }
    if (resolvedUid != null && _offsetByUid.containsKey(resolvedUid)) {
      _activeStartOffset = _offsetByUid[resolvedUid]!;
    } else if (idx < _sources.length) {
      _activeStartOffset = _sources[idx].startOffset;
    } else {
      _activeStartOffset = Duration.zero;
    }
  }

  void _bindPlayer(Player target) {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();

    _subs.add(
      target.stream.playlist.listen((playlist) {
        String? uid;
        if (playlist.index >= 0 && playlist.index < playlist.medias.length) {
          uid = playlist.medias[playlist.index].extras?['uid'] as String?;
        }
        if (!_mutatingQueue && playlist.index >= 0) {
          _syncActiveOffset(uid: uid, index: playlist.index, playlist: playlist);
        }
        if (playlist.index != _lastLoggedPlaylistIndex &&
            playlist.medias.isNotEmpty) {
          _lastLoggedPlaylistIndex = playlist.index;
          _logInfo(
            '[media_kit] Playlist index transition -> '
            '${playlist.index}/${playlist.medias.length}'
            '${uid != null ? ' (uid=$uid)' : ''}',
          );
          if (!_mutatingQueue && playlist.index >= 0) {
            unawaited(_applyReplayGainAndVolume(index: playlist.index));
          }
        }
        if (!_indexController.isClosed) {
          _indexController.add(EngineIndexEvent(index: playlist.index, uid: uid));
        }
      }),
    );
    _subs.add(
      target.stream.playing.listen((v) {
        if (!_playingController.isClosed) _playingController.add(v);
        if (_visualizerEnabled) {
          if (v) {
            if (_visualizerTimer == null) {
              _startVisualizerTimer();
            }
          } else {
            _stopVisualizerTimer();
            _visualizerEnvelope.reset();
            if (!_visualizerController.isClosed) {
              _visualizerController.add(_zeroVisualizerBands);
            }
          }
        }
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
    _subs.add(
      target.stream.audioDevices.listen((devices) {
        if (!_audioDevicesController.isClosed) {
          _audioDevicesController.add(_mapAudioDevices(devices));
        }
      }),
    );
    _subs.add(
      target.stream.audioDevice.listen((device) {
        final name = device.name.trim();
        if (name.isNotEmpty) {
          _selectedAudioDeviceId = name;
        }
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
  Stream<List<double>> get visualizerBandsStream => _visualizerController.stream;

  @override
  List<AudioOutputDevice> get audioDevices =>
      _mapAudioDevices(_player.state.audioDevices);

  @override
  Stream<List<AudioOutputDevice>> get audioDevicesStream =>
      _audioDevicesController.stream;

  @override
  String get selectedAudioDeviceId => _selectedAudioDeviceId;

  @override
  bool get supportsRealVisualizer => !kIsWeb;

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
  double get volume => _userVolume;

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
      _offsetByUid.clear();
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
    _mutatingQueue = true;
    try {
      if (switchingOffset) {
        await _player.stop();
      }
      _sources
        ..clear()
        ..addAll(sources);
      _rebuildOffsetMap(sources);
      _activeStartOffset = sources[safeIdx].startOffset;
      final playlist = Playlist(
        sources.map(_toMedia).toList(growable: false),
        index: safeIdx,
      );
      await _player.open(playlist, play: play);
      if ((_playbackSpeed - 1.0).abs() > 0.001) {
        await _player.setRate(_playbackSpeed);
      }
    } finally {
      _mutatingQueue = false;
      _syncActiveOffset(uid: sources[safeIdx].uid, index: safeIdx);
      await _applyReplayGainAndVolume(index: safeIdx);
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
    _offsetByUid[source.uid] = source.startOffset;
    await _player.add(_toMedia(source));
  }

  @override
  Future<void> appendSources(List<PlaybackTrackSource> sources) async {
    if (sources.isEmpty) return;
    for (final source in sources) {
      await appendSource(source);
    }
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) async {
    final len = _player.state.playlist.medias.length;
    final clamped = index.clamp(0, _sources.length);
    _sources.insert(clamped, source);
    _offsetByUid[source.uid] = source.startOffset;
    await _player.add(_toMedia(source));
    if (index >= 0 && index < len) {
      await _player.move(len, index);
    }
  }

  @override
  Future<void> insertSources(
    int index,
    List<PlaybackTrackSource> sources,
  ) async {
    if (sources.isEmpty) return;
    _mutatingQueue = true;
    try {
      for (var i = 0; i < sources.length; i++) {
        await insertSource(index + i, sources[i]);
      }
    } finally {
      _mutatingQueue = false;
      _syncActiveOffset();
    }
  }

  @override
  Future<void> removeSourceAt(int index) async {
    if (index < 0 || index >= _player.state.playlist.medias.length) return;
    _mutatingQueue = true;
    try {
      if (index < _sources.length) {
        final removed = _sources.removeAt(index);
        _offsetByUid.remove(removed.uid);
      }
      await _player.remove(index);
    } finally {
      _mutatingQueue = false;
      _syncActiveOffset();
    }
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
      for (var i = index + 1; i < _sources.length; i++) {
        _offsetByUid.remove(_sources[i].uid);
      }
      _sources.removeRange(index + 1, _sources.length);
    }
    if (index + 1 >= len) return;
    // Fast O(1) mpv `playlist-clear` removes all entries except the current one;
    // safe when the current track is at index 0 (nothing precedes it).
    if (index == 0 && index == _player.state.playlist.index) {
      final platform = _player.platform;
      if (!kIsWeb && platform is NativePlayer) {
        try {
          // ignore: avoid_dynamic_calls
          await (platform as dynamic).command(const ['playlist-clear']);
          return;
        } catch (_) {
          // Fall back to per-index removal below.
        }
      }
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
      final prev = _sources[index];
      if (prev.uid != source.uid) {
        _offsetByUid.remove(prev.uid);
      }
      _sources[index] = source;
    }
    _offsetByUid[source.uid] = source.startOffset;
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
    final safeNextIdx = nextCurrentIndex.clamp(0, nextSources.length - 1);
    _mutatingQueue = true;
    try {
      _sources
        ..clear()
        ..addAll(nextSources);
      _rebuildOffsetMap(nextSources);
      _activeStartOffset = nextSources[safeNextIdx].startOffset;
      for (var i = len - 1; i > oldIdx; i--) {
        await _player.remove(i);
      }
      for (var i = oldIdx - 1; i >= 0; i--) {
        await _player.remove(i);
      }
      for (var i = 0; i < safeNextIdx; i++) {
        final curLen = _player.state.playlist.medias.length;
        await _player.add(_toMedia(nextSources[i]));
        await _player.move(curLen, i);
      }
      for (var i = safeNextIdx + 1; i < nextSources.length; i++) {
        await _player.add(_toMedia(nextSources[i]));
      }
    } finally {
      _mutatingQueue = false;
      _syncActiveOffset(
        uid: nextSources[safeNextIdx].uid,
        index: safeNextIdx,
      );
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
      await _configureNetworkProperties(standby);
      await standby.setVolume(0.0);
      await standby.setPlaylistMode(_toPlaylistMode(_repeatMode));
      if ((_playbackSpeed - 1.0).abs() > 0.001) {
        await standby.setRate(_playbackSpeed);
      }
      await _applyReplayGainPropertiesOnly(
        standby,
        index: safeIdx,
        sourcesOverride: sources,
      );
      await _setPlayerProperty(
        standby,
        'gapless-audio',
        _gaplessEnabled ? 'yes' : 'no',
      );
      if (_selectedAudioDeviceId != AudioOutputDevice.auto.id) {
        final device = _findAudioDevice(_selectedAudioDeviceId, standby);
        await standby.setAudioDevice(device);
      }
      if (_visualizerEnabled || _equalizerConfig.isActive) {
        await _applyAudioFilters(standby);
      }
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
      final oldPlayer = _player;

      _sources
        ..clear()
        ..addAll(sources);
      _rebuildOffsetMap(sources);
      _activeStartOffset = sources[safeIdx].startOffset;

      await _applyReplayGainAndVolume(
        target: standby,
        index: safeIdx,
        sourcesOverride: sources,
      );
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
    await _applyReplayGainAndVolume(index: index);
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
  Future<void> setVolume(double volume01) {
    _userVolume = volume01.clamp(0.0, 1.0);
    return _applyReplayGainAndVolume();
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) {
    _repeatMode = mode;
    return _player.setPlaylistMode(_toPlaylistMode(mode));
  }

  Future<void> _configureNetworkProperties(Player target) async {
    const props = <String, String>{
      'volume-max': '200',
      'network-timeout': '15',
      'cache': 'yes',
      'demuxer-readahead-secs': '30',
      'demuxer-max-bytes': '32MiB',
      'demuxer-max-back-bytes': '16MiB',
      'cache-pause-initial': 'yes',
      'cache-pause-wait': '2',
      'stream-lavf-o':
          'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,reconnect_delay_max=5,rw_timeout=15000000',
    };
    for (final entry in props.entries) {
      await _setPlayerProperty(target, entry.key, entry.value);
    }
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

  Future<String> _getPlayerProperty(Player target, String key) async {
    final platform = target.platform;
    if (!kIsWeb && platform is NativePlayer) {
      try {
        // ignore: avoid_dynamic_calls
        final val = await (platform as dynamic).getProperty(key);
        return val is String ? val : '';
      } catch (_) {
        return '';
      }
    }
    return '';
  }

  AudioDevice _findAudioDevice(String deviceId, Player target) {
    if (deviceId == AudioOutputDevice.auto.id) {
      return AudioDevice.auto();
    }
    for (final d in target.state.audioDevices) {
      if (d.name == deviceId) return d;
    }
    for (final d in _player.state.audioDevices) {
      if (d.name == deviceId) return d;
    }
    return AudioDevice(deviceId, '');
  }

  Future<void> _applyAudioFilters(Player target) {
    final chain = buildMpvAudioFilterChain(
      equalizer: _equalizerConfig,
      visualizerFilter: _visualizerEnabled ? _activeVisualizerFilter : null,
    );
    return _setPlayerProperty(target, 'af', chain);
  }

  @override
  Future<void> setAudioDevice(String deviceId) async {
    final normalized =
        deviceId.trim().isEmpty ? AudioOutputDevice.auto.id : deviceId.trim();
    _selectedAudioDeviceId = normalized;
    final device = _findAudioDevice(normalized, _player);
    _logInfo('[media_kit] Audio output device -> ${device.name}');
    await _player.setAudioDevice(device);
  }

  @override
  Future<void> setEqualizer(EqualizerConfig config) async {
    _equalizerConfig = config;
    if (kIsWeb) return;
    _logInfo(
      '[media_kit] Equalizer -> enabled=${config.enabled}, '
      'preset=${config.presetName}',
    );
    await _applyAudioFilters(_player);
  }

  @override
  Future<void> setCrossfadeMultiplier(double multiplier) {
    final next = multiplier.isFinite ? multiplier.clamp(0.0, 1.0) : 1.0;
    if ((next - _crossfadeMultiplier).abs() < 0.001) {
      return Future.value();
    }
    _crossfadeMultiplier = next;
    return _applyReplayGainAndVolume();
  }

  @override
  Future<void> setPlaybackSpeed(double speed) {
    final clamped = speed.isFinite ? speed.clamp(0.5, 2.0) : 1.0;
    _playbackSpeed = clamped;
    _logInfo('[media_kit] Playback speed -> ${clamped.toStringAsFixed(2)}x');
    return _player.setRate(clamped);
  }

  @override
  Future<void> setVisualizerEnabled(bool enabled) async {
    if (kIsWeb) return;
    if (_visualizerEnabled == enabled) return;
    _visualizerEnabled = enabled;
    if (enabled) {
      _activeVisualizerFilter = _spectralFilter;
      _emptyVisualizerPolls = 0;
      _visualizerEnvelope.reset();
      await _applyAudioFilters(_player);
      if (_player.state.playing) {
        _startVisualizerTimer();
      } else if (!_visualizerController.isClosed) {
        _visualizerController.add(_zeroVisualizerBands);
      }
    } else {
      _stopVisualizerTimer();
      _visualizerEnvelope.reset();
      await _applyAudioFilters(_player);
      if (!_visualizerController.isClosed) {
        _visualizerController.add(_zeroVisualizerBands);
      }
    }
  }

  void _startVisualizerTimer() {
    _visualizerTimer?.cancel();
    _visualizerTimer = Timer.periodic(
      const Duration(milliseconds: 25),
      (_) => unawaited(_pollVisualizerSample()),
    );
  }

  void _stopVisualizerTimer() {
    _visualizerTimer?.cancel();
    _visualizerTimer = null;
    _pollingVisualizer = false;
  }

  Future<void> _pollVisualizerSample() async {
    if (_pollingVisualizer ||
        !_visualizerEnabled ||
        _visualizerController.isClosed) {
      return;
    }
    if (!_player.state.playing) {
      _stopVisualizerTimer();
      _visualizerEnvelope.reset();
      _visualizerController.add(_zeroVisualizerBands);
      return;
    }
    _pollingVisualizer = true;
    try {
      final raw = await _getPlayerProperty(_player, 'af-metadata/astats');
      if (!_visualizerEnabled || _visualizerController.isClosed) return;
      if (raw.isEmpty) {
        _emptyVisualizerPolls++;
        // If bundled libmpv lacks `aspectralstats`, fall back cleanly to `astats` only.
        if (_activeVisualizerFilter == _spectralFilter &&
            _emptyVisualizerPolls >= 8) {
          _activeVisualizerFilter = _astatsOnlyFilter;
          _emptyVisualizerPolls = 0;
          await _applyAudioFilters(_player);
        }
        _visualizerController.add(_zeroVisualizerBands);
        return;
      }
      _emptyVisualizerPolls = 0;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final bands = computeVisualizerBandsFromAstats(
          decoded,
          tick: _visualizerTick++,
          envelope: _visualizerEnvelope,
        );
        if (!_visualizerController.isClosed) {
          _visualizerController.add(bands);
        }
      }
    } catch (_) {
      // Malformed/transient metadata during track transitions; ignore.
    } finally {
      _pollingVisualizer = false;
    }
  }

  static double? _parseNumericStat(Object? raw) {
    if (raw == null) return null;
    if (raw is num) {
      final v = raw.toDouble();
      return v.isFinite ? v : null;
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    final parsed = double.tryParse(str);
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }

  static double _logFreqPos(double hz) {
    const minHz = 55.0;
    const maxHz = 14000.0;
    final clamped = hz.clamp(minHz, maxHz);
    return (math.log(clamped / minHz) / math.log(maxHz / minHz)).clamp(0.0, 1.0);
  }

  /// Converts libmpv `af-metadata/astats` (+ optional `aspectralstats`) JSON
  /// fields into [bandCount] normalized (`0.0..1.0`) visualizer levels with
  /// adaptive auto-gain, beat onset detection, and frequency-domain shaping.
  @visibleForTesting
  static List<double> computeVisualizerBandsFromAstats(
    Map<String, dynamic> meta, {
    int bandCount = 24,
    int tick = 0,
    VisualizerEnvelopeState? envelope,
  }) {
    if (bandCount <= 0) return const [];
    final rmsDb = _parseNumericStat(meta['lavfi.astats.Overall.RMS_level']);
    final peakDb = _parseNumericStat(meta['lavfi.astats.Overall.Peak_level']);
    if ((rmsDb == null || rmsDb <= -58.0) &&
        (peakDb == null || peakDb <= -55.0)) {
      envelope?.decayTowardsSilence();
      return List<double>.filled(bandCount, 0.0);
    }

    final effRmsDb = rmsDb ?? (peakDb! - 6.0);
    final effPeakDb = peakDb ?? (effRmsDb + 4.0);

    // Adaptive auto-gain so mastered music (-16..-6 dB) uses the full 0..1 range
    // instead of hovering flat near 0.85.
    final env = envelope;
    final double floorDb;
    final double ceilDb;
    final double onset;
    if (env != null) {
      final sample = env.update(effRmsDb, effPeakDb);
      floorDb = sample.floorDb;
      ceilDb = sample.ceilDb;
      onset = sample.onset;
    } else {
      floorDb = -42.0;
      ceilDb = -2.0;
      onset = ((effPeakDb - effRmsDb - 4.0) / 10.0).clamp(0.0, 1.0);
    }

    final span = math.max(10.0, ceilDb - floorDb);
    final normRms = ((effRmsDb - floorDb) / span).clamp(0.0, 1.0);
    final normPeak = ((effPeakDb - floorDb) / span).clamp(0.0, 1.0);
    final crest = ((effPeakDb - effRmsDb) / 14.0).clamp(0.0, 1.0);

    // Power curve expands quiet-vs-loud contrast and beat transients.
    final baseDrive = math
        .pow((normRms * 0.52 + normPeak * 0.48).clamp(0.0, 1.0), 1.55)
        .toDouble();
    final energy = (baseDrive * 0.88 + onset * 0.48).clamp(0.0, 1.0);

    final leftRmsDb = _parseNumericStat(meta['lavfi.astats.1.RMS_level']);
    final rightRmsDb = _parseNumericStat(meta['lavfi.astats.2.RMS_level']);
    final stereoTilt = (leftRmsDb != null && rightRmsDb != null)
        ? ((rightRmsDb - leftRmsDb) / 12.0).clamp(-0.35, 0.35)
        : 0.0;

    // Real FFT frequency statistics from `aspectralstats` when available.
    final centroid1 = _parseNumericStat(meta['lavfi.aspectralstats.1.centroid']);
    final centroid2 = _parseNumericStat(meta['lavfi.aspectralstats.2.centroid']);
    final spread1 = _parseNumericStat(meta['lavfi.aspectralstats.1.spread']);
    final rolloff1 = _parseNumericStat(meta['lavfi.aspectralstats.1.rolloff']);
    final flux1 = _parseNumericStat(meta['lavfi.aspectralstats.1.flux']);
    final flatness1 = _parseNumericStat(meta['lavfi.aspectralstats.1.flatness']);

    final hasSpectral = centroid1 != null || centroid2 != null;
    final double centroidPos;
    final double spreadWidth;
    final double rolloffPos;
    final double fluxBoost;
    final double airLift;

    if (hasSpectral) {
      final centroidHz = (centroid1 != null && centroid2 != null)
          ? (centroid1 + centroid2) * 0.5
          : (centroid1 ?? centroid2!);
      centroidPos = _logFreqPos(centroidHz);
      final spreadHz = (spread1 ?? 1400.0).clamp(200.0, 8000.0);
      spreadWidth = (0.14 + (spreadHz / 8000.0) * 0.28).clamp(0.14, 0.42);
      rolloffPos = rolloff1 != null
          ? _logFreqPos(rolloff1).clamp(centroidPos + 0.08, 1.0)
          : 0.92;
      fluxBoost = ((flux1 ?? 0.0) * 9.0).clamp(0.0, 0.55);
      airLift = ((flatness1 ?? 0.05) * 2.2).clamp(0.0, 0.45);
    } else {
      final zcr1 =
          _parseNumericStat(meta['lavfi.astats.1.Zero_crossings_rate']) ?? 0.05;
      final zcr2 =
          _parseNumericStat(meta['lavfi.astats.2.Zero_crossings_rate']) ?? zcr1;
      final avgZcr = ((zcr1 + zcr2) * 0.5).clamp(0.0, 0.45);
      centroidPos = (0.12 + (avgZcr / 0.22) * 0.72).clamp(0.12, 0.86);
      spreadWidth = 0.24;
      rolloffPos = (centroidPos + 0.30).clamp(0.45, 0.98);
      fluxBoost = onset * 0.40;
      airLift = (avgZcr * 1.4).clamp(0.0, 0.35);
    }

    final bands = List<double>.filled(bandCount, 0.0);
    final phase = tick * 0.28;
    for (var i = 0; i < bandCount; i++) {
      final norm = bandCount == 1 ? 0.5 : i / (bandCount - 1);

      // Primary frequency-domain bell centered at real spectral centroid.
      final dist = (norm - centroidPos) / spreadWidth;
      final spectralPeak = math.exp(-0.5 * dist * dist);

      // Roll off high bars smoothly above the real spectral rolloff frequency.
      final aboveRolloff = norm > rolloffPos
          ? math.exp(-4.5 * (norm - rolloffPos))
          : 1.0;

      // Sub-bass kick punch on the lowest bars driven by beat onset & crest.
      final bassMask = math.max(0.0, 1.0 - norm * 3.4);
      final bassPunch = bassMask * (onset * 0.72 + crest * 0.34);

      // Treble / hi-hat sparkle on upper bars driven by spectral flatness & flux.
      final trebleMask = math.max(0.0, (norm - 0.58) / 0.42);
      final trebleEnergy = trebleMask * (airLift * 0.65 + fluxBoost * 0.45);

      // Subtle stereo balance across left/right bars.
      final stereoGain = 1.0 + stereoTilt * (norm * 2.0 - 1.0);

      // Fine harmonic micro-variation so adjacent bars separate crisply.
      final shimmer =
          0.86 +
          0.14 *
              math.sin(phase + i * 1.15 + centroidPos * 6.0) *
              math.cos(i * 0.65 - phase * 0.5);

      final shaped =
          ((0.08 + spectralPeak * 0.92) * aboveRolloff * energy +
              bassPunch +
              spectralPeak * fluxBoost * 0.48 +
              trebleEnergy) *
          stereoGain *
          shimmer;

      bands[i] = shaped.clamp(0.0, 1.0);
    }
    return bands;
  }

  String get _nativeReplayGainMode =>
      (_replayGainMode == ReplayGainMode.album ||
              (_replayGainMode == ReplayGainMode.auto &&
                  _preferAlbumReplayGain))
          ? 'album'
          : 'track';

  Future<void> _applyReplayGainPropertiesOnly(
    Player player, {
    int? index,
    List<PlaybackTrackSource>? sourcesOverride,
  }) async {
    final srcs = sourcesOverride ?? _sources;
    final idx = index ?? player.state.playlist.index;
    final track = (idx >= 0 && idx < srcs.length) ? srcs[idx].track : null;

    if (_replayGainMode == ReplayGainMode.off) {
      await _setPlayerProperty(player, 'replaygain', 'no');
      return;
    }
    if (track != null && track.replayGain.hasAny) {
      await _setPlayerProperty(player, 'replaygain', 'no');
      return;
    }
    await _setPlayerProperty(player, 'replaygain', _nativeReplayGainMode);
    await _setPlayerProperty(
      player,
      'replaygain-preamp',
      _replayGainPreAmpDb.toStringAsFixed(1),
    );
  }

  Future<void> _applyReplayGainAndVolume({
    Player? target,
    int? index,
    List<PlaybackTrackSource>? sourcesOverride,
  }) async {
    final player = target ?? _player;
    final srcs = sourcesOverride ?? _sources;
    final idx = index ?? player.state.playlist.index;
    final track = (idx >= 0 && idx < srcs.length) ? srcs[idx].track : null;

    if (_replayGainMode == ReplayGainMode.off) {
      await _setPlayerProperty(player, 'replaygain', 'no');
      await player.setVolume(
        (_userVolume * _crossfadeMultiplier * 100.0).clamp(0.0, 100.0),
      );
      return;
    }

    if (track != null && track.replayGain.hasAny) {
      final rgScale = computeReplayGainScale(
        track.replayGain,
        _replayGainMode,
        preferAlbum: _preferAlbumReplayGain,
        preAmpDb: _replayGainPreAmpDb,
        maxScale: 2.0,
      );
      await _setPlayerProperty(player, 'replaygain', 'no');
      final maxVol = kIsWeb ? 100.0 : 200.0;
      final effectiveVol =
          (_userVolume * _crossfadeMultiplier * 100.0 * rgScale)
              .clamp(0.0, maxVol);
      await player.setVolume(effectiveVol);
      return;
    }

    await _setPlayerProperty(player, 'replaygain', _nativeReplayGainMode);
    await _setPlayerProperty(
      player,
      'replaygain-preamp',
      _replayGainPreAmpDb.toStringAsFixed(1),
    );
    await player.setVolume(
      (_userVolume * _crossfadeMultiplier * 100.0).clamp(0.0, 100.0),
    );
  }

  @override
  Future<void> setReplayGain(
    ReplayGainMode mode, {
    double preAmpDb = 0.0,
    bool preferAlbum = false,
  }) {
    _replayGainMode = mode;
    _replayGainPreAmpDb = preAmpDb.isFinite ? preAmpDb.clamp(-6.0, 6.0) : 0.0;
    _preferAlbumReplayGain = preferAlbum;
    _logInfo(
      '[media_kit] ReplayGain -> mode=${mode.id}, '
      'preAmp=${_replayGainPreAmpDb.toStringAsFixed(1)}dB, '
      'preferAlbum=$_preferAlbumReplayGain',
    );
    return _applyReplayGainAndVolume();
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
    _stopVisualizerTimer();
    if (_visualizerEnabled || _equalizerConfig.isActive) {
      _visualizerEnabled = false;
      _equalizerConfig = const EqualizerConfig.flat();
      await _setPlayerProperty(_player, 'af', '');
    }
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
    await _visualizerController.close();
    await _audioDevicesController.close();
    await _player.dispose();
  }
}

/// Adaptive auto-gain + beat onset tracker for real-time audio visualization.
///
/// Tracks rolling floor/ceiling dB bounds over the recent ~2.5 seconds so
/// heavily mastered tracks (-14..-6 dBFS) animate across the full `0..1` bar
/// range instead of hovering flat near the top.
@visibleForTesting
class VisualizerEnvelopeState {
  double _floorDb = -40.0;
  double _ceilDb = -4.0;
  double _emaRmsDb = -24.0;
  bool _initialized = false;

  void reset() {
    _floorDb = -40.0;
    _ceilDb = -4.0;
    _emaRmsDb = -24.0;
    _initialized = false;
  }

  void decayTowardsSilence() {
    _floorDb = _floorDb * 0.92 + (-45.0) * 0.08;
    _ceilDb = _ceilDb * 0.92 + (-12.0) * 0.08;
    _emaRmsDb = _emaRmsDb * 0.85 + (-55.0) * 0.15;
  }

  ({double floorDb, double ceilDb, double onset}) update(
    double rmsDb,
    double peakDb,
  ) {
    if (!_initialized) {
      _initialized = true;
      _emaRmsDb = rmsDb;
      _floorDb = math.max(-55.0, rmsDb - 14.0);
      _ceilDb = math.min(0.0, math.max(peakDb, rmsDb + 6.0));
    }

    // Beat onset: positive jump above recent ~150ms RMS average.
    final deltaDb = rmsDb - _emaRmsDb;
    final onset = (deltaDb / 4.5).clamp(0.0, 1.0);
    _emaRmsDb += deltaDb * (deltaDb > 0 ? 0.28 : 0.14);

    // Track dynamic floor: drop quickly for quiet passages, drift up slowly
    // during sustained loud sections so beats stay punchy.
    final targetFloor = math.max(-55.0, rmsDb - 11.0);
    if (targetFloor < _floorDb) {
      _floorDb += (targetFloor - _floorDb) * 0.25;
    } else {
      _floorDb += (targetFloor - _floorDb) * 0.035;
    }

    // Track ceiling: snap up on loud peaks, relax slowly toward active level.
    final targetCeil = math.min(0.0, math.max(peakDb, rmsDb + 4.0));
    if (targetCeil > _ceilDb) {
      _ceilDb += (targetCeil - _ceilDb) * 0.45;
    } else {
      _ceilDb += (targetCeil - _ceilDb) * 0.025;
    }

    if (_ceilDb - _floorDb < 10.0) {
      _floorDb = math.max(-58.0, _ceilDb - 10.0);
    }

    return (floorDb: _floorDb, ceilDb: _ceilDb, onset: onset);
  }
}
