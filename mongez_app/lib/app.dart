import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme/app_theme.dart';
import 'state/app_controller.dart';
import 'ui/shell/adaptive_shell.dart';

/// Root widget listens ONLY to appearanceNotifier (lang, theme, visualStyle, init),
/// never rebuilding MaterialApp on 1-second timer ticks or list updates!
class MongezApp extends StatelessWidget {
  const MongezApp({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppearanceState>(
      valueListenable: controller.appearanceNotifier,
      builder: (context, ap, _) {
        final isAr = ap.langCode == 'ar';
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: isAr ? 'مُنجِز' : 'Mongez',
          themeMode: ap.themeMode,
          theme: MongezTheme.build(
            Brightness.light,
            style: ap.visualStyle,
            isArabic: isAr,
            accentPreset: ap.accentPreset,
            cornerStyle: ap.cornerStyle,
            ambientEnabled: ap.ambientEnabled,
          ),
          darkTheme: MongezTheme.build(
            Brightness.dark,
            style: ap.visualStyle,
            isArabic: isAr,
            accentPreset: ap.accentPreset,
            cornerStyle: ap.cornerStyle,
            ambientEnabled: ap.ambientEnabled,
          ),
          locale: Locale(ap.langCode),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(ap.textScale),
              ),
              child: Directionality(
                textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: ap.initialized
              ? AdaptiveShell(controller: controller)
              : const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}
