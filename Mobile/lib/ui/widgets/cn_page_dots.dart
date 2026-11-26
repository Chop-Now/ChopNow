import 'package:flutter/material.dart';

import '../cn_tokens.dart';

/// Progress dots for onboarding: the active step is a 28x8 yellow pill, the
/// others 8x8 sand dots, with a smooth 300ms transition.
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
              if (i > 0) const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                width: i == index ? 28 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == index
                      ? CnColors.secondaryContainer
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
