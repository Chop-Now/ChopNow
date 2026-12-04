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
import '../../../ui/widgets/cn_sheet.dart';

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
    final picked = await showCnChoiceSheet<_Fulfillment>(
      context,
      title: 'Filter orders',
      options: const [
        (_Fulfillment.all, 'All orders'),
        (_Fulfillment.pickup, 'Pickup only'),
        (_Fulfillment.delivery, 'Delivery only'),
      ],
      selected: _filter,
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
          VendorTopBar(
            title: 'Orders',
            onFilter: _filterSheet,
            filterActive: _filter != _Fulfillment.all,
            search: VendorSearchBar(
              controller: _search,
              hint: 'Search by order # or customer...',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: orders.when(
              // A background re-read (new order, 45 s poll) keeps what is on screen.
              skipLoadingOnReload: true,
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

    return Column(
      children: [
        VendorTabs(
          labels: [for (final t in OrdersTab.values) t.label],
          counts: [for (final t in OrdersTab.values) counts[t] ?? 0],
          selected: OrdersTab.values.indexOf(_tab),
          onSelect: (i) {
            HapticFeedback.selectionClick();
            setState(() {
              _tab = OrdersTab.values[i];
              _tabChosen = true;
            });
          },
        ),
        Expanded(
          child: RefreshIndicator(
            color: CnColors.primaryContainer,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnSpace.margin - 4, CnSpace.md, CnSpace.margin - 4, CnSpace.xl),
              children: [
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
          ),
        ),
      ],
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: CnColors.hairline),
      ),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(color: CnColors.surfaceContainerLow, shape: BoxShape.circle),
            child: Icon(icon, size: 46, color: CnColors.primaryContainer),
          ),
          const SizedBox(height: 16),
          Text(title.toUpperCase(),
              textAlign: TextAlign.center,
              style: CnText.antonCustom(size: 30, line: 32, color: CnColors.primaryContainer)),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant)),
          if (searching) ...[
            const SizedBox(height: 16),
            CnButton.outlined(label: 'Clear search and filter', expand: false, onPressed: onClear),
          ],
        ],
      ),
    );
  }
}
