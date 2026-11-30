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
    this.fillColor = CnColors.primaryContainer,
    this.weakColor = CnColors.tertiaryContainer,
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
                    : CnColors.surfaceContainerHigh,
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
                  (score > 0 ? CnColors.onSurfaceVariant : CnColors.outline),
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
              : label.isEmpty
                  ? [bar]
                  : [bar, const SizedBox(height: 6), caption],
        ),
      ),
    );
  }
}

/// One line of the password requirements list: a tick (or an empty dot) and
/// the rule text, sized to sit two to a row.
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
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              child: met
                  ? const Icon(
                      Symbols.check,
                      size: 16,
                      weight: 600,
                      color: CnColors.primaryContainer,
                    )
                  : Center(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: CnColors.onSurfaceVariant,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: CnText.labelMd.copyWith(
                  color: color,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four password rules laid out two by two (design B3 and B8).
class CnRuleGrid extends StatelessWidget {
  const CnRuleGrid({
    super.key,
    required this.hasLength,
    required this.hasNumber,
    required this.hasUpper,
    required this.hasLower,
  });

  final bool hasLength;
  final bool hasNumber;
  final bool hasUpper;
  final bool hasLower;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 20,
      runSpacing: 6,
      children: [
        CnRuleRow(text: '8 or more characters', met: hasLength),
        CnRuleRow(text: 'A number', met: hasNumber),
        CnRuleRow(text: 'An uppercase letter', met: hasUpper),
        CnRuleRow(text: 'A lowercase letter', met: hasLower),
      ],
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
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: checked
                    ? CnColors.primaryContainer
                    : CnColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: checked
                      ? CnColors.primaryContainer
                      : CnColors.outlineVariant,
                  width: 1.5,
                ),
              ),
              child: checked
                  ? const Icon(
                      Symbols.check,
                      size: 18,
                      weight: 700,
                      color: CnColors.secondaryContainer,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
