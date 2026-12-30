import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../state/app_controller.dart';
import '../widgets/aura_focus_views.dart';
import '../widgets/focus_ring.dart';
import '../widgets/mongez_backdrop.dart';

/// Full-screen Android Phone Vault screen (v5.0):
/// - Real 450ms spring [AnimationController] for the Rising Iridescent Convex Dome entrance!
/// - 3-second hold Emergency Override for full user control
/// - Respects Reduce Motion & provides full Semantics labels
class PhoneVaultScreen extends StatefulWidget {
  const PhoneVaultScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<PhoneVaultScreen> createState() => _PhoneVaultScreenState();
}

class _PhoneVaultScreenState extends State<PhoneVaultScreen>
    with SingleTickerProviderStateMixin {
  double _holdProgress = 0.0;
  Timer? _holdTimer;
  late final AnimationController _domeCtrl;

  @override
  void initState() {
    super.initState();
    _domeCtrl = AnimationController(
      vsync: this,
      duration: MongezMotion.emphasis,
    );
    _domeCtrl.forward();
  }

  void _startHold() {
    _holdTimer?.cancel();
    _holdProgress = 0.0;
    _holdTimer = Timer.periodic(const Duration(milliseconds: 50), (t) {
      setState(() => _holdProgress += 50 / 3000);
      if (_holdProgress >= 1.0) {
        t.cancel();
        widget.controller.setPhoneVaultOpen(false);
      }
    });
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    setState(() => _holdProgress = 0.0);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _domeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;
    final animate = MongezMotion.enabled(context);
    final springAnim = CurvedAnimation(parent: _domeCtrl, curve: MongezMotion.spring);

    final domeWidget = Semantics(
      button: true,
      label: c.s.emergencyExit,
      child: RisingIridescentDome(
        label: c.s.emergencyExit,
        holdProgress: _holdProgress,
        onHoldStart: _startHold,
        onHoldEnd: _cancelHold,
      ),
    );

    return Scaffold(
      body: MongezBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(MongezSpacing.xxl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: fc.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: fc.accent),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_rounded, size: 15, color: fc.accent),
                          const SizedBox(width: 6),
                          Text(
                            c.s.vaultHeading,
                            style: MongezTypography.label(fc.accent, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    if (c.lockedBlockedAppName != null && c.lockedBlockedAppName!.isNotEmpty) ...[
                      const SizedBox(height: MongezSpacing.md),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: fc.dangerSoft,
                          borderRadius: BorderRadius.circular(fc.radiusSm),
                          border: Border.all(color: fc.danger),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.block_rounded, size: 18, color: fc.danger),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                c.isArabic
                                    ? 'تطبيق ${c.lockedBlockedAppName} مقفول أثناء التركيز العميق!'
                                    : '${c.lockedBlockedAppName} is locked during Deep Focus!',
                                textAlign: TextAlign.center,
                                style: MongezTypography.body(fc.danger, weight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: MongezSpacing.xxl),
                    ValueListenableBuilder<TimerTickState>(
                      valueListenable: c.timerNotifier,
                      builder: (context, tick, _) => FocusRing(
                        progress: tick.progress,
                        timeText: AppController.formatTime(tick.secondsLeft),
                        phaseLabel: c.s.deepFocusLabel,
                        isActive: tick.isRunning,
                        completedCycles: c.completedCycles,
                        size: 225,
                        strokeWidth: 9,
                      ),
                    ),
                    const SizedBox(height: MongezSpacing.xxl),
                    Text(
                      c.s.nudgeTitle,
                      textAlign: TextAlign.center,
                      style: MongezTypography.headline(fc.textPrimary),
                    ),
                    const SizedBox(height: MongezSpacing.sm),
                    Text(
                      c.s.vaultBody,
                      textAlign: TextAlign.center,
                      style: MongezTypography.body(fc.textMuted),
                    ),
                    const SizedBox(height: MongezSpacing.xl),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: fc.surface,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(color: fc.border),
                            ),
                            child: Column(
                              children: [
                                Text(c.s.muted, style: MongezTypography.label(fc.textMuted)),
                                const SizedBox(height: 4),
                                Text('${c.mutedAppsCount}', style: MongezTypography.headline(fc.danger)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: MongezSpacing.md),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: fc.surface,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(color: fc.border),
                            ),
                            child: Column(
                              children: [
                                Text(c.s.quarantineTitle, style: MongezTypography.label(fc.textMuted)),
                                const SizedBox(height: 4),
                                Text('${c.unreadQuarantineCount}', style: MongezTypography.headline(fc.accent)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // 450ms Spring Entrance Rising Iridescent Convex Dome (Pin 2)
                    animate
                        ? SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.35),
                              end: Offset.zero,
                            ).animate(springAnim),
                            child: FadeTransition(
                              opacity: CurvedAnimation(parent: _domeCtrl, curve: Curves.easeOut),
                              child: domeWidget,
                            ),
                          )
                        : domeWidget,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
