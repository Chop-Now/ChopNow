import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/listing_display.dart' show formatRwf;
import '../../core/utils/order_display.dart';
import '../../core/utils/order_helpers.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../payment/mobile_money_screens.dart';
import '../payment/payment_session.dart';
import 'cancel_order_sheet.dart';
import 'widgets/delivery_info_card.dart' show telUri;
import 'widgets/order_kit.dart';

/// One order in full (Stitch flow 6: "Order details - pickup"): where it is,
/// the pickup pass, the shop, the items and the receipt. A delivery order
/// shows its address and courier details instead of the pickup pass.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen(
      {super.key, required this.orderId, this.clock = DateTime.now});

  final String orderId;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderDetailProvider(orderId));
    return OrderBackToList(
        child: Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          OrderTopBar(
            orderId: orderId,
            caption: async.valueOrNull == null
                ? 'Order'
                : 'Order ${async.valueOrNull!.reference}',
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: CnColors.primary),
              ),
              error: (e, _) => _LoadError(
                message: ApiException.fromDioError(e).message,
                onRetry: () => ref.invalidate(orderDetailProvider(orderId)),
              ),
              data: (order) => RefreshIndicator(
                color: CnColors.primary,
                onRefresh: () async {
                  ref.invalidate(orderDetailProvider(orderId));
                  await ref.read(orderDetailProvider(orderId).future);
                },
                child: OrderDetailView(order: order, now: clock()),
              ),
            ),
          ),
        ],
      ),
    ));
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 48),
          const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
          const SizedBox(height: 12),
          Text('We could not load this order',
              textAlign: TextAlign.center,
              style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          CnButton.cta(label: 'Try again', onPressed: onRetry),
        ],
      );
}

/// The body of the order screen, for an order that is already loaded.
class OrderDetailView extends ConsumerWidget {
  const OrderDetailView({super.key, required this.order, required this.now});

  final Order order;
  final DateTime now;

  Map<String, dynamic> get _pricing {
    final p = order.raw['pricing'];
    return p is Map ? Map<String, dynamic>.from(p) : const {};
  }

  num? _money(String key) {
    final v = _pricing[key];
    return v is num ? v : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews =
        ref.watch(myReviewsProvider).valueOrNull ?? const <String, int>{};
    final myRating = reviews[order.id];
    final shopReply = ref.watch(myReviewRepliesProvider).valueOrNull?[order.id];
    final cancelled = order.isCancelled;
    final delivery = order.isDelivery;
    final code = order.pickupCode;
    final showPass = !delivery &&
        code != null &&
        !cancelled &&
        !order.isCompleted &&
        !order.awaitingPayment;
    final window = (delivery ||
            order.listingIdsKey.isEmpty ||
            order.isCompleted ||
            cancelled)
        ? null
        : ref.watch(orderPickupWindowProvider(order.listingIdsKey)).valueOrNull;
    final windowText = windowLabel(window);
    final co2 = order.co2eKg;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
      children: [
        // ── Where the order is ──
        if (cancelled)
          _CancelledCard(order: order)
        else
          _ProgressCard(order: order),
        const SizedBox(height: 14),

        // ── Pickup pass or delivery details ──
        if (showPass) ...[
          PickupPassCard(order: order, code: code),
          const SizedBox(height: 14),
        ],
        if (delivery && !cancelled) ...[
          _DeliveryCard(order: order),
          const SizedBox(height: 14),
        ],

        // ── The shop ──
        OrderShopCard(order: order, windowText: windowText, delivery: delivery),
        const SizedBox(height: 14),

        // ── Items ──
        _ItemsSection(order: order),
        const SizedBox(height: 14),

        // ── Receipt ──
        _Receipt(
          order: order,
          subtotal: _money('subtotal'),
          deliveryFee: _money('deliveryFee'),
          tax: _money('tax'),
        ),

        if (co2 != null) ...[
          const SizedBox(height: 14),
          _ImpactBanner(kg: co2),
        ],

        // ── What to do next ──
        const SizedBox(height: 18),
        if (order.awaitingPayment) ...[
          _CompletePaymentButton(order: order),
          const SizedBox(height: 12),
        ],
        if (delivery && order.isActive && !order.awaitingPayment) ...[
          CnButton.dark(
            label: 'Track order',
            onPressed: () => context.push('/orders/${order.id}/tracking'),
          ),
          const SizedBox(height: 12),
        ],
        if (order.isCompleted) ...[
          if (myRating == null)
            CnButton.filled(
              label: 'Rate this order',
              background: CnColors.surfaceContainerLow,
              foreground: CnColors.primaryContainer,
              border: CnColors.hairline,
              shadow: const [],
              leading: Symbols.star,
              onPressed: () => context.push('/orders/${order.id}/review'),
            )
          else
            _RatedNote(stars: myRating, reply: shopReply),
          const SizedBox(height: 12),
        ],
        if (order.canBeCancelled) ...[
          Center(
            child: CnInlineLink(
              label: 'Cancel order',
              style: CnText.bodySemibold.copyWith(
                color: CnColors.tertiaryContainer,
                decoration: TextDecoration.underline,
              ),
              onTap: () async {
                final done = await showCancelOrderSheet(context, order);
                if (done && context.mounted) {
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.hideCurrentSnackBar();
                  messenger.showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: CnColors.forest,
                      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(CnRadius.base),
                      ),
                      content: Text(
                        order.paidByMobileMoney
                            ? 'Order cancelled. Your payment will be refunded.'
                            : 'Order cancelled.',
                        style: CnText.labelLg.copyWith(color: CnColors.cream),
                      ),
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 8),
        ] else if (order.isCourierBooked && order.isActive) ...[
          Text(
            'A rider has been booked, so this order can no longer be cancelled. If something is wrong, call the delivery help line.',
            textAlign: TextAlign.center,
            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
        ],
        Center(
          child: CnInlineLink(
            label: 'Need help with this order?',
            style: CnText.bodySemibold.copyWith(
              color: CnColors.primaryContainer,
              decoration: TextDecoration.underline,
            ),
            onTap: () => showOrderHelp(context, orderId: order.id),
          ),
        ),
      ],
    );
  }
}

/// White card with the sand hairline used all over the order screens.
class OrderPanel extends StatelessWidget {
  const OrderPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.hairline),
        ),
        child: child,
      );
}

TextStyle get _eyebrowStyle => CnText.monoCustom(
      size: 11,
      line: 16,
      tracking: 0.2,
      color: CnColors.onSurfaceVariant,
    );

// ── Pieces ───────────────────────────────────────────────────────────────────

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final message = order.statusMessage;
    return OrderPanel(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrderStepper(
              steps: order.steps, delivery: order.isDelivery, compact: true),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(message,
                  textAlign: TextAlign.center,
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            ),
          ],
        ],
      ),
    );
  }
}

class _CancelledCard extends StatelessWidget {
  const _CancelledCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final refund = order.refundLabel;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: CnColors.errorContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(CnRadius.xl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Symbols.cancel,
              size: 24, fill: 1, color: CnColors.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('This order was cancelled.',
                    style: CnText.bodySemibold
                        .copyWith(color: CnColors.onErrorContainer)),
                if (refund != null) ...[
                  const SizedBox(height: 4),
                  Text(refund,
                      style: CnText.labelMd
                          .copyWith(color: CnColors.onErrorContainer)),
                ] else if (order.paidByMobileMoney) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Your payment will be refunded as the payment provider allows. If it has not arrived, contact support.',
                    style: CnText.labelMd
                        .copyWith(color: CnColors.onErrorContainer),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The code and QR a shop checks at the counter (design E2): the code and a
/// "Copy code" pill on the left, the QR on the right, on Moringa.
class PickupPassCard extends StatefulWidget {
  const PickupPassCard({super.key, required this.order, required this.code});

  final Order order;
  final String code;

  @override
  State<PickupPassCard> createState() => _PickupPassCardState();
}

class _PickupPassCardState extends State<PickupPassCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final address = order.shopAddress;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 22, 18, 20),
      decoration: BoxDecoration(
        color: CnColors.primaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PICKUP CODE',
                        style: CnText.monoCustom(
                            size: 11,
                            line: 16,
                            tracking: 0.2,
                            color: CnColors.secondaryContainer)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.code,
                        maxLines: 1,
                        style: CnText.antonCustom(
                          size: 54,
                          line: 58,
                          color: CnColors.inverseOnSurface,
                        ).copyWith(letterSpacing: 3),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        button: true,
                        label: 'Copy pickup code ${widget.code}',
                        excludeSemantics: true,
                        onTap: _copy,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _copy,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: CnColors.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text(
                              _copied ? 'Code copied!' : 'Copy code',
                              style: CnText.titleSm
                                  .copyWith(color: CnColors.primaryContainer),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 122,
                height: 122,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(CnRadius.lg),
                ),
                child: Semantics(
                  label: 'QR code for pickup code ${widget.code}',
                  child: QrImageView(
                    data: widget.code,
                    size: 102,
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: CnColors.primaryContainer,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: CnColors.primaryContainer,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              style: CnText.bodyMd.copyWith(color: CnColors.inverseOnSurface),
              children: [
                TextSpan(
                    text:
                        'Show this QR code or 6-character code at the ${order.shopName} counter to collect your order.'),
                if (address != null) ...[
                  const TextSpan(text: '\n'),
                  TextSpan(
                    text: address,
                    style: CnText.bodySemibold.copyWith(color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A delivery's address, note, courier reference and help line.
class _DeliveryCard extends ConsumerWidget {
  const _DeliveryCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = deliveryAddressText(order.raw);
    final note = order.deliveryNote;
    final eta = order.estimatedDelivery;
    final reference = courierReference(order.raw);
    final estimate = courierEstimate(order.raw);
    final finished = order.isCompleted || order.isCancelled;
    final helpLine = ref.watch(platformSettingsProvider).maybeWhen(
          data: (s) => s.courierHelpPhone,
          orElse: () => defaultCourierHelpPhone,
        );

    return OrderPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('DELIVERY', style: _eyebrowStyle),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('DELIVERY ADDRESS', style: _eyebrowStyle),
            const SizedBox(height: 2),
            Text(address,
                style:
                    CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
          ],
          if (note != null) ...[
            const SizedBox(height: 8),
            Text('Note: $note',
                style:
                    CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          ],
          if (!finished && (eta != null || estimate.estMinutes != null)) ...[
            const SizedBox(height: 8),
            Text(
              eta != null
                  ? 'Expected around ${clockLabel(eta)}'
                  : 'About ${estimate.estMinutes} min once it is sent out',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
          ],
          if (reference != null && !finished) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: CnColors.hairline),
            const SizedBox(height: 14),
            Text('A courier rider has been booked.',
                style: CnText.headlineMd
                    .copyWith(color: CnColors.primaryContainer)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text('Delivery reference',
                      style: CnText.bodyLg
                          .copyWith(color: CnColors.onSurfaceVariant)),
                ),
                Text(reference,
                    style: CnText.bodyLg
                        .copyWith(color: CnColors.primaryContainer)),
              ],
            ),
            const SizedBox(height: 10),
            CnInlineLink(
              label: 'Call delivery help',
              style: CnText.bodySemibold.copyWith(
                color: CnColors.primaryContainer,
                decoration: TextDecoration.underline,
              ),
              onTap: () => AppLinks.open(telUri(helpLine)),
            ),
          ],
        ],
      ),
    );
  }
}

class OrderShopCard extends StatelessWidget {
  const OrderShopCard({
    super.key,
    required this.order,
    required this.windowText,
    required this.delivery,
  });

  final Order order;
  final String? windowText;
  final bool delivery;

  Future<void> _directions() async {
    final p = order.shopPoint;
    final a = order.shopAddress;
    await AppLinks.openDirections(
      lat: p?.lat,
      lng: p?.lng,
      label: a == null ? null : '${order.shopName}, $a',
    );
  }

  @override
  Widget build(BuildContext context) {
    final address = order.shopAddress;
    final phone = businessPhone(order.raw);
    final canDirect = !delivery &&
        !order.isCancelled &&
        (order.shopPoint != null || address != null);
    final canCall = phone != null && !order.isCompleted && !order.isCancelled;
    return OrderPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(order.shopName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  CnText.headlineMd.copyWith(color: CnColors.primaryContainer)),
          if (address != null) ...[
            const SizedBox(height: 4),
            Text(address,
                style:
                    CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant)),
          ],
          if (windowText != null) ...[
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                children: [
                  const TextSpan(text: 'Pickup window: '),
                  TextSpan(
                    text: windowText,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
          if (canDirect || canCall) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (canDirect)
                  Expanded(
                    child: CnButton.dark(
                      label: 'Get directions',
                      trailing: null,
                      onPressed: _directions,
                    ),
                  ),
                if (canDirect && canCall) const SizedBox(width: 12),
                if (canCall)
                  Expanded(
                    child: CnButton.filled(
                      label: 'Call shop',
                      background: CnColors.surfaceContainerLow,
                      foreground: CnColors.primaryContainer,
                      border: CnColors.hairline,
                      shadow: const [],
                      onPressed: () => AppLinks.open(telUri(phone)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemsSection extends StatelessWidget {
  const _ItemsSection({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return OrderPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('ITEMS',
                style: CnText.antonCustom(
                    size: 28, line: 30, color: CnColors.primaryContainer)),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < order.items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _ItemRow(item: order.items[i]),
          ],
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    final was = item.originalPrice;
    final line = item.price * item.quantity;
    final wasLine = was == null ? null : was * item.quantity;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      CnText.bodyLg.copyWith(color: CnColors.primaryContainer)),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(rwf(line),
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                  if (wasLine != null && wasLine > line)
                    Text(
                      rwf(wasLine),
                      style: CnText.labelMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text('x${item.quantity}',
            style: CnText.bodyLg.copyWith(color: CnColors.primaryContainer)),
      ],
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({
    required this.order,
    required this.subtotal,
    required this.deliveryFee,
    required this.tax,
  });

  final Order order;
  final num? subtotal;
  final num? deliveryFee;
  final num? tax;

  Widget _row(String label, String value, {bool bold = false}) => Row(
        children: [
          Expanded(
            child: Text(label,
                style: (bold ? CnText.titleSm : CnText.bodyLg).copyWith(
                    color: bold
                        ? CnColors.primaryContainer
                        : CnColors.onSurfaceVariant)),
          ),
          const SizedBox(width: 12),
          Text(value,
              style: (bold ? CnText.titleSm : CnText.bodyLg)
                  .copyWith(color: CnColors.primaryContainer)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final delivery = order.isDelivery;
    final String state;
    if (order.paymentStatus == 'refunded') {
      state = 'REFUNDED';
    } else if (order.paymentStatus == 'refund_pending') {
      state = 'REFUND ON ITS WAY';
    } else if (order.isPartlyRefunded) {
      state = 'PART REFUNDED';
    } else if (order.paidByMobileMoney) {
      state = 'PAID';
    } else if (order.isCancelled && !order.paidByMobileMoney) {
      // Nothing is owed on a cancelled cash order; "pay at pickup" would
      // tell the person to still go and pay.
      state = 'CANCELLED';
    } else if (order.isCash) {
      state = delivery ? 'PAY ON DELIVERY' : 'PAY AT PICKUP';
    } else {
      state = 'AWAITING PAYMENT';
    }
    final paid = state == 'PAID';
    final waiting = state == 'AWAITING PAYMENT';

    return OrderPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('RECEIPT DETAILS',
                      style: CnText.antonCustom(
                          size: 28,
                          line: 30,
                          color: CnColors.primaryContainer)),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: paid
                      ? CnColors.secondaryContainer
                      : (waiting
                          ? CnColors.tertiaryContainer
                          : Colors.transparent),
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: paid || waiting
                      ? null
                      : Border.all(color: CnColors.hairline, width: 1.5),
                ),
                child: Text(state,
                    style: CnText.labelMd.copyWith(
                        fontWeight: FontWeight.w700,
                        color: waiting
                            ? Colors.white
                            : CnColors.primaryContainer)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (subtotal != null) _row('Subtotal', rwf(subtotal!)),
          if (delivery && deliveryFee != null) ...[
            const SizedBox(height: 8),
            _row('Delivery', rwf(deliveryFee!)),
          ],
          if (tax != null && tax! > 0) ...[
            const SizedBox(height: 8),
            _row('Tax', rwf(tax!)),
          ],
          const SizedBox(height: 8),
          _row('Paid with', order.paymentLabel),
          const SizedBox(height: 12),
          const Divider(height: 1, color: CnColors.hairline),
          const SizedBox(height: 12),
          _row(order.totalLabel, rwf(order.total), bold: true),
          if (order.isPartlyRefunded) ...[
            const SizedBox(height: 8),
            _row('Refunded to Mobile Money', '-${rwf(order.refundedAmount)}'),
            const SizedBox(height: 8),
            _row('You paid in the end', rwf(order.total - order.refundedAmount),
                bold: true),
          ],
        ],
      ),
    );
  }
}

class _ImpactBanner extends StatelessWidget {
  const _ImpactBanner({required this.kg});

  final double kg;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: CnColors.primaryContainer,
          borderRadius: BorderRadius.circular(CnRadius.xl),
        ),
        child: Row(
          children: [
            const Icon(Symbols.eco,
                size: 28, fill: 1, color: CnColors.secondaryContainer),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${kgLabel(kg)} CO2 Saved',
                      style: CnText.titleSm
                          .copyWith(color: CnColors.secondaryContainer)),
                  Text(
                    "You kept wholesome food out of Kigali's landfills.",
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.inverseOnSurface),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _RatedNote extends StatelessWidget {
  const _RatedNote({required this.stars, this.reply});

  final int stars;

  /// What the shop answered, when it did.
  final String? reply;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.base),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Symbols.star,
                    size: 18, fill: 1, color: CnColors.secondaryContainer),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('You rated this $stars out of 5',
                      style: CnText.labelMd
                          .copyWith(color: CnColors.primaryContainer)),
                ),
              ],
            ),
            if (reply != null) ...[
              const SizedBox(height: 12),
              Text('REPLY FROM THE SHOP',
                  style: CnText.monoCustom(
                      size: 10,
                      line: 14,
                      tracking: 0.14,
                      color: CnColors.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(reply!,
                  style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurface,
                      fontWeight: FontWeight.w400,
                      height: 1.5)),
            ],
          ],
        ),
      );
}

/// Pays an order that was placed with mobile money but not paid yet. Orders
/// from the same multi-vendor checkout are paid together in one prompt.
class _CompletePaymentButton extends ConsumerStatefulWidget {
  const _CompletePaymentButton({required this.order});

  final Order order;

  @override
  ConsumerState<_CompletePaymentButton> createState() =>
      _CompletePaymentButtonState();
}

class _CompletePaymentButtonState
    extends ConsumerState<_CompletePaymentButton> {
  bool _opening = false;

  Future<void> _pay() async {
    final order = widget.order;
    setState(() => _opening = true);
    List<Order> unpaid = [order];
    if (order.checkoutGroup != null) {
      try {
        final all = await ref.read(ordersProvider.future);
        final siblings = all
            .where((o) =>
                o.checkoutGroup == order.checkoutGroup &&
                o.status == 'pending_payment')
            .toList();
        if (siblings.isNotEmpty) unpaid = siblings;
      } catch (_) {
        // Fall back to this order's details; the server still charges only
        // what is unpaid in the checkout.
      }
    }
    if (!mounted) return;
    setState(() => _opening = false);

    final unpaidTotal = unpaid.fold<double>(0, (sum, o) => sum + o.total);
    final provider =
        await showProviderPicker(context, current: MomoProvider.mtn);
    if (provider == null || !mounted) return;
    final session = PaymentSession(
      total: unpaidTotal,
      provider: provider,
      checkoutId: order.checkoutGroup,
      orderId: order.checkoutGroup == null ? order.id : null,
      orderIds: unpaid.map((o) => o.id).toList(),
    );
    final started = await showMomoNumberSheet(
      context,
      session: session,
      provider: provider,
      summary: [SummaryLine('Order', formatRwf(unpaidTotal))],
    );
    if (!mounted) {
      session.dispose();
      return;
    }
    if (started) {
      context.push('/payment/waiting', extra: session);
    } else {
      session.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => CnButton.cta(
        label: 'Complete payment',
        loading: _opening,
        trailing: Symbols.arrow_forward,
        onPressed: _opening ? null : _pay,
      );
}
