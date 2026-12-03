import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';
import 'cn_logo.dart';
import 'cn_rings.dart';

/// Colour of a [CnHeaderPanel].
enum CnHeaderTone { moringa, yellow }

/// The coloured header block used by most screens in the design: an optional
/// white back button, the logo, optional trailing buttons, a mono eyebrow, an
/// Anton headline, a sentence of support text and an optional widget at the
/// bottom (a search box, tabs).
///
/// It sits at the top of the page and pads itself below the status bar / notch
/// / dynamic island, so screens never need their own SafeArea at the top.
class CnHeaderPanel extends StatelessWidget {
  const CnHeaderPanel({
    super.key,
    this.onBack,
    this.showLogo = true,
    this.logoLeading = false,
    this.trailing = const [],
    this.eyebrow,
    this.headline,
    this.headlineSize = 46,
    this.subtitle,
    this.bottom,
    this.tone = CnHeaderTone.moringa,
    this.rings = true,
    this.bottomPadding = 24,
    this.logoSize = 23,
    this.topPadding,
  });

  /// Shows the white round back button when set.
  final VoidCallback? onBack;
  final bool showLogo;

  /// Put the logo at the left (Browse, Home) instead of centred.
  final bool logoLeading;
  final List<Widget> trailing;
  final String? eyebrow;

  /// Upper-cased here; use "\n" for the design's line break.
  final String? headline;
  final double headlineSize;
  final String? subtitle;
  final Widget? bottom;
  final CnHeaderTone tone;
  final bool rings;
  final double bottomPadding;

  /// Font size of the logo lockup.
  final double logoSize;

  /// Top padding when the phone has no notch (default 22).
  final double? topPadding;

  /// System-bar style for the screen this panel heads.
  static SystemUiOverlayStyle overlay(CnHeaderTone tone) =>
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            tone == CnHeaderTone.yellow ? Brightness.dark : Brightness.light,
        statusBarBrightness:
            tone == CnHeaderTone.yellow ? Brightness.light : Brightness.dark,
      );

  @override
  Widget build(BuildContext context) {
    final yellow = tone == CnHeaderTone.yellow;
    final panel = yellow ? CnColors.secondaryContainer : CnColors.forest;
    final ink = yellow ? CnColors.primaryContainer : CnColors.inverseOnSurface;
    final accent = yellow ? CnColors.primaryContainer : CnColors.sunnyYellow;
    final insetTop = MediaQuery.of(context).padding.top;

    final logo = showLogo
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: CnLogoLockup(
              fontSize: logoSize,
              markColor:
                  yellow ? CnColors.primaryContainer : CnColors.sunnyYellow,
              textColor: yellow ? CnColors.primaryContainer : Colors.white,
            ),
          )
        : null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay(tone),
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: panel,
              child: rings
                  ? CnRings(
                      centerX: 0.79,
                      centerY: 0.42,
                      color: yellow
                          ? CnColors.primaryContainer
                          : CnColors.secondaryContainer,
                      rings: const [(105, 0.2)],
                    )
                  : null,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              insetTop + (insetTop > 0 ? 8 : (topPadding ?? 22)),
              22,
              bottomPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      if (onBack != null)
                        Semantics(
                          button: true,
                          label: 'Go back',
                          excludeSemantics: true,
                          onTap: onBack,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onBack,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Symbols.chevron_left,
                                size: 26,
                                color: CnColors.primaryContainer,
                              ),
                            ),
                          ),
                        ),
                      if (logo != null && logoLeading)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: logo,
                          ),
                        )
                      else if (logo != null) ...[
                        Expanded(child: Center(child: logo)),
                        // Keep the logo centred when only one side has a button.
                        SizedBox(
                          width: onBack != null && trailing.isEmpty ? 44 : 0,
                        ),
                      ] else
                        const Spacer(),
                      for (var i = 0; i < trailing.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        trailing[i],
                      ],
                    ],
                  ),
                ),
                if (eyebrow != null || headline != null)
                  SizedBox(height: eyebrow != null ? 24 : 10),
                if (eyebrow != null)
                  Text(
                    eyebrow!.toUpperCase(),
                    style: CnText.monoCustom(
                      size: 11,
                      line: 16,
                      tracking: 0.2,
                      color: accent,
                    ),
                  ),
                if (headline != null) ...[
                  SizedBox(height: eyebrow != null ? 8 : 0),
                  Text(
                    headline!.toUpperCase(),
                    style: CnText.antonCustom(
                      size: headlineSize,
                      line: headlineSize * 0.956,
                      color: ink,
                    ),
                  ),
                ],
                if (subtitle != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    subtitle!,
                    style: CnText.custom(
                      size: 16,
                      line: 22,
                      color: ink.withValues(alpha: 0.92),
                    ),
                  ),
                ],
                if (bottom != null) ...[
                  const SizedBox(height: 18),
                  bottom!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A 44px circle button for a header's trailing side (cart, filter, share...)
/// with an optional yellow count badge. White outline on Moringa.
class CnHeaderCircle extends StatelessWidget {
  const CnHeaderCircle({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.filled = false,
    this.light = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  /// Solid white circle (on a photo) instead of an outline.
  final bool filled;

  /// Moringa icon on a light surface (outline is a sand line).
  final bool light;

  @override
  Widget build(BuildContext context) {
    final iconColor =
        filled || light ? CnColors.primaryContainer : CnColors.inverseOnSurface;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: filled ? Colors.white : null,
                  shape: BoxShape.circle,
                  border: filled
                      ? null
                      : Border.all(
                          color: light
                              ? CnColors.outlineVariant
                              : CnColors.inverseOnSurface
                                  .withValues(alpha: 0.28),
                        ),
                ),
                child: Icon(icon, size: 22, color: iconColor),
              ),
              if (badge > 0)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: CnColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: CnText.custom(
                        size: 12,
                        line: 14,
                        weight: FontWeight.w700,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
