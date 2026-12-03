import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';
import 'cn_button.dart';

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
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: CnColors.outlineVariant,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title.toUpperCase(),
                          style: CnText.antonCustom(
                            size: 30,
                            line: 30,
                            color: CnColors.primaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Close',
                        excludeSemantics: true,
                        onTap: () => Navigator.of(context).pop(),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: CnColors.surfaceContainerLow,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Symbols.close,
                                size: 22, color: CnColors.primaryContainer),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You need an account to save food and order. It takes a minute.',
                    style: CnText.bodyLg
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  CnButton.dark(
                    label: 'Log in',
                    onPressed: () => go('/auth/login'),
                  ),
                  const SizedBox(height: 12),
                  CnButton.filled(
                    label: 'Create account',
                    background: CnColors.surfaceContainerLow,
                    foreground: CnColors.primaryContainer,
                    shadow: const [],
                    onPressed: () => go('/auth/register'),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: CnInlineLink(
                      label: 'Not now, continue browsing',
                      style: CnText.bodySemibold.copyWith(
                        decoration: TextDecoration.underline,
                      ),
                      onTap: () => Navigator.of(context).pop(),
                    ),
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
