import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// Password strength bar with a caption. [score] is 0 to [segments].
///
/// Sign-up uses four yellow segments and a right-aligned hint; the reset
/// screen uses three forest segments with a plain caption on the left.
class CnStrengthMeter extends StatelessWidget {
  const CnStrengthMeter({
    super.key,
    required this.score,
    required this.label,
    this.segments = 4,
    this.gap = 6,
    this.fillColor = CnColors.secondaryContainer,
    this.weakColor = CnColors.orange,
    this.hint,
    this.labelColor,
    this.labelWeight,
    this.captionFirst = false,
  });

  final int score;
  final int segments;
  final double gap;
  final String label;
  final String? hint;
  final Color fillColor;
  final Color weakColor;
  final Color? labelColor;
  final FontWeight? labelWeight;

  /// Reset layout: caption row above the bar instead of below it.
  final bool captionFirst;

  @override
  Widget build(BuildContext context) {
    final bar = Row(
      children: [
        for (var i = 0; i < segments; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 6,
              decoration: BoxDecoration(
                color: i < score
                    ? (score <= 1 && segments == 4 ? weakColor : fillColor)
                    : (segments == 4
                        ? CnColors.surfaceVariant
                        : CnColors.surfaceContainerHighest),
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
          ),
        ],
      ],
    );

    final caption = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: CnText.labelSm.copyWith(
              color: labelColor ??
                  (score > 0 ? CnColors.secondary : CnColors.outline),
              fontWeight: labelWeight,
            ),
          ),
        ),
        if (hint != null)
          Text(hint!, style: CnText.labelSm.copyWith(color: CnColors.outline)),
      ],
    );

    return Semantics(
      label: 'Password strength: $label',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: captionFirst
              ? [caption, const SizedBox(height: 8), bar]
              : [bar, const SizedBox(height: 6), caption],
        ),
      ),
    );
  }
}

/// One line of the password requirements list: an empty or ticked circle and
/// the rule text.
class CnRuleRow extends StatelessWidget {
  const CnRuleRow({super.key, required this.text, required this.met});

  final String text;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color = met ? CnColors.primaryContainer : CnColors.onSurfaceVariant;
    return Semantics(
      label: '$text: ${met ? 'done' : 'not yet'}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(
              met ? Symbols.check_circle : Symbols.radio_button_unchecked,
              size: 18,
              fill: met ? 1 : 0,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: CnText.bodyMd.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Square-ish tick box used for agreeing to terms.
class CnCheckBox extends StatelessWidget {
  const CnCheckBox({super.key, required this.checked, required this.onChanged});

  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!checked),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color:
                    checked ? CnColors.primary : CnColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(6),
                boxShadow: CnShadow.sm,
              ),
              child: checked
                  ? const Icon(Symbols.check, size: 16, color: CnColors.onPrimary)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
