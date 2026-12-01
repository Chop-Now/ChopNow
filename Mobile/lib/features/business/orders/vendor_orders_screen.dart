import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/order_helpers.dart';
import '../../../core/utils/vendor_order_view.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../widgets/vendor_kit.dart';
import '../widgets/vendor_order_actions.dart';
import '../widgets/vendor_order_card.dart';

enum _Fulfillment { all, pickup, delivery }

/// Stitch flow 9C: the shop's orders in four tabs, kept live.
class VendorOrdersScreen extends ConsumerStatefulWidget {
  const VendorOrdersScreen({super.key, this.clock = DateTime.now, this.initialTab = OrdersTab.pending});

  final DateTime Function() clock;
  final OrdersTab initialTab;

  @override
  ConsumerState<VendorOrdersScreen> createState() => _VendorOrdersScreenState();
}

class _VendorOrdersScreenState extends ConsumerState<VendorOrdersScreen> {
  final _search = TextEditingController();
  late OrdersTab _tab = widget.initialTab;
  _Fulfillment _filter = _Fulfillment.all;
  bool _tabChosen = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(vendorOrdersProvider);
    await ref.read(vendorOrdersProvider.future);
  }

  Future<void> _filterSheet() async {
    final picked = await showModalBottomSheet<_Fulfillment>(
      context: context,
      useRootNavigator: false,
      backgroundColor: CnColors.surfaceContainerLowest,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter orders', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 8),
              for (final (f, label) in const [
                (_Fulfillment.all, 'All orders'),
                (_Fulfillment.pickup, 'Pickup only'),
                (_Fulfillment.delivery, 'Delivery only'),
              ])
                Semantics(
                  button: true,
                  selected: f == _filter,
                  label: label,
                  excludeSemantics: true,
                  onTap: () => Navigator.pop(ctx, f),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.pop(ctx, f),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(label,
                                style: CnText.bodyMd.copyWith(
                                    color: CnColors.primary,
                                    fontWeight: f == _filter ? FontWeight.w700 : FontWeight.w400)),
                          ),
                          if (f == _filter) const Icon(Symbols.check, color: CnColors.primaryContainer),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(vendorOrderFeedProvider);
    final now = widget.clock();
    final orders = ref.watch(vendorOrdersProvider);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const VendorTopBar(title: 'Orders', subtitle: 'Live sync with your customers'),
          Expanded(
            child: orders.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your orders', onRetry: () => ref.invalidate(vendorOrdersProvider)),
              data: (all) => _body(all, now),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(List<Json> all, DateTime now) {
    final counts = ordersTabCounts(all);
    // Open on the first tab that has something, unless the shop already picked one.
    if (!_tabChosen && widget.initialTab == OrdersTab.pending && counts[OrdersTab.pending] == 0) {
      for (final t in [OrdersTab.preparing, OrdersTab.ready]) {
        if ((counts[t] ?? 0) > 0) {
          _tab = t;
          break;
        }
      }
    }
    var shown = visibleOrders(all, _tab, _search.text);
    if (_filter != _Fulfillment.all) {
      shown = [
        for (final o in shown)
          if (isDeliveryOrder(o) == (_filter == _Fulfillment.delivery)) o,
      ];
    }

    return RefreshIndicator(
      color: CnColors.primaryContainer,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
        children: [
          Container(
            height: 52,
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.full),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              children: [
                const Icon(Symbols.search, size: 22, color: CnColors.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintText: 'Search by order # or customer...',
                      hintStyle: CnText.bodyMd.copyWith(color: CnColors.outline),
                    ),
                  ),
                ),
                if (_search.text.isNotEmpty)
                  Semantics(
                    button: true,
                    label: 'Clear search',
                    excludeSemantics: true,
                    onTap: () => setState(_search.clear),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(_search.clear),
                      child: const SizedBox(width: 44, height: 52, child: Icon(Symbols.close, size: 20, color: CnColors.onSurfaceVariant)),
                    ),
                  ),
                Semantics(
                  button: true,
                  label: 'Filter options',
                  excludeSemantics: true,
                  onTap: _filterSheet,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _filterSheet,
                    child: SizedBox(
                      width: 48,
                      height: 52,
                      child: Icon(Symbols.tune,
                          size: 22, color: _filter == _Fulfillment.all ? CnColors.primary : CnColors.orange),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 48,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in OrdersTab.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: VendorChip(
                        label: t.label,
                        count: counts[t] ?? 0,
                        selected: _tab == t,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _tab = t;
                            _tabChosen = true;
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: CnSpace.sm),
          if (shown.isEmpty)
            _Empty(
              tab: _tab,
              searching: _search.text.trim().isNotEmpty || _filter != _Fulfillment.all,
              onClear: () => setState(() {
                _search.clear();
                _filter = _Fulfillment.all;
              }),
            )
          else
            for (final o in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: VendorOrderCard(
                  order: o,
                  now: now,
                  acceptOpensDetails: true,
                  onAction: (a) => runVendorAction(context, ref, o, a),
                  onOpen: () => context.push('/business/orders/${o['_id'] ?? o['id']}'),
                ),
              ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.tab, required this.searching, required this.onClear});

  final OrdersTab tab;
  final bool searching;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final (icon, title, body) = searching
        ? (Symbols.search_off, 'No orders match', 'Try a different order number, name or filter.')
        : switch (tab) {
            OrdersTab.pending => (Symbols.notifications_active, 'No new orders', 'New orders appear here the moment a customer pays.'),
            OrdersTab.preparing => (Symbols.skillet, 'Nothing to prepare', 'Orders you accept show up here while you get them ready.'),
            OrdersTab.ready => (Symbols.shopping_bag, 'Nothing waiting for pickup', 'Orders you mark ready wait here for the customer.'),
            OrdersTab.history => (Symbols.history, 'No past orders yet', 'Completed and cancelled orders are kept here.'),
          };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(icon, size: 48, color: CnColors.outline),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          if (searching) ...[
            const SizedBox(height: 16),
            CnButton.outlined(label: 'Clear search and filter', expand: false, onPressed: onClear),
          ],
        ],
      ),
    );
  }
}
