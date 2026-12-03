import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/order_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_sheet.dart';

/// The "Cancel this order?" sheet (Stitch flow 6). Returns true once the order
/// has really been cancelled on the server.
///
/// The server decides whether a cancel is allowed (not once a courier rider is
/// booked) and answers with its own words, which are shown here as they are.
/// The reason is optional: none is chosen for the person, and what they pick is
/// sent with the cancel and kept on the order.
Future<bool> showCancelOrderSheet(BuildContext context, Order order) async {
  final done = await showCnSheet<bool>(
    context,
    title: 'Cancel this order?',
    eyebrow: 'Order action',
    showClose: false,
    builder: (_) => CancelOrderSheet(order: order),
  );
  return done == true;
}

/// Why a customer cancels (Stitch's list). Sent as the cancel reason.
const List<String> kCancelReasons = [
  'Ordered by mistake',
  'Cannot make it to pickup window',
  'Long preparation time',
  'Other reason',
];

class CancelOrderSheet extends ConsumerStatefulWidget {
  const CancelOrderSheet({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<CancelOrderSheet> createState() => _CancelOrderSheetState();
}

class _CancelOrderSheetState extends ConsumerState<CancelOrderSheet> {
  bool _busy = false;
  String? _error;
  String? _reason;

  Future<void> _cancel() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiClient.instance.put(
        AppEndpoints.cancelOrder(widget.order.id),
        data: {if (_reason != null) 'reason': _reason},
      );
      HapticFeedback.mediumImpact();
      ref.invalidate(orderDetailProvider(widget.order.id));
      ref.invalidate(ordersProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ApiException.fromDioError(e).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final refunds = order.paidByMobileMoney;
    final count = order.itemCount;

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
        Text.rich(
          TextSpan(
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            children: [
              const TextSpan(text: 'Are you sure you want to cancel '),
              TextSpan(
                text: 'Order ${order.reference}',
                style: CnText.bodySemibold.copyWith(color: CnColors.primaryContainer),
              ),
              const TextSpan(text: ' from '),
              TextSpan(
                text: order.shopName,
                style: CnText.bodySemibold.copyWith(color: CnColors.primaryContainer),
              ),
              const TextSpan(text: '?'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.base),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.shopName,
                  style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
              const SizedBox(height: 2),
              Text(order.itemsSummary,
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            ],
          ),
        ),
        if (refunds) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.account_balance_wallet,
                    size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer),
                      children: [
                        const TextSpan(
                            text:
                                'You have paid for this order. It will be refunded to your original payment method ('),
                        TextSpan(
                          text: 'Mobile Money',
                          style: CnText.bodyMd.copyWith(
                              color: CnColors.primaryContainer,
                              fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(text: ') as the payment provider allows.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Text('ITEMS TO RESTORE', style: eyebrow()),
            Text('$count Surplus ${count == 1 ? 'Item' : 'Items'}',
                style: CnText.labelMd.copyWith(color: CnColors.primaryContainer)),
          ],
        ),
        const SizedBox(height: 6),
        Text(order.itemsSummary,
            style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(refunds ? 'You paid:' : 'Order total:',
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            ),
            Text(rwf(order.total),
                style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
          ],
        ),
        const SizedBox(height: 16),
        Text('REASON (OPTIONAL)', style: eyebrow()),
        const SizedBox(height: 8),
        for (final r in kCancelReasons) ...[
          CnOptionTile(
            label: r,
            selected: _reason == r,
            onTap: _busy ? null : () => setState(() => _reason = _reason == r ? null : r),
          ),
          const SizedBox(height: 8),
        ],
        if (_error != null) ...[
          const SizedBox(height: 4),
          CnBanner.error(_error!),
        ],
        const SizedBox(height: 14),
        CnButton.outlined(
          label: 'Cancel order',
          loading: _busy,
          onPressed: _busy ? null : _cancel,
        ),
        const SizedBox(height: 10),
        CnButton.dark(
          label: 'Keep order',
          trailing: null,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}

