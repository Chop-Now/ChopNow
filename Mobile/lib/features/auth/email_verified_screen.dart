import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_rings.dart';

/// "Email verified." (design B7): a full-screen Now Yellow moment with a
/// Moringa tick, one line of good news and the way on.
class EmailVerifiedScreen extends StatelessWidget {
  const EmailVerifiedScreen({super.key, this.next = '/home'});

  /// Where Continue (or Dismiss) goes.
  final String next;

  @override
  Widget build(BuildContext context) {
    void done() => context.go(next);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: CnColors.secondaryContainer,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: CnColors.secondaryContainer,
        body: Stack(
          children: [
            const Positioned.fill(
              child: CnRings(
                centerX: 0.1,
                centerY: 0.12,
                color: CnColors.primaryContainer,
                rings: [(150, 0.2)],
              ),
            ),
            SafeArea(
              child: CustomScrollView(
                physics: const ClampingScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: CnLogoLockup(
                              fontSize: 23,
                              markColor: CnColors.primaryContainer,
                              textColor: CnColors.primaryContainer,
                            ),
                          ),
                          const Spacer(flex: 3),
                          Center(
                            child: ExcludeSemantics(
                              child: Container(
                                width: 110,
                                height: 110,
                                decoration: const BoxDecoration(
                                  color: CnColors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Symbols.check,
                                  size: 60,
                                  weight: 600,
                                  color: CnColors.secondaryContainer,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'ALL SET',
                            textAlign: TextAlign.center,
                            style: CnText.monoCustom(
                              size: 11,
                              line: 16,
                              tracking: 0.2,
                              color: CnColors.primaryContainer,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'EMAIL VERIFIED.',
                            textAlign: TextAlign.center,
                            style: CnText.antonCustom(
                              size: 50,
                              line: 50,
                              color: CnColors.primaryContainer,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Your email has been verified. You are ready to '
                            'start rescuing delicious food in Kigali.',
                            textAlign: TextAlign.center,
                            style: CnText.custom(
                              size: 17,
                              line: 24,
                              color: CnColors.primaryContainer,
                            ),
                          ),
                          const Spacer(flex: 4),
                          const SizedBox(height: 24),
                          CnButton.dark(label: 'Continue', onPressed: done),
                          const SizedBox(height: 4),
                          Center(
                            child: CnInlineLink(
                              label: 'Dismiss',
                              style: CnText.bodySemibold.copyWith(
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                              ),
                              onTap: done,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
