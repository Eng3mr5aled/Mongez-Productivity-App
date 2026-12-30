import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../widgets/mongez_primitives.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.controller, this.onNavigateTab});
  final AppController controller;
  final void Function(int tabIndex)? onNavigateTab;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _taskCtrl = TextEditingController();
  final _habitCtrl = TextEditingController();
  String _filter = 'all';
  int _selectedPriority = 1;
  String _selectedTag = '#CSE';

  static const _tags = ['#CSE', '#Coding', '#Study', '#Labs', '#Project', '#Life'];

  @override
  void dispose() {
    _taskCtrl.dispose();
    _habitCtrl.dispose();
    super.dispose();
  }

  Future<void> _openTaskEditor(TaskItem task) async {
    final c = widget.controller;
    final titleCtrl = TextEditingController(text: task.title);
    final notesCtrl = TextEditingController(text: task.notesMd);
    final slotCtrl = TextEditingController(text: task.timeSlot);
    final subCtrl = TextEditingController();
    int prio = task.priority;
    int est = task.estPomodoros;
    String tag = task.tag;
    String recurrence = task.recurrenceRule;
    final suggestedPom = c.calibratedPomodorosFor(tag, est);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final liveTask = c.tasks.firstWhere((t) => t.id == task.id, orElse: () => task);
          return AlertDialog(
            backgroundColor: ctx.fc.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ctx.fc.radius),
              side: BorderSide(color: ctx.fc.border),
            ),
            title: Text(c.isArabic ? 'تفاصيل التاسك' : 'Task Details', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(controller: titleCtrl),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: prio,
                            decoration: InputDecoration(labelText: c.s.priorityLabel),
                            items: const [
                              DropdownMenuItem(value: 0, child: Text('P0 Critical')),
                              DropdownMenuItem(value: 1, child: Text('P1 High')),
                              DropdownMenuItem(value: 2, child: Text('P2 Medium')),
                              DropdownMenuItem(value: 3, child: Text('P3 Low')),
                            ],
                            onChanged: (v) => setModal(() => prio = v ?? 1),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: est.clamp(1, 10),
                            decoration: InputDecoration(labelText: c.s.estPomodoros),
                            items: [
                              for (int i = 1; i <= 10; i++) DropdownMenuItem(value: i, child: Text('$i')),
                            ],
                            onChanged: (v) => setModal(() => est = v ?? 2),
                          ),
                        ),
                      ],
                    ),
                    if (suggestedPom != est) ...[
                      const SizedBox(height: 8),
                      ActionChip(
                        avatar: Icon(Icons.auto_awesome_rounded, size: 15, color: ctx.fc.secondary),
                        label: Text(
                          c.isArabic
                              ? 'تقدير ذكي لـ $tag: $suggestedPom بومودورو'
                              : 'Calibrated for $tag: $suggestedPom pom',
                          style: MongezTypography.label(ctx.fc.secondary, weight: FontWeight.w700),
                        ),
                        onPressed: () => setModal(() => est = suggestedPom.clamp(1, 10)),
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: recurrence,
                      decoration: InputDecoration(
                        labelText: c.isArabic ? 'التكرار التلقائي' : 'Recurrence',
                      ),
                      items: [
                        DropdownMenuItem(value: '', child: Text(c.isArabic ? 'مرة واحدة' : 'One-time')),
                        DropdownMenuItem(value: 'daily', child: Text(c.isArabic ? 'يومياً' : 'Daily')),
                        DropdownMenuItem(value: 'weekdays', child: Text(c.isArabic ? 'أيام الدراسة' : 'Weekdays')),
                        DropdownMenuItem(value: 'weekly', child: Text(c.isArabic ? 'أسبوعياً' : 'Weekly')),
                      ],
                      onChanged: (v) => setModal(() => recurrence = v ?? ''),
                    ),
                    const SizedBox(height: 12),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        controller: slotCtrl,
                        decoration: InputDecoration(
                          labelText: c.s.timeSlotLabel,
                          hintText: 'e.g. 14:00 - 15:30',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 1-Tap Time-Block Presets for Fast Planning
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in _quickTimeSlots())
                          ActionChip(
                            label: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(preset, style: const TextStyle(fontFamily: 'MongezMono', fontSize: 11)),
                            ),
                            onPressed: () => setModal(() => slotCtrl.text = preset),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(labelText: c.s.notesLabel),
                    ),
                    const SizedBox(height: 14),
                    Text(c.s.subtasksLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    for (final sub in liveTask.subtasks)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: sub.isDone,
                        title: Text(
                          sub.title,
                          style: TextStyle(
                            fontSize: 13,
                            decoration: sub.isDone ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        onChanged: (_) async {
                          await c.toggleSubtask(liveTask.id, sub.id);
                          setModal(() {});
                        },
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: subCtrl,
                            decoration: InputDecoration(hintText: c.s.addSubtaskHint),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () async {
                            await c.addSubtask(liveTask.id, subCtrl.text);
                            subCtrl.clear();
                            setModal(() {});
                          },
                          icon: Icon(Icons.add_circle_outline_rounded, color: ctx.fc.accent),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  c.deleteTask(task.id);
                  Navigator.pop(ctx);
                },
                child: Text(c.s.deleteBtn, style: TextStyle(color: ctx.fc.danger)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(c.s.cancelBtn, style: TextStyle(color: ctx.fc.textMuted)),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: ctx.fc.accent, foregroundColor: ctx.fc.accentOnColor),
                onPressed: () {
                  c.updateTask(liveTask.copyWith(
                    title: titleCtrl.text.trim().isEmpty ? liveTask.title : titleCtrl.text.trim(),
                    notesMd: notesCtrl.text,
                    timeSlot: slotCtrl.text.trim(),
                    priority: prio,
                    estPomodoros: est,
                    tag: tag,
                    recurrenceRule: recurrence,
                  ));
                  Navigator.pop(ctx);
                },
                child: Text(c.s.saveBtn),
              ),
            ],
          );
        },
      ),
    );
    titleCtrl.dispose();
    notesCtrl.dispose();
    slotCtrl.dispose();
    subCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final isWide = MediaQuery.of(context).size.width >= 900;
        final todayKey = _todayKey();
        final doneCount = c.tasks.where((t) => t.isCompleted).length;
        final totalCount = c.tasks.length;
        final progress = totalCount == 0 ? 0.0 : doneCount / totalCount;

        final filtered = c.tasks.where((t) {
          if (_filter == 'active') return !t.isCompleted;
          if (_filter == 'done') return t.isCompleted;
          return true;
        }).toList();

        final timeBlocked = c.tasks.where((t) => t.timeSlot.isNotEmpty).toList();

        final progressBanner = Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.s.tasksTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            c.isArabic
                                ? 'خلصت $doneCount من $totalCount · تركيز النهاردة ${c.todayDeepMinutes} دقيقة'
                                : '$doneCount of $totalCount done · ${c.todayDeepMinutes}m focused today',
                            style: TextStyle(fontSize: 12, color: fc.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(fontFamily: 'MongezMono', fontSize: 18, fontWeight: FontWeight.w800, color: fc.secondary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: progress),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: val,
                      minHeight: 7,
                      backgroundColor: fc.surfaceSub,
                      color: fc.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        final mainTasksCard = Column(
          children: [
            progressBanner,
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _taskCtrl,
                            onSubmitted: (_) => _submitTask(),
                            decoration: InputDecoration(hintText: c.s.addTaskHint),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: fc.accent,
                            foregroundColor: fc.accentOnColor,
                            padding: const EdgeInsets.all(13),
                          ),
                          onPressed: _submitTask,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (int p = 0; p <= 3; p++)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ChoiceChip(
                                label: Text(
                                  'P$p',
                                  style: TextStyle(
                                    fontFamily: 'MongezMono',
                                    fontSize: 11.5,
                                    fontWeight: _selectedPriority == p ? FontWeight.w800 : FontWeight.w500,
                                    color: _selectedPriority == p
                                        ? (p == 0 ? fc.danger : fc.accent)
                                        : fc.textPrimary,
                                  ),
                                ),
                                selected: _selectedPriority == p,
                                checkmarkColor: p == 0 ? fc.danger : fc.accent,
                                selectedColor: p == 0 ? fc.dangerSoft : fc.accentSoft,
                                backgroundColor: fc.surfaceSub,
                                side: BorderSide(
                                  color: _selectedPriority == p
                                      ? (p == 0 ? fc.danger : fc.accent)
                                      : fc.borderHighlight,
                                ),
                                onSelected: (_) => setState(() => _selectedPriority = p),
                              ),
                            ),
                          for (final tag in _tags)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ChoiceChip(
                                label: Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: _selectedTag == tag ? FontWeight.w800 : FontWeight.w500,
                                    color: _selectedTag == tag ? fc.secondary : fc.textPrimary,
                                  ),
                                ),
                                selected: _selectedTag == tag,
                                checkmarkColor: fc.secondary,
                                selectedColor: fc.secondarySoft,
                                backgroundColor: fc.surfaceSub,
                                side: BorderSide(
                                  color: _selectedTag == tag ? fc.secondary : fc.borderHighlight,
                                ),
                                onSelected: (_) => setState(() => _selectedTag = tag),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final f in [
                          ('all', c.s.filterAll),
                          ('active', c.s.filterActive),
                          ('done', c.s.filterDone),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: ChoiceChip(
                              label: Text(
                                f.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: _filter == f.$1 ? FontWeight.w800 : FontWeight.w500,
                                  color: _filter == f.$1 ? fc.accent : fc.textPrimary,
                                ),
                              ),
                              selected: _filter == f.$1,
                              checkmarkColor: fc.accent,
                              selectedColor: fc.accentSoft,
                              backgroundColor: fc.surfaceSub,
                              side: BorderSide(
                                color: _filter == f.$1 ? fc.accent : fc.borderHighlight,
                              ),
                              onSelected: (_) => setState(() => _filter = f.$1),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 26),
                        child: Center(
                          child: Text(
                            c.isArabic ? 'مفيش تاسكات هنا — ضيف أول تاسك ليومك!' : 'No tasks here — add your first engineering task!',
                            style: TextStyle(color: fc.textMuted, fontSize: 13),
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final tk = filtered[idx];
                          return Dismissible(
                            key: ValueKey(tk.id),
                            background: Container(
                              alignment: AlignmentDirectional.centerStart,
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(
                                color: fc.secondarySoft,
                                borderRadius: BorderRadius.circular(fc.radiusSm),
                              ),
                              child: Icon(Icons.check_rounded, color: fc.secondary),
                            ),
                            secondaryBackground: Container(
                              alignment: AlignmentDirectional.centerEnd,
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(
                                color: fc.dangerSoft,
                                borderRadius: BorderRadius.circular(fc.radiusSm),
                              ),
                              child: Icon(Icons.delete_outline_rounded, color: fc.danger),
                            ),
                            confirmDismiss: (dir) async {
                              if (dir == DismissDirection.startToEnd) {
                                await c.toggleTaskCompleted(tk.id);
                                return false;
                              }
                              return true;
                            },
                            onDismissed: (_) => c.deleteTask(tk.id),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              onTap: () => _openTaskEditor(tk),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: fc.surfaceSub,
                                  borderRadius: BorderRadius.circular(fc.radiusSm),
                                  border: Border.all(
                                    color: tk.id == c.activeTaskId ? fc.accent : fc.border,
                                  ),
                                ),
                                child: AnimatedOpacity(
                                  duration: MongezMotion.resolve(context, MongezMotion.medium),
                                  opacity: tk.isCompleted ? 0.62 : 1.0,
                                  child: Row(
                                    children: [
                                      MongezCheckDraw(
                                        checked: tk.isCompleted,
                                        semanticLabel: tk.title,
                                        onToggle: () => c.toggleTaskCompleted(tk.id),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tk.title,
                                              style: MongezTypography.body(
                                                tk.isCompleted ? fc.textMuted : fc.textPrimary,
                                                weight: FontWeight.w600,
                                              ).copyWith(
                                                decoration: tk.isCompleted ? TextDecoration.lineThrough : null,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                _Badge(
                                                  text: tk.priorityLabel,
                                                  bg: tk.priority == 0 ? fc.dangerSoft : fc.accentSoft,
                                                  fg: tk.priority == 0 ? fc.danger : fc.accent,
                                                ),
                                                _Badge(text: tk.tag, bg: fc.secondarySoft, fg: fc.secondary),
                                                if (tk.recurrenceRule.isNotEmpty)
                                                  _Badge(
                                                    text: '↻ ${tk.recurrenceRule}',
                                                    bg: fc.amberSoft,
                                                    fg: fc.amber,
                                                  ),
                                                Directionality(
                                                  textDirection: TextDirection.ltr,
                                                  child: Text(
                                                    '${tk.donePomodoros}/${tk.estPomodoros} pom',
                                                    style: MongezTypography.mono(fc.textMuted, size: 12),
                                                  ),
                                                ),
                                                if (tk.timeSlot.isNotEmpty)
                                                  Directionality(
                                                    textDirection: TextDirection.ltr,
                                                    child: Text(tk.timeSlot, style: MongezTypography.mono(fc.accent, size: 12)),
                                                  ),
                                              ],
                                            ),
                                            if (tk.subtasks.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: ClipRRect(
                                                      borderRadius: BorderRadius.circular(999),
                                                      child: LinearProgressIndicator(
                                                        value: tk.subtasks.where((s) => s.isDone).length / tk.subtasks.length,
                                                        minHeight: 4,
                                                        backgroundColor: fc.surface,
                                                        color: fc.secondary,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Directionality(
                                                    textDirection: TextDirection.ltr,
                                                    child: Text(
                                                      '${tk.subtasks.where((s) => s.isDone).length}/${tk.subtasks.length}',
                                                      style: MongezTypography.mono(fc.textMuted, size: 11),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          c.setActiveTask(tk.id);
                                          widget.onNavigateTab?.call(0);
                                        },
                                        child: Text(
                                          tk.id == c.activeTaskId ? c.s.activeNow : c.s.focusOnThis,
                                          style: MongezTypography.label(
                                            tk.id == c.activeTaskId ? fc.accent : fc.textMuted,
                                            weight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        );

        final sidePanel = Column(
          children: [
            // v4.4 Exam Countdown & Syllabus Vertical-Steps Planner (Pin 3 & 4)
            MongezGlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.school_rounded, size: 19, color: fc.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          c.isArabic ? 'عداد الامتحانات وخطة المنهج' : 'Exam Countdown & Syllabus',
                          overflow: TextOverflow.ellipsis,
                          style: MongezTypography.title(fc.textPrimary),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                        onPressed: _showAddExamDialog,
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(c.isArabic ? 'امتحان' : 'Exam', style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (c.examPlans.isEmpty)
                    Text(
                      c.isArabic
                          ? 'ضيف ميعاد امتحانك وعدد الشباتر عشان مُنجِز يقسمهالك بومودورو يومياً.'
                          : 'Add an exam date & chapter count to auto-generate daily Pomodoro targets.',
                      style: MongezTypography.body(fc.textMuted),
                    )
                  else
                    for (final exam in c.examPlans)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: fc.surfaceSub,
                            borderRadius: BorderRadius.circular(fc.radiusSm),
                            border: Border.all(
                              color: exam.daysRemaining <= 3 ? fc.danger.withValues(alpha: 0.6) : fc.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _Badge(text: exam.courseTag, bg: fc.secondarySoft, fg: fc.secondary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      exam.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: MongezTypography.body(fc.textPrimary, weight: FontWeight.w700),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: exam.daysRemaining <= 3 ? fc.dangerSoft : fc.amberSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      c.isArabic ? '${exam.daysRemaining} يوم' : '${exam.daysRemaining}d left',
                                      style: MongezTypography.mono(
                                        exam.daysRemaining <= 3 ? fc.danger : fc.amber,
                                        size: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Pin 3 Step Progress Dots + Bar
                              Row(
                                children: [
                                  Expanded(
                                    child: MongezAnimatedBar(
                                      fraction: exam.progress,
                                      color: fc.secondary,
                                      height: 6,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '${exam.completedChapters}/${exam.totalChapters} ch',
                                      style: MongezTypography.mono(fc.textMuted, size: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    c.isArabic
                                        ? 'الهدف اليومي: ${exam.dailyPomodorosNeeded(focusMinutesPerBlock: c.activeProfile.focusMinutes)} بومودورو'
                                        : 'Daily target: ${exam.dailyPomodorosNeeded(focusMinutesPerBlock: c.activeProfile.focusMinutes)} pom/day',
                                    style: MongezTypography.label(fc.accent, weight: FontWeight.w700),
                                  ),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () => c.incrementExamChapter(exam.id),
                                    child: Text(c.isArabic ? '+1 شابتر' : '+1 Ch', style: const TextStyle(fontSize: 12)),
                                  ),
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () => c.generateTodayTasksFromExam(exam),
                                    child: Text(c.isArabic ? 'توليد مهمة اليوم' : 'Add Today\'s Step', style: const TextStyle(fontSize: 12)),
                                  ),
                                  IconButton(
                                    tooltip: c.s.deleteBtn,
                                    visualDensity: VisualDensity.compact,
                                    iconSize: 16,
                                    onPressed: () => c.deleteExamPlan(exam.id),
                                    icon: Icon(Icons.close_rounded, color: fc.textMuted),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.schedule_rounded, size: 18, color: fc.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.s.timelineTitle,
                            overflow: TextOverflow.ellipsis,
                            style: MongezTypography.title(fc.textPrimary),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _importIcsFile,
                          icon: const Icon(Icons.calendar_month_rounded, size: 15),
                          label: Text(c.isArabic ? 'استيراد .ics' : 'Import .ics', style: const TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (timeBlocked.isEmpty)
                      Text(
                        c.isArabic ? 'اضغط على أي تاسك وحدد لها وقت عشان تظهر هنا.' : 'Tap any task to assign a time slot.',
                        style: TextStyle(fontSize: 12, color: fc.textMuted),
                      )
                    else
                      for (final tk in timeBlocked)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: fc.surfaceSub,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(color: fc.border),
                            ),
                            child: Row(
                              children: [
                                Text(tk.timeSlot, style: TextStyle(fontFamily: 'MongezMono', fontSize: 11.5, fontWeight: FontWeight.w700, color: fc.accent)),
                                const SizedBox(width: 10),
                                Expanded(child: Text(tk.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.repeat_rounded, size: 18, color: fc.secondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.s.habitsTitle,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _habitCtrl,
                            onSubmitted: (v) {
                              c.addHabit(v);
                              _habitCtrl.clear();
                            },
                            decoration: InputDecoration(hintText: c.s.addHabitHint),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: fc.secondary, foregroundColor: fc.accentOnColor),
                          onPressed: () {
                            c.addHabit(_habitCtrl.text);
                            _habitCtrl.clear();
                          },
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final h in c.habits)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: fc.surfaceSub,
                            borderRadius: BorderRadius.circular(fc.radiusSm),
                            border: Border.all(color: fc.border),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: h.isDoneOn(todayKey),
                                activeColor: fc.secondary,
                                onChanged: (_) => c.toggleHabitToday(h.id),
                              ),
                              Expanded(child: Text(h.title, style: const TextStyle(fontSize: 13))),
                              Text('${h.completedDates.length}d', style: TextStyle(fontFamily: 'MongezMono', fontSize: 11.5, color: fc.textMuted)),
                              IconButton(
                                iconSize: 16,
                                onPressed: () => c.deleteHabit(h.id),
                                icon: Icon(Icons.close_rounded, color: fc.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: mainTasksCard),
                    const SizedBox(width: 18),
                    Expanded(flex: 5, child: sidePanel),
                  ],
                )
              : Column(
                  children: [
                    mainTasksCard,
                    const SizedBox(height: 14),
                    sidePanel,
                  ],
                ),
        );
      },
    );
  }

  Future<void> _importIcsFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['ics'],
    );
    final path = res?.files.single.path;
    if (path == null) return;
    await widget.controller.importIcsCalendarFile(path);
  }

  Future<void> _showAddExamDialog() async {
    final c = widget.controller;
    final titleCtrl = TextEditingController();
    final tagCtrl = TextEditingController(text: '#CSE');
    final chaptersCtrl = TextEditingController(text: '6');
    DateTime pickedDate = DateTime.now().add(const Duration(days: 10));

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: ctx.fc.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ctx.fc.radius),
            side: BorderSide(color: ctx.fc.border),
          ),
          title: Text(
            c.isArabic ? 'إضافة امتحان وخطة مذاكرة' : 'Add Exam Syllabus Plan',
            style: MongezTypography.title(ctx.fc.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: c.isArabic ? 'اسم الامتحان (مثال: Operating Systems Midterm)' : 'Exam Title',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: tagCtrl,
                      decoration: InputDecoration(labelText: c.isArabic ? 'المادة (#tag)' : 'Course Tag'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: chaptersCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: c.isArabic ? 'عدد الشباتر' : 'Chapters'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: pickedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) setModal(() => pickedDate = d);
                },
                icon: const Icon(Icons.event_rounded, size: 17),
                label: Text(
                  '${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(c.s.cancelBtn)),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ctx.fc.accent,
                foregroundColor: ctx.fc.accentOnColor,
              ),
              onPressed: () {
                c.addExamPlan(
                  title: titleCtrl.text,
                  courseTag: tagCtrl.text,
                  examDate: pickedDate,
                  totalChapters: int.tryParse(chaptersCtrl.text) ?? 6,
                );
                Navigator.pop(ctx);
              },
              child: Text(c.s.addBtn),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    tagCtrl.dispose();
    chaptersCtrl.dispose();
  }

  void _submitTask() {
    widget.controller.addTask(
      title: _taskCtrl.text,
      tag: _selectedTag,
      priority: _selectedPriority,
    );
    _taskCtrl.clear();
  }

  List<String> _quickTimeSlots() {
    final now = DateTime.now();
    final end = now.add(const Duration(hours: 1));
    String fmt(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return [
      '${fmt(now)} - ${fmt(end)}',
      '09:00 - 11:00',
      '14:00 - 16:00',
      '20:00 - 22:00',
    ];
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.bg, required this.fg});
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontFamily: 'MongezMono', fontSize: 10.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}
