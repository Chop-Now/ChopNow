import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/impact_provider.dart';
import '../../core/utils/impact_badges.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'impact_kit.dart';

/// Your Badges (Stitch flow 7): every milestone with how far along it is.
/// Tapping one opens its detail sheet.
///
/// Badges are worked out from the person's real totals (see
/// `core/utils/impact_badges.dart`); the server keeps no badge records, so no
/// earned-on date is shown.
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(impactProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const ImpactTopBar(title: 'Your badges'),
          Expanded(
            child: async.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: CnColors.primary),
              ),
              error: (e, _) => ListView(
                padding: const EdgeInsets.all(CnSpace.margin),
                children: [
                  const SizedBox(height: 48),
                  const Icon(Symbols.cloud_off,
                      size: 48, color: CnColors.outline),
                  const SizedBox(height: 12),
                  Text('We could not load your badges',
                      textAlign: TextAlign.center,
                      style:
                          CnText.headlineMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 8),
                  Text(ApiException.fromDioError(e).message,
                      textAlign: TextAlign.center,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                  const SizedBox(height: 20),
                  CnButton.cta(
                    label: 'Try again',
                    onPressed: () => ref.invalidate(impactProvider),
                  ),
                ],
              ),
              data: (impact) {
                final all = ref.watch(impactBadgesProvider).valueOrNull ??
                    badgeProgress(impact);
                // Earned first, then the closest to earning.
                final ordered = [
                  ...all.where((b) => b.earned),
                  ...(all.where((b) => !b.earned).toList()
                    ..sort((a, b) => b.fraction.compareTo(a.fraction))),
                ];
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                      CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
                  children: [
                    Text('CELEBRATE YOUR MILESTONES',
                        style: CnText.monoCustom(
                            size: 11,
                            line: 16,
                            tracking: 0.2,
                            color: CnColors.tertiaryContainer)),
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      child: Text('YOUR BADGES',
                          style: CnText.antonCustom(
                              size: 60,
                              line: 62,
                              color: CnColors.primaryContainer)),
                    ),
                    const SizedBox(height: 18),
                    for (var i = 0; i < ordered.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      BadgeCard(
                        progress: ordered[i],
                        onTap: () =>
                            showBadgeSheet(context, ordered[i], impact),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(CnRadius.lg),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Symbols.check,
                              size: 26, color: CnColors.primaryContainer),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Automatic tracking: badges update each time an order is collected.',
                              style: CnText.bodyLg
                                  .copyWith(color: CnColors.primaryContainer),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: CnInlineLink(
                        label: 'How we calculate impact',
                        style: CnText.bodySemibold.copyWith(
                          color: CnColors.primaryContainer,
                          decoration: TextDecoration.underline,
                        ),
                        onTap: () => context.push('/impact/how-it-works'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
