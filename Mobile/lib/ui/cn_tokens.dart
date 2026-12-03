import 'package:flutter/material.dart';

/// ChopNow design tokens (Moringa design, "ChopNow App - All Screens").
///
/// Every value here was measured from the approved design frames, not
/// guessed: the dominant colours of all 118 frames are white, Moringa
/// #0B3B2C, the warm ground #FCF8EF, Now Yellow #FBC22D, cream #F7EFDD,
/// the borders #EFE5CF / #E6D9BC and Pepper #B93C12. Screens must use these
/// tokens and nothing else; no ad-hoc hex values.
///
/// The member names are the ones the app has always used (they read like
/// Material roles), but the values are the new design's:
///   primary / primaryContainer / forest ... Moringa (structure + text)
///   surface ............................... the warm ground
///   surfaceContainerLowest ................ white (cards, sheets)
///   surfaceContainerLow / Container ....... cream fills (chips, fields)
///   secondaryContainer / sunnyYellow ...... Now Yellow (the one CTA colour)
///   orange / tertiaryContainer ............ Pepper (discounts, urgency)
class CnColors {
  CnColors._();

  // ── Surfaces ──
  /// Page ground (warm off-white).
  static const Color surface = Color(0xFFFCF8EF);
  static const Color surfaceBright = Color(0xFFFCF8EF);
  static const Color surfaceDim = Color(0xFFEFE5CF);
  static const Color surfaceContainerLowest =
      Color(0xFFFFFFFF); // cards, sheets
  static const Color surfaceContainerLow = Color(0xFFF7EFDD); // cream fills
  static const Color surfaceContainer = Color(0xFFF7EFDD);
  static const Color surfaceContainerHigh = Color(0xFFEFE5CF);
  static const Color surfaceContainerHighest = Color(0xFFE6D9BC);
  static const Color surfaceVariant = Color(0xFFEFE5CF);

  // ── Primary: Moringa ──
  /// Moringa. Headlines, dark surfaces, primary text, dark buttons.
  static const Color primaryContainer = Color(0xFF0B3B2C);
  static const Color primary = Color(0xFF0B3B2C);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFFB9D3C5);
  static const Color primaryFixed = Color(0xFFDCE8D2); // soft green tint
  static const Color primaryFixedDim = Color(0xFFCFE0BF);
  static const Color onPrimaryFixed = Color(0xFF062319);
  static const Color onPrimaryFixedVariant = Color(0xFF1E4A3C);
  static const Color surfaceTint = Color(0xFF1E4A3C);

  // ── Secondary: Now Yellow ──
  /// The one primary-action yellow, always with Moringa text on it.
  static const Color secondaryContainer = Color(0xFFFBC22D);
  static const Color onSecondaryContainer = Color(0xFF0B3B2C);
  static const Color secondary = Color(0xFF785900); // dark gold text on light
  static const Color secondaryFixed = Color(0xFFFFE9A8);
  static const Color secondaryFixedDim = Color(0xFFFBC22D);
  static const Color onSecondaryFixed = Color(0xFF251A00);

  // ── Tertiary: Pepper ──
  static const Color tertiary = Color(0xFF8F2C0D);
  static const Color tertiaryContainer = Color(0xFFB93C12);
  static const Color onTertiaryContainer = Color(0xFFFFFFFF);
  static const Color tertiaryFixed = Color(0xFFFDEBDD);
  static const Color tertiaryFixedDim = Color(0xFFF4C9B0);
  static const Color onTertiaryFixed = Color(0xFF3C0800);

  // ── Error (a cooler, deeper red than Pepper so they never blur) ──
  static const Color error = Color(0xFFB3261E);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFCE4E1);
  static const Color onErrorContainer = Color(0xFF8C1A14);

  // ── Text and lines ──
  static const Color onSurface = Color(0xFF0B3B2C);
  static const Color onSurfaceVariant = Color(0xFF4F5F57);
  static const Color outline = Color(0xFF8A958F);
  static const Color outlineVariant = Color(0xFFE6D9BC);
  static const Color inverseSurface = Color(0xFF0E2E23);
  static const Color inverseOnSurface = Color(0xFFFCF8EF);

  // ── Brand literals ──
  static const Color forest = Color(0xFF0B3B2C);
  static const Color forestLight = Color(0xFF1E4A3C);
  static const Color forestDark = Color(0xFF062319);
  static const Color sunnyYellow = Color(0xFFFBC22D);
  static const Color golden = Color(0xFFE8A317);
  static const Color orange = Color(0xFFB93C12);
  static const Color cream = Color(0xFFF7EFDD);
  static const Color sand = Color(0xFFEFE5CF);
  static const Color sandDark = Color(0xFFE6D9BC);
  static const Color warmWhite = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF17150F);

  /// Hairline border on white cards and inputs.
  static const Color hairline = Color(0xFFEFE5CF);

  /// Success (kept apart from Moringa so a green tick never reads as brand).
  static const Color success = Color(0xFF1F7A4D);
}

/// Spacing scale (8-point grid).
class CnSpace {
  CnSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// Page side margin (design: 24).
  static const double margin = 24;

  /// Gap between cards in a list.
  static const double gutter = 16;
}

/// Corner radii (design: 8 / 14 / 20 / pill; buttons 16, inputs 14).
class CnRadius {
  CnRadius._();

  static const double sm = 8;
  static const double md = 14;
  static const double base = 16;
  static const double lg = 20;
  static const double xl = 28;
  static const double full = 9999;
}

/// Soft, green-tinted shadows (no black, no glow).
class CnShadow {
  CnShadow._();

  static const List<BoxShadow> sm = [
    BoxShadow(
      color: Color(0x0F0B3B2C),
      offset: Offset(0, 1),
      blurRadius: 3,
    ),
  ];

  static const List<BoxShadow> md = [
    BoxShadow(
      color: Color(0x140B3B2C),
      offset: Offset(0, 6),
      blurRadius: 16,
      spreadRadius: -4,
    ),
    BoxShadow(
      color: Color(0x0D0B3B2C),
      offset: Offset(0, 2),
      blurRadius: 6,
      spreadRadius: -2,
    ),
  ];
}

/// Type scale. Anton (ultra-condensed, ALL CAPS in the design) for headlines
/// and prices, Inter for body / buttons / titles, JetBrains Mono for the tiny
/// letter-spaced eyebrows and badges. Colour is applied by the caller.
///
/// Anton styles are written for UPPERCASE text: the design never shows a
/// lowercase Anton headline, so call sites pass `text.toUpperCase()` (or use
/// [CnCaps]).
class CnText {
  CnText._();

  static const String display = 'Anton';
  static const String body = 'Inter';
  static const String mono = 'JetBrainsMono';

  /// Kept for callers that read the old name: the body family.
  static const String family = body;

  static TextStyle _inter(
    double size,
    double line,
    FontWeight weight, {
    double tracking = 0,
  }) =>
      TextStyle(
        fontFamily: body,
        fontSize: size,
        height: line / size,
        fontWeight: weight,
        letterSpacing: tracking * size,
      );

  static TextStyle _anton(double size, double line, {double tracking = 0}) =>
      TextStyle(
        fontFamily: display,
        fontSize: size,
        height: line / size,
        fontWeight: FontWeight.w400,
        letterSpacing: tracking * size,
      );

  static TextStyle _mono(
    double size,
    double line,
    FontWeight weight, {
    double tracking = 0,
  }) =>
      TextStyle(
        fontFamily: mono,
        fontSize: size,
        height: line / size,
        fontWeight: weight,
        letterSpacing: tracking * size,
      );

  // Anton: display, headlines, prices.
  static final TextStyle displayLg = _anton(44, 42, tracking: 0.005);
  static final TextStyle displayMd = _anton(32, 32, tracking: 0.005);
  static final TextStyle headlineLg = _anton(26, 28, tracking: 0.005);
  static final TextStyle priceDisplay = _anton(24, 26);

  // Inter: titles, body, labels.
  static final TextStyle headlineMd = _inter(18, 24, FontWeight.w700);
  static final TextStyle titleSm = _inter(16, 22, FontWeight.w700);
  static final TextStyle bodyLg = _inter(16, 24, FontWeight.w400);
  static final TextStyle bodyMd = _inter(14, 20, FontWeight.w400);
  static final TextStyle bodySemibold = _inter(14, 20, FontWeight.w600);
  static final TextStyle labelLg = _inter(15, 20, FontWeight.w600);
  static final TextStyle labelMd = _inter(13, 18, FontWeight.w600);

  // JetBrains Mono: eyebrows, badges, small caps labels.
  static final TextStyle labelSm =
      _mono(11, 14, FontWeight.w500, tracking: 0.14);
  static final TextStyle eyebrow =
      _mono(11, 16, FontWeight.w500, tracking: 0.2);

  /// Free-form Inter style for the few places the design sets exact sizes.
  static TextStyle custom({
    required double size,
    required double line,
    FontWeight weight = FontWeight.w400,
    double tracking = 0,
    Color? color,
  }) =>
      _inter(size, line, weight, tracking: tracking).copyWith(color: color);

  /// Free-form Anton style (UPPERCASE text).
  static TextStyle antonCustom({
    required double size,
    required double line,
    double tracking = 0,
    Color? color,
  }) =>
      _anton(size, line, tracking: tracking).copyWith(color: color);

  /// Free-form mono style.
  static TextStyle monoCustom({
    required double size,
    required double line,
    FontWeight weight = FontWeight.w500,
    double tracking = 0.14,
    Color? color,
  }) =>
      _mono(size, line, weight, tracking: tracking).copyWith(color: color);
}

/// Upper-case helper so Anton headlines are written once, in plain English.
extension CnCaps on String {
  /// Headline form (Anton is drawn in capitals only).
  String get caps => toUpperCase();
}
