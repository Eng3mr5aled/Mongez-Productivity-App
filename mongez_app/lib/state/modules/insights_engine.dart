import '../../data/models/models.dart';

class CourseWeeklyReport {
  const CourseWeeklyReport({
    required this.courseTag,
    required this.plannedHours,
    required this.actualHours,
    required this.completedSessions,
  });

  final String courseTag;
  final double plannedHours;
  final double actualHours;
  final int completedSessions;

  double get completionRatio =>
      plannedHours <= 0 ? (actualHours > 0 ? 1.0 : 0.0) : (actualHours / plannedHours).clamp(0.0, 2.0);
}

class PeakHourSuggestion {
  const PeakHourSuggestion({
    required this.bestStartHour,
    required this.bestEndHour,
    required this.expectedCompletionRate,
    required this.baselineRate,
    required this.sampleCount,
  });

  final int bestStartHour;
  final int bestEndHour;
  final double expectedCompletionRate;
  final double baselineRate;
  final int sampleCount;

  String get windowLabel {
    String fmt(int h) => '${(h % 24).toString().padLeft(2, '0')}:00';
    return '${fmt(bestStartHour)} – ${fmt(bestEndHour)}';
  }
}

/// 100% On-Device Engineering Insights & Study Analytics Engine (v4.4 & v5.0).
/// Runs locally over SQLite records with zero cloud telemetry.
class InsightsEngine {
  /// Weekly Planned vs. Actual deep-work hours per course `#tag` (last 7 days).
  static List<CourseWeeklyReport> buildWeeklyCourseReport({
    required List<TaskItem> tasks,
    required List<FocusSessionRecord> sessions,
    int defaultMinutesPerPomodoro = 50,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final cutoff = ref.subtract(const Duration(days: 7));
    final plannedMins = <String, double>{};
    final actualMins = <String, double>{};
    final completedCounts = <String, int>{};

    for (final t in tasks) {
      if (t.updatedAt.isBefore(cutoff) && t.isCompleted) continue;
      final tag = t.tag.isEmpty ? '#General' : t.tag;
      plannedMins[tag] = (plannedMins[tag] ?? 0) + (t.estPomodoros * defaultMinutesPerPomodoro);
    }

    for (final s in sessions) {
      if (s.startedAt.isBefore(cutoff)) continue;
      final tag = s.tag.isEmpty ? '#General' : s.tag;
      actualMins[tag] = (actualMins[tag] ?? 0) + (s.elapsedSeconds / 60.0);
      if (s.completed) {
        completedCounts[tag] = (completedCounts[tag] ?? 0) + 1;
      }
    }

    final allTags = {...plannedMins.keys, ...actualMins.keys}.toList()..sort();
    return allTags
        .map((tag) => CourseWeeklyReport(
              courseTag: tag,
              plannedHours: (plannedMins[tag] ?? 0) / 60.0,
              actualHours: (actualMins[tag] ?? 0) / 60.0,
              completedSessions: completedCounts[tag] ?? 0,
            ))
        .toList()
      ..sort((a, b) => b.actualHours.compareTo(a.actualHours));
  }

  /// On-device Bayesian smoothed hour-of-day recommender.
  /// Learns the 2-hour window with highest expected focus completion rate,
  /// regularized toward the global prior so sparse hours never overfit.
  static PeakHourSuggestion recommendBestFocusWindow(List<FocusSessionRecord> sessions) {
    if (sessions.isEmpty) {
      return const PeakHourSuggestion(
        bestStartHour: 20,
        bestEndHour: 22,
        expectedCompletionRate: 0.0,
        baselineRate: 0.0,
        sampleCount: 0,
      );
    }

    final totalDone = sessions.where((s) => s.completed).length;
    final globalPrior = totalDone / sessions.length;
    const double priorWeight = 2.0;

    int bestHour = 20;
    double bestScore = -1.0;

    for (int startH = 0; startH < 24; startH++) {
      final h2 = (startH + 1) % 24;
      final bucket = sessions.where((s) {
        final h = s.startedAt.hour;
        return h == startH || h == h2;
      }).toList();
      if (bucket.isEmpty) continue;
      final done = bucket.where((s) => s.completed).length;
      final avgDurBonus =
          bucket.fold<int>(0, (sum, s) => sum + s.elapsedSeconds) / (bucket.length * 3600.0);
      final smoothedRate = (done + priorWeight * globalPrior) / (bucket.length + priorWeight);
      final score = smoothedRate + (avgDurBonus * 0.08);
      if (score > bestScore) {
        bestScore = score;
        bestHour = startH;
      }
    }

    final bestBucket = sessions.where((s) {
      final h = s.startedAt.hour;
      return h == bestHour || h == (bestHour + 1) % 24;
    }).toList();
    final bestRate = bestBucket.isEmpty
        ? globalPrior
        : (bestBucket.where((s) => s.completed).length + priorWeight * globalPrior) /
            (bestBucket.length + priorWeight);

    return PeakHourSuggestion(
      bestStartHour: bestHour,
      bestEndHour: (bestHour + 2) % 24,
      expectedCompletionRate: bestRate.clamp(0.0, 1.0),
      baselineRate: globalPrior,
      sampleCount: sessions.length,
    );
  }

  /// Learns calibrated Pomodoro estimate per course `#tag` by comparing historical
  /// actual Pomodoros against user estimates (shrinks smoothly toward prior when few tasks exist).
  static int suggestPomodorosForTag({
    required String courseTag,
    required int userInitialEstimate,
    required List<TaskItem> historicalTasks,
  }) {
    final matching = historicalTasks
        .where((t) => t.tag.toLowerCase() == courseTag.toLowerCase() && t.donePomodoros > 0 && t.estPomodoros > 0)
        .toList();
    if (matching.isEmpty) return userInitialEstimate.clamp(1, 20);

    double totalDone = 0;
    double totalEst = 0;
    for (final t in matching) {
      totalDone += t.donePomodoros;
      totalEst += t.estPomodoros;
    }
    // Bayesian shrinkage with pseudo-count = 2 tasks at ratio 1.0
    final ratio = (totalDone + 2.0) / (totalEst + 2.0);
    return (userInitialEstimate * ratio).round().clamp(1, 20);
  }

  /// On-device urgency scorer (0..100) for quarantined notifications so truly urgent
  /// alerts surface at the top of the Quarantine Box during breaks.
  static int scoreNotificationUrgency(
    QuarantinedNotification item,
    List<String> vipKeywords,
  ) {
    int score = 15;
    final text = '${item.sender} ${item.bodyPreview}'.toLowerCase();

    for (final kw in vipKeywords) {
      final clean = kw.trim().toLowerCase();
      if (clean.isNotEmpty && text.contains(clean)) {
        score += 45;
        break;
      }
    }

    const urgentTokens = [
      'otp', 'code', 'verify', 'urgent', 'emergency', 'deadline', 'exam',
      'quiz', 'call me', 'عاجل', 'ضروري', 'امتحان', 'كويز', 'اتصل', 'كود', 'تأكيد',
    ];
    for (final tok in urgentTokens) {
      if (text.contains(tok)) {
        score += 28;
        break;
      }
    }

    if (item.bodyPreview.contains('?') || item.bodyPreview.contains('؟')) {
      score += 10;
    }
    if (item.packageName.contains('whatsapp') || item.packageName.contains('phone')) {
      score += 8;
    }
    return score.clamp(0, 100);
  }

  /// Gentle on-device wellness/overwork check (inspired by Pin 6 Sotto).
  /// Returns true if the user logged >= 180 minutes in the last 4 hours without long rest.
  static bool needsWellnessBreakNudge(List<FocusSessionRecord> sessions, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final windowStart = ref.subtract(const Duration(hours: 4));
    int recentSecs = 0;
    for (final s in sessions) {
      if (s.endedAt.isAfter(windowStart)) {
        recentSecs += s.elapsedSeconds;
      }
    }
    return recentSecs >= 180 * 60;
  }
}
