import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../state/app_controller.dart';
import '../widgets/mongez_primitives.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final fc = context.fc;
        final heat = c.heatmap84Days;
        final byTag = c.minutesByTag;
        final maxTagMins = byTag.values.isEmpty ? 1 : byTag.values.reduce((a, b) => a > b ? a : b);
        final peakRec = c.peakFocusSuggestion;
        final weeklyCourses = c.weeklyCourseReport;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.s.statsTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),

          // 4 KPI Telemetry Cards
          LayoutBuilder(
            builder: (_, constraints) {
              final cols = constraints.maxWidth >= 700 ? 4 : 2;
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: cols == 4 ? 1.75 : 1.55,
                children: [
                  _KpiCard(label: c.s.fayeqScore, value: '${c.dailyFayeqScore}%', accent: fc.secondary),
                  _KpiCard(
                    label: c.s.deepHoursToday,
                    value: '${(c.todayDeepMinutes / 60).toStringAsFixed(1)}h',
                    accent: fc.accent,
                  ),
                  _KpiCard(label: c.s.totalBlocked, value: '${c.quarantined.length}', accent: fc.amber),
                  _KpiCard(label: c.s.streakDays, value: '${c.currentStreakDays}d', accent: fc.textPrimary),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          // v5.0 On-Device Smart Peak Focus Window Recommender (100% Local)
          MongezGlassCard(
            padding: const EdgeInsets.all(18),
            borderColor: fc.accent.withValues(alpha: 0.45),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: fc.accentSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(Icons.auto_awesome_rounded, color: fc.accent, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.isArabic ? 'أفضل وقت تركيز لك (تحليل محلي ذكي)' : 'On-Device Peak Focus Window',
                        style: MongezTypography.title(fc.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        peakRec.sampleCount == 0
                            ? (c.isArabic
                                ? 'ابدأ جلسات البومودورو ومُنجِز هيتعلّم تلقائياً أنسب ساعتين في يومك.'
                                : 'Complete a few focus sessions and Mongez will learn your highest-output 2-hour window locally.')
                            : (c.isArabic
                                ? 'أعلى نسبة إنجاز عندك بين ${peakRec.windowLabel} (${(peakRec.expectedCompletionRate * 100).round()}% إتمام مقابل ${(peakRec.baselineRate * 100).round()}% متوسطك العام).'
                                : 'Highest completion rate at ${peakRec.windowLabel} (${(peakRec.expectedCompletionRate * 100).round()}% vs ${(peakRec.baselineRate * 100).round()}% baseline across ${peakRec.sampleCount} sessions).'),
                        style: MongezTypography.body(fc.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // v4.4 Weekly Planned vs. Actual Hours per Course Report
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.compare_arrows_rounded, size: 19, color: fc.secondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          c.isArabic ? 'تقرير الأسبوع: المخطط مقابل الفعلي لكل مادة' : 'Weekly Report: Planned vs. Actual Hours',
                          style: MongezTypography.title(fc.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (weeklyCourses.isEmpty)
                    Text(c.s.noSessionsYet, style: MongezTypography.body(fc.textMuted))
                  else
                    for (final row in weeklyCourses)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(row.courseTag, style: MongezTypography.body(fc.textPrimary, weight: FontWeight.w700)),
                                ),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    '${row.actualHours.toStringAsFixed(1)}h / ${row.plannedHours.toStringAsFixed(1)}h',
                                    style: MongezTypography.mono(fc.secondary, size: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            MongezAnimatedBar(
                              fraction: row.completionRatio.clamp(0.0, 1.0),
                              color: row.completionRatio >= 0.85 ? fc.secondary : fc.accent,
                              height: 7,
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 12-Week Engineering Focus Heatmap
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.grid_view_rounded, size: 18, color: fc.secondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(c.s.heatmapTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                      Text(
                        '${c.totalDeepHours.toStringAsFixed(1)}h total',
                        style: TextStyle(fontSize: 12, color: fc.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 14,
                      crossAxisSpacing: 5,
                      mainAxisSpacing: 5,
                    ),
                    itemCount: heat.length,
                    itemBuilder: (_, i) {
                      final lvl = heat[i];
                      final color = lvl == 0
                          ? fc.surfaceSub
                          : fc.secondary.withValues(alpha: 0.25 + lvl * 0.18);
                      return Container(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: fc.border),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Pin 3 Inspired Peak Deep-Work Hours Animated Bar Chart
          Builder(
            builder: (context) {
              final periods = c.focusMinutesByPeriod;
              final maxP = periods.values.fold<int>(1, (m, v) => v > m ? v : m);
              final labels = [
                ('morning', c.isArabic ? 'صباحاً' : 'Morning', const Color(0xFF4FC3F7)),
                ('afternoon', c.isArabic ? 'ظهراً' : 'Afternoon', fc.accent),
                ('evening', c.isArabic ? 'مساءً' : 'Evening', const Color(0xFF2CE5A7)),
                ('night', c.isArabic ? 'ليلاً' : 'Night', fc.amber),
              ];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_graph_rounded, size: 18, color: fc.accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              c.s.peakHoursTitle,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 118,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final item in labels)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          '${periods[item.$1] ?? 0}m',
                                          style: TextStyle(
                                            fontFamily: 'MongezMono',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: item.$3,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      MongezAnimatedBar(
                                        fraction: (periods[item.$1] ?? 0) / maxP,
                                        color: item.$3,
                                        vertical: true,
                                        maxHeight: 62,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11, color: fc.textMuted),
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
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Time by Engineering Tag/Project
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.s.tagBreakdown, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (byTag.isEmpty)
                    Text(c.s.noSessionsYet, style: TextStyle(fontSize: 12.5, color: fc.textMuted))
                  else
                    for (final entry in byTag.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(entry.key, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                Text('${entry.value} min', style: TextStyle(fontSize: 12, color: fc.textMuted)),
                              ],
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: entry.value / maxTagMins,
                                minHeight: 7,
                                backgroundColor: fc.surfaceSub,
                                color: fc.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Recent Persisted Focus Sessions Log
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.s.recentSessions, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (c.sessions.isEmpty)
                    Text(c.s.noSessionsYet, style: TextStyle(fontSize: 12.5, color: fc.textMuted))
                  else
                    for (final s in c.sessions.take(15))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: fc.surfaceSub,
                            borderRadius: BorderRadius.circular(fc.radiusSm),
                            border: Border.all(color: fc.border),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                s.completed ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                                size: 17,
                                color: s.completed ? fc.secondary : fc.amber,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.taskTitle.isEmpty ? s.tag : s.taskTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${s.startedAt.year}-${s.startedAt.month.toString().padLeft(2, '0')}-${s.startedAt.day.toString().padLeft(2, '0')} · ${s.tag}',
                                      style: TextStyle(fontSize: 11, color: fc.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${(s.elapsedSeconds / 60).round()} min',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fc.accent),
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
      ),
    );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value, required this.accent});
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: fc.textMuted)),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                value,
                style: TextStyle(
                  fontFamily: 'MongezMono',
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
