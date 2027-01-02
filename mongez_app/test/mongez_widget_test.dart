import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mongez/app.dart';
import 'package:mongez/core/theme/app_theme.dart';
import 'package:mongez/core/utils/secret_key_store.dart';
import 'package:mongez/data/db/database_service.dart';
import 'package:mongez/data/models/models.dart';
import 'package:mongez/state/app_controller.dart';
import 'package:mongez/ui/widgets/mongez_primitives.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppController controller;

  setUp(() async {
    sqfliteFfiInit();
    final db = DatabaseService(keyStore: InMemorySecretKeyStore());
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

  testWidgets('Mongez v6.0 renders cleanly on Android Phone (RTL/LTR, Dark/Light, VIP Hub, Pixel Toggle, Exam Planner & Vault)', (tester) async {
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
      await controller.addCustomAppRule('com.samsung.notes', 'Samsung Notes');
      await controller.toggleAppVip('com.samsung.notes', broadcast: false);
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
    expect(find.byType(MongezPixelThemeToggle), findsOneWidget);
    expect(controller.liveDropStyle, LiveDropStyle.mediaCard);

    // Cycle all 3 Clock Faces cleanly
    await tester.runAsync(() => controller.setClockFaceStyle(ClockFaceStyle.liquidRing));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.runAsync(() => controller.setClockFaceStyle(ClockFaceStyle.flipClock));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.runAsync(() => controller.setClockFaceStyle(ClockFaceStyle.auraBento));
    await tester.pump(const Duration(milliseconds: 120));

    // Tasks screen: verify Exam Countdown
    await tester.tap(find.text('المهام').last);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('OS Midterm'), findsOneWidget);

    // Shield screen: verify NEW VIP Hub shows VIP apps & WhatsApp Pass-Through toggle!
    await tester.tap(find.text('الموبايل').last);
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.textContaining('⭐ VIP'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Samsung Notes'), findsOneWidget);
    expect(controller.waMessages.first.body, 'خلصت مذاكرة؟');

    // Open Devices & Settings + toggle Espresso Copper, Cobalt Ice, Light Mode, English & Reduce Motion
    await tester.tap(find.byIcon(Icons.devices_rounded).first);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.byIcon(Icons.palette_outlined).first);
    await tester.pump(const Duration(milliseconds: 150));

    await tester.runAsync(() async {
      await controller.setReduceMotion(true);
      await controller.setVisualStyle(AppVisualStyle.warmZen);
      await controller.setVisualStyle(AppVisualStyle.hardware);
      await controller.setVisualStyle(AppVisualStyle.obsidian);
      await controller.toggleTheme();
      await controller.toggleLanguage();
    });
    await tester.pump(const Duration(milliseconds: 140));
    expect(find.text('Mongez'), findsWidgets);
  });

  testWidgets('Mongez v6.0 adapts cleanly to Samsung Galaxy Tab (900x640) & Windows 11 Desktop Studio (1400x900) with ZERO overflow', (tester) async {
    tester.view.physicalSize = const Size(900, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await controller.setVisualStyle(AppVisualStyle.hardware);
      await controller.setLanguage('en');
    });

    await tester.pumpWidget(MongezApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 150));

    for (final shortLabel in ['Tasks', 'Notes', 'Shield', 'Stats', 'Devices', 'Settings']) {
      await tester.tap(find.text(shortLabel).first);
      await tester.pump(const Duration(milliseconds: 150));
    }

    tester.view.physicalSize = const Size(1400, 900);
    await tester.runAsync(() => controller.setLanguage('ar'));
    await tester.pump(const Duration(milliseconds: 150));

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

    await tester.runAsync(() => controller.setThemeMode(ThemeMode.light));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('windows_studio_bar')), findsOneWidget);
  });
}
