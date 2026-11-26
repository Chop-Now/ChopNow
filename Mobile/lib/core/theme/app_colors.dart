import 'package:flutter/material.dart';

/// LEGACY colour bridge, rebranded to the new ChopNow palette.
///
/// New screens use `CnColors` in `lib/ui/cn_tokens.dart` (the exact Stitch
/// tokens). This class only exists so screens that have not been rebuilt yet
/// keep compiling and already pick up the new brand colours; it is deleted
/// once every screen is rebuilt.
///
/// New brand: forest green `#123F30`, sunny yellow `#FFC531`, orange
/// `#E8552F`, cream `#FAF3E3`, ink `#161410`.
///
/// Two contrast rules are load-bearing — breaking them fails WCAG badly:
///   • **Never white on Now Yellow** (1.58:1). Yellow carries Char or Moringa.
///   • **On Pepper, only Char passes** (5.02:1); white is 3.64:1, so white on
///     Pepper is for large display text only, never small labels or badges.
class AppColors {
  AppColors._();

  // ── Brand ──
  static const Color moringa = Color(0xFF123F30);
  static const Color nowYellow = Color(0xFFFFC531);
  static const Color pepper = Color(0xFFE8552F);
  static const Color fufu = Color(0xFFFAF3E3);
  static const Color char = Color(0xFF161410);

  // ── Brand Primary: Moringa ──
  static const Color primary = moringa;
  static const Color primaryDark = Color(0xFF0C2D22);
  static const Color primaryLight = Color(0xFF1B4B3A);
  static const Color primarySurface = Color(0xFFE7EFEB); // subtle green tint

  // ── Brand Accent: Now Yellow ──
  static const Color accent = nowYellow;
  static const Color accentDark = Color(0xFFE8A317);
  static const Color accentLight = Color(0xFFFFD668);
  static const Color accentSurface = Color(0xFFFFF7E4);

  // ── Secondary Accent: Pepper (discounts, prices, urgency) ──
  static const Color secondaryAccent = pepper;
  static const Color secondaryAccentDark = Color(0xFFCE4522);
  static const Color secondaryAccentSurface = Color(0xFFFDEDE8);

  // ── Backgrounds (layered, matches web) ──
  /// Main scaffold ground — faint off-white green.
  static const Color background = Color(0xFFFFF9ED);

  /// Standard surface: cards, sheets, panels.
  static const Color surface = Color(0xFFFFFFFF);

  /// Secondary band, used to separate a section from the ground.
  static const Color surfaceVariant = Color(0xFFF4EDDD);

  // ── Dark Theme (deep Moringa greens) ──
  static const Color darkBackground = Color(0xFF071A13);
  static const Color darkSurface = Color(0xFF0C2419);
  static const Color darkSurfaceVariant = Color(0xFF143327);
  static const Color darkBorder = Color(0xFF1E4735);

  // ── Borders ──
  static const Color border = Color(0xFFE9E2D2);
  static const Color borderFocus = moringa;

  // ── Text ──
  static const Color textPrimary = Color(0xFF1E1C12);
  static const Color textSecondary = Color(0xFF414944);
  static const Color textTertiary = Color(0xFF717974);

  /// White on Moringa is 12.9:1 — safe.
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  /// **Char, not white.** White on Now Yellow is 1.58:1 and fails outright.
  static const Color textOnAccent = char;

  /// **Char, not white.** White on Pepper is 3.64:1 — fails at body size.
  static const Color textOnSecondaryAccent = char;

  // ── Semantic ──
  // Deliberately kept distinct from the brand colours: Moringa is a green and
  // Now Yellow / Pepper are warm, so success/warning/error use hues far enough
  // away that state still reads as state rather than as branding.
  static const Color success = Color(0xFF16A34A); // brighter than Moringa
  static const Color successSurface = Color(0xFFE7F7EE);
  static const Color warning = Color(0xFFB45309); // darker than Now Yellow
  static const Color warningSurface = Color(0xFFFDF3E3);
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorSurface = Color(0xFFFFDAD6);
  static const Color info = Color(0xFF2563EB);
  static const Color infoSurface = Color(0xFFE8F0FE);

  // ── Impact Colors ──
  static const Color co2Green = success;
  static const Color mealOrange = pepper;
  static const Color savingsGold = accentDark;

  // ── Status Pills ──
  static const Color statusPending = warning;
  static const Color statusActive = success;
  static const Color statusCancelled = error;
  static const Color statusCompleted = info;

  // ── Gradient Definitions ──
  /// Signature Moringa gradient for main CTAs and dark hero panels.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryLight, moringa, primaryDark],
    stops: [0.0, 0.5, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Horizontal Moringa gradient for badges and highlights.
  static const LinearGradient primaryGradientHorz = LinearGradient(
    colors: [primaryLight, moringa],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Now Yellow gradient — always pair with Char/Moringa text.
  static const LinearGradient accentGradient = LinearGradient(
    colors: [accentLight, nowYellow, accentDark],
    stops: [0.0, 0.5, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Pepper gradient for discount and urgency treatments.
  static const LinearGradient pepperGradient = LinearGradient(
    colors: [Color(0xFFF2703F), pepper, secondaryAccentDark],
    stops: [0.0, 0.5, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF15503B), moringa, Color(0xFF06170F)],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient impactGradient = LinearGradient(
    colors: [moringa, primaryLight],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ── Overlay ──
  static const Color overlayLight = Color(0x330F3D2E); // 20% Moringa
  static const Color overlayDark = Color(0x99071A13); // 60% deep Moringa
  static const Color shimmerBase = Color(0xFFEDF3EF);
  static const Color shimmerHighlight = Color(0xFFFFFFFF);
}
