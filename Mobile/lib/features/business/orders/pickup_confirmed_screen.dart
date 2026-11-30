import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/order_helpers.dart' show Json;
import '../../../core/utils/vendor_dashboard.dart' show kigaliTime;
import '../../../core/utils/vendor_order_display.dart';
import '../../../core/utils/vendor_order_view.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';

/// "Today at 5:48 PM", "Yesterday at 5:48 PM", "24 Nov at 5:48 PM".
String handoverLabel(Json order, DateTime now) {
  Json m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  final at = DateTime.tryParse('${m(order['pickupDetails'])['pickedUpAt']}') ??
      DateTime.tryParse('${m(order['statusTimestamps'])['completedAt']}') ??
      now;
  final k = kigaliTime(at), n = kigaliTime(now);
  final h = k.hour % 12 == 0 ? 12 : k.hour % 12;
  final time = '$h:${k.minute.toString().padLeft(2, '0')} ${k.hour < 12 ? 'AM' : 'PM'}';
  final days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(k.year, k.month, k.day)).inDays;
  if (days == 0) return 'Today at $time';
  if (days == 1) return 'Yesterday at $time';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${k.day} ${months[k.month - 1]} at $time';
}

String _kg(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(v < 10 ? 2 : 1).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');

/// Stitch flow 9C: "Pickup Confirmed" after a handover.
class PickupConfirmedScreen extends StatelessWidget {
  const PickupConfirmedScreen({super.key, required this.order, this.code, this.clock = DateTime.now});

  final Json order;
  final String? code;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final now = clock();
    final impact = order['impact'] is Map ? Map<String, dynamic>.from(order['impact'] as Map) : <String, dynamic>{};
    final kg = impact['kg'] as num?, co2 = impact['co2e'] as num?;
    final lines = packLines(order);
    final name = customerFullName(order);
    final number = order.isEmpty ? null : orderNumberOf(order);
    final pickup = code ?? pickupCodeOf(order);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: 'Close confirmation',
                excludeSemantics: true,
                onTap: () => context.go('/business/orders'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.go('/business/orders'),
                  child: const SizedBox(width: 56, height: 56, child: Icon(Symbols.close, size: 26, color: CnColors.primary)),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.xl),
                children: [
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.4, end: 1),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.elasticOut,
                      builder: (context, v, child) => Transform.scale(scale: v, child: child),
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                        child: Container(
                          margin: const EdgeInsets.all(14),
                          decoration: const BoxDecoration(color: CnColors.primaryContainer, shape: BoxShape.circle),
                          child: const Icon(Symbols.verified, size: 40, color: CnColors.onPrimary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                          color: CnColors.secondaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                      child: Text('HANDOVER COMPLETE',
                          style: CnText.labelSm.copyWith(color: CnColors.onSecondaryContainer)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('PICKUP CONFIRMED',
                      textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 8),
                  Text(
                    number == null
                        ? 'The order was handed over to the customer.'
                        : 'Order $number was successfully handed over to ${name == 'Customer' ? 'the customer' : name}.',
                    textAlign: TextAlign.center,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: CnSpace.lg),
                  _Panel(
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
                          child: Text(customerInitials(order), style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.titleSm.copyWith(color: CnColors.primary)),
                              Text(pickup == null ? 'Customer' : 'Customer • $pickup',
                                  style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                              color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                          child: Text('Verified ✓', style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Line(icon: Symbols.schedule, label: 'Handover Time', value: handoverLabel(order, now)),
                        if (lines.isNotEmpty) ...[
                          const Divider(height: 24),
                          _Line(
                            icon: Symbols.bakery_dining,
                            label: 'Surplus Items',
                            value: [for (final l in lines) '${l.quantity}x ${l.title}'].join(', '),
                          ),
                        ],
                        if (order.isNotEmpty) ...[
                          const Divider(height: 24),
                          _Line(
                            icon: Symbols.payments,
                            label: 'Payment Mode',
                            value:
                                '${paymentMethodWord(order)} • ${vendorPaymentWord(order).contains('Paid') ? 'Paid' : vendorPaymentWord(order)}',
                            note: 'Total: ${earningsWord(order)}',
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (kg != null && co2 != null && kg > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(CnSpace.md),
                      decoration: BoxDecoration(
                        color: CnColors.forest,
                        borderRadius: BorderRadius.circular(CnRadius.lg),
                      ),
                      child: Row(
                        children: [
                          const Icon(Symbols.eco, size: 28, color: CnColors.sunnyYellow),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('IMPACT MILESTONE',
                                    style: CnText.labelSm.copyWith(color: CnColors.sunnyYellow)),
                                const SizedBox(height: 2),
                                Text('${_kg(kg)} kg food rescued • ${_kg(co2)} kg CO2e avoided',
                                    style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: CnSpace.lg),
                  CnButton.cta(label: 'Back to Orders', onPressed: () => context.go('/business/orders')),
                  const SizedBox(height: 12),
                  CnButton.outlined(
                    label: 'Scan Another Pickup',
                    leading: Symbols.qr_code_scanner,
                    onPressed: () => context.go('/business/orders/verify'),
                  ),
                  const SizedBox(height: CnSpace.md),
                  Text('CHOPNOW KIGALI • GOOD FOOD, NOT WASTE',
                      textAlign: TextAlign.center,
                      style: CnText.labelSm.copyWith(color: CnColors.outline)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(CnSpace.md),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: child,
      );
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value, this.note});

  final IconData icon;
  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: CnColors.primaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                Text(value, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                if (note != null)
                  Text(note!,
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      );
}
