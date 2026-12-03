import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// A network photo that never leaves a hole: a soft tile while it loads and a
/// quiet food icon if there is no photo or it fails to load.
class CnImage extends StatelessWidget {
  const CnImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.icon = Symbols.restaurant,
    this.iconSize = 32,
  });

  final String? url;
  final BoxFit fit;
  final IconData icon;
  final double iconSize;

  Widget _fallback() => ColoredBox(
        color: CnColors.surfaceContainer,
        child: Center(
          child: Icon(icon, size: iconSize, color: CnColors.outlineVariant),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final u = url;
    if (u == null || u.isEmpty) return _fallback();
    return Image.network(
      u,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : _fallback(),
      errorBuilder: (context, error, stack) => _fallback(),
    );
  }
}
