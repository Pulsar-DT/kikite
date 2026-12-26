import 'dart:async';

import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';

class FakePlayerService with NoOpDualDeckCrossfadeMixin implements PlayerService {
  final StreamController<bool> _playingCtrl = StreamController<bool>.broadcast();
  final StreamController<Duration> _positionCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durationCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _bufferCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _bufferingCtrl =
      StreamController<bool>.broadcast();
  final StreamController<EngineIndexEvent> _indexCtrl =
      StreamController<EngineIndexEvent>.broadcast();
  final StreamController<bool> _completedCtrl =
      StreamController<bool>.broadcast();
  final StreamController<String> _errorCtrl =
      StreamController<String>.broadcast();
  final StreamController<double?> _bitrateCtrl =
      StreamController<double?>.broadcast();
  final StreamController<List<double>> _visualizerCtrl =
      StreamController<List<double>>.broadcast();
  final StreamController<List<AudioOutputDevice>> _audioDevicesCtrl =
      StreamController<List<AudioOutputDevice>>.broadcast();

  final List<PlaybackTrackSource> sources = [];
  final List<String> opsLog = [];
  final List<Duration> openInitialPositions = [];
  final List<Duration> seekHistory = [];

  int openPlaylistCount = 0;
  int seekCount = 0;
  int jumpCount = 0;
  bool failOnOpen = false;
  int failOpenRemaining = 0;
  String simulatedError = 'Simulated audio decode error';

  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _buffer = Duration.zero;
  bool _buffering = false;
  int _index = -1;
  double _volume = 1.0;
  RepeatMode repeatMode = RepeatMode.off;
  ReplayGainMode replayGainMode = ReplayGainMode.auto;
  double replayGainPreAmpDb = 0.0;
  double replayGainFallbackPreAmpDb = 0.0;
  bool preferAlbumReplayGain = false;
  bool gaplessEnabled = true;
  bool supportsRealVisualizerValue = false;
  bool visualizerEnabled = false;
  List<AudioOutputDevice> fakeAudioDevices = const [AudioOutputDevice.auto];
  String selectedDeviceId = AudioOutputDevice.auto.id;
  EqualizerConfig equalizerConfig = const EqualizerConfig.flat();
  AudioDspConfig dspConfig = const AudioDspConfig();
  double crossfadeMultiplier = 1.0;
  final List<double> crossfadeHistory = [];
  double playbackSpeed = 1.0;
  bool currentTrackStarred = false;
  final List<bool> starredHistory = [];
  bool shuffleModeEnabled = false;
  final List<bool> shuffleHistory = [];
  final List<double> playbackSpeedHistory = [];

  @override
  Stream<bool> get playingStream => _playingCtrl.stream;
  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;
  @override
  Stream<Duration> get durationStream => _durationCtrl.stream;
  @override
  Stream<Duration> get bufferStream => _bufferCtrl.stream;
  @override
  Stream<bool> get bufferingStream => _bufferingCtrl.stream;
  @override
  Stream<EngineIndexEvent> get indexStream => _indexCtrl.stream;
  @override
  Stream<bool> get completedStream => _completedCtrl.stream;
  @override
  Stream<String> get errorStream => _errorCtrl.stream;
  @override
  Stream<double?> get audioBitrateStream => _bitrateCtrl.stream;
  @override
  Stream<List<double>> get visualizerBandsStream => _visualizerCtrl.stream;
  @override
  List<AudioOutputDevice> get audioDevices => fakeAudioDevices;
  @override
  Stream<List<AudioOutputDevice>> get audioDevicesStream =>
      _audioDevicesCtrl.stream;
  @override
  String get selectedAudioDeviceId => selectedDeviceId;
  @override
  bool get supportsRealVisualizer => supportsRealVisualizerValue;

  int handoffCount = 0;
  bool failNextHandoff = false;
  bool simulateSeekable = true;
  Completer<void>? pendingHandoffGate;
  Duration _activeStartOffset = Duration.zero;
  Future<void> Function(Duration position)? _onSeekBeforeOffset;

  @override
  bool get playing => _playing;
  @override
  bool get isStreamSeekable =>
      _activeStartOffset == Duration.zero && simulateSeekable;
  @override
  Duration get position => _position;
  @override
  Duration get duration => _duration;
  @override
  Duration get buffer => _buffer;
  @override
  bool get buffering => _buffering;
  @override
  int get currentIndex => _index;
  @override
  double get volume => _volume;

  String? get activeUid =>
      _index >= 0 && _index < sources.length ? sources[_index].uid : null;

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> newSources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    openPlaylistCount += 1;
    openInitialPositions.add(initialPosition);
    opsLog.add('openPlaylist(${newSources.length}, idx=$initialIndex)');
    sources
      ..clear()
      ..addAll(newSources);
    _index = sources.isEmpty ? -1 : initialIndex.clamp(0, sources.length - 1);
    _activeStartOffset =
        _index >= 0 ? sources[_index].startOffset : Duration.zero;
    _position = _activeStartOffset > Duration.zero
        ? _activeStartOffset
        : (initialPosition.isNegative ? Duration.zero : initialPosition);
    if (_index >= 0) {
      _duration = Duration(seconds: sources[_index].track.duration);
      _durationCtrl.add(_duration);
      _indexCtrl.add(EngineIndexEvent(index: _index, uid: sources[_index].uid));
    }
    if (failOnOpen || failOpenRemaining > 0) {
      if (failOpenRemaining > 0) failOpenRemaining -= 1;
      _playing = false;
      _playingCtrl.add(false);
      _errorCtrl.add(simulatedError);
      return;
    }
    _playing = play;
    _playingCtrl.add(_playing);
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) async {
    opsLog.add('append(${source.track.id})');
    sources.add(source);
  }

  @override
  Future<void> appendSources(List<PlaybackTrackSource> nextSources) async {
    for (final s in nextSources) {
      await appendSource(s);
    }
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) async {
    opsLog.add('insert($index, ${source.track.id})');
    final target = index.clamp(0, sources.length);
    sources.insert(target, source);
    if (_index >= target && _index >= 0) {
      _index += 1;
    }
  }

  @override
  Future<void> insertSources(
    int index,
    List<PlaybackTrackSource> nextSources,
  ) async {
    for (var i = 0; i < nextSources.length; i++) {
      await insertSource(index + i, nextSources[i]);
    }
  }

  @override
  Future<void> removeSourceAt(int index) async {
    opsLog.add('remove($index)');
    if (index < 0 || index >= sources.length) return;
    sources.removeAt(index);
    if (sources.isEmpty) {
      _index = -1;
    } else if (_index > index) {
      _index -= 1;
    } else if (_index >= sources.length) {
      _index = sources.length - 1;
    }
  }

  @override
  Future<void> moveSource(int oldIndex, int targetIndex) async {
    opsLog.add('move($oldIndex->$targetIndex)');
    final activeId = activeUid;
    final moved = sources.removeAt(oldIndex);
    sources.insert(targetIndex, moved);
    if (activeId != null) {
      _index = sources.indexWhere((s) => s.uid == activeId);
    }
  }

  @override
  Future<void> clearAfter(int index) async {
    opsLog.add('clearAfter($index)');
    if (index + 1 < sources.length) {
      sources.removeRange(index + 1, sources.length);
    }
  }

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) async {
    opsLog.add('replace($index, ${source.track.id})');
    if (index >= 0 && index < sources.length) {
      sources[index] = source;
    }
  }

  @override
  Future<void> updateTrackMetadata(int index, Track track) async {
    opsLog.add('updateTrackMetadata($index, ${track.id})');
    if (index >= 0 && index < sources.length) {
      final prev = sources[index];
      sources[index] = PlaybackTrackSource(
        uid: prev.uid,
        track: track,
        uri: prev.uri,
        quality: prev.quality,
        startOffset: prev.startOffset,
        localPath: prev.localPath,
        localCoverPath: prev.localCoverPath,
      );
    }
  }

  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) async {
    opsLog.add('reconcile(${nextSources.length}, idx=$nextCurrentIndex)');
    sources
      ..clear()
      ..addAll(nextSources);
    _index = nextCurrentIndex;
    _activeStartOffset =
        (_index >= 0 && _index < sources.length)
            ? sources[_index].startOffset
            : Duration.zero;
  }

  @override
  Future<bool> handoffActivePlaylist(
    List<PlaybackTrackSource> newSources, {
    required int initialIndex,
    required Duration streamPosition,
    Duration? handoffAt,
    bool play = true,
    bool Function()? isCancelled,
  }) async {
    opsLog.add(
      'handoff(${newSources.length}, idx=$initialIndex, pos=${streamPosition.inSeconds}s, target=${handoffAt?.inSeconds}s)',
    );
    if (pendingHandoffGate != null && !pendingHandoffGate!.isCompleted) {
      await pendingHandoffGate!.future;
    }
    if (isCancelled?.call() ?? false) return false;
    if (failNextHandoff) {
      failNextHandoff = false;
      return false;
    }
    handoffCount += 1;
    sources
      ..clear()
      ..addAll(newSources);
    _index = sources.isEmpty ? -1 : initialIndex.clamp(0, sources.length - 1);
    _activeStartOffset =
        _index >= 0 ? sources[_index].startOffset : Duration.zero;
    _position = _activeStartOffset + streamPosition;
    if (_index >= 0) {
      _duration = Duration(seconds: sources[_index].track.duration);
      _durationCtrl.add(_duration);
    }
    _positionCtrl.add(_position);
    _playing = play;
    _playingCtrl.add(_playing);
    return true;
  }

  bool? lastJumpPlay;

  @override
  Future<void> jumpToIndex(int index, {bool? play}) async {
    jumpCount += 1;
    lastJumpPlay = play;
    opsLog.add('jump($index)');
    if (index < 0 || index >= sources.length) return;
    _index = index;
    _activeStartOffset = sources[index].startOffset;
    _position = _activeStartOffset;
    _duration = Duration(seconds: sources[index].track.duration);
    _durationCtrl.add(_duration);
    _positionCtrl.add(_position);
    _indexCtrl.add(EngineIndexEvent(index: _index, uid: sources[index].uid));
    if (failOnOpen || failOpenRemaining > 0) {
      if (failOpenRemaining > 0) failOpenRemaining -= 1;
      _errorCtrl.add(simulatedError);
      return;
    }
    if (play != null) {
      _playing = play;
      _playingCtrl.add(play);
    } else {
      _playing = true;
      _playingCtrl.add(true);
    }
  }

  @override
  Future<void> play() async {
    _playing = true;
    _playingCtrl.add(true);
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _playingCtrl.add(false);
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _playingCtrl.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    seekCount += 1;
    seekHistory.add(position);
    if ((_activeStartOffset > Duration.zero || !isStreamSeekable) &&
        _onSeekBeforeOffset != null) {
      await _onSeekBeforeOffset!(position);
      return;
    }
    _position = position;
    _positionCtrl.add(position);
  }

  @override
  Future<void> setVolume(double volume01) async {
    _volume = volume01.clamp(0.0, 1.0);
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    repeatMode = mode;
  }

  @override
  void setCurrentTrackStarred(bool starred) {
    currentTrackStarred = starred;
    starredHistory.add(starred);
    opsLog.add('setCurrentTrackStarred($starred)');
  }

  @override
  void setShuffleModeEnabled(bool enabled) {
    shuffleModeEnabled = enabled;
    shuffleHistory.add(enabled);
    opsLog.add('setShuffleModeEnabled($enabled)');
  }

  @override
  Future<void> setReplayGain(
    ReplayGainMode mode, {
    double preAmpDb = 0.0,
    double fallbackPreAmpDb = 0.0,
    bool preferAlbum = false,
    bool deferApply = false,
  }) async {
    replayGainMode = mode;
    replayGainPreAmpDb = preAmpDb;
    replayGainFallbackPreAmpDb = fallbackPreAmpDb;
    preferAlbumReplayGain = preferAlbum;
    opsLog.add('setReplayGain(${mode.id}, album=$preferAlbum)');
  }

  @override
  Future<void> setGapless(bool enabled) async {
    gaplessEnabled = enabled;
  }

  @override
  Future<void> setVisualizerEnabled(bool enabled) async {
    visualizerEnabled = enabled;
  }

  @override
  Future<void> setAudioDevice(String deviceId) async {
    selectedDeviceId = deviceId;
    opsLog.add('setAudioDevice($deviceId)');
  }

  @override
  Future<void> setEqualizer(EqualizerConfig config) async {
    equalizerConfig = config;
    opsLog.add('setEqualizer(${config.enabled}:${config.presetName})');
  }

  @override
  Future<void> setDspConfig(AudioDspConfig config) async {
    dspConfig = config;
    opsLog.add(
      'setDspConfig(excl=${config.audioExclusiveMode},'
      'skip=${config.skipSilence},mono=${config.monoDownmix},'
      'bal=${config.stereoBalance.toStringAsFixed(2)},'
      'pitch=${config.pitchSemitones.toStringAsFixed(1)})',
    );
  }

  @override
  Future<void> setCrossfadeMultiplier(double multiplier) async {
    crossfadeMultiplier = multiplier.clamp(0.0, 1.0);
    crossfadeHistory.add(crossfadeMultiplier);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.isFinite ? speed.clamp(0.5, 2.0) : 1.0;
    playbackSpeed = clamped;
    playbackSpeedHistory.add(clamped);
    opsLog.add('setPlaybackSpeed(${clamped.toStringAsFixed(2)})');
  }

  void simulateAudioDevices(List<AudioOutputDevice> devices) {
    fakeAudioDevices = List<AudioOutputDevice>.unmodifiable(devices);
    _audioDevicesCtrl.add(fakeAudioDevices);
  }

  void simulateAutoAdvance(int nextIndex) {
    if (nextIndex < 0 || nextIndex >= sources.length) return;
    _index = nextIndex;
    _activeStartOffset = sources[nextIndex].startOffset;
    _position = _activeStartOffset;
    _duration = Duration(seconds: sources[nextIndex].track.duration);
    _durationCtrl.add(_duration);
    _indexCtrl.add(EngineIndexEvent(index: _index, uid: sources[nextIndex].uid));
  }

  void simulateBuffering(bool buffering) {
    _buffering = buffering;
    _bufferingCtrl.add(buffering);
  }

  void simulateVisualizerBands(List<double> bands) {
    _visualizerCtrl.add(bands);
  }

  void simulatePosition(Duration position) {
    _position = position;
    _positionCtrl.add(position);
  }

  void simulateDuration(Duration duration) {
    _duration = duration;
    _durationCtrl.add(duration);
  }

  void simulateBuffer(Duration buffer) {
    _buffer = buffer;
    _bufferCtrl.add(buffer);
  }

  void simulateCompleted([bool completed = true]) {
    _completedCtrl.add(completed);
  }

  void simulateError(String message) {
    _errorCtrl.add(message);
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
    await _playingCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _bufferCtrl.close();
    await _bufferingCtrl.close();
    await _indexCtrl.close();
    await _completedCtrl.close();
    await _errorCtrl.close();
    await _bitrateCtrl.close();
    await _visualizerCtrl.close();
    await _audioDevicesCtrl.close();
  }
}
