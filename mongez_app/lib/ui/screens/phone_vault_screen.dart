import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../widgets/focus_ring.dart';
import '../widgets/mongez_backdrop.dart';

/// Full-screen Android Phone Vault screen to keep you away from your phone
/// during Deep Focus — with a 3-second hold Emergency Override for full user control.
class PhoneVaultScreen extends StatefulWidget {
  const PhoneVaultScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<PhoneVaultScreen> createState() => _PhoneVaultScreenState();
}

class _PhoneVaultScreenState extends State<PhoneVaultScreen> {
  double _holdProgress = 0.0;
  Timer? _holdTimer;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;

    return Scaffold(
      body: MongezBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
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
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fc.accent),
                          ),
                        ],
                      ),
                    ),
                    if (c.lockedBlockedAppName != null && c.lockedBlockedAppName!.isNotEmpty) ...[
                      const SizedBox(height: 14),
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
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: fc.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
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
                    const SizedBox(height: 24),
                    Text(
                      c.s.nudgeTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.s.vaultBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: fc.textMuted, height: 1.5),
                    ),
                    const SizedBox(height: 22),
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
                                Text(c.s.muted, style: TextStyle(fontSize: 11.5, color: fc.textMuted)),
                                const SizedBox(height: 4),
                                Text('${c.mutedAppsCount}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fc.danger)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
                                Text(c.s.quarantineTitle, style: TextStyle(fontSize: 11.5, color: fc.textMuted)),
                                const SizedBox(height: 4),
                                Text('${c.unreadQuarantineCount}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fc.accent)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    GestureDetector(
                      onTapDown: (_) => _startHold(),
                      onTapUp: (_) => _cancelHold(),
                      onTapCancel: _cancelHold,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        decoration: BoxDecoration(
                          color: fc.surface,
                          borderRadius: BorderRadius.circular(fc.radiusSm),
                          border: Border.all(color: fc.borderHighlight),
                        ),
                        child: Column(
                          children: [
                            Text(c.s.emergencyExit, style: TextStyle(fontSize: 12.5, color: fc.textMuted, fontWeight: FontWeight.w600)),
                            if (_holdProgress > 0) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: _holdProgress.clamp(0.0, 1.0),
                                  minHeight: 5,
                                  color: fc.accent,
                                  backgroundColor: fc.surfaceSub,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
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
