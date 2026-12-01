import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/impact_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/impact_provider.dart';
import '../../core/utils/impact_badges.dart';
import '../../core/utils/impact_series.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_header_panel.dart';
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
    final impact = signedIn ? ref.watch(impactProvider).valueOrNull : null;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnHeaderPanel(
            trailing: [
              if (impact != null) _ShareCircle(impact: impact),
            ],
            logoLeading: true,
            eyebrow: 'Your impact summary',
            headline: 'Your rescue\nso far.',
            headlineSize: 46,
            bottomPadding: 26,
          ),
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
    final series = monthSeries(impact);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin - 4, 20, CnSpace.margin - 4, CnSpace.xl + 24),
      children: [
        _StatsCard(impact: impact),
        if (impact.isEmpty) ...[
          const SizedBox(height: 16),
          const _FirstRescue(),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text('MILESTONES',
                  style: CnText.antonCustom(
                      size: 26, line: 28, color: CnColors.primaryContainer)),
            ),
            CnInlineLink(
              label: 'All Badges',
              color: CnColors.primaryContainer,
              style: CnText.bodySemibold.copyWith(
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
              onTap: () => context.push('/impact/badges'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < badges.length; i++)
              Expanded(
                child: _MiniBadge(
                  progress: badges[i],
                  tint: i,
                  onTap: () => context.push('/impact/badges'),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        _OverTimeCard(
            series: series, onTap: () => context.push('/impact/over-time')),
        const SizedBox(height: 22),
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
        const SizedBox(height: 18),
        CnButton.cta(
          label: 'Share my impact',
          trailing: Symbols.arrow_forward,
          onPressed: () {
            HapticFeedback.selectionClick();
            Share.share(shareText(impact));
          },
        ),
      ],
    );
  }
}

/// The yellow round share button in the header.
class _ShareCircle extends StatelessWidget {
  const _ShareCircle({required this.impact});

  final Impact impact;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Share my impact',
        excludeSemantics: true,
        onTap: () => Share.share(shareText(impact)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            Share.share(shareText(impact));
          },
          child: Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: CnColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(Symbols.share,
                size: 24, color: CnColors.primaryContainer),
          ),
        ),
      );
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.impact});

  final Impact impact;

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, String value, String? unit) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: CnText.antonCustom(
                        size: 34,
                        line: 36,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                    if (unit != null)
                      TextSpan(
                        text: ' ${unit.toUpperCase()}',
                        style: CnText.antonCustom(
                          size: 34,
                          line: 36,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: tile('Meals Rescued', thousands(impact.meals), null),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: tile('Food Saved', oneDecimal(impact.kg), 'kg'),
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
                child: tile('CO2e Avoided', oneDecimal(impact.co2), 'kg'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: tile('Water Saved', thousands(impact.water), 'L'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Estimates, worked out when each order is collected.',
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
      ],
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

/// A round badge with its name under it; yellow when earned, a soft tint when
/// still to earn.
class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.progress,
    required this.tint,
    required this.onTap,
  });

  final BadgeProgress progress;

  /// Which of the soft tints a locked badge takes (purely decorative).
  final int tint;
  final VoidCallback onTap;

  static const _locked = [
    Color(0xFFDAA08A),
    Color(0xFF91A397),
    Color(0xFFF2EAD6),
    Color(0xFFDAA08A),
  ];

  @override
  Widget build(BuildContext context) {
    final b = progress.badge;
    final earned = progress.earned;
    final bg =
        earned ? CnColors.secondaryContainer : _locked[tint % _locked.length];
    final pale = !earned && bg == const Color(0xFFF2EAD6);
    return Semantics(
      button: true,
      label: '${b.name}, ${earned ? 'earned' : '${progress.percent} percent'}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(
                  badgeIcon(b),
                  size: 30,
                  color: earned
                      ? CnColors.primaryContainer
                      : (pale ? const Color(0xFF7E9488) : Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                b.name,
                textAlign: TextAlign.center,
                style: CnText.labelMd.copyWith(
                  color: earned
                      ? CnColors.primaryContainer
                      : CnColors.primaryContainer.withValues(alpha: 0.5),
                  fontWeight: earned ? FontWeight.w700 : FontWeight.w500,
                ),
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
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 18, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.xl),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text('MEALS RESCUED OVER TIME',
                        style: CnText.antonCustom(
                            size: 26,
                            line: 28,
                            color: CnColors.primaryContainer)),
                  ),
                  const SizedBox(width: 8),
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Symbols.chevron_right,
                        size: 26, color: CnColors.primaryContainer),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Last 12 months',
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              const SizedBox(height: 18),
              ImpactBars(bars: series.bars, height: 190, labelled: true),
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
          Text('LOG IN TO SEE YOUR IMPACT',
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
