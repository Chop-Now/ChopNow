import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/impact_model.dart';
import '../../core/providers/impact_provider.dart';
import '../../core/utils/impact_series.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'impact_kit.dart';

/// How We Calculate Impact (Stitch flow 7). The explanation is fixed text that
/// matches what the server does; the factor table is the server's own
/// (`GET /analytics/impact/methodology`), so it can never drift from the
/// figures people see. Stitch's table used categories and numbers the app does
/// not have; they were not used.
class ImpactMethodScreen extends ConsumerWidget {
  const ImpactMethodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final method = ref.watch(impactMethodProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const ImpactTopBar(title: 'How it works'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
              children: [
                Text('METHODOLOGY & DATA',
                    style: CnText.monoCustom(
                        size: 11,
                        line: 16,
                        tracking: 0.2,
                        color: CnColors.tertiaryContainer)),
                const SizedBox(height: 8),
                Semantics(
                  header: true,
                  child: Text('HOW WE CALCULATE IMPACT',
                      style: CnText.antonCustom(
                          size: 44,
                          line: 46,
                          color: CnColors.primaryContainer)),
                ),
                const SizedBox(height: 10),
                Text(
                  'Transparent, itemized estimates of rescued food, avoided emissions, and conserved water across Kigali.',
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                const _Step(
                  title: '1. Meals Rescued',
                  body:
                      'Calculated as the number of items in a completed order. If an order is refunded, it is automatically deducted and no longer counts toward your impact totals.',
                ),
                const SizedBox(height: 16),
                const _Step(
                  title: '2. Food Rescued (kg)',
                  body:
                      'Quantity times item weight: taken from the unit the shop sells by, a weight written in the listing title, or a typical weight for that category.',
                ),
                const SizedBox(height: 16),
                const _Step(
                  title: '3. CO2e & Water Saved',
                  body:
                      'Kilograms rescued times a per-kilogram footprint for the food’s category. Emissions cover production up to the shop; methane avoided from landfill is not counted, so the figures lean low on purpose.',
                ),
                const SizedBox(height: 16),
                method.when(
                  loading: () => const _Panel(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child:
                            CircularProgressIndicator(color: CnColors.primary),
                      ),
                    ),
                  ),
                  error: (_, __) => _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('FACTORS BY CATEGORY',
                            style: CnText.antonCustom(
                                size: 28,
                                line: 30,
                                color: CnColors.primaryContainer)),
                        const SizedBox(height: 8),
                        Text('We could not load the factor table right now.',
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                        const SizedBox(height: 12),
                        CnButton.outlined(
                          label: 'Try again',
                          height: 48,
                          onPressed: () => ref.invalidate(impactMethodProvider),
                        ),
                      ],
                    ),
                  ),
                  data: (m) => _Factors(method: m),
                ),
                const SizedBox(height: 16),
                ImpactCard(
                  color: CnColors.surfaceContainerLow,
                  shadow: const [],
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Symbols.help,
                          size: 26, color: CnColors.primaryContainer),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                style: CnText.bodyMd
                                    .copyWith(color: CnColors.onSurfaceVariant),
                                children: [
                                  TextSpan(
                                    text: 'Note: ',
                                    style: CnText.bodySemibold
                                        .copyWith(color: CnColors.onSurface),
                                  ),
                                  const TextSpan(
                                    text:
                                        'All figures are estimates worked out from the shops’ listings and published life-cycle factors. Real values vary by producer.',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text.rich(
                              TextSpan(
                                style: CnText.bodyMd
                                    .copyWith(color: CnColors.onSurfaceVariant),
                                children: [
                                  TextSpan(
                                    text: 'Refunds: ',
                                    style: CnText.bodySemibold
                                        .copyWith(color: CnColors.onSurface),
                                  ),
                                  const TextSpan(
                                    text:
                                        'An order that is refunded no longer counts towards your impact.',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                CnButton.dark(
                  label: 'Got it, back to My Impact',
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/impact'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.toUpperCase(),
                style: CnText.antonCustom(
                    size: 28, line: 30, color: CnColors.primaryContainer)),
            const SizedBox(height: 6),
            Text(body,
                style:
                    CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant)),
          ],
        ),
      );
}

/// White card with the sand hairline.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.hairline),
        ),
        child: child,
      );
}

class _Factors extends StatelessWidget {
  const _Factors({required this.method});

  final ImpactMethod method;

  String _w(double kg) => '${kg.toStringAsFixed(2)} kg';
  String _co2(double v) => '${v.toStringAsFixed(1)} kg';
  String _water(double v) => '${thousands(v)} L';

  @override
  Widget build(BuildContext context) {
    final cats = method.categories;
    final anyEstimate = cats.any((c) => !c.published);
    TextStyle head = CnText.labelSm.copyWith(color: CnColors.onSurface);
    Widget cell(String t,
            {TextStyle? style, TextAlign align = TextAlign.left}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Text(t, textAlign: align, style: style),
        );

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('FACTORS BY CATEGORY',
                    style: CnText.antonCustom(
                        size: 28, line: 30, color: CnColors.primaryContainer)),
              ),
              Text('${cats.length} CATEGORIES',
                  style: CnText.labelSm
                      .copyWith(color: CnColors.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Typical item weights and the footprint figures the app applies to the food people rescue:',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(3.0),
              1: FlexColumnWidth(1.7),
              2: FlexColumnWidth(1.6),
              3: FlexColumnWidth(1.7),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                children: [
                  cell('Category', style: head),
                  cell('Item', style: head, align: TextAlign.right),
                  cell('CO2e/kg', style: head, align: TextAlign.right),
                  cell('Water/kg', style: head, align: TextAlign.right),
                ],
              ),
              for (final c in cats)
                TableRow(
                  children: [
                    cell(
                      c.published ? c.label : '${c.label} *',
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.primary, fontSize: 13),
                    ),
                    cell(_w(c.weightKg),
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurface, fontSize: 13),
                        align: TextAlign.right),
                    cell(_co2(c.co2ePerKg),
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurface, fontSize: 13),
                        align: TextAlign.right),
                    cell(_water(c.waterPerKg),
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.secondary, fontSize: 13),
                        align: TextAlign.right),
                  ],
                ),
            ],
          ),
          if (anyEstimate) ...[
            const SizedBox(height: 8),
            Text(
              '* Our own estimate: that kind of food is not in the published datasets.',
              style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w500),
            ),
          ],
          if (method.sources.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Sources',
                style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
            const SizedBox(height: 4),
            for (final s in method.sources)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text.rich(
                  TextSpan(
                    style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500),
                    children: [
                      TextSpan(text: s.name),
                      if (s.use.isNotEmpty) TextSpan(text: ' - ${s.use}'),
                    ],
                  ),
                ),
              ),
          ],
          if (method.version.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Factors version ${method.version}',
                style: CnText.labelSm.copyWith(
                    color: CnColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500)),
          ],
        ],
      ),
    );
  }
}
