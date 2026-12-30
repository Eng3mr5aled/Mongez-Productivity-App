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
