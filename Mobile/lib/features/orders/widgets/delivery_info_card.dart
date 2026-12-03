import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../ui/cn_tokens.dart';
import '../../../core/utils/app_links.dart';
import '../../../core/utils/order_helpers.dart';

/// "tel:" link for a phone written with spaces, e.g. "+250 781 727 394".
String telUri(String phone) => 'tel:${phone.replaceAll(RegExp(r'\s+'), '')}';

/// Where a delivery is going, who to call, and - once a courier rider is
/// booked - the booking reference and the delivery help line.
///
/// Shown to the customer on their order and to the shop on theirs
/// ([forVendor]). The money is never shown here: a shop is not told what the
/// delivery cost (the server hides it), and a customer is not told what the
/// courier charged ChopNow.
class DeliveryInfoCard extends ConsumerWidget {
  final Map<String, dynamic> order;
  final bool forVendor;
  const DeliveryInfoCard(
      {super.key, required this.order, this.forVendor = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDeliveryOrder(order)) return const SizedBox.shrink();

    final helpLine = ref.watch(platformSettingsProvider).maybeWhen(
          data: (s) => s.courierHelpPhone,
          orElse: () => defaultCourierHelpPhone,
        );
    final status = order['status']?.toString() ?? '';
    final reference = courierReference(order);
    final address = deliveryAddressText(order);
    final recipient = recipientOf(order);
    final shopPhone = forVendor ? null : businessPhone(order);
    final estimate = courierEstimate(order);
    final finished = status == 'completed' || status == 'cancelled';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Delivery',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: CnColors.onSurface)),
          const SizedBox(height: 10),
          const Divider(height: 1, color: CnColors.outlineVariant),
          const SizedBox(height: 10),
          if (address.isNotEmpty)
            _Row(icon: Icons.location_on_outlined, text: address),
          if (!finished &&
              (estimate.distanceKm != null || estimate.estMinutes != null))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _Row(
                icon: Icons.route_outlined,
                text: [
                  if (estimate.distanceKm != null)
                    'About ${estimate.distanceKm!.toStringAsFixed(1)} km',
                  if (estimate.estMinutes != null)
                    'around ${estimate.estMinutes} min',
                ].join(' · '),
              ),
            ),
          // The shop needs to know who receives it and be able to ring them.
          if (forVendor && recipient.phone != null) ...[
            const SizedBox(height: 10),
            _CallRow(
              label: 'Who receives it',
              detail: recipient.name ?? 'Customer',
              phone: recipient.phone!,
              buttonLabel: 'Call',
            ),
          ],
          if (reference != null && !finished) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CnColors.primaryFixed,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('A courier rider has been booked.',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CnColors.onSurface)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Text('Delivery reference: ',
                          style: TextStyle(
                              fontSize: 12.5,
                              color: CnColors.onSurfaceVariant)),
                      Flexible(
                        child: SelectableText(reference,
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: CnColors.onSurface)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _CallRow(
                    label: 'Delivery help',
                    detail: '$helpLine (quote the reference)',
                    phone: helpLine,
                    buttonLabel: 'Call',
                  ),
                  if (forVendor) ...[
                    const SizedBox(height: 8),
                    const Text(
                        'ChopNow marks this order delivered once the rider has handed the food over.',
                        style: TextStyle(
                            fontSize: 12, color: CnColors.onSurfaceVariant)),
                  ] else ...[
                    const SizedBox(height: 8),
                    const Text(
                        'Because a rider is booked, this order can no longer be cancelled. If something is wrong, call the delivery help line.',
                        style: TextStyle(
                            fontSize: 12, color: CnColors.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
          ],
          // A late or confusing delivery is one tap from a call to the shop.
          if (shopPhone != null) ...[
            const SizedBox(height: 12),
            _CallRow(
              label: (order['business'] is Map &&
                      (order['business']['name']?.toString() ?? '').isNotEmpty)
                  ? order['business']['name'].toString()
                  : 'The shop',
              detail: shopPhone,
              phone: shopPhone,
              buttonLabel: 'Call shop',
            ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Row({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: CnColors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 13, color: CnColors.onSurface, height: 1.3)),
          ),
        ],
      );
}

class _CallRow extends StatelessWidget {
  final String label;
  final String detail;
  final String phone;
  final String buttonLabel;
  const _CallRow({
    required this.label,
    required this.detail,
    required this.phone,
    required this.buttonLabel,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: CnColors.onSurface)),
                const SizedBox(height: 2),
                Text(detail,
                    style: const TextStyle(
                        fontSize: 12.5, color: CnColors.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              AppLinks.open(telUri(phone));
            },
            icon: const Icon(Icons.phone_outlined, size: 16),
            label: Text(buttonLabel),
            style: OutlinedButton.styleFrom(
              foregroundColor: CnColors.primaryContainer,
              side: const BorderSide(color: CnColors.primaryContainer),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              textStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              minimumSize: const Size(0, 36),
            ),
          ),
        ],
      );
}
