import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../core/theme/widgets.dart';

class ColdStartSplashOverlay extends StatefulWidget {
  const ColdStartSplashOverlay({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<ColdStartSplashOverlay> createState() =>
      _ColdStartSplashOverlayState();
}

class _ColdStartSplashOverlayState extends State<ColdStartSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _dotOpacity;
  late final Animation<double> _dotScale;
  late final Animation<double> _wave1Opacity;
  late final Animation<double> _wave1Scale;
  late final Animation<double> _wave2Opacity;
  late final Animation<double> _wave2Scale;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<double> _overlayFade;
  Timer? _startDelayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _dotOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
    );
    _dotScale = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.34, curve: Curves.easeOutBack),
      ),
    );
    _wave1Opacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.20, 0.50, curve: Curves.easeOut),
    );
    _wave1Scale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.20, 0.52, curve: Curves.easeOutCubic),
      ),
    );
    _wave2Opacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.36, 0.68, curve: Curves.easeOut),
    );
    _wave2Scale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.36, 0.70, curve: Curves.easeOutCubic),
      ),
    );
    _wordmarkOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.22, 0.62, curve: Curves.easeOut),
    );
    _overlayFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.72, 1.0, curve: Curves.easeOut),
      ),
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onFinished();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startDelayTimer = Timer(const Duration(milliseconds: 80), () {
        if (mounted) _ctrl.forward();
      });
    });
  }

  @override
  void dispose() {
    _startDelayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) => IgnorePointer(
          ignoring: _ctrl.value > 0.7,
          child: child,
        ),
        child: FadeTransition(
          opacity: _overlayFade,
          child: Material(
            color: c.bg,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) => KikiteLogo(
                      size: 86,
                      bodyColor: c.text,
                      accentColor: c.accent,
                      dotOpacity: _dotOpacity.value,
                      dotScale: _dotScale.value,
                      wave1Opacity: _wave1Opacity.value,
                      wave1Scale: _wave1Scale.value,
                      wave2Opacity: _wave2Opacity.value,
                      wave2Scale: _wave2Scale.value,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FadeTransition(
                    opacity: _wordmarkOpacity,
                    child: Text(
                      'Kikite',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                        letterSpacing: -0.3,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
