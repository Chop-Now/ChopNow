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
          const ImpactTopBar(title: 'Badges'),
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
                      CnSpace.margin, 16, CnSpace.margin, CnSpace.xl),
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: CnColors.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.military_tech,
                              size: 18, color: CnColors.onSecondaryContainer),
                        ),
                        const SizedBox(width: 8),
                        Text('MILESTONES & IMPACT',
                            style: CnText.labelSm
                                .copyWith(color: CnColors.secondary)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Your Badges',
                        style: CnText.displayMd
                            .copyWith(color: CnColors.onSurface)),
                    const SizedBox(height: 4),
                    Text(
                      'Celebrate your milestones rescuing delicious surplus food in Kigali.',
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 20),
                    Text('Featured Milestones',
                        style:
                            CnText.titleSm.copyWith(color: CnColors.onSurface)),
                    const SizedBox(height: 12),
                    for (var i = 0; i < ordered.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      BadgeCard(
                        progress: ordered[i],
                        onTap: () =>
                            showBadgeSheet(context, ordered[i], impact),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ImpactCard(
                      color: CnColors.surfaceContainer,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: CnColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Symbols.info,
                                size: 18, color: CnColors.secondaryContainer),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Automatic Tracking',
                                    style: CnText.labelMd
                                        .copyWith(color: CnColors.onSurface)),
                                Text(
                                  'Badges are awarded automatically as your completed pickups and deliveries are counted.',
                                  style: CnText.bodyMd.copyWith(
                                      color: CnColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: CnInlineLink(
                        label: 'How we calculate impact',
                        leading: Symbols.help,
                        trailing: Symbols.arrow_forward,
                        color: CnColors.secondary,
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
