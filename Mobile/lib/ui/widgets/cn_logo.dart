import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../cn_tokens.dart';

/// The ChopNow arrow mark, redrawn with fully rounded edges (soft corners and
/// a rounded arrow tip, matching the pill buttons) instead of the original
/// sharp points. The SVG is a single shape, tinted with [color].
class CnLogoMark extends StatelessWidget {
  const CnLogoMark({
    super.key,
    this.height = 32,
    this.color = CnColors.sunnyYellow,
  });

  final double height;
  final Color color;

  static const double aspect = 234 / 239;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/brand/logo_mark.svg',
      height: height,
      width: height * aspect,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}

/// Mark + "ChopNow" wordmark in Poppins ExtraBold, built from live text so it
/// scales crisply at any size and respects the brand colours.
class CnLogoLockup extends StatelessWidget {
  const CnLogoLockup({
    super.key,
    this.fontSize = 34,
    this.markColor = CnColors.sunnyYellow,
    this.textColor = CnColors.cream,
  });

  final double fontSize;
  final Color markColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ChopNow',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CnLogoMark(height: fontSize * 1.08, color: markColor),
            SizedBox(width: fontSize * 0.3),
            Text(
              'ChopNow',
              maxLines: 1,
              style: TextStyle(
                fontFamily: CnText.family,
                fontSize: fontSize,
                height: 1.1,
                fontWeight: FontWeight.w800,
                letterSpacing: -fontSize * 0.01,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The round app-icon badge used in headers: yellow mark on a forest circle.
class CnAppIconBadge extends StatelessWidget {
  const CnAppIconBadge({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: CnColors.forest,
        shape: BoxShape.circle,
        boxShadow: CnShadow.sm,
      ),
      child: CnLogoMark(height: size * 0.5),
    );
  }
}
