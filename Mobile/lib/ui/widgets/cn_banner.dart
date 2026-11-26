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
      : background = CnColors.primaryFixed,
        foreground = CnColors.onPrimaryFixed,
        iconColor = CnColors.primaryContainer,
        icon = Symbols.mark_email_read;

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
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(CnRadius.base),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, fill: 1, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: CnText.labelMd.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
