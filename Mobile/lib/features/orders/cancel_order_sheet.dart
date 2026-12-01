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

/// The "Cancel this order?" sheet (Stitch flow 6). Returns true once the order
/// has really been cancelled on the server.
///
/// The server decides whether a cancel is allowed (not once a courier rider is
/// booked) and answers with its own words, which are shown here as they are.
/// The reason is optional: none is chosen for the person, and what they pick is
/// sent with the cancel and kept on the order.
Future<bool> showCancelOrderSheet(BuildContext context, Order order) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: CnColors.surfaceContainerLowest,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: CnColors.primary.withValues(alpha: 0.7),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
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

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        CnSpace.margin,
        12,
        CnSpace.margin,
        24 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 6,
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: CnColors.tertiaryContainer,
                  shape: BoxShape.circle,
                  boxShadow: CnShadow.sm,
                ),
                child: const Icon(Symbols.warning,
                    size: 24, fill: 1, color: Colors.white),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ORDER ACTION',
                      style: CnText.labelSm.copyWith(
                        color: CnColors.tertiaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'CANCEL THIS ORDER?',
                      style: CnText.displayMd.copyWith(color: CnColors.primary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
              children: [
                const TextSpan(text: 'Are you sure you want to cancel '),
                TextSpan(
                  text: 'Order ${order.reference}',
                  style: CnText.bodySemibold.copyWith(color: CnColors.primary),
                ),
                const TextSpan(text: ' from '),
                TextSpan(
                  text: order.shopName,
                  style: CnText.bodySemibold.copyWith(color: CnColors.primary),
                ),
                const TextSpan(text: '?'),
              ],
            ),
          ),
          if (refunds) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: CnColors.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Symbols.payments,
                        size: 14, color: CnColors.onSecondaryContainer),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: CnText.labelMd
                            .copyWith(color: CnColors.onSurfaceVariant),
                        children: [
                          const TextSpan(
                              text:
                                  'You have paid for this order. It will be refunded to your original payment method ('),
                          TextSpan(
                            text: 'Mobile Money',
                            style: CnText.labelMd.copyWith(
                                color: CnColors.onSurface,
                                fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(
                              text: ') as the payment provider allows.'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text('ITEMS TO RESTORE',
                        style: CnText.labelSm
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: CnColors.primaryFixed,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(
                        '$count Surplus ${count == 1 ? 'Item' : 'Items'}',
                        style: CnText.labelSm
                            .copyWith(color: CnColors.primaryContainer),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(order.itemsSummary,
                    style: CnText.bodySemibold
                        .copyWith(color: CnColors.onSurface)),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(refunds ? 'You paid:' : 'Order total:',
                        style: CnText.labelMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    Text(rwf(order.total),
                        style: CnText.priceDisplay
                            .copyWith(color: CnColors.primary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Reason for cancellation',
              style: CnText.titleSm.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          for (final r in kCancelReasons) ...[
            _ReasonRow(
              label: r,
              selected: _reason == r,
              onTap: _busy
                  ? null
                  : () => setState(() => _reason = _reason == r ? null : r),
            ),
            const SizedBox(height: 8),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            CnBanner.error(_error!),
          ],
          const SizedBox(height: 24),
          CnButton.filled(
            label: 'Cancel order',
            height: 56,
            background: CnColors.tertiaryContainer,
            foreground: Colors.white,
            leading: Symbols.close,
            shadow: CnShadow.md,
            loading: _busy,
            onPressed: _busy ? null : _cancel,
          ),
          const SizedBox(height: 12),
          CnButton.filled(
            label: 'Keep order',
            height: 56,
            background: CnColors.surfaceContainer,
            foreground: CnColors.primary,
            shadow: const [],
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? CnColors.surfaceContainerHigh
                  : CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: (selected ? CnText.bodySemibold : CnText.bodyMd)
                        .copyWith(color: CnColors.onSurface),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: selected
                        ? CnColors.primary
                        : CnColors.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: selected
                      ? Center(
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: CnColors.surfaceContainerLowest,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      );
}
