import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/order_model.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/address_text.dart';
import '../../core/utils/listing_display.dart';
import '../../core/utils/order_display.dart';
import '../../core/utils/rwanda_phone.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_button.dart';

/// What the customer sees right after ordering. One screen, three looks:
///
///  - paid for pickup: "Payment received" with the pickup code
///  - paid for delivery: "Order confirmed" with the delivery address and time
///  - pay in person: "Order placed" with the amount to bring
class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.orderId,
    this.clock = DateTime.now,
  });

  final String orderId;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderDetailProvider(orderId));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: SafeArea(
          top: false,
          child: async.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: CnColors.primary),
            ),
            error: (_, __) => _Failed(
              onRetry: () => ref.invalidate(orderDetailProvider(orderId)),
            ),
            // The server does not send the pickup window with an order, so it
            // is read from the listings.
            data: (order) => _Receipt(
              order: order,
              now: clock(),
              window: order.isDelivery || order.listingIdsKey.isEmpty
                  ? null
                  : ref
                      .watch(orderPickupWindowProvider(order.listingIdsKey))
                      .valueOrNull,
            ),
          ),
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(CnSpace.margin),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
            const SizedBox(height: 12),
            Text(
              'YOUR ORDER IS PLACED',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary),
            ),
            const SizedBox(height: 4),
            Text(
              'We could not load the details just now. You can find them in your orders.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400),
            ),
            const SizedBox(height: 20),
            CnButton.cta(
                label: 'View my orders',
                onPressed: () => context.go('/orders')),
            const SizedBox(height: 8),
            CnInlineLink(label: 'Try again', onTap: onRetry),
          ],
        ),
      );
}

class _Receipt extends StatefulWidget {
  const _Receipt({required this.order, required this.now, this.window});

  final Order order;
  final DateTime now;

  /// When the order can be collected, if the listings say.
  final PickupWindow? window;

  @override
  State<_Receipt> createState() => _ReceiptState();
}

class _ReceiptState extends State<_Receipt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..forward();
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  Order get o => widget.order;
  Map<String, dynamic> get raw => o.raw;

  String get _number {
    final n = raw['orderNumber']?.toString();
    return n == null || n.isEmpty ? 'Order' : 'Order #$n';
  }

  String? get _pickupCode {
    final d = raw['pickupDetails'];
    final c = d is Map ? d['pickupCode']?.toString() : null;
    return c == null || c.isEmpty ? null : c;
  }

  String? get _shopName {
    final n = o.business?['name']?.toString();
    return n == null || n.isEmpty ? null : n;
  }

  String? get _shopAddress {
    return shopAddressText(o.business?['address']);
  }

  /// "Today, 5:00 pm – 7:00 pm" from the first item's listing, if sent.
  String? get _pickupWindow {
    var w = widget.window;
    if (w == null) {
      final items = raw['items'];
      if (items is List && items.isNotEmpty) {
        final l = (items.first as Map)['listing'];
        final tw = l is Map ? l['timeWindow'] : null;
        if (tw is Map) {
          w = (
            from: DateTime.tryParse('${tw['availableFrom']}'),
            until: DateTime.tryParse('${tw['availableUntil']}'),
          );
        }
      }
    }
    final label = windowLabel(w);
    if (label == null) return null;
    final f = w!.from?.toLocal();
    final u = w.until?.toLocal();
    // A window over several days already names its days.
    if (f != null &&
        u != null &&
        (f.year != u.year || f.month != u.month || f.day != u.day)) {
      return label;
    }
    final day = (w.from ?? w.until!).toLocal();
    final today = day.year == widget.now.year &&
        day.month == widget.now.month &&
        day.day == widget.now.day;
    return '${today ? 'Today' : dayLabel(day, widget.now)}, $label';
  }

  String? get _deliveryAddress {
    final d = raw['deliveryDetails'];
    final a = d is Map ? d['address'] : null;
    if (a is Map) {
      final parts = [a['street'], a['city']]
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty);
      return parts.isEmpty ? null : parts.join(', ');
    }
    return a is String && a.isNotEmpty ? a : null;
  }

  String? get _deliveryEta {
    final d = raw['deliveryDetails'];
    final eta =
        d is Map ? DateTime.tryParse('${d['estimatedDeliveryTime']}') : null;
    if (eta != null) {
      final local = eta.toLocal();
      return 'Around ${ReceiptTime.clock(local)}';
    }
    final c = raw['courier'];
    final mins = c is Map ? c['estMinutes'] : null;
    // The courier's minutes are the ride itself; the shop still has to accept
    // and prepare the food first.
    if (mins is num && mins > 0) {
      return 'About ${mins.round()} min once it is sent out';
    }
    return null;
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cash = o.paymentMethod == 'cash';
    final delivery = o.isDelivery;
    final code = delivery ? null : _pickupCode;
    final eyebrow = cash
        ? 'Order placed · pay in person'
        : 'Paid · ${delivery ? 'delivery' : 'pickup'} order';
    final insetTop = MediaQuery.of(context).padding.top;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: CnColors.secondaryContainer,
                  padding: EdgeInsets.fromLTRB(
                    22,
                    insetTop + (insetTop > 0 ? 8 : 18),
                    22,
                    26,
                  ),
                  child: Column(
                    children: [
                      const CnLogoLockup(
                        fontSize: 22,
                        markColor: CnColors.primaryContainer,
                        textColor: CnColors.primaryContainer,
                      ),
                      const SizedBox(height: 18),
                      ScaleTransition(
                        scale: CurvedAnimation(
                            parent: _pop, curve: Curves.elasticOut),
                        child: ExcludeSemantics(
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: const BoxDecoration(
                              color: CnColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Symbols.check,
                              size: 44,
                              weight: 700,
                              color: CnColors.secondaryContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        eyebrow.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: CnText.monoCustom(
                          size: 11,
                          line: 16,
                          tracking: 0.2,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'YOUR ORDER\nIS PLACED.',
                        textAlign: TextAlign.center,
                        style: CnText.antonCustom(
                          size: 46,
                          line: 44,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                      if (cash) ...[
                        const SizedBox(height: 10),
                        Text.rich(
                          TextSpan(
                            style: CnText.bodyLg
                                .copyWith(color: CnColors.primaryContainer),
                            children: [
                              const TextSpan(text: 'Please pay '),
                              TextSpan(
                                text: formatRwf(o.total),
                                style: CnText.bodyLg.copyWith(
                                  color: CnColors.primaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextSpan(
                                text:
                                    ' in cash when you ${delivery ? 'receive' : 'collect'} your order.',
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: CnColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.receipt_long,
                                size: 16, color: CnColors.primaryContainer),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _number,
                                style: CnText.labelMd
                                    .copyWith(color: CnColors.primaryContainer),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (code != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          button: true,
                          label: 'Pickup code $code. Tap to copy',
                          excludeSemantics: true,
                          onTap: () => _copy(code),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _copy(code),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: CnColors.surfaceContainerLowest,
                                borderRadius:
                                    BorderRadius.circular(CnRadius.lg),
                                border:
                                    Border.all(color: CnColors.outlineVariant),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'PICKUP CODE',
                                    style: CnText.monoCustom(
                                      size: 11,
                                      line: 14,
                                      tracking: 0.2,
                                      color: CnColors.tertiaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final ch in code.split(''))
                                        Container(
                                          width: 40,
                                          height: 46,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: CnColors.surfaceContainerLow,
                                            borderRadius: BorderRadius.circular(
                                                CnRadius.md - 4),
                                          ),
                                          child: Text(
                                            ch,
                                            style: CnText.antonCustom(
                                              size: 26,
                                              line: 30,
                                              color: CnColors.primaryContainer,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 150),
                                    child: Text(
                                      _copied
                                          ? 'Copied to clipboard'
                                          : 'Tap to copy',
                                      key: ValueKey(_copied),
                                      style: CnText.labelMd.copyWith(
                                        color: CnColors.onSurfaceVariant,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: CnSpace.md),
                      if (delivery)
                        ..._deliveryRows()
                      else
                        ..._pickupRows(cash),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: CnColors.surface,
            border: Border(top: BorderSide(color: CnColors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (delivery && !cash)
                    CnButton.dark(
                      label: 'Track order',
                      onPressed: () => context.go('/orders/${o.id}/tracking'),
                    )
                  else
                    CnButton.dark(
                      label: 'View order',
                      onPressed: () => context.go('/orders/${o.id}'),
                    ),
                  const SizedBox(height: 10),
                  if (delivery && !cash)
                    CnButton.filled(
                      label: 'View order',
                      background: CnColors.surfaceContainerLow,
                      foreground: CnColors.primaryContainer,
                      shadow: const [],
                      onPressed: () => context.go('/orders/${o.id}'),
                    ),
                  CnInlineLink(
                    label: 'Back to home',
                    style: CnText.bodySemibold.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                    onTap: () => context.go('/home'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _pickupRows(bool cash) {
    return [
      _Info(
        icon: Symbols.storefront,
        label: cash ? 'Pickup Location' : 'Vendor',
        value: _shopName,
        sub: cash ? _shopAddress : null,
      ),
      if (!cash)
        _Info(icon: Symbols.location_on, label: 'Address', value: _shopAddress),
      _Info(
          icon: Symbols.schedule, label: 'Pickup window', value: _pickupWindow),
    ];
  }

  List<Widget> _deliveryRows() {
    final phone = raw['deliveryDetails'] is Map
        ? (raw['deliveryDetails'] as Map)['recipientPhone']?.toString()
        : null;
    return [
      _Info(
          icon: Symbols.location_on,
          label: 'Delivery address',
          value: _deliveryAddress),
      _Info(
          icon: Symbols.schedule,
          label: 'Estimated delivery time',
          value: _deliveryEta),
      if (phone != null && phone.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Symbols.call, size: 18, color: CnColors.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'The rider will call ${formatRwandaMobile(phone)} before arriving.',
                  textAlign: TextAlign.center,
                  style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w400),
                ),
              ),
            ],
          ),
        ),
    ];
  }
}

/// One labelled row of the receipt card. Hidden when there is nothing to show.
class _Info extends StatelessWidget {
  const _Info(
      {required this.icon, required this.label, required this.value, this.sub});

  final IconData icon;
  final String label;
  final String? value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.base),
        boxShadow: CnShadow.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
                color: CnColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: CnColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: CnText.labelSm.copyWith(
                      color: CnColors.onSurfaceVariant,
                      letterSpacing: 0.05 * 11),
                ),
                const SizedBox(height: 2),
                Text(value!,
                    style: CnText.bodySemibold
                        .copyWith(color: CnColors.onSurface)),
                if (sub != null)
                  Text(sub!,
                      style: CnText.bodyMd.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small time helpers shared by the receipt (kept here so the screen does not
/// need a whole Listing to print a window).
class ReceiptTime {
  const ReceiptTime._();

  static String clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
  }

  static String? window(DateTime? from, DateTime until) {
    final u = until.toLocal();
    if (from == null) return 'until ${clock(u)}';
    return '${clock(from.toLocal())} – ${clock(u)}';
  }
}
