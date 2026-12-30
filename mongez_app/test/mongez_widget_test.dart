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

  testWidgets('MongezApp renders smoothly on Android Phone layout (RTL & LTR) with Alarm, WhatsApp VIP & Appearance Studio', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // Seed a VIP WhatsApp message via runAsync (sqflite_ffi runs real I/O outside FakeAsync)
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
    await tester.pump(const Duration(milliseconds: 120));

    // Brand name & Warm Zen default
    expect(find.text('مُنجِز'), findsWidgets);
    expect(controller.visualStyle, AppVisualStyle.warmZen);
    expect(controller.isArabic, isTrue);

    // Trigger Pomodoro Alarm & verify Global Alarm Banner appears with Stop button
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

    // Exercise Live Top-Bar Mini-Timer Pill when timer is running on another tab
    await tester.runAsync(() => controller.startOrResumeFocus(broadcast: false));
    await tester.pump(const Duration(milliseconds: 100));

    // Navigate Mobile 5-Tab Floating Dock + WhatsApp VIP tab + Devices + Settings
    for (final tabLabel in ['المهام', 'النوتس', 'الموبايل']) {
      await tester.tap(find.text(tabLabel).last);
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Pause timer cleanly before switching screens
    await tester.runAsync(() => controller.pauseFocus(broadcast: false));
    await tester.pump(const Duration(milliseconds: 100));

    // Open WhatsApp VIP sub-tab inside Shield screen and verify message renders
    await tester.tap(find.textContaining('واتساب VIP'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('خلصت مذاكرة؟'), findsOneWidget);

    // Open Devices & Settings from top header icons
    await tester.tap(find.byIcon(Icons.devices_rounded).first);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.palette_outlined).first);
    await tester.pump(const Duration(milliseconds: 100));

    // Exercise v3.0 Appearance customizations (Accent, Corners, Text Scale, Ambient)
    await tester.runAsync(() async {
      await controller.setVisualStyle(AppVisualStyle.hardware);
      await controller.setAccentPreset(AccentColorPreset.emerald);
      await controller.setCornerStyle(CornerStyle.sharp);
      await controller.setTextScale(1.05);
      await controller.setAmbientEnabled(false);
    });
    await tester.pump(const Duration(milliseconds: 120));
    expect(controller.accentPreset, AccentColorPreset.emerald);
    expect(controller.cornerStyle, CornerStyle.sharp);
    expect(controller.ambientEnabled, isFalse);

    // Exercise Deep Focus Vault Social Media App Lock Banner
    controller.lockedBlockedAppName = 'Instagram';
    controller.setPhoneVaultOpen(true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Instagram'), findsOneWidget);
    controller.setPhoneVaultOpen(false);
    await tester.pump(const Duration(milliseconds: 100));

    // Switch to English Light Mode & verify zero overflow
    await tester.runAsync(() async {
      await controller.setVisualStyle(AppVisualStyle.warmZen);
      await controller.setAccentPreset(AccentColorPreset.styleDefault);
      await controller.setTextScale(1.0);
      await controller.toggleTheme();
      await controller.toggleLanguage();
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mongez'), findsWidgets);
  });

  testWidgets('MongezApp renders smoothly on Samsung Tab Landscape (1024x640) & Desktop Windows 11 (1400x900) with ZERO overflow', (tester) async {
    // Samsung Tab Landscape layout (exact width where Devices PIN previously overflowed!)
    tester.view.physicalSize = const Size(1024, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await controller.setVisualStyle(AppVisualStyle.hardware);
      await controller.setLanguage('en');
    });

    await tester.pumpWidget(MongezApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 120));

    for (final label in [
      'Daily Tasks',
      'Tab Notes & Canvas',
      'Phone Shield',
      'Eng. Metrics',
      'Devices & Sync',
      'Settings',
    ]) {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Resize to Windows 11 Desktop (1400x900) Arabic RTL
    tester.view.physicalSize = const Size(1400, 900);
    await tester.runAsync(() => controller.setLanguage('ar'));
    await tester.pump(const Duration(milliseconds: 120));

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
