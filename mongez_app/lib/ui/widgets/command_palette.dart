import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';

class _QuickCmd {
  const _QuickCmd({
    required this.icon,
    required this.labelEn,
    required this.labelAr,
    required this.keywords,
    required this.onRun,
  });

  final IconData icon;
  final String labelEn;
  final String labelAr;
  final String keywords;
  final VoidCallback onRun;
}

/// Engineer keyboard-first Command Palette (Ctrl+K on Windows 11).
class CommandPaletteDialog extends StatefulWidget {
  const CommandPaletteDialog({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  final AppController controller;
  final void Function(int tabIndex) onNavigate;

  static Future<void> show(
    BuildContext context, {
    required AppController controller,
    required void Function(int tabIndex) onNavigate,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => CommandPaletteDialog(
        controller: controller,
        onNavigate: onNavigate,
      ),
    );
  }

  @override
  State<CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends State<CommandPaletteDialog> {
  final _input = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  List<_QuickCmd> _buildCommands() {
    final c = widget.controller;
    return [
      _QuickCmd(
        icon: c.isTimerRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
        labelEn: c.isTimerRunning ? 'Pause Focus Timer' : 'Start Focus Session & Vault Phone',
        labelAr: c.isTimerRunning ? 'إيقاف الجلسة مؤقتاً' : 'ابدأ جلسة تركيز واقفل الموبايل',
        keywords: 'focus start pause timer pomodoro تركيز بومودورو',
        onRun: () => c.isTimerRunning ? c.pauseFocus() : c.startOrResumeFocus(),
      ),
      _QuickCmd(
        icon: Icons.bolt_rounded,
        labelEn: 'Preset: Deep Coding (50/10)',
        labelAr: 'بروفايل: كودينج عميق (50/10)',
        keywords: 'deep 50 coding profile كودينج',
        onRun: () => c.selectProfile('deep'),
      ),
      _QuickCmd(
        icon: Icons.timer_outlined,
        labelEn: 'Preset: Classic Pomodoro (25/5)',
        labelAr: 'بروفايل: بومودورو كلاسيك (25/5)',
        keywords: 'classic 25 pomodoro كلاسيك',
        onRun: () => c.selectProfile('classic'),
      ),
      _QuickCmd(
        icon: Icons.notifications_off_rounded,
        labelEn: 'Mute All Social Apps on Phone',
        labelAr: 'اقفل إشعارات كل السوشيال ميديا على الموبايل',
        keywords: 'mute social whatsapp instagram shield سوشيال كتم',
        onRun: () => c.muteAllSocialApps(),
      ),
      _QuickCmd(
        icon: Icons.notifications_active_outlined,
        labelEn: 'Allow All Phone Notifications',
        labelAr: 'افتح إشعارات كل التطبيقات',
        keywords: 'allow unmute free open افتح',
        onRun: () => c.allowAllApps(),
      ),
      _QuickCmd(
        icon: Icons.do_not_disturb_on_rounded,
        labelEn: 'Toggle Phone Do-Not-Disturb (DND)',
        labelAr: 'تفعيل/إلغاء عدم الإزعاج على الموبايل',
        keywords: 'dnd silent ازعاج صامت',
        onRun: () => c.togglePhoneDndNow(),
      ),
      _QuickCmd(
        icon: Icons.translate_rounded,
        labelEn: 'Switch Language: Egyptian Arabic ↔ English',
        labelAr: 'تغيير اللغة: مصري ↔ إنجليزي',
        keywords: 'language arabic english لغة عربي مصري',
        onRun: () => c.toggleLanguage(),
      ),
      _QuickCmd(
        icon: Icons.dark_mode_rounded,
        labelEn: 'Toggle Dark / Light Mode',
        labelAr: 'تغيير الوضع الداكن / الفاتح',
        keywords: 'theme dark light داكن فاتح مظهر',
        onRun: () => c.toggleTheme(),
      ),
      _QuickCmd(
        icon: Icons.picture_in_picture_alt_rounded,
        labelEn: 'Toggle Mini Floating HUD',
        labelAr: 'تفعيل الوضع المصغّر العايم',
        keywords: 'hud mini compact floating مصغر',
        onRun: () => c.setMiniHudMode(!c.isMiniHudMode),
      ),
      _QuickCmd(
        icon: Icons.water_drop_outlined,
        labelEn: 'Toggle Rain Sound (Offline)',
        labelAr: 'تشغيل/إيقاف صوت المطر',
        keywords: 'rain sound audio مطر صوت',
        onRun: () => c.soundService.setSoundscape(
          c.soundService.current == FocusSoundscape.softRain
              ? FocusSoundscape.off
              : FocusSoundscape.softRain,
        ),
      ),
      _QuickCmd(
        icon: Icons.music_note_rounded,
        labelEn: 'Play / Pause Spotify Media',
        labelAr: 'تشغيل / إيقاف Spotify',
        keywords: 'spotify music playlist سبوتيفاي',
        onRun: () => c.mediaControl.sendMediaPlayPause(),
      ),
      _QuickCmd(
        icon: Icons.checklist_rounded,
        labelEn: 'Go to Daily Tasks',
        labelAr: 'افتح مهام اليوم',
        keywords: 'tasks todo مهام تاسك',
        onRun: () => widget.onNavigate(1),
      ),
      _QuickCmd(
        icon: Icons.draw_outlined,
        labelEn: 'Go to Samsung Notes & Live S-Pen Canvas',
        labelAr: 'افتح نوتس التابلت والسبورة الحية',
        keywords: 'samsung notes canvas tab pen نوتس سبورة تابلت',
        onRun: () => widget.onNavigate(2),
      ),
      _QuickCmd(
        icon: Icons.shield_outlined,
        labelEn: 'Go to Phone Shield & Quarantine',
        labelAr: 'افتح التحكم في الموبايل وصندوق الانتظار',
        keywords: 'shield phone quarantine موبايل اشعارات',
        onRun: () => widget.onNavigate(3),
      ),
      _QuickCmd(
        icon: Icons.bar_chart_rounded,
        labelEn: 'Go to Engineering Metrics',
        labelAr: 'افتح إحصائيات الإنجاز',
        keywords: 'stats metrics heatmap احصائيات',
        onRun: () => widget.onNavigate(4),
      ),
      _QuickCmd(
        icon: Icons.devices_rounded,
        labelEn: 'Go to Devices & QR Pairing',
        labelAr: 'افتح ربط الأجهزة (QR / LAN)',
        keywords: 'devices pair qr lan sync اجهزة ربط',
        onRun: () => widget.onNavigate(5),
      ),
      _QuickCmd(
        icon: Icons.tune_rounded,
        labelEn: 'Go to Settings & Appearance',
        labelAr: 'افتح الإعدادات والمظهر (Appearance)',
        keywords: 'settings appearance style theme backup اعدادات مظهر',
        onRun: () => widget.onNavigate(6),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final c = widget.controller;
    final isAr = c.isArabic;
    final q = _query.trim().toLowerCase();

    final all = _buildCommands();
    final filtered = q.isEmpty
        ? all
        : all.where((cmd) {
            final text = '${cmd.labelEn} ${cmd.labelAr} ${cmd.keywords}'.toLowerCase();
            return text.contains(q);
          }).toList();

    return Dialog(
      backgroundColor: fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: fc.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _input,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (v) {
                  final text = v.trim();
                  if (text.toLowerCase().startsWith('add ')) {
                    c.addTask(title: text.substring(4));
                    Navigator.of(context).pop();
                  } else if (filtered.isNotEmpty) {
                    filtered.first.onRun();
                    Navigator.of(context).pop();
                  }
                },
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.terminal_rounded, color: fc.cyan, size: 20),
                  hintText: c.s.cmdPlaceholder,
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: fc.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: fc.border),
                      ),
                      child: Text(
                        'ESC',
                        style: TextStyle(fontSize: 11, color: fc.textMuted),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(8),
                children: [
                  if (q.isNotEmpty)
                    ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      leading: Icon(Icons.add_task_rounded, color: fc.emerald, size: 18),
                      title: Text(
                        isAr ? 'إضافة تاسك: "$_query"' : 'Quick Add Task: "$_query"',
                        style: TextStyle(fontSize: 13, color: fc.textPrimary),
                      ),
                      onTap: () {
                        c.addTask(title: _query);
                        Navigator.of(context).pop();
                      },
                    ),
                  for (final cmd in filtered)
                    ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      leading: Icon(cmd.icon, color: fc.cyan, size: 18),
                      title: Text(
                        isAr ? cmd.labelAr : cmd.labelEn,
                        style: TextStyle(fontSize: 13, color: fc.textPrimary),
                      ),
                      onTap: () {
                        cmd.onRun();
                        Navigator.of(context).pop();
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
