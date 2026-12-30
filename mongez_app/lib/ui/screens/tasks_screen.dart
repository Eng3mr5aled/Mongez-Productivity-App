import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';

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
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: tk.isCompleted,
                                      activeColor: fc.secondary,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      onChanged: (_) => c.toggleTaskCompleted(tk.id),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tk.title,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              decoration: tk.isCompleted ? TextDecoration.lineThrough : null,
                                              color: tk.isCompleted ? fc.textMuted : fc.textPrimary,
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
                                              Directionality(
                                                textDirection: TextDirection.ltr,
                                                child: Text(
                                                  '${tk.donePomodoros}/${tk.estPomodoros} pom',
                                                  style: TextStyle(fontFamily: 'MongezMono', fontSize: 11, color: fc.textMuted),
                                                ),
                                              ),
                                              if (tk.timeSlot.isNotEmpty)
                                                Directionality(
                                                  textDirection: TextDirection.ltr,
                                                  child: Text(tk.timeSlot, style: TextStyle(fontSize: 11, color: fc.accent)),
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
                                                    style: TextStyle(fontFamily: 'MongezMono', fontSize: 10.5, color: fc.textMuted),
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
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: tk.id == c.activeTaskId ? fc.accent : fc.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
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
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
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
