import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/business_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/utils/app_links.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_rings.dart';
import '../../../ui/widgets/cn_top_bar.dart';

/// Pieces shared by the vendor verification screens (Stitch flow 9A).

/// "● Step 1 of 3   Business Details" with a three-part progress bar.
class StepHeader extends StatelessWidget {
  const StepHeader(
      {super.key, required this.step, required this.label, this.total = 3});

  final int step;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: CnColors.primary, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text('Step $step of $total',
                    style:
                        CnText.bodySemibold.copyWith(color: CnColors.primary)),
              ],
            ),
            Text(label,
                style:
                    CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          ],
        ),
        const SizedBox(height: 10),
        Semantics(
          label: 'Step $step of $total',
          child: Row(
            children: [
              for (var i = 1; i <= total; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 8,
                    decoration: BoxDecoration(
                      color: i <= step
                          ? CnColors.primary
                          : CnColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                  ),
                ),
                if (i < total) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The Moringa header of the three verification steps (designs I2-I4): back
/// and logo, "STEP 1 OF 3", a three-part yellow progress bar, the phase name in
/// mono and the step's headline in Anton.
class VerifyPanel extends StatelessWidget {
  const VerifyPanel({
    super.key,
    required this.step,
    required this.phase,
    required this.title,
    required this.fallback,
    this.total = 3,
  });

  final int step;
  final int total;

  /// "Verify your business" / "Review application".
  final String phase;
  final String title;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: ColoredBox(
            color: CnColors.forest,
            child: CnRings(
              centerX: 0.79,
              centerY: 0.42,
              color: CnColors.secondaryContainer,
              rings: [(105, 0.2)],
            ),
          ),
        ),
        Column(
          children: [
            CnTopBar(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(fallback),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'STEP $step OF $total',
                    style: CnText.monoCustom(
                      size: 11,
                      line: 16,
                      tracking: 0.2,
                      color: CnColors.secondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'Step $step of $total',
                    child: Row(
                      children: [
                        for (var i = 1; i <= total; i++) ...[
                          Expanded(
                            child: Container(
                              height: 5,
                              decoration: BoxDecoration(
                                color: i <= step
                                    ? CnColors.secondaryContainer
                                    : CnColors.inverseOnSurface
                                        .withValues(alpha: 0.25),
                                borderRadius:
                                    BorderRadius.circular(CnRadius.full),
                              ),
                            ),
                          ),
                          if (i < total) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    phase.toUpperCase(),
                    style: CnText.monoCustom(
                      size: 11,
                      line: 16,
                      tracking: 0.2,
                      color: CnColors.secondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    header: true,
                    child: Text(
                      title.toUpperCase(),
                      style: CnText.antonCustom(
                        size: 42,
                        line: 42,
                        color: CnColors.inverseOnSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The first shop of the signed-in vendor, or null while loading/none.
final myShopProvider = Provider<AsyncValue<Business?>>((ref) {
  return ref
      .watch(myBusinessesProvider)
      .whenData((l) => l.isEmpty ? null : l.first);
});

/// "Need help? Contact support at help@... or call +250..." with each part
/// shown only when the server has it.
class SupportLine extends ConsumerWidget {
  const SupportLine(
      {super.key,
      this.prefix = 'Need help? Contact support',
      this.light = false});

  final String prefix;
  final bool light;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(platformSettingsProvider).valueOrNull;
    final email = s?.supportEmail;
    final phone = s?.supportPhone;
    final color =
        light ? CnColors.onPrimaryContainer : CnColors.onSurfaceVariant;
    final link = light ? CnColors.sunnyYellow : CnColors.primaryContainer;
    Widget tap(String text, String url) => Semantics(
        button: true,
        child: GestureDetector(
          onTap: () => AppLinks.open(url),
          child: Text(text,
              style: CnText.labelMd
                  .copyWith(color: link, decoration: TextDecoration.underline)),
        ));
    if (email == null && phone == null) {
      return TextButton(
        onPressed: () => context.push('/contact'),
        child: Text('Contact us', style: CnText.labelLg.copyWith(color: link)),
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(prefix,
            style: CnText.labelMd
                .copyWith(color: color, fontWeight: FontWeight.w400)),
        if (email != null) tap(email, 'mailto:$email'),
        if (email != null && phone != null)
          Text('or call',
              style: CnText.labelMd
                  .copyWith(color: color, fontWeight: FontWeight.w400)),
        if (phone != null) tap(phone, 'tel:${phone.replaceAll(' ', '')}'),
      ],
    );
  }
}

/// Leaves the vendor area for the customer app (a vendor still waiting for
/// approval can browse and order as a customer).
Future<void> goToCustomerApp(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authProvider);
  if (auth is AuthAuthenticated && auth.user.roles.contains('consumer')) {
    await ref.read(authProvider.notifier).switchRole('consumer');
    if (context.mounted) context.go('/home');
  } else {
    context.go('/home');
  }
}

/// A pill button used for the secondary actions on these screens.
Widget quietButton(String label, VoidCallback? onTap) =>
    CnButton.text(label: label, onPressed: onTap);

/// The icon for a shop type card.
IconData shopTypeIcon(String key) => switch (key) {
      'farmer' => Symbols.psychiatry,
      'supermarket' => Symbols.shopping_cart,
      'bakery' => Symbols.bakery_dining,
      'restaurant' => Symbols.restaurant,
      'cafe' => Symbols.local_cafe,
      _ => Symbols.storefront,
    };
