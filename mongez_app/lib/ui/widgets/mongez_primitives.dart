import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';

/// Shared v5.0 Liquid-Glass Surface Card (Pin 1 Obsidian Dark & Pin 2/5 Wabi Alabaster Light).
/// Automatically adapts translucency, rim specular highlight, and blur so WCAG contrast holds
/// in both Dark & Light modes across all 3 visual styles!
class MongezGlassCard extends StatelessWidget {
  const MongezGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(MongezSpacing.lg),
    this.frosted = false,
    this.borderColor,
    this.accentGlow,
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool frosted;
  final Color? borderColor;
  final Color? accentGlow;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = borderRadius ?? fc.radius;
    final isLiquid = fc.style == AppVisualStyle.obsidian;

    final surfaceColor = frosted && isLiquid
        ? fc.surface.withValues(alpha: dark ? 0.78 : 0.86)
        : fc.surface;

    final cardContent = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? (isLiquid ? fc.borderHighlight.withValues(alpha: dark ? 0.65 : 0.55) : fc.border),
          width: 1,
        ),
        gradient: isLiquid
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  (dark ? Colors.white : Colors.white).withValues(alpha: dark ? 0.05 : 0.65),
                  surfaceColor.withValues(alpha: 0.0),
                ],
              )
            : null,
        boxShadow: [
          if (accentGlow != null)
            BoxShadow(
              color: accentGlow!.withValues(alpha: dark ? 0.22 : 0.14),
              blurRadius: 22,
              offset: const Offset(0, 8),
            )
          else if (!dark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: child,
    );

    if (!frosted || !isLiquid || !MongezMotion.enabled(context)) {
      return cardContent;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: cardContent,
      ),
    );
  }
}

/// Shared v5.0 Empty State block with optional 1-tap action.
class MongezEmptyState extends StatelessWidget {
  const MongezEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: MongezSpacing.xxl, horizontal: MongezSpacing.lg),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: fc.accentSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: fc.accent.withValues(alpha: 0.35)),
              ),
              child: Icon(icon, color: fc.accent, size: 26),
            ),
            const SizedBox(height: MongezSpacing.md),
            Text(title, textAlign: TextAlign.center, style: MongezTypography.title(fc.textPrimary)),
            const SizedBox(height: MongezSpacing.xs),
            Text(subtitle, textAlign: TextAlign.center, style: MongezTypography.body(fc.textMuted)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: MongezSpacing.lg),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Real AnimationController Bar (400ms grow-from-zero once on view — v5.0 Analytics Motion).
class MongezAnimatedBar extends StatefulWidget {
  const MongezAnimatedBar({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 8,
    this.vertical = false,
    this.maxHeight = 68,
  });

  final double fraction;
  final Color color;
  final double height;
  final bool vertical;
  final double maxHeight;

  @override
  State<MongezAnimatedBar> createState() => _MongezAnimatedBarState();
}

class _MongezAnimatedBarState extends State<MongezAnimatedBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _anim = CurvedAnimation(parent: _ctrl, curve: MongezMotion.standard);
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant MongezAnimatedBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.fraction - widget.fraction).abs() > 0.01) {
      _ctrl.forward(from: 0.4);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final clamped = widget.fraction.clamp(0.0, 1.0);
    final animate = MongezMotion.enabled(context);

    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) {
        final v = animate ? clamped * _anim.value : clamped;
        if (widget.vertical) {
          return Container(
            height: 12 + v * widget.maxHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [widget.color, widget.color.withValues(alpha: 0.35)],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: v,
            minHeight: widget.height,
            backgroundColor: fc.surfaceSub,
            color: widget.color,
          ),
        );
      },
    );
  }
}

/// Real AnimationController Check-Mark Path Draw (300ms — v5.0 Task Completion Motion).
class MongezCheckDraw extends StatefulWidget {
  const MongezCheckDraw({
    super.key,
    required this.checked,
    required this.onToggle,
    required this.semanticLabel,
    this.size = 24,
  });

  final bool checked;
  final VoidCallback onToggle;
  final String semanticLabel;
  final double size;

  @override
  State<MongezCheckDraw> createState() => _MongezCheckDrawState();
}

class _MongezCheckDrawState extends State<MongezCheckDraw>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: MongezMotion.medium,
      value: widget.checked ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant MongezCheckDraw oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checked != widget.checked) {
      if (!MongezMotion.enabled(context)) {
        _ctrl.value = widget.checked ? 1.0 : 0.0;
      } else if (widget.checked) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Semantics(
      checked: widget.checked,
      button: true,
      label: widget.semanticLabel,
      child: InkResponse(
        radius: 22,
        onTap: widget.onToggle,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) {
              final t = Curves.easeOutCubic.transform(_ctrl.value);
              return Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: Color.lerp(Colors.transparent, fc.secondary, t),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: Color.lerp(fc.borderHighlight, fc.secondary, t)!,
                    width: 1.8,
                  ),
                ),
                child: t > 0.02
                    ? CustomPaint(
                        painter: _CheckStrokePainter(
                          progress: t,
                          color: fc.accentOnColor,
                        ),
                      )
                    : null,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CheckStrokePainter extends CustomPainter {
  _CheckStrokePainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Offset(size.width * 0.24, size.height * 0.52);
    final p2 = Offset(size.width * 0.44, size.height * 0.72);
    final p3 = Offset(size.width * 0.78, size.height * 0.30);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (progress <= 0.45) {
      final seg = progress / 0.45;
      path.lineTo(
        p1.dx + (p2.dx - p1.dx) * seg,
        p1.dy + (p2.dy - p1.dy) * seg,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final seg = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
      path.lineTo(
        p2.dx + (p3.dx - p2.dx) * seg,
        p2.dy + (p3.dy - p2.dy) * seg,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CheckStrokePainter old) =>
      old.progress != progress || old.color != color;
}

/// Real AnimationController Play <-> Pause Icon Morph (250ms — v5.0 Focus Motion).
class MongezPlayPauseMorph extends StatefulWidget {
  const MongezPlayPauseMorph({
    super.key,
    required this.isPlaying,
    required this.color,
    this.size = 22,
  });

  final bool isPlaying;
  final Color color;
  final double size;

  @override
  State<MongezPlayPauseMorph> createState() => _MongezPlayPauseMorphState();
}

class _MongezPlayPauseMorphState extends State<MongezPlayPauseMorph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant MongezPlayPauseMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      if (!MongezMotion.enabled(context)) {
        _ctrl.value = widget.isPlaying ? 1.0 : 0.0;
      } else if (widget.isPlaying) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedIcon(
      icon: AnimatedIcons.play_pause,
      progress: CurvedAnimation(parent: _ctrl, curve: MongezMotion.standard),
      color: widget.color,
      size: widget.size,
    );
  }
}

/// Pin 4: Pixel-Sculpted Sun <-> Moon Theme Toggle with Amber Rim Glow & Dot-Matrix Morph!
/// Respects Reduce Motion automatically.
class MongezPixelThemeToggle extends StatefulWidget {
  const MongezPixelThemeToggle({
    super.key,
    required this.isDark,
    required this.onToggle,
    required this.tooltip,
  });

  final bool isDark;
  final VoidCallback onToggle;
  final String tooltip;

  @override
  State<MongezPixelThemeToggle> createState() => _MongezPixelThemeToggleState();
}

class _MongezPixelThemeToggleState extends State<MongezPixelThemeToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: widget.isDark ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant MongezPixelThemeToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDark != widget.isDark) {
      if (!MongezMotion.enabled(context)) {
        _ctrl.value = widget.isDark ? 1.0 : 0.0;
      } else if (widget.isDark) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: widget.isDark,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          onTap: widget.onToggle,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) {
              final t = Curves.easeOutBack.transform(_ctrl.value).clamp(0.0, 1.0);
              final trackBg = Color.lerp(const Color(0xFFE7EAF2), const Color(0xFF151520), _ctrl.value)!;
              final thumbBg = Color.lerp(Colors.white, const Color(0xFF232136), _ctrl.value)!;
              return Container(
                width: 64,
                height: 34,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: trackBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: const Color(0xFFFFB732).withValues(alpha: 0.72),
                    width: 1.4,
                  ),
                ),
                child: Align(
                  alignment: Alignment(-1.0 + 2.0 * t, 0),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: thumbBg,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFFB732).withValues(alpha: 0.42),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: CustomPaint(
                      painter: _PixelSunMoonPainter(progress: _ctrl.value),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PixelSunMoonPainter extends CustomPainter {
  _PixelSunMoonPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // 3x3 pixel matrix: Sun = all 9 lit; Moon = crescent 6 lit, inner 3 disperse mid-flight
    const moonMask = [0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0];
    final cell = size.width / 5.2;
    final startX = (size.width - cell * 3.4) / 2;
    final startY = (size.height - cell * 3.4) / 2;
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < 9; i++) {
      final row = i ~/ 3;
      final col = i % 3;
      final alpha = (1.0 - progress) + (progress * moonMask[i]);
      if (alpha <= 0.05) continue;
      final scatter = (1.0 - moonMask[i]) * progress * 3.5;
      paint.color = Color.lerp(const Color(0xFFF59E0B), const Color(0xFFFFCF66), progress)!
          .withValues(alpha: alpha.clamp(0.0, 1.0));
      final rect = Rect.fromLTWH(
        startX + col * (cell + 1.2) + scatter,
        startY + row * (cell + 1.2) - scatter * 0.5,
        cell * 0.82,
        cell * 0.82,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(1)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PixelSunMoonPainter old) => old.progress != progress;
}

/// Pin 5: Full-Bleed Vivid Emerald Focus Completion Confirmation Burst!
class MongezCompletionBurstOverlay extends StatelessWidget {
  const MongezCompletionBurstOverlay({
    super.key,
    required this.minutesCompleted,
    required this.isArabic,
    required this.onDismiss,
  });

  final int minutesCompleted;
  final bool isArabic;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xF200C830),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_rounded, size: 48, color: Color(0xFF00A826)),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isArabic ? 'عاش يا بطل! $minutesCompleted دقيقة إنجاز' : '$minutesCompleted MIN COMPLETED!',
                    textAlign: TextAlign.center,
                    style: MongezTypography.editorialHeader(Colors.white, isArabic: isArabic, size: 32),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isArabic
                        ? 'تم حفظ الجلسة في قاعدة البيانات وبدأ وقت البريك.'
                        : 'Focus session logged to SQLite — enjoy your break!',
                    textAlign: TextAlign.center,
                    style: MongezTypography.body(Colors.white.withValues(alpha: 0.94), weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF008A1E),
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: onDismiss,
                    child: Text(
                      isArabic ? 'استمرار' : 'Continue',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
