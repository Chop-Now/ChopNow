import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/impact_model.dart';
import '../../core/utils/impact_badges.dart';
import '../../core/utils/impact_series.dart';
import '../../core/utils/order_display.dart' show dayLabel;
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';

/// Pieces shared by the Impact screens (Stitch flow 7).

/// Back arrow, the screen's name in the middle, the profile circle on the right.
class ImpactTopBar extends StatelessWidget {
  const ImpactTopBar({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.95),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 8),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 8),
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Go back',
                  excludeSemantics: true,
                  onTap: () => _back(context),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _back(context),
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(Symbols.arrow_back,
                          size: 24, color: CnColors.primary),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: CnText.titleSm.copyWith(color: CnColors.primary),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Profile',
                  excludeSemantics: true,
                  onTap: () => context.go('/profile'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => context.go('/profile'),
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: CnColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(Symbols.person,
                                size: 18, color: CnColors.onPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _back(BuildContext context) =>
      context.canPop() ? context.pop() : context.go('/impact');
}

/// A white (or tinted) rounded card with the design's soft shadow.
class ImpactCard extends StatelessWidget {
  const ImpactCard({
    super.key,
    required this.child,
    this.color = CnColors.surfaceContainerLow,
    this.padding = const EdgeInsets.all(CnSpace.md),
    this.radius = CnRadius.lg,
    this.shadow = CnShadow.sm,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final List<BoxShadow> shadow;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: shadow,
        ),
        child: child,
      );
}

IconData badgeIcon(ImpactBadge b) => switch (b.id) {
      'food_waste_warrior' => Symbols.shield,
      'carbon_crusader' => Symbols.cloud_off,
      'kigali_legend' => Symbols.star,
      _ => Symbols.eco,
    };

/// A thin progress bar.
class ImpactProgressBar extends StatelessWidget {
  const ImpactProgressBar({
    super.key,
    required this.fraction,
    this.height = 6,
    this.track = CnColors.surfaceContainerHighest,
    this.fill = CnColors.outline,
  });

  final double fraction;
  final double height;
  final Color track;
  final Color fill;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(CnRadius.full),
        child: Container(
          height: height,
          color: track,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: fraction.clamp(0.0, 1.0),
            child: Container(color: fill),
          ),
        ),
      );
}

/// Meals per month (or per day) as bars. [labelled] prints each value above its
/// bar (the "Impact over time" chart); the small card on My Impact does not.
class ImpactBars extends StatelessWidget {
  const ImpactBars({
    super.key,
    required this.bars,
    this.height = 144,
    this.labelled = false,
    this.semanticsLabel,
  });

  final List<ImpactBar> bars;
  final double height;
  final bool labelled;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final max = bars.fold<double>(0, (m, b) => b.value > m ? b.value : m);
    final peak = max > 0 ? bars.indexWhere((b) => b.value == max) : -1;
    return Semantics(
      label: semanticsLabel,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(builder: (context, c) {
          const labelRoom = 18.0;
          const valueRoom = 18.0;
          final area = c.maxHeight - labelRoom - (labelled ? valueRoom : 0);
          return Stack(
            children: [
              if (labelled)
                for (final f in const [0.0, 0.5, 1.0])
                  Positioned(
                    left: 0,
                    right: 0,
                    top: (labelled ? valueRoom : 0) + area * f,
                    child: Container(
                        height: 1, color: CnColors.surfaceContainerHighest),
                  ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < bars.length; i++)
                    Expanded(
                      child: _Bar(
                        bar: bars[i],
                        areaHeight: area,
                        fraction: max <= 0 ? 0 : bars[i].value / max,
                        peak: i == peak,
                        labelled: labelled,
                      ),
                    ),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.bar,
    required this.areaHeight,
    required this.fraction,
    required this.peak,
    required this.labelled,
  });

  final ImpactBar bar;
  final double areaHeight;
  final double fraction;
  final bool peak;
  final bool labelled;

  @override
  Widget build(BuildContext context) {
    final empty = bar.value <= 0;
    final Color color;
    if (empty) {
      color = CnColors.surfaceContainerHighest;
    } else if (labelled) {
      color = peak ? CnColors.secondaryContainer : CnColors.primary;
    } else {
      color = peak
          ? CnColors.primary
          : CnColors.primary.withValues(
              alpha: fraction < 0.34 ? 0.3 : (fraction < 0.67 ? 0.45 : 0.6));
    }
    final barHeight = empty
        ? areaHeight * 0.06
        : (areaHeight * fraction).clamp(areaHeight * 0.08, areaHeight);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (labelled)
          SizedBox(
            height: 18,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${bar.value.round()}',
                  style: CnText.labelSm.copyWith(
                    color: peak ? CnColors.primary : CnColors.onSurfaceVariant,
                    fontWeight: peak ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        SizedBox(
          height: areaHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: labelled ? 8 : null,
              margin:
                  labelled ? null : const EdgeInsets.symmetric(horizontal: 2),
              height: barHeight,
              decoration: BoxDecoration(
                color: color,
                borderRadius: labelled
                    ? BorderRadius.circular(CnRadius.full)
                    : const BorderRadius.vertical(top: Radius.circular(2)),
                boxShadow: labelled && peak ? CnShadow.sm : null,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 18,
          child: Center(
            child: Text(
              bar.label,
              style: CnText.labelSm.copyWith(
                color: peak ? CnColors.primary : CnColors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A line that climbs as CO2e is avoided, with a soft fill under it.
class ImpactSparkline extends StatelessWidget {
  const ImpactSparkline({super.key, required this.values, this.height = 64});

  final List<double> values;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _SparkPainter(values)),
        ),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final max = values.fold<double>(0, (m, v) => v > m ? v : m);
    const pad = 6.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    Offset at(int i) => Offset(
          pad + w * i / (values.length - 1),
          pad + h - (max <= 0 ? 0 : h * values[i] / max),
        );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1);
      final b = at(i);
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final area = Path.from(line)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas.drawPath(
        area, Paint()..color = CnColors.primary.withValues(alpha: 0.10));
    canvas.drawPath(
      line,
      Paint()
        ..color = CnColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    final end = at(values.length - 1);
    canvas.drawCircle(end, 5, Paint()..color = CnColors.secondaryContainer);
    canvas.drawCircle(
      end,
      5,
      Paint()
        ..color = CnColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.values != values;
}

/// One badge as a card: earned (yellow tint) or locked with its progress.
class BadgeCard extends StatelessWidget {
  const BadgeCard({super.key, required this.progress, required this.onTap});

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
              ? CnColors.secondaryContainer.withValues(alpha: 0.3)
              : CnColors.surfaceContainerLow,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _BadgeTile(progress: progress),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              b.name,
                              style: CnText.headlineMd.copyWith(
                                color: earned
                                    ? CnColors.primary
                                    : CnColors.onSurface,
                              ),
                            ),
                            if (!earned)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: CnColors.surfaceContainer,
                                  borderRadius:
                                      BorderRadius.circular(CnRadius.full),
                                ),
                                child: Text(
                                  '${progress.percent}%',
                                  style: CnText.labelSm.copyWith(
                                      color: CnColors.onSurfaceVariant),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          b.about,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (earned)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: CnColors.primary,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Symbols.verified,
                              size: 16,
                              fill: 1,
                              color: CnColors.secondaryContainer),
                          const SizedBox(width: 6),
                          Text(
                              progress.earnedAt == null
                                  ? 'Earned'
                                  : 'Earned ${dayLabel(progress.earnedAt!, DateTime.now())}',
                              style: CnText.labelSm.copyWith(
                                  color: CnColors.secondaryContainer)),
                        ],
                      ),
                    ),
                    Text('${progress.progressText} Completed',
                        style:
                            CnText.labelSm.copyWith(color: CnColors.primary)),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        Text(progress.progressText,
                            style: CnText.labelSm
                                .copyWith(color: CnColors.onSurface)),
                        Text(progress.leftText,
                            style: CnText.labelSm
                                .copyWith(color: CnColors.secondary)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ImpactProgressBar(
                      fraction: progress.fraction,
                      height: 10,
                      track: CnColors.surfaceContainer,
                      fill: CnColors.primary,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.progress});

  final BadgeProgress progress;

  @override
  Widget build(BuildContext context) {
    final earned = progress.earned;
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: earned
                  ? CnColors.secondaryContainer
                  : CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
              boxShadow: earned ? CnShadow.md : null,
            ),
            child: Center(
              child: earned
                  ? Icon(badgeIcon(progress.badge),
                      size: 32, fill: 1, color: CnColors.primary)
                  : Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(badgeIcon(progress.badge),
                          size: 26, color: CnColors.primary),
                    ),
            ),
          ),
          Positioned(
            right: -4,
            bottom: -4,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: earned
                    ? CnColors.primary
                    : CnColors.surfaceContainerHighest,
                shape: BoxShape.circle,
                boxShadow: CnShadow.sm,
              ),
              child: Icon(
                earned ? Symbols.check : Symbols.lock,
                size: 14,
                color: earned
                    ? CnColors.secondaryContainer
                    : CnColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The badge detail sheet (Stitch: "Badge detail").
Future<void> showBadgeSheet(
    BuildContext context, BadgeProgress progress, Impact impact) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: CnColors.surfaceContainerLowest,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: CnColors.primary.withValues(alpha: 0.6),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _BadgeSheet(progress: progress, impact: impact),
  );
}

class _BadgeSheet extends StatelessWidget {
  const _BadgeSheet({required this.progress, required this.impact});

  final BadgeProgress progress;
  final Impact impact;

  @override
  Widget build(BuildContext context) {
    final b = progress.badge;
    final earned = progress.earned;
    final unit = progress.isMeals ? 'Meals' : 'kg CO2e';
    final shown = progress.isMeals
        ? '${progress.value.floor()}'
        : oneDecimal(progress.value);
    final target = progress.badge.target.round();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        24 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: 48,
                    height: 6,
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Semantics(
                    button: true,
                    label: 'Close badge',
                    excludeSemantics: true,
                    onTap: () => Navigator.of(context).pop(),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: CnColors.surfaceContainerLow,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(Symbols.close,
                                  size: 20, color: CnColors.onSurface),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (earned)
                    Container(
                      width: 116,
                      height: 116,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: CnColors.secondaryContainer, width: 2),
                      ),
                    ),
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: earned
                          ? CnColors.primary
                          : CnColors.surfaceContainerHigh,
                      shape: BoxShape.circle,
                      boxShadow: earned
                          ? [
                              BoxShadow(
                                color: CnColors.primary.withValues(alpha: 0.2),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      badgeIcon(b),
                      size: 46,
                      fill: 1,
                      color: earned
                          ? CnColors.secondaryContainer
                          : CnColors.onSurfaceVariant,
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: earned
                            ? CnColors.secondaryContainer
                            : CnColors.surfaceContainerHighest,
                        shape: BoxShape.circle,
                        boxShadow: CnShadow.md,
                      ),
                      child: Icon(earned ? Symbols.check : Symbols.lock,
                          size: 16, color: CnColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(b.name,
              textAlign: TextAlign.center,
              style: CnText.displayMd.copyWith(color: CnColors.onSurface)),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.workspace_premium,
                      size: 16, color: CnColors.secondary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      earned
                          ? 'Milestone Achieved • Earned'
                          : 'In progress • ${progress.percent}% there',
                      style: CnText.labelSm.copyWith(color: CnColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(b.about,
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 20),
          ImpactCard(
            color: CnColors.surfaceContainerLow,
            radius: CnRadius.lg,
            shadow: const [],
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PROGRESS',
                          style: CnText.labelSm
                              .copyWith(color: CnColors.onSurfaceVariant)),
                      Text('$shown $unit',
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.primary)),
                      Text('Target: $target${progress.isMeals ? '' : ' kg'}',
                          style: CnText.bodyMd.copyWith(
                              color: CnColors.onSurfaceVariant
                                  .withValues(alpha: 0.8))),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('STATUS',
                          style: CnText.labelSm
                              .copyWith(color: CnColors.onSurfaceVariant)),
                      Text(earned ? 'Earned' : 'To go',
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.onSurface)),
                      Text(
                        earned
                            ? (progress.earnedAt == null
                                ? 'Goal reached'
                                : dayLabel(progress.earnedAt!, DateTime.now()))
                            : progress.leftText,
                        style: CnText.bodyMd.copyWith(
                            color: CnColors.primary,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    Text(
                        'Milestone Goal ($target ${progress.isMeals ? 'Meals' : 'kg CO2e'})',
                        style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w600)),
                    Text(
                      earned
                          ? '100% Complete'
                          : '${progress.percent}% Complete',
                      style: CnText.labelSm.copyWith(color: CnColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ImpactProgressBar(
                  fraction: progress.fraction,
                  height: 10,
                  track: CnColors.surfaceContainerHigh,
                  fill: CnColors.secondaryContainer,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          CnButton.filled(
            label: 'Share my impact',
            height: 56,
            trailing: Symbols.north_east,
            shadow: CnShadow.md,
            onPressed: () {
              HapticFeedback.selectionClick();
              Share.share(shareText(impact));
            },
          ),
          const SizedBox(height: 8),
          CnButton.text(
            label: 'Keep exploring badges',
            height: 48,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
