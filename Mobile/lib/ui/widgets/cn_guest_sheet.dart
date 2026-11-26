import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';
import 'cn_button.dart';
import 'cn_logo.dart';

/// "Log in to add to your cart" (Stitch: guest prompt). Shown when a signed-out
/// visitor tries something that needs an account (cart, favourites, ordering).
///
/// Uses the local navigator (`useRootNavigator: false`) - see Mobile/CLAUDE.md
/// on the GoRouter dialog crash.
Future<void> showGuestPrompt(
  BuildContext context, {
  String title = 'Log in to add to your cart',
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xB30C2D22),
    builder: (sheetContext) => _GuestSheet(title: title),
  );
}

class _GuestSheet extends StatelessWidget {
  const _GuestSheet({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    void go(String path) {
      // Take the router first: the sheet's own context is gone after pop().
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.go(path);
    }

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: CnColors.cream,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 6,
                    decoration: BoxDecoration(
                      color: CnColors.forest.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const CnLogoMark(height: 64, color: CnColors.forest),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: CnText.headlineLg.copyWith(
                      color: CnColors.forest,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      'You need a ChopNow account to reserve surplus food and '
                      'pick up orders across Kigali.',
                      textAlign: TextAlign.center,
                      style: CnText.bodyMd.copyWith(
                        color: const Color(0xFF333333),
                        height: 1.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  CnButton.cta(
                    label: 'Log in',
                    onPressed: () => go('/auth/login'),
                  ),
                  const SizedBox(height: 12),
                  CnButton.outlined(
                    label: 'Create account',
                    height: 56,
                    color: CnColors.forest,
                    textStyle:
                        CnText.labelLg.copyWith(fontWeight: FontWeight.w700),
                    onPressed: () => go('/auth/register'),
                  ),
                  const SizedBox(height: 8),
                  CnInlineLink(
                    label: 'Not now, continue browsing',
                    color: CnColors.forest.withValues(alpha: 0.7),
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Symbols.eco, size: 14, color: CnColors.forest),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Good Food, Not Waste • MTN MoMo & Airtel Money',
                          textAlign: TextAlign.center,
                          style: CnText.labelSm.copyWith(
                            color: CnColors.forest.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
