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
import '../../ui/widgets/cn_image.dart';
import '../payment/mobile_money_screens.dart';
import '../payment/payment_session.dart';
import 'cancel_order_sheet.dart';
import 'widgets/delivery_info_card.dart' show telUri;
import 'widgets/order_kit.dart';

/// One order in full (Stitch flow 6: "Order details - pickup"): where it is,
/// the pickup pass, the shop, the items and the receipt. A delivery order
/// shows its address and courier details instead of the pickup pass.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId, this.clock = DateTime.now});

  final String orderId;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderDetailProvider(orderId));
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          OrderTopBar(orderId: orderId),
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
    );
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
    final reviews = ref.watch(myReviewsProvider).valueOrNull ?? const <String, int>{};
    final myRating = reviews[order.id];
    final cancelled = order.isCancelled;
    final delivery = order.isDelivery;
    final code = order.pickupCode;
    final showPass = !delivery &&
        code != null &&
        !cancelled &&
        !order.isCompleted &&
        !order.awaitingPayment;
    final window = (delivery || order.listingIdsKey.isEmpty || order.isCompleted || cancelled)
        ? null
        : ref.watch(orderPickupWindowProvider(order.listingIdsKey)).valueOrNull;
    final windowText = windowLabel(window);
    final co2 = order.co2eKg;
    final placed = order.createdAt;
    final area = order.shopArea ?? order.shopName;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin, 16, CnSpace.margin, CnSpace.xl),
      children: [
        // ── Header ──
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                'Order ${order.reference}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CnText.headlineLg.copyWith(color: CnColors.primary),
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OrderStatusPill(order),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Symbols.schedule, size: 16, color: CnColors.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                [if (placed != null) whenLabel(placed, now), area].join(' • '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // ── Where the order is ──
        if (cancelled)
          _CancelledCard(order: order)
        else
          _ProgressCard(order: order),
        const SizedBox(height: 24),

        // ── Pickup pass or delivery details ──
        if (showPass) ...[
          PickupPassCard(order: order, code: code),
          const SizedBox(height: 24),
        ],
        if (delivery && !cancelled) ...[
          _DeliveryCard(order: order),
          const SizedBox(height: 24),
        ],

        // ── The shop ──
        OrderShopCard(order: order, windowText: windowText, delivery: delivery),
        const SizedBox(height: 24),

        // ── Items ──
        _ItemsSection(order: order),
        const SizedBox(height: 24),

        // ── Receipt ──
        _Receipt(
          order: order,
          subtotal: _money('subtotal'),
          deliveryFee: _money('deliveryFee'),
          tax: _money('tax'),
        ),

        if (co2 != null) ...[
          const SizedBox(height: 24),
          _ImpactBanner(kg: co2),
        ],

        // ── What to do next ──
        const SizedBox(height: 24),
        if (order.awaitingPayment) ...[
          _CompletePaymentButton(order: order),
          const SizedBox(height: 12),
        ],
        if (delivery && order.isActive && !order.awaitingPayment) ...[
          CnButton.filled(
            label: 'Track order',
            height: 56,
            trailing: Symbols.arrow_forward,
            onPressed: () => context.push('/orders/${order.id}/tracking'),
          ),
          const SizedBox(height: 12),
        ],
        if (order.isCompleted) ...[
          if (myRating == null)
            CnButton.filled(
              label: 'Rate this order',
              height: 56,
              leading: Symbols.star,
              onPressed: () => context.push('/orders/${order.id}/review'),
            )
          else
            _RatedNote(stars: myRating),
          const SizedBox(height: 12),
        ],
        if (order.canBeCancelled) ...[
          CnButton.outlined(
            label: 'Cancel order',
            height: 52,
            color: CnColors.tertiaryContainer,
            leading: Symbols.close,
            onPressed: () async {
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
          const SizedBox(height: 12),
        ] else if (order.isCourierBooked && order.isActive) ...[
          Text(
            'A rider has been booked, so this order can no longer be cancelled. If something is wrong, call the delivery help line.',
            textAlign: TextAlign.center,
            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
        ],
        CnButton.filled(
          label: 'Need help with this order?',
          height: 52,
          background: CnColors.surfaceContainer,
          foreground: CnColors.primary,
          shadow: const [],
          leading: Symbols.support_agent,
          onPressed: () => showOrderHelp(context, orderId: order.id),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'ChopNow Rwanda • Good Food, Not Waste',
            textAlign: TextAlign.center,
            style: CnText.labelSm.copyWith(
              color: CnColors.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Pieces ───────────────────────────────────────────────────────────────────

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final message = order.statusMessage;
    return OrderCard(
      color: CnColors.surfaceContainer,
      padding: const EdgeInsets.all(CnSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: OrderStepper(steps: order.steps, delivery: order.isDelivery),
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CnColors.secondaryFixed.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: CnColors.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(message,
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.onSurface)),
                  ),
                ],
              ),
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
    return OrderCard(
      color: CnColors.errorContainer.withValues(alpha: 0.6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Symbols.cancel, size: 24, fill: 1, color: CnColors.onErrorContainer),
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
                    style: CnText.labelMd.copyWith(color: CnColors.onErrorContainer),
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

/// The QR and 6-character code a shop checks at the counter.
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
    return OrderCard(
      color: CnColors.primaryContainer,
      radius: CnRadius.lg,
      shadow: const [],
      padding: const EdgeInsets.all(CnSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: CnColors.secondaryContainer,
              borderRadius: BorderRadius.circular(CnRadius.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.qr_code_scanner, size: 16, color: CnColors.primaryContainer),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Verification Pass • Order ${order.reference}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.labelMd.copyWith(color: CnColors.primaryContainer),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(CnRadius.md),
            ),
            child: Semantics(
              label: 'QR code for pickup code ${widget.code}',
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(8),
                child: QrImageView(
                  data: widget.code,
                  size: 176,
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
          ),
          const SizedBox(height: 16),
          Text('PICKUP CODE',
              style: CnText.labelSm.copyWith(color: CnColors.secondaryContainer)),
          const SizedBox(height: 4),
          Semantics(
            button: true,
            label: 'Copy pickup code ${widget.code}',
            excludeSemantics: true,
            onTap: _copy,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _copy,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: const BoxDecoration(
                  color: Colors.transparent,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.displayMd.copyWith(
                          color: CnColors.secondaryContainer,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(Symbols.content_copy,
                        size: 20, color: CnColors.secondaryContainer),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 20,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _copied ? 1 : 0,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Code copied to clipboard!',
                    style: CnText.labelSm.copyWith(color: CnColors.secondaryContainer)),
              ),
            ),
          ),
          const SizedBox(height: 12),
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
            textAlign: TextAlign.center,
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

    return OrderCard(
      color: CnColors.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: CnColors.primaryFixed,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Symbols.two_wheeler,
                    size: 22, color: CnColors.onPrimaryFixed),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Delivery',
                    style: CnText.headlineMd.copyWith(color: CnColors.onSurface)),
              ),
            ],
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Line(icon: Symbols.location_on, label: 'DELIVERY ADDRESS', text: address),
          ],
          if (note != null) ...[
            const SizedBox(height: 8),
            _Line(icon: Symbols.info, text: 'Note: $note'),
          ],
          if (!finished && (eta != null || estimate.estMinutes != null)) ...[
            const SizedBox(height: 8),
            _Line(
              icon: Symbols.schedule,
              text: eta != null
                  ? 'Expected around ${clockLabel(eta)}'
                  : 'About ${estimate.estMinutes} min once it is sent out',
            ),
          ],
          if (reference != null && !finished) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('A courier rider has been booked.',
                      style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
                      children: [
                        const TextSpan(text: 'Delivery reference: '),
                        TextSpan(
                          text: reference,
                          style: CnText.labelMd.copyWith(
                              color: CnColors.onSurface,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  CnButton.filled(
                    label: 'Call delivery help',
                    height: 44,
                    background: CnColors.primary,
                    foreground: CnColors.onPrimary,
                    shadow: const [],
                    leading: Symbols.call,
                    textStyle: CnText.labelMd,
                    onPressed: () => AppLinks.open(telUri(helpLine)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, this.label});

  final IconData icon;
  final String text;
  final String? label;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: CnColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null)
                  Text(label!,
                      style: CnText.labelSm.copyWith(color: CnColors.secondary)),
                Text(text,
                    style: label != null
                        ? CnText.bodySemibold.copyWith(color: CnColors.onSurface)
                        : CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      );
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
    final String? target = p != null
        ? '${p.lat},${p.lng}'
        : (a == null ? null : Uri.encodeQueryComponent('${order.shopName}, $a'));
    if (target == null) return;
    await AppLinks.open('https://www.google.com/maps/dir/?api=1&destination=$target');
  }

  @override
  Widget build(BuildContext context) {
    final address = order.shopAddress;
    final phone = businessPhone(order.raw);
    final canDirect = !delivery && (order.shopPoint != null || address != null);
    return OrderCard(
      color: CnColors.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(CnRadius.base),
                ),
                child: const Icon(Symbols.storefront, size: 24, color: CnColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.shopName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.headlineMd.copyWith(color: CnColors.onSurface)),
                    if (address != null)
                      Text(address,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          if (windowText != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Symbols.access_time, size: 16, color: CnColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
                      children: [
                        const TextSpan(text: 'Pickup window: '),
                        TextSpan(
                          text: windowText,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (canDirect) ...[
            const SizedBox(height: 16),
            CnButton.filled(
              label: 'Get directions on map',
              height: 52,
              background: CnColors.primaryContainer,
              foreground: CnColors.onPrimary,
              shadow: const [],
              leading: Symbols.near_me,
              onPressed: _directions,
            ),
          ],
          if (delivery && phone != null && !order.isCompleted && !order.isCancelled) ...[
            const SizedBox(height: 16),
            CnButton.filled(
              label: 'Call shop',
              height: 52,
              background: CnColors.primaryContainer,
              foreground: CnColors.onPrimary,
              shadow: const [],
              leading: Symbols.call,
              onPressed: () => AppLinks.open(telUri(phone)),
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
    final count = order.itemCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Text('Items', style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
              const Spacer(),
              Text('$count ${count == 1 ? 'item' : 'items'}',
                  style: CnText.labelSm.copyWith(color: CnColors.secondary)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < order.items.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _ItemRow(item: order.items[i]),
        ],
      ],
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
    return OrderCard(
      padding: const EdgeInsets.all(CnSpace.sm),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 64,
              height: 64,
              child: CnImage(item.photo),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                Text('Qty: ${item.quantity}',
                    style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(rwf(line),
                        style: CnText.priceDisplay.copyWith(color: CnColors.primary)),
                    if (wasLine != null && wasLine > line)
                      Text(
                        rwf(wasLine),
                        style: CnText.labelSm.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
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

  @override
  Widget build(BuildContext context) {
    final delivery = order.isDelivery;
    final String state;
    final IconData? stateIcon;
    if (order.paymentStatus == 'refunded') {
      state = 'REFUNDED';
      stateIcon = Symbols.currency_exchange;
    } else if (order.paymentStatus == 'refund_pending') {
      state = 'REFUND ON ITS WAY';
      stateIcon = Symbols.currency_exchange;
    } else if (order.paidByMobileMoney) {
      state = 'PAID';
      stateIcon = Symbols.check_circle;
    } else if (order.isCash) {
      state = delivery ? 'PAY ON DELIVERY' : 'PAY AT PICKUP';
      stateIcon = null;
    } else {
      state = 'AWAITING PAYMENT';
      stateIcon = Symbols.hourglass_empty;
    }

    return OrderCard(
      color: CnColors.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Receipt Details',
              style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
          const SizedBox(height: 12),
          if (subtotal != null) OrderKeyValue('Subtotal', rwf(subtotal!)),
          if (delivery && deliveryFee != null) ...[
            const SizedBox(height: 8),
            OrderKeyValue('Delivery', rwf(deliveryFee!)),
          ],
          if (tax != null && tax! > 0) ...[
            const SizedBox(height: 8),
            OrderKeyValue('Tax', rwf(tax!)),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: CnColors.surfaceVariant),
          const SizedBox(height: 12),
          // A wrap, not a row: a big total at large text moves under its label
          // instead of running off a narrow card.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(order.totalLabel,
                  style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
              Text(rwf(order.total),
                  style: CnText.priceDisplay.copyWith(color: CnColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: CnColors.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(order.paymentLabel,
                        style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (stateIcon != null) ...[
                      Icon(stateIcon, size: 16, fill: 1, color: CnColors.primary),
                      const SizedBox(width: 4),
                    ],
                    Text(state,
                        style: CnText.labelSm.copyWith(color: CnColors.primary)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImpactBanner extends StatelessWidget {
  const _ImpactBanner({required this.kg});

  final double kg;

  @override
  Widget build(BuildContext context) => OrderCard(
        color: CnColors.primaryContainer,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: CnColors.primaryFixedDim.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.eco, size: 22, fill: 1, color: CnColors.primaryFixed),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${kgLabel(kg)} CO2 Saved',
                      style: CnText.bodySemibold.copyWith(color: CnColors.primaryFixed)),
                  Text(
                    "You kept wholesome food out of Kigali's landfills.",
                    style: CnText.bodyMd.copyWith(color: CnColors.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _RatedNote extends StatelessWidget {
  const _RatedNote({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CnColors.secondaryFixed.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(CnRadius.base),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Symbols.star, size: 18, fill: 1, color: CnColors.secondary),
            const SizedBox(width: 8),
            Text('You rated this $stars out of 5',
                style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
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
  ConsumerState<_CompletePaymentButton> createState() => _CompletePaymentButtonState();
}

class _CompletePaymentButtonState extends ConsumerState<_CompletePaymentButton> {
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
                o.checkoutGroup == order.checkoutGroup && o.status == 'pending_payment')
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
    final provider = await showProviderPicker(context, current: MomoProvider.mtn);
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
  Widget build(BuildContext context) => CnButton.filled(
        label: 'Complete payment',
        height: 56,
        loading: _opening,
        trailing: Symbols.arrow_forward,
        onPressed: _opening ? null : _pay,
      );
}
