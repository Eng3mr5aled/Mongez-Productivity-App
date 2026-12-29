import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Flagship GPU-isolated Focus Dial (wrapped in RepaintBoundary):
/// - Warm Zen Studio & Obsidian Precision: luminous layered progress ring + ambient bloom
/// - Hardware Tactile: 48-tick mechanical rotary engineering dial
class FocusRing extends StatelessWidget {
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
  });

  final double progress;
  final String timeText;
  final String phaseLabel;
  final bool isActive;
  final int completedCycles;
  final int cyclesPerRound;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final activeColor = isActive ? fc.accent : fc.secondary;
    final filledDots = completedCycles % cyclesPerRound;

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Soft outer studio glow behind the dial
            AnimatedContainer(
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              width: size * (isActive ? 0.94 : 0.80),
              height: size * (isActive ? 0.94 : 0.80),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    (isActive ? fc.accent : fc.secondary)
                        .withValues(alpha: isActive ? 0.20 : 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),

            // Inner elevated studio face
            Container(
              width: size - strokeWidth * 2 - 22,
              height: size - strokeWidth * 2 - 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fc.surface,
                border: Border.all(color: fc.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
            ),

            // Progress arc or Hardware ticks
            CustomPaint(
              size: Size.square(size),
              painter: fc.segmentedDial
                  ? _HardwareTickDialPainter(
                      progress: progress.clamp(0.0, 1.0),
                      activeColor: activeColor,
                      inactiveColor: fc.borderHighlight,
                    )
                  : _SmoothRingPainter(
                      progress: progress.clamp(0.0, 1.0),
                      trackColor: fc.borderHighlight.withValues(alpha: 0.35),
                      activeColor: activeColor,
                      secondaryColor: fc.secondary,
                      strokeWidth: strokeWidth,
                    ),
            ),

            // Center Typography & Cycle Dots
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: isActive ? fc.accentSoft : fc.secondarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    phaseLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: activeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    timeText,
                    style: TextStyle(
                      fontFamily: 'MongezMono',
                      fontSize: size * 0.21,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      letterSpacing: -0.5,
                      color: fc.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < cyclesPerRound; i++)
                      Container(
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
              ],
            ),
          ],
        ),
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
