import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../state/app_controller.dart';
import '../widgets/alarm_and_audio_sheets.dart';

/// Full User Control & Appearance Studio Screen:
/// - 3 Flagship Visual Styles (Warm Zen Studio / Obsidian Precision / Hardware Tactile)
/// - 6 Accent Color Swatches (Style Default, Emerald, Ocean, Indigo, Gold, Crimson)
/// - Corner Roundness (Sharp / Balanced / Soft)
/// - UI Text Size Slider (90% - 115%) + Ambient Backdrop Switch
/// - Dark Mode / Light Mode + Egyptian Arabic (RTL) / English (LTR)
/// - Pomodoro & Daily Alarms shortcut + Android Home Screen Widgets Guide
/// - Real SQLite DB Info + Full JSON Backup Export & Restore
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _backupMessage;

  Future<void> _exportBackup() async {
    final path = await widget.controller.exportBackupToFile();
    if (!mounted) return;
    setState(() {
      _backupMessage = widget.controller.isArabic
          ? 'تم حفظ النسخة الاحتياطية في:\n$path'
          : 'Backup saved successfully to:\n$path';
    });
  }

  Future<void> _importBackup() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    final path = res?.files.single.path;
    if (path == null) return;
    await widget.controller.importBackupFromFile(path);
    if (!mounted) return;
    setState(() {
      _backupMessage = widget.controller.isArabic
          ? 'تم استرجاع كل بياناتك بنجاح!'
          : 'All your Mongez data has been restored!';
    });
  }

  Future<void> _exportLogs() async {
    final path = await widget.controller.exportDiagnosticLogs();
    if (!mounted) return;
    setState(() {
      _backupMessage = widget.controller.isArabic
          ? 'تم تصدير سجل الأعطال (بدون أي كلمات سر) إلى:\n$path'
          : 'Diagnostic logs exported (secrets redacted) to:\n$path';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final fc = context.fc;
        final activeCorner = c.cornerStyle ??
            switch (c.visualStyle) {
              AppVisualStyle.hardware => CornerStyle.sharp,
              AppVisualStyle.obsidian => CornerStyle.balanced,
              AppVisualStyle.warmZen => CornerStyle.soft,
            };

        return SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.s.settingsTitle,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),

                  // ========== APPEARANCE STUDIO ==========
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.palette_outlined, size: 19, color: fc.accent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  c.s.appearanceSection,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // 1. Visual Design Style Picker
                          Text(
                            c.s.visualStyleLabel,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fc.textMuted),
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (_, box) {
                              final wide = box.maxWidth >= 560;
                              final cards = [
                                _StyleOptionCard(
                                  title: c.s.styleObsidian,
                                  selected: c.visualStyle == AppVisualStyle.obsidian,
                                  swatches: const [Color(0xFF09090D), Color(0xFF7C5CFF), Color(0xFF4FC3F7)],
                                  onTap: () => c.setVisualStyle(AppVisualStyle.obsidian),
                                ),
                                _StyleOptionCard(
                                  title: c.s.styleWarmZen,
                                  selected: c.visualStyle == AppVisualStyle.warmZen,
                                  swatches: const [Color(0xFF1C1A17), Color(0xFFE8824A), Color(0xFF6CBF93)],
                                  onTap: () => c.setVisualStyle(AppVisualStyle.warmZen),
                                ),
                                _StyleOptionCard(
                                  title: c.s.styleHardware,
                                  selected: c.visualStyle == AppVisualStyle.hardware,
                                  swatches: const [Color(0xFF0A0B0C), Color(0xFFFF5526), Color(0xFFC6FF33)],
                                  onTap: () => c.setVisualStyle(AppVisualStyle.hardware),
                                ),
                              ];
                              if (wide) {
                                return Row(
                                  children: [
                                    for (int i = 0; i < cards.length; i++) ...[
                                      Expanded(child: cards[i]),
                                      if (i < cards.length - 1) const SizedBox(width: 10),
                                    ],
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  for (final card in cards)
                                    Padding(padding: const EdgeInsets.only(bottom: 10), child: card),
                                ],
                              );
                            },
                          ),

                          const SizedBox(height: 18),

                          // 2. Custom Accent Color Swatches
                          Text(
                            c.s.accentColorLabel,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fc.textMuted),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final entry in [
                                (AccentColorPreset.styleDefault, c.isArabic ? 'افتراضي' : 'Default', _defaultAccentFor(c.visualStyle)),
                                (AccentColorPreset.emerald, c.isArabic ? 'زمردي' : 'Emerald', const Color(0xFF10B981)),
                                (AccentColorPreset.ocean, c.isArabic ? 'سماوي' : 'Ocean', const Color(0xFF38BDF8)),
                                (AccentColorPreset.indigo, c.isArabic ? 'نيلي' : 'Indigo', const Color(0xFF818CF8)),
                                (AccentColorPreset.gold, c.isArabic ? 'ذهبي' : 'Gold', const Color(0xFFF59E0B)),
                                (AccentColorPreset.crimson, c.isArabic ? 'قرمزي' : 'Crimson', const Color(0xFFF43F5E)),
                              ])
                                _AccentSwatchPill(
                                  label: entry.$2,
                                  color: entry.$3,
                                  selected: c.accentPreset == entry.$1,
                                  onTap: () => c.setAccentPreset(entry.$1),
                                ),
                            ],
                          ),

                          const SizedBox(height: 18),
                          const Divider(),
                          const SizedBox(height: 14),

                          // 3. Corner Roundness
                          _ResponsiveSettingRow(
                            label: c.s.cornerStyleLabel,
                            control: SegmentedButton<CornerStyle>(
                              segments: [
                                ButtonSegment(
                                  value: CornerStyle.sharp,
                                  label: Text(c.s.cornerSharp, style: const TextStyle(fontSize: 12)),
                                ),
                                ButtonSegment(
                                  value: CornerStyle.balanced,
                                  label: Text(c.s.cornerBalanced, style: const TextStyle(fontSize: 12)),
                                ),
                                ButtonSegment(
                                  value: CornerStyle.soft,
                                  label: Text(c.s.cornerSoft, style: const TextStyle(fontSize: 12)),
                                ),
                              ],
                              selected: {activeCorner},
                              onSelectionChanged: (s) => c.setCornerStyle(s.first),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // 4. UI Text Size Slider
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.s.textScaleLabel,
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '${(c.textScale * 100).round()}%',
                                  style: TextStyle(
                                    fontFamily: 'MongezMono',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: fc.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: c.textScale,
                            min: 0.90,
                            max: 1.15,
                            divisions: 5,
                            activeColor: fc.accent,
                            onChanged: (v) => c.setTextScale(v),
                          ),

                          // 5. Ambient Glow / Dot-Matrix Backdrop Switch
                          Material(
                            color: fc.surfaceSub,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              side: BorderSide(color: fc.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile(
                              dense: true,
                              title: Text(
                                c.s.ambientEffectLabel,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              value: c.ambientEnabled,
                              onChanged: c.setAmbientEnabled,
                            ),
                          ),
                          const SizedBox(height: 10),
                          // 5b. Reduce Motion Accessibility Switch (v5.0)
                          Material(
                            color: fc.surfaceSub,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              side: BorderSide(color: fc.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile(
                              dense: true,
                              title: Text(
                                c.isArabic ? 'تقليل الحركة (Reduce Motion)' : 'Reduce Motion (Accessibility)',
                                style: MongezTypography.body(fc.textPrimary, weight: FontWeight.w600),
                              ),
                              value: c.reduceMotion,
                              onChanged: c.setReduceMotion,
                            ),
                          ),

                          const SizedBox(height: 16),
                          const Divider(),
                          const SizedBox(height: 14),

                          // 6. Dark Mode / Light Mode
                          _ResponsiveSettingRow(
                            label: c.s.themeLabel,
                            control: SegmentedButton<ThemeMode>(
                              segments: [
                                ButtonSegment(
                                  value: ThemeMode.dark,
                                  icon: const Icon(Icons.dark_mode_rounded, size: 16),
                                  label: Text(c.s.darkMode, style: const TextStyle(fontSize: 12)),
                                ),
                                ButtonSegment(
                                  value: ThemeMode.light,
                                  icon: const Icon(Icons.light_mode_rounded, size: 16),
                                  label: Text(c.s.lightMode, style: const TextStyle(fontSize: 12)),
                                ),
                              ],
                              selected: {c.themeMode},
                              onSelectionChanged: (s) => c.setThemeMode(s.first),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // 7. Egyptian Arabic (RTL) / English (LTR)
                          _ResponsiveSettingRow(
                            label: c.s.languageLabel,
                            control: SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(
                                  value: 'ar',
                                  label: Text('العربية (مصري)', style: TextStyle(fontSize: 12)),
                                ),
                                ButtonSegment(
                                  value: 'en',
                                  label: Text('English', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                              selected: {c.langCode},
                              onSelectionChanged: (s) => c.setLanguage(s.first),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ========== SAMSUNG FLOATING "LIVE DROP" CAPSULE ==========
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.water_drop_rounded, size: 19, color: fc.secondary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  c.s.liveDropSection,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Material(
                            color: fc.surfaceSub,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              side: BorderSide(color: fc.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile(
                              dense: true,
                              title: Text(
                                c.s.liveDropToggle,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              value: c.liveDropEnabled,
                              onChanged: c.setLiveDropEnabled,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<LiveDropStyle>(
                              segments: [
                                ButtonSegment(
                                  value: LiveDropStyle.mediaCard,
                                  label: Text(c.isArabic ? 'كارت One UI' : 'One UI Card', style: const TextStyle(fontSize: 11)),
                                ),
                                ButtonSegment(
                                  value: LiveDropStyle.auraPill,
                                  label: Text(c.s.dropAuraPill, style: const TextStyle(fontSize: 11)),
                                ),
                                ButtonSegment(
                                  value: LiveDropStyle.bottomDome,
                                  label: Text(c.s.dropBottomDome, style: const TextStyle(fontSize: 11)),
                                ),
                              ],
                              selected: {
                                c.liveDropStyle == LiveDropStyle.liquidDroplet
                                    ? LiveDropStyle.mediaCard
                                    : c.liveDropStyle
                              },
                              onSelectionChanged: (s) => c.setLiveDropStyle(s.first),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Material(
                            color: fc.surfaceSub,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              side: BorderSide(color: fc.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile(
                              dense: true,
                              title: Text(
                                c.isArabic ? 'نغمة هادئة عند انتهاء البريك (بدون رنين مستمر)' : 'Gentle Chime After Break (Never Stuck)',
                                style: MongezTypography.body(fc.textPrimary, weight: FontWeight.w600),
                              ),
                              value: c.breakAlarmGentleChime,
                              onChanged: c.setBreakAlarmGentleChime,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ========== POMODORO & DAILY STUDY ALARMS SHORTCUT ==========
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: fc.accentSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.alarm_rounded, color: fc.accent, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c.s.alarmTitle} · ${c.s.studyAlarmsTitle}',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  c.isArabic
                                      ? '${c.studyAlarms.where((a) => a.enabled).length} منبّه يومي مفعّل · تحكم كامل في نغمة البومودورو'
                                      : '${c.studyAlarms.where((a) => a.enabled).length} daily alarms active · full tone & auto-break controls',
                                  style: TextStyle(fontSize: 12, color: fc.textMuted),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: () => MongezSheets.showAlarmSheet(context, c),
                            child: Text(c.isArabic ? 'فتح المنبّهات' : 'Manage'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ========== ANDROID HOME SCREEN WIDGETS GUIDE ==========
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: fc.secondarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.widgets_rounded, color: fc.secondary, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.s.widgetsGuideTitle,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  c.isArabic
                                      ? '6 ويدجت تفاعلية متكيفة تلقائياً مع الوضع الداكن والفاتح: (1) كبسولة البومودورو، (2) مهام بينتو، (3) قطرة الزجاج الدائرية، (4) الستريك وواتساب VIP، (5) عدّاد الامتحانات والشباتر، (6) شريط التحكم السريع (تايمر + مطر + DND)!'
                                      : '6 Dark & Light adaptive home widgets: (1) Aura Focus Pill, (2) Bento Tasks, (3) Liquid Droplet Orb, (4) Streak & VIP Shield, (5) Exam Countdown Card, (6) Focus + Rain/DND Quick Control Bar!',
                                  style: MongezTypography.body(fc.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ========== REAL SQLITE DATABASE & BACKUP ==========
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.storage_rounded, size: 19, color: fc.secondary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  c.s.dataSection,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            c.s.dbPathLabel,
                            style: TextStyle(fontSize: 11.5, color: fc.textMuted),
                          ),
                          const SizedBox(height: 4),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: fc.surfaceSub,
                                borderRadius: BorderRadius.circular(fc.radiusSm),
                                border: Border.all(color: fc.border),
                              ),
                              child: SelectableText(
                                c.db.dbPath,
                                style: const TextStyle(fontSize: 12, fontFamily: 'MongezMono'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: fc.secondary,
                                  foregroundColor: fc.accentOnColor,
                                ),
                                onPressed: _exportBackup,
                                icon: const Icon(Icons.download_rounded, size: 17),
                                label: Text(
                                  c.s.exportJson,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _importBackup,
                                icon: const Icon(Icons.upload_rounded, size: 17),
                                label: Text(c.s.importJson, style: const TextStyle(fontSize: 12.5)),
                              ),
                              OutlinedButton.icon(
                                onPressed: _exportLogs,
                                icon: const Icon(Icons.bug_report_outlined, size: 17),
                                label: Text(
                                  c.isArabic ? 'تصدير سجل التشخيص' : 'Export Diagnostic Logs',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                          if (_backupMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(_backupMessage!, style: TextStyle(fontSize: 12, color: fc.secondary)),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ========== SHARE WITH FRIENDS ==========
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Icon(Icons.group_add_rounded, size: 24, color: fc.accent),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.s.shareFriendsTitle,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  c.s.shareFriendsBody,
                                  style: TextStyle(fontSize: 12.5, color: fc.textMuted),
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
          ),
        );
      },
    );
  }

  Color _defaultAccentFor(AppVisualStyle style) => switch (style) {
        AppVisualStyle.warmZen => const Color(0xFFE8824A),
        AppVisualStyle.obsidian => const Color(0xFF7C6CFF),
        AppVisualStyle.hardware => const Color(0xFFFF5526),
      };
}

class _ResponsiveSettingRow extends StatelessWidget {
  const _ResponsiveSettingRow({required this.label, required this.control});
  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) {
        if (box.maxWidth >= 520) {
          return Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 12),
              control,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: control),
          ],
        );
      },
    );
  }
}

class _AccentSwatchPill extends StatelessWidget {
  const _AccentSwatchPill({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.18) : fc.surfaceSub,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? color : fc.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: selected
                  ? const Icon(Icons.check_rounded, size: 10, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? color : fc.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StyleOptionCard extends StatelessWidget {
  const _StyleOptionCard({
    required this.title,
    required this.selected,
    required this.swatches,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final List<Color> swatches;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return InkWell(
      borderRadius: BorderRadius.circular(fc.radiusSm),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? fc.accentSoft : fc.surfaceSub,
          borderRadius: BorderRadius.circular(fc.radiusSm),
          border: Border.all(
            color: selected ? fc.accent : fc.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final s in swatches)
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsetsDirectional.only(end: 5),
                    decoration: BoxDecoration(
                      color: s,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24),
                    ),
                  ),
                const Spacer(),
                if (selected) Icon(Icons.check_circle_rounded, size: 17, color: fc.accent),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? fc.accent : fc.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
