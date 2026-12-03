import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cn_tokens.dart';

/// A tilted, rounded food photo used in the onboarding / welcome collages.
///
/// Positioned by its centre inside a fixed-size design canvas, rotated by
/// [degrees], with an optional Moringa outline so overlapping photos stay
/// separate (the design draws a thin dark edge between them).
class CnHeroPhoto extends StatelessWidget {
  const CnHeroPhoto({
    super.key,
    required this.asset,
    required this.cx,
    required this.cy,
    required this.width,
    required this.height,
    this.degrees = 0,
    this.radius = 20,
    this.outline = 0,
    this.semanticLabel,
  });

  final String asset;
  final double cx;
  final double cy;
  final double width;
  final double height;
  final double degrees;
  final double radius;
  final double outline;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: cx - width / 2,
      top: cy - height / 2,
      width: width,
      height: height,
      child: Transform.rotate(
        angle: degrees * math.pi / 180,
        child: Container(
          decoration: BoxDecoration(
            color: CnColors.forest,
            borderRadius: BorderRadius.circular(radius + outline),
          ),
          padding: EdgeInsets.all(outline),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.asset(
              asset,
              fit: BoxFit.cover,
              semanticLabel: semanticLabel,
              excludeFromSemantics: semanticLabel == null,
              gaplessPlayback: true,
            ),
          ),
        ),
      ),
    );
  }
}
