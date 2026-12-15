import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/visualizer_config.dart';

/// Audio-reactive spectrum visualizer bound to [PlaybackController.visualizerBandsStream]
/// and driven by the user's persisted visualizer settings.
class AmbientVisualizerBar extends ConsumerStatefulWidget {
  const AmbientVisualizerBar({
    super.key,
    required this.accentColor,
    this.secondaryColor,
    this.baselineColor,
    this.height = 26,
    this.barCountOverride,
  });

  final Color accentColor;
  final Color? secondaryColor;
  final Color? baselineColor;
  final double height;
  final int? barCountOverride;

  @override
  ConsumerState<AmbientVisualizerBar> createState() =>
      _AmbientVisualizerBarState();
}

class _AmbientVisualizerBarState extends ConsumerState<AmbientVisualizerBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final Stopwatch _frameClock = Stopwatch();
  int _lastTickUs = 0;

  late List<double> _displayBands;
  late List<double> _targetBands;
  late List<double> _peakBands;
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

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _barCount = clampVisualizerBarCount(
      widget.barCountOverride ?? settings.visualizerBarCount,
    );
    _sensitivity = settings.visualizerSensitivity;
    _smoothing = settings.visualizerSmoothing;
    _barGap = settings.visualizerBarGap;
    _style = settings.visualizerStyle;
    _peakHold = settings.visualizerPeakHold;

    _displayBands = List<double>.filled(_barCount, 0.0);
    _targetBands = List<double>.filled(_barCount, 0.0);
    _peakBands = List<double>.filled(_barCount, 0.0);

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
    if (oldWidget.barCountOverride != widget.barCountOverride) {
      final settings = ref.read(settingsProvider);
      _resizeBands(
        clampVisualizerBarCount(
          widget.barCountOverride ?? settings.visualizerBarCount,
        ),
      );
    }
    _bindVisualizer(ref.read(playbackControllerProvider));
  }

  void _resizeBands(int nextCount) {
    if (nextCount == _barCount &&
        _displayBands.length == nextCount &&
        _targetBands.length == nextCount &&
        _peakBands.length == nextCount) {
      return;
    }
    final nextDisplay = List<double>.filled(nextCount, 0.0);
    final nextTarget = List<double>.filled(nextCount, 0.0);
    final nextPeak = List<double>.filled(nextCount, 0.0);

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
    final peakDrop = rates.peakFallRate * dtSec;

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
        } else {
          peak = math.max(next, peak - peakDrop);
        }
        if (peak < 0.004) peak = 0.0;
        _peakBands[i] = peak;
        if (peak > 0.0) anyActive = true;
      } else if (_peakBands[i] != 0.0) {
        _peakBands[i] = 0.0;
      }
    }
    if (!active && !anyActive && _controller.isAnimating) {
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
        _peakBands[i] = 0.0;
      }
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

    final effectiveBarCount = clampVisualizerBarCount(
      widget.barCountOverride ?? vizConfig.barCount,
    );
    final sensitivityChanged = _sensitivity != vizConfig.sensitivity;
    _sensitivity = vizConfig.sensitivity;
    _smoothing = vizConfig.smoothing;
    _barGap = vizConfig.barGap;
    _style = vizConfig.style;
    _peakHold = vizConfig.peakHold;

    if (effectiveBarCount != _barCount) {
      _resizeBands(effectiveBarCount);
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

    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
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
          ),
        ),
      ),
    );
  }
}

/// Renders spectrum bars in `'bars'` or `'mirrored'` layout with optional
/// peak-hold caps, scaling cleanly from 12 up to 1024 bars without horizontal
/// overflow.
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

  final Paint _paint = Paint()..style = PaintingStyle.fill;
  final Paint _peakPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || barCount <= 0) return;
    if (realBands.length != barCount) return;

    final mirrored = style == kVisualizerStyleMirrored;
    if (baselineColor != null) {
      final baseY = mirrored ? size.height * 0.5 : size.height - 0.5;
      final basePaint = Paint()
        ..color = baselineColor!
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(0, baseY), Offset(size.width, baseY), basePaint);
    }

    final requestedGap = clampVisualizerBarGap(barGap);
    final maxGapForWidth = barCount > 1
        ? ((size.width / barCount) - 1.5).clamp(0.0, requestedGap)
        : 0.0;
    final effectiveGap = requestedGap == 0.0 ? 0.0 : maxGapForWidth;
    final totalGaps = effectiveGap * (barCount - 1);
    final rawBarWidth = (size.width - totalGaps) / barCount;
    final barWidth = math.min(rawBarWidth, 12.0);
    final totalWidth = barWidth * barCount + totalGaps;
    final startX = ((size.width - totalWidth) * 0.5).clamp(0.0, size.width);

    final useRRect = barWidth >= 1.5;
    final radius = useRRect
        ? Radius.circular(math.min(barWidth * 0.5, 4.0))
        : Radius.zero;
    final seamlessSubpixel = effectiveGap == 0.0 && !useRRect;
    final minBarH = math.min(3.0, size.height);
    final usableH = math.max(0.0, size.height - minBarH);
    final drawPeaks =
        peakHold && peakBands != null && peakBands!.length == barCount;
    final capH = math.min(2.0, math.max(1.25, size.height * 0.07));
    final denom = math.max(1, barCount - 1);

    for (var i = 0; i < barCount; i++) {
      final level = realBands[i].clamp(0.0, 1.0);
      final baseColor = secondaryColor != null
          ? (Color.lerp(accentColor, secondaryColor!, i / denom) ?? accentColor)
          : accentColor;
      _paint.color = baseColor.withValues(
        alpha: (0.28 + level * 0.56).clamp(0.28, 0.84),
      );

      final barHeight = minBarH + usableH * level;
      final left = seamlessSubpixel
          ? startX + i * barWidth
          : startX + i * (barWidth + effectiveGap);
      final right = seamlessSubpixel
          ? (i == barCount - 1
                ? math.min(size.width, startX + totalWidth)
                : math.min(size.width, startX + (i + 1) * barWidth))
          : math.min(size.width, left + barWidth);
      final drawW = math.max(0.0, right - left);
      if (drawW <= 0.0) continue;

      final double top;
      if (mirrored) {
        top = (size.height - barHeight) * 0.5;
      } else {
        top = size.height - barHeight;
      }
      final rect = Rect.fromLTWH(left, top, drawW, barHeight);
      if (useRRect) {
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), _paint);
      } else {
        canvas.drawRect(rect, _paint);
      }

      if (drawPeaks) {
        final peakLevel = peakBands![i].clamp(0.0, 1.0);
        if (peakLevel > 0.02) {
          _peakPaint.color = baseColor.withValues(alpha: 0.92);
          final peakBarH = minBarH + usableH * peakLevel;
          if (mirrored) {
            final topCapY = ((size.height - peakBarH) * 0.5)
                .clamp(0.0, math.max(0.0, size.height - capH))
                .toDouble();
            final botCapY = ((size.height + peakBarH) * 0.5 - capH)
                .clamp(0.0, math.max(0.0, size.height - capH))
                .toDouble();
            canvas.drawRect(
              Rect.fromLTWH(left, topCapY, drawW, capH),
              _peakPaint,
            );
            canvas.drawRect(
              Rect.fromLTWH(left, botCapY, drawW, capH),
              _peakPaint,
            );
          } else {
            final capY = (size.height - peakBarH)
                .clamp(0.0, math.max(0.0, size.height - capH))
                .toDouble();
            canvas.drawRect(Rect.fromLTWH(left, capY, drawW, capH), _peakPaint);
          }
        }
      }
    }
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
      oldDelegate.peakHold != peakHold;
}
