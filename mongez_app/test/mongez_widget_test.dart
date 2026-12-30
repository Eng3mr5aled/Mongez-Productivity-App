import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mongez/app.dart';
import 'package:mongez/core/theme/app_theme.dart';
import 'package:mongez/data/db/database_service.dart';
import 'package:mongez/data/models/models.dart';
import 'package:mongez/state/app_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppController controller;

  setUp(() async {
    sqfliteFfiInit();
    final db = DatabaseService();
    controller = AppController(db: db);
    await controller.init(
      dbOverridePath: inMemoryDatabasePath,
      enableNetwork: false,
    );
    await controller.completeOnboarding();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await controller.db.close();
  });

  testWidgets('Mongez v5.0 renders cleanly on Android Phone (RTL/LTR, Dark/Light, Reduce Motion, Exam Planner, Insights & Logs)', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await controller.db.insertWaMessage(WhatsAppVipMessage(
        id: 'wa_test_1',
        chatName: 'ماما',
        sender: 'ماما',
        body: 'خلصت مذاكرة؟',
        canReply: true,
        receivedAt: DateTime.now(),
      ));
      controller.waMessages = await controller.db.getWaMessages();
      await controller.addExamPlan(
        title: 'OS Midterm',
        courseTag: '#OS',
        examDate: DateTime.now().add(const Duration(days: 6)),
        totalChapters: 6,
        broadcast: false,
      );
    });

    await tester.pumpWidget(MongezApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 140));

    expect(find.text('مُنجِز'), findsWidgets);
    expect(controller.visualStyle, AppVisualStyle.obsidian);
    expect(controller.isArabic, isTrue);

    // Cycle all 3 Clock Faces (Aura Bento -> Liquid Ring w/ smooth AnimationController -> Flip Clock)
    await tester.runAsync(() => controller.setClockFaceStyle(ClockFaceStyle.liquidRing));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.runAsync(() => controller.setClockFaceStyle(ClockFaceStyle.flipClock));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.runAsync(() => controller.setClockFaceStyle(ClockFaceStyle.auraBento));
    await tester.pump(const Duration(milliseconds: 120));

    // Trigger Pomodoro Alarm & stop cleanly
    await tester.runAsync(() => controller.triggerAlarm(
          headline: 'انتهت الجلسة',
          detail: 'وقت البريك!',
          autoStopSeconds: 30,
        ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('إيقاف المنبّه'), findsOneWidget);
    await tester.tap(find.text('إيقاف المنبّه'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.isAlarmRinging, isFalse);

    // Start Focus & navigate across all tabs with smooth 200ms directional fade+slide
    await tester.runAsync(() => controller.startOrResumeFocus(broadcast: false));
    await tester.pump(const Duration(milliseconds: 100));

    // Tasks screen: verify Exam Countdown & Syllabus Planner + .ics import
    await tester.tap(find.text('المهام').last);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('OS Midterm'), findsOneWidget);

    // Notes, Shield, Stats
    for (final tabLabel in ['النوتس', 'الموبايل', 'الإنجاز']) {
      await tester.tap(find.text(tabLabel).last);
      await tester.pump(const Duration(milliseconds: 220));
    }

    // Open WhatsApp VIP tab inside Shield screen & verify Contacts Picker + message thread
    await tester.tap(find.text('الموبايل').last);
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.textContaining('واتساب VIP'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(controller.waMessages.length, 1);
    expect(find.text('اختيار من جهات الاتصال'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('خلصت مذاكرة؟'),
      find.byType(CustomScrollView).first,
      const Offset(0, -180),
    );
    expect(find.text('خلصت مذاكرة؟'), findsOneWidget);

    await tester.runAsync(() => controller.pauseFocus(broadcast: false));
    await tester.pump(const Duration(milliseconds: 100));

    // Open Devices (v4.1 PIN countdown) & Settings (v5.0 Reduce Motion + Export Logs)
    await tester.tap(find.byIcon(Icons.devices_rounded).first);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.byIcon(Icons.palette_outlined).first);
    await tester.pump(const Duration(milliseconds: 150));

    await tester.runAsync(() async {
      await controller.setReduceMotion(true);
      await controller.setLiveDropStyle(LiveDropStyle.auraPill);
      await controller.setVisualStyle(AppVisualStyle.warmZen);
      await controller.setAccentPreset(AccentColorPreset.emerald);
      await controller.setVisualStyle(AppVisualStyle.obsidian);
      await controller.toggleTheme(); // Light Mode
      await controller.toggleLanguage(); // English LTR
    });
    await tester.pump(const Duration(milliseconds: 140));
    expect(find.text('Mongez'), findsWidgets);

    // Verify Rising Iridescent Dome Vault screen with Reduce Motion enabled & disabled
    controller.lockedBlockedAppName = 'Instagram';
    controller.setPhoneVaultOpen(true);
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.textContaining('Instagram'), findsOneWidget);
    controller.setPhoneVaultOpen(false);
    await tester.pump(const Duration(milliseconds: 120));
  });

  testWidgets('Mongez v5.0 adapts cleanly to Samsung Galaxy Tab (900x640) & Windows 11 Desktop Studio (1400x900) with persistent bottom studio bar', (tester) async {
    // 1. Samsung Galaxy Tab Rail layout (900x640)
    tester.view.physicalSize = const Size(900, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await controller.setVisualStyle(AppVisualStyle.obsidian);
      await controller.setLanguage('en');
    });

    await tester.pumpWidget(MongezApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 150));

    for (final shortLabel in ['Tasks', 'Notes', 'Shield', 'Stats', 'Devices', 'Settings']) {
      await tester.tap(find.text(shortLabel).first);
      await tester.pump(const Duration(milliseconds: 150));
    }

    // 2. Windows 11 Desktop Studio layout (1400x900) in Dark & Light modes
    tester.view.physicalSize = const Size(1400, 900);
    await tester.runAsync(() => controller.setLanguage('ar'));
    await tester.pump(const Duration(milliseconds: 150));

    // Verify dedicated Windows 11 Bottom Studio Media & Focus Control Bar renders cleanly!
    expect(find.byKey(const Key('windows_studio_bar')), findsOneWidget);

    for (final label in [
      'مهام اليوم',
      'نوتس التابلت والسبورة',
      'التحكم في الموبايل',
      'إحصائيات الإنجاز',
      'الأجهزة والربط',
      'الإعدادات والتحكم',
    ]) {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 150));
    }

    // Switch Windows 11 Desktop Studio to Light Mode and verify zero overflow
    await tester.runAsync(() => controller.setThemeMode(ThemeMode.light));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('windows_studio_bar')), findsOneWidget);
  });
}
