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
import '../../ui/widgets/cn_top_bar.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_sheet.dart';

/// Pieces shared by the Impact screens (Stitch flow 7).

/// The Moringa top bar of the Impact screens: back, the logo with the screen's
/// name as a small caption.
class ImpactTopBar extends StatelessWidget {
  const ImpactTopBar({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return CnTopBar(
      caption: title,
      onBack: () => context.canPop() ? context.pop() : context.go('/impact'),
    );
  }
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
      'food_waste_warrior' => Symbols.local_fire_department,
      'carbon_crusader' => Symbols.trending_up,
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
          const labelRoom = 26.0;
          final area = c.maxHeight - labelRoom;
          return Stack(
            children: [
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
                        latest: i == bars.length - 1,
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
    required this.latest,
    required this.labelled,
  });

  final ImpactBar bar;
  final double areaHeight;
  final double fraction;
  final bool peak;

  /// The newest bar (drawn yellow on the over-time chart).
  final bool latest;
  final bool labelled;

  @override
  Widget build(BuildContext context) {
    final empty = bar.value <= 0;
    final Color color;
    if (empty) {
      color = labelled ? Colors.transparent : CnColors.surfaceContainerHighest;
    } else if (labelled) {
      color = latest ? CnColors.secondaryContainer : CnColors.primaryContainer;
    } else {
      color = peak
          ? CnColors.primary
          : CnColors.primary.withValues(
              alpha: fraction < 0.34 ? 0.3 : (fraction < 0.67 ? 0.45 : 0.6));
    }
    final barHeight = empty
        ? (labelled ? 0.0 : areaHeight * 0.06)
        : (areaHeight * fraction).clamp(areaHeight * 0.08, areaHeight);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          height: areaHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: labelled ? 3 : 2),
              height: barHeight,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(labelled ? 8 : 2)),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 26,
          child: Center(
            child: Text(
              bar.label,
              style: (labelled ? CnText.bodyMd : CnText.labelSm).copyWith(
                color: labelled
                    ? CnColors.primaryContainer
                    : (peak ? CnColors.primary : CnColors.onSurfaceVariant),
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

/// One badge as a card (design F3): a round badge on the left; its name, what
/// it asks for, and either the day it was earned or how far along it is.
class BadgeCard extends StatelessWidget {
  const BadgeCard({super.key, required this.progress, required this.onTap});

  final BadgeProgress progress;
  final VoidCallback onTap;

  /// "1 meal", "20 meals", "50 kg CO2e": what the badge asks for.
  String get _asks {
    final b = progress.badge;
    final t = b.target;
    final n = t == t.roundToDouble() ? t.round().toString() : t.toString();
    if (b.metric == BadgeMetric.co2) return '$n kg CO2e';
    return t == 1 ? '1 meal' : '$n meals';
  }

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
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.xl),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Row(
            children: [
              _BadgeTile(progress: progress),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name,
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primaryContainer)),
                    const SizedBox(height: 2),
                    Text(_asks,
                        style: CnText.bodyLg
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    const SizedBox(height: 10),
                    if (earned)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: CnColors.secondaryContainer,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                        ),
                        child: Text(
                          progress.earnedAt == null
                              ? 'Earned'
                              : 'Earned ${dayLabel(progress.earnedAt!, DateTime.now())}',
                          style: CnText.titleSm
                              .copyWith(color: CnColors.primaryContainer),
                        ),
                      )
                    else ...[
                      ImpactProgressBar(
                        fraction: progress.fraction,
                        height: 12,
                        track: CnColors.surfaceContainerLow,
                        fill: CnColors.primaryContainer,
                      ),
                      const SizedBox(height: 8),
                      Text('${progress.percent}% complete',
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  ],
                ),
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
    final id = progress.badge.id;
    final Color bg;
    final Color fg;
    if (earned) {
      bg = CnColors.secondaryContainer;
      fg = CnColors.primaryContainer;
    } else if (id == 'food_waste_warrior') {
      bg = CnColors.tertiaryContainer;
      fg = Colors.white;
    } else if (id == 'carbon_crusader') {
      bg = CnColors.primaryContainer;
      fg = CnColors.secondaryContainer;
    } else {
      bg = CnColors.surfaceContainerLow;
      fg = CnColors.primaryContainer;
    }
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(badgeIcon(progress.badge), size: 36, fill: 1, color: fg),
    );
  }
}

/// The badge detail sheet (Stitch: "Badge detail").
Future<void> showBadgeSheet(
    BuildContext context, BadgeProgress progress, Impact impact) {
  return showCnSheet<void>(
    context,
    title: progress.badge.name,
    showTitle: false,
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

    TextStyle eyebrow() => CnText.monoCustom(
          size: 11,
          line: 16,
          tracking: 0.2,
          color: CnColors.onSurfaceVariant,
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              color: earned ? CnColors.secondaryContainer : CnColors.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            child: Icon(
              earned ? badgeIcon(b) : Symbols.lock,
              size: 52,
              fill: 1,
              color: CnColors.primaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(b.name.toUpperCase(),
              textAlign: TextAlign.center,
              style: CnText.antonCustom(
                  size: 40, line: 42, color: CnColors.primaryContainer)),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: earned ? CnColors.secondaryContainer : CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.full),
            ),
            child: Text(
              earned ? 'Milestone Achieved • Earned' : 'In progress • ${progress.percent}% there',
              textAlign: TextAlign.center,
              style: CnText.labelMd.copyWith(
                  color: CnColors.primaryContainer, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(b.about,
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: 18),
        Text('PROGRESS', style: eyebrow()),
        const SizedBox(height: 6),
        ImpactProgressBar(
          fraction: progress.fraction,
          height: 12,
          track: CnColors.surfaceContainerLow,
          fill: CnColors.primaryContainer,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text('STATUS', style: eyebrow()),
            const Spacer(),
            Flexible(
              child: Text(
                earned
                    ? (progress.earnedAt == null
                        ? 'Goal reached'
                        : dayLabel(progress.earnedAt!, DateTime.now()))
                    : progress.leftText,
                textAlign: TextAlign.right,
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text('$shown $unit',
                  style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
            ),
            Text(
              'Target: $target${progress.isMeals ? '' : ' kg'}',
              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            earned ? '100% Complete' : '${progress.percent}% Complete',
            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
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
        const SizedBox(height: 10),
        Center(
          child: CnInlineLink(
            label: 'Keep exploring badges',
            style: CnText.bodySemibold.copyWith(
              color: CnColors.primaryContainer,
              decoration: TextDecoration.underline,
            ),
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
