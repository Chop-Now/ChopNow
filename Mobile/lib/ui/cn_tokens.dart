import 'package:flutter/material.dart';

/// ChopNow design tokens.
///
/// These are the exact tokens exported from the approved Stitch design
/// ("ChopNow Kigali" design system): colours, type scale, spacing, radii and
/// shadows. New screens must use these and nothing else, so the app matches
/// the design pixel for pixel. Do not add ad-hoc hex values in screens.
class CnColors {
  CnColors._();

  // ── Surfaces (warm cream scale) ──
  /// Page background.
  static const Color surface = Color(0xFFFFF9ED);
  static const Color surfaceBright = Color(0xFFFFF9ED);
  static const Color surfaceDim = Color(0xFFE0DACA);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF); // cards
  static const Color surfaceContainerLow = Color(0xFFFAF3E3); // cream
  static const Color surfaceContainer = Color(0xFFF4EDDD);
  static const Color surfaceContainerHigh = Color(0xFFEEE8D8);
  static const Color surfaceContainerHighest = Color(0xFFE9E2D2);
  static const Color surfaceVariant = Color(0xFFE9E2D2);

  // ── Primary: forest green ──
  /// The brand forest green (#123F30). Headlines, dark surfaces, outlines.
  static const Color primaryContainer = Color(0xFF123F30);

  /// Darker green used for small titles (#00281C).
  static const Color primary = Color(0xFF00281C);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFF7EAA97);
  static const Color primaryFixed = Color(0xFFBEEDD7);
  static const Color primaryFixedDim = Color(0xFFA2D0BC);
  static const Color onPrimaryFixed = Color(0xFF002116);
  static const Color onPrimaryFixedVariant = Color(0xFF234E3F);
  static const Color surfaceTint = Color(0xFF3C6756);

  // ── Secondary: sunny yellow ──
  /// Main call-to-action yellow (#FDC32F) with forest-green text on it.
  static const Color secondaryContainer = Color(0xFFFDC32F);
  static const Color onSecondaryContainer = Color(0xFF6E5200);
  static const Color secondary = Color(0xFF785900);
  static const Color secondaryFixed = Color(0xFFFFDF9D);
  static const Color secondaryFixedDim = Color(0xFFF7BE29);
  static const Color onSecondaryFixed = Color(0xFF251A00);

  // ── Tertiary: orange / pepper family ──
  static const Color tertiary = Color(0xFF480B00);
  static const Color tertiaryContainer = Color(0xFF6E1600);
  static const Color onTertiaryContainer = Color(0xFFFF7956);
  static const Color tertiaryFixed = Color(0xFFFFDBD2);
  static const Color tertiaryFixedDim = Color(0xFFFFB4A2);
  static const Color onTertiaryFixed = Color(0xFF3C0800);

  // ── Error ──
  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  // ── Text and lines ──
  static const Color onSurface = Color(0xFF1E1C12);
  static const Color onSurfaceVariant = Color(0xFF414944);
  static const Color outline = Color(0xFF717974);
  static const Color outlineVariant = Color(0xFFC0C8C3);
  static const Color inverseSurface = Color(0xFF333026);
  static const Color inverseOnSurface = Color(0xFFF7F0E0);

  // ── Brand literals used directly by some Stitch screens ──
  static const Color forest = Color(0xFF123F30);
  static const Color forestLight = Color(0xFF1B4B3A);
  static const Color forestDark = Color(0xFF0C2D22);
  static const Color sunnyYellow = Color(0xFFFFC531);
  static const Color golden = Color(0xFFE8A317);
  static const Color orange = Color(0xFFE8552F);
  static const Color cream = Color(0xFFFAF3E3);
  static const Color sand = Color(0xFFEFE6CF);
  static const Color sandDark = Color(0xFFE3D8BF);
  static const Color warmWhite = Color(0xFFFFFDF7);
  static const Color ink = Color(0xFF161410);
}

/// Spacing scale from the design system (Tailwind `space-*`).
class CnSpace {
  CnSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// Page side margin.
  static const double margin = 20;

  /// Gap between cards in a list.
  static const double gutter = 16;
}

/// Corner radii (Tailwind config: DEFAULT 1rem, lg 2rem, xl 3rem).
class CnRadius {
  CnRadius._();

  static const double base = 16;
  static const double lg = 32;
  static const double xl = 48;
  static const double full = 9999;
}

/// Shadows, matching Tailwind `shadow-sm` and `shadow-md`.
class CnShadow {
  CnShadow._();

  static const List<BoxShadow> sm = [
    BoxShadow(
      color: Color(0x0D000000),
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
  ];

  static const List<BoxShadow> md = [
    BoxShadow(
      color: Color(0x1A000000),
      offset: Offset(0, 4),
      blurRadius: 6,
      spreadRadius: -1,
    ),
    BoxShadow(
      color: Color(0x1A000000),
      offset: Offset(0, 2),
      blurRadius: 4,
      spreadRadius: -2,
    ),
  ];
}

/// Poppins type scale from the design system. Colour is applied by the caller.
class CnText {
  CnText._();

  static const String family = 'Poppins';

  static TextStyle _s(
    double size,
    double line,
    FontWeight weight, {
    double tracking = 0,
  }) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        height: line / size,
        fontWeight: weight,
        letterSpacing: tracking * size,
      );

  static final TextStyle displayLg = _s(34, 42, FontWeight.w800, tracking: -0.02);
  static final TextStyle displayMd = _s(28, 36, FontWeight.w800, tracking: -0.015);
  static final TextStyle headlineLg = _s(22, 28, FontWeight.w700, tracking: -0.01);
  static final TextStyle headlineMd = _s(19, 26, FontWeight.w600, tracking: -0.005);
  static final TextStyle priceDisplay = _s(20, 24, FontWeight.w800, tracking: -0.01);
  static final TextStyle titleSm = _s(16, 22, FontWeight.w600);
  static final TextStyle bodyLg = _s(16, 24, FontWeight.w400);
  static final TextStyle bodyMd = _s(14, 20, FontWeight.w400, tracking: 0.01);
  static final TextStyle bodySemibold = _s(14, 20, FontWeight.w600, tracking: 0.01);
  static final TextStyle labelLg = _s(15, 20, FontWeight.w600, tracking: 0.01);
  static final TextStyle labelMd = _s(13, 18, FontWeight.w600, tracking: 0.02);
  static final TextStyle labelSm = _s(11, 14, FontWeight.w700, tracking: 0.04);

  /// Free-form Poppins style for the few places Stitch sets exact sizes.
  static TextStyle custom({
    required double size,
    required double line,
    FontWeight weight = FontWeight.w400,
    double tracking = 0,
    Color? color,
  }) =>
      _s(size, line, weight, tracking: tracking).copyWith(color: color);
}
