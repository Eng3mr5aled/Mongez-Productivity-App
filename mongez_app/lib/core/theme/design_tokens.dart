import 'package:flutter/material.dart';

/// Unified v5.0 Spacing Scale (8-point harmonic grid).
abstract final class MongezSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

/// Unified v5.0 Motion Tokens — 3 shared durations + 2 curves + global Reduce-Motion guard.
abstract final class MongezMotion {
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration emphasis = Duration(milliseconds: 450);
  static const Duration celebration = Duration(milliseconds: 600);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;

  /// Returns `false` when the OS or Mongez Settings enables Reduce Motion.
  static bool enabled(BuildContext context) => !MediaQuery.disableAnimationsOf(context);

  /// Collapses any animation duration to [Duration.zero] when Reduce Motion is enabled.
  static Duration resolve(BuildContext context, Duration normal) =>
      enabled(context) ? normal : Duration.zero;
}

/// Unified v5.0 Type Scale (6 clean styles — zero arbitrary half-sizes, 14px+ body).
abstract final class MongezTypography {
  static TextStyle display(Color color, {double size = 40}) => TextStyle(
        fontFamily: 'MongezMono',
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.1,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle headline(Color color) => TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        height: 1.25,
        color: color,
      );

  static TextStyle title(Color color) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: color,
      );

  /// Readable 14px minimum body text across all screens (Dark & Light verified).
  static TextStyle body(Color color, {FontWeight weight = FontWeight.w500}) => TextStyle(
        fontSize: 14,
        fontWeight: weight,
        height: 1.45,
        color: color,
      );

  static TextStyle label(Color color, {FontWeight weight = FontWeight.w600}) => TextStyle(
        fontSize: 12,
        fontWeight: weight,
        height: 1.3,
        color: color,
      );

  static TextStyle mono(Color color, {double size = 13, FontWeight weight = FontWeight.w700}) =>
      TextStyle(
        fontFamily: 'MongezMono',
        fontSize: size,
        fontWeight: weight,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
