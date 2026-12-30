import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';

/// Pin 1 (Aura) Signature Asymmetric 1+2 Bento Focus Hero:
/// - Left tall vertical glowing gradient card with live timer + animated wave curve
/// - Right top glass card with luminous half-circle Progress Arc Gauge
/// - Right bottom glass card with Shield status + crisp pill Elevate / Focus button
class AuraBentoFocusHero extends StatefulWidget {
  const AuraBentoFocusHero({
    super.key,
    required this.timeText,
    required this.phaseLabel,
    required this.taskTitle,
    required this.progress,
    required this.dailyScore,
    required this.mutedAppsCount,
    required this.isRunning,
    required this.isOvertime,
    required this.primaryBtnLabel,
    required this.onTogglePlay,
    required this.onTapTask,
    required this.onTapShield,
  });

  final String timeText;
  final String phaseLabel;
  final String taskTitle;
  final double progress;
  final int dailyScore;
  final int mutedAppsCount;
  final bool isRunning;
  final bool isOvertime;
  final String primaryBtnLabel;
  final VoidCallback onTogglePlay;
  final VoidCallback onTapTask;
  final VoidCallback onTapShield;

  @override
  State<AuraBentoFocusHero> createState() => _AuraBentoFocusHeroState();
}

class _AuraBentoFocusHeroState extends State<AuraBentoFocusHero> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gradStart = widget.isOvertime
        ? fc.secondary
        : fc.accent;
    final gradEnd = widget.isOvertime
        ? fc.accent
        : Color.lerp(fc.accent, const Color(0xFF281275), dark ? 0.45 : 0.28)!;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // LEFT TALL ELECTRIC GRADIENT CARD (Pin 1 Focal Bento!)
            Expanded(
              flex: 11,
              child: GestureDetector(
                onTapDown: (_) => setState(() => _pressed = true),
                onTapCancel: () => setState(() => _pressed = false),
                onTapUp: (_) {
                  setState(() => _pressed = false);
                  HapticFeedback.mediumImpact();
                  widget.onTogglePlay();
                },
                child: AnimatedScale(
                  scale: _pressed ? 0.965 : 1.0,
                  duration: const Duration(milliseconds: 110),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 214),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(fc.radius),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [gradStart, gradEnd],
                      ),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
                      boxShadow: [
                        BoxShadow(
                          color: gradStart.withValues(alpha: 0.36),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: widget.isRunning ? Colors.white : Colors.white54,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                widget.phaseLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(alpha: 0.92),
                                ),
                              ),
                            ),
                            Icon(
                              widget.isRunning ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                              size: 18,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.timeText,
                              style: const TextStyle(
                                fontFamily: 'MongezMono',
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                                color: Colors.white,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: widget.onTapTask,
                          child: Text(
                            widget.taskTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Glowing Ambient Wave inside Hero Bento
                        SizedBox(
                          height: 36,
                          width: double.infinity,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _AuraWavePainter(progress: widget.progress),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // RIGHT 2 STACKED GLASS BENTO CARDS
            Expanded(
              flex: 10,
              child: Column(
                children: [
                  // Top Right: Half-Circle Glowing Arc Progress Gauge
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
                      decoration: BoxDecoration(
                        color: fc.surface,
                        borderRadius: BorderRadius.circular(fc.radius),
                        border: Border.all(color: fc.borderHighlight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Score',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: fc.textMuted, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '${widget.dailyScore}%',
                                  style: TextStyle(
                                    fontFamily: 'MongezMono',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: fc.secondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            height: 52,
                            width: double.infinity,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _ArcGaugePainter(
                                  progress: (widget.dailyScore / 100.0).clamp(0.05, 1.0),
                                  trackColor: fc.borderHighlight.withValues(alpha: 0.35),
                                  startColor: fc.secondary,
                                  endColor: fc.accent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Bottom Right: Shield Status + Crisp White/Accent Pill CTA
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: fc.surface,
                      borderRadius: BorderRadius.circular(fc.radius),
                      border: Border.all(color: fc.borderHighlight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: widget.onTapShield,
                          child: Row(
                            children: [
                              Icon(Icons.shield_rounded, size: 15, color: fc.secondary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${widget.mutedAppsCount} Locked',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: fc.textMuted, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: dark ? Colors.white : fc.accent,
                              foregroundColor: dark ? const Color(0xFF0A0A10) : fc.accentOnColor,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: widget.onTogglePlay,
                            child: Text(
                              widget.primaryBtnLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pin 3 Inspired Tactile 3D Split-Flap Mechanical Flip Clock
class MechanicalFlipClock extends StatelessWidget {
  const MechanicalFlipClock({
    super.key,
    required this.timeText,
    required this.phaseLabel,
    required this.progress,
    required this.isRunning,
    required this.onTap,
  });

  final String timeText;
  final String phaseLabel;
  final double progress;
  final bool isRunning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final clean = timeText.replaceAll('+', '');
    final parts = clean.split(':');
    final left = parts.isNotEmpty ? parts[0] : '50';
    final right = parts.length > 1 ? parts[1] : '00';
    final isOvertime = timeText.startsWith('+');

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: isRunning ? fc.accentSoft : fc.secondarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isOvertime ? '+ $phaseLabel' : phaseLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: isRunning ? fc.accent : fc.secondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _FlipTile(value: left, accent: fc.textPrimary),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      ':',
                      style: TextStyle(
                        fontFamily: 'MongezMono',
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        color: fc.accent,
                      ),
                    ),
                  ),
                  _FlipTile(value: right, accent: fc.accent),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: fc.surfaceSub,
                color: isRunning ? fc.accent : fc.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlipTile extends StatelessWidget {
  const _FlipTile({required this.value, required this.accent});
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Container(
      width: 118,
      height: 118,
      decoration: BoxDecoration(
        color: fc.surface,
        borderRadius: BorderRadius.circular(fc.radius),
        border: Border.all(color: fc.borderHighlight, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: Text(
              value,
              key: ValueKey(value),
              style: TextStyle(
                fontFamily: 'MongezMono',
                fontSize: 54,
                fontWeight: FontWeight.w800,
                color: accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          // Signature mechanical split-flap center hinge line
          Positioned.fill(
            child: Center(
              child: Container(
                height: 2,
                color: Colors.black.withValues(alpha: 0.35),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pin 2 (Wabi) Rising Iridescent Convex Liquid-Glass Dome
class RisingIridescentDome extends StatelessWidget {
  const RisingIridescentDome({
    super.key,
    required this.label,
    required this.holdProgress,
    required this.onHoldStart,
    required this.onHoldEnd,
  });

  final String label;
  final double holdProgress;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return GestureDetector(
      onTapDown: (_) => onHoldStart(),
      onTapUp: (_) => onHoldEnd(),
      onTapCancel: onHoldEnd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(88),
            bottom: Radius.circular(24),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF4FC3F7).withValues(alpha: 0.28 + holdProgress * 0.25),
              fc.accent.withValues(alpha: 0.22 + holdProgress * 0.25),
              fc.surface.withValues(alpha: 0.92),
            ],
          ),
          border: Border.all(
            color: const Color(0xFF67E8F9).withValues(alpha: 0.55 + holdProgress * 0.4),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4FC3F7).withValues(alpha: 0.30 + holdProgress * 0.30),
              blurRadius: 28,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fc.textPrimary,
              ),
            ),
            if (holdProgress > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: holdProgress.clamp(0.0, 1.0),
                  minHeight: 5,
                  color: const Color(0xFF4FC3F7),
                  backgroundColor: fc.surfaceSub,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AuraWavePainter extends CustomPainter {
  _AuraWavePainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, size.height * 0.78);
    path.cubicTo(
      size.width * 0.22,
      size.height * 0.75,
      size.width * 0.30,
      size.height * 0.22,
      size.width * 0.50,
      size.height * 0.44,
    );
    path.cubicTo(
      size.width * 0.70,
      size.height * 0.64,
      size.width * 0.80,
      size.height * 0.08,
      size.width,
      size.height * (0.28 - progress.clamp(0.0, 1.0) * 0.12),
    );

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.34),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _AuraWavePainter old) => old.progress != progress;
}

class _ArcGaugePainter extends CustomPainter {
  _ArcGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
  });

  final double progress;
  final Color trackColor;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = min(size.width / 2 - 8, size.height - 6);
    if (radius <= 4) return;
    final center = Offset(size.width / 2, size.height - 4);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, pi, pi, false, track);

    final active = Paint()
      ..shader = LinearGradient(colors: [startColor, endColor]).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, pi, pi * progress.clamp(0.0, 1.0), false, active);
  }

  @override
  bool shouldRepaint(covariant _ArcGaugePainter old) =>
      old.progress != progress || old.startColor != startColor || old.endColor != endColor;
}
