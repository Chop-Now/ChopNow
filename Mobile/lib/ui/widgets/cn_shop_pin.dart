import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// How much a pin says about its shop, by how far the map is zoomed in, the way
/// Google Maps reveals names as you zoom.
enum PinDetail {
  /// Just the pin.
  none,

  /// The pin and the shop's name.
  name,

  /// The pin, the name and a "from RWF 2,400" line.
  nameAndPrice;

  /// The level for a map zoom. Names appear around street-block level, the price
  /// line only when a few streets fill the screen.
  static PinDetail forZoom(double zoom) {
    if (zoom >= 15.5) return nameAndPrice;
    if (zoom >= 13.5) return name;
    return none;
  }
}

/// A shop on the map: a location pin with a storefront inside, whose tip is the
/// exact spot. Put it in a flutter_map `Marker` sized by [sizeFor] and anchored
/// with [anchorFor], so the tip, not the middle, sits on the coordinate.
///
/// Idle pins are forest green with a yellow shop; the selected one is Now Yellow
/// with a forest shop and is a little bigger, so it reads at a glance. With
/// [label] (and [detail]) the shop's name hangs under the tip, outlined in white
/// so it reads on any map colour.
class CnShopPin extends StatelessWidget {
  const CnShopPin({super.key, this.selected = false, this.label, this.detail});

  final bool selected;
  final String? label;
  final String? detail;

  static const double _ratio = 1.38;
  static const double _labelWidth = 156;
  static const double _gap = 2;
  static const double _nameHeight = 17;
  static const double _detailHeight = 15;

  static double _pinWidth(bool selected) => selected ? 56 : 44;
  static double _pinHeight(bool selected) => _pinWidth(selected) * _ratio;

  /// The marker box: the pin alone, or the pin with its text under it.
  static Size sizeFor({required bool selected, String? label, String? detail}) {
    final w = _pinWidth(selected);
    final h = _pinHeight(selected);
    if (label == null) return Size(w, h);
    return Size(
      math.max(w, _labelWidth),
      h + _gap + _nameHeight + (detail == null ? 0 : _detailHeight),
    );
  }

  /// The marker `alignment` that puts the pin's tip on the coordinate.
  static Alignment anchorFor({required bool selected, String? label, String? detail}) {
    final size = sizeFor(selected: selected, label: label, detail: detail);
    final tipY = _pinHeight(selected);
    return Alignment(0, 1 - 2 * tipY / size.height);
  }

  @override
  Widget build(BuildContext context) {
    final w = _pinWidth(selected);
    final h = _pinHeight(selected);
    final box = sizeFor(selected: selected, label: label, detail: detail);
    return SizedBox(
      width: box.width,
      height: box.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: (box.width - w) / 2,
            width: w,
            height: h,
            child: CustomPaint(
              painter: _PinPainter(selected: selected),
              child: Align(
                alignment: Alignment(0, w / h - 1),
                child: Icon(
                  Symbols.storefront,
                  size: w * 0.5,
                  fill: 1,
                  color: selected
                      ? CnColors.primaryContainer
                      : CnColors.secondaryContainer,
                ),
              ),
            ),
          ),
          if (label != null)
            Positioned(
              top: h + _gap,
              left: 0,
              right: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HaloText(
                    label!,
                    height: _nameHeight,
                    size: 12.5,
                    weight: FontWeight.w800,
                    color: CnColors.primaryContainer,
                  ),
                  if (detail != null)
                    _HaloText(
                      detail!,
                      height: _detailHeight,
                      size: 11,
                      weight: FontWeight.w600,
                      color: CnColors.onSurfaceVariant,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One line of map text with a white outline, as Google Maps draws its labels.
class _HaloText extends StatelessWidget {
  const _HaloText(
    this.text, {
    required this.height,
    required this.size,
    required this.weight,
    required this.color,
  });

  final String text;
  final double height;
  final double size;
  final FontWeight weight;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // A white outline from eight tiny shadows, so each line is one Text.
    const o = 1.4;
    final halo = [
      for (final d in const [
        Offset(-o, 0), Offset(o, 0), Offset(0, -o), Offset(0, o),
        Offset(-o, -o), Offset(o, -o), Offset(-o, o), Offset(o, o),
      ])
        Shadow(color: Colors.white.withValues(alpha: 0.95), offset: d, blurRadius: 0.6),
    ];
    return SizedBox(
      height: height,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        softWrap: false,
        style: TextStyle(
          fontSize: size,
          fontWeight: weight,
          height: 1.15,
          color: color,
          shadows: halo,
        ),
      ),
    );
  }
}

class _PinPainter extends CustomPainter {
  const _PinPainter({required this.selected});

  final bool selected;

  /// The outline: a circle for the head and a point straight down from it,
  /// joined by the two tangent lines.
  static Path outline(Size size) {
    final r = size.width / 2;
    final centre = Offset(r, r);
    final tip = Offset(r, size.height);
    final d = size.height - r; // centre to tip
    final phi = math.acos((r / d).clamp(0.0, 1.0));
    final left = centre + Offset(-r * math.sin(phi), r * math.cos(phi));
    return Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(left.dx, left.dy)
      ..arcTo(Rect.fromCircle(center: centre, radius: r), math.pi / 2 + phi,
          2 * math.pi - 2 * phi, false)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Leave room for the outline stroke inside the box.
    const inset = 2.0;
    final inner = Size(size.width - inset * 2, size.height - inset);
    canvas.save();
    canvas.translate(inset, inset);
    final path = outline(inner);
    canvas.drawShadow(path.shift(const Offset(0, 1.5)), Colors.black, 4, true);
    canvas.drawPath(
        path,
        Paint()
          ..color = selected ? CnColors.secondaryContainer : CnColors.primaryContainer);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = selected ? CnColors.primaryContainer : Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.selected != selected;
}
