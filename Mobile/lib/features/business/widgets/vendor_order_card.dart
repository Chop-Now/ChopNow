import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/order_helpers.dart';
import '../../../core/utils/vendor_dashboard.dart'
    show groupedNumber, orderEarnings;
import '../../../core/utils/vendor_order_display.dart';
import '../../../core/utils/vendor_order_view.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';

/// One order on the dashboard or in the order list (Stitch flow 9): number and
/// status, who and when, what they pay, what they ordered, and the next step.
class VendorOrderCard extends StatelessWidget {
  const VendorOrderCard({
    super.key,
    required this.order,
    required this.now,
    required this.onAction,
    required this.onOpen,
    this.showSecondary = true,
    this.acceptOpensDetails = false,
  });

  final Map<String, dynamic> order;
  final DateTime now;
  final void Function(VendorAction action) onAction;
  final VoidCallback onOpen;

  /// Whether to also offer Decline / Cancel under the main button.
  final bool showSecondary;

  /// In the order list a new order's button opens the details ("View and
  /// accept") so the shop sees what it is accepting.
  final bool acceptOpensDetails;

  @override
  Widget build(BuildContext context) {
    final actions = vendorActionsFor(order);
    final primary = actions
        .where((a) => a != VendorAction.decline && a != VendorAction.cancel)
        .toList();
    final secondary = actions
        .where((a) => a == VendorAction.decline || a == VendorAction.cancel)
        .toList();
    final word = vendorStatusWord(order);
    final created = DateTime.tryParse('${order['createdAt']}');
    final isNew = word == 'Pending';

    if (acceptOpensDetails) {
      // The order list (design I13): a compact row, the next step as a link.
      final label = primary.isEmpty
          ? null
          : (isNew ? 'View and accept' : vendorActionLabel(primary.first));
      final cash = vendorPaymentWord(order).toLowerCase().contains('cash');
      return Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(CnRadius.xl),
                border: Border.all(color: CnColors.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        // One line, shrunk to fit: a long number must never break
                        // in the middle and leave two stray characters on line two.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(orderNumberOf(order),
                              maxLines: 1,
                              softWrap: false,
                              style: CnText.headlineMd
                                  .copyWith(color: CnColors.primaryContainer)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: isNew
                              ? CnColors.secondaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                          border: isNew
                              ? null
                              : Border.all(
                                  color: CnColors.hairline, width: 1.5),
                        ),
                        child: Text(isNew ? (cash ? 'Cash' : 'New') : word,
                            style: CnText.labelMd.copyWith(
                                fontWeight: FontWeight.w700,
                                color: CnColors.primaryContainer)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${customerLabel(order)} · ${itemsSummary(order)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.primaryContainer)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${groupedNumber(orderEarnings(order))} RWF',
                          style: CnText.titleSm
                              .copyWith(color: CnColors.primaryContainer)),
                      Text(vendorPaymentWord(order),
                          style: CnText.labelMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                      if (pickupCodeOf(order) != null &&
                          '${order['status']}' == 'ready_for_pickup')
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: CnColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                          child: Text('CODE: ${pickupCodeOf(order)}',
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.primaryContainer,
                                  fontWeight: FontWeight.w700)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                            '${agoLabel(created, now)} · ${fulfillmentLine(order, now)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.labelMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                      ),
                      if (label != null)
                        Semantics(
                          button: true,
                          label: label,
                          excludeSemantics: true,
                          onTap: () =>
                              isNew ? onOpen() : onAction(primary.first),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                isNew ? onOpen() : onAction(primary.first),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(width: 8),
                                  Text(label,
                                      style: CnText.bodySemibold.copyWith(
                                          color: CnColors.primaryContainer)),
                                  const SizedBox(width: 4),
                                  const Icon(Symbols.arrow_forward,
                                      size: 16,
                                      color: CnColors.primaryContainer),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ));
    }

    return Container(
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: CnColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(orderNumberOf(order),
                        style:
                            CnText.titleSm.copyWith(color: CnColors.primary)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isNew
                            ? CnColors.secondaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                        border: isNew
                            ? null
                            : Border.all(color: CnColors.hairline, width: 1.5),
                      ),
                      child: Text(word,
                          style: CnText.labelMd.copyWith(
                              fontWeight: FontWeight.w700,
                              color: CnColors.primaryContainer)),
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'Order details',
                excludeSemantics: true,
                onTap: onOpen,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOpen,
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(Symbols.more_vert,
                        size: 22, color: CnColors.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
          Text('Customer: ${customerLabel(order)} • ${agoLabel(created, now)}',
              style: CnText.labelMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                  isDeliveryOrder(order)
                      ? Symbols.electric_bike
                      : Symbols.storefront,
                  size: 18,
                  color: CnColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(fulfillmentLine(order, now),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
              ),
              if (pickupCodeOf(order) != null &&
                  '${order['status']}' == 'ready_for_pickup')
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: CnColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(CnRadius.full)),
                  child: Text('CODE: ${pickupCodeOf(order)}',
                      style: CnText.labelSm.copyWith(color: CnColors.primary)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${groupedNumber(orderEarnings(order))} RWF',
                  style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(vendorPaymentWord(order),
                    style: CnText.labelSm.copyWith(color: CnColors.secondary)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(itemsSummary(order),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
          if (primary.isNotEmpty) ...[
            const SizedBox(height: 12),
            CnButton.filled(
              label: (acceptOpensDetails && isNew)
                  ? 'View and accept'
                  : vendorActionLabel(primary.first),
              trailing:
                  (acceptOpensDetails && isNew) ? Symbols.arrow_forward : null,
              leading: (acceptOpensDetails && isNew)
                  ? null
                  : switch (primary.first) {
                      VendorAction.accept ||
                      VendorAction.startPreparing =>
                        Symbols.skillet,
                      VendorAction.verifyPickup => Symbols.qr_code_scanner,
                      VendorAction.sendOut => Symbols.local_shipping,
                      _ => Symbols.check_circle,
                    },
              height: 48,
              background: isNew ? CnColors.secondaryContainer : CnColors.forest,
              foreground:
                  isNew ? CnColors.primaryContainer : CnColors.onPrimary,
              shadow: const [],
              onPressed: (acceptOpensDetails && isNew)
                  ? onOpen
                  : () => onAction(primary.first),
            ),
          ],
          if (showSecondary && secondary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: CnButton.text(
                label: vendorActionLabel(secondary.first),
                onPressed: () => onAction(secondary.first),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
