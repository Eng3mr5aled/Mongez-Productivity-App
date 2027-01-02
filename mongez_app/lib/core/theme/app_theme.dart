import 'package:flutter/material.dart';

/// User-selectable flagship visual styles in Settings -> Appearance.
enum AppVisualStyle {
  warmZen,    // Warm Zen Studio (Calm Terracotta & Sage)
  obsidian,   // Aura Liquid Glass (Pin 1 Obsidian Violet Dark / Pin 2 Wabi Alabaster Light)
  hardware,   // Tactile Kinetic (Pop & Nothing OS Dot-Matrix)
}

/// Interactive Focus Clock faces (swipeable / switchable right on the Focus screen).
enum ClockFaceStyle {
  auraBento,  // Pin 1 Asymmetric 1+2 Electric Bento + Arc Gauge
  liquidRing, // Pin 2 Liquid-Glass Aura Glow Ring
  flipClock,  // Pin 3 Tactile 3D Mechanical Flip Clock
}

/// Samsung Screen Floating "Live Drop" Overlay Capsule styles.
enum LiveDropStyle {
  mediaCard,     // v6.0 Samsung One UI Frosted Wavy Media Card (Default!)
  liquidDroplet, // Pin 2 Refractive Liquid-Glass Droplet
  auraPill,      // Pin 1 Deep Obsidian Glowing Violet Pill
  bottomDome,    // Pin 2 Rising Iridescent Bottom Dome
}

/// Custom accent color override presets in Settings -> Appearance.
enum AccentColorPreset {
  styleDefault,
  emerald,
  ocean,
  indigo,
  gold,
  crimson,
}

/// Corner roundness style in Settings -> Appearance.
enum CornerStyle {
  sharp,      // 10px / 7px
  balanced,   // 18px / 12px
  soft,       // 26px / 16px
}

@immutable
class MongezThemeTokens extends ThemeExtension<MongezThemeTokens> {
  const MongezThemeTokens({
    required this.style,
    required this.bg,
    required this.surface,
    required this.surfaceSub,
    required this.border,
    required this.borderHighlight,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.accentOnColor,
    required this.accentSoft,
    required this.secondary,
    required this.secondarySoft,
    required this.amber,
    required this.amberSoft,
    required this.danger,
    required this.dangerSoft,
    required this.radius,
    required this.radiusSm,
    required this.segmentedDial,
    required this.dotMatrixBg,
    required this.ambientEnabled,
  });

  final AppVisualStyle style;
  final Color bg;
  final Color surface;
  final Color surfaceSub;
  final Color border;
  final Color borderHighlight;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color accentOnColor;
  final Color accentSoft;
  final Color secondary;
  final Color secondarySoft;
  final Color amber;
  final Color amberSoft;
  final Color danger;
  final Color dangerSoft;
  final double radius;
  final double radiusSm;
  final bool segmentedDial;
  final bool dotMatrixBg;
  final bool ambientEnabled;

  Color get emerald => secondary;
  Color get emeraldSoft => secondarySoft;
  Color get cyan => accent;
  Color get cyanSoft => accentSoft;
  Color get rose => danger;
  Color get roseSoft => dangerSoft;

  // Pin 3 Espresso Copper Dark Theme
  static const warmZenDark = MongezThemeTokens(
    style: AppVisualStyle.warmZen,
    bg: Color(0xFF0E0B09),
    surface: Color(0xFF1A1410),
    surfaceSub: Color(0xFF231A15),
    border: Color(0x24E8622C),
    borderHighlight: Color(0x47E8622C),
    textPrimary: Color(0xFFFFF8F2),
    textMuted: Color(0xFFB3A294),
    accent: Color(0xFFE8622C),
    accentOnColor: Color(0xFFFFFFFF),
    accentSoft: Color(0x2EE8622C),
    secondary: Color(0xFF6CBF93),
    secondarySoft: Color(0x266CBF93),
    amber: Color(0xFFF29B38),
    amberSoft: Color(0x24F29B38),
    danger: Color(0xFFE66465),
    dangerSoft: Color(0x26E66465),
    radius: 24,
    radiusSm: 15,
    segmentedDial: false,
    dotMatrixBg: false,
    ambientEnabled: true,
  );

  // WCAG AA >= 4.5:1 Verified Light Copper Theme (Mitigation D13)
  static const warmZenLight = MongezThemeTokens(
    style: AppVisualStyle.warmZen,
    bg: Color(0xFFFAF5F0),
    surface: Color(0xFFFFFFFF),
    surfaceSub: Color(0xFFF2E9E0),
    border: Color(0x1F3C2E20),
    borderHighlight: Color(0x38B54212),
    textPrimary: Color(0xFF1F1814),
    textMuted: Color(0xFF594D44),
    accent: Color(0xFFB54212),
    accentOnColor: Color(0xFFFFFFFF),
    accentSoft: Color(0x1FB54212),
    secondary: Color(0xFF1F7A52),
    secondarySoft: Color(0x221F7A52),
    amber: Color(0xFFB45309),
    amberSoft: Color(0x1FB45309),
    danger: Color(0xFFC93232),
    dangerSoft: Color(0x1FC93232),
    radius: 24,
    radiusSm: 15,
    segmentedDial: false,
    dotMatrixBg: false,
    ambientEnabled: true,
  );

  static const obsidianDark = MongezThemeTokens(
    style: AppVisualStyle.obsidian,
    bg: Color(0xFF09090D),
    surface: Color(0xFF14131E),
    surfaceSub: Color(0xFF1C1A2B),
    border: Color(0x22A78BFA),
    borderHighlight: Color(0x47A78BFA),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFF9194AC),
    accent: Color(0xFF7C5CFF),
    accentOnColor: Color(0xFFFFFFFF),
    accentSoft: Color(0x2E7C5CFF),
    secondary: Color(0xFF4FC3F7),
    secondarySoft: Color(0x264FC3F7),
    amber: Color(0xFFF59E0B),
    amberSoft: Color(0x24F59E0B),
    danger: Color(0xFFFF5C7A),
    dangerSoft: Color(0x26FF5C7A),
    radius: 24,
    radiusSm: 16,
    segmentedDial: false,
    dotMatrixBg: false,
    ambientEnabled: true,
  );

  // Pin 2 Wabi Warm Blush-Alabaster Liquid Glass Light Theme!
  static const obsidianLight = MongezThemeTokens(
    style: AppVisualStyle.obsidian,
    bg: Color(0xFFF2EAE4),
    surface: Color(0xFFFCFAF8),
    surfaceSub: Color(0xFFEAE1DA),
    border: Color(0x1F1C1B1A),
    borderHighlight: Color(0x386366F1),
    textPrimary: Color(0xFF1C1B1A),
    textMuted: Color(0xFF57514C),
    accent: Color(0xFF6344F5),
    accentOnColor: Color(0xFFFFFFFF),
    accentSoft: Color(0x1F6344F5),
    secondary: Color(0xFF0284C7),
    secondarySoft: Color(0x1E0284C7),
    amber: Color(0xFFD97706),
    amberSoft: Color(0x1CD97706),
    danger: Color(0xFFE11D48),
    dangerSoft: Color(0x1CE11D48),
    radius: 24,
    radiusSm: 16,
    segmentedDial: false,
    dotMatrixBg: false,
    ambientEnabled: true,
  );

  // Pin 2 Cobalt Ice + Neon Lime Dark Theme
  static const hardwareDark = MongezThemeTokens(
    style: AppVisualStyle.hardware,
    bg: Color(0xFF0A101F),
    surface: Color(0xFF111A30),
    surfaceSub: Color(0xFF192542),
    border: Color(0x264A88F7),
    borderHighlight: Color(0x4D4A88F7),
    textPrimary: Color(0xFFF8FBFF),
    textMuted: Color(0xFF94A3B8),
    accent: Color(0xFF3B82F6),
    accentOnColor: Color(0xFFFFFFFF),
    accentSoft: Color(0x2E3B82F6),
    secondary: Color(0xFFEEF958),
    secondarySoft: Color(0x26EEF958),
    amber: Color(0xFFF59E0B),
    amberSoft: Color(0x24F59E0B),
    danger: Color(0xFFFF5C7A),
    dangerSoft: Color(0x26FF5C7A),
    radius: 18,
    radiusSm: 12,
    segmentedDial: true,
    dotMatrixBg: true,
    ambientEnabled: true,
  );

  // Pin 2 Cobalt Ice WCAG AA >= 4.5:1 Light Theme (Mitigation D13)
  static const hardwareLight = MongezThemeTokens(
    style: AppVisualStyle.hardware,
    bg: Color(0xFFEEF4FC),
    surface: Color(0xFFFFFFFF),
    surfaceSub: Color(0xFFE2ECFA),
    border: Color(0x221D54C4),
    borderHighlight: Color(0x441D54C4),
    textPrimary: Color(0xFF111827),
    textMuted: Color(0xFF475569),
    accent: Color(0xFF1D54C4),
    accentOnColor: Color(0xFFFFFFFF),
    accentSoft: Color(0x1F1D54C4),
    secondary: Color(0xFF0F766E),
    secondarySoft: Color(0x220F766E),
    amber: Color(0xFFB45309),
    amberSoft: Color(0x1FB45309),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0x1FDC2626),
    radius: 18,
    radiusSm: 12,
    segmentedDial: true,
    dotMatrixBg: true,
    ambientEnabled: true,
  );

  static MongezThemeTokens resolve(
    AppVisualStyle style,
    Brightness brightness, {
    AccentColorPreset accentPreset = AccentColorPreset.styleDefault,
    CornerStyle? cornerStyle,
    bool ambientEnabled = true,
  }) {
    final dark = brightness == Brightness.dark;
    var base = switch (style) {
      AppVisualStyle.warmZen => dark ? warmZenDark : warmZenLight,
      AppVisualStyle.obsidian => dark ? obsidianDark : obsidianLight,
      AppVisualStyle.hardware => dark ? hardwareDark : hardwareLight,
    };

    // Custom Accent Color Override
    Color? customAccent;
    switch (accentPreset) {
      case AccentColorPreset.styleDefault:
        break;
      case AccentColorPreset.emerald:
        customAccent = dark ? const Color(0xFF10B981) : const Color(0xFF059669);
        break;
      case AccentColorPreset.ocean:
        customAccent = dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
        break;
      case AccentColorPreset.indigo:
        customAccent = dark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
        break;
      case AccentColorPreset.gold:
        customAccent = dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
        break;
      case AccentColorPreset.crimson:
        customAccent = dark ? const Color(0xFFF43F5E) : const Color(0xFFE11D48);
        break;
    }

    if (customAccent != null) {
      final lum = customAccent.computeLuminance();
      base = base.copyWith(
        accent: customAccent,
        accentSoft: customAccent.withValues(alpha: dark ? 0.17 : 0.13),
        accentOnColor: lum > 0.42 ? const Color(0xFF0A0B0D) : Colors.white,
      );
    }

    if (cornerStyle != null) {
      final (r, rSm) = switch (cornerStyle) {
        CornerStyle.sharp => (10.0, 7.0),
        CornerStyle.balanced => (18.0, 12.0),
        CornerStyle.soft => (26.0, 16.0),
      };
      base = base.copyWith(radius: r, radiusSm: rSm);
    }

    return base.copyWith(ambientEnabled: ambientEnabled);
  }

  @override
  MongezThemeTokens copyWith({
    AppVisualStyle? style,
    Color? bg,
    Color? surface,
    Color? surfaceSub,
    Color? border,
    Color? borderHighlight,
    Color? textPrimary,
    Color? textMuted,
    Color? accent,
    Color? accentOnColor,
    Color? accentSoft,
    Color? secondary,
    Color? secondarySoft,
    Color? amber,
    Color? amberSoft,
    Color? danger,
    Color? dangerSoft,
    double? radius,
    double? radiusSm,
    bool? segmentedDial,
    bool? dotMatrixBg,
    bool? ambientEnabled,
  }) {
    return MongezThemeTokens(
      style: style ?? this.style,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceSub: surfaceSub ?? this.surfaceSub,
      border: border ?? this.border,
      borderHighlight: borderHighlight ?? this.borderHighlight,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentOnColor: accentOnColor ?? this.accentOnColor,
      accentSoft: accentSoft ?? this.accentSoft,
      secondary: secondary ?? this.secondary,
      secondarySoft: secondarySoft ?? this.secondarySoft,
      amber: amber ?? this.amber,
      amberSoft: amberSoft ?? this.amberSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      radius: radius ?? this.radius,
      radiusSm: radiusSm ?? this.radiusSm,
      segmentedDial: segmentedDial ?? this.segmentedDial,
      dotMatrixBg: dotMatrixBg ?? this.dotMatrixBg,
      ambientEnabled: ambientEnabled ?? this.ambientEnabled,
    );
  }

  @override
  MongezThemeTokens lerp(ThemeExtension<MongezThemeTokens>? other, double t) {
    if (other is! MongezThemeTokens) return this;
    return MongezThemeTokens(
      style: t < 0.5 ? style : other.style,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSub: Color.lerp(surfaceSub, other.surfaceSub, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderHighlight: Color.lerp(borderHighlight, other.borderHighlight, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentOnColor: Color.lerp(accentOnColor, other.accentOnColor, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondarySoft: Color.lerp(secondarySoft, other.secondarySoft, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      radius: radius + (other.radius - radius) * t,
      radiusSm: radiusSm + (other.radiusSm - radiusSm) * t,
      segmentedDial: t < 0.5 ? segmentedDial : other.segmentedDial,
      dotMatrixBg: t < 0.5 ? dotMatrixBg : other.dotMatrixBg,
      ambientEnabled: t < 0.5 ? ambientEnabled : other.ambientEnabled,
    );
  }
}

class MongezTheme {
  static ThemeData build(
    Brightness brightness, {
    required AppVisualStyle style,
    required bool isArabic,
    AccentColorPreset accentPreset = AccentColorPreset.styleDefault,
    CornerStyle? cornerStyle,
    bool ambientEnabled = true,
  }) {
    final c = MongezThemeTokens.resolve(
      style,
      brightness,
      accentPreset: accentPreset,
      cornerStyle: cornerStyle,
      ambientEnabled: ambientEnabled,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.bg,
      splashFactory: InkSparkle.splashFactory,
      textTheme: Typography.englishLike2021.apply(
        bodyColor: c.textPrimary,
        displayColor: c.textPrimary,
      ),
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.accent,
        onPrimary: c.accentOnColor,
        primaryContainer: c.accentSoft,
        onPrimaryContainer: c.accent,
        secondary: c.secondary,
        onSecondary: c.accentOnColor,
        secondaryContainer: c.accentSoft,
        onSecondaryContainer: c.accent,
        error: c.danger,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.textPrimary,
        surfaceContainerHighest: c.surfaceSub,
      ),
      // High-contrast Chip theme fixes dark-on-dark ChoiceChip/FilterChip labels!
      chipTheme: ChipThemeData(
        backgroundColor: c.surfaceSub,
        selectedColor: c.accentSoft,
        checkmarkColor: c.accent,
        deleteIconColor: c.textMuted,
        labelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected) ? c.accent : c.textPrimary,
            fontSize: 13,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        secondaryLabelStyle: TextStyle(color: c.accent, fontSize: 13, fontWeight: FontWeight.w700),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected) ? c.accent : c.borderHighlight,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(c.radiusSm)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.accent : c.surfaceSub,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.accentOnColor : c.textPrimary,
          ),
          side: WidgetStateProperty.all(BorderSide(color: c.borderHighlight)),
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(c.radius),
          side: BorderSide(color: c.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceSub,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: TextStyle(color: c.textMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(c.radiusSm),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(c.radiusSm),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(c.radiusSm),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((_) => Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.accent
              : c.borderHighlight,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      extensions: [c],
    );
  }
}

extension MongezThemeContext on BuildContext {
  MongezThemeTokens get fc =>
      Theme.of(this).extension<MongezThemeTokens>() ?? MongezThemeTokens.warmZenDark;
}
