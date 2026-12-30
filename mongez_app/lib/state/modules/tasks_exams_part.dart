part of '../app_controller.dart';

/// Tasks, Recurring Tasks, Exam Syllabus Planner (v4.4), `.ics` Import,
/// Parking Lot, Daily Habits & On-Device Insights (v5.0).
extension TasksExamsModule on AppController {
  Future<void> addTask({
    required String title,
    String tag = '#CSE',
    int priority = 1,
    int estPomodoros = 2,
    String notesMd = '',
    String timeSlot = '',
    String recurrenceRule = '',
    bool broadcast = true,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    String resolvedTag = tag;
    int resolvedPriority = priority;
    final tagMatch = RegExp(r'#[\w\u0600-\u06FF]+').firstMatch(trimmed);
    if (tagMatch != null) resolvedTag = tagMatch.group(0)!;
    final prioMatch = RegExp(r'!p([0-3])', caseSensitive: false).firstMatch(trimmed);
    if (prioMatch != null) resolvedPriority = int.parse(prioMatch.group(1)!);

    final now = DateTime.now();
    final task = TaskItem(
      id: _genId('tsk'),
      title: trimmed,
      notesMd: notesMd,
      tag: resolvedTag,
      priority: resolvedPriority,
      estPomodoros: estPomodoros.clamp(1, 20),
      timeSlot: timeSlot,
      recurrenceRule: recurrenceRule,
      createdAt: now,
      updatedAt: now,
    );
    tasks = _sortedTasks([task, ...tasks]);
    activeTaskId ??= task.id;
    _notify();
    unawaited(db.upsertTask(task));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('task_upsert', task.toSyncJson()));
  }

  List<TaskItem> _sortedTasks(List<TaskItem> list) {
    final copy = [...list];
    copy.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      if (a.priority != b.priority) return a.priority.compareTo(b.priority);
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return copy;
  }

  Future<void> updateTask(TaskItem updated, {bool broadcast = true}) async {
    final withTs = updated.copyWith(updatedAt: DateTime.now());
    final idx = tasks.indexWhere((t) => t.id == withTs.id);
    if (idx >= 0) {
      final copy = [...tasks];
      copy[idx] = withTs;
      tasks = _sortedTasks(copy);
    } else {
      tasks = _sortedTasks([withTs, ...tasks]);
    }
    _notify();
    unawaited(db.upsertTask(withTs));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('task_upsert', withTs.toSyncJson()));
  }

  Future<void> toggleTaskCompleted(String taskId) async {
    HapticFeedback.lightImpact();
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final t = tasks[idx];
    final nextDone = !t.isCompleted;
    await updateTask(t.copyWith(isCompleted: nextDone));

    // v4.4 Recurring task rollover: create fresh occurrence cleanly for next cycle!
    if (nextDone && t.recurrenceRule.isNotEmpty) {
      final nextLabel = switch (t.recurrenceRule) {
        'daily' => isArabic ? 'يومي' : 'Daily',
        'weekdays' => isArabic ? 'أيام الدراسة' : 'Weekdays',
        'weekly' => isArabic ? 'أسبوعي' : 'Weekly',
        _ => t.recurrenceRule,
      };
      await addTask(
        title: t.title,
        tag: t.tag,
        priority: t.priority,
        estPomodoros: t.estPomodoros,
        notesMd: t.notesMd,
        timeSlot: t.timeSlot,
        recurrenceRule: t.recurrenceRule,
      );
      showBanner(isArabic
          ? 'تم إنجاز المهمة المتكررة ($nextLabel) وتجهيز الدورة القادمة ✓'
          : 'Recurring task ($nextLabel) completed — next occurrence queued ✓');
    }
  }

  Future<void> deleteTask(String taskId, {bool broadcast = true, DateTime? deletedAt}) async {
    final ts = deletedAt ?? DateTime.now();
    tasks = tasks.where((t) => t.id != taskId).toList();
    if (activeTaskId == taskId) activeTaskId = null;
    await _recordTombstone('task', taskId, ts);
    _notify();
    unawaited(db.deleteTask(taskId));
    unawaited(_syncHomeWidgets());
    if (broadcast) {
      unawaited(_broadcast('task_delete', {
        'id': taskId,
        'deleted_at': ts.millisecondsSinceEpoch,
      }));
    }
  }

  void setActiveTask(String? taskId, {bool broadcast = true}) {
    HapticFeedback.selectionClick();
    activeTaskId = taskId;
    unawaited(_syncHomeWidgets());
    if (broadcast) _broadcastTimerState();
    _notify();
  }

  Future<void> addSubtask(String taskId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final task = tasks[idx];
    final next = [
      ...task.subtasks,
      SubtaskItem(
        id: _genId('sub'),
        taskId: taskId,
        title: trimmed,
        sortOrder: task.subtasks.length,
      ),
    ];
    await updateTask(task.copyWith(subtasks: next));
  }

  Future<void> toggleSubtask(String taskId, String subId) async {
    HapticFeedback.selectionClick();
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final task = tasks[idx];
    final next = task.subtasks
        .map((s) => s.id == subId ? s.copyWith(isDone: !s.isDone) : s)
        .toList();
    await updateTask(task.copyWith(subtasks: next));
  }

  // ---------- Exam Countdown & Syllabus Planner (v4.4) ----------
  ExamPlanItem? get nextUpcomingExam {
    final upcoming = examPlans.where((e) => e.remainingChapters > 0 || e.daysRemaining >= 0).toList();
    if (upcoming.isEmpty) return null;
    upcoming.sort((a, b) => a.examDate.compareTo(b.examDate));
    return upcoming.first;
  }

  Future<ExamPlanItem> addExamPlan({
    required String title,
    required String courseTag,
    required DateTime examDate,
    required int totalChapters,
    int minutesPerChapter = 50,
    String notes = '',
    bool broadcast = true,
  }) async {
    final tag = courseTag.trim().isEmpty
        ? '#CSE'
        : (courseTag.trim().startsWith('#') ? courseTag.trim() : '#${courseTag.trim()}');
    final plan = ExamPlanItem(
      id: _genId('exm'),
      courseTag: tag,
      title: title.trim().isEmpty ? 'Midterm Exam' : title.trim(),
      examDate: examDate,
      totalChapters: totalChapters.clamp(1, 60),
      completedChapters: 0,
      minutesPerChapter: minutesPerChapter.clamp(20, 240),
      notes: notes.trim(),
      updatedAt: DateTime.now(),
    );
    examPlans = [...examPlans, plan]..sort((a, b) => a.examDate.compareTo(b.examDate));
    _notify();
    unawaited(db.upsertExamPlan(plan));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('exam_upsert', plan.toMap()));
    return plan;
  }

  Future<void> updateExamPlan(ExamPlanItem updated, {bool broadcast = true}) async {
    final withTs = updated.copyWith(updatedAt: DateTime.now());
    final idx = examPlans.indexWhere((e) => e.id == withTs.id);
    if (idx >= 0) {
      final copy = [...examPlans];
      copy[idx] = withTs;
      examPlans = copy..sort((a, b) => a.examDate.compareTo(b.examDate));
    } else {
      examPlans = [...examPlans, withTs]..sort((a, b) => a.examDate.compareTo(b.examDate));
    }
    _notify();
    unawaited(db.upsertExamPlan(withTs));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('exam_upsert', withTs.toMap()));
  }

  Future<void> incrementExamChapter(String examId, {int delta = 1}) async {
    HapticFeedback.selectionClick();
    final idx = examPlans.indexWhere((e) => e.id == examId);
    if (idx < 0) return;
    final e = examPlans[idx];
    final nextDone = (e.completedChapters + delta).clamp(0, e.totalChapters);
    await updateExamPlan(e.copyWith(completedChapters: nextDone));
  }

  Future<void> deleteExamPlan(String examId, {bool broadcast = true, DateTime? deletedAt}) async {
    final ts = deletedAt ?? DateTime.now();
    examPlans = examPlans.where((e) => e.id != examId).toList();
    await _recordTombstone('exam', examId, ts);
    _notify();
    unawaited(db.deleteExamPlan(examId));
    unawaited(_syncHomeWidgets());
    if (broadcast) {
      unawaited(_broadcast('exam_delete', {
        'id': examId,
        'deleted_at': ts.millisecondsSinceEpoch,
      }));
    }
  }

  /// Auto-generates today's focused study task(s) directly from an exam syllabus plan!
  Future<int> generateTodayTasksFromExam(ExamPlanItem exam) async {
    if (exam.remainingChapters <= 0) return 0;
    final neededPom = exam.dailyPomodorosNeeded(focusMinutesPerBlock: activeProfile.focusMinutes);
    final nextCh = exam.completedChapters + 1;
    final title = isArabic
        ? '${exam.title} — شابتر $nextCh من ${exam.totalChapters}'
        : '${exam.title} — Chapter $nextCh/${exam.totalChapters}';
    await addTask(
      title: title,
      tag: exam.courseTag,
      priority: exam.daysRemaining <= 3 ? 0 : 1,
      estPomodoros: neededPom.clamp(1, 8),
      notesMd: exam.notes.isNotEmpty
          ? exam.notes
          : (isArabic ? 'خطة مراجعة تلقائية للامتحان (${exam.daysRemaining} يوم متبقي)' : 'Auto-generated exam syllabus step (${exam.daysRemaining}d left)'),
    );
    showBanner(isArabic
        ? 'تم إضافة خطوة اليوم ($neededPom بومودورو) لـ ${exam.title} ✓'
        : 'Added today\'s study step ($neededPom pomodoros) for ${exam.title} ✓');
    return 1;
  }

  // ---------- `.ics` University Calendar Import (v4.4) ----------
  Future<int> importIcsCalendarContent(String rawIcs, {String defaultTag = '#Uni'}) async {
    final events = IcsParser.parse(rawIcs);
    if (events.isEmpty) return 0;
    int imported = 0;
    for (final ev in events) {
      final low = ev.summary.toLowerCase();
      final isExam = low.contains('exam') ||
          low.contains('midterm') ||
          low.contains('final') ||
          low.contains('امتحان') ||
          low.contains('ميدتيرم');
      if (isExam && ev.start.isAfter(DateTime.now().subtract(const Duration(days: 1)))) {
        await addExamPlan(
          title: ev.summary,
          courseTag: defaultTag,
          examDate: ev.start,
          totalChapters: 6,
          notes: ev.location.isNotEmpty ? 'Location: ${ev.location}' : ev.description,
        );
      } else {
        final noteBody = [
          if (ev.location.isNotEmpty) '📍 ${ev.location}',
          if (ev.description.isNotEmpty) ev.description,
        ].join('\n');
        await addTask(
          title: ev.summary,
          tag: defaultTag,
          priority: 1,
          estPomodoros: 2,
          notesMd: noteBody,
          timeSlot: ev.formattedTimeSlot,
        );
      }
      imported++;
    }
    showBanner(isArabic
        ? 'تم استيراد $imported حدث من ملف التقويم (.ics) بنجاح ✓'
        : 'Imported $imported events from .ics calendar ✓');
    return imported;
  }

  Future<int> importIcsCalendarFile(String filePath, {String defaultTag = '#Uni'}) async {
    try {
      final file = File(filePath);
      if (!file.existsSync()) return 0;
      final raw = await file.readAsString();
      return await importIcsCalendarContent(raw, defaultTag: defaultTag);
    } catch (e) {
      MongezLogger.error('ICS', 'Failed to import .ics file', e);
      return 0;
    }
  }

  // ---------- Parking Lot & Daily Habits ----------
  Future<void> addParkingNote(String content, {bool broadcast = true}) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final note = ParkingNote(
      id: _genId('prk'),
      content: trimmed,
      createdAt: DateTime.now(),
    );
    parkingNotes = [note, ...parkingNotes];
    _notify();
    unawaited(db.upsertParkingNote(note));
    if (broadcast) unawaited(_broadcast('parking_upsert', note.toMap()));
  }

  Future<void> deleteParkingNote(String id, {bool broadcast = true, DateTime? deletedAt}) async {
    final ts = deletedAt ?? DateTime.now();
    parkingNotes = parkingNotes.where((n) => n.id != id).toList();
    await _recordTombstone('parking_note', id, ts);
    _notify();
    unawaited(db.deleteParkingNote(id));
    if (broadcast) {
      unawaited(_broadcast('parking_delete', {
        'id': id,
        'deleted_at': ts.millisecondsSinceEpoch,
      }));
    }
  }

  Future<void> convertParkingToTask(ParkingNote note) async {
    await addTask(title: note.content, tag: '#Inbox', priority: 2);
    await deleteParkingNote(note.id);
  }

  Future<void> addHabit(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final habit = DailyHabit(id: _genId('hab'), title: trimmed);
    habits = [...habits, habit];
    _notify();
    unawaited(db.upsertHabit(habit));
  }

  Future<void> toggleHabitToday(String habitId) async {
    HapticFeedback.selectionClick();
    final idx = habits.indexWhere((h) => h.id == habitId);
    if (idx < 0) return;
    final h = habits[idx];
    final key = _dateKey(DateTime.now());
    final dates = [...h.completedDates];
    if (dates.contains(key)) {
      dates.remove(key);
    } else {
      dates.add(key);
    }
    final updated = h.copyWith(completedDates: dates);
    final copy = [...habits];
    copy[idx] = updated;
    habits = copy;
    _notify();
    unawaited(db.upsertHabit(updated));
  }

  Future<void> deleteHabit(String habitId) async {
    habits = habits.where((h) => h.id != habitId).toList();
    _notify();
    unawaited(db.deleteHabit(habitId));
  }

  // ---------- Real Engineering Analytics & On-Device Insights (v4.4 & v5.0) ----------
  List<CourseWeeklyReport> get weeklyCourseReport => InsightsEngine.buildWeeklyCourseReport(
        tasks: tasks,
        sessions: sessions,
        defaultMinutesPerPomodoro: activeProfile.focusMinutes,
      );

  PeakHourSuggestion get peakFocusSuggestion => InsightsEngine.recommendBestFocusWindow(sessions);

  bool get needsWellnessBreak => InsightsEngine.needsWellnessBreakNudge(sessions);

  int calibratedPomodorosFor(String courseTag, int initialEst) =>
      InsightsEngine.suggestPomodorosForTag(
        courseTag: courseTag,
        userInitialEstimate: initialEst,
        historicalTasks: tasks,
      );

  int urgencyScoreFor(QuarantinedNotification item) => InsightsEngine.scoreNotificationUrgency(
        item,
        vipKeywords.split(','),
      );

  List<QuarantinedNotification> get sortedQuarantinedByUrgency {
    final kw = vipKeywords.split(',');
    final copy = [...quarantined];
    copy.sort((a, b) {
      final sa = InsightsEngine.scoreNotificationUrgency(a, kw);
      final sb = InsightsEngine.scoreNotificationUrgency(b, kw);
      if (sa != sb) return sb.compareTo(sa);
      return b.receivedAt.compareTo(a.receivedAt);
    });
    return copy;
  }
}
