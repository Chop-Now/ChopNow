import 'package:flutter/material.dart';

import '../cn_tokens.dart';

/// Thin concentric circle lines drawn on dark Moringa panels (the design's
/// "olive rings"). Each ring is a 1px Now Yellow line at a low opacity.
///
/// [centerX] / [centerY] are fractions of the box (0.5 = middle); radii are in
/// logical pixels so the rings keep their size on every screen.
class CnRings extends StatelessWidget {
  const CnRings({
    super.key,
    required this.rings,
    this.centerX = 0.5,
    this.centerY = 0.5,
    this.color = CnColors.secondaryContainer,
  });

  /// (radius, opacity) pairs.
  final List<(double, double)> rings;
  final double centerX;
  final double centerY;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _RingsPainter(rings, centerX, centerY, color),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.rings, this.cx, this.cy, this.color);

  final List<(double, double)> rings;
  final double cx;
  final double cy;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * cx, size.height * cy);
    for (final (radius, opacity) in rings) {
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old.rings != rings || old.cx != cx || old.cy != cy || old.color != color;
}
