import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../widgets/alarm_and_audio_sheets.dart';
import '../widgets/aura_focus_views.dart';
import '../widgets/focus_ring.dart';
import '../widgets/mongez_primitives.dart';

/// Flagship Focus Studio screen:
/// - Zero-lag: listens ONLY to timerNotifier for 1-second dial ticks!
/// - Calm, spacious Warm Zen Studio hierarchy on Mobile (with 1-tap sheets for Alarm,
///   Rain/Spotify, Parking Lot, and Vault Mode) and 2-column Cockpit on Desktop/Tablet.
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key, required this.controller, this.onNavigateTab});
  final AppController controller;
  final void Function(int tabIndex)? onNavigateTab;

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  final _parkingCtrl = TextEditingController();
  bool _wellnessNudgeDismissed = false;

  @override
  void dispose() {
    _parkingCtrl.dispose();
    super.dispose();
  }

  Future<void> _showCustomTimerDialog() async {
    final c = widget.controller;
    final focusCtrl = TextEditingController(text: c.activeProfile.focusMinutes.toString());
    final breakCtrl = TextEditingController(text: c.activeProfile.shortBreakMinutes.toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.fc.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ctx.fc.radius),
          side: BorderSide(color: ctx.fc.border),
        ),
        title: Text(c.s.customTimerTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: focusCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: c.s.focusMinsLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: breakCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: c.s.breakMinsLabel),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(c.s.cancelBtn, style: TextStyle(color: ctx.fc.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.fc.accent, foregroundColor: ctx.fc.accentOnColor),
            onPressed: () {
              final f = int.tryParse(focusCtrl.text) ?? 45;
              final b = int.tryParse(breakCtrl.text) ?? 10;
              c.setCustomTimerDurations(f, b);
              Navigator.pop(ctx);
            },
            child: Text(c.s.saveBtn),
          ),
        ],
      ),
    );
    focusCtrl.dispose();
    breakCtrl.dispose();
  }

  Future<void> _showTaskPicker() async {
    final c = widget.controller;
    final quickCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.fc.radius)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: c,
        builder: (ctx, _) {
          final openTasks = c.tasks.where((t) => !t.isCompleted).toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: ctx.fc.borderHighlight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Text(c.s.activeTask, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                // Inline 1-second Quick Add Task without leaving Focus!
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: quickCtrl,
                        onSubmitted: (v) async {
                          if (v.trim().isEmpty) return;
                          await c.addTask(title: v);
                          if (c.tasks.isNotEmpty) {
                            c.setActiveTask(c.tasks.first.id);
                          }
                          quickCtrl.clear();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        decoration: InputDecoration(hintText: c.s.quickTaskHint),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: ctx.fc.accent,
                        foregroundColor: ctx.fc.accentOnColor,
                      ),
                      onPressed: () async {
                        if (quickCtrl.text.trim().isEmpty) return;
                        await c.addTask(title: quickCtrl.text);
                        if (c.tasks.isNotEmpty) {
                          c.setActiveTask(c.tasks.first.id);
                        }
                        quickCtrl.clear();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (openTasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(c.s.noActiveTask, style: TextStyle(color: ctx.fc.textMuted)),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: openTasks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final tk = openTasks[i];
                        final selected = tk.id == c.activeTaskId;
                        return InkWell(
                          borderRadius: BorderRadius.circular(ctx.fc.radiusSm),
                          onTap: () {
                            c.setActiveTask(tk.id);
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: selected ? ctx.fc.accentSoft : ctx.fc.surfaceSub,
                              borderRadius: BorderRadius.circular(ctx.fc.radiusSm),
                              border: Border.all(color: selected ? ctx.fc.accent : ctx.fc.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                                  size: 18,
                                  color: selected ? ctx.fc.accent : ctx.fc.textMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    tk.title,
                                    style: TextStyle(fontWeight: FontWeight.w600, color: ctx.fc.textPrimary),
                                  ),
                                ),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    '${tk.donePomodoros}/${tk.estPomodoros}',
                                    style: TextStyle(fontFamily: 'MongezMono', fontSize: 12, color: ctx.fc.textMuted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
    quickCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 920;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final presetPills = Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: fc.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: fc.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in [
                ('classic', '25m'),
                ('deep', '50m'),
                ('exam', '90m'),
              ])
                _PresetPill(
                  label: item.$2,
                  selected: c.activeProfileId == item.$1,
                  onTap: () => c.selectProfile(item.$1),
                ),
              _PresetPill(
                label: c.activeProfileId == 'custom'
                    ? '${c.activeProfile.focusMinutes}m'
                    : (c.isArabic ? 'تخصيص' : 'Custom'),
                selected: c.activeProfileId == 'custom',
                onTap: _showCustomTimerDialog,
              ),
            ],
          ),
        );

        final doneTasks = c.tasks.where((t) => t.isCompleted).length;
        final pulseStrip = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _HudMetricPill(
                icon: Icons.bolt_rounded,
                label: '${c.todayDeepMinutes}m',
                color: fc.accent,
                onTap: () => widget.onNavigateTab?.call(4),
              ),
              const SizedBox(width: 8),
              _HudMetricPill(
                icon: Icons.check_circle_outline_rounded,
                label: '$doneTasks/${c.tasks.length}',
                color: fc.secondary,
                onTap: () => widget.onNavigateTab?.call(1),
              ),
              const SizedBox(width: 8),
              _HudMetricPill(
                icon: Icons.local_fire_department_rounded,
                label: '${c.currentStreakDays}d',
                color: fc.amber,
                onTap: () => widget.onNavigateTab?.call(4),
              ),
              const SizedBox(width: 8),
              _HudMetricPill(
                icon: c.remotePhoneDnd ? Icons.do_not_disturb_on_rounded : Icons.shield_outlined,
                label: c.remotePhoneDnd ? 'DND' : '${c.mutedAppsCount}',
                color: c.remotePhoneDnd ? fc.danger : fc.textMuted,
                active: c.remotePhoneDnd,
                onTap: () => c.togglePhoneDndNow(),
              ),
            ],
          ),
        );

        final heroStage = Column(
          children: [
            // Live Interactive Daily Efficiency HUD Strip
            pulseStrip,
            const SizedBox(height: 12),

            // Pin 6 Inspired On-Device Gentle Wellness / Burnout Break Nudge
            if (c.needsWellnessBreak && !_wellnessNudgeDismissed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: MongezGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    borderColor: fc.secondary.withValues(alpha: 0.55),
                    child: Row(
                      children: [
                        Icon(Icons.self_improvement_rounded, color: fc.secondary, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.isArabic
                                ? 'أنجزت +3 ساعات تركيز متواصلة ✨ خد استراحة 10 دقائق واشرب مية!'
                                : '3h+ deep work logged recently ✨ Take a 10m stretch & hydrate!',
                            style: MongezTypography.body(fc.textPrimary),
                          ),
                        ),
                        IconButton(
                          tooltip: c.s.cancelBtn,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _wellnessNudgeDismissed = true),
                          icon: Icon(Icons.close_rounded, size: 17, color: fc.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Preset Duration Bar + Interactive Clock Face Switcher
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                presetPills,
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: fc.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: fc.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final cf in [
                        (ClockFaceStyle.auraBento, Icons.grid_view_rounded),
                        (ClockFaceStyle.liquidRing, Icons.blur_circular_rounded),
                        (ClockFaceStyle.flipClock, Icons.flip_rounded),
                      ])
                        GestureDetector(
                          onTap: () => c.setClockFaceStyle(cf.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: c.clockFaceStyle == cf.$1 ? fc.secondarySoft : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Icon(
                              cf.$2,
                              size: 16,
                              color: c.clockFaceStyle == cf.$1 ? fc.secondary : fc.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Isolated 1-second ValueListenableBuilder for ZERO-LAG Interactive Focus Clock
            ValueListenableBuilder<TimerTickState>(
              valueListenable: c.timerNotifier,
              builder: (context, tick, _) {
                final isBreak = tick.phase != FocusPhase.focus;
                final timeText = tick.isInOvertime
                    ? '+${AppController.formatTime(tick.overtimeSeconds)}'
                    : AppController.formatTime(tick.secondsLeft);
                final phaseLabel = tick.isInOvertime
                    ? c.s.flowOvertimeActive
                    : (!isBreak
                        ? (tick.isRunning ? c.s.deepFocusLabel : c.s.readyLabel)
                        : c.s.breakLabel);

                final Widget clockWidget = switch (c.clockFaceStyle) {
                  ClockFaceStyle.auraBento => AuraBentoFocusHero(
                      key: const ValueKey('bento'),
                      timeText: timeText,
                      phaseLabel: phaseLabel,
                      taskTitle: c.activeTask?.title ?? c.s.noActiveTask,
                      progress: tick.progress,
                      dailyScore: c.dailyFayeqScore,
                      mutedAppsCount: c.mutedAppsCount,
                      isRunning: tick.isRunning,
                      isOvertime: tick.isInOvertime,
                      primaryBtnLabel: tick.isInOvertime
                          ? c.s.finishAndBreak
                          : (tick.isRunning ? c.s.pauseFocus : c.s.startFocus),
                      onTogglePlay: () {
                        if (tick.isInOvertime) {
                          c.endFocusSession(completed: true);
                        } else {
                          tick.isRunning ? c.pauseFocus() : c.startOrResumeFocus();
                        }
                      },
                      onTapTask: _showTaskPicker,
                      onTapShield: () => widget.onNavigateTab?.call(3),
                    ),
                  ClockFaceStyle.flipClock => MechanicalFlipClock(
                      key: const ValueKey('flip'),
                      timeText: timeText,
                      phaseLabel: phaseLabel,
                      progress: tick.progress,
                      isRunning: tick.isRunning,
                      onTap: () => tick.isRunning ? c.pauseFocus() : c.startOrResumeFocus(),
                    ),
                  ClockFaceStyle.liquidRing => FocusRing(
                      key: const ValueKey('ring'),
                      progress: tick.progress,
                      timeText: timeText,
                      phaseLabel: phaseLabel,
                      isActive: tick.isRunning,
                      completedCycles: c.completedCycles,
                      cyclesPerRound: c.activeProfile.cyclesBeforeLongBreak,
                      size: isWide ? 256 : 244,
                      strokeWidth: 10,
                      onTap: () => tick.isRunning ? c.pauseFocus() : c.startOrResumeFocus(),
                      tapHint: tick.isRunning ? null : c.s.tapDialHint,
                    ),
                };

                return Column(
                  children: [
                    // 600ms Smooth Animated Break Card Slide-In when in Break phase!
                    AnimatedSwitcher(
                      duration: MongezMotion.resolve(context, MongezMotion.celebration),
                      switchInCurve: MongezMotion.spring,
                      transitionBuilder: (child, anim) => SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, -0.25),
                          end: Offset.zero,
                        ).animate(anim),
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                      child: isBreak
                          ? Padding(
                              key: const ValueKey('break_banner'),
                              padding: const EdgeInsets.only(bottom: 14),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 460),
                                child: MongezGlassCard(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  borderColor: fc.secondary.withValues(alpha: 0.6),
                                  child: Row(
                                    children: [
                                      Icon(Icons.coffee_rounded, color: fc.secondary, size: 20),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          c.isArabic
                                              ? 'وقت البريك! ريّح عينيك من الشاشة واستعد للجولة الجاية'
                                              : 'Break time! Step away from the screen & recharge',
                                          style: MongezTypography.body(fc.secondary, weight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(key: ValueKey('no_break')),
                    ),
                    AnimatedSwitcher(
                      duration: MongezMotion.resolve(context, MongezMotion.medium),
                      switchInCurve: MongezMotion.standard,
                      child: clockWidget,
                    ),
                    const SizedBox(height: 18),

                    // Floating Active Objective Pill
                    InkWell(
                      borderRadius: BorderRadius.circular(fc.radius),
                      onTap: _showTaskPicker,
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxWidth: 460),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        decoration: BoxDecoration(
                          color: fc.surface,
                          borderRadius: BorderRadius.circular(fc.radius),
                          border: Border.all(color: fc.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: fc.accentSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.track_changes_rounded, size: 18, color: fc.accent),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.s.activeTask, style: TextStyle(fontSize: 11, color: fc.textMuted)),
                                  const SizedBox(height: 1),
                                  Text(
                                    c.activeTask?.title ?? c.s.noActiveTask,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            if (c.activeTask != null)
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: fc.secondarySoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${c.activeTask!.donePomodoros}/${c.activeTask!.estPomodoros}',
                                    style: TextStyle(
                                      fontFamily: 'MongezMono',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: fc.secondary,
                                    ),
                                  ),
                                ),
                              )
                            else
                              Icon(
                                c.isArabic ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                                color: fc.textMuted,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Sculpted Primary Action Row
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Row(
                        children: [
                          _CircleActionBtn(
                            tooltip: c.s.extendFive,
                            icon: Icons.more_time_rounded,
                            label: '+5m',
                            onTap: () => c.extendFiveMinutes(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: (tick.isRunning ? fc.amber : fc.accent)
                                        .withValues(alpha: 0.30),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: tick.isRunning ? fc.amber : fc.accent,
                                  foregroundColor: fc.accentOnColor,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () {
                                  if (tick.isInOvertime) {
                                    c.endFocusSession(completed: true);
                                  } else {
                                    tick.isRunning ? c.pauseFocus() : c.startOrResumeFocus();
                                  }
                                },
                                icon: tick.isInOvertime
                                    ? const Icon(Icons.check_circle_rounded, size: 22)
                                    : MongezPlayPauseMorph(
                                        isPlaying: tick.isRunning,
                                        color: fc.accentOnColor,
                                        size: 22,
                                      ),
                                label: Text(
                                  tick.isInOvertime
                                      ? c.s.finishAndBreak
                                      : (tick.isRunning ? c.s.pauseFocus : c.s.startFocus),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          _CircleActionBtn(
                            tooltip: isBreak ? c.s.skipBreak : c.s.endFocus,
                            icon: isBreak ? Icons.skip_next_rounded : Icons.stop_rounded,
                            color: isBreak ? fc.secondary : fc.danger,
                            onTap: () => c.endFocusSession(completed: false),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // 4-Tile Tactile Studio Dock (Alarm · Rain & Spotify · Parking Lot · Vault/Desk)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.35,
                children: [
                  _StudioActionTile(
                    icon: Icons.alarm_rounded,
                    title: c.s.alarmTitle,
                    subtitle: c.alarmEnabled
                        ? (c.isArabic ? 'شغال · تلقائي' : 'ON · Auto-Cycle')
                        : (c.isArabic ? 'مقفول' : 'Muted'),
                    active: c.alarmEnabled,
                    accent: fc.accent,
                    onTap: () => MongezSheets.showAlarmSheet(context, c),
                  ),
                  _StudioActionTile(
                    icon: c.soundService.current != FocusSoundscape.off
                        ? Icons.water_drop_rounded
                        : Icons.music_note_rounded,
                    title: c.isArabic ? 'مطر و Spotify' : 'Rain & Spotify',
                    subtitle: c.soundService.current != FocusSoundscape.off
                        ? (c.isArabic ? 'الصوت شغال' : 'Audio Playing')
                        : (c.spotifyPlaylists.isNotEmpty
                            ? c.selectedSpotifyPlaylist?.title ?? 'Spotify'
                            : (c.isArabic ? 'صامت' : 'Off')),
                    active: c.soundService.current != FocusSoundscape.off || c.autoSpotifyOnFocus,
                    accent: fc.secondary,
                    onTap: () => MongezSheets.showAudioSpotifySheet(context, c),
                  ),
                  _StudioActionTile(
                    icon: Icons.lightbulb_outline_rounded,
                    title: c.s.parkingTitle,
                    subtitle: c.isArabic
                        ? '${c.parkingNotes.length} فكرة محفوظة'
                        : '${c.parkingNotes.length} captured',
                    active: c.parkingNotes.isNotEmpty,
                    accent: fc.amber,
                    onTap: () => MongezSheets.showParkingLotSheet(context, c),
                  ),
                  _StudioActionTile(
                    icon: c.localRole == DeviceRole.tablet
                        ? Icons.tablet_mac_rounded
                        : Icons.lock_outline_rounded,
                    title: c.localRole == DeviceRole.tablet ? c.s.deskModeBtn : c.s.vaultModeBtn,
                    subtitle: c.remotePhoneDnd
                        ? (c.isArabic ? 'DND شغال 🔒' : 'DND Active 🔒')
                        : (c.isArabic ? '${c.mutedAppsCount} تطبيق مقفول' : '${c.mutedAppsCount} muted'),
                    active: c.remotePhoneDnd,
                    accent: fc.danger,
                    onTap: () {
                      if (c.localRole == DeviceRole.tablet) {
                        c.setTabletDeskMode(true);
                      } else {
                        c.setPhoneVaultOpen(true);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        );

        if (!isWide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
            child: Center(child: heroStage),
          );
        }

        // Wide Desktop / Tablet Landscape 2-Column Cockpit
        return SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 7,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                    child: Center(child: heroStage),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    // Live Remote Phone Control Quick Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.shield_outlined, size: 18, color: fc.accent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(c.s.shieldTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                ),
                                Switch(
                                  value: c.remotePhoneDnd,
                                  onChanged: (v) => c.togglePhoneDndNow(forceValue: v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (final app in c.managedApps.take(5))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 7),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: fc.surfaceSub,
                                    borderRadius: BorderRadius.circular(fc.radiusSm),
                                    border: Border.all(color: fc.border),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        app.isMuted ? Icons.notifications_off_outlined : Icons.notifications_none_rounded,
                                        size: 16,
                                        color: app.isMuted ? fc.danger : fc.secondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(app.appLabel, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                                      ),
                                      Switch(
                                        value: app.isMuted,
                                        onChanged: (_) => c.toggleAppMuted(app.packageName),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Inline Quick Parking Lot for Desktop
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.s.parkingTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _parkingCtrl,
                                    onSubmitted: (v) {
                                      c.addParkingNote(v);
                                      _parkingCtrl.clear();
                                    },
                                    decoration: InputDecoration(hintText: c.s.parkingHint),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.filled(
                                  style: IconButton.styleFrom(backgroundColor: fc.accent, foregroundColor: fc.accentOnColor),
                                  onPressed: () {
                                    c.addParkingNote(_parkingCtrl.text);
                                    _parkingCtrl.clear();
                                  },
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (final n in c.parkingNotes.take(4))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Expanded(child: Text(n.content, style: const TextStyle(fontSize: 12.5))),
                                    IconButton(
                                      iconSize: 16,
                                      onPressed: () => c.convertParkingToTask(n),
                                      icon: Icon(Icons.arrow_upward_rounded, color: fc.secondary),
                                    ),
                                    IconButton(
                                      iconSize: 16,
                                      onPressed: () => c.deleteParkingNote(n.id),
                                      icon: Icon(Icons.close_rounded, color: fc.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? fc.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'MongezMono',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? fc.accentOnColor : fc.textMuted,
          ),
        ),
      ),
    );
  }
}

class _CircleActionBtn extends StatelessWidget {
  const _CircleActionBtn({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.label,
    this.color,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: fc.surface,
            shape: BoxShape.circle,
            border: Border.all(color: fc.border),
          ),
          alignment: Alignment.center,
          child: label != null
              ? Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    label!,
                    style: TextStyle(
                      fontFamily: 'MongezMono',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: color ?? fc.textPrimary,
                    ),
                  ),
                )
              : Icon(icon, size: 22, color: color ?? fc.textPrimary),
        ),
      ),
    );
  }
}

class _HudMetricPill extends StatelessWidget {
  const _HudMetricPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.16) : fc.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? color : fc.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'MongezMono',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: active ? color : fc.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioActionTile extends StatefulWidget {
  const _StudioActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_StudioActionTile> createState() => _StudioActionTileState();
}

class _StudioActionTileState extends State<_StudioActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOutCubic,
      child: InkWell(
        borderRadius: BorderRadius.circular(fc.radiusSm),
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          setState(() => _pressed = false);
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: fc.surface,
            borderRadius: BorderRadius.circular(fc.radiusSm),
            border: Border.all(
              color: widget.active ? widget.accent.withValues(alpha: 0.45) : fc.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.active ? widget.accent.withValues(alpha: 0.16) : fc.surfaceSub,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(widget.icon, size: 18, color: widget.active ? widget.accent : fc.textMuted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: widget.active ? widget.accent : fc.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
