import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';

/// "You're all set!" (Stitch: "Email Verified Success").
class EmailVerifiedScreen extends StatelessWidget {
  const EmailVerifiedScreen({super.key, this.next = '/home'});

  /// Where Continue (or the close button) goes.
  final String next;

  @override
  Widget build(BuildContext context) {
    void done() => context.go(next);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: CnColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Semantics(
                      button: true,
                      label: 'Dismiss',
                      excludeSemantics: true,
                      onTap: done,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: done,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: CnColors.surfaceContainerHigh,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Symbols.close,
                            size: 20,
                            color: CnColors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _SuccessBadge(),
                          const SizedBox(height: CnSpace.lg),
                          Text(
                            "You're all set!",
                            textAlign: TextAlign.center,
                            style: CnText.displayMd.copyWith(
                              color: CnColors.primary,
                              height: 1.2,
                              letterSpacing: -0.025 * 28,
                            ),
                          ),
                          const SizedBox(height: CnSpace.sm),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 310),
                            child: Text(
                              'Your email has been verified. You are ready to '
                              'start rescuing delicious food in Kigali.',
                              textAlign: TextAlign.center,
                              style: CnText.labelLg.copyWith(
                                color: CnColors.onSurface,
                                height: 1.625,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: CnSpace.lg),
                  child: CnButton.cta(
                    label: 'Continue',
                    trailing: Symbols.arrow_forward,
                    shadow: CnShadow.md,
                    textStyle: CnText.headlineMd,
                    onPressed: done,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge();

  Widget _dot(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 144,
        height: 144,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -4,
              right: 12,
              child: _dot(14, CnColors.secondaryContainer),
            ),
            Positioned(
              top: 28,
              left: -4,
              child: _dot(10, CnColors.primaryFixedDim),
            ),
            Positioned(
              bottom: 12,
              left: 16,
              child: _dot(12, CnColors.secondaryContainer),
            ),
            Positioned(
              bottom: -4,
              right: 28,
              child: _dot(8, CnColors.primary),
            ),
            Positioned(
              top: 67,
              right: -12,
              child: _dot(10, CnColors.secondaryFixed),
            ),
            Container(
              width: 144,
              height: 144,
              decoration: BoxDecoration(
                color: CnColors.primary.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                color: CnColors.secondaryContainer.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: CnColors.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: CnColors.primary.withValues(alpha: 0.15),
                    offset: const Offset(0, 20),
                    blurRadius: 25,
                    spreadRadius: -5,
                  ),
                ],
              ),
              child: const Icon(
                Symbols.check_circle,
                size: 48,
                fill: 1,
                weight: 700,
                color: CnColors.secondaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
