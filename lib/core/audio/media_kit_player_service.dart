import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Track;

import '../api/subsonic_models.dart' show ServerConfig, Track;
import '../lifecycle/power_lifecycle.dart';
import '../logging/app_logger.dart';
import 'equalizer.dart';
import 'playback_quality.dart';
import 'player_service.dart';
import 'queue_engine.dart';
import 'web_visualizer.dart';

/// Desktop/Linux/Windows/Web playback engine powered by `media_kit` (libmpv).
class MediaKitPlayerService implements PlayerService {
  MediaKitPlayerService({
    Player? player,
    this._logger,
    this._getActiveServer,
    AppPowerLifecycle? powerLifecycle,
    @visibleForTesting this._standbyPlayerFactory,
  }) : _injectedPlayer = player != null,
       _powerLifecycle = powerLifecycle ?? AppPowerLifecycle.instance,
       _player = _initAndCreatePlayer(player) {
    _webVisualizer = WebAudioVisualizer(
      onBands: (bands) {
        if (!_visualizerController.isClosed) {
          _visualizerController.add(bands);
        }
      },
      isServerCorsSafe: _isActiveServerCorsSafe,
      logWarn: _logWarn,
    );
    _powerLifecycle.addListener(_onPowerLifecycleChanged);
    if (kIsWeb && _powerLifecycle.isBackgrounded) {
      _webVisualizer.setBackgrounded(true);
    }
    _logInfo(
      '[media_kit] Player initialized '
      '(injected=$_injectedPlayer, libmpv=${_selectedLibmpvPath ?? 'default'})',
    );
    if (kIsWeb) {
      unawaited(_prepareWebMediaElements(_player));
    }
    _bindPlayer(_player);
    _networkConfigFuture = _configureNetworkProperties(_player);
  }

  static bool _initialized = false;
  static String? _selectedLibmpvPath;

  static String? get selectedLibmpvPath => _selectedLibmpvPath;

  static void markInitialized({String? libmpvPath}) {
    _initialized = true;
    if (libmpvPath != null && libmpvPath.trim().isNotEmpty) {
      _selectedLibmpvPath = libmpvPath.trim();
    } else if (_selectedLibmpvPath == null && !kIsWeb && Platform.isLinux) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final shimPath = '$exeDir/lib/libkikite_mpv_shim.so';
      _selectedLibmpvPath =
          File(shimPath).existsSync() ? shimPath : 'external';
    }
  }

  static void ensureInitialized() {
    if (_initialized) return;
    if (!kIsWeb && Platform.isLinux) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final shimPath = '$exeDir/lib/libkikite_mpv_shim.so';
      final envPath = Platform.environment['LIBMPV_LIBRARY_PATH'];
      final user = Platform.environment['USER'] ?? '';
      final candidates = <String>[
        shimPath,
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
            _selectedLibmpvPath = path;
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
    _selectedLibmpvPath = 'default';
    debugPrint('[media_kit] Initialized libmpv (default library path)');
  }

  static Player _initAndCreatePlayer(Player? injected) {
    if (injected != null) return injected;
    ensureInitialized();
    return Player(
      configuration: const PlayerConfiguration(
        title: 'Kikite',
        osc: false,
        logLevel: MPVLogLevel.warn,
      ),
    );
  }

  final bool _injectedPlayer;
  AppLogger? _logger;

  /// Attaches an [AppLogger] after construction so desktop libmpv diagnostics
  /// (selected library path, warnings/errors, playlist loads) are recorded in
  /// Diagnostics even when the service is constructed before the logger.
  void attachLogger(AppLogger logger) {
    if (identical(_logger, logger)) return;
    _logger = logger;
    _logInfo(
      '[media_kit] Logger attached '
      '(injected=$_injectedPlayer, libmpv=${_selectedLibmpvPath ?? 'default'})',
    );
  }
  final ServerConfig? Function()? _getActiveServer;
  final AppPowerLifecycle _powerLifecycle;
  late final WebAudioVisualizer _webVisualizer;
  Player _player;
  final List<PlaybackTrackSource> _sources = [];
  final Map<String, Duration> _offsetByUid = {};
  Duration _activeStartOffset = Duration.zero;
  RepeatMode _repeatMode = RepeatMode.off;
  ReplayGainMode _replayGainMode = ReplayGainMode.auto;
  double _replayGainPreAmpDb = 0.0;
  double _replayGainFallbackPreAmpDb = 0.0;
  bool _preferAlbumReplayGain = false;
  double _userVolume = 1.0;
  double _crossfadeMultiplier = 1.0;
  double _playbackSpeed = 1.0;
  EqualizerConfig _equalizerConfig = const EqualizerConfig.flat();
  AudioDspConfig _dspConfig = const AudioDspConfig();
  String _selectedAudioDeviceId = AudioOutputDevice.auto.id;
  bool _gaplessEnabled = true;
  bool _suppressStreamEvents = false;
  Future<void>? _networkConfigFuture;
  int _mutatingQueueDepth = 0;
  int _playlistGen = 0;
  int _jumpGen = 0;
  Future<void> _mutationTail = Future<void>.value();
  /// Capped desktop visualizer poll cadence (~60Hz, down from 8ms / 125Hz)
  /// to avoid unnecessary libmpv property polling and CPU wakeups.
  static const Duration visualizerPollInterval = Duration(milliseconds: 16);

  bool _visualizerEnabled = false;
  bool _pollingVisualizer = false;
  Timer? _visualizerTimer;

  /// Exposed for tests to verify lifecycle-driven visualizer suspension.
  @visibleForTesting
  bool get isVisualizerTimerActive => _visualizerTimer != null;
  static const Duration _maxInterpLead = Duration(milliseconds: 500);

  bool _playing = false;
  bool _buffering = false;
  bool _awaitingTrackLoad = false;
  bool _awaitingTrackPosReset = false;
  DateTime? _trackPosResetStartedAt;
  bool _lastEmittedBuffering = false;
  String? _lastSentReplayGain;
  String? _lastSentVolumeGain;
  String? _lastSentReplayGainPreAmp;
  String? _lastSentReplayGainFallback;
  double? _lastSentVolume;
  String? _lastSentGaplessValue;
  String? _lastSentPrefetch;
  RepeatMode? _lastSentRepeatMode;
  bool _hasSentAudioDevice = false;
  bool _hasSyncedExclusiveOnStartup = false;
  Timer? _positionInterpTimer;
  final Stopwatch _positionInterpClock = Stopwatch();
  Duration _positionAnchor = Duration.zero;
  Duration? _lastEmittedPosition;
  bool _pendingSeek = false;
  bool _hasOneShotMpvStart = false;
  int? _lastLoggedPlaylistIndex;
  String? _lastLoggedPlaylistUid;
  Future<void> Function(Duration position)? _onSeekBeforeOffset;
  final Player Function()? _standbyPlayerFactory;
  Player? _crossfadeStandbyPlayer;
  List<PlaybackTrackSource> _crossfadeStandbySources = const [];
  int _crossfadeStandbyIndex = -1;
  bool _crossfadeStandbyPlaying = false;
  double _crossfadeStandbyMultiplier = 0.0;
  double? _lastSentStandbyVolume;
  int _crossfadePrepareGen = 0;

  bool get _isMutatingQueue => _mutatingQueueDepth > 0;

  /// Serializes all playlist-mutating operations on `_player` so concurrent
  /// libmpv commands (`playlist-remove`, `loadfile`, `playlist-move`, `stop`,
  /// `open`) never interleave or race with each other or with visualizer polls.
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

  /// Resolves the `libmpv` `prefetch-playlist` property value.
  ///
  /// Enabled (`'yes'`) on all desktop platforms (including Linux) whenever
  /// gapless playback is enabled. Destructive/reordering playlist mutations
  /// temporarily suspend `prefetch-playlist` via [_withPrefetchSuspended] so
  /// libmpv's playloop aborts any in-flight `prefetch_entry` before mutation.
  @visibleForTesting
  static String resolvePrefetchPlaylistValue({
    required bool gaplessEnabled,
    required bool isLinux,
  }) => gaplessEnabled ? 'yes' : 'no';

  /// Converts a linear [crossfadeMultiplier] (`0.0..1.0`) and [userVolume]
  /// (`0.0..1.0`) into the `libmpv` `volume` (`0..100`) property value.
  ///
  /// Because `libmpv`'s `volume` property applies a cubic amplitude curve
  /// `(v / 100)^3`, taking the cube root of [crossfadeMultiplier] ensures the
  /// audible crossfade envelope matches the intended linear/equal-power curve.
  @visibleForTesting
  static double desktopVolumeForCrossfade(
    double userVolume,
    double crossfadeMultiplier,
  ) {
    final u = userVolume.isFinite ? userVolume.clamp(0.0, 1.0) : 1.0;
    final cf = crossfadeMultiplier.isFinite
        ? crossfadeMultiplier.clamp(0.0, 1.0)
        : 1.0;
    final mpvCrossfade = cf <= 0.0 ? 0.0 : math.pow(cf, 1.0 / 3.0).toDouble();
    return (u * mpvCrossfade * 100.0).clamp(0.0, 100.0);
  }

  /// Temporarily disables `prefetch-playlist` around destructive/reordering
  /// playlist mutations so `libmpv` aborts any in-flight background prefetch
  /// entry before `playlist-remove` / `playlist-move` / `open` runs.
  Future<T> _withPrefetchSuspended<T>(Future<T> Function() fn) async {
    final shouldSuspend =
        _gaplessEnabled &&
        !kIsWeb &&
        _player.platform is NativePlayer &&
        _player.state.playlist.medias.length > 1;
    if (!shouldSuspend) {
      return fn();
    }
    await _setPlayerProperty(_player, 'prefetch-playlist', 'no');
    await _getPlayerProperty(_player, 'prefetch-playlist');
    await Future<void>.delayed(const Duration(milliseconds: 25));
    try {
      return await fn();
    } finally {
      if (_gaplessEnabled) {
        await _setPlayerProperty(_player, 'prefetch-playlist', 'yes');
      }
    }
  }

  @visibleForTesting
  static bool isValidPlaylistIndex(int index, int playlistLength) =>
      index >= 0 && index < playlistLength;

  @visibleForTesting
  static int clampInsertIndex(int index, int playlistLength) {
    if (playlistLength <= 0) return 0;
    return index.clamp(0, playlistLength);
  }

  /// Validates a `moveSource` operation against the live playlist length and
  /// computes the `libmpv` `playlist-move` `(from, to)` indices, or `null` if
  /// out of bounds or a no-op.
  @visibleForTesting
  static ({int from, int to})? computeSafeMoveIndices({
    required int oldIndex,
    required int targetIndex,
    required int playlistLength,
  }) {
    if (playlistLength <= 1) return null;
    if (oldIndex < 0 || oldIndex >= playlistLength) return null;
    if (targetIndex < 0 || targetIndex >= playlistLength) return null;
    if (oldIndex == targetIndex) return null;
    final mpvTo = targetIndex > oldIndex ? targetIndex + 1 : targetIndex;
    return (from: oldIndex, to: mpvTo);
  }

  /// Computes a safe backwards move target after appending a media item at
  /// [fromIndex] (`playlistLength - 1`), or `null` if no move is needed/valid.
  @visibleForTesting
  static int? safeInsertMoveTarget({
    required int fromIndex,
    required int desiredIndex,
    required int playlistLength,
  }) {
    if (playlistLength <= 1) return null;
    if (fromIndex <= 0 || fromIndex >= playlistLength) return null;
    if (desiredIndex < 0 || desiredIndex >= fromIndex) return null;
    return desiredIndex;
  }

  /// Returns the next trailing index to remove after [activeIndex] during
  /// queue reconciliation, or `null` when no trailing items remain or indices
  /// are invalid.
  @visibleForTesting
  static int? nextTrailingRemoveIndex({
    required int playlistLength,
    required int activeIndex,
  }) {
    if (playlistLength <= 1) return null;
    if (activeIndex < 0 || activeIndex >= playlistLength) return null;
    final lastIdx = playlistLength - 1;
    return lastIdx > activeIndex ? lastIdx : null;
  }

  /// Returns the next leading index to remove before [activeIndex] during
  /// queue reconciliation, or `null` when no leading items remain or indices
  /// are invalid.
  @visibleForTesting
  static int? nextLeadingRemoveIndex({
    required int playlistLength,
    required int activeIndex,
  }) {
    if (playlistLength <= 1) return null;
    if (activeIndex <= 0 || activeIndex >= playlistLength) return null;
    return activeIndex - 1;
  }

  /// Real 16-band logarithmically spaced frequency split in libmpv `lavfi`
  /// covering 35 Hz – 16 kHz (55 Hz lowpass, 14 log-spaced bandpass filters,
  /// 14.5 kHz highpass), plus an exact PTS timestamp sidechain on channel 19.
  ///
  /// `asetnsamples=n=768:p=0` reframes large decoder chunks (e.g. 4096-sample
  /// FLAC/WAV frames) into ~16 ms frames without altering PCM samples or
  /// padding EOF, so `astats` updates at ~60 Hz. Channels 1 & 2 carry the
  /// untouched stereo dry signal (passed through at the end by
  /// `pan=stereo|c0=c0|c1=c1`), channels 3..18 carry the 16 band-filtered mono
  /// sidechains, and channel 19 (`aeval=mod(t\,100)/100`) encodes the exact
  /// audio PTS (mod 100 s) in `DC_offset` so [VisualizerSyncQueue] aligns
  /// displayed frames to the exact audible playback clock.
  static const String _multiBand16Filter =
      '@astats:lavfi=[asetnsamples=n=768:p=0,asplit=2[dry][ana];'
      '[ana]aformat=channel_layouts=mono,'
      'asplit=17[s0][s1][s2][s3][s4][s5][s6][s7]'
      '[s8][s9][s10][s11][s12][s13][s14][s15][ts_in];'
      '[s0]lowpass=f=55:p=2[b0];'
      '[s1]bandpass=f=80:t=o:w=0.65[b1];'
      '[s2]bandpass=f=115:t=o:w=0.65[b2];'
      '[s3]bandpass=f=165:t=o:w=0.65[b3];'
      '[s4]bandpass=f=240:t=o:w=0.65[b4];'
      '[s5]bandpass=f=350:t=o:w=0.65[b5];'
      '[s6]bandpass=f=510:t=o:w=0.65[b6];'
      '[s7]bandpass=f=750:t=o:w=0.65[b7];'
      '[s8]bandpass=f=1100:t=o:w=0.65[b8];'
      '[s9]bandpass=f=1600:t=o:w=0.65[b9];'
      '[s10]bandpass=f=2350:t=o:w=0.65[b10];'
      '[s11]bandpass=f=3450:t=o:w=0.65[b11];'
      '[s12]bandpass=f=5100:t=o:w=0.65[b12];'
      '[s13]bandpass=f=7500:t=o:w=0.65[b13];'
      '[s14]bandpass=f=11000:t=o:w=0.65[b14];'
      '[s15]highpass=f=14500:p=2[b15];'
      '[ts_in]aeval=mod(t\\,100)/100:c=mono[ts];'
      '[dry]aformat=channel_layouts=stereo[d2];'
      '[d2][b0][b1][b2][b3][b4][b5][b6][b7]'
      '[b8][b9][b10][b11][b12][b13][b14][b15][ts]amerge=inputs=18,'
      'astats=metadata=1:reset=1:length=0.016:'
      'measure_perchannel=RMS_level+Peak_level+DC_offset:'
      'measure_overall=RMS_level+Peak_level,'
      'pan=stereo|c0=c0|c1=c1]';

  /// Stage-1 fallback: real 8-band logarithmically spaced frequency split in
  /// libmpv `lavfi` (channels 3..10) plus PTS sidechain on channel 11 for
  /// older FFmpeg builds that reject 19-channel `amerge`.
  static const String _multiBandFilter =
      '@astats:lavfi=[asetnsamples=n=768:p=0,asplit=2[dry][ana];'
      '[ana]aformat=channel_layouts=mono,'
      'asplit=9[s0][s1][s2][s3][s4][s5][s6][s7][ts_in];'
      '[s0]lowpass=f=90:p=2[b0];'
      '[s1]bandpass=f=140:t=o:w=1.0[b1];'
      '[s2]bandpass=f=320:t=o:w=1.0[b2];'
      '[s3]bandpass=f=700:t=o:w=1.0[b3];'
      '[s4]bandpass=f=1500:t=o:w=1.0[b4];'
      '[s5]bandpass=f=3200:t=o:w=1.0[b5];'
      '[s6]bandpass=f=6500:t=o:w=1.0[b6];'
      '[s7]highpass=f=9500:p=2[b7];'
      '[ts_in]aeval=mod(t\\,100)/100:c=mono[ts];'
      '[dry]aformat=channel_layouts=stereo[d2];'
      '[d2][b0][b1][b2][b3][b4][b5][b6][b7][ts]amerge=inputs=10,'
      'astats=metadata=1:reset=1:length=0.016:'
      'measure_perchannel=RMS_level+Peak_level+DC_offset:'
      'measure_overall=RMS_level+Peak_level,'
      'pan=stereo|c0=c0|c1=c1]';
  static const String _spectralFilter =
      '@astats:lavfi=[astats=metadata=1:reset=1:length=0.016,'
      'aspectralstats=win_size=1024:measure=centroid+spread+rolloff+flux+flatness]';
  static const String _astatsOnlyFilter =
      '@astats:lavfi=[astats=metadata=1:reset=1:length=0.016]';
  @visibleForTesting
  static const String debugMultiBand16Filter = _multiBand16Filter;
  @visibleForTesting
  static const String debugMultiBand8Filter = _multiBandFilter;
  @visibleForTesting
  static const String debugAstatsOnlyFilter = _astatsOnlyFilter;
  String? _activeVisualizerFilter = _multiBand16Filter;
  bool _equalizerFilterSupported = true;
  bool _dspFilterSupported = true;
  DateTime? _lastAudioFilterFallbackAt;
  int _emptyVisualizerPolls = 0;

  @visibleForTesting
  static bool isAudioFilterError(String text) {
    final lower = text.toLowerCase();
    return lower.contains('audio filter initialized failed') ||
        lower.contains('parsing the filter graph failed') ||
        lower.contains("creating filter 'lavfi' failed");
  }

  @visibleForTesting
  static String? nextVisualizerFilterOnError(
    String? current, {
    required bool isWindows,
  }) {
    if (current == _multiBand16Filter) {
      return isWindows ? _astatsOnlyFilter : _multiBandFilter;
    }
    if (current == _multiBandFilter || current == _spectralFilter) {
      return _astatsOnlyFilter;
    }
    return null;
  }

  void _handleAudioFilterFailure(Player target, String reason) {
    if (kIsWeb) return;
    final now = DateTime.now();
    final last = _lastAudioFilterFallbackAt;
    if (last != null && now.difference(last) < const Duration(milliseconds: 400)) {
      return;
    }
    if (_activeVisualizerFilter != null) {
      final next = nextVisualizerFilterOnError(
        _activeVisualizerFilter,
        isWindows: Platform.isWindows,
      );
      _lastAudioFilterFallbackAt = now;
      _activeVisualizerFilter = next;
      _emptyVisualizerPolls = 0;
      _logWarn(
        next == null
            ? '[media_kit] Audio filter failed ($reason); disabling visualizer lavfi filter so playback can proceed'
            : '[media_kit] Audio filter failed ($reason); stepping down visualizer lavfi filter',
      );
      unawaited(_applyAudioFilters(target));
      if (next == null) {
        _stopVisualizerTimer();
        _visualizerEnvelope.reset();
        if (!_visualizerController.isClosed) {
          _visualizerController.add(_zeroVisualizerBands);
        }
      }
      return;
    }
    if (_dspFilterSupported && _dspConfig.hasActiveFilters) {
      _lastAudioFilterFallbackAt = now;
      _dspFilterSupported = false;
      _logWarn(
        '[media_kit] DSP lavfi filter failed ($reason); bypassing DSP filters so playback can proceed',
      );
      unawaited(_applyAudioFilters(target));
      return;
    }
    if (_equalizerFilterSupported && _equalizerConfig.enabled) {
      _lastAudioFilterFallbackAt = now;
      _equalizerFilterSupported = false;
      _logWarn(
        '[media_kit] Equalizer lavfi filter failed ($reason); bypassing equalizer so playback can proceed',
      );
      unawaited(_applyAudioFilters(target));
    }
  }
  final VisualizerEnvelopeState _visualizerEnvelope = VisualizerEnvelopeState();
  final VisualizerSyncQueue _visualizerSyncQueue = VisualizerSyncQueue();
  double? _lastPolledVisualizerPtsMod100;
  static final List<double> _zeroVisualizerBands = List<double>.unmodifiable(
    List<double>.filled(64, 0.0),
  );

  bool _isActiveServerCorsSafe() {
    final srv = _getActiveServer?.call();
    if (srv == null) return true;
    if (srv.isOnzoku) return true;
    if (kIsWeb) {
      final srvUri = Uri.tryParse(srv.baseUrl);
      final pageUri = Uri.base;
      if (srvUri != null &&
          srvUri.scheme == pageUri.scheme &&
          srvUri.host == pageUri.host &&
          srvUri.port == pageUri.port) {
        return true;
      }
    }
    return false;
  }

  Future<void> _prepareWebMediaElements(Player target) async {
    if (!kIsWeb) return;
    try {
      await target.platform?.waitForPlayerInitialization;
    } catch (_) {}
    _webVisualizer.prepareMediaElements();
  }

  static String _redactUriForLog(String rawUri) {
    final uri = Uri.tryParse(rawUri);
    if (uri == null || !uri.hasScheme) return '<uri>';
    if (uri.scheme == 'file') {
      final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
      return 'file://.../$seg';
    }
    final port = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$port${uri.path}';
  }

  static bool _isBenignMpvWarning(String prefix, String text) {
    if (prefix == 'playlist' && text.startsWith('Reading plaintext playlist')) {
      return true;
    }
    if (prefix == 'ffmpeg' && text.startsWith('Parsed_amerge_')) {
      return true;
    }
    return false;
  }

  static bool _isBenignMpvError(String prefix, String text) {
    if (prefix == 'media_kit' &&
        text.contains('property not found _setProperty(osc')) {
      return true;
    }
    final lower = text.toLowerCase();
    if (lower.contains('curl-enabled') &&
        (lower.contains('property not found') ||
            lower.contains('unknown option') ||
            lower.contains('option not found'))) {
      return true;
    }
    return false;
  }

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

  static const Set<String> _droppedGenericLinuxBackends = {
    'jack',
    'openal',
    'sdl',
    'sndio',
  };

  static const Set<String> _droppedVirtualAlsaDevices = {
    'alsa/lavrate',
    'alsa/samplerate',
    'alsa/speexrate',
    'alsa/speex',
    'alsa/upmix',
    'alsa/vdownmix',
    'alsa/jack',
    'alsa/oss',
    'alsa/pipewire',
  };

  static bool _isDroppedAlsaOnlyDevice(String id) {
    if (_droppedGenericLinuxBackends.contains(id)) return true;
    for (final backend in _droppedGenericLinuxBackends) {
      if (id.startsWith('$backend/')) return true;
    }
    if (_droppedVirtualAlsaDevices.contains(id)) return true;
    if (id.startsWith('alsa/usbstream:') ||
        id.startsWith('alsa/surround') ||
        id.startsWith('alsa/iec958:')) {
      return true;
    }
    return false;
  }

  static bool _isDirectHardwareAlsaDevice(String id) {
    if (!id.startsWith('alsa/')) return false;
    if (_droppedVirtualAlsaDevices.contains(id)) return false;
    if (id == 'alsa/default' ||
        id == 'alsa/sysdefault' ||
        id.startsWith('alsa/sysdefault:') ||
        id.startsWith('alsa/usbstream:') ||
        id.startsWith('alsa/surround')) {
      return false;
    }
    return id.startsWith('alsa/hw:') ||
        id.startsWith('alsa/front:') ||
        id.startsWith('alsa/iec958:') ||
        id.startsWith('alsa/hdmi:');
  }

  /// Filters Linux libmpv audio device lists to present clean PipeWire,
  /// PulseAudio, or real ALSA sinks without virtual PCM / generic backend noise.
  ///
  /// When [includeDirectAlsa] is true (e.g. Exclusive / bit-perfect mode),
  /// direct hardware ALSA PCMs (`hw:`, `front:`, `iec958:`, `hdmi:`) are also
  /// exposed alongside PipeWire/PulseAudio sinks so users can opt into direct
  /// ALSA hardware exclusivity for a DAC or S/PDIF interface.
  @visibleForTesting
  static List<AudioOutputDevice> filterLinuxAudioDevices(
    List<AudioOutputDevice> raw, {
    String? selectedId,
    bool includeDirectAlsa = false,
  }) {
    final normalizedSelected = (selectedId ?? '').trim();
    final keepSelected = normalizedSelected.isNotEmpty &&
        normalizedSelected != AudioOutputDevice.auto.id;

    final deduped = <AudioOutputDevice>[];
    final seen = <String>{};
    AudioOutputDevice? autoDevice;
    AudioOutputDevice? selectedDevice;

    for (final d in raw) {
      final id = d.id.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      if (id == AudioOutputDevice.auto.id || d.isAuto) {
        autoDevice ??= d;
        continue;
      }
      if (keepSelected && id == normalizedSelected) {
        selectedDevice = d;
      }
      deduped.add(d);
    }

    final hasPipeWire = deduped.any((d) => d.id.startsWith('pipewire/'));
    final hasPulse =
        !hasPipeWire && deduped.any((d) => d.id.startsWith('pulse/'));

    final result = <AudioOutputDevice>[autoDevice ?? AudioOutputDevice.auto];
    final addedIds = <String>{AudioOutputDevice.auto.id};

    void addIfNew(AudioOutputDevice d) {
      if (addedIds.add(d.id)) result.add(d);
    }

    if (hasPipeWire) {
      for (final d in deduped) {
        if (d.id.startsWith('pipewire/')) addIfNew(d);
      }
    } else if (hasPulse) {
      for (final d in deduped) {
        if (d.id.startsWith('pulse/')) addIfNew(d);
      }
    } else {
      for (final d in deduped) {
        if (!_isDroppedAlsaOnlyDevice(d.id)) addIfNew(d);
      }
    }

    if (includeDirectAlsa && (hasPipeWire || hasPulse)) {
      for (final d in deduped) {
        if (_isDirectHardwareAlsaDevice(d.id)) {
          final desc = d.description.trim();
          final hasAlsaPrefix = desc.toLowerCase().contains('alsa');
          addIfNew(
            AudioOutputDevice(
              id: d.id,
              description: hasAlsaPrefix
                  ? desc
                  : 'ALSA: ${desc.isNotEmpty ? desc : d.id}',
              isAuto: false,
            ),
          );
        }
      }
    }

    if (selectedDevice != null) {
      addIfNew(selectedDevice);
    }

    return List<AudioOutputDevice>.unmodifiable(result);
  }

  static List<AudioOutputDevice> _mapAudioDevices(
    List<AudioDevice> raw, {
    String? selectedId,
    bool includeDirectAlsa = false,
  }) {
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
    if (!kIsWeb && Platform.isLinux) {
      return filterLinuxAudioDevices(
        mapped,
        selectedId: selectedId,
        includeDirectAlsa: includeDirectAlsa,
      );
    }
    return List<AudioOutputDevice>.unmodifiable(mapped);
  }

  void _rebuildOffsetMap(List<PlaybackTrackSource> sources) {
    _offsetByUid
      ..clear()
      ..addEntries(sources.map((s) => MapEntry(s.uid, s.startOffset)));
  }

  void _syncActiveOffset({
    String? uid,
    int? index,
    Playlist? playlist,
    bool force = false,
  }) {
    if (!force && _isMutatingQueue) return;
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

  static const Duration _positionInterpInterval = Duration(milliseconds: 60);
  static const Duration _backwardsJitterThreshold = Duration(milliseconds: 40);

  Duration _clampTrackPosition(Duration pos) {
    if (pos < Duration.zero) return Duration.zero;
    final maxDur = duration;
    if (maxDur > Duration.zero && pos > maxDur) return maxDur;
    return pos;
  }

  bool get _effectiveBuffering => _buffering || (_playing && _awaitingTrackLoad);

  void _emitBufferingState() {
    final effective = _effectiveBuffering;
    if (effective == _lastEmittedBuffering) return;
    _lastEmittedBuffering = effective;
    if (!_bufferingController.isClosed) {
      _bufferingController.add(effective);
    }
  }

  Duration _currentInterpolatedPosition() {
    if (!_playing || _effectiveBuffering || !_positionInterpClock.isRunning) {
      return _clampTrackPosition(_positionAnchor);
    }
    final elapsedUs =
        (_positionInterpClock.elapsedMicroseconds * _playbackSpeed)
            .round()
            .clamp(0, _maxInterpLead.inMicroseconds);
    return _clampTrackPosition(
      _positionAnchor + Duration(microseconds: elapsedUs),
    );
  }

  void _anchorPosition(Duration pos, {bool resetLastEmitted = false}) {
    _positionAnchor = _clampTrackPosition(pos);
    _positionInterpClock.reset();
    if (_playing && !_effectiveBuffering) {
      _positionInterpClock.start();
    } else {
      _positionInterpClock.stop();
    }
    if (resetLastEmitted) {
      _lastEmittedPosition = null;
    }
  }

  void _syncPositionInterpTimer() {
    final shouldRun =
        _playing &&
        !_effectiveBuffering &&
        !_suppressStreamEvents &&
        !_positionController.isClosed;
    if (shouldRun) {
      if (!_positionInterpClock.isRunning) {
        _positionInterpClock
          ..reset()
          ..start();
      }
      _positionInterpTimer ??= Timer.periodic(
        _positionInterpInterval,
        (_) => _emitInterpolatedPosition(),
      );
    } else {
      _stopPositionInterpTimer();
    }
  }

  void _stopPositionInterpTimer() {
    _positionInterpTimer?.cancel();
    _positionInterpTimer = null;
    _positionInterpClock.stop();
  }

  void _emitInterpolatedPosition() {
    if (_suppressStreamEvents ||
        _positionController.isClosed ||
        !_playing ||
        _effectiveBuffering) {
      if (!_playing || _effectiveBuffering) {
        _stopPositionInterpTimer();
      }
      return;
    }
    final pos = _currentInterpolatedPosition();
    final last = _lastEmittedPosition;
    if (last != null && pos < last) {
      return;
    }
    _lastEmittedPosition = pos;
    _positionController.add(pos);
  }

  void _bindPlayer(Player target) {
    _stopPositionInterpTimer();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();

    _playing = target.state.playing;
    _buffering = target.state.buffering;
    _awaitingTrackLoad = false;
    _awaitingTrackPosReset = false;
    _trackPosResetStartedAt = null;
    _lastSentReplayGain = null;
    _lastSentVolumeGain = null;
    _lastSentReplayGainPreAmp = null;
    _lastSentReplayGainFallback = null;
    _lastSentVolume = null;
    _lastSentGaplessValue = null;
    _lastSentPrefetch = null;
    _lastSentRepeatMode = switch (target.state.playlistMode) {
      PlaylistMode.none => RepeatMode.off,
      PlaylistMode.loop => RepeatMode.all,
      PlaylistMode.single => RepeatMode.one,
    };
    _hasSentAudioDevice = false;
    _hasSyncedExclusiveOnStartup = false;
    _lastEmittedBuffering = _effectiveBuffering;
    final initialPl = target.state.playlist;
    _lastLoggedPlaylistIndex =
        initialPl.index >= 0 ? initialPl.index : null;
    _lastLoggedPlaylistUid =
        (initialPl.index >= 0 && initialPl.index < initialPl.medias.length)
            ? (initialPl.medias[initialPl.index].extras?['uid'] as String?)
            : null;
    _pendingSeek = true;
    _anchorPosition(
      target.state.position + _activeStartOffset,
      resetLastEmitted: true,
    );
    _syncPositionInterpTimer();

    _subs.add(
      target.stream.playlist.listen((playlist) {
        String? uid;
        if (playlist.index >= 0 && playlist.index < playlist.medias.length) {
          uid = playlist.medias[playlist.index].extras?['uid'] as String?;
        }
        if (!_isMutatingQueue && playlist.index >= 0) {
          _syncActiveOffset(uid: uid, index: playlist.index, playlist: playlist);
        }
        final trackChanged =
            playlist.medias.isNotEmpty &&
            ((uid != null && uid != _lastLoggedPlaylistUid) ||
                (uid == null && playlist.index != _lastLoggedPlaylistIndex));
        if (_isMutatingQueue) {
          if (playlist.medias.isNotEmpty && playlist.index >= 0) {
            _lastLoggedPlaylistIndex = playlist.index;
            _lastLoggedPlaylistUid = uid;
          }
        } else if (trackChanged) {
          _lastLoggedPlaylistIndex = playlist.index;
          _lastLoggedPlaylistUid = uid;
          if (_hasOneShotMpvStart) {
            unawaited(_clearOneShotMpvStart());
          }
          final prevPos = _lastEmittedPosition ?? _player.state.position;
          if (_activeStartOffset == Duration.zero &&
              prevPos >= const Duration(seconds: 2)) {
            _awaitingTrackPosReset = true;
            _trackPosResetStartedAt = DateTime.now();
          } else {
            _awaitingTrackPosReset = false;
            _trackPosResetStartedAt = null;
          }
          _pendingSeek = true;
          _anchorPosition(_activeStartOffset, resetLastEmitted: true);
          if (_playing && !_effectiveBuffering) {
            _syncPositionInterpTimer();
          }
          _logInfo(
            '[media_kit] Playlist index transition -> '
            '${playlist.index}/${playlist.medias.length}'
            '${uid != null ? ' (uid=$uid)' : ''}',
          );
          if (playlist.index >= 0) {
            unawaited(
              _applyReplayGainAndVolume(index: playlist.index),
            );
          }
        } else if (playlist.medias.isNotEmpty &&
            playlist.index != _lastLoggedPlaylistIndex) {
          _lastLoggedPlaylistIndex = playlist.index;
        }
        if (!_indexController.isClosed) {
          _indexController.add(EngineIndexEvent(index: playlist.index, uid: uid));
        }
      }),
    );
    _subs.add(
      target.stream.playing.listen((v) {
        _playing = v;
        if (v &&
            _awaitingTrackLoad &&
            !_awaitingTrackPosReset &&
            _player.state.position > Duration.zero) {
          _awaitingTrackLoad = false;
        }
        _emitBufferingState();
        if (v && !_effectiveBuffering) {
          if (!_awaitingTrackPosReset) {
            _anchorPosition(_player.state.position + _activeStartOffset);
          }
          _syncPositionInterpTimer();
        } else {
          _stopPositionInterpTimer();
          if (!v) {
            _lastEmittedPosition = null;
          }
        }
        if (!_playingController.isClosed) _playingController.add(v);
        if (v &&
            !kIsWeb &&
            Platform.isLinux &&
            _dspConfig.audioExclusiveMode &&
            !_hasSyncedExclusiveOnStartup) {
          unawaited(_syncStartupExclusiveMode(target));
        }
        if (kIsWeb) {
          _webVisualizer.setPlaying(v);
        } else if (_visualizerEnabled && !_dspConfig.audioExclusiveMode) {
          if (v) {
            if (_visualizerTimer == null) {
              _startVisualizerTimer();
            }
          } else {
            _stopVisualizerTimer();
            _visualizerEnvelope.reset();
            _visualizerSyncQueue.clear();
            _lastPolledVisualizerPtsMod100 = null;
            if (!_visualizerController.isClosed) {
              _visualizerController.add(_zeroVisualizerBands);
            }
          }
        }
      }),
    );
    _subs.add(
      target.stream.position.listen((pos) {
        if (_suppressStreamEvents || _positionController.isClosed) return;
        if (_awaitingTrackPosReset) {
          final startedAt = _trackPosResetStartedAt;
          final elapsed = startedAt != null
              ? DateTime.now().difference(startedAt)
              : const Duration(seconds: 2);
          if (pos >= const Duration(seconds: 2) &&
              elapsed < const Duration(milliseconds: 1500)) {
            return;
          }
          _awaitingTrackPosReset = false;
          _trackPosResetStartedAt = null;
        }
        if (_awaitingTrackLoad && pos > Duration.zero) {
          _awaitingTrackLoad = false;
          _emitBufferingState();
        }
        final nextPos = _clampTrackPosition(pos + _activeStartOffset);
        final allowBackwards = _pendingSeek || !_playing || _effectiveBuffering;
        _pendingSeek = false;
        final last = _lastEmittedPosition;
        final isMinorBackwardsJitter =
            !allowBackwards &&
            last != null &&
            nextPos < last &&
            (last - nextPos) < _backwardsJitterThreshold;
        _anchorPosition(nextPos);
        if (_playing && !_effectiveBuffering) {
          _syncPositionInterpTimer();
        }
        if (!isMinorBackwardsJitter) {
          _lastEmittedPosition = nextPos;
          _positionController.add(nextPos);
        }
      }),
    );
    _subs.add(
      target.stream.duration.listen((dur) {
        if (_hasOneShotMpvStart && dur > Duration.zero) {
          unawaited(_clearOneShotMpvStart());
        }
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
        _buffering = v;
        if (!v && _playing && _awaitingTrackLoad) {
          _awaitingTrackLoad = false;
        }
        _emitBufferingState();
        if (_effectiveBuffering) {
          _stopPositionInterpTimer();
          _lastEmittedPosition = null;
        } else {
          if (!_awaitingTrackPosReset) {
            _anchorPosition(_player.state.position + _activeStartOffset);
          }
          _syncPositionInterpTimer();
        }
      }),
    );
    _subs.add(
      target.stream.completed.listen((v) {
        if (v) {
          _stopPositionInterpTimer();
          _awaitingTrackLoad = false;
          _emitBufferingState();
        }
        if (!_completedController.isClosed) _completedController.add(v);
      }),
    );
    _subs.add(
      target.stream.error.listen((err) {
        final trimmed = err.trim();
        if (trimmed.isNotEmpty) {
          _logError('[media_kit] Engine error: $trimmed');
          if (isAudioFilterError(trimmed)) {
            _handleAudioFilterFailure(target, trimmed);
          }
        }
        if (!_errorController.isClosed) _errorController.add(err);
      }),
    );
    _subs.add(
      target.stream.log.listen((entry) {
        final level = entry.level.trim().toLowerCase();
        final prefix = entry.prefix.trim();
        final text = entry.text.trim();
        if (text.isEmpty) return;
        if (level == 'error' || level == 'fatal') {
          if (level == 'error' && _isBenignMpvError(prefix, text)) {
            return;
          }
          _logError(
            '[media_kit] mpv[$level]'
            '${prefix.isNotEmpty ? '($prefix)' : ''}: $text',
          );
          if (isAudioFilterError(text)) {
            _handleAudioFilterFailure(target, text);
          }
        } else if (level == 'warn' && !_isBenignMpvWarning(prefix, text)) {
          _logWarn(
            '[media_kit] mpv[warn]'
            '${prefix.isNotEmpty ? '($prefix)' : ''}: $text',
          );
        }
      }),
    );
    _subs.add(
      target.stream.audioBitrate.listen((bps) {
        final kbps = (bps != null && bps > 0) ? bps / 1000.0 : null;
        if (!_bitrateController.isClosed) _bitrateController.add(kbps);
      }),
    );
    _subs.add(
      target.stream.audioDevices.listen((devices) {
        if (!_audioDevicesController.isClosed) {
          _audioDevicesController.add(
            _mapAudioDevices(
              devices,
              selectedId: _selectedAudioDeviceId,
              includeDirectAlsa: _dspConfig.audioExclusiveMode,
            ),
          );
        }
        if (!kIsWeb &&
            Platform.isLinux &&
            _dspConfig.audioExclusiveMode &&
            devices.isNotEmpty &&
            !_hasSyncedExclusiveOnStartup) {
          unawaited(_syncStartupExclusiveMode(target));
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
  List<AudioOutputDevice> get audioDevices => _mapAudioDevices(
    _player.state.audioDevices,
    selectedId: _selectedAudioDeviceId,
    includeDirectAlsa: _dspConfig.audioExclusiveMode,
  );

  @override
  Stream<List<AudioOutputDevice>> get audioDevicesStream =>
      _audioDevicesController.stream;

  @override
  String get selectedAudioDeviceId => _selectedAudioDeviceId;

  @override
  bool get supportsRealVisualizer =>
      kIsWeb ? _webVisualizer.isAvailable : true;

  @override
  bool get supportsDualDeckCrossfade =>
      !_dspConfig.audioExclusiveMode &&
      (!_injectedPlayer || _standbyPlayerFactory != null);

  @override
  bool get playing => _player.state.playing;

  @override
  Duration get position =>
      (_playing && !_effectiveBuffering && _positionInterpClock.isRunning)
          ? _currentInterpolatedPosition()
          : _player.state.position + _activeStartOffset;

  @override
  Duration get duration =>
      _player.state.duration > Duration.zero
          ? _player.state.duration + _activeStartOffset
          : Duration.zero;

  @override
  Duration get buffer => _player.state.buffer + _activeStartOffset;

  @override
  bool get buffering => _effectiveBuffering;

  @override
  int get currentIndex => _player.state.playlist.index;

  @override
  double get volume => _userVolume;

  @override
  bool get isStreamSeekable =>
      _activeStartOffset == Duration.zero &&
      _player.state.duration > Duration.zero;

  Future<void> _clearOneShotMpvStart() async {
    if (!_hasOneShotMpvStart) return;
    _hasOneShotMpvStart = false;
    await _setPlayerProperty(_player, 'start', 'none');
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
    return _runPlaylistMutation(() {
      if (gen != _playlistGen) return Future<void>.value();
      return _openPlaylistUnlocked(
        sources,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
        play: play,
      );
    });
  }

  Future<void> _openPlaylistUnlocked(
    List<PlaybackTrackSource> sources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    await _disposeCrossfadeStandbyUnlocked();
    _lastAudioFilterFallbackAt = null;
    if (sources.isEmpty) {
      await _clearOneShotMpvStart();
      _stopPositionInterpTimer();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      _playing = false;
      _buffering = false;
      _awaitingTrackLoad = false;
      _awaitingTrackPosReset = false;
      _trackPosResetStartedAt = null;
      _emitBufferingState();
      _pendingSeek = true;
      _positionAnchor = Duration.zero;
      _lastEmittedPosition = null;
      _lastLoggedPlaylistIndex = null;
      _lastLoggedPlaylistUid = null;
      _sources.clear();
      _offsetByUid.clear();
      _activeStartOffset = Duration.zero;
      await _clearOneShotMpvStart();
      await _player.stop();
      return;
    }
    final prevPos = _lastEmittedPosition ?? _player.state.position;
    _stopPositionInterpTimer();
    _awaitingTrackLoad = true;
    _emitBufferingState();
    _pendingSeek = true;
    _lastEmittedPosition = null;
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    final safeInitialPos =
        (sources[safeIdx].startOffset > Duration.zero ||
            initialPosition.isNegative)
        ? Duration.zero
        : initialPosition;
    final useNativeMpvStart =
        safeInitialPos > Duration.zero &&
        !kIsWeb &&
        _player.platform is NativePlayer;
    if (sources[safeIdx].startOffset == Duration.zero &&
        safeInitialPos == Duration.zero &&
        prevPos >= const Duration(seconds: 2)) {
      _awaitingTrackPosReset = true;
      _trackPosResetStartedAt = DateTime.now();
    } else {
      _awaitingTrackPosReset = false;
      _trackPosResetStartedAt = null;
    }
    _lastLoggedPlaylistIndex = safeIdx;
    _lastLoggedPlaylistUid = sources[safeIdx].uid;
    final safeUri = _redactUriForLog(sources[safeIdx].uri);
    _logInfo(
      '[media_kit] openPlaylist start '
      '(count=${sources.length}, index=$safeIdx, play=$play, '
      'offset=${sources[safeIdx].startOffset.inSeconds}s, uri=$safeUri)',
    );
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
      _rebuildOffsetMap(sources);
      _activeStartOffset = sources[safeIdx].startOffset;
      final playlist = Playlist(
        sources.map(_toMedia).toList(growable: false),
        index: safeIdx,
      );
      if (kIsWeb) {
        await _prepareWebMediaElements(_player);
      }
      await _networkConfigFuture;
      if (useNativeMpvStart) {
        _hasOneShotMpvStart = true;
        final startSeconds = (safeInitialPos.inMilliseconds / 1000.0)
            .toStringAsFixed(3);
        await _setPlayerProperty(_player, 'start', '+$startSeconds');
        _anchorPosition(safeInitialPos, resetLastEmitted: true);
      } else {
        await _clearOneShotMpvStart();
      }
      // Apply ReplayGain and volume BEFORE opening audio so loud tracks never
      // blare for the first fraction of a second on Desktop or Web.
      await _applyReplayGainAndVolume(index: safeIdx);
      await _player.open(playlist, play: play);
      final effectiveSpeed = _effectivePlaybackSpeed;
      if ((effectiveSpeed - 1.0).abs() > 0.001) {
        await _player.setRate(effectiveSpeed);
      }
      _logInfo(
        '[media_kit] openPlaylist ready '
        '(index=$safeIdx, playing=${_player.state.playing}, '
        'pos=${_player.state.position.inMilliseconds}ms)',
      );
    } catch (e) {
      _logError(
        '[media_kit] openPlaylist failed (index=$safeIdx, uri=$safeUri): $e',
      );
      rethrow;
    } finally {
      _syncActiveOffset(
        uid: sources[safeIdx].uid,
        index: safeIdx,
        force: true,
      );
      if (kIsWeb) {
        await _applyVolumeOnly(index: safeIdx);
      }
      if (switchingOffset) {
        _suppressStreamEvents = false;
        if (_awaitingTrackLoad && _player.state.position > Duration.zero) {
          _awaitingTrackLoad = false;
          _emitBufferingState();
        }
        final pos = position;
        _anchorPosition(pos, resetLastEmitted: true);
        _lastEmittedPosition = pos;
        if (!_positionController.isClosed) _positionController.add(pos);
        if (!_bufferController.isClosed) _bufferController.add(buffer);
        _syncPositionInterpTimer();
      }
    }
  }

  Future<void> _appendSourceUnlocked(PlaybackTrackSource source) async {
    _sources.add(source);
    _offsetByUid[source.uid] = source.startOffset;
    await _player.add(_toMedia(source));
  }

  @override
  Future<void> appendSource(PlaybackTrackSource source) {
    return _runPlaylistMutation(() => _appendSourceUnlocked(source));
  }

  @override
  Future<void> appendSources(List<PlaybackTrackSource> sources) {
    if (sources.isEmpty) return Future<void>.value();
    final gen = _playlistGen;
    return _runPlaylistMutation(() async {
      for (final source in sources) {
        if (gen != _playlistGen) return;
        await _appendSourceUnlocked(source);
      }
    });
  }

  @override
  Future<void> insertSource(int index, PlaybackTrackSource source) {
    return _runPlaylistMutation(() async {
      try {
        final clampedSources = clampInsertIndex(index, _sources.length);
        _sources.insert(clampedSources, source);
        _offsetByUid[source.uid] = source.startOffset;
        await _player.add(_toMedia(source));
        final liveLen = _player.state.playlist.medias.length;
        final fromIdx = liveLen - 1;
        final desiredIdx = clampInsertIndex(index, fromIdx > 0 ? fromIdx : 0);
        final moveTarget = safeInsertMoveTarget(
          fromIndex: fromIdx,
          desiredIndex: desiredIdx,
          playlistLength: liveLen,
        );
        if (moveTarget != null) {
          await _player.move(fromIdx, moveTarget);
        }
      } finally {
        _syncActiveOffset(force: true);
      }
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
      try {
        final baseIndex = clampInsertIndex(
          index,
          _player.state.playlist.medias.length,
        );
        for (var i = 0; i < sources.length; i++) {
          if (gen != _playlistGen) return;
          final targetIdx = baseIndex + i;
          final clampedSources = clampInsertIndex(targetIdx, _sources.length);
          final source = sources[i];
          _sources.insert(clampedSources, source);
          _offsetByUid[source.uid] = source.startOffset;
          await _player.add(_toMedia(source));
          if (gen != _playlistGen) return;
          final liveLen = _player.state.playlist.medias.length;
          final fromIdx = liveLen - 1;
          final desiredIdx = clampInsertIndex(
            targetIdx,
            fromIdx > 0 ? fromIdx : 0,
          );
          final moveTarget = safeInsertMoveTarget(
            fromIndex: fromIdx,
            desiredIndex: desiredIdx,
            playlistLength: liveLen,
          );
          if (moveTarget != null) {
            await _player.move(fromIdx, moveTarget);
          }
        }
      } finally {
        _syncActiveOffset(force: true);
      }
    });
  }

  @override
  Future<void> removeSourceAt(int index) {
    return _runPlaylistMutation(
      () => _withPrefetchSuspended(() async {
        final liveLen = _player.state.playlist.medias.length;
        if (!isValidPlaylistIndex(index, liveLen)) return;
        try {
          if (index < _sources.length) {
            final removed = _sources.removeAt(index);
            _offsetByUid.remove(removed.uid);
          }
          await _player.remove(index);
        } finally {
          _syncActiveOffset(force: true);
        }
      }),
    );
  }

  @override
  Future<void> moveSource(int oldIndex, int targetIndex) {
    return _runPlaylistMutation(
      () => _withPrefetchSuspended(() async {
        final liveLen = _player.state.playlist.medias.length;
        final move = computeSafeMoveIndices(
          oldIndex: oldIndex,
          targetIndex: targetIndex,
          playlistLength: liveLen,
        );
        if (move == null) return;
        try {
          if (oldIndex < _sources.length && targetIndex < _sources.length) {
            final moved = _sources.removeAt(oldIndex);
            _sources.insert(targetIndex, moved);
          }
          await _player.move(move.from, move.to);
        } finally {
          _syncActiveOffset(force: true);
        }
      }),
    );
  }

  @override
  Future<void> clearAfter(int index) {
    return _runPlaylistMutation(
      () => _withPrefetchSuspended(() async {
        final safeIndex = index < -1 ? -1 : index;
        if (safeIndex + 1 < _sources.length) {
          for (var i = safeIndex + 1; i < _sources.length; i++) {
            _offsetByUid.remove(_sources[i].uid);
          }
          _sources.removeRange(safeIndex + 1, _sources.length);
        }
        var remainingSteps = _player.state.playlist.medias.length;
        while (remainingSteps-- > 0) {
          final liveLen = _player.state.playlist.medias.length;
          if (safeIndex + 1 >= liveLen) break;
          await _player.remove(liveLen - 1);
        }
        _syncActiveOffset(force: true);
      }),
    );
  }

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) {
    return _runPlaylistMutation(
      () => _withPrefetchSuspended(() async {
        final mediasBefore = _player.state.playlist.medias;
        final len = mediasBefore.length;
        if (!isValidPlaylistIndex(index, len)) return;
        if (index == _player.state.playlist.index) return;
        final oldUid = mediasBefore[index].extras?['uid'] as String?;
        if (index < _sources.length) {
          final prev = _sources[index];
          if (prev.uid != source.uid) {
            _offsetByUid.remove(prev.uid);
          }
          _sources[index] = source;
        }
        _offsetByUid[source.uid] = source.startOffset;
        await _player.add(_toMedia(source));
        final afterAddLen = _player.state.playlist.medias.length;
        final fromIdx = afterAddLen - 1;
        final moveTarget = safeInsertMoveTarget(
          fromIndex: fromIdx,
          desiredIndex: index,
          playlistLength: afterAddLen,
        );
        if (moveTarget != null) {
          await _player.move(fromIdx, moveTarget);
        }
        final removeIdx = index + 1;
        final afterMoveMedias = _player.state.playlist.medias;
        if (isValidPlaylistIndex(removeIdx, afterMoveMedias.length) &&
            (oldUid == null ||
                afterMoveMedias[removeIdx].extras?['uid'] == oldUid)) {
          await _player.remove(removeIdx);
        }
        _syncActiveOffset(force: true);
      }),
    );
  }

  @override
  Future<void> updateTrackMetadata(int index, Track track) {
    return _runPlaylistMutation(() async {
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
      if (index == _player.state.playlist.index) {
        await _applyReplayGainAndVolume(index: index);
      }
    });
  }

  @override
  Future<void> reconcileQueueKeepingCurrent(
    List<PlaybackTrackSource> nextSources,
    int nextCurrentIndex,
  ) {
    return _runPlaylistMutation(
      () => _withPrefetchSuspended(() async {
        final len = _player.state.playlist.medias.length;
        final oldIdx = _player.state.playlist.index;
        if (len == 0 || oldIdx < 0 || oldIdx >= len || nextSources.isEmpty) {
          await _openPlaylistUnlocked(
            nextSources,
            initialIndex: nextCurrentIndex,
          );
          return;
        }
        final safeNextIdx = nextCurrentIndex.clamp(0, nextSources.length - 1);
        try {
          _sources
            ..clear()
            ..addAll(nextSources);
          _rebuildOffsetMap(nextSources);
          _activeStartOffset = nextSources[safeNextIdx].startOffset;

          var trailingSteps = len;
          while (trailingSteps-- > 0) {
            final pl = _player.state.playlist;
            final removeIdx = nextTrailingRemoveIndex(
              playlistLength: pl.medias.length,
              activeIndex: pl.index,
            );
            if (removeIdx == null) break;
            await _player.remove(removeIdx);
          }

          var leadingSteps = len;
          while (leadingSteps-- > 0) {
            final pl = _player.state.playlist;
            final removeIdx = nextLeadingRemoveIndex(
              playlistLength: pl.medias.length,
              activeIndex: pl.index,
            );
            if (removeIdx == null) break;
            await _player.remove(removeIdx);
          }

          for (var i = 0; i < safeNextIdx; i++) {
            await _player.add(_toMedia(nextSources[i]));
            final liveLen = _player.state.playlist.medias.length;
            final fromIdx = liveLen - 1;
            final moveTarget = safeInsertMoveTarget(
              fromIndex: fromIdx,
              desiredIndex: i,
              playlistLength: liveLen,
            );
            if (moveTarget != null) {
              await _player.move(fromIdx, moveTarget);
            }
          }
          for (var i = safeNextIdx + 1; i < nextSources.length; i++) {
            await _player.add(_toMedia(nextSources[i]));
          }
        } finally {
          _syncActiveOffset(
            uid: nextSources[safeNextIdx].uid,
            index: safeNextIdx,
            force: true,
          );
        }
      }),
    );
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
    if (_injectedPlayer ||
        _dspConfig.audioExclusiveMode ||
        sources.isEmpty ||
        isCancelled?.call() == true) {
      return false;
    }
    final safeIdx = initialIndex.clamp(0, sources.length - 1);
    _logInfo(
      '[media_kit] Handoff started '
      '(index=$safeIdx/${sources.length}, pos=${streamPosition.inSeconds}s)',
    );
    final standby = _initAndCreatePlayer(null);
    try {
      await _networkConfigFuture;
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
        resolveGaplessAudioValue(
          gaplessEnabled: _gaplessEnabled,
          audioExclusiveMode: _dspConfig.audioExclusiveMode,
        ),
      );
      if (_selectedAudioDeviceId != AudioOutputDevice.auto.id) {
        final device = _findAudioDevice(_selectedAudioDeviceId, standby);
        await standby.setAudioDevice(device);
      }
      final playlist = Playlist(
        sources.map(_toMedia).toList(growable: false),
        index: safeIdx,
      );
      if (kIsWeb) {
        await _prepareWebMediaElements(standby);
      }
      await standby
          .open(playlist, play: false)
          .timeout(const Duration(seconds: 15));

      if (streamPosition > Duration.zero) {
        if (standby.state.duration <= Duration.zero) {
          await standby.stream.duration
              .firstWhere(
                (d) => d > Duration.zero || isCancelled?.call() == true,
              )
              .timeout(
                const Duration(seconds: 15),
                onTimeout: () => standby.state.duration,
              );
        }
        if (standby.state.buffering && isCancelled?.call() != true) {
          await standby.stream.buffering
              .firstWhere((b) => !b || isCancelled?.call() == true)
              .timeout(const Duration(seconds: 15), onTimeout: () => false);
        }
        if (isCancelled?.call() == true) {
          _logWarn(
            '[media_kit] Handoff cancelled before seek (index=$safeIdx)',
          );
          await standby.dispose();
          return false;
        }
        await standby
            .seek(streamPosition)
            .timeout(const Duration(seconds: 10));
      }
      if (standby.state.buffering && isCancelled?.call() != true) {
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

      final swapped = await _runPlaylistMutation(() async {
        if (isCancelled?.call() == true) {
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
        if (kIsWeb) {
          _webVisualizer.detach(closeContext: true);
        }

        if (activeStillPlaying) {
          await standby.play();
          if (kIsWeb && _visualizerEnabled) {
            _webVisualizer.setPlaying(true);
          }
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
      });
      if (!swapped) {
        _logWarn('[media_kit] Handoff cancelled at swap (index=$safeIdx)');
        await standby.dispose();
        return false;
      }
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
  Future<bool> prepareCrossfadeDeck(
    List<PlaybackTrackSource> sources, {
    required int nextIndex,
  }) async {
    if (!supportsDualDeckCrossfade ||
        sources.isEmpty ||
        nextIndex < 0 ||
        nextIndex >= sources.length) {
      return false;
    }
    final myGen = ++_crossfadePrepareGen;
    await _disposeCrossfadeStandbyUnlocked();
    final standby = _standbyPlayerFactory?.call() ?? _initAndCreatePlayer(null);
    try {
      await _networkConfigFuture;
      await _configureCrossfadeStandbyPlayer(
        standby,
        sources: sources,
        nextIndex: nextIndex,
      );
      final playlist = Playlist(
        sources.map(_toMedia).toList(growable: false),
        index: nextIndex,
      );
      if (kIsWeb) {
        await _prepareWebMediaElements(standby);
      }
      await standby
          .open(playlist, play: false)
          .timeout(const Duration(seconds: 15));
      if (standby.state.buffering && myGen == _crossfadePrepareGen) {
        await standby.stream.buffering
            .firstWhere((b) => !b || myGen != _crossfadePrepareGen)
            .timeout(const Duration(seconds: 10), onTimeout: () => false);
      }
      if (myGen != _crossfadePrepareGen) {
        unawaited(standby.dispose().catchError((Object _) {}));
        return false;
      }
      _crossfadeStandbyPlayer = standby;
      _crossfadeStandbySources = List<PlaybackTrackSource>.of(sources);
      _crossfadeStandbyIndex = nextIndex;
      _crossfadeStandbyPlaying = false;
      _crossfadeStandbyMultiplier = 0.0;
      _lastSentStandbyVolume = 0.0;
      _logInfo(
        '[media_kit] Crossfade standby deck ready '
        '(index=$nextIndex/${sources.length})',
      );
      return true;
    } catch (e) {
      _logWarn('[media_kit] Crossfade standby deck prepare failed: $e');
      unawaited(standby.dispose().catchError((Object _) {}));
      return false;
    }
  }

  Future<void> _configureCrossfadeStandbyPlayer(
    Player standby, {
    required List<PlaybackTrackSource> sources,
    required int nextIndex,
  }) async {
    if (!kIsWeb) {
      final props = buildNetworkProperties(
        gaplessEnabled: _gaplessEnabled,
        isLinux: Platform.isLinux,
        isMacOS: Platform.isMacOS,
        audioExclusiveMode: _dspConfig.audioExclusiveMode,
        selectedAudioDeviceId: _selectedAudioDeviceId,
      );
      await Future.wait<void>([
        for (final entry in props.entries)
          _setPlayerProperty(standby, entry.key, entry.value),
      ]);
      await _applyStandbyEqualizerFilter(standby);
    }
    await standby.setVolume(0.0);
    await standby.setPlaylistMode(_toPlaylistMode(_repeatMode));
    if ((_playbackSpeed - 1.0).abs() > 0.001) {
      await standby.setRate(_playbackSpeed);
    }
    await _applyReplayGainPropertiesOnly(
      standby,
      index: nextIndex,
      sourcesOverride: sources,
    );
    if (!kIsWeb && _selectedAudioDeviceId != AudioOutputDevice.auto.id) {
      final device = _findAudioDevice(_selectedAudioDeviceId, standby);
      await standby.setAudioDevice(device);
    }
  }

  Future<void> _applyStandbyEqualizerFilter(Player standby) {
    if (!kIsWeb && _dspConfig.audioExclusiveMode) {
      return _setPlayerProperty(standby, 'af', '');
    }
    final chain = buildMpvAudioFilterChain(
      equalizer: _equalizerFilterSupported
          ? _equalizerConfig
          : const EqualizerConfig.flat(),
      visualizerFilter: null,
      skipSilence: _dspFilterSupported && _dspConfig.skipSilence,
      monoDownmix: _dspFilterSupported && _dspConfig.monoDownmix,
      stereoBalance: _dspFilterSupported ? _dspConfig.stereoBalance : 0.0,
      pitchSemitones: _dspFilterSupported ? _dspConfig.pitchSemitones : 0.0,
    );
    return _setPlayerProperty(standby, 'af', chain);
  }

  Future<void> _applyStandbyVolume(double incomingMultiplier) async {
    final standby = _crossfadeStandbyPlayer;
    if (standby == null) return;
    final clamped =
        incomingMultiplier.isFinite ? incomingMultiplier.clamp(0.0, 1.0) : 0.0;
    _crossfadeStandbyMultiplier = clamped;
    final double vol;
    if (!kIsWeb) {
      vol = desktopVolumeForCrossfade(_userVolume, clamped);
    } else {
      final idx = _crossfadeStandbyIndex;
      final track = (idx >= 0 && idx < _crossfadeStandbySources.length)
          ? _crossfadeStandbySources[idx].track
          : null;
      final rgScale = _replayGainMode != ReplayGainMode.off
          ? computeReplayGainScale(
              track?.replayGain,
              _replayGainMode,
              preferAlbum: _preferAlbumReplayGain,
              preAmpDb: _replayGainPreAmpDb,
              fallbackPreAmpDb: _replayGainFallbackPreAmpDb,
              maxScale: kMaxPositiveReplayGainScale,
            )
          : 1.0;
      vol = (_userVolume * clamped * 100.0 * rgScale.clamp(0.0, 1.0))
          .clamp(0.0, 100.0);
    }
    if (_lastSentStandbyVolume != null &&
        (vol - _lastSentStandbyVolume!).abs() < 0.01 &&
        !(vol == 0.0 && _lastSentStandbyVolume != 0.0) &&
        !(vol == 100.0 && _lastSentStandbyVolume != 100.0)) {
      return;
    }
    _lastSentStandbyVolume = vol;
    await standby.setVolume(vol);
  }

  Future<void> _disposeCrossfadeStandbyUnlocked({bool bumpGen = false}) async {
    if (bumpGen) {
      ++_crossfadePrepareGen;
    }
    final standby = _crossfadeStandbyPlayer;
    _crossfadeStandbyPlayer = null;
    _crossfadeStandbySources = const [];
    _crossfadeStandbyIndex = -1;
    _crossfadeStandbyPlaying = false;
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
  Future<bool> startCrossfadeOverlap({
    double outgoingMultiplier = 1.0,
    double incomingMultiplier = 0.0,
  }) async {
    final standby = _crossfadeStandbyPlayer;
    if (standby == null) return false;
    _crossfadeStandbyPlaying = true;
    await setDualDeckCrossfadeMultipliers(
      outgoingMultiplier: outgoingMultiplier,
      incomingMultiplier: incomingMultiplier,
    );
    await standby.play();
    return true;
  }

  @override
  Future<void> setDualDeckCrossfadeMultipliers({
    required double outgoingMultiplier,
    required double incomingMultiplier,
  }) async {
    final nextOut =
        outgoingMultiplier.isFinite ? outgoingMultiplier.clamp(0.0, 1.0) : 1.0;
    _crossfadeMultiplier = nextOut;
    await Future.wait<void>([
      _applyVolumeOnly(),
      _applyStandbyVolume(incomingMultiplier),
    ]);
  }

  @override
  Future<bool> commitCrossfadeSwap() async {
    if (_crossfadeStandbyPlayer == null) return false;
    ++_jumpGen;
    return _runPlaylistMutation(() async {
      final standby = _crossfadeStandbyPlayer;
      if (standby == null) return false;
      final oldPlayer = _player;
      final nextSources = _crossfadeStandbySources;
      final nextIdx = nextSources.isEmpty
          ? 0
          : _crossfadeStandbyIndex.clamp(0, nextSources.length - 1);

      _crossfadeStandbyPlayer = null;
      _crossfadeStandbySources = const [];
      _crossfadeStandbyIndex = -1;
      _crossfadeStandbyPlaying = false;
      _crossfadeStandbyMultiplier = 0.0;
      _lastSentStandbyVolume = null;

      if (nextSources.isNotEmpty) {
        _sources
          ..clear()
          ..addAll(nextSources);
        _rebuildOffsetMap(nextSources);
        _activeStartOffset = nextSources[nextIdx].startOffset;
      }

      _crossfadeMultiplier = 1.0;
      _lastSentVolume = null;
      _player = standby;
      _bindPlayer(standby);
      if (kIsWeb) {
        _webVisualizer.detach(closeContext: false);
        _webVisualizer.setPlaying(standby.state.playing);
      } else {
        await _applyAudioFilters(standby);
      }
      await _applyReplayGainAndVolume(
        target: standby,
        index: nextIdx,
        sourcesOverride: nextSources.isNotEmpty ? nextSources : null,
      );
      if (!_playing && standby.state.playing) {
        _playing = true;
      }
      if (!_positionController.isClosed) {
        _positionController.add(standby.state.position + _activeStartOffset);
      }
      if (!_durationController.isClosed && standby.state.duration > Duration.zero) {
        _durationController.add(standby.state.duration + _activeStartOffset);
      }
      _logInfo(
        '[media_kit] Dual-deck crossfade swap completed (index=$nextIdx)',
      );
      unawaited(
        oldPlayer
            .pause()
            .then((_) => oldPlayer.dispose())
            .catchError((Object e) {
              _logWarn('[media_kit] Old crossfade deck teardown failed: $e');
            }),
      );
      return true;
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
    return _runPlaylistMutation(() async {
      if (myGen != _jumpGen) return;
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      final medias = _player.state.playlist.medias;
      if (index < 0 || index >= medias.length) return;
      final prevPos = _lastEmittedPosition ?? _player.state.position;
      _stopPositionInterpTimer();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      _awaitingTrackLoad = true;
      _emitBufferingState();
      _pendingSeek = true;
      _lastEmittedPosition = null;
      _lastLoggedPlaylistIndex = index;
      _lastLoggedPlaylistUid = medias[index].extras?['uid'] as String?;
      final targetOffset =
          index < _sources.length ? _sources[index].startOffset : Duration.zero;
      if (targetOffset == Duration.zero &&
          prevPos >= const Duration(seconds: 2)) {
        _awaitingTrackPosReset = true;
        _trackPosResetStartedAt = DateTime.now();
      } else {
        _awaitingTrackPosReset = false;
        _trackPosResetStartedAt = null;
      }
      // Apply target track's ReplayGain BEFORE jumping so loud tracks never
      // briefly blare with the previous track's gain.
      await _clearOneShotMpvStart();
      await _applyReplayGainAndVolume(index: index);
      await _player.jump(index);
      if (play == true && !_player.state.playing) {
        await _player.play();
      } else if (play == false && _player.state.playing) {
        await _player.pause();
      }
      _syncActiveOffset(index: index, force: true);
    });
  }

  @override
  Future<void> play() async {
    if (_sources.isNotEmpty && _lastSentReplayGain == null) {
      await _applyReplayGainAndVolume();
    }
    if (_crossfadeStandbyPlayer != null && _crossfadeStandbyPlaying) {
      await Future.wait<void>([
        _player.play(),
        _crossfadeStandbyPlayer!.play(),
      ]);
      return;
    }
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_crossfadeStandbyPlayer != null && _crossfadeStandbyPlaying) {
      await Future.wait<void>([
        _player.pause(),
        _crossfadeStandbyPlayer!.pause(),
      ]);
      return;
    }
    await _player.pause();
  }

  @override
  Future<void> stop() {
    ++_playlistGen;
    ++_jumpGen;
    return _runPlaylistMutation(() async {
      await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
      _stopPositionInterpTimer();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      _playing = false;
      _buffering = false;
      _awaitingTrackLoad = false;
      _awaitingTrackPosReset = false;
      _trackPosResetStartedAt = null;
      _emitBufferingState();
      _pendingSeek = true;
      _positionAnchor = Duration.zero;
      _lastEmittedPosition = null;
      _lastLoggedPlaylistIndex = null;
      _lastLoggedPlaylistUid = null;
      _sources.clear();
      _offsetByUid.clear();
      _activeStartOffset = Duration.zero;
      await _clearOneShotMpvStart();
      await _player.stop();
    });
  }

  @override
  Future<void> seek(Duration position) async {
    _awaitingTrackPosReset = false;
    _trackPosResetStartedAt = null;
    _pendingSeek = true;
    _visualizerSyncQueue.clear();
    _lastPolledVisualizerPtsMod100 = null;
    final targetPos = position.isNegative ? Duration.zero : position;
    _anchorPosition(targetPos, resetLastEmitted: true);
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
    await _player.seek(targetPos);
  }

  @override
  Future<void> setVolume(double volume01) async {
    _userVolume = volume01.clamp(0.0, 1.0);
    await _applyVolumeOnly();
    if (_crossfadeStandbyPlayer != null) {
      await _applyStandbyVolume(_crossfadeStandbyMultiplier);
    }
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) {
    _repeatMode = mode;
    if (_lastSentRepeatMode == mode) {
      return Future<void>.value();
    }
    _lastSentRepeatMode = mode;
    return _player.setPlaylistMode(_toPlaylistMode(mode));
  }

  @override
  void setCurrentTrackStarred(bool starred) {}

  @override
  void setShuffleModeEnabled(bool enabled) {}

  /// Resolves libmpv's `gapless-audio` property value.
  ///
  /// When [audioExclusiveMode] is enabled alongside gapless playback, `'weak'`
  /// preserves gapless transitions between matching formats/sample rates while
  /// reopening the audio output when the sample rate or format changes so the
  /// hardware DAC switches cleanly without software resampling.
  @visibleForTesting
  static String resolveGaplessAudioValue({
    required bool gaplessEnabled,
    required bool audioExclusiveMode,
  }) {
    if (!gaplessEnabled) return 'no';
    return audioExclusiveMode ? 'weak' : 'yes';
  }

  /// Returns whether [deviceId] selects a direct ALSA output rather than
  /// PipeWire, PulseAudio, or a PipeWire-backed ALSA bridge.
  @visibleForTesting
  static bool isDirectAlsaDeviceId(String deviceId) {
    final id = deviceId.trim();
    if (id == 'alsa/pipewire') return false;
    return id == 'alsa' || id.startsWith('alsa/');
  }

  /// Resolves whether libmpv's `audio-exclusive` property should be enabled.
  ///
  /// On Windows (WASAPI) and macOS (CoreAudio), `audio-exclusive=yes` grants
  /// exclusive hardware access directly.
  ///
  /// On Linux, setting `audio-exclusive=yes` on PipeWire sinks causes
  /// WirePlumber to reject `PW_STREAM_FLAG_EXCLUSIVE`, resulting in an infinite
  /// AO reload/drain-timeout loop with no audio output. Linux therefore only
  /// enables `audio-exclusive=yes` when outputting directly to ALSA (`alsa`,
  /// `alsa/...`, or `auto` on an ALSA-only host where `currentAo == 'alsa'`).
  /// PipeWire bit-perfect playback relies on bypassing software DSP/filters/
  /// ReplayGain/speed and setting `gapless-audio=weak` so PipeWire passes
  /// untouched PCM and switches native sample rates cleanly.
  @visibleForTesting
  static bool shouldRequestMpvAudioExclusive({
    required bool audioExclusiveMode,
    required bool isLinux,
    String selectedAudioDeviceId = 'auto',
    String? currentAo,
  }) {
    if (!audioExclusiveMode) return false;
    if (!isLinux) return true;
    final id = selectedAudioDeviceId.trim();
    if (isDirectAlsaDeviceId(id)) return true;
    if (id.isEmpty || id == AudioOutputDevice.auto.id) {
      return currentAo?.trim().toLowerCase() == 'alsa';
    }
    return false;
  }

  double get _effectivePlaybackSpeed =>
      (!kIsWeb && _dspConfig.audioExclusiveMode) ? 1.0 : _playbackSpeed;

  bool _linuxHasSoundServer(Player target) {
    bool check(List<AudioDevice> devices) => devices.any((d) {
      final n = d.name.trim();
      return n == 'pipewire' ||
          n.startsWith('pipewire/') ||
          n == 'pulse' ||
          n.startsWith('pulse/');
    });
    return check(target.state.audioDevices) ||
        check(_player.state.audioDevices);
  }

  @visibleForTesting
  static Map<String, String> buildNetworkProperties({
    required bool gaplessEnabled,
    required bool isLinux,
    bool isMacOS = false,
    bool audioExclusiveMode = false,
    String selectedAudioDeviceId = 'auto',
    String? currentAo,
  }) {
    final requestMpvExclusive = shouldRequestMpvAudioExclusive(
      audioExclusiveMode: audioExclusiveMode,
      isLinux: isLinux,
      selectedAudioDeviceId: selectedAudioDeviceId,
      currentAo: currentAo,
    );
    return <String, String>{
      'volume-max': '200',
      'network-timeout': '15',
      'cache': 'yes',
      'cache-on-disk': 'no',
      'demuxer-readahead-secs': '120',
      'demuxer-max-bytes': '128MiB',
      'demuxer-max-back-bytes': '64MiB',
      'cache-pause-initial': 'no',
      'cache-pause-wait': '0.5',
      'audio-buffer': '0.1',
      'audio-display': 'no',
      'gapless-audio': resolveGaplessAudioValue(
        gaplessEnabled: gaplessEnabled,
        audioExclusiveMode: audioExclusiveMode,
      ),
      'prefetch-playlist': resolvePrefetchPlaylistValue(
        gaplessEnabled: gaplessEnabled,
        isLinux: isLinux,
      ),
      if (requestMpvExclusive) 'audio-exclusive': 'yes',
      if (isLinux && requestMpvExclusive) 'alsa-resample': 'no',
      if (isMacOS && audioExclusiveMode)
        'coreaudio-change-physical-format': 'yes',
      if (isLinux) 'curl-enabled': 'no',
      'stream-lavf-o':
          'multiple_requests=0,icy=0,reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,reconnect_delay_max=3,reconnect_max_retries=3,rw_timeout=10000000',
    };
  }

  Future<void> _configureNetworkProperties(Player target) async {
    final isLinux = !kIsWeb && Platform.isLinux;
    final isMacOS = !kIsWeb && Platform.isMacOS;
    final props = buildNetworkProperties(
      gaplessEnabled: _gaplessEnabled,
      isLinux: isLinux,
      isMacOS: isMacOS,
      audioExclusiveMode: _dspConfig.audioExclusiveMode,
      selectedAudioDeviceId: _selectedAudioDeviceId,
    );
    await Future.wait<void>([
      for (final entry in props.entries)
        _setPlayerProperty(target, entry.key, entry.value),
    ]);
    if (identical(target, _player)) {
      _lastSentGaplessValue = props['gapless-audio'];
      _lastSentPrefetch = props['prefetch-playlist'];
    }
    if (!kIsWeb) {
      await _applyAudioFilters(target);
      if (isLinux &&
          _dspConfig.audioExclusiveMode &&
          !_hasSyncedExclusiveOnStartup &&
          target.state.audioDevices.isNotEmpty) {
        await _syncStartupExclusiveMode(target);
      }
    }
  }

  Future<void> _syncStartupExclusiveMode(Player target) async {
    if (kIsWeb || !Platform.isLinux || !_dspConfig.audioExclusiveMode) return;
    if (_hasSyncedExclusiveOnStartup) return;
    final currentAo = await _getPlayerProperty(target, 'current-ao');
    final hasDevices = target.state.audioDevices.isNotEmpty;
    if (currentAo.isEmpty && !hasDevices) return;
    if (currentAo.isNotEmpty || _linuxHasSoundServer(target)) {
      _hasSyncedExclusiveOnStartup = true;
    }
    await _syncExclusiveModeProperties(target, reloadAo: false);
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
        if (key == 'curl-enabled' ||
            key == 'alsa-resample' ||
            key == 'coreaudio-change-physical-format') {
          final lower = e.toString().toLowerCase();
          if (lower.contains('property not found') ||
              lower.contains('unknown option') ||
              lower.contains('option not found')) {
            return;
          }
        }
        _logWarn('[media_kit] Property "$key"="$value" failed: $e');
      }
    }
  }

  Future<void> _runPlayerCommand(Player target, List<String> command) async {
    final platform = target.platform;
    if (!kIsWeb && platform is NativePlayer) {
      try {
        // ignore: avoid_dynamic_calls
        await (platform as dynamic).command(command);
      } catch (e) {
        _logWarn('[media_kit] Command "${command.join(' ')}" failed: $e');
      }
    }
  }

  Future<void> _syncExclusiveModeProperties(
    Player target, {
    required bool reloadAo,
  }) async {
    if (kIsWeb) return;
    final isLinux = Platform.isLinux;
    final isMacOS = Platform.isMacOS;
    String? currentAo;
    if (isLinux &&
        _dspConfig.audioExclusiveMode &&
        _selectedAudioDeviceId == AudioOutputDevice.auto.id &&
        !_linuxHasSoundServer(target)) {
      currentAo = await _getPlayerProperty(target, 'current-ao');
    }
    final requestMpvExclusive = shouldRequestMpvAudioExclusive(
      audioExclusiveMode: _dspConfig.audioExclusiveMode,
      isLinux: isLinux,
      selectedAudioDeviceId: _selectedAudioDeviceId,
      currentAo: currentAo,
    );
    final gaplessVal = resolveGaplessAudioValue(
      gaplessEnabled: _gaplessEnabled,
      audioExclusiveMode: _dspConfig.audioExclusiveMode,
    );
    await Future.wait<void>([
      _setPlayerProperty(
        target,
        'audio-exclusive',
        requestMpvExclusive ? 'yes' : 'no',
      ),
      if (isLinux)
        _setPlayerProperty(
          target,
          'alsa-resample',
          requestMpvExclusive ? 'no' : 'yes',
        ),
      if (isMacOS)
        _setPlayerProperty(
          target,
          'coreaudio-change-physical-format',
          _dspConfig.audioExclusiveMode ? 'yes' : 'no',
        ),
      _setPlayerProperty(target, 'gapless-audio', gaplessVal),
    ]);
    if (identical(target, _player)) {
      _lastSentGaplessValue = gaplessVal;
    }
    if (reloadAo) {
      await _runPlayerCommand(target, const ['ao-reload']);
      final ao = await _getPlayerProperty(target, 'current-ao');
      final rate = await _getPlayerProperty(
        target,
        'audio-out-params/samplerate',
      );
      final fmt = await _getPlayerProperty(target, 'audio-out-params/format');
      _logInfo(
        '[media_kit] Exclusive AO synced '
        '(exclusive=${_dspConfig.audioExclusiveMode}, '
        'mpvExclusive=$requestMpvExclusive, gapless=$gaplessVal, '
        'device=$_selectedAudioDeviceId, ao=${ao.isEmpty ? 'idle' : ao}, '
        'out=${rate.isEmpty ? '-' : '${rate}Hz'}/${fmt.isEmpty ? '-' : fmt})',
      );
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
    if (!kIsWeb && _dspConfig.audioExclusiveMode) {
      return _setPlayerProperty(target, 'af', '');
    }
    final chain = buildMpvAudioFilterChain(
      equalizer: _equalizerFilterSupported
          ? _equalizerConfig
          : const EqualizerConfig.flat(),
      visualizerFilter: !kIsWeb ? _activeVisualizerFilter : null,
      skipSilence: _dspFilterSupported && _dspConfig.skipSilence,
      monoDownmix: _dspFilterSupported && _dspConfig.monoDownmix,
      stereoBalance: _dspFilterSupported ? _dspConfig.stereoBalance : 0.0,
      pitchSemitones: _dspFilterSupported ? _dspConfig.pitchSemitones : 0.0,
    );
    return _setPlayerProperty(target, 'af', chain);
  }

  @override
  Future<void> setAudioDevice(String deviceId) async {
    final normalized =
        deviceId.trim().isEmpty ? AudioOutputDevice.auto.id : deviceId.trim();
    final unchanged =
        normalized == _selectedAudioDeviceId &&
        (_hasSentAudioDevice || normalized == AudioOutputDevice.auto.id);
    _selectedAudioDeviceId = normalized;
    if (kIsWeb || unchanged) return;
    _hasSentAudioDevice = true;
    await _networkConfigFuture;
    // Update exclusive/ALSA properties BEFORE switching device so PipeWire
    // never opens with `audio-exclusive=yes` and ALSA opens with it already set.
    if (_dspConfig.audioExclusiveMode || Platform.isLinux) {
      await _syncExclusiveModeProperties(_player, reloadAo: false);
    }
    final device = _findAudioDevice(normalized, _player);
    _logInfo('[media_kit] Audio output device -> ${device.name}');
    await _player.setAudioDevice(device);
    final standby = _crossfadeStandbyPlayer;
    if (standby != null) {
      await standby.setAudioDevice(_findAudioDevice(normalized, standby));
    }
  }

  @override
  Future<void> setEqualizer(EqualizerConfig config) async {
    if (_equalizerConfig == config) return;
    _equalizerConfig = config;
    if (kIsWeb) {
      _webVisualizer.setEqualizer(config);
      return;
    }
    await _networkConfigFuture;
    _logInfo(
      '[media_kit] Equalizer -> enabled=${config.enabled}, '
      'preset=${config.presetName}, preamp=${config.preampDb.toStringAsFixed(1)}dB',
    );
    await _applyAudioFilters(_player);
    final standby = _crossfadeStandbyPlayer;
    if (standby != null) {
      await _applyStandbyEqualizerFilter(standby);
    }
  }

  @override
  Future<void> setDspConfig(AudioDspConfig config) async {
    if (_dspConfig == config) return;
    final prevExclusive = _dspConfig.audioExclusiveMode;
    _dspConfig = config;
    if (kIsWeb) {
      _webVisualizer.setDspConfig(config);
      return;
    }
    await _networkConfigFuture;
    _logInfo(
      '[media_kit] DSP -> exclusive=${config.audioExclusiveMode}, '
      'skipSilence=${config.skipSilence}, mono=${config.monoDownmix}, '
      'balance=${config.stereoBalance.toStringAsFixed(2)}, '
      'pitch=${config.pitchSemitones.toStringAsFixed(1)}st',
    );
    final exclusiveChanged = prevExclusive != config.audioExclusiveMode;
    if (exclusiveChanged) {
      if (config.audioExclusiveMode) {
        _stopVisualizerTimer();
        _visualizerEnvelope.reset();
        _visualizerSyncQueue.clear();
        _lastPolledVisualizerPtsMod100 = null;
        if (!_visualizerController.isClosed) {
          _visualizerController.add(_zeroVisualizerBands);
        }
        await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
        if ((_crossfadeMultiplier - 1.0).abs() > 0.001) {
          _crossfadeMultiplier = 1.0;
          await _applyVolumeOnly();
        }
        if ((_playbackSpeed - 1.0).abs() > 0.001) {
          await _player.setRate(1.0);
        }
      } else {
        if ((_playbackSpeed - 1.0).abs() > 0.001) {
          await _player.setRate(_playbackSpeed);
        }
      }
      await _applyReplayGainPropertiesOnly(_player);
    }
    await _applyAudioFilters(_player);
    if (exclusiveChanged) {
      await _syncExclusiveModeProperties(_player, reloadAo: true);
      if (!config.audioExclusiveMode &&
          _visualizerEnabled &&
          _player.state.playing &&
          _visualizerTimer == null) {
        _emptyVisualizerPolls = 0;
        _startVisualizerTimer();
      }
      if (Platform.isLinux && !_audioDevicesController.isClosed) {
        _audioDevicesController.add(
          _mapAudioDevices(
            _player.state.audioDevices,
            selectedId: _selectedAudioDeviceId,
            includeDirectAlsa: config.audioExclusiveMode,
          ),
        );
      }
    }
    final standby = _crossfadeStandbyPlayer;
    if (standby != null) {
      await _applyStandbyEqualizerFilter(standby);
    }
  }

  @override
  Future<void> setCrossfadeMultiplier(double multiplier) {
    final next = (!kIsWeb && _dspConfig.audioExclusiveMode)
        ? 1.0
        : (multiplier.isFinite ? multiplier.clamp(0.0, 1.0) : 1.0);
    if ((next - _crossfadeMultiplier).abs() < 0.001 &&
        next != 0.0 &&
        next != 1.0) {
      return Future.value();
    }
    _crossfadeMultiplier = next;
    return _applyVolumeOnly();
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.isFinite ? speed.clamp(0.5, 2.0) : 1.0;
    if ((clamped - _playbackSpeed).abs() < 1e-6) {
      return;
    }
    if (_playing && !_effectiveBuffering) {
      _anchorPosition(_currentInterpolatedPosition());
    }
    _playbackSpeed = clamped;
    if (!kIsWeb && _dspConfig.audioExclusiveMode) {
      _logInfo(
        '[media_kit] Playback speed saved (${clamped.toStringAsFixed(2)}x) '
        'but bypassed while exclusive / bit-perfect mode is active',
      );
      return;
    }
    _logInfo('[media_kit] Playback speed -> ${clamped.toStringAsFixed(2)}x');
    await _player.setRate(clamped);
    final standby = _crossfadeStandbyPlayer;
    if (standby != null) {
      await standby.setRate(clamped);
    }
  }

  @override
  Future<void> setVisualizerEnabled(bool enabled) async {
    if (kIsWeb) {
      if (_visualizerEnabled == enabled) return;
      _visualizerEnabled = enabled;
      _webVisualizer.setEnabled(enabled, playing: _player.state.playing);
      return;
    }
    if (_visualizerEnabled == enabled) return;
    _visualizerEnabled = enabled;
    if (enabled && !_dspConfig.audioExclusiveMode) {
      _emptyVisualizerPolls = 0;
      _visualizerEnvelope.reset();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      if (_player.state.playing) {
        _startVisualizerTimer();
      } else if (!_visualizerController.isClosed) {
        _visualizerController.add(_zeroVisualizerBands);
      }
    } else {
      _stopVisualizerTimer();
      _visualizerEnvelope.reset();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      if (!_visualizerController.isClosed) {
        _visualizerController.add(_zeroVisualizerBands);
      }
    }
  }

  double _currentStreamPositionSec() {
    final trackPos = _currentInterpolatedPosition();
    final streamPos = trackPos - _activeStartOffset;
    if (streamPos <= Duration.zero) return 0.0;
    return streamPos.inMicroseconds / 1000000.0;
  }

  void _onPowerLifecycleChanged() {
    final backgrounded = _powerLifecycle.isBackgrounded;
    if (kIsWeb) {
      _webVisualizer.setBackgrounded(backgrounded);
      return;
    }
    if (backgrounded) {
      if (_visualizerTimer != null) {
        _stopVisualizerTimer();
        _visualizerEnvelope.reset();
        _visualizerSyncQueue.clear();
        _lastPolledVisualizerPtsMod100 = null;
        if (!_visualizerController.isClosed) {
          _visualizerController.add(_zeroVisualizerBands);
        }
      }
    } else if (_visualizerEnabled &&
        !_dspConfig.audioExclusiveMode &&
        _player.state.playing &&
        _visualizerTimer == null) {
      _emptyVisualizerPolls = 0;
      _visualizerEnvelope.reset();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      _startVisualizerTimer();
    }
  }

  void _drainReadyVisualizerSamples() {
    if (_visualizerController.isClosed ||
        !_visualizerEnabled ||
        _dspConfig.audioExclusiveMode ||
        _powerLifecycle.isBackgrounded ||
        !_player.state.playing) {
      return;
    }
    final ready = _visualizerSyncQueue.popReady(_currentStreamPositionSec());
    if (ready != null) {
      _visualizerController.add(ready);
    }
  }

  void _startVisualizerTimer() {
    if (_dspConfig.audioExclusiveMode || _powerLifecycle.isBackgrounded) return;
    _visualizerTimer?.cancel();
    _visualizerTimer = Timer.periodic(
      visualizerPollInterval,
      (_) {
        _drainReadyVisualizerSamples();
        unawaited(_pollVisualizerSample());
      },
    );
  }

  void _stopVisualizerTimer() {
    _visualizerTimer?.cancel();
    _visualizerTimer = null;
    _pollingVisualizer = false;
  }

  Future<void> _pollVisualizerSample() async {
    if (_pollingVisualizer ||
        _isMutatingQueue ||
        !_visualizerEnabled ||
        _dspConfig.audioExclusiveMode ||
        _powerLifecycle.isBackgrounded ||
        _activeVisualizerFilter == null ||
        _visualizerController.isClosed) {
      return;
    }
    if (!_player.state.playing) {
      _stopVisualizerTimer();
      _visualizerEnvelope.reset();
      _visualizerSyncQueue.clear();
      _lastPolledVisualizerPtsMod100 = null;
      _visualizerController.add(_zeroVisualizerBands);
      return;
    }
    if (_effectiveBuffering || _player.state.duration <= Duration.zero) {
      return;
    }
    _pollingVisualizer = true;
    try {
      final raw = await _getPlayerProperty(_player, 'af-metadata/astats');
      if (_isMutatingQueue ||
          !_visualizerEnabled ||
          _dspConfig.audioExclusiveMode ||
          _visualizerController.isClosed) {
        return;
      }
      if (raw.isEmpty) {
        _emptyVisualizerPolls++;
        // Automatic staged fallback if bundled libmpv rejects the multi-band
        // filter graph or lacks `aspectralstats`, so playback never breaks.
        if (_emptyVisualizerPolls >= 16) {
          if (_activeVisualizerFilter == _multiBand16Filter) {
            _logWarn(
              '[media_kit] 16-band lavfi metadata empty; falling back to 8-band filter',
            );
            _activeVisualizerFilter = _multiBandFilter;
            _emptyVisualizerPolls = 0;
            await _applyAudioFilters(_player);
          } else if (_activeVisualizerFilter == _multiBandFilter) {
            _logWarn(
              '[media_kit] 8-band lavfi metadata empty; falling back to spectral filter',
            );
            _activeVisualizerFilter = _spectralFilter;
            _emptyVisualizerPolls = 0;
            await _applyAudioFilters(_player);
          } else if (_activeVisualizerFilter == _spectralFilter) {
            _logWarn(
              '[media_kit] Spectral lavfi metadata empty; falling back to astats-only filter',
            );
            _activeVisualizerFilter = _astatsOnlyFilter;
            _emptyVisualizerPolls = 0;
            await _applyAudioFilters(_player);
          }
        }
        _visualizerSyncQueue.clear();
        _lastPolledVisualizerPtsMod100 = null;
        _visualizerController.add(_zeroVisualizerBands);
        return;
      }
      _emptyVisualizerPolls = 0;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final framePtsMod100 = VisualizerSyncQueue.extractFramePtsMod100(
          decoded,
        );
        if (framePtsMod100 != null) {
          final prevPts = _lastPolledVisualizerPtsMod100;
          if (prevPts != null && (framePtsMod100 - prevPts).abs() < 0.002) {
            _drainReadyVisualizerSamples();
            return;
          }
          _lastPolledVisualizerPtsMod100 = framePtsMod100;
          final bands = computeVisualizerBandsFromAstats(
            decoded,
            bandCount: 64,
            envelope: _visualizerEnvelope,
          );
          final nowStreamSec = _currentStreamPositionSec();
          final enqueued = _visualizerSyncQueue.enqueue(
            framePtsMod100: framePtsMod100,
            currentStreamSec: nowStreamSec,
            bands: bands,
          );
          if (enqueued) {
            _drainReadyVisualizerSamples();
          } else if (!_visualizerController.isClosed) {
            _visualizerController.add(bands);
          }
        } else {
          final bands = computeVisualizerBandsFromAstats(
            decoded,
            bandCount: 64,
            envelope: _visualizerEnvelope,
          );
          if (!_visualizerController.isClosed) {
            _visualizerController.add(bands);
          }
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

  // Moderate perceptual tilt compensation (dB) across the 16 real frequency
  // bands (35 Hz – 16 kHz) so upper harmonics stay crisp without flattening
  // the natural spectrum rolloff.
  static const List<double> _multiBand16TiltDb = <double>[
    0.0,
    0.2,
    0.4,
    0.7,
    1.0,
    1.3,
    1.6,
    1.9,
    2.2,
    2.5,
    2.8,
    3.1,
    3.5,
    3.8,
    4.2,
    4.5,
  ];

  // Moderate perceptual tilt compensation (dB) across the 8 real frequency
  // bands (60Hz, 140Hz, 320Hz, 700Hz, 1.5kHz, 3.2kHz, 6.5kHz, 12kHz).
  static const List<double> _multiBandTiltDb = <double>[
    0.0,
    0.4,
    1.0,
    1.6,
    2.2,
    2.8,
    3.4,
    4.0,
  ];

  /// Converts libmpv `af-metadata/astats` JSON fields into [bandCount]
  /// normalized (`0.0..1.0`) visualizer levels.
  ///
  /// Supports real 16-band (`lavfi.astats.3..18`) and 8-band
  /// (`lavfi.astats.3..10`) sidechain channels directly, falling back to
  /// crisp, transient-driven shaping from `aspectralstats` / `astats`.
  @visibleForTesting
  static List<double> computeVisualizerBandsFromAstats(
    Map<String, dynamic> meta, {
    int bandCount = 24,
    int tick = 0,
    VisualizerEnvelopeState? envelope,
  }) {
    if (bandCount <= 0) return const [];

    // Detect real 16-band (channels 3..18) or 8-band (channels 3..10) sidechains.
    var has16BandKeys = false;
    for (var ch = 11; ch <= 18; ch++) {
      if (meta.containsKey('lavfi.astats.$ch.RMS_level') ||
          meta.containsKey('lavfi.astats.$ch.Peak_level')) {
        has16BandKeys = true;
        break;
      }
    }
    var hasMultiBandKeys = has16BandKeys;
    if (!hasMultiBandKeys) {
      for (var ch = 3; ch <= 10; ch++) {
        if (meta.containsKey('lavfi.astats.$ch.RMS_level') ||
            meta.containsKey('lavfi.astats.$ch.Peak_level')) {
          hasMultiBandKeys = true;
          break;
        }
      }
    }

    final rmsDb = _parseNumericStat(meta['lavfi.astats.Overall.RMS_level']);
    final peakDb = _parseNumericStat(meta['lavfi.astats.Overall.Peak_level']);
    if (!hasMultiBandKeys &&
        (rmsDb == null || rmsDb <= -58.0) &&
        (peakDb == null || peakDb <= -55.0)) {
      envelope?.decayTowardsSilence();
      return List<double>.filled(bandCount, 0.0);
    }

    final leftRmsDb = _parseNumericStat(meta['lavfi.astats.1.RMS_level']);
    final rightRmsDb = _parseNumericStat(meta['lavfi.astats.2.RMS_level']);
    final stereoTilt = (leftRmsDb != null && rightRmsDb != null)
        ? ((rightRmsDb - leftRmsDb) / 14.0).clamp(-0.28, 0.28)
        : 0.0;

    if (hasMultiBandKeys) {
      return _computeMultiBandLevels(
        meta,
        rawBandCount: has16BandKeys ? 16 : 8,
        bandCount: bandCount,
        overallRmsDb: rmsDb,
        overallPeakDb: peakDb,
        stereoTilt: stereoTilt,
        envelope: envelope,
      );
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
        .pow((normRms * 0.50 + normPeak * 0.50).clamp(0.0, 1.0), 1.5)
        .toDouble();
    final energy = (baseDrive * 0.88 + onset * 0.52).clamp(0.0, 1.0);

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
      fluxBoost = onset * 0.42;
      airLift = (avgZcr * 1.4).clamp(0.0, 0.35);
    }

    final bands = List<double>.filled(bandCount, 0.0);
    for (var i = 0; i < bandCount; i++) {
      final norm = bandCount == 1 ? 0.5 : i / (bandCount - 1);

      // Primary frequency-domain response centered at real spectral centroid.
      final dist = (norm - centroidPos) / spreadWidth;
      final spectralPeak = math.exp(-0.5 * dist * dist);

      // Roll off high bars above the real spectral rolloff frequency.
      final aboveRolloff = norm > rolloffPos
          ? math.exp(-4.5 * (norm - rolloffPos))
          : 1.0;

      // Sub-bass kick punch on the lowest bars driven by beat onset & crest.
      final bassMask = math.max(0.0, 1.0 - norm * 3.4);
      final bassPunch = bassMask * (onset * 0.76 + crest * 0.36);

      // Treble / hi-hat sparkle on upper bars driven by spectral flatness & flux.
      final trebleMask = math.max(0.0, (norm - 0.58) / 0.42);
      final trebleEnergy = trebleMask * (airLift * 0.65 + fluxBoost * 0.48);

      // Subtle stereo balance across left/right bars.
      final stereoGain = 1.0 + stereoTilt * (norm * 2.0 - 1.0);

      final shaped =
          ((0.06 + spectralPeak * 0.94) * aboveRolloff * energy +
              bassPunch +
              spectralPeak * fluxBoost * 0.50 +
              trebleEnergy) *
          stereoGain;

      bands[i] = shaped.clamp(0.0, 1.0);
    }
    return bands;
  }

  static List<double> _computeMultiBandLevels(
    Map<String, dynamic> meta, {
    required int rawBandCount,
    required int bandCount,
    required double? overallRmsDb,
    required double? overallPeakDb,
    required double stereoTilt,
    VisualizerEnvelopeState? envelope,
  }) {
    final tiltTable =
        rawBandCount == 16 ? _multiBand16TiltDb : _multiBandTiltDb;
    final rawBandDb = List<double?>.filled(rawBandCount, null);
    final rawBandCrest = List<double>.filled(rawBandCount, 0.0);
    var maxBandDb = -120.0;
    var activeBands = 0;

    for (var b = 0; b < rawBandCount; b++) {
      final ch = b + 3;
      final bRms = _parseNumericStat(meta['lavfi.astats.$ch.RMS_level']);
      final bPeak = _parseNumericStat(meta['lavfi.astats.$ch.Peak_level']);
      if ((bRms == null || bRms <= -72.0) &&
          (bPeak == null || bPeak <= -68.0)) {
        continue;
      }
      final effRms = bRms ?? (bPeak! - 5.0);
      final effPeak = bPeak ?? (effRms + 3.5);
      final blendedDb = effRms * 0.78 + effPeak * 0.22 + tiltTable[b];
      rawBandDb[b] = blendedDb;
      rawBandCrest[b] = ((effPeak - effRms - 3.0) / 14.0).clamp(0.0, 1.0);
      if (blendedDb > maxBandDb) maxBandDb = blendedDb;
      activeBands++;
    }

    if (activeBands == 0) {
      envelope?.decayTowardsSilence();
      return List<double>.filled(bandCount, 0.0);
    }

    final refRms = overallRmsDb ?? (maxBandDb - 4.0);
    final refPeak = overallPeakDb ?? maxBandDb;
    final double floorDb;
    final double ceilDb;
    final double onset;
    if (envelope != null) {
      final sample = envelope.update(refRms, math.max(refPeak, maxBandDb));
      // Blend gentle AGC with a fixed -68..-10 dB reference window so quiet
      // intros stay genuinely calm while hot mastered tracks retain wide,
      // punchy dynamic separation across bands.
      ceilDb = math.max(-10.0, math.max(sample.ceilDb - 1.0, maxBandDb + 1.5));
      final loudnessFactor = ((maxBandDb + 48.0) / 36.0).clamp(0.0, 1.0);
      final agcFloor = (ceilDb - 26.0).clamp(-58.0, -26.0);
      floorDb =
          (-68.0 + (agcFloor - (-68.0)) * (0.35 + 0.65 * loudnessFactor))
              .clamp(-68.0, -26.0);
      onset = sample.onset;
    } else {
      ceilDb = math.max(-6.0, maxBandDb + 1.5);
      floorDb = (ceilDb - 36.0).clamp(-68.0, -34.0);
      onset = ((refPeak - refRms - 4.0) / 12.0).clamp(0.0, 1.0);
    }

    final span = math.max(18.0, ceilDb - floorDb);
    final bassCutoffIdx = rawBandCount == 16 ? 3 : 1;
    final rawLevels = List<double>.filled(rawBandCount, 0.0);
    for (var b = 0; b < rawBandCount; b++) {
      final db = rawBandDb[b];
      if (db == null) continue;
      final norm = ((db - floorDb) / span).clamp(0.0, 1.0);
      final curved = math.pow(norm, 1.35).toDouble();
      final transientBoost =
          rawBandCrest[b] * 0.08 + onset * (b <= bassCutoffIdx ? 0.09 : 0.03);
      rawLevels[b] = (curved + transientBoost * norm).clamp(0.0, 1.0);
    }

    if (bandCount == rawBandCount) {
      return rawLevels;
    }

    // Smooth Catmull-Rom interpolation across the 8 or 16 real frequency bands
    // into `bandCount` display bars with subtle stereo tilt.
    final bands = List<double>.filled(bandCount, 0.0);
    for (var i = 0; i < bandCount; i++) {
      final norm = bandCount == 1 ? 0.5 : i / (bandCount - 1);
      final pos = norm * (rawBandCount - 1);
      final idx = pos.floor().clamp(0, rawBandCount - 1);
      final t = pos - idx;
      final p0 = rawLevels[(idx - 1).clamp(0, rawBandCount - 1)];
      final p1 = rawLevels[idx];
      final p2 = rawLevels[(idx + 1).clamp(0, rawBandCount - 1)];
      final p3 = rawLevels[(idx + 2).clamp(0, rawBandCount - 1)];
      final t2 = t * t;
      final t3 = t2 * t;
      final interp =
          0.5 *
          ((2.0 * p1) +
              (-p0 + p2) * t +
              (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
              (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3);
      final stereoGain = 1.0 + stereoTilt * (norm * 2.0 - 1.0);
      bands[i] = (interp * stereoGain).clamp(0.0, 1.0);
    }
    return bands;
  }

  String get _nativeReplayGainMode =>
      (_replayGainMode == ReplayGainMode.album ||
              (_replayGainMode == ReplayGainMode.auto &&
                  _preferAlbumReplayGain))
          ? 'album'
          : 'track';

  Future<void> _setCachedReplayGainProperty(
    Player player,
    String key,
    String value,
  ) async {
    final isActive = identical(player, _player);
    if (isActive) {
      switch (key) {
        case 'replaygain':
          if (_lastSentReplayGain == value) return;
          _lastSentReplayGain = value;
        case 'volume-gain':
          if (_lastSentVolumeGain == value) return;
          _lastSentVolumeGain = value;
        case 'replaygain-preamp':
          if (_lastSentReplayGainPreAmp == value) return;
          _lastSentReplayGainPreAmp = value;
        case 'replaygain-fallback':
          if (_lastSentReplayGainFallback == value) return;
          _lastSentReplayGainFallback = value;
      }
    }
    await _setPlayerProperty(player, key, value);
  }

  Future<void> _applyReplayGainPropertiesOnly(
    Player player, {
    int? index,
    List<PlaybackTrackSource>? sourcesOverride,
  }) async {
    final srcs = sourcesOverride ?? _sources;
    final idx = index ?? player.state.playlist.index;
    final track = (idx >= 0 && idx < srcs.length) ? srcs[idx].track : null;

    if (_replayGainMode == ReplayGainMode.off ||
        (!kIsWeb && _dspConfig.audioExclusiveMode)) {
      await Future.wait<void>([
        _setCachedReplayGainProperty(player, 'replaygain', 'no'),
        if (!kIsWeb) _setCachedReplayGainProperty(player, 'volume-gain', '0'),
      ]);
      return;
    }
    if (track != null && track.replayGain.hasAny) {
      // libmpv's `volume` property uses a cubic curve `(v/100)^3`, which
      // would triple every negative ReplayGain dB if multiplied into volume.
      // Apply server-provided ReplayGain via linear dB `volume-gain` instead.
      final effectiveDb = !kIsWeb
          ? computeReplayGainDb(
              track.replayGain,
              _replayGainMode,
              preferAlbum: _preferAlbumReplayGain,
              preAmpDb: _replayGainPreAmpDb,
            )
          : 0.0;
      await Future.wait<void>([
        _setCachedReplayGainProperty(player, 'replaygain', 'no'),
        if (!kIsWeb)
          _setCachedReplayGainProperty(
            player,
            'volume-gain',
            effectiveDb.toStringAsFixed(2),
          ),
      ]);
      return;
    }
    await Future.wait<void>([
      if (!kIsWeb) _setCachedReplayGainProperty(player, 'volume-gain', '0'),
      _setCachedReplayGainProperty(
        player,
        'replaygain',
        _nativeReplayGainMode,
      ),
      _setCachedReplayGainProperty(
        player,
        'replaygain-preamp',
        _replayGainPreAmpDb.toStringAsFixed(1),
      ),
      if (!kIsWeb)
        _setCachedReplayGainProperty(
          player,
          'replaygain-fallback',
          _replayGainFallbackPreAmpDb.toStringAsFixed(1),
        ),
    ]);
  }

  Future<void> _applyVolumeOnly({
    Player? target,
    int? index,
    List<PlaybackTrackSource>? sourcesOverride,
  }) async {
    final player = target ?? _player;
    final isActive = identical(player, _player);
    final double vol;
    if (!kIsWeb) {
      vol = desktopVolumeForCrossfade(_userVolume, _crossfadeMultiplier);
    } else {
      final srcs = sourcesOverride ?? _sources;
      final idx = index ?? player.state.playlist.index;
      final track = (idx >= 0 && idx < srcs.length) ? srcs[idx].track : null;
      final rgScale = _replayGainMode != ReplayGainMode.off
          ? computeReplayGainScale(
              track?.replayGain,
              _replayGainMode,
              preferAlbum: _preferAlbumReplayGain,
              preAmpDb: _replayGainPreAmpDb,
              fallbackPreAmpDb: _replayGainFallbackPreAmpDb,
              maxScale: kMaxPositiveReplayGainScale,
            )
          : 1.0;
      if (isActive && _webVisualizer.isAvailable) {
        final boostDb = computePositiveReplayGainBoostDb(rgScale);
        _webVisualizer.setReplayGainBoostDb(boostDb);
        final cappedScale = rgScale.clamp(0.0, 1.0);
        vol = (_userVolume * _crossfadeMultiplier * 100.0 * cappedScale)
            .clamp(0.0, 100.0);
      } else {
        if (isActive) {
          _webVisualizer.setReplayGainBoostDb(0.0);
        }
        vol = (_userVolume * _crossfadeMultiplier * 100.0 * rgScale)
            .clamp(0.0, 100.0);
      }
    }
    if (isActive &&
        _lastSentVolume != null &&
        (vol - _lastSentVolume!).abs() < 0.01 &&
        !(vol == 0.0 && _lastSentVolume != 0.0) &&
        !(vol == 100.0 && _lastSentVolume != 100.0)) {
      return;
    }
    if (isActive) {
      _lastSentVolume = vol;
    }
    await player.setVolume(vol);
  }

  Future<void> _applyReplayGainAndVolume({
    Player? target,
    int? index,
    List<PlaybackTrackSource>? sourcesOverride,
  }) async {
    final player = target ?? _player;
    await Future.wait<void>([
      _applyReplayGainPropertiesOnly(
        player,
        index: index,
        sourcesOverride: sourcesOverride,
      ),
      _applyVolumeOnly(
        target: player,
        index: index,
        sourcesOverride: sourcesOverride,
      ),
    ]);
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
      // Caller is about to call openPlaylist (or no active queue yet);
      // openPlaylist will apply ReplayGain & volume once for the actual
      // incoming track without redundant IPC calls for the outgoing track.
      return Future<void>.value();
    }
    if (unchanged && _lastSentReplayGain != null) {
      return Future<void>.value();
    }
    _logInfo(
      '[media_kit] ReplayGain -> mode=${mode.id}, '
      'preAmp=${_replayGainPreAmpDb.toStringAsFixed(1)}dB, '
      'fallback=${_replayGainFallbackPreAmpDb.toStringAsFixed(1)}dB, '
      'preferAlbum=$_preferAlbumReplayGain',
    );
    return _applyReplayGainAndVolume();
  }

  @override
  Future<void> setGapless(bool enabled) async {
    _gaplessEnabled = enabled;
    await _networkConfigFuture;
    final val = resolveGaplessAudioValue(
      gaplessEnabled: enabled,
      audioExclusiveMode: _dspConfig.audioExclusiveMode,
    );
    final prefetchVal = resolvePrefetchPlaylistValue(
      gaplessEnabled: enabled,
      isLinux: !kIsWeb && Platform.isLinux,
    );
    final gaplessChanged = _lastSentGaplessValue != val;
    final prefetchChanged = _lastSentPrefetch != prefetchVal;
    if (!gaplessChanged && !prefetchChanged) return;
    _logInfo(
      '[media_kit] Gapless property -> $val (prefetch-playlist=$prefetchVal)',
    );
    if (gaplessChanged) {
      _lastSentGaplessValue = val;
      await _setPlayerProperty(_player, 'gapless-audio', val);
    }
    if (prefetchChanged) {
      _lastSentPrefetch = prefetchVal;
      await _setPlayerProperty(_player, 'prefetch-playlist', prefetchVal);
    }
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
    _powerLifecycle.removeListener(_onPowerLifecycleChanged);
    _stopPositionInterpTimer();
    _stopVisualizerTimer();
    _webVisualizer.dispose();
    await _disposeCrossfadeStandbyUnlocked(bumpGen: true);
    _visualizerEnabled = false;
    _equalizerConfig = const EqualizerConfig.flat();
    if (!kIsWeb) {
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

/// Timestamped FIFO alignment queue for desktop `libmpv` visualizer frames.
///
/// `af-metadata/astats` executes in libmpv's filter graph *ahead* of audible
/// speaker output by `audio-buffer` + AO/OS/Bluetooth latency (~150–350 ms).
/// The `lavfi` timestamp sidechain (`aeval=mod(t,100)/100`) embeds each frame's
/// exact audio PTS (`mod 100 s`) into `DC_offset`; this queue unwraps that PTS
/// against the live stream playback clock and releases each frame at the exact
/// instant it exits the speakers.
@visibleForTesting
class VisualizerSyncQueue {
  static const double wrapPeriodSec = 100.0;
  static const double _maxLeadSec = 2.5;
  static const double _maxLagSec = 0.25;
  // Tiny ~10 ms display presentation lookahead so bars illuminate on the exact
  // vsync frame matching audible output instead of one frame late.
  static const double _displayLeadSec = 0.010;
  static const int _maxEntries = 240;

  final Queue<({double ptsSec, List<double> bands})> _entries =
      Queue<({double ptsSec, List<double> bands})>();

  int get length => _entries.length;

  void clear() => _entries.clear();

  static double? _parseDcOffset(Object? raw) {
    if (raw == null) return null;
    final double? v = raw is num
        ? raw.toDouble()
        : double.tryParse(raw.toString().trim());
    if (v == null || !v.isFinite || v < -0.001 || v > 1.001) return null;
    return (v * wrapPeriodSec).clamp(0.0, wrapPeriodSec);
  }

  /// Extracts the `mod 100 s` audio PTS encoded on the timestamp sidechain
  /// channel (channel 19 for 16-band, channel 11 for 8-band).
  static double? extractFramePtsMod100(Map<String, dynamic> meta) {
    if (meta.containsKey('lavfi.astats.19.DC_offset')) {
      return _parseDcOffset(meta['lavfi.astats.19.DC_offset']);
    }
    if (!meta.containsKey('lavfi.astats.12.RMS_level') &&
        !meta.containsKey('lavfi.astats.12.Peak_level') &&
        meta.containsKey('lavfi.astats.11.DC_offset')) {
      return _parseDcOffset(meta['lavfi.astats.11.DC_offset']);
    }
    return null;
  }

  /// Unwraps a `mod 100 s` timestamp to absolute stream seconds nearest
  /// [currentStreamSec].
  static double unwrapFramePtsSec({
    required double framePtsMod100,
    required double currentStreamSec,
  }) {
    final curMod = currentStreamSec % wrapPeriodSec;
    var delta = framePtsMod100 - curMod;
    if (delta < -(wrapPeriodSec * 0.5)) {
      delta += wrapPeriodSec;
    } else if (delta > (wrapPeriodSec * 0.5)) {
      delta -= wrapPeriodSec;
    }
    return currentStreamSec + delta;
  }

  /// Enqueues [bands] stamped with [framePtsMod100]. Returns `true` if queued
  /// for PTS-aligned release, or `false` if the frame falls outside the valid
  /// sync window (e.g. mid-seek transition) and the queue was cleared.
  bool enqueue({
    required double framePtsMod100,
    required double currentStreamSec,
    required List<double> bands,
  }) {
    if (!framePtsMod100.isFinite || !currentStreamSec.isFinite) {
      return false;
    }
    final ptsSec = unwrapFramePtsSec(
      framePtsMod100: framePtsMod100,
      currentStreamSec: currentStreamSec,
    );
    final leadSec = ptsSec - currentStreamSec;
    if (leadSec < -_maxLagSec || leadSec > _maxLeadSec) {
      _entries.clear();
      return false;
    }
    if (_entries.isNotEmpty) {
      final lastPts = _entries.last.ptsSec;
      if (ptsSec < lastPts - 0.15) {
        // Backward jump (seek / loop restart).
        _entries.clear();
      } else if ((ptsSec - lastPts).abs() < 0.003) {
        _entries.removeLast();
      }
    }
    _entries.addLast((ptsSec: ptsSec, bands: bands));
    while (_entries.length > _maxEntries) {
      _entries.removeFirst();
    }
    return true;
  }

  /// Pops and returns the latest frame whose audio PTS has reached
  /// [currentStreamSec] (plus tiny display presentation lead), or `null` if
  /// all queued frames are still ahead of audible output.
  List<double>? popReady(double currentStreamSec) {
    if (_entries.isEmpty || !currentStreamSec.isFinite) return null;
    final cutoff = currentStreamSec + _displayLeadSec;
    List<double>? ready;
    while (_entries.isNotEmpty && _entries.first.ptsSec <= cutoff) {
      ready = _entries.removeFirst().bands;
    }
    return ready;
  }
}
