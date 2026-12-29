import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// GPU-cached ambient studio backdrop wrapped in RepaintBoundary
/// so scrolling or timer ticks NEVER trigger expensive backdrop repaints!
class MongezBackdrop extends StatelessWidget {
  const MongezBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return ColoredBox(
      color: fc.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (fc.ambientEnabled)
            RepaintBoundary(
              child: IgnorePointer(
                child: fc.dotMatrixBg
                    ? CustomPaint(painter: _DotMatrixPainter(color: fc.border))
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0, -1.05),
                            radius: 1.15,
                            colors: [
                              fc.accentSoft.withValues(alpha: 0.48),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _DotMatrixPainter extends CustomPainter {
  _DotMatrixPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 22.0;
    for (double x = step / 2; x < size.width; x += step) {
      for (double y = step / 2; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.0, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixPainter old) => old.color != color;
}
