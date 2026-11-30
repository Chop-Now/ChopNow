import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/impact_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/impact_provider.dart';
import '../../core/utils/impact_badges.dart';
import '../../core/utils/impact_series.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../home/discovery_header.dart';
import 'impact_kit.dart';

/// My Impact (Stitch flow 7): what the person's rescues add up to, the
/// milestones they are on, and the last twelve months.
///
/// Every figure is the server's own estimate (see "How we calculate impact").
class ImpactScreen extends ConsumerWidget {
  const ImpactScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(authProvider) is AuthAuthenticated;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const DiscoveryHeader(title: 'Impact'),
          Expanded(
            child: !signedIn ? const _SignedOut() : const _SignedInBody(),
          ),
        ],
      ),
    );
  }
}

/// Loads and shows the impact. Only built for a signed-in person, so a guest
/// never asks the server for it.
class _SignedInBody extends ConsumerWidget {
  const _SignedInBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(impactProvider);
    return RefreshIndicator(
      color: CnColors.primary,
      onRefresh: () async {
        ref.invalidate(impactProvider);
        await ref.read(impactProvider.future);
      },
      child: async.when(
        loading: () => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(CnSpace.margin),
          children: const [
            _Skeleton(height: 300),
            SizedBox(height: 24),
            _Skeleton(height: 180)
          ],
        ),
        error: (e, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(CnSpace.margin),
          children: [
            const SizedBox(height: 32),
            const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
            const SizedBox(height: 12),
            Text('We could not load your impact',
                textAlign: TextAlign.center,
                style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 8),
            Text(ApiException.fromDioError(e).message,
                textAlign: TextAlign.center,
                style:
                    CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            const SizedBox(height: 20),
            CnButton.cta(
              label: 'Try again',
              onPressed: () => ref.invalidate(impactProvider),
            ),
          ],
        ),
        data: (impact) => ImpactSummary(impact: impact),
      ),
    );
  }
}

/// The body of My Impact for a loaded [Impact].
class ImpactSummary extends ConsumerWidget {
  const ImpactSummary({super.key, required this.impact});

  final Impact impact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badges =
        ref.watch(impactBadgesProvider).valueOrNull ?? badgeProgress(impact);
    final featured = featuredBadges(badges);
    final series = monthSeries(impact);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin, 16, CnSpace.margin, CnSpace.xl + 24),
      children: [
        Text('Your Impact Summary',
            style: CnText.displayMd.copyWith(color: CnColors.primary)),
        const SizedBox(height: 4),
        Text(
          'Every meal rescued keeps good food on Kigali plates and out of landfills.',
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        _StatsCard(impact: impact),
        if (impact.isEmpty) ...[
          const SizedBox(height: 16),
          const _FirstRescue(),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text('Milestones',
                  style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            ),
            CnInlineLink(
              label: 'All Badges',
              color: CnColors.secondary,
              onTap: () => context.push('/impact/badges'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < featured.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: _MiniBadge(
                    progress: featured[i],
                    onTap: () => context.push('/impact/badges'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        _OverTimeCard(
            series: series, onTap: () => context.push('/impact/over-time')),
        const SizedBox(height: 16),
        _MethodLink(onTap: () => context.push('/impact/how-it-works')),
        const SizedBox(height: 24),
        Center(
          child: Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.recycling,
                      size: 20, color: CnColors.secondary),
                  const SizedBox(width: 8),
                  Text('ChopNow Rwanda',
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.primary)),
                ],
              ),
              const SizedBox(height: 2),
              Text('Good Food, Not Waste',
                  style: CnText.labelSm.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.impact});

  final Impact impact;

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String label, String value, String? unit,
        {bool big = false, Color valueColor = CnColors.onPrimary}) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CnColors.primaryContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(CnRadius.base),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: CnColors.secondaryFixed),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        CnText.labelSm.copyWith(color: CnColors.secondaryFixed),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: (big ? CnText.displayMd : CnText.headlineLg)
                          .copyWith(color: valueColor),
                    ),
                    if (unit != null)
                      TextSpan(
                        text: ' $unit',
                        style: CnText.bodyMd.copyWith(
                            color: valueColor.withValues(alpha: 0.8),
                            fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ImpactCard(
      color: CnColors.primary,
      padding: const EdgeInsets.all(24),
      shadow: CnShadow.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('YOUR IMPACT',
              style: CnText.labelMd
                  .copyWith(color: CnColors.onPrimary.withValues(alpha: 0.8))),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: tile(Symbols.restaurant, 'Meals Rescued',
                      thousands(impact.meals), null,
                      big: true, valueColor: CnColors.secondaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: tile(
                      Symbols.scale, 'Food Saved', oneDecimal(impact.kg), 'kg'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: tile(Symbols.cloud_off, 'CO2e Avoided',
                      oneDecimal(impact.co2), 'kg'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: tile(Symbols.water_drop, 'Water Saved',
                      thousands(impact.water), 'L',
                      valueColor: CnColors.secondaryFixed),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Estimates, worked out when each order is collected.',
            style: CnText.labelSm.copyWith(
                color: CnColors.onPrimary.withValues(alpha: 0.7),
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

/// Shown while there is nothing counted yet.
class _FirstRescue extends StatelessWidget {
  const _FirstRescue();

  @override
  Widget build(BuildContext context) => ImpactCard(
        color: CnColors.secondaryContainer.withValues(alpha: 0.3),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your impact starts with your first rescue',
                style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 4),
            Text(
              'Collect or receive an order and the meals, food, CO2e and water you saved will show up here.',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            CnButton.filled(
              label: 'Find a deal',
              height: 52,
              onPressed: () => context.go('/home'),
            ),
          ],
        ),
      );
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.progress, required this.onTap});

  final BadgeProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = progress.badge;
    final earned = progress.earned;
    return Semantics(
      button: true,
      label: '${b.name}, ${earned ? 'earned' : '${progress.percent} percent'}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ImpactCard(
          color: earned
              ? CnColors.surfaceContainerLow
              : CnColors.surfaceContainerHigh.withValues(alpha: 0.6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: earned
                      ? CnColors.secondaryFixed
                      : CnColors.surfaceContainerHighest,
                  shape: BoxShape.circle,
                  boxShadow: earned ? CnShadow.sm : null,
                ),
                child: Icon(
                  earned ? badgeIcon(b) : Symbols.lock,
                  size: 20,
                  fill: earned ? 1 : 0,
                  color: earned ? CnColors.primary : CnColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                b.name,
                style: CnText.bodySemibold.copyWith(
                    color: earned
                        ? CnColors.onSurface
                        : CnColors.onSurfaceVariant),
              ),
              Text(b.goal,
                  style: CnText.labelSm.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w500)),
              const Spacer(),
              const SizedBox(height: 8),
              if (earned)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: CnColors.secondaryFixed.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.check_circle,
                          size: 14, fill: 1, color: CnColors.primary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text('Earned',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.labelSm
                                .copyWith(color: CnColors.primary)),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ImpactProgressBar(fraction: progress.fraction),
                    const SizedBox(height: 4),
                    Text(progress.progressText,
                        style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverTimeCard extends StatelessWidget {
  const _OverTimeCard({required this.series, required this.onTap});

  final ImpactSeries series;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Meals rescued over time. ${series.caption}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ImpactCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Meals Rescued Over Time',
                          style: CnText.bodySemibold
                              .copyWith(color: CnColors.primary)),
                      Text('Last 12 months',
                          style: CnText.labelSm.copyWith(
                              color: CnColors.onSurfaceVariant,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                      color: CnColors.secondaryFixed.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text('${series.meals} Total',
                        style:
                            CnText.labelMd.copyWith(color: CnColors.primary)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ImpactBars(bars: series.bars, height: 144),
            ],
          ),
        ),
      ),
    );
  }
}

class _MethodLink extends StatelessWidget {
  const _MethodLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'How we calculate impact',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ImpactCard(
          color: CnColors.surfaceContainer,
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: CnColors.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Symbols.info, size: 20, color: CnColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How we calculate impact',
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.primary)),
                    Text(
                      'Learn how Kigali surplus meals translate into kilograms and carbon savings.',
                      style: CnText.labelSm.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const Icon(Symbols.chevron_right,
                  size: 22, color: CnColors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 48),
          const Icon(Symbols.eco, size: 56, color: CnColors.primaryContainer),
          const SizedBox(height: 16),
          Text('Log in to see your impact',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Your rescued meals, food and CO2e will be here.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          CnButton.cta(
              label: 'Log in', onPressed: () => context.go('/auth/login')),
        ],
      );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.lg),
        ),
      );
}
