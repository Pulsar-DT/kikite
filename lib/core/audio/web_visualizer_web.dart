import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'equalizer.dart';
import 'visualizer_config.dart';

/// Real Web Audio API (`AudioContext` + 10-band `BiquadFilterNode` EQ +
/// preamp/ReplayGain `GainNode` + mono downmix + `StereoPannerNode` +
/// `AnalyserNode`) DSP & frequency visualizer for Flutter Web playback.
///
/// Only attaches to the playing `<audio>`/`<video>` element when the media
/// source is same-origin or when the active server is CORS-safe (e.g. Onzoku)
/// so playback on non-CORS third-party Subsonic servers is never muted or
/// broken by browser media tainting rules.
class WebAudioVisualizer {
  WebAudioVisualizer({
    required void Function(List<double> bands) onBands,
    required bool Function() isServerCorsSafe,
    void Function(String message)? logWarn,
  }) : this._(onBands, isServerCorsSafe, logWarn);

  WebAudioVisualizer._(
    this._onBands,
    this._isServerCorsSafe,
    this._logWarn,
  );

  static const int _bandCount = 64;
  static const int _fftSize = 2048;
  static const double _minDecibels = -68.0;
  static const double _maxDecibels = -6.0;
  // Zero AnalyserNode smoothing: AmbientVisualizer already applies crisp,
  // user-configurable attack/decay smoothing on every display frame.
  static const double _smoothingTimeConstant = 0.0;
  static const double _peakingFilterQ = 1.41;
  static const Duration _pollInterval = Duration(milliseconds: 16);

  static final List<double> _zeroBands = List<double>.unmodifiable(
    List<double>.filled(_bandCount, 0.0),
  );

  final void Function(List<double> bands) _onBands;
  final bool Function() _isServerCorsSafe;
  final void Function(String message)? _logWarn;

  JSObject? _audioCtx;
  JSObject? _preampGain;
  List<JSObject> _eqFilters = const [];
  JSObject? _monoNode;
  JSObject? _panner;
  JSObject? _analyser;
  JSObject? _attachedElement;
  JSObject? _failedElement;
  JSFloat32Array? _freqBuffer;
  JSFunction? _gestureResumeHandler;
  Timer? _timer;
  int? _rafId;
  JSFunction? _rafCallback;
  final Stopwatch _clock = Stopwatch();
  final VisualizerLatencyDelayQueue _latencyQueue =
      VisualizerLatencyDelayQueue();
  bool _enabled = false;
  bool _playing = false;
  bool _backgrounded = false;
  bool _attachFailed = false;
  bool _disposed = false;
  bool _gestureResumeHooked = false;

  EqualizerConfig _equalizerConfig = const EqualizerConfig.flat();
  AudioDspConfig _dspConfig = const AudioDspConfig();
  double _replayGainBoostDb = 0.0;

  bool get isAttached => _attachedElement != null && _analyser != null;

  bool get isDspAttached =>
      _attachedElement != null && _preampGain != null && _eqFilters.length == kEqualizerBandCount;

  bool get _hasActiveDsp =>
      _equalizerConfig.isActive ||
      _replayGainBoostDb.abs() >= 0.05 ||
      _dspConfig.monoDownmix ||
      _dspConfig.clampedBalance.abs() >= 0.01;

  bool get isAvailable =>
      !_disposed && !_attachFailed && (isAttached || canAttachForCurrentOrigin());

  bool canAttachForCurrentOrigin() {
    if (_disposed || _attachFailed) return false;
    if (_isServerCorsSafe()) return true;
    final el = _findActiveMediaElement();
    if (el != null) {
      return _isElementCorsSafe(el);
    }
    return false;
  }

  void setEnabled(bool enabled, {required bool playing}) {
    if (_disposed) return;
    _enabled = enabled;
    _playing = playing;
    if (!enabled) {
      _stopTimer();
      _onBands(_zeroBands);
      return;
    }
    if (!isAttached) {
      prepareMediaElements();
    }
    if (playing) {
      _ensureAttachedAndStart();
    } else {
      _stopTimer();
      _onBands(_zeroBands);
    }
  }

  void setPlaying(bool playing) {
    if (_disposed) return;
    _playing = playing;
    if (playing) {
      if (_enabled && !_backgrounded) {
        _ensureAttachedAndStart();
      } else if (_hasActiveDsp) {
        _ensureDspAttached();
      }
    } else {
      _stopTimer();
      if (_enabled) {
        _onBands(_zeroBands);
      }
    }
  }

  /// Suspends visualizer frame polling while the app/tab is backgrounded
  /// without detaching the Web Audio DSP graph (EQ/ReplayGain stay active).
  void setBackgrounded(bool backgrounded) {
    if (_disposed || _backgrounded == backgrounded) return;
    _backgrounded = backgrounded;
    if (backgrounded) {
      _stopTimer();
      if (_enabled) {
        _onBands(_zeroBands);
      }
    } else if (_enabled && _playing) {
      _ensureAttachedAndStart();
    }
  }

  void setEqualizer(EqualizerConfig config) {
    if (_disposed) return;
    _equalizerConfig = config;
    if (_hasActiveDsp && _playing) {
      _ensureDspAttached();
    }
    _applyDspParams();
  }

  void setDspConfig(AudioDspConfig config) {
    if (_disposed) return;
    _dspConfig = config;
    if (_hasActiveDsp && _playing) {
      _ensureDspAttached();
    }
    _applyDspParams();
  }

  void setReplayGainBoostDb(double boostDb) {
    if (_disposed) return;
    final clamped = boostDb.isFinite
        ? boostDb.clamp(0.0, kMaxPositiveBoostDb).toDouble()
        : 0.0;
    if ((clamped - _replayGainBoostDb).abs() < 0.01) return;
    _replayGainBoostDb = clamped;
    if (_hasActiveDsp && _playing) {
      _ensureDspAttached();
    }
    _applyDspParams();
  }

  void prepareMediaElements() {
    if (_disposed) return;
    final serverCorsSafe = _isServerCorsSafe();
    for (final el in _mediaKitElements()) {
      final effectiveSrc = _effectiveSrcFor(el);
      final isCorsSafe =
          serverCorsSafe ||
          (effectiveSrc.isNotEmpty && _isSameOriginUrl(effectiveSrc));
      if (isCorsSafe) {
        final existingCors = (el['crossOrigin'] as JSString?)?.toDart ?? '';
        if (existingCors.isEmpty) {
          el['crossOrigin'] = 'anonymous'.toJS;
        }
      } else {
        try {
          el.callMethod<JSAny?>('removeAttribute'.toJS, 'crossorigin'.toJS);
        } catch (_) {}
      }
    }
  }

  void detach({bool closeContext = false}) {
    _removeGestureResumeHook();
    final ctx = _audioCtx;
    final prevEl = _attachedElement;
    if (closeContext && ctx != null) {
      try {
        ctx.callMethod<JSAny?>('close'.toJS);
      } catch (_) {}
      if (prevEl != null) {
        try {
          prevEl['__kikiteAudioCtx'] = null;
          prevEl['__kikitePreampGain'] = null;
          prevEl['__kikiteEqFilters'] = null;
          prevEl['__kikiteMonoNode'] = null;
          prevEl['__kikitePanner'] = null;
          prevEl['__kikiteAnalyser'] = null;
        } catch (_) {}
      }
    }
    _attachedElement = null;
    _preampGain = null;
    _eqFilters = const [];
    _monoNode = null;
    _panner = null;
    _analyser = null;
    _audioCtx = null;
    _freqBuffer = null;
    _attachFailed = false;
    _failedElement = null;
    _latencyQueue.clear();
    if (!_enabled || !_playing) {
      _stopTimer();
    }
  }

  void _ensureDspAttached() {
    if (_disposed) return;
    final attached = _attachedElement;
    if (attached != null) {
      final stillActive = _isElementStillActive(attached);
      final latest = _findActiveMediaElement();
      final replacedByPlaying = latest != null &&
          latest != attached &&
          !((latest['paused'] as JSBoolean?)?.toDart ?? true);
      if (!stillActive || replacedByPlaying) {
        detach(closeContext: !stillActive);
      }
    }
    if (!isAttached) {
      prepareMediaElements();
      _tryAttach();
    } else {
      _resumeContextIfNeeded();
      _applyDspParams();
    }
  }

  void _ensureAttachedAndStart() {
    if (_disposed || !_enabled || !_playing || _backgrounded) return;
    _ensureDspAttached();
    if (!_clock.isRunning) {
      _clock
        ..reset()
        ..start();
    }
    if (_rafId != null || _timer != null) return;
    final win = globalContext['window'] as JSObject?;
    if (win != null && win['requestAnimationFrame'] != null) {
      _scheduleNextRaf();
    } else {
      _timer = Timer.periodic(_pollInterval, (_) => _poll());
    }
  }

  void _scheduleNextRaf() {
    if (_disposed || !_enabled || !_playing || _backgrounded) return;
    final win = globalContext['window'] as JSObject?;
    if (win == null) return;
    _rafCallback ??= (JSAny? _) {
      _rafId = null;
      if (_disposed || !_enabled || !_playing || _backgrounded) return;
      _poll();
      _scheduleNextRaf();
    }.toJS;
    try {
      final id = win.callMethod<JSNumber?>(
        'requestAnimationFrame'.toJS,
        _rafCallback,
      );
      _rafId = id?.toDartInt;
    } catch (_) {
      _rafId = null;
      _timer ??= Timer.periodic(_pollInterval, (_) => _poll());
    }
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    final rafId = _rafId;
    _rafId = null;
    if (rafId != null) {
      try {
        final win = globalContext['window'] as JSObject?;
        win?.callMethod<JSAny?>('cancelAnimationFrame'.toJS, rafId.toJS);
      } catch (_) {}
    }
    _latencyQueue.clear();
    _clock.stop();
  }

  static void _setAudioParam(JSObject? node, String paramName, double value) {
    if (node == null || !value.isFinite) return;
    try {
      final param = node[paramName] as JSObject?;
      if (param != null) {
        param['value'] = value.toJS;
      }
    } catch (_) {}
  }

  void _applyDspParams() {
    final preamp = _preampGain;
    if (preamp != null) {
      final eqPreampDb = _equalizerConfig.enabled
          ? EqualizerConfig.normalizePreampDb(_equalizerConfig.preampDb)
          : 0.0;
      final totalDb = (eqPreampDb + _replayGainBoostDb).clamp(-24.0, 18.0);
      final linearGain = math.pow(10.0, totalDb / 20.0).toDouble();
      _setAudioParam(preamp, 'gain', linearGain);
    }

    if (_eqFilters.length == kEqualizerBandCount) {
      for (var i = 0; i < kEqualizerBandCount; i++) {
        final gainDb = _equalizerConfig.enabled
            ? _equalizerConfig.bandGainsDb[i]
                .clamp(kEqualizerMinGainDb, kEqualizerMaxGainDb)
                .toDouble()
            : 0.0;
        _setAudioParam(_eqFilters[i], 'gain', gainDb);
      }
    }

    final mono = _monoNode;
    if (mono != null) {
      try {
        if (_dspConfig.monoDownmix) {
          mono['channelCount'] = 1.toJS;
          mono['channelCountMode'] = 'explicit'.toJS;
          mono['channelInterpretation'] = 'speakers'.toJS;
        } else {
          mono['channelCount'] = 2.toJS;
          mono['channelCountMode'] = 'max'.toJS;
          mono['channelInterpretation'] = 'speakers'.toJS;
        }
      } catch (_) {}
    }

    final panner = _panner;
    if (panner != null) {
      _setAudioParam(panner, 'pan', _dspConfig.clampedBalance);
    }
  }

  List<JSObject> _mediaKitElements() {
    final instances =
        globalContext[r'$com.alexmercerind.media_kit.instances'] as JSObject?;
    if (instances == null) return const [];
    final objectCtor = globalContext['Object'] as JSObject?;
    if (objectCtor == null) return const [];
    final values = objectCtor.callMethod<JSObject?>('values'.toJS, instances);
    if (values == null) return const [];
    final length = (values['length'] as JSNumber?)?.toDartInt ?? 0;
    if (length == 0) return const [];
    final result = <JSObject>[];
    for (var i = 0; i < length; i++) {
      final el = values[i.toString()] as JSObject?;
      if (el != null) result.add(el);
    }
    return result;
  }

  List<JSObject> _domMediaElements() {
    final doc = globalContext['document'] as JSObject?;
    if (doc == null) return const [];
    final nodeList =
        doc.callMethod<JSObject?>('querySelectorAll'.toJS, 'video, audio'.toJS);
    if (nodeList == null) return const [];
    final length = (nodeList['length'] as JSNumber?)?.toDartInt ?? 0;
    if (length == 0) return const [];
    final result = <JSObject>[];
    for (var i = 0; i < length; i++) {
      final el = nodeList[i.toString()] as JSObject?;
      if (el != null) result.add(el);
    }
    return result;
  }

  String _effectiveSrcFor(JSObject el) {
    final currentSrc = (el['currentSrc'] as JSString?)?.toDart.trim() ?? '';
    if (currentSrc.isNotEmpty) return currentSrc;
    final src = (el['src'] as JSString?)?.toDart.trim() ?? '';
    if (src.isNotEmpty) return src;
    try {
      final sourceEl = el.callMethod<JSObject?>(
        'querySelector'.toJS,
        'source'.toJS,
      );
      if (sourceEl != null) {
        final sourceSrc = (sourceEl['src'] as JSString?)?.toDart.trim() ?? '';
        if (sourceSrc.isNotEmpty) return sourceSrc;
      }
    } catch (_) {
      // Ignore DOM query errors on detached/mock elements.
    }
    return '';
  }

  bool _isSameOriginUrl(String effective) {
    if (effective.startsWith('blob:') ||
        effective.startsWith('data:') ||
        effective.startsWith('/')) {
      return true;
    }
    final loc = globalContext['location'] as JSObject?;
    final origin = (loc?['origin'] as JSString?)?.toDart ?? '';
    if (origin.isNotEmpty) {
      final mediaUri = Uri.tryParse(effective);
      final pageUri = Uri.tryParse(origin);
      if (mediaUri != null &&
          pageUri != null &&
          mediaUri.scheme == pageUri.scheme &&
          mediaUri.host == pageUri.host &&
          mediaUri.port == pageUri.port) {
        return true;
      }
    }
    return false;
  }

  ({JSObject? playing, JSObject? fallback}) _pickFromElements(
    List<JSObject> elements,
  ) {
    JSObject? fallback;
    for (final el in elements) {
      // Skip hidden muted preloader elements.
      final muted = (el['muted'] as JSBoolean?)?.toDart ?? false;
      if (muted) continue;
      final hasSrc = _effectiveSrcFor(el).isNotEmpty;
      final paused = (el['paused'] as JSBoolean?)?.toDart ?? true;
      if (hasSrc && !paused) {
        return (playing: el, fallback: fallback ?? el);
      }
      if (hasSrc && fallback == null) {
        fallback = el;
      }
    }
    return (playing: null, fallback: fallback);
  }

  JSObject? _findActiveMediaElement() {
    // media_kit's WebPlayer keeps its HTMLVideoElement instances in
    // globalContext['$com.alexmercerind.media_kit.instances'] without
    // appending them to `document`, so inspect those first.
    final mkPick = _pickFromElements(_mediaKitElements());
    if (mkPick.playing != null) return mkPick.playing;

    final domPick = _pickFromElements(_domMediaElements());
    if (domPick.playing != null) return domPick.playing;

    return mkPick.fallback ?? domPick.fallback;
  }

  bool _isElementStillActive(JSObject attached) {
    for (final el in _mediaKitElements()) {
      if (el == attached) return true;
    }
    return (attached['isConnected'] as JSBoolean?)?.toDart ?? false;
  }

  bool _isElementCorsSafe(JSObject el) {
    final effective = _effectiveSrcFor(el);
    if (effective.isEmpty) return _isServerCorsSafe();
    if (_isSameOriginUrl(effective)) return true;
    return _isServerCorsSafe();
  }

  List<JSObject> _readExistingEqFilters(JSObject el) {
    final raw = el['__kikiteEqFilters'] as JSObject?;
    if (raw == null) return const [];
    final len = (raw['length'] as JSNumber?)?.toDartInt ?? 0;
    if (len != kEqualizerBandCount) return const [];
    final filters = <JSObject>[];
    for (var i = 0; i < len; i++) {
      final f = raw[i.toString()] as JSObject?;
      if (f == null) return const [];
      filters.add(f);
    }
    return filters;
  }

  void _tryAttach() {
    if (_disposed) return;
    final el = _findActiveMediaElement();
    if (el == null) return;
    if (_attachFailed) {
      if (_failedElement != null && _failedElement != el) {
        _attachFailed = false;
        _failedElement = null;
      } else {
        return;
      }
    }
    if (!_isElementCorsSafe(el)) {
      return;
    }
    JSObject? createdCtx;
    try {
      // Reuse existing graph if this media element was already connected.
      final existingCtx = el['__kikiteAudioCtx'] as JSObject?;
      final existingAnalyser = el['__kikiteAnalyser'] as JSObject?;
      if (existingCtx != null && existingAnalyser != null) {
        existingAnalyser['fftSize'] = _fftSize.toJS;
        existingAnalyser['smoothingTimeConstant'] = _smoothingTimeConstant.toJS;
        existingAnalyser['minDecibels'] = _minDecibels.toJS;
        existingAnalyser['maxDecibels'] = _maxDecibels.toJS;
        _audioCtx = existingCtx;
        _preampGain = el['__kikitePreampGain'] as JSObject?;
        _eqFilters = _readExistingEqFilters(el);
        _monoNode = el['__kikiteMonoNode'] as JSObject?;
        _panner = el['__kikitePanner'] as JSObject?;
        _analyser = existingAnalyser;
        _attachedElement = el;
        _initFreqBuffer(existingAnalyser);
        _applyDspParams();
        _resumeContextIfNeeded();
        return;
      }

      // Ensure crossOrigin is set for CORS-safe remote servers.
      final existingCors = (el['crossOrigin'] as JSString?)?.toDart ?? '';
      if (existingCors.isEmpty) {
        el['crossOrigin'] = 'anonymous'.toJS;
      }

      final ctxCtor = (globalContext['AudioContext'] ??
          globalContext['webkitAudioContext']) as JSFunction?;
      if (ctxCtor == null) {
        _attachFailed = true;
        _failedElement = el;
        return;
      }
      final ctx = ctxCtor.callAsConstructor<JSObject>();
      createdCtx = ctx;
      final analyser = ctx.callMethod<JSObject?>('createAnalyser'.toJS);
      final source = ctx.callMethod<JSObject?>(
        'createMediaElementSource'.toJS,
        el,
      );
      final destination = ctx['destination'] as JSObject?;
      if (analyser == null || source == null || destination == null) {
        try {
          ctx.callMethod<JSAny?>('close'.toJS);
        } catch (_) {}
        _attachFailed = true;
        _failedElement = el;
        return;
      }

      analyser['fftSize'] = _fftSize.toJS;
      analyser['smoothingTimeConstant'] = _smoothingTimeConstant.toJS;
      analyser['minDecibels'] = _minDecibels.toJS;
      analyser['maxDecibels'] = _maxDecibels.toJS;

      // Build DSP graph:
      // source -> preampGain -> 10x peaking BiquadFilterNode -> monoNode
      // -> StereoPannerNode (optional) -> analyser -> destination
      JSObject tail = source;
      final preampGain = ctx.callMethod<JSObject?>('createGain'.toJS);
      if (preampGain != null) {
        tail.callMethod<JSAny?>('connect'.toJS, preampGain);
        tail = preampGain;
      }

      final eqFilters = <JSObject>[];
      for (var i = 0; i < kEqualizerBandCount; i++) {
        final filter = ctx.callMethod<JSObject?>('createBiquadFilter'.toJS);
        if (filter == null) break;
        filter['type'] = 'peaking'.toJS;
        _setAudioParam(
          filter,
          'frequency',
          kEqualizerBandFrequenciesHz[i].toDouble(),
        );
        _setAudioParam(filter, 'Q', _peakingFilterQ);
        _setAudioParam(filter, 'gain', 0.0);
        tail.callMethod<JSAny?>('connect'.toJS, filter);
        tail = filter;
        eqFilters.add(filter);
      }

      final monoNode = ctx.callMethod<JSObject?>('createGain'.toJS);
      if (monoNode != null) {
        tail.callMethod<JSAny?>('connect'.toJS, monoNode);
        tail = monoNode;
      }

      JSObject? panner;
      try {
        panner = ctx.callMethod<JSObject?>('createStereoPanner'.toJS);
        if (panner != null) {
          tail.callMethod<JSAny?>('connect'.toJS, panner);
          tail = panner;
        }
      } catch (_) {
        panner = null;
      }

      tail.callMethod<JSAny?>('connect'.toJS, analyser);
      analyser.callMethod<JSAny?>('connect'.toJS, destination);

      el['__kikiteAudioCtx'] = ctx;
      el['__kikitePreampGain'] = preampGain;
      if (eqFilters.length == kEqualizerBandCount) {
        final arrayCtor = globalContext['Array'] as JSFunction?;
        if (arrayCtor != null) {
          final jsArr = arrayCtor.callAsConstructor<JSObject>();
          for (var i = 0; i < eqFilters.length; i++) {
            jsArr[i.toString()] = eqFilters[i];
          }
          el['__kikiteEqFilters'] = jsArr;
        }
      }
      el['__kikiteMonoNode'] = monoNode;
      el['__kikitePanner'] = panner;
      el['__kikiteAnalyser'] = analyser;

      _audioCtx = ctx;
      _preampGain = preampGain;
      _eqFilters = eqFilters;
      _monoNode = monoNode;
      _panner = panner;
      _analyser = analyser;
      _attachedElement = el;
      _failedElement = null;
      _initFreqBuffer(analyser);
      _applyDspParams();
      _resumeContextIfNeeded();
    } catch (e) {
      if (createdCtx != null) {
        try {
          createdCtx.callMethod<JSAny?>('close'.toJS);
        } catch (_) {}
      }
      _attachFailed = true;
      _failedElement = el;
      _logWarn?.call('[web-visualizer] Attach failed (falling back): $e');
    }
  }

  void _initFreqBuffer(JSObject analyser) {
    final binCount =
        (analyser['frequencyBinCount'] as JSNumber?)?.toDartInt ?? (_fftSize ~/ 2);
    final float32Ctor = globalContext['Float32Array'] as JSFunction?;
    if (float32Ctor == null) return;
    _freqBuffer = float32Ctor.callAsConstructor<JSFloat32Array>(binCount.toJS);
  }

  void _resumeContextIfNeeded() {
    final ctx = _audioCtx;
    if (ctx == null) return;
    final state = (ctx['state'] as JSString?)?.toDart ?? '';
    if (state == 'suspended') {
      try {
        ctx.callMethod<JSAny?>('resume'.toJS);
      } catch (_) {
        // Autoplay gesture policy may defer resume until user interaction.
      }
      _installGestureResumeHook();
    } else if (state == 'running') {
      _removeGestureResumeHook();
    }
  }

  void _installGestureResumeHook() {
    if (_disposed || _gestureResumeHooked) return;
    final win = globalContext['window'] as JSObject?;
    if (win == null) return;
    _gestureResumeHooked = true;
    final handler = (JSAny? _) {
      _removeGestureResumeHook();
      final ctx = _audioCtx;
      if (ctx == null || _disposed) return;
      try {
        ctx.callMethod<JSAny?>('resume'.toJS);
      } catch (_) {}
    }.toJS;
    _gestureResumeHandler = handler;
    try {
      win.callMethod<JSAny?>(
        'addEventListener'.toJS,
        'pointerdown'.toJS,
        handler,
      );
      win.callMethod<JSAny?>(
        'addEventListener'.toJS,
        'keydown'.toJS,
        handler,
      );
    } catch (_) {
      _gestureResumeHooked = false;
      _gestureResumeHandler = null;
    }
  }

  void _removeGestureResumeHook() {
    final handler = _gestureResumeHandler;
    _gestureResumeHandler = null;
    _gestureResumeHooked = false;
    if (handler == null) return;
    try {
      final win = globalContext['window'] as JSObject?;
      win?.callMethod<JSAny?>(
        'removeEventListener'.toJS,
        'pointerdown'.toJS,
        handler,
      );
      win?.callMethod<JSAny?>(
        'removeEventListener'.toJS,
        'keydown'.toJS,
        handler,
      );
    } catch (_) {}
  }

  void _poll() {
    if (_disposed || !_enabled || !_playing) {
      _stopTimer();
      return;
    }
    final attached = _attachedElement;
    if (attached != null) {
      final stillActive = _isElementStillActive(attached);
      final latest = _findActiveMediaElement();
      final replacedByPlaying = latest != null &&
          latest != attached &&
          !((latest['paused'] as JSBoolean?)?.toDart ?? true);
      if (!stillActive || replacedByPlaying) {
        detach(closeContext: !stillActive);
      }
    }
    if (!isAttached) {
      _tryAttach();
      if (!isAttached) return;
    }
    _resumeContextIfNeeded();
    final analyser = _analyser;
    final buffer = _freqBuffer;
    final ctx = _audioCtx;
    if (analyser == null || buffer == null || ctx == null) return;

    try {
      analyser.callMethod<JSAny?>('getFloatFrequencyData'.toJS, buffer);
      final floats = buffer.toDart;
      if (floats.isEmpty) return;

      final sampleRate =
          (ctx['sampleRate'] as JSNumber?)?.toDartDouble ?? 44100.0;
      final el = _attachedElement;
      final muted = (el?['muted'] as JSBoolean?)?.toDart ?? false;
      final elementVolume = muted
          ? 0.0
          : ((el?['volume'] as JSNumber?)?.toDartDouble ?? 1.0);

      final bands = computeWebVisualizerBands(
        floats,
        sampleRate: sampleRate,
        elementVolume: elementVolume,
        bandCount: _bandCount,
        minDecibels: _minDecibels,
        maxDecibels: _maxDecibels,
      );
      final outputLatency =
          (ctx['outputLatency'] as JSNumber?)?.toDartDouble ?? 0.0;
      final nowSec = _clock.elapsedMicroseconds / 1000000.0;
      final aligned = _latencyQueue.pushAndPop(
        nowSec: nowSec,
        delaySec: outputLatency,
        bands: bands,
      );
      if (aligned != null) {
        _onBands(aligned);
      }
    } catch (_) {
      // Ignore transient Web Audio read errors.
    }
  }

  void dispose() {
    _disposed = true;
    detach(closeContext: true);
    _stopTimer();
  }
}
