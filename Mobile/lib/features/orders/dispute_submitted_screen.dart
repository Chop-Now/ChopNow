import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/order_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'dispute_screen.dart' show DisputeReceipt;
import 'widgets/delivery_info_card.dart' show telUri;
import 'widgets/order_kit.dart';

/// "Report received" (Stitch flow 6): the report is in, here is its reference
/// and how we will answer.
class DisputeSubmittedScreen extends ConsumerWidget {
  const DisputeSubmittedScreen({super.key, required this.receipt, this.clock = DateTime.now});

  /// The case just filed. Null when the screen is opened without one (for
  /// example after the app was restarted), in which case only the thanks shows.
  final DisputeReceipt? receipt;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = receipt;
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final phone = settings?.supportPhone;
    final email = settings?.supportEmail;
    final now = clock();

    final about = (r == null || r.orderRef.isEmpty)
        ? 'We have received your report.'
        : 'We have received your report regarding Order ${r.orderRef}.';

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          OrderTopBar(onBack: () => context.go('/orders')),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, 24, CnSpace.margin, CnSpace.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Burst(),
                  const SizedBox(height: 24),
                  Text('REPORT RECEIVED',
                      textAlign: TextAlign.center,
                      style: CnText.displayMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 8),
                  Text(
                    '$about Our team is investigating and will follow up with you by email shortly.',
                    textAlign: TextAlign.center,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  if (r != null) ...[
                    const SizedBox(height: 24),
                    OrderCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Symbols.assignment_turned_in,
                                  size: 22, color: CnColors.primary),
                              const SizedBox(width: 8),
                              Text('Case Details',
                                  style: CnText.headlineMd
                                      .copyWith(color: CnColors.primary)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          OrderKeyValue('Reference', r.reference,
                              valueWidget: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: CnColors.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(CnRadius.full),
                                ),
                                child: Text(r.reference,
                                    style: CnText.bodySemibold
                                        .copyWith(color: CnColors.onSurface)),
                              )),
                          if (r.orderRef.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            OrderKeyValue(
                              'Order',
                              r.shopName.isEmpty
                                  ? r.orderRef
                                  : '${r.orderRef} (${r.shopName})',
                            ),
                          ],
                          const SizedBox(height: 12),
                          OrderKeyValue('Issue', r.issue),
                          const SizedBox(height: 12),
                          OrderKeyValue('Submitted', whenLabel(r.submittedAt, now)),
                          const SizedBox(height: 12),
                          OrderKeyValue(
                            'Expected response',
                            'We will reply by email',
                            valueWidget: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: CnColors.secondaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text('We will reply by email',
                                      textAlign: TextAlign.right,
                                      style: CnText.bodySemibold
                                          .copyWith(color: CnColors.primary)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(CnSpace.md),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: CnColors.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.support_agent,
                              size: 18, color: CnColors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: (phone == null && email == null)
                              ? Text(
                                  'Need urgent assistance? Open the help centre for ways to reach us.',
                                  style: CnText.bodyMd
                                      .copyWith(color: CnColors.onSurface),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Need urgent assistance? Reach us on:',
                                        style: CnText.bodyMd
                                            .copyWith(color: CnColors.onSurface)),
                                    if (phone != null)
                                      _Link(
                                        label: phone,
                                        onTap: () => AppLinks.open(telUri(phone)),
                                      ),
                                    if (email != null)
                                      _Link(
                                        label: email,
                                        onTap: () => AppLinks.open('mailto:$email'),
                                      ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  CnButton.filled(
                    label: 'Back to orders',
                    height: 56,
                    trailing: Symbols.arrow_forward,
                    textStyle: CnText.headlineMd,
                    onPressed: () => context.go('/orders'),
                  ),
                  const SizedBox(height: 12),
                  CnButton.text(
                    label: 'Return to home',
                    color: CnColors.onSurfaceVariant,
                    onPressed: () => context.go('/home'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Text(label,
              style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
        ),
      );
}

/// A green check with scattered confetti, as in Stitch.
class _Burst extends StatelessWidget {
  const _Burst();

  @override
  Widget build(BuildContext context) {
    Widget dot(double size, Color color, {double? l, double? t, double? r, double? b}) =>
        Positioned(
          left: l,
          top: t,
          right: r,
          bottom: b,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        );

    return Center(
      child: ExcludeSemantics(
        child: SizedBox(
          width: 112,
          height: 112,
          child: Stack(
            alignment: Alignment.center,
            children: [
              dot(14, CnColors.secondaryContainer, l: 4, t: 8),
              dot(10, CnColors.tertiaryContainer.withValues(alpha: 0.8), r: 8, t: 2),
              dot(12, CnColors.primaryFixedDim, l: 10, b: 6),
              dot(10, CnColors.secondaryContainer, r: 2, b: 12),
              dot(8, CnColors.secondary, l: 0, t: 52),
              dot(8, CnColors.primary, r: 0, t: 48),
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: CnColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: CnShadow.md,
                ),
                child: const Icon(Symbols.check,
                    size: 44, fill: 1, color: CnColors.primaryFixed),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
