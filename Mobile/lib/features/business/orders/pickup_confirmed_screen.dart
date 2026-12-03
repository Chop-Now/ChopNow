import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/order_helpers.dart' show Json;
import '../../../core/utils/vendor_dashboard.dart' show kigaliTime;
import '../../../core/utils/vendor_order_display.dart';
import '../../../core/utils/vendor_order_view.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_logo.dart';

/// "Today at 5:48 PM", "Yesterday at 5:48 PM", "24 Nov at 5:48 PM".
String handoverLabel(Json order, DateTime now) {
  Json m(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  final at = DateTime.tryParse('${m(order['pickupDetails'])['pickedUpAt']}') ??
      DateTime.tryParse('${m(order['statusTimestamps'])['completedAt']}') ??
      now;
  final k = kigaliTime(at), n = kigaliTime(now);
  final h = k.hour % 12 == 0 ? 12 : k.hour % 12;
  final time =
      '$h:${k.minute.toString().padLeft(2, '0')} ${k.hour < 12 ? 'AM' : 'PM'}';
  final days = DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(k.year, k.month, k.day))
      .inDays;
  if (days == 0) return 'Today at $time';
  if (days == 1) return 'Yesterday at $time';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${k.day} ${months[k.month - 1]} at $time';
}

String _kg(num v) => v == v.roundToDouble()
    ? '${v.round()}'
    : v
        .toStringAsFixed(v < 10 ? 2 : 1)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');

/// Design I16: "Pickup confirmed" after a handover.
class PickupConfirmedScreen extends StatelessWidget {
  const PickupConfirmedScreen(
      {super.key, required this.order, this.code, this.clock = DateTime.now});

  final Json order;
  final String? code;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final now = clock();
    final impact = order['impact'] is Map
        ? Map<String, dynamic>.from(order['impact'] as Map)
        : <String, dynamic>{};
    final kg = impact['kg'] as num?, co2 = impact['co2e'] as num?;
    final lines = packLines(order);
    final name = customerFullName(order);
    final number = order.isEmpty ? null : orderNumberOf(order);
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: CnHeaderPanel.overlay(CnHeaderTone.yellow),
        child: Column(
          children: [
            ColoredBox(
              color: CnColors.secondaryContainer,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      22, top + (top > 0 ? 12 : 24), 22, 26),
                  child: Column(
                    children: [
                      const CnLogoLockup(
                        fontSize: 23,
                        markColor: CnColors.primaryContainer,
                        textColor: CnColors.primaryContainer,
                      ),
                      const SizedBox(height: 22),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.4, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.elasticOut,
                        builder: (context, v, child) =>
                            Transform.scale(scale: v, child: child),
                        child: Container(
                          width: 86,
                          height: 86,
                          decoration: const BoxDecoration(
                              color: CnColors.primaryContainer,
                              shape: BoxShape.circle),
                          child: const Icon(Symbols.check,
                              size: 44,
                              color: CnColors.secondaryContainer,
                              weight: 700),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text('HANDOVER COMPLETE',
                          style: CnText.monoCustom(
                              size: 11,
                              line: 16,
                              tracking: 0.24,
                              color: CnColors.primaryContainer)),
                      const SizedBox(height: 6),
                      Semantics(
                        header: true,
                        child: Text('PICKUP\nCONFIRMED.',
                            textAlign: TextAlign.center,
                            style: CnText.antonCustom(
                                size: 50,
                                line: 48,
                                color: CnColors.primaryContainer)),
                      ),
                      const SizedBox(height: 10),
                      Text('The order was handed over to the customer.',
                          textAlign: TextAlign.center,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.primaryContainer)),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.md),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(CnRadius.lg),
                        border: Border.all(color: CnColors.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          if (number != null)
                            _Line(label: 'Order', value: number),
                          _Line(label: 'Customer', value: '$name · Verified'),
                          _Line(
                              label: 'Handover Time',
                              value: handoverLabel(order, now)),
                          if (lines.isNotEmpty)
                            _Line(
                              label: 'Surplus Items',
                              value: [
                                for (final l in lines)
                                  '${l.quantity}x ${l.title}'
                              ].join(', '),
                            ),
                          if (order.isNotEmpty)
                            _Line(
                                label: 'Payment Mode',
                                value: paymentMethodWord(order)),
                        ],
                      ),
                    ),
                    if (kg != null && co2 != null && kg > 0) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CnColors.primaryContainer,
                          borderRadius: BorderRadius.circular(CnRadius.xl),
                        ),
                        child: Row(
                          children: [
                            const Icon(Symbols.eco,
                                size: 28, color: CnColors.sunnyYellow),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('IMPACT MILESTONE',
                                      style: CnText.monoCustom(
                                          size: 10,
                                          line: 14,
                                          tracking: 0.2,
                                          color: CnColors.sunnyYellow)),
                                  const SizedBox(height: 2),
                                  Text(
                                      '${_kg(kg)} kg food and ${_kg(co2)} kg CO2e saved',
                                      style: CnText.bodySemibold.copyWith(
                                          color: CnColors.inverseOnSurface)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin, 0, CnSpace.margin, CnSpace.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CnButton.dark(
                        label: 'Back to Orders',
                        onPressed: () => context.go('/business/orders')),
                    const SizedBox(height: 10),
                    CnButton.filled(
                      label: 'Scan Another Pickup',
                      background: CnColors.surfaceContainerLow,
                      foreground: CnColors.primary,
                      border: CnColors.outlineVariant,
                      shadow: const [],
                      onPressed: () => context.go('/business/orders/verify'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
                flex: 4,
                child: Text(label,
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant))),
            const SizedBox(width: 12),
            Flexible(
              flex: 6,
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: CnText.bodyMd.copyWith(color: CnColors.primary)),
            ),
          ],
        ),
      );
}
