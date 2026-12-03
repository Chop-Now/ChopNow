import 'package:flutter/material.dart';

import '../cn_tokens.dart';

/// Progress dots for onboarding: the active step is a 24x6 Moringa pill, the
/// others 6x6 sand dots, with a smooth 300ms transition.
class CnPageDots extends StatelessWidget {
  const CnPageDots({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${index + 1} of $count',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                width: i == index ? 24 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == index
                      ? CnColors.primaryContainer
                      : CnColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
