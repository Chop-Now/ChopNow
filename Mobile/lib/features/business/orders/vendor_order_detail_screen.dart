import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/app_links.dart';
import '../../../core/utils/order_helpers.dart';
import '../../../core/utils/vendor_dashboard.dart' show orderEarnings;
import '../../../core/utils/vendor_order_display.dart';
import '../../../core/utils/vendor_order_view.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart';
import '../widgets/vendor_order_actions.dart';

/// One order of the shop: from the list when it is there, else from the server.
final vendorOrderProvider = FutureProvider.family<Json?, String>((ref, id) async {
  final all = await ref.watch(vendorOrdersProvider.future);
  for (final o in all) {
    if ('${o['_id'] ?? o['id']}' == id) return o;
  }
  return ref.read(vendorOrderServiceProvider).order(id);
});

/// Stitch flow 9C: Order Details (new order), Preparing Order (with the
/// packing checklist), and the same page for ready and finished orders.
class VendorOrderDetailScreen extends ConsumerStatefulWidget {
  const VendorOrderDetailScreen({super.key, required this.orderId, this.clock = DateTime.now});

  final String orderId;
  final DateTime Function() clock;

  @override
  ConsumerState<VendorOrderDetailScreen> createState() => _VendorOrderDetailState();
}

class _VendorOrderDetailState extends ConsumerState<VendorOrderDetailScreen> {
  final _packed = <int>{};

  @override
  Widget build(BuildContext context) {
    ref.watch(vendorOrderFeedProvider);
    final async = ref.watch(vendorOrderProvider(widget.orderId));
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: async.when(
        loading: () => const Column(children: [
          AccountTopBar(title: 'Order Details', fallback: '/business/orders'),
          Expanded(child: Center(child: CircularProgressIndicator(color: CnColors.primaryContainer))),
        ]),
        error: (_, __) => _Missing(onRetry: () => ref.invalidate(vendorOrderProvider(widget.orderId))),
        data: (o) => o == null
            ? _Missing(onRetry: () => ref.invalidate(vendorOrderProvider(widget.orderId)))
            : _body(o),
      ),
    );
  }

  Widget _body(Json o) {
    final now = widget.clock();
    final status = '${o['status']}';
    final tab = vendorTabFor(o);
    final isNew = tab == 'new';
    final preparing = status == 'confirmed' || status == 'preparing';
    final title = isNew
        ? 'Order Details'
        : preparing
            ? 'Preparing Order'
            : status == 'ready_for_pickup'
                ? 'Ready for Pickup'
                : 'Order Details';
    final lines = packLines(o);
    final window = orderWindow(o);
    final phone = customerPhone(o);
    final note = customerNote(o);
    final actions = vendorActionsFor(o);
    final primary = actions.where((a) => a != VendorAction.decline && a != VendorAction.cancel).toList();
    final secondary = actions.where((a) => a == VendorAction.decline || a == VendorAction.cancel).toList();
    final shop = ref.watch(myShopProvider).valueOrNull;
    final pricing = o['pricing'] is Map ? Map<String, dynamic>.from(o['pricing'] as Map) : <String, dynamic>{};
    final subtotal = pricing['subtotal'] is num ? pricing['subtotal'] as num : orderEarnings(o);
    final receive = vendorAmount(o);
    final cancelled = status == 'cancelled';
    final reason = (o['cancellation'] is Map ? (o['cancellation'] as Map)['reason'] : null)?.toString();
    final closes = closesInLabel(window, now);
    final delivery = isDeliveryOrder(o);

    Future<void> act(VendorAction a) async {
      final done = await runVendorAction(context, ref, o, a);
      if (!mounted || !done) return;
      // Declining or cancelling ends the order's work: go back to the list.
      if ((a == VendorAction.decline || a == VendorAction.cancel) && context.mounted) {
        context.go('/business/orders');
      }
    }

    Future<void> markReady() async {
      if (preparing && lines.isNotEmpty && _packed.length < lines.length) {
        final yes = await showDialog<bool>(
          context: context,
          useRootNavigator: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: CnColors.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnRadius.lg)),
            title: Text('EVERYTHING PACKED?', style: CnText.antonCustom(size: 26, line: 28, color: CnColors.primaryContainer)),
            content: Text(
              '${lines.length - _packed.length} item${lines.length - _packed.length == 1 ? '' : 's'} not ticked off yet. Mark ready anyway?',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Keep packing', style: CnText.labelLg.copyWith(color: CnColors.primary)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Mark ready', style: CnText.labelLg.copyWith(color: CnColors.primaryContainer)),
              ),
            ],
          ),
        );
        if (yes != true) return;
      }
      if (mounted) await act(VendorAction.markReady);
    }

    return Column(
      children: [
        AccountTopBar(title: title, fallback: '/business/orders'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.md),
            children: [
              // Status and number.
              Container(
                padding: const EdgeInsets.all(CnSpace.md),
                decoration: BoxDecoration(
                  color: isNew ? CnColors.secondaryFixed.withValues(alpha: 0.7) : CnColors.primaryFixed.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(CnRadius.lg),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
                      child: Icon(preparing ? Symbols.skillet : Symbols.receipt_long, size: 22, color: CnColors.sunnyYellow),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isNew ? 'New Order' : vendorStatusWord(o),
                              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                          Text('Order ${orderNumberOf(o)}',
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                        ],
                      ),
                    ),
                    Text('${unitsOf(o)} ${unitsOf(o) == 1 ? 'Unit' : 'Units'}',
                        style: CnText.labelMd.copyWith(color: CnColors.primary)),
                  ],
                ),
              ),
              if (cancelled) ...[
                const SizedBox(height: 12),
                _Panel(
                  color: CnColors.errorContainer.withValues(alpha: 0.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Symbols.cancel, size: 22, color: CnColors.error),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          reason == null || reason.isEmpty ? 'This order was cancelled.' : 'This order was cancelled: $reason',
                          style: CnText.bodyMd.copyWith(color: CnColors.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: CnSpace.md),
              // Items, or the packing checklist while preparing.
              if (preparing) ...[
                Row(
                  children: [
                    const Icon(Symbols.checklist, size: 22, color: CnColors.primaryContainer),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Items to Pack', style: CnText.headlineMd.copyWith(color: CnColors.primary))),
                    Text('${_packed.length} of ${lines.length} Packed',
                        style: CnText.labelMd.copyWith(color: CnColors.secondary)),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Check items as you verify freshness and place them in the bag.',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                const SizedBox(height: 10),
                for (final (i, l) in lines.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _PackRow(
                      line: l,
                      checked: _packed.contains(i),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _packed.contains(i) ? _packed.remove(i) : _packed.add(i));
                      },
                    ),
                  ),
              ] else ...[
                Text('Items', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                const SizedBox(height: 10),
                _Panel(
                  child: Column(
                    children: [
                      for (final (i, item) in ((o['items'] as List?) ?? const []).indexed) ...[
                        if (i > 0) const Divider(height: 20),
                        _ItemRow(item: item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{}),
                      ],
                    ],
                  ),
                ),
              ],
              if (note != null) ...[
                const SizedBox(height: 12),
                _Panel(
                  color: CnColors.secondaryFixed.withValues(alpha: 0.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Symbols.sticky_note_2, size: 22, color: CnColors.primaryContainer),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Customer Note', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                            Text('“$note”', style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _Panel(
                child: Column(
                  children: [
                    _Money('Subtotal (${unitsOf(o)} ${unitsOf(o) == 1 ? 'item' : 'items'})', rwf(subtotal)),
                    if (receive != null) ...[
                      const SizedBox(height: 8),
                      _Money('You receive', rwf(receive), strong: true),
                    ] else ...[
                      const SizedBox(height: 8),
                      _Money('Total', rwf(subtotal), strong: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // When or where.
              _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(delivery ? Symbols.electric_bike : Symbols.schedule, size: 22, color: CnColors.primaryContainer),
                        const SizedBox(width: 8),
                        Text(delivery ? 'Delivery' : 'Pickup Window',
                            style: CnText.titleSm.copyWith(color: CnColors.primary)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (delivery) ...[
                      Text(deliveryAddress(o) ?? 'Delivery address not given',
                          style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                      if (recipientName(o) != null || recipientPhone(o) != null) ...[
                        const SizedBox(height: 10),
                        Text('Who receives it', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                [if (recipientName(o) != null) recipientName(o)!, if (recipientPhone(o) != null) recipientPhone(o)!].join(' • '),
                                style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                              ),
                            ),
                            if (recipientPhone(o) != null)
                              Semantics(
                                button: true,
                                label: 'Call recipient',
                                excludeSemantics: true,
                                onTap: () => AppLinks.open('tel:${recipientPhone(o)!.replaceAll(' ', '')}'),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => AppLinks.open('tel:${recipientPhone(o)!.replaceAll(' ', '')}'),
                                  child: const SizedBox(width: 44, height: 44, child: Icon(Symbols.call, size: 20, color: CnColors.primaryContainer)),
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (courierReference(o) != null) ...[
                        const SizedBox(height: 10),
                        Text('Courier booking', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                        Text(courierReference(o)!, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                        const SizedBox(height: 6),
                        Text(
                          'ChopNow marks this order delivered once the rider hands it over. Delivery help line: ${ref.watch(platformSettingsProvider).maybeWhen(data: (s) => s.courierHelpPhone, orElse: () => defaultCourierHelpPhone)}',
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                        ),
                      ],
                    ] else ...[
                      Text(window == null ? 'No time set' : windowSentence(window, now),
                          style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                      if (closes != null)
                        Text(closes, style: CnText.labelMd.copyWith(color: CnColors.secondary)),
                    ],
                    if (shop != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Vendor Station: ${shop.name}${shop.address == null ? '' : ' • ${shop.address}'}',
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // The customer.
              _Panel(
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
                      child: Text(customerInitials(o), style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(customerFullName(o),
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.titleSm.copyWith(color: CnColors.primary)),
                          if (phone != null)
                            Text(phone,
                                style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                        ],
                      ),
                    ),
                    if (phone != null)
                      Semantics(
                        button: true,
                        label: 'Call ${customerFullName(o)}',
                        excludeSemantics: true,
                        onTap: () => AppLinks.open('tel:${phone.replaceAll(' ', '')}'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => AppLinks.open('tel:${phone.replaceAll(' ', '')}'),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                                child: const Icon(Symbols.call, size: 20, color: CnColors.primaryContainer),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Panel(
                child: Row(
                  children: [
                    const Icon(Symbols.payments, size: 22, color: CnColors.primaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(paymentMethodWord(o), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: vendorPaymentWord(o).contains('Paid') ? CnColors.primaryFixed : CnColors.secondaryFixed,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(
                        vendorPaymentWord(o).contains('Paid') ? 'Paid' : vendorPaymentWord(o),
                        style: CnText.labelSm.copyWith(
                          color: vendorPaymentWord(o).contains('Paid')
                              ? CnColors.onPrimaryFixedVariant
                              : CnColors.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!delivery && status == 'ready_for_pickup' && pickupCodeOf(o) != null) ...[
                const SizedBox(height: 12),
                _Panel(
                  child: Row(
                    children: [
                      const Icon(Symbols.pin, size: 22, color: CnColors.primaryContainer),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Pickup code', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant))),
                      Text(pickupCodeOf(o)!, style: CnText.titleSm.copyWith(color: CnColors.primary, letterSpacing: 2)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (primary.isNotEmpty || secondary.isNotEmpty)
          DecoratedBox(
            decoration: const BoxDecoration(
              color: CnColors.surface,
              boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -2))],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, 12, CnSpace.margin, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, a) in primary.indexed) ...[
                      if (i > 0) const SizedBox(height: 10),
                      if (i == 0)
                        CnButton.cta(
                          label: a == VendorAction.markReady ? 'Mark as ready for pickup' : vendorActionLabel(a),
                          leading: _iconFor(a),
                          onPressed: () => a == VendorAction.markReady ? markReady() : act(a),
                        )
                      else
                        CnButton.outlined(
                          label: vendorActionLabel(a),
                          leading: _iconFor(a),
                          onPressed: () => act(a),
                        ),
                    ],
                    if (secondary.isNotEmpty)
                      CnButton.text(
                        label: secondary.first == VendorAction.decline ? 'Decline Order' : 'Cancel order',
                        leading: Symbols.close,
                        color: CnColors.error,
                        onPressed: () => act(secondary.first),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const AccountTopBar(title: 'Order Details', fallback: '/business/orders'),
          Expanded(
            child: VendorLoadFailed(what: 'this order', onRetry: onRetry),
          ),
        ],
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(CnSpace.md),
        decoration: BoxDecoration(
          color: color ?? CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: color == null ? CnShadow.sm : null,
        ),
        child: child,
      );
}

class _Money extends StatelessWidget {
  const _Money(this.label, this.value, {this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(label,
                style: (strong ? CnText.bodySemibold : CnText.bodyMd)
                    .copyWith(color: strong ? CnColors.primary : CnColors.onSurfaceVariant)),
          ),
          Text(value, style: (strong ? CnText.titleSm : CnText.bodyMd).copyWith(color: CnColors.primary)),
        ],
      );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final l = item['listing'] is Map ? Map<String, dynamic>.from(item['listing'] as Map) : <String, dynamic>{};
    final q = (item['quantity'] as num?)?.toInt() ?? 1;
    final unit = item['unitPrice'] is num ? item['unitPrice'] as num : 0;
    final line = item['subtotal'] is num ? item['subtotal'] as num : unit * q;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${l['title'] ?? item['title'] ?? 'Item'}', style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
              Text('Qty: $q × ${rwf(unit)}',
                  style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(rwf(line), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
      ],
    );
  }
}

class _PackRow extends StatelessWidget {
  const _PackRow({required this.line, required this.checked, required this.onTap});

  final PackLine line;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: checked,
        label: '${line.quantity}x ${line.title}',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: checked ? CnColors.primaryFixed.withValues(alpha: 0.7) : CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: checked ? CnColors.primaryContainer : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: checked ? CnColors.primaryContainer : CnColors.outline, width: 2),
                  ),
                  child: checked ? const Icon(Symbols.check, size: 18, color: CnColors.onPrimary) : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${line.quantity}x ${line.title}',
                          style: CnText.bodySemibold.copyWith(
                              color: CnColors.primary,
                              decoration: checked ? TextDecoration.lineThrough : null)),
                      if (line.category != null)
                        Text(categoryName(line.category!),
                            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

String categoryName(String key) => switch (key) {
      'baked-goods' => 'Bakery',
      'fruit-veg' => 'Fruits & Vegetables',
      'meals' => 'Prepared meals',
      'dairy' => 'Dairy',
      'meat' => 'Meat & Fish',
      'beverages' => 'Drinks',
      'pantry' => 'Pantry',
      _ => 'Other',
    };

IconData _iconFor(VendorAction a) => switch (a) {
      VendorAction.accept => Symbols.check,
      VendorAction.startPreparing => Symbols.skillet,
      VendorAction.markReady => Symbols.inventory_2,
      VendorAction.verifyPickup => Symbols.qr_code_scanner,
      VendorAction.sendOut => Symbols.local_shipping,
      _ => Symbols.check_circle,
    };
