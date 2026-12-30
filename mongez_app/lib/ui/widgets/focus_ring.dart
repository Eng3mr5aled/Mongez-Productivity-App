import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';

/// Flagship Interactive GPU-isolated Focus Dial (v5.0):
/// - Real [AnimationController] interpolating ring sweep smoothly at 60/120 FPS (zero 1-second jumps!)
/// - 600ms iridescent completion halo pulse when a session finishes
/// - Full [Semantics] support & automatic Reduce-Motion fallback
class FocusRing extends StatefulWidget {
  const FocusRing({
    super.key,
    required this.progress,
    required this.timeText,
    required this.phaseLabel,
    required this.isActive,
    this.completedCycles = 0,
    this.cyclesPerRound = 4,
    this.size = 242,
    this.strokeWidth = 10,
    this.onTap,
    this.tapHint,
  });

  final double progress;
  final String timeText;
  final String phaseLabel;
  final bool isActive;
  final int completedCycles;
  final int cyclesPerRound;
  final double size;
  final double strokeWidth;
  final VoidCallback? onTap;
  final String? tapHint;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> with TickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _sweepCtrl;
  late final AnimationController _pulseCtrl;
  double _fromProgress = 0.0;
  double _toProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _fromProgress = widget.progress.clamp(0.0, 1.0);
    _toProgress = _fromProgress;
    _sweepCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 980),
      value: 1.0,
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: MongezMotion.celebration,
    );
  }

  @override
  void didUpdateWidget(covariant FocusRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextP = widget.progress.clamp(0.0, 1.0);
    final curVal = _currentAnimatedProgress;
    if ((nextP - _toProgress).abs() > 0.0001) {
      if (!MongezMotion.enabled(context) || (nextP - curVal).abs() > 0.15) {
        _fromProgress = nextP;
        _toProgress = nextP;
        _sweepCtrl.value = 1.0;
      } else {
        _fromProgress = curVal;
        _toProgress = nextP;
        _sweepCtrl
          ..duration = widget.isActive
              ? const Duration(milliseconds: 980)
              : MongezMotion.medium
          ..forward(from: 0.0);
      }
    }
    // Session complete celebration pulse (600ms)
    if (oldWidget.progress < 0.99 && nextP >= 0.99 && MongezMotion.enabled(context)) {
      _pulseCtrl.forward(from: 0.0);
    }
  }

  double get _currentAnimatedProgress =>
      _fromProgress + (_toProgress - _fromProgress) * Curves.linear.transform(_sweepCtrl.value);

  @override
  void dispose() {
    _sweepCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final activeColor = widget.isActive ? fc.accent : fc.secondary;
    final filledDots = widget.completedCycles % widget.cyclesPerRound;
    final motionOn = MongezMotion.enabled(context);

    final dial = Semantics(
      label: '${widget.phaseLabel}, ${widget.timeText}',
      button: widget.onTap != null,
      hint: widget.tapHint,
      child: RepaintBoundary(
        child: AnimatedScale(
          scale: _pressed ? 0.965 : 1.0,
          duration: motionOn ? const Duration(milliseconds: 110) : Duration.zero,
          curve: MongezMotion.standard,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Celebration halo pulse on session finish + ambient studio glow
                AnimatedBuilder(
                  animation: _pulseCtrl,
                  builder: (_, _) {
                    final pulse = sin(_pulseCtrl.value * pi);
                    final glowScale = (widget.isActive ? 0.96 : 0.80) + (pulse * 0.14);
                    return AnimatedContainer(
                      duration: MongezMotion.resolve(context, MongezMotion.emphasis),
                      curve: MongezMotion.standard,
                      width: widget.size * glowScale,
                      height: widget.size * glowScale,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            (widget.isActive ? fc.accent : fc.secondary)
                                .withValues(alpha: (widget.isActive ? 0.24 : 0.09) + pulse * 0.24),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // Inner elevated Liquid-Glass studio face
                AnimatedContainer(
                  duration: MongezMotion.resolve(context, MongezMotion.fast),
                  width: widget.size - widget.strokeWidth * 2 - 22,
                  height: widget.size - widget.strokeWidth * 2 - 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fc.surface,
                    border: Border.all(
                      color: _pressed
                          ? activeColor.withValues(alpha: 0.72)
                          : (widget.isActive ? activeColor.withValues(alpha: 0.38) : fc.border),
                      width: _pressed ? 1.6 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: _pressed ? 0.08 : 0.18),
                        blurRadius: _pressed ? 12 : 24,
                        offset: Offset(0, _pressed ? 3 : 8),
                      ),
                    ],
                  ),
                ),

                // Continuous 60/120 FPS Progress Arc or Hardware Rotary Ticks
                AnimatedBuilder(
                  animation: _sweepCtrl,
                  builder: (_, _) {
                    final smoothP = _currentAnimatedProgress.clamp(0.0, 1.0);
                    return CustomPaint(
                      size: Size.square(widget.size),
                      painter: fc.segmentedDial
                          ? _HardwareTickDialPainter(
                              progress: smoothP,
                              activeColor: activeColor,
                              inactiveColor: fc.borderHighlight,
                            )
                          : _SmoothRingPainter(
                              progress: smoothP,
                              trackColor: fc.borderHighlight.withValues(alpha: 0.35),
                              activeColor: activeColor,
                              secondaryColor: fc.secondary,
                              strokeWidth: widget.strokeWidth,
                            ),
                    );
                  },
                ),

                // Center Typography & Cycle Dots
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: MongezMotion.resolve(context, MongezMotion.fast),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: widget.isActive ? fc.accentSoft : fc.secondarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.isActive) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: activeColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            widget.phaseLabel,
                            style: MongezTypography.label(activeColor, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: MongezSpacing.sm),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        widget.timeText,
                        style: MongezTypography.display(
                          fc.textPrimary,
                          size: widget.size * 0.21,
                        ),
                      ),
                    ),
                    const SizedBox(height: MongezSpacing.sm),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < widget.cyclesPerRound; i++)
                          AnimatedContainer(
                            duration: MongezMotion.resolve(context, MongezMotion.medium),
                            width: i < filledDots ? 14 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i < filledDots ? fc.accent : fc.borderHighlight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                      ],
                    ),
                    if (widget.tapHint != null && widget.onTap != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.tapHint!,
                        style: MongezTypography.label(fc.textMuted),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.onTap == null) return dial;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) {
          setState(() => _pressed = false);
          HapticFeedback.lightImpact();
          widget.onTap?.call();
        },
        child: dial,
      ),
    );
  }
}

class _SmoothRingPainter extends CustomPainter {
  _SmoothRingPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
    required this.secondaryColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color activeColor;
  final Color secondaryColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth - 8) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final sweep = 2 * pi * progress;
    if (sweep <= 0.001) return;

    final activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: -pi / 2,
        endAngle: 3 * pi / 2,
        colors: [activeColor, secondaryColor, activeColor],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -pi / 2, sweep, false, activePaint);

    // Luminous end-cap dot
    final tipAngle = -pi / 2 + sweep;
    final tip = Offset(
      center.dx + radius * cos(tipAngle),
      center.dy + radius * sin(tipAngle),
    );
    canvas.drawCircle(
      tip,
      strokeWidth * 0.44,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
  }

  @override
  bool shouldRepaint(covariant _SmoothRingPainter old) =>
      old.progress != progress ||
      old.activeColor != activeColor ||
      old.trackColor != trackColor;
}

class _HardwareTickDialPainter extends CustomPainter {
  _HardwareTickDialPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerR = size.shortestSide / 2 - 4;
    const totalTicks = 48;

    for (int i = 0; i < totalTicks; i++) {
      final frac = i / totalTicks;
      final angle = -pi / 2 + frac * 2 * pi;
      final isMajor = i % 6 == 0;
      final innerR = outerR - (isMajor ? 15 : 9);
      final remainingFrac = 1.0 - progress;
      final isLit = frac <= remainingFrac;

      final p = Paint()
        ..color = isLit ? activeColor : inactiveColor
        ..strokeWidth = isMajor ? 2.5 : 1.4
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(center.dx + innerR * cos(angle), center.dy + innerR * sin(angle)),
        Offset(center.dx + outerR * cos(angle), center.dy + outerR * sin(angle)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HardwareTickDialPainter old) =>
      old.progress != progress ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor;
}
