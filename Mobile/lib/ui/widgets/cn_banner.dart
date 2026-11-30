import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// Inline message box: an error from the server, or a short notice.
class CnBanner extends StatelessWidget {
  const CnBanner.error(this.message, {super.key})
      : background = CnColors.errorContainer,
        foreground = CnColors.onErrorContainer,
        iconColor = CnColors.error,
        icon = Symbols.error;

  const CnBanner.success(this.message, {super.key})
      : background = CnColors.secondaryContainer,
        foreground = CnColors.primaryContainer,
        iconColor = CnColors.primaryContainer,
        icon = Symbols.check;

  /// Neutral cream note (a hint, not a result).
  const CnBanner.info(this.message, {super.key})
      : background = CnColors.surfaceContainerLow,
        foreground = CnColors.primaryContainer,
        iconColor = CnColors.primaryContainer,
        icon = Symbols.help;

  final String message;
  final Color background;
  final Color foreground;
  final Color iconColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(CnRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, weight: 600, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: CnText.bodyMd.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
