import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/visualizer_config.dart';

/// Audio-reactive spectrum visualizer bound to [PlaybackController.visualizerBandsStream]
/// and driven by the user's persisted visualizer settings (or an explicit
/// [configOverride] for modular workspace tiles).
class AmbientVisualizerBar extends ConsumerStatefulWidget {
  const AmbientVisualizerBar({
    super.key,
    required this.accentColor,
    this.secondaryColor,
    this.baselineColor,
    this.height = 26,
    this.barCountOverride,
    this.configOverride,
    this.fillAvailableHeight = false,
  });

  final Color accentColor;
  final Color? secondaryColor;
  final Color? baselineColor;
  final double height;
  final int? barCountOverride;
  final VisualizerConfig? configOverride;
  final bool fillAvailableHeight;

  @override
  ConsumerState<AmbientVisualizerBar> createState() =>
      _AmbientVisualizerBarState();
}

class _AmbientVisualizerBarState extends ConsumerState<AmbientVisualizerBar>
    with SingleTickerProviderStateMixin {
  static const double _peakHoldDurationSec = 0.16;

  late final AnimationController _controller;
  final Stopwatch _frameClock = Stopwatch();
  int _lastTickUs = 0;

  late List<double> _displayBands;
  late List<double> _targetBands;
  late List<double> _peakBands;
  late List<double> _peakHoldTimers;
  late List<double> _peakVelocities;
  List<double> _lastIncomingBands = const <double>[];

  PlaybackController? _boundController;
  StreamSubscription<List<double>>? _visualizerSub;
  bool _acquiredVisualizer = false;
  bool _disableAnimations = false;
  bool _playing = false;

  int _barCount = kDefaultVisualizerBarCount;
  double _sensitivity = kDefaultVisualizerSensitivity;
  double _smoothing = kDefaultVisualizerSmoothing;
  double _barGap = kDefaultVisualizerBarGap;
  String _style = kDefaultVisualizerStyle;
  bool _peakHold = kDefaultVisualizerPeakHold;
  String _colorMode = kDefaultVisualizerColorMode;
  bool _reflection = kDefaultVisualizerReflection;

  VisualizerConfig _resolveConfig() {
    final override = widget.configOverride;
    if (override != null) {
      final norm = override.normalized();
      return widget.barCountOverride != null
          ? norm.copyWith(barCount: widget.barCountOverride)
          : norm;
    }
    final settings = ref.read(settingsProvider);
    return VisualizerConfig(
      barCount: clampVisualizerBarCount(
        widget.barCountOverride ?? settings.visualizerBarCount,
      ),
      sensitivity: clampVisualizerSensitivity(settings.visualizerSensitivity),
      smoothing: clampVisualizerSmoothing(settings.visualizerSmoothing),
      barGap: clampVisualizerBarGap(settings.visualizerBarGap),
      style: normalizeVisualizerStyle(settings.visualizerStyle),
      peakHold: settings.visualizerPeakHold,
      colorMode: kDefaultVisualizerColorMode,
      reflection: kDefaultVisualizerReflection,
    );
  }

  @override
  void initState() {
    super.initState();
    final cfg = _resolveConfig();
    _barCount = cfg.barCount;
    _sensitivity = cfg.sensitivity;
    _smoothing = cfg.smoothing;
    _barGap = cfg.barGap;
    _style = cfg.style;
    _peakHold = cfg.peakHold;
    _colorMode = cfg.colorMode;
    _reflection = cfg.reflection;

    _displayBands = List<double>.filled(_barCount, 0.0);
    _targetBands = List<double>.filled(_barCount, 0.0);
    _peakBands = List<double>.filled(_barCount, 0.0);
    _peakHoldTimers = List<double>.filled(_barCount, 0.0);
    _peakVelocities = List<double>.filled(_barCount, 0.0);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addListener(_onFrameTick);
    _bindVisualizer(ref.read(playbackControllerProvider));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _bindVisualizer(ref.read(playbackControllerProvider));
    _syncPlayback(ref.read(playbackProvider).playing);
  }

  @override
  void didUpdateWidget(covariant AmbientVisualizerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.barCountOverride != widget.barCountOverride ||
        oldWidget.configOverride != widget.configOverride) {
      final cfg = _resolveConfig();
      final sensitivityChanged = _sensitivity != cfg.sensitivity;
      _sensitivity = cfg.sensitivity;
      _smoothing = cfg.smoothing;
      _barGap = cfg.barGap;
      _style = cfg.style;
      _peakHold = cfg.peakHold;
      _colorMode = cfg.colorMode;
      _reflection = cfg.reflection;
      if (cfg.barCount != _barCount) {
        _resizeBands(cfg.barCount);
      } else if (sensitivityChanged &&
          _lastIncomingBands.isNotEmpty &&
          _playing) {
        resampleVisualizerBandsCosine(
          _lastIncomingBands,
          _targetBands,
          sensitivity: _sensitivity,
        );
      }
    }
    _bindVisualizer(ref.read(playbackControllerProvider));
  }

  void _resizeBands(int nextCount) {
    if (nextCount == _barCount &&
        _displayBands.length == nextCount &&
        _targetBands.length == nextCount &&
        _peakBands.length == nextCount &&
        _peakHoldTimers.length == nextCount &&
        _peakVelocities.length == nextCount) {
      return;
    }
    final nextDisplay = List<double>.filled(nextCount, 0.0);
    final nextTarget = List<double>.filled(nextCount, 0.0);
    final nextPeak = List<double>.filled(nextCount, 0.0);
    final nextHoldTimers = List<double>.filled(nextCount, 0.0);
    final nextVelocities = List<double>.filled(nextCount, 0.0);

    if (_displayBands.isNotEmpty) {
      resampleVisualizerBandsCosine(_displayBands, nextDisplay);
    }
    if (_peakBands.isNotEmpty && _peakHold) {
      resampleVisualizerBandsCosine(_peakBands, nextPeak);
    }
    if (_lastIncomingBands.isNotEmpty && _playing) {
      resampleVisualizerBandsCosine(
        _lastIncomingBands,
        nextTarget,
        sensitivity: _sensitivity,
      );
    } else if (_targetBands.isNotEmpty) {
      resampleVisualizerBandsCosine(_targetBands, nextTarget);
    }

    _barCount = nextCount;
    _displayBands = nextDisplay;
    _targetBands = nextTarget;
    _peakBands = nextPeak;
    _peakHoldTimers = nextHoldTimers;
    _peakVelocities = nextVelocities;
  }

  void _resetPeakPhysics() {
    for (var i = 0; i < _peakBands.length; i++) {
      _peakBands[i] = 0.0;
      _peakHoldTimers[i] = 0.0;
      _peakVelocities[i] = 0.0;
    }
  }

  void _bindVisualizer(PlaybackController ctrl) {
    if (identical(_boundController, ctrl)) {
      if (ctrl.supportsRealVisualizer && !_acquiredVisualizer) {
        _acquiredVisualizer = true;
        unawaited(
          ctrl.acquireVisualizer().then((_) {
            if (mounted && !ctrl.supportsRealVisualizer) {
              setState(() {});
            }
          }),
        );
        _visualizerSub = ctrl.visualizerBandsStream.listen(_onVisualizerBands);
      } else if (!ctrl.supportsRealVisualizer && _acquiredVisualizer) {
        _unbindVisualizer();
      }
      return;
    }
    _unbindVisualizer();
    _boundController = ctrl;
    if (!ctrl.supportsRealVisualizer) return;

    _acquiredVisualizer = true;
    unawaited(
      ctrl.acquireVisualizer().then((_) {
        if (mounted && !ctrl.supportsRealVisualizer) {
          setState(() {});
        }
      }),
    );
    _visualizerSub = ctrl.visualizerBandsStream.listen(_onVisualizerBands);
  }

  void _unbindVisualizer() {
    final hadAcquired = _acquiredVisualizer;
    _acquiredVisualizer = false;
    unawaited(_visualizerSub?.cancel());
    _visualizerSub = null;
    final ctrl = _boundController;
    _boundController = null;
    if (ctrl != null && hadAcquired) {
      unawaited(ctrl.releaseVisualizer());
    }
  }

  void _onVisualizerBands(List<double> incoming) {
    if (!mounted) return;
    if (!_useRealVisualizer) {
      setState(() {});
      return;
    }
    _lastIncomingBands = incoming;
    resampleVisualizerBandsCosine(
      incoming,
      _targetBands,
      sensitivity: _sensitivity,
    );
    if (_playing && !_disableAnimations && !_controller.isAnimating) {
      _startFrameClock();
      unawaited(_controller.repeat());
    }
  }

  void _startFrameClock() {
    _frameClock
      ..reset()
      ..start();
    _lastTickUs = 0;
  }

  void _stopFrameClock() {
    _frameClock.stop();
    _lastTickUs = 0;
  }

  bool get _useRealVisualizer => _boundController?.supportsRealVisualizer == true;

  void _onFrameTick() {
    if (!_useRealVisualizer) return;
    final nowUs = _frameClock.elapsedMicroseconds;
    final dtSec = _lastTickUs == 0
        ? (1.0 / 60.0)
        : ((nowUs - _lastTickUs) / 1000000.0).clamp(0.0005, 0.1);
    _lastTickUs = nowUs;

    final rates = visualizerRatesForSmoothing(_smoothing);
    final attackAlpha = 1.0 - math.exp(-rates.attackRate * dtSec);
    final decayAlpha = 1.0 - math.exp(-rates.decayRate * dtSec);
    // Gravity acceleration (normalized height units / s^2) tuned to match
    // audioMotion-analyzer's crisp crest hold + accelerating falloff.
    final gravity = 2.8 - 1.3 * clampVisualizerSmoothing(_smoothing);

    var anyActive = false;
    final active = _playing && !_disableAnimations;
    final count = _displayBands.length;
    for (var i = 0; i < count; i++) {
      final target = active ? _targetBands[i] : 0.0;
      final current = _displayBands[i];
      var next = target > current
          ? current + (target - current) * attackAlpha
          : current + (target - current) * decayAlpha;
      if (next < 0.004) next = 0.0;
      _displayBands[i] = next;
      if (next > 0.0) anyActive = true;

      if (_peakHold) {
        var peak = _peakBands[i];
        if (next >= peak) {
          peak = next;
          _peakHoldTimers[i] = _peakHoldDurationSec;
          _peakVelocities[i] = 0.0;
        } else if (_peakHoldTimers[i] > 0.0) {
          _peakHoldTimers[i] = math.max(0.0, _peakHoldTimers[i] - dtSec);
        } else {
          final v = _peakVelocities[i] + gravity * dtSec;
          _peakVelocities[i] = v;
          peak -= v * dtSec;
          if (peak <= next) {
            peak = next;
            _peakVelocities[i] = 0.0;
          }
        }
        if (peak < 0.004) {
          peak = 0.0;
          _peakHoldTimers[i] = 0.0;
          _peakVelocities[i] = 0.0;
        }
        _peakBands[i] = peak;
        if (peak > 0.0) anyActive = true;
      } else if (_peakBands[i] != 0.0 ||
          _peakHoldTimers[i] != 0.0 ||
          _peakVelocities[i] != 0.0) {
        _peakBands[i] = 0.0;
        _peakHoldTimers[i] = 0.0;
        _peakVelocities[i] = 0.0;
      }
    }
    if (!active && !anyActive && _controller.isAnimating) {
      _resetPeakPhysics();
      _stopFrameClock();
      _controller.stop();
    }
  }

  void _syncPlayback(bool playing) {
    _playing = playing;
    if (!playing && _useRealVisualizer) {
      for (var i = 0; i < _targetBands.length; i++) {
        _targetBands[i] = 0.0;
      }
    }
    if (_disableAnimations) {
      if (_controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
      for (var i = 0; i < _displayBands.length; i++) {
        _displayBands[i] = 0.0;
      }
      _resetPeakPhysics();
      return;
    }
    if (playing) {
      if (!_controller.isAnimating) {
        _startFrameClock();
        unawaited(_controller.repeat());
      }
    } else if (!_useRealVisualizer) {
      if (_controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
    } else {
      final hasResidual =
          _displayBands.any((v) => v > 0.0) ||
          (_peakHold && _peakBands.any((v) => v > 0.0));
      if (!hasResidual && _controller.isAnimating) {
        _resetPeakPhysics();
        _stopFrameClock();
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _unbindVisualizer();
    _controller.removeListener(_onFrameTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    ref.watch(activeServerProvider.select((s) => s?.isOnzoku));

    final VisualizerConfig effectiveConfig;
    if (widget.configOverride != null) {
      final norm = widget.configOverride!.normalized();
      effectiveConfig = widget.barCountOverride != null
          ? norm.copyWith(barCount: widget.barCountOverride)
          : norm;
    } else {
      final vizConfig = ref.watch(
        settingsProvider.select(
          (s) => (
            barCount: s.visualizerBarCount,
            sensitivity: s.visualizerSensitivity,
            smoothing: s.visualizerSmoothing,
            barGap: s.visualizerBarGap,
            style: s.visualizerStyle,
            peakHold: s.visualizerPeakHold,
          ),
        ),
      );
      effectiveConfig = VisualizerConfig(
        barCount: clampVisualizerBarCount(
          widget.barCountOverride ?? vizConfig.barCount,
        ),
        sensitivity: clampVisualizerSensitivity(vizConfig.sensitivity),
        smoothing: clampVisualizerSmoothing(vizConfig.smoothing),
        barGap: clampVisualizerBarGap(vizConfig.barGap),
        style: normalizeVisualizerStyle(vizConfig.style),
        peakHold: vizConfig.peakHold,
        colorMode: kDefaultVisualizerColorMode,
        reflection: kDefaultVisualizerReflection,
      );
    }

    final sensitivityChanged = _sensitivity != effectiveConfig.sensitivity;
    _sensitivity = effectiveConfig.sensitivity;
    _smoothing = effectiveConfig.smoothing;
    _barGap = effectiveConfig.barGap;
    _style = effectiveConfig.style;
    _peakHold = effectiveConfig.peakHold;
    _colorMode = effectiveConfig.colorMode;
    _reflection = effectiveConfig.reflection;

    if (effectiveConfig.barCount != _barCount) {
      _resizeBands(effectiveConfig.barCount);
    } else if (sensitivityChanged && _lastIncomingBands.isNotEmpty && playing) {
      resampleVisualizerBandsCosine(
        _lastIncomingBands,
        _targetBands,
        sensitivity: _sensitivity,
      );
    }

    final ctrl = ref.read(playbackControllerProvider);
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _bindVisualizer(ctrl);
    _syncPlayback(playing);

    if (!_useRealVisualizer) {
      if (_controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
      return const SizedBox.shrink();
    }

    final paintWidget = CustomPaint(
      painter: AmbientVisualizerPainter(
        animation: _controller,
        accentColor: widget.accentColor,
        secondaryColor: widget.secondaryColor,
        baselineColor: widget.baselineColor,
        barCount: _barCount,
        realBands: _displayBands,
        peakBands: _peakHold ? _peakBands : null,
        barGap: _barGap,
        style: _style,
        peakHold: _peakHold,
        colorMode: _colorMode,
        reflection: _reflection,
      ),
    );

    return RepaintBoundary(
      child: widget.fillAvailableHeight
          ? SizedBox.expand(child: paintWidget)
          : SizedBox(
              height: widget.height,
              width: double.infinity,
              child: paintWidget,
            ),
    );
  }
}

/// Renders full-bleed `audioMotion-analyzer`-inspired spectrum visualizations
/// in `'bars'`, `'area'`, `'led'`, `'mirrored'`, or `'line'` style with
/// `'accent'`, `'spectrum'`, or `'heat'` color modes, optional reflections,
/// and gravity peak-hold caps, scaling cleanly from 12 up to 1024 bars.
class AmbientVisualizerPainter extends CustomPainter {
  AmbientVisualizerPainter({
    this.animation,
    required this.accentColor,
    this.secondaryColor,
    this.baselineColor,
    required this.barCount,
    required this.realBands,
    this.peakBands,
    this.barGap = kDefaultVisualizerBarGap,
    this.style = kDefaultVisualizerStyle,
    this.peakHold = false,
    this.colorMode = kDefaultVisualizerColorMode,
    this.reflection = kDefaultVisualizerReflection,
  }) : super(repaint: animation);

  final Listenable? animation;
  final Color accentColor;
  final Color? secondaryColor;
  final Color? baselineColor;
  final int barCount;
  final List<double> realBands;
  final List<double>? peakBands;
  final double barGap;
  final String style;
  final bool peakHold;
  final String colorMode;
  final bool reflection;

  static const List<Color> _spectrumStops = <Color>[
    Color(0xFFD946EF), // violet/magenta
    Color(0xFF06B6D4), // cyan
    Color(0xFF10B981), // emerald
    Color(0xFFF59E0B), // amber
    Color(0xFFFB7185), // coral
  ];

  static const List<Color> _heatColors = <Color>[
    Color(0xFF059669), // deep emerald/teal
    Color(0xFF84CC16), // electric lime
    Color(0xFFF59E0B), // amber
    Color(0xFFEF4444), // hot coral/red
  ];

  static const List<double> _heatStops = <double>[0.0, 0.45, 0.74, 1.0];

  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _reflexPaint = Paint()..style = PaintingStyle.fill;
  final Paint _peakPaint = Paint()..style = PaintingStyle.fill;
  final Paint _glowPaint = Paint()..style = PaintingStyle.fill;
  final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Color get _effectiveSecondary => secondaryColor ?? accentColor;

  Color get _luminousTip =>
      Color.lerp(accentColor, Colors.white, 0.38) ?? accentColor;

  /// Samples the `'spectrum'` prism across `xNorm` (`0.0..1.0`).
  Color _spectrumColorAt(double xNorm, {double boost = 0.0}) {
    final t = xNorm.clamp(0.0, 1.0) * (_spectrumStops.length - 1);
    final idx = t.floor().clamp(0, _spectrumStops.length - 2);
    final frac = t - idx;
    final base = Color.lerp(_spectrumStops[idx], _spectrumStops[idx + 1], frac)!;
    if (boost <= 0.0) return base;
    return Color.lerp(base, Colors.white, (boost * 0.32).clamp(0.0, 0.38))!;
  }

  /// Samples the `'heat'` gradient at normalized vertical height `yNorm` (`0..1`).
  Color _heatColorAt(double yNorm) {
    final t = yNorm.clamp(0.0, 1.0);
    for (var i = 0; i < _heatStops.length - 1; i++) {
      final a = _heatStops[i];
      final b = _heatStops[i + 1];
      if (t <= b) {
        final local = ((t - a) / math.max(0.0001, b - a)).clamp(0.0, 1.0);
        return Color.lerp(_heatColors[i], _heatColors[i + 1], local)!;
      }
    }
    return _heatColors.last;
  }

  /// Resolves a luminous color at `(xNorm, yNorm)` for caps, LED bricks, and glows.
  Color _colorAt(double xNorm, double yNorm, {double alpha = 1.0}) {
    final mode = normalizeVisualizerColorMode(colorMode);
    final Color c;
    switch (mode) {
      case kVisualizerColorModeSpectrum:
        c = _spectrumColorAt(xNorm, boost: yNorm);
      case kVisualizerColorModeHeat:
        c = _heatColorAt(yNorm);
      case kVisualizerColorModeAccent:
      default:
        final y = yNorm.clamp(0.0, 1.0);
        if (y < 0.55) {
          c = Color.lerp(_effectiveSecondary, accentColor, y / 0.55)!;
        } else {
          c = Color.lerp(accentColor, _luminousTip, (y - 0.55) / 0.45)!;
        }
    }
    return c.withValues(alpha: alpha.clamp(0.0, 1.0));
  }

  /// Builds a main-region shader spanning `topY..bottomY` across `0..width`.
  ui.Shader _buildMainShader({
    required double width,
    required double topY,
    required double bottomY,
    double alphaScale = 1.0,
  }) {
    final mode = normalizeVisualizerColorMode(colorMode);
    switch (mode) {
      case kVisualizerColorModeSpectrum:
        return ui.Gradient.linear(
          Offset(0, topY),
          Offset(width, topY),
          _spectrumStops
              .map((c) => c.withValues(alpha: (0.94 * alphaScale).clamp(0.0, 1.0)))
              .toList(growable: false),
          const <double>[0.0, 0.25, 0.50, 0.75, 1.0],
        );
      case kVisualizerColorModeHeat:
        return ui.Gradient.linear(
          Offset(0, bottomY),
          Offset(0, topY),
          _heatColors
              .map((c) => c.withValues(alpha: (0.94 * alphaScale).clamp(0.0, 1.0)))
              .toList(growable: false),
          _heatStops,
        );
      case kVisualizerColorModeAccent:
      default:
        return ui.Gradient.linear(
          Offset(0, bottomY),
          Offset(0, topY),
          <Color>[
            _effectiveSecondary.withValues(
              alpha: (0.35 * alphaScale).clamp(0.0, 1.0),
            ),
            accentColor.withValues(alpha: (0.88 * alphaScale).clamp(0.0, 1.0)),
            _luminousTip.withValues(alpha: (0.98 * alphaScale).clamp(0.0, 1.0)),
          ],
          const <double>[0.0, 0.58, 1.0],
        );
    }
  }

  /// Builds a reflection-region shader fading downward from `baselineY` to
  /// `bottomY` (max 0.28 alpha at the baseline -> 0.0 at bottom).
  ui.Shader _buildReflectionShader({
    required double width,
    required double baselineY,
    required double bottomY,
    double peakAlpha = 0.28,
  }) {
    final mode = normalizeVisualizerColorMode(colorMode);
    final topColor = switch (mode) {
      kVisualizerColorModeHeat => _heatColors.first,
      kVisualizerColorModeSpectrum => _spectrumStops[1],
      _ => accentColor,
    };
    final midColor = switch (mode) {
      kVisualizerColorModeHeat => _heatColors[1],
      kVisualizerColorModeSpectrum => _spectrumStops[2],
      _ => _effectiveSecondary,
    };
    return ui.Gradient.linear(
      Offset(0, baselineY),
      Offset(0, bottomY),
      <Color>[
        topColor.withValues(alpha: peakAlpha),
        midColor.withValues(alpha: peakAlpha * 0.42),
        midColor.withValues(alpha: 0.0),
      ],
      const <double>[0.0, 0.48, 1.0],
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || barCount <= 0) return;
    if (realBands.length != barCount) return;

    final resolvedStyle = normalizeVisualizerStyle(style);
    final drawPeaks =
        peakHold && peakBands != null && peakBands!.length == barCount;
    final showReflection =
        reflection &&
        resolvedStyle != kVisualizerStyleMirrored &&
        resolvedStyle != kVisualizerStyleRadial &&
        resolvedStyle != kVisualizerStyleWaveform &&
        size.height >= 16.0;

    final mainH = showReflection ? size.height * 0.76 : size.height;
    final reflexH = showReflection ? (size.height - mainH) : 0.0;
    final baselineY =
        (resolvedStyle == kVisualizerStyleMirrored ||
            resolvedStyle == kVisualizerStyleWaveform)
        ? size.height * 0.5
        : mainH;

    switch (resolvedStyle) {
      case kVisualizerStyleArea:
        _paintArea(
          canvas,
          size,
          mainH: mainH,
          reflexH: reflexH,
          showReflection: showReflection,
          drawPeaks: drawPeaks,
        );
      case kVisualizerStyleLed:
        _paintLed(
          canvas,
          size,
          mainH: mainH,
          reflexH: reflexH,
          showReflection: showReflection,
          drawPeaks: drawPeaks,
        );
      case kVisualizerStyleMirrored:
        _paintMirrored(canvas, size, drawPeaks: drawPeaks);
      case kVisualizerStyleLine:
        _paintLine(
          canvas,
          size,
          mainH: mainH,
          reflexH: reflexH,
          showReflection: showReflection,
          drawPeaks: drawPeaks,
        );
      case kVisualizerStyleRadial:
        _paintRadial(canvas, size, drawPeaks: drawPeaks);
      case kVisualizerStyleWaveform:
        _paintWaveform(canvas, size, drawPeaks: drawPeaks);
      case kVisualizerStyleBars:
      default:
        _paintBars(
          canvas,
          size,
          mainH: mainH,
          reflexH: reflexH,
          showReflection: showReflection,
          drawPeaks: drawPeaks,
        );
    }

    if (baselineColor != null && resolvedStyle != kVisualizerStyleRadial) {
      final basePaint = Paint()
        ..color = baselineColor!
        ..strokeWidth = 1.0;
      final lineY =
          (resolvedStyle == kVisualizerStyleMirrored ||
              resolvedStyle == kVisualizerStyleWaveform)
          ? baselineY
          : math.min(size.height - 0.5, baselineY);
      canvas.drawLine(Offset(0, lineY), Offset(size.width, lineY), basePaint);
    }
  }

  ({double barWidth, double effectiveGap}) _computeFullBleedBarMetrics(
    double width,
  ) {
    final requestedGap = clampVisualizerBarGap(barGap);
    final effectiveGap = barCount > 1
        ? (requestedGap == 0.0
              ? 0.0
              : math.min(requestedGap, math.max(0.0, (width / barCount) - 1.0)))
        : 0.0;
    final totalGaps = effectiveGap * (barCount - 1);
    final barWidth = math.max(0.0, (width - totalGaps) / barCount);
    return (barWidth: barWidth, effectiveGap: effectiveGap);
  }

  void _paintBars(
    Canvas canvas,
    Size size, {
    required double mainH,
    required double reflexH,
    required bool showReflection,
    required bool drawPeaks,
  }) {
    final metrics = _computeFullBleedBarMetrics(size.width);
    final barWidth = metrics.barWidth;
    final effectiveGap = metrics.effectiveGap;
    final seamlessSubpixel = effectiveGap == 0.0 && barWidth < 2.0;

    final headroom = math.min(2.0, mainH * 0.06);
    final minBarH = math.min(2.0, mainH * 0.08);
    final usableH = math.max(0.0, mainH - headroom - minBarH);
    final capH = math.min(2.5, math.max(1.4, mainH * 0.035));
    final topRadius = barWidth >= 2.0
        ? Radius.circular(math.min(barWidth * 0.36, 4.0))
        : Radius.zero;
    final useRRect = topRadius != Radius.zero;
    final denom = math.max(1, barCount - 1);
    final isSpectrum =
        normalizeVisualizerColorMode(colorMode) == kVisualizerColorModeSpectrum;

    _fillPaint.shader = _buildMainShader(
      width: size.width,
      topY: headroom,
      bottomY: mainH,
    );
    if (showReflection) {
      _reflexPaint.shader = _buildReflectionShader(
        width: size.width,
        baselineY: mainH,
        bottomY: size.height,
        peakAlpha: 0.28,
      );
    }

    for (var i = 0; i < barCount; i++) {
      final level = realBands[i].clamp(0.0, 1.0);
      final left = seamlessSubpixel
          ? (i * size.width) / barCount
          : i * (barWidth + effectiveGap);
      final right = seamlessSubpixel
          ? ((i + 1) * size.width) / barCount
          : (i == barCount - 1
                ? size.width
                : math.min(size.width, left + barWidth));
      final drawW = math.max(0.0, right - left);
      if (drawW <= 0.0) continue;

      final barHeight = minBarH + usableH * level;
      final top = mainH - barHeight;
      final xNorm = i / denom;

      // Soft glow behind high peaks (lightweight, skipped at extreme bar counts).
      if (level > 0.62 && barCount <= 128 && drawW >= 2.5) {
        final glowAlpha = ((level - 0.62) / 0.38) * 0.20;
        _glowPaint.color = _colorAt(xNorm, level, alpha: glowAlpha);
        final pad = math.min(drawW * 0.35, 3.0);
        final glowRect = Rect.fromLTWH(
          math.max(0.0, left - pad),
          math.max(0.0, top - 2.0),
          math.min(size.width - math.max(0.0, left - pad), drawW + pad * 2),
          math.min(barHeight * 0.55 + 2.0, mainH - math.max(0.0, top - 2.0)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(glowRect, Radius.circular(pad + 2.0)),
          _glowPaint,
        );
      }

      if (isSpectrum) {
        _fillPaint.shader = null;
        _fillPaint.color = _spectrumColorAt(
          xNorm,
          boost: level,
        ).withValues(alpha: (0.45 + level * 0.52).clamp(0.45, 0.97));
      }

      final rect = Rect.fromLTWH(left, top, drawW, barHeight);
      if (useRRect) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(rect, topLeft: topRadius, topRight: topRadius),
          _fillPaint,
        );
      } else {
        canvas.drawRect(rect, _fillPaint);
      }

      if (showReflection && level > 0.01) {
        final rH = math.min(reflexH, reflexH * level * 0.95);
        if (rH > 0.5) {
          final rRect = Rect.fromLTWH(left, mainH, drawW, rH);
          if (isSpectrum) {
            _reflexPaint.shader = ui.Gradient.linear(
              Offset(left, mainH),
              Offset(left, mainH + reflexH),
              <Color>[
                _spectrumColorAt(xNorm).withValues(alpha: 0.28),
                _spectrumColorAt(xNorm).withValues(alpha: 0.0),
              ],
            );
          }
          canvas.drawRect(rRect, _reflexPaint);
        }
      }

      if (drawPeaks) {
        final peakLevel = peakBands![i].clamp(0.0, 1.0);
        if (peakLevel > 0.015) {
          final peakBarH = minBarH + usableH * peakLevel;
          final capY = (mainH - peakBarH)
              .clamp(0.0, math.max(0.0, mainH - capH))
              .toDouble();
          final capColor = Color.lerp(
            _colorAt(xNorm, peakLevel),
            Colors.white,
            0.42,
          )!;
          if (barCount <= 128 && drawW >= 2.0) {
            _glowPaint.color = capColor.withValues(alpha: 0.28);
            canvas.drawRect(
              Rect.fromLTWH(left, math.max(0.0, capY - 1.5), drawW, capH + 3.0),
              _glowPaint,
            );
          }
          _peakPaint.color = capColor.withValues(alpha: 0.96);
          canvas.drawRect(Rect.fromLTWH(left, capY, drawW, capH), _peakPaint);
        }
      }
    }

    _fillPaint.shader = null;
    _reflexPaint.shader = null;
  }

  void _paintLed(
    Canvas canvas,
    Size size, {
    required double mainH,
    required double reflexH,
    required bool showReflection,
    required bool drawPeaks,
  }) {
    final metrics = _computeFullBleedBarMetrics(size.width);
    final barWidth = metrics.barWidth;
    final effectiveGap = metrics.effectiveGap;
    final headroom = math.min(2.0, mainH * 0.06);
    final usableH = math.max(1.0, mainH - headroom);

    const ledGap = 2.0;
    final ledH = (usableH / 16.0).clamp(2.2, 6.0);
    final step = ledH + ledGap;
    final totalRows = math.max(1, (usableH / step).floor());
    final denom = math.max(1, barCount - 1);
    final useRadius = barWidth >= 3.0;
    const brickRadius = Radius.circular(1.0);

    for (var i = 0; i < barCount; i++) {
      final level = realBands[i].clamp(0.0, 1.0);
      final left = i * (barWidth + effectiveGap);
      final right = i == barCount - 1
          ? size.width
          : math.min(size.width, left + barWidth);
      final drawW = math.max(0.0, right - left);
      if (drawW <= 0.0) continue;

      final xNorm = i / denom;
      final litRows = level <= 0.005
          ? 0
          : math.max(1, (level * totalRows).round().clamp(1, totalRows));

      for (var r = 0; r < litRows; r++) {
        final yNorm = totalRows <= 1 ? 1.0 : r / (totalRows - 1);
        final bottom = mainH - r * step;
        final top = math.max(headroom, bottom - ledH);
        final h = bottom - top;
        if (h <= 0.5) continue;

        _fillPaint.color = _colorAt(
          xNorm,
          yNorm,
          alpha: (0.72 + yNorm * 0.26).clamp(0.72, 0.98),
        );
        final rect = Rect.fromLTWH(left, top, drawW, h);
        if (useRadius) {
          canvas.drawRRect(RRect.fromRectAndRadius(rect, brickRadius), _fillPaint);
        } else {
          canvas.drawRect(rect, _fillPaint);
        }
      }

      if (showReflection && litRows > 0 && reflexH >= ledH) {
        final maxReflexRows = math.min(litRows, math.max(1, (reflexH / step).floor()));
        for (var r = 0; r < maxReflexRows; r++) {
          final fade = 1.0 - (r / math.max(1, maxReflexRows));
          final top = mainH + ledGap * 0.5 + r * step;
          if (top + ledH > size.height) break;
          _reflexPaint.color = _colorAt(
            xNorm,
            (r / math.max(1, totalRows - 1)).clamp(0.0, 1.0),
            alpha: 0.26 * fade,
          );
          canvas.drawRect(Rect.fromLTWH(left, top, drawW, ledH), _reflexPaint);
        }
      }

      if (drawPeaks) {
        final peakLevel = peakBands![i].clamp(0.0, 1.0);
        if (peakLevel > 0.015) {
          final peakRow = ((peakLevel * totalRows).ceil() - 1).clamp(
            0,
            totalRows - 1,
          );
          final yNorm = totalRows <= 1 ? 1.0 : peakRow / (totalRows - 1);
          final bottom = mainH - peakRow * step;
          final top = math.max(0.0, bottom - ledH);
          final capColor = Color.lerp(
            _colorAt(xNorm, yNorm),
            Colors.white,
            0.45,
          )!;
          if (barCount <= 128 && drawW >= 2.0) {
            _glowPaint.color = capColor.withValues(alpha: 0.28);
            canvas.drawRect(
              Rect.fromLTWH(left, math.max(0.0, top - 1.0), drawW, ledH + 2.0),
              _glowPaint,
            );
          }
          _peakPaint.color = capColor.withValues(alpha: 0.96);
          canvas.drawRect(Rect.fromLTWH(left, top, drawW, ledH), _peakPaint);
        }
      }
    }
  }

  void _paintMirrored(
    Canvas canvas,
    Size size, {
    required bool drawPeaks,
  }) {
    final metrics = _computeFullBleedBarMetrics(size.width);
    final barWidth = metrics.barWidth;
    final effectiveGap = metrics.effectiveGap;
    final seamlessSubpixel = effectiveGap == 0.0 && barWidth < 2.0;

    final centerY = size.height * 0.5;
    final halfH = centerY;
    final headroom = math.min(2.0, halfH * 0.08);
    final minHalfH = math.min(1.5, halfH * 0.08);
    final usableHalfH = math.max(0.0, halfH - headroom - minHalfH);
    final capH = math.min(2.2, math.max(1.25, size.height * 0.03));
    final tipRadius = barWidth >= 2.0
        ? Radius.circular(math.min(barWidth * 0.36, 4.0))
        : Radius.zero;
    final useRRect = tipRadius != Radius.zero;
    final denom = math.max(1, barCount - 1);
    final isSpectrum =
        normalizeVisualizerColorMode(colorMode) == kVisualizerColorModeSpectrum;

    final topShader = _buildMainShader(
      width: size.width,
      topY: headroom,
      bottomY: centerY,
    );
    final botShader = _buildMainShader(
      width: size.width,
      topY: size.height - headroom,
      bottomY: centerY,
    );

    // Subtle glowing center spine.
    _glowPaint.color = _colorAt(0.5, 0.7, alpha: 0.22);
    canvas.drawRect(
      Rect.fromLTWH(0, centerY - 1.5, size.width, 3.0),
      _glowPaint,
    );

    for (var i = 0; i < barCount; i++) {
      final level = realBands[i].clamp(0.0, 1.0);
      final left = seamlessSubpixel
          ? (i * size.width) / barCount
          : i * (barWidth + effectiveGap);
      final right = seamlessSubpixel
          ? ((i + 1) * size.width) / barCount
          : (i == barCount - 1
                ? size.width
                : math.min(size.width, left + barWidth));
      final drawW = math.max(0.0, right - left);
      if (drawW <= 0.0) continue;

      final xNorm = i / denom;
      final h = minHalfH + usableHalfH * level;
      final topRect = Rect.fromLTWH(left, centerY - h, drawW, h);
      final botRect = Rect.fromLTWH(left, centerY, drawW, h);

      if (isSpectrum) {
        final c = _spectrumColorAt(
          xNorm,
          boost: level,
        ).withValues(alpha: (0.45 + level * 0.52).clamp(0.45, 0.97));
        _fillPaint
          ..shader = null
          ..color = c;
        if (useRRect) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(left, centerY - h, drawW, h * 2.0),
              tipRadius,
            ),
            _fillPaint,
          );
        } else {
          canvas.drawRect(
            Rect.fromLTWH(left, centerY - h, drawW, h * 2.0),
            _fillPaint,
          );
        }
      } else {
        _fillPaint.shader = topShader;
        if (useRRect) {
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              topRect,
              topLeft: tipRadius,
              topRight: tipRadius,
            ),
            _fillPaint,
          );
        } else {
          canvas.drawRect(topRect, _fillPaint);
        }
        _fillPaint.shader = botShader;
        if (useRRect) {
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              botRect,
              bottomLeft: tipRadius,
              bottomRight: tipRadius,
            ),
            _fillPaint,
          );
        } else {
          canvas.drawRect(botRect, _fillPaint);
        }
      }

      if (drawPeaks) {
        final peakLevel = peakBands![i].clamp(0.0, 1.0);
        if (peakLevel > 0.015) {
          final peakH = minHalfH + usableHalfH * peakLevel;
          final capColor = Color.lerp(
            _colorAt(xNorm, peakLevel),
            Colors.white,
            0.42,
          )!;
          _peakPaint.color = capColor.withValues(alpha: 0.96);
          final topCapY = (centerY - peakH)
              .clamp(0.0, math.max(0.0, centerY - capH))
              .toDouble();
          final botCapY = (centerY + peakH - capH)
              .clamp(centerY, math.max(centerY, size.height - capH))
              .toDouble();
          canvas.drawRect(Rect.fromLTWH(left, topCapY, drawW, capH), _peakPaint);
          canvas.drawRect(Rect.fromLTWH(left, botCapY, drawW, capH), _peakPaint);
        }
      }
    }

    _fillPaint.shader = null;
  }

  /// Builds a smooth quadratic spline path spanning `0.0..width` from [values].
  Path _buildSplinePath(
    List<double> values, {
    required double width,
    required double baselineY,
    required double headroom,
    required double amplitudeH,
    bool downward = false,
  }) {
    final path = Path();
    final n = values.length;
    if (n == 0) return path;

    // Downsample gracefully when barCount > 256 so the spline stays silky & O(256).
    final step = n > 256 ? (n / 256).ceil() : 1;
    final pts = <Offset>[];
    final denom = math.max(1, n - 1);
    for (var i = 0; i < n; i += step) {
      final level = values[i].clamp(0.0, 1.0);
      final x = (i / denom) * width;
      final y = downward
          ? baselineY + amplitudeH * level
          : baselineY - headroom * 0.25 - amplitudeH * level;
      pts.add(Offset(x, y));
    }
    if ((n - 1) % step != 0) {
      final level = values.last.clamp(0.0, 1.0);
      final y = downward
          ? baselineY + amplitudeH * level
          : baselineY - headroom * 0.25 - amplitudeH * level;
      pts.add(Offset(width, y));
    }

    if (pts.length == 1) {
      path.moveTo(0, pts.first.dy);
      path.lineTo(width, pts.first.dy);
      return path;
    }

    path.moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final cur = pts[i];
      final next = pts[i + 1];
      final midX = (cur.dx + next.dx) * 0.5;
      final midY = (cur.dy + next.dy) * 0.5;
      if (i == 0) {
        path.quadraticBezierTo(cur.dx, cur.dy, midX, midY);
      } else {
        path.quadraticBezierTo(cur.dx, cur.dy, midX, midY);
      }
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  void _paintArea(
    Canvas canvas,
    Size size, {
    required double mainH,
    required double reflexH,
    required bool showReflection,
    required bool drawPeaks,
  }) {
    final headroom = math.min(2.0, mainH * 0.06);
    final amplitudeH = math.max(0.0, mainH - headroom - 1.0);

    final curvePath = _buildSplinePath(
      realBands,
      width: size.width,
      baselineY: mainH,
      headroom: headroom,
      amplitudeH: amplitudeH,
    );

    final fillPath = Path.from(curvePath)
      ..lineTo(size.width, mainH)
      ..lineTo(0, mainH)
      ..close();

    _fillPaint.shader = _buildMainShader(
      width: size.width,
      topY: headroom,
      bottomY: mainH,
      alphaScale: 0.56,
    );
    canvas.drawPath(fillPath, _fillPaint);

    // Subtle outer glow stroke + crisp luminous top stroke.
    _strokePaint
      ..shader = _buildMainShader(
        width: size.width,
        topY: headroom,
        bottomY: mainH,
        alphaScale: 0.30,
      )
      ..strokeWidth = 4.5;
    canvas.drawPath(curvePath, _strokePaint);

    _strokePaint
      ..shader = _buildMainShader(
        width: size.width,
        topY: headroom,
        bottomY: mainH,
        alphaScale: 1.0,
      )
      ..strokeWidth = 2.0;
    canvas.drawPath(curvePath, _strokePaint);

    if (showReflection && reflexH > 2.0) {
      final reflexCurve = _buildSplinePath(
        realBands,
        width: size.width,
        baselineY: mainH,
        headroom: 0.0,
        amplitudeH: reflexH * 0.92,
        downward: true,
      );
      final reflexFill = Path.from(reflexCurve)
        ..lineTo(size.width, mainH)
        ..lineTo(0, mainH)
        ..close();
      _reflexPaint.shader = _buildReflectionShader(
        width: size.width,
        baselineY: mainH,
        bottomY: size.height,
        peakAlpha: 0.28,
      );
      canvas.drawPath(reflexFill, _reflexPaint);
    }

    if (drawPeaks) {
      final peakPath = _buildSplinePath(
        peakBands!,
        width: size.width,
        baselineY: mainH,
        headroom: headroom,
        amplitudeH: amplitudeH,
      );
      _strokePaint
        ..shader = null
        ..color = _luminousTip.withValues(alpha: 0.72)
        ..strokeWidth = 1.5;
      canvas.drawPath(peakPath, _strokePaint);
    }

    _fillPaint.shader = null;
    _reflexPaint.shader = null;
    _strokePaint.shader = null;
  }

  void _paintLine(
    Canvas canvas,
    Size size, {
    required double mainH,
    required double reflexH,
    required bool showReflection,
    required bool drawPeaks,
  }) {
    final headroom = math.min(2.5, mainH * 0.08);
    final amplitudeH = math.max(0.0, mainH - headroom - 1.5);

    final curvePath = _buildSplinePath(
      realBands,
      width: size.width,
      baselineY: mainH,
      headroom: headroom,
      amplitudeH: amplitudeH,
    );

    // Soft outer glow stroke.
    _strokePaint
      ..shader = _buildMainShader(
        width: size.width,
        topY: headroom,
        bottomY: mainH,
        alphaScale: 0.26,
      )
      ..strokeWidth = 5.5;
    canvas.drawPath(curvePath, _strokePaint);

    // Crisp luminous core stroke.
    _strokePaint
      ..shader = _buildMainShader(
        width: size.width,
        topY: headroom,
        bottomY: mainH,
        alphaScale: 1.0,
      )
      ..strokeWidth = 2.2;
    canvas.drawPath(curvePath, _strokePaint);

    if (showReflection && reflexH > 2.0) {
      final reflexCurve = _buildSplinePath(
        realBands,
        width: size.width,
        baselineY: mainH,
        headroom: 0.0,
        amplitudeH: reflexH * 0.90,
        downward: true,
      );
      _strokePaint
        ..shader = _buildReflectionShader(
          width: size.width,
          baselineY: mainH,
          bottomY: size.height,
          peakAlpha: 0.28,
        )
        ..strokeWidth = 1.8;
      canvas.drawPath(reflexCurve, _strokePaint);
    }

    if (drawPeaks) {
      final peakPath = _buildSplinePath(
        peakBands!,
        width: size.width,
        baselineY: mainH,
        headroom: headroom,
        amplitudeH: amplitudeH,
      );
      _strokePaint
        ..shader = null
        ..color = _luminousTip.withValues(alpha: 0.68)
        ..strokeWidth = 1.3;
      canvas.drawPath(peakPath, _strokePaint);
    }

    _strokePaint.shader = null;
  }

  void _paintRadial(
    Canvas canvas,
    Size size, {
    required bool drawPeaks,
  }) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final maxR = math.min(size.width, size.height) * 0.5;
    if (maxR <= 6.0) return;

    final innerR = maxR * 0.52;
    final maxBarLen = math.max(2.0, maxR - innerR - 2.0);
    final minBarLen = math.min(2.5, maxBarLen * 0.10);

    // Subtle inner ring guide.
    _strokePaint
      ..shader = null
      ..color = _colorAt(0.5, 0.35, alpha: 0.22)
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, innerR, _strokePaint);

    // Cap spoke count for visual clarity at high barCounts.
    final step = barCount > 128 ? (barCount / 128).ceil() : 1;
    final spokeCount = math.max(1, (barCount / step).ceil());
    final circumference = 2.0 * math.pi * innerR;
    final rawStroke = (circumference / spokeCount) - clampVisualizerBarGap(barGap) * 0.45;
    final strokeW = rawStroke.clamp(1.2, 6.0);
    final denom = math.max(1, spokeCount - 1);

    _strokePaint
      ..shader = null
      ..strokeCap = StrokeCap.round;

    var spokeIdx = 0;
    for (var i = 0; i < barCount; i += step) {
      final level = realBands[i].clamp(0.0, 1.0);
      final angle = -math.pi * 0.5 + (spokeIdx / spokeCount) * 2.0 * math.pi;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final xNorm = spokeIdx / denom;
      final len = minBarLen + (maxBarLen - minBarLen) * level;

      final p0 = Offset(center.dx + cosA * innerR, center.dy + sinA * innerR);
      final p1 = Offset(
        center.dx + cosA * (innerR + len),
        center.dy + sinA * (innerR + len),
      );

      if (level > 0.55 && spokeCount <= 96) {
        _strokePaint
          ..color = _colorAt(xNorm, level, alpha: 0.22 * level)
          ..strokeWidth = strokeW + 3.0;
        canvas.drawLine(p0, p1, _strokePaint);
      }

      _strokePaint
        ..color = _colorAt(
          xNorm,
          level,
          alpha: (0.48 + level * 0.50).clamp(0.48, 0.98),
        )
        ..strokeWidth = strokeW;
      canvas.drawLine(p0, p1, _strokePaint);

      if (drawPeaks) {
        final peakLevel = peakBands![i].clamp(0.0, 1.0);
        if (peakLevel > 0.02) {
          final peakR = innerR + minBarLen + (maxBarLen - minBarLen) * peakLevel + 2.0;
          final capPos = Offset(
            center.dx + cosA * math.min(maxR - 1.0, peakR),
            center.dy + sinA * math.min(maxR - 1.0, peakR),
          );
          _peakPaint.color = Color.lerp(
            _colorAt(xNorm, peakLevel),
            Colors.white,
            0.45,
          )!.withValues(alpha: 0.94);
          canvas.drawCircle(capPos, math.max(1.2, strokeW * 0.42), _peakPaint);
        }
      }

      spokeIdx++;
    }
  }

  void _paintWaveform(
    Canvas canvas,
    Size size, {
    required bool drawPeaks,
  }) {
    final centerY = size.height * 0.5;
    final maxAmp = math.max(2.0, centerY - 4.0);
    final n = realBands.length;
    if (n == 0) return;

    final step = n > 192 ? (n / 192).ceil() : 1;
    final pts = <Offset>[];
    final denom = math.max(1, n - 1);
    var sampleIdx = 0;
    for (var i = 0; i < n; i += step) {
      final level = realBands[i].clamp(0.0, 1.0);
      final x = (i / denom) * size.width;
      // Smooth bipolar oscilloscope envelope modulated by band energy.
      final phase = sampleIdx * 0.85;
      final polarity = math.sin(phase);
      final envelope = math.sin((i / denom) * math.pi).clamp(0.25, 1.0);
      final y = centerY - polarity * level * maxAmp * envelope;
      pts.add(Offset(x, y));
      sampleIdx++;
    }
    if ((n - 1) % step != 0) {
      pts.add(Offset(size.width, centerY));
    }

    if (pts.length < 2) return;

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final cur = pts[i];
      final next = pts[i + 1];
      final midX = (cur.dx + next.dx) * 0.5;
      final midY = (cur.dy + next.dy) * 0.5;
      path.quadraticBezierTo(cur.dx, cur.dy, midX, midY);
    }
    path.lineTo(pts.last.dx, pts.last.dy);

    final shader = _buildMainShader(
      width: size.width,
      topY: 0,
      bottomY: size.height,
      alphaScale: 1.0,
    );

    // Soft ambient glow halo.
    _strokePaint
      ..shader = _buildMainShader(
        width: size.width,
        topY: 0,
        bottomY: size.height,
        alphaScale: 0.24,
      )
      ..strokeWidth = 6.0;
    canvas.drawPath(path, _strokePaint);

    // Crisp luminous oscilloscope trace.
    _strokePaint
      ..shader = shader
      ..strokeWidth = 2.2;
    canvas.drawPath(path, _strokePaint);

    if (drawPeaks && peakBands != null) {
      final upper = _buildSplinePath(
        peakBands!,
        width: size.width,
        baselineY: centerY,
        headroom: 2.0,
        amplitudeH: maxAmp * 0.85,
      );
      final lower = _buildSplinePath(
        peakBands!,
        width: size.width,
        baselineY: centerY,
        headroom: 0.0,
        amplitudeH: maxAmp * 0.85,
        downward: true,
      );
      _strokePaint
        ..shader = null
        ..color = _luminousTip.withValues(alpha: 0.35)
        ..strokeWidth = 1.1;
      canvas.drawPath(upper, _strokePaint);
      canvas.drawPath(lower, _strokePaint);
    }

    _strokePaint.shader = null;
  }

  @override
  bool shouldRepaint(covariant AmbientVisualizerPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.baselineColor != baselineColor ||
      oldDelegate.barCount != barCount ||
      oldDelegate.animation != animation ||
      oldDelegate.realBands != realBands ||
      oldDelegate.peakBands != peakBands ||
      oldDelegate.barGap != barGap ||
      oldDelegate.style != style ||
      oldDelegate.peakHold != peakHold ||
      oldDelegate.colorMode != colorMode ||
      oldDelegate.reflection != reflection;
}
