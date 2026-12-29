import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../widgets/focus_ring.dart';
import '../widgets/mongez_backdrop.dart';

/// Distraction-free Ambient Desk Companion Mode for Samsung Tab / Android Tablet.
class TabletDeskScreen extends StatelessWidget {
  const TabletDeskScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final fc = context.fc;

    return Scaffold(
      body: MongezBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: fc.accent),
                    const SizedBox(width: 8),
                    Text(
                      '${c.s.appName} · ${c.s.deskModeBtn}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: () => c.setTabletDeskMode(false),
                      icon: const Icon(Icons.close_fullscreen_rounded, size: 17),
                      label: Text(c.isArabic ? 'خروج من وضع المكتب' : 'Exit Desk Mode'),
                    ),
                  ],
                ),
                const Spacer(),
                AnimatedBuilder(
                  animation: c,
                  builder: (context, _) {
                    final task = c.activeTask;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ValueListenableBuilder<TimerTickState>(
                          valueListenable: c.timerNotifier,
                          builder: (context, tick, _) => FocusRing(
                            progress: tick.progress,
                            timeText: AppController.formatTime(tick.secondsLeft),
                            phaseLabel: tick.phase == FocusPhase.focus ? c.s.deepFocusLabel : c.s.breakLabel,
                            isActive: tick.isRunning,
                            completedCycles: c.completedCycles,
                            size: 270,
                            strokeWidth: 11,
                          ),
                        ),
                        const SizedBox(width: 40),
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(c.s.activeTask, style: TextStyle(fontSize: 12, color: fc.textMuted)),
                                    const SizedBox(height: 6),
                                    Text(
                                      task?.title ?? c.s.noActiveTask,
                                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                                    ),
                                    if (task != null && task.subtasks.isNotEmpty) ...[
                                      const SizedBox(height: 14),
                                      for (final sub in task.subtasks)
                                        CheckboxListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          value: sub.isDone,
                                          activeColor: fc.secondary,
                                          title: Text(
                                            sub.title,
                                            style: TextStyle(
                                              decoration: sub.isDone ? TextDecoration.lineThrough : null,
                                            ),
                                          ),
                                          onChanged: (_) => c.toggleSubtask(task.id, sub.id),
                                        ),
                                    ],
                                    const SizedBox(height: 18),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: c.isTimerRunning ? fc.amber : fc.accent,
                                              foregroundColor: fc.accentOnColor,
                                              padding: const EdgeInsets.symmetric(vertical: 14),
                                            ),
                                            onPressed: () => c.isTimerRunning ? c.pauseFocus() : c.startOrResumeFocus(),
                                            icon: Icon(c.isTimerRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                            label: Text(c.isTimerRunning ? c.s.pauseFocus : c.s.startFocus),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        OutlinedButton(
                                          onPressed: () => c.extendFiveMinutes(),
                                          child: Text(c.s.extendFive),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
