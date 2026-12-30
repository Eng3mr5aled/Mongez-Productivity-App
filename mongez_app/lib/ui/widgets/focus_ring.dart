import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';

/// Flagship Interactive GPU-isolated Focus Dial (wrapped in RepaintBoundary):
/// - Tactile spring-scale press feedback on tap (Play / Pause directly on the dial!)
/// - Warm Zen Studio & Obsidian Precision: luminous layered progress ring + ambient bloom
/// - Hardware Tactile: 48-tick mechanical rotary engineering dial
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

class _FocusRingState extends State<FocusRing> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final activeColor = widget.isActive ? fc.accent : fc.secondary;
    final filledDots = widget.completedCycles % widget.cyclesPerRound;

    final dial = RepaintBoundary(
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Soft outer studio glow behind the dial
              AnimatedContainer(
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                width: widget.size * (widget.isActive ? 0.96 : 0.80),
                height: widget.size * (widget.isActive ? 0.96 : 0.80),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      (widget.isActive ? fc.accent : fc.secondary)
                          .withValues(alpha: widget.isActive ? 0.24 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),

              // Inner elevated studio face
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: widget.size - widget.strokeWidth * 2 - 22,
                height: widget.size - widget.strokeWidth * 2 - 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fc.surface,
                  border: Border.all(
                    color: _pressed
                        ? activeColor.withValues(alpha: 0.7)
                        : (widget.isActive ? activeColor.withValues(alpha: 0.35) : fc.border),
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

              // Progress arc or Hardware ticks
              CustomPaint(
                size: Size.square(widget.size),
                painter: fc.segmentedDial
                    ? _HardwareTickDialPainter(
                        progress: widget.progress.clamp(0.0, 1.0),
                        activeColor: activeColor,
                        inactiveColor: fc.borderHighlight,
                      )
                    : _SmoothRingPainter(
                        progress: widget.progress.clamp(0.0, 1.0),
                        trackColor: fc.borderHighlight.withValues(alpha: 0.35),
                        activeColor: activeColor,
                        secondaryColor: fc.secondary,
                        strokeWidth: widget.strokeWidth,
                      ),
              ),

              // Center Typography & Cycle Dots
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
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
                          const SizedBox(width: 5),
                        ],
                        Text(
                          widget.phaseLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: activeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      widget.timeText,
                      style: TextStyle(
                        fontFamily: 'MongezMono',
                        fontSize: widget.size * 0.21,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        letterSpacing: -0.5,
                        color: fc.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < widget.cyclesPerRound; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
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
                      style: TextStyle(
                        fontSize: 9.5,
                        color: fc.textMuted.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ],
              ),
            ],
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

    // Subtle luminous end-cap dot
    final tipAngle = -pi / 2 + sweep;
    final tip = Offset(
      center.dx + radius * cos(tipAngle),
      center.dy + radius * sin(tipAngle),
    );
    canvas.drawCircle(
      tip,
      strokeWidth * 0.42,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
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
