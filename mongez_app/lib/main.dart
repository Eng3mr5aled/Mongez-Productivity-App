import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'app.dart';
import 'core/utils/mongez_logger.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows) {
    try {
      await windowManager.ensureInitialized();
      const options = WindowOptions(
        size: Size(1240, 820),
        minimumSize: Size(340, 80),
        center: true,
        title: 'مُنجِز — Mongez',
      );
      await windowManager.waitUntilReadyToShow(options, () async {
        await windowManager.show();
        await windowManager.focus();
      });
    } catch (e) {
      MongezLogger.warn('Window', 'Windows window_manager init failed: $e');
    }
  }

  final controller = AppController();
  await controller.init();

  runApp(MongezApp(controller: controller));
}
