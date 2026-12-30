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

  testWidgets('Mongez v4.0 renders smoothly on Android Phone (RTL & LTR) with Aura Bento, Flip Clock, Liquid Ring, WhatsApp VIP & Live Drop settings', (tester) async {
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
    });

    await tester.pumpWidget(MongezApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 140));

    // New v4.0 Aura Liquid Glass default & Arabic RTL
    expect(find.text('مُنجِز'), findsWidgets);
    expect(controller.visualStyle, AppVisualStyle.obsidian);
    expect(controller.isArabic, isTrue);

    // Cycle all 3 Clock Faces (Aura Bento -> Liquid Ring -> Flip Clock) cleanly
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

    // Start Focus & verify Live Top-Bar Mini-Timer Pill across tabs + Elevated Central Orb Dock
    await tester.runAsync(() => controller.startOrResumeFocus(broadcast: false));
    await tester.pump(const Duration(milliseconds: 100));

    for (final tabLabel in ['المهام', 'النوتس', 'الموبايل', 'الإنجاز']) {
      await tester.tap(find.text(tabLabel).last);
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Open WhatsApp VIP tab inside Shield screen & verify Contacts Picker + message thread
    await tester.tap(find.text('الموبايل').last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.textContaining('واتساب VIP'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('اختيار من جهات الاتصال'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('خلصت مذاكرة؟'), findsOneWidget);

    await tester.runAsync(() => controller.pauseFocus(broadcast: false));
    await tester.pump(const Duration(milliseconds: 100));

    // Open Devices & Settings
    await tester.tap(find.byIcon(Icons.devices_rounded).first);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.palette_outlined).first);
    await tester.pump(const Duration(milliseconds: 100));

    // Exercise Appearance Studio + Live Drop Style + Wabi Light Mode
    await tester.runAsync(() async {
      await controller.setLiveDropStyle(LiveDropStyle.auraPill);
      await controller.setVisualStyle(AppVisualStyle.warmZen);
      await controller.setAccentPreset(AccentColorPreset.emerald);
      await controller.setCornerStyle(CornerStyle.soft);
      await controller.setVisualStyle(AppVisualStyle.obsidian);
      await controller.toggleTheme(); // Wabi Blush-Alabaster Light Mode
      await controller.toggleLanguage(); // English LTR
    });
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Mongez'), findsWidgets);

    // Verify Rising Iridescent Dome Vault screen
    controller.lockedBlockedAppName = 'Instagram';
    controller.setPhoneVaultOpen(true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Instagram'), findsOneWidget);
    controller.setPhoneVaultOpen(false);
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('Mongez v4.0 adapts cleanly to Samsung Galaxy Tab (900x640) & Windows 11 Laptop (1400x900) with ZERO overflow', (tester) async {
    // 1. Samsung Galaxy Tab Rail layout (900x640)
    tester.view.physicalSize = const Size(900, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await controller.setVisualStyle(AppVisualStyle.obsidian);
      await controller.setLanguage('en');
    });

    await tester.pumpWidget(MongezApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 140));

    for (final shortLabel in ['Tasks', 'Notes', 'Shield', 'Stats', 'Devices', 'Settings']) {
      await tester.tap(find.text(shortLabel).first);
      await tester.pump(const Duration(milliseconds: 100));
    }

    // 2. Windows 11 Laptop Cockpit layout (1400x900) in Arabic RTL
    tester.view.physicalSize = const Size(1400, 900);
    await tester.runAsync(() => controller.setLanguage('ar'));
    await tester.pump(const Duration(milliseconds: 140));

    for (final label in [
      'مهام اليوم',
      'نوتس التابلت والسبورة',
      'التحكم في الموبايل',
      'إحصائيات الإنجاز',
      'الأجهزة والربط',
      'الإعدادات والتحكم',
    ]) {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
