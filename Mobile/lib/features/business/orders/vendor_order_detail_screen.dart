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
import '../widgets/vendor_kit.dart';
import '../widgets/vendor_order_actions.dart';
import '../../../ui/widgets/cn_sheet.dart';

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
        // A background re-read (new order, 45 s poll) keeps what is on screen.
        skipLoadingOnReload: true,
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
        ? 'New Order'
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
        final yes = await showCnConfirm(
      context,
      title: 'EVERYTHING PACKED?',
      message: '${lines.length - _packed.length} item${lines.length - _packed.length == 1 ? '' : 's'} not ticked off yet. Mark ready anyway?',
      cancelLabel: 'Keep packing',
      confirmLabel: 'Mark ready',
      destructive: false,
    );
        if (yes != true) return;
      }
      if (mounted) await act(VendorAction.markReady);
    }

    final paid = vendorPaymentWord(o).contains('Paid');
    final recvText = receive ?? subtotal;
    final mono = CnText.monoCustom(size: 11, line: 16, tracking: 0.2, color: CnColors.onSurfaceVariant);

    return Column(
      children: [
        AccountTopBar(title: title, fallback: '/business/orders'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.md),
            children: [
              // Number and status.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      // A break is allowed after each hyphen (a zero-width space), so a
                      // long number wraps as "#ORD-20261204-" / "92AEAA2F", not mid-code.
                      child: Text(orderNumberOf(o).replaceAll('-', '-​'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.antonCustom(size: 36, line: 40, color: CnColors.primary)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isNew ? CnColors.secondaryContainer : CnColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                        border: isNew ? null : Border.all(color: CnColors.outlineVariant),
                      ),
                      child: Text(isNew ? 'New' : vendorStatusWord(o),
                          style: CnText.labelMd.copyWith(color: CnColors.primaryContainer)),
                    ),
                  ),
                ],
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
              if (preparing)
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text('ITEMS TO PACK',
                                  style: CnText.antonCustom(size: 22, line: 26, color: CnColors.primary)),
                            ),
                          ),
                          Text('${_packed.length} of ${lines.length} Packed',
                              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (final (i, l) in lines.indexed)
                        _PackRow(
                          line: l,
                          checked: _packed.contains(i),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _packed.contains(i) ? _packed.remove(i) : _packed.add(i));
                          },
                        ),
                    ],
                  ),
                )
              else
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text('ITEMS',
                            style: CnText.antonCustom(size: 22, line: 26, color: CnColors.primary)),
                      ),
                      const SizedBox(height: 8),
                      for (final (i, item) in ((o['items'] as List?) ?? const []).indexed) ...[
                        if (i > 0) const Divider(height: 20, color: CnColors.outlineVariant),
                        _ItemRow(item: item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{}),
                      ],
                    ],
                  ),
                ),
              if (note != null) ...[
                const SizedBox(height: 12),
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CUSTOMER NOTE', style: mono),
                      const SizedBox(height: 6),
                      Text(note, style: CnText.bodyLg.copyWith(color: CnColors.primary)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(receive != null ? 'YOU RECEIVE' : 'TOTAL', style: mono),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(rwf(recvText),
                                    style: CnText.antonCustom(size: 26, line: 30, color: CnColors.primary)),
                              ),
                            ),
                            Text('Subtotal (${unitsOf(o)} ${unitsOf(o) == 1 ? 'item' : 'items'}) ${rwf(subtotal)}',
                                style: CnText.labelSm.copyWith(
                                    color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                    ),
                    if (!delivery) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('PICKUP WINDOW', style: mono),
                              const SizedBox(height: 4),
                              Text(window == null ? 'No time set' : windowSentence(window, now),
                                  style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                              if (closes != null)
                                Text(closes,
                                    style: CnText.labelSm.copyWith(
                                        color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!delivery && status == 'ready_for_pickup' && pickupCodeOf(o) != null) ...[
                const SizedBox(height: 12),
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PICKUP CODE', style: mono),
                      const SizedBox(height: 4),
                      Text(pickupCodeOf(o)!,
                          style: CnText.antonCustom(size: 40, line: 46, tracking: 0.12, color: CnColors.primary)),
                      const SizedBox(height: 2),
                      Text('Customer shows this code to collect.',
                          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
              if (delivery) ...[
                const SizedBox(height: 12),
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('DELIVERY', style: mono),
                      const SizedBox(height: 6),
                      Text(deliveryAddress(o) ?? 'Delivery address not given',
                          style: CnText.titleSm.copyWith(color: CnColors.primary)),
                      if (recipientName(o) != null || recipientPhone(o) != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text('Who receives it',
                                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                [if (recipientName(o) != null) recipientName(o)!, if (recipientPhone(o) != null) recipientPhone(o)!].join(' • '),
                                textAlign: TextAlign.end,
                                style: CnText.bodyMd.copyWith(color: CnColors.primary),
                              ),
                            ),
                          ],
                        ),
                        if (recipientPhone(o) != null) ...[
                          const SizedBox(height: 10),
                          CnButton.filled(
                            label: 'Call recipient',
                            height: 44,
                            background: CnColors.surfaceContainerLow,
                            foreground: CnColors.primary,
                            border: CnColors.outlineVariant,
                            shadow: const [],
                            textStyle: CnText.labelMd.copyWith(fontWeight: FontWeight.w700),
                            onPressed: () => AppLinks.open('tel:${recipientPhone(o)!.replaceAll(' ', '')}'),
                          ),
                        ],
                      ],
                      if (courierReference(o) != null) ...[
                        const SizedBox(height: 12),
                        Text('COURIER BOOKING', style: mono),
                        const SizedBox(height: 2),
                        Text(courierReference(o)!, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                        const SizedBox(height: 6),
                        Text(
                          'ChopNow marks this order delivered once the rider hands it over. Delivery help line: ${ref.watch(platformSettingsProvider).maybeWhen(data: (s) => s.courierHelpPhone, orElse: () => defaultCourierHelpPhone)}',
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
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
                                decoration: const BoxDecoration(color: CnColors.surfaceContainerLow, shape: BoxShape.circle),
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
                    Expanded(
                      child: Text(paymentMethodWord(o), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: paid ? CnColors.surfaceContainerLow : CnColors.secondaryContainer,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(
                        paid ? 'Paid' : vendorPaymentWord(o),
                        style: CnText.labelMd.copyWith(color: CnColors.primaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (primary.isNotEmpty || secondary.isNotEmpty)
          DecoratedBox(
            decoration: const BoxDecoration(
              color: CnColors.surface,
              border: Border(top: BorderSide(color: CnColors.outlineVariant)),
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
                          trailing: Symbols.arrow_forward,
                          onPressed: () => a == VendorAction.markReady ? markReady() : act(a),
                        )
                      else
                        CnButton.outlined(
                          label: vendorActionLabel(a),
                          onPressed: () => act(a),
                        ),
                    ],
                    if (secondary.isNotEmpty) ...[
                      if (primary.isNotEmpty) const SizedBox(height: 10),
                      CnButton.outlined(
                        label: secondary.first == VendorAction.decline ? 'Decline Order' : 'Cancel order',
                        onPressed: () => act(secondary.first),
                      ),
                    ],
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
          border: color == null ? Border.all(color: CnColors.outlineVariant) : null,
        ),
        child: child,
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: checked ? CnColors.primaryContainer : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: CnColors.primaryContainer, width: 2),
                  ),
                  child: checked
                      ? const Icon(Symbols.check, size: 16, color: CnColors.secondaryContainer)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('${line.quantity}x ${line.title}',
                      style: CnText.bodyLg.copyWith(
                          color: CnColors.primary,
                          decoration: checked ? TextDecoration.lineThrough : null)),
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
