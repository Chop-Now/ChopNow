import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/rider_provider.dart';
import '../../../core/utils/order_helpers.dart' show Json;
import '../../../core/utils/rider_delivery.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber, kigaliTime;
import '../../../ui/cn_tokens.dart';
import '../../business/widgets/vendor_kit.dart' show VendorLoadFailed;
import '../../profile/account_kit.dart';
import '../rider_kit.dart';

/// Every delivery the rider has had: the one in progress first, then the rest.
class RiderDeliveriesScreen extends ConsumerWidget {
  const RiderDeliveriesScreen({super.key});

  static String _when(Json d) {
    final t = deliveredAt(d) ?? DateTime.tryParse('${d['createdAt']}');
    if (t == null) return '';
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final k = kigaliTime(t);
    return '${k.day} ${m[k.month - 1]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(riderDeliveriesProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const RiderTopBar(title: 'Deliveries'),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your deliveries', onRetry: () => ref.invalidate(riderDeliveriesProvider)),
              data: (all) {
                if (all.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.all(CnSpace.margin),
                    children: [
                      const SizedBox(height: 80),
                      const Icon(Symbols.local_shipping, size: 48, color: CnColors.outline),
                      const SizedBox(height: 12),
                      Text('No deliveries yet', textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                      const SizedBox(height: 6),
                      Text('Go online from Home to start receiving requests.', textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  );
                }
                final active = activeDelivery(all);
                final rest = [for (final d in all) if (d != active) d];
                return RefreshIndicator(
                  color: CnColors.primaryContainer,
                  onRefresh: () async {
                    ref.invalidate(riderDeliveriesProvider);
                    await ref.read(riderDeliveriesProvider.future);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                    children: [
                      for (final d in [if (active != null) active, ...rest])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _Row(
                            delivery: d,
                            current: d == active,
                            when: _when(d),
                            onTap: d == active ? () => context.push('/rider/deliveries/${idOf(d)}') : null,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.delivery, required this.current, required this.when, required this.onTap});

  final Json delivery;
  final bool current;
  final String when;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = statusOfDelivery(delivery);
    final (word, bg, fg) = switch (s) {
      'delivered' => ('Delivered', CnColors.primaryFixed, CnColors.onPrimaryFixedVariant),
      'cancelled' => ('Cancelled', CnColors.errorContainer, CnColors.onErrorContainer),
      'failed' => ('Failed', CnColors.errorContainer, CnColors.onErrorContainer),
      _ => ('In progress', CnColors.secondaryFixed, CnColors.onSecondaryContainer),
    };
    return Semantics(
      button: onTap != null,
      label: '${routeLabel(delivery)}, $word',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AccountCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(current ? Symbols.local_shipping : Symbols.shopping_bag, size: 24, color: CnColors.primaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(routeLabel(delivery), maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                    Text([orderNumberOfDelivery(delivery), if (when.isNotEmpty) when].where((e) => e.isNotEmpty).join(' • '),
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${groupedNumber(feeOf(delivery))} RWF', style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(CnRadius.full)),
                    child: Text(word, style: CnText.labelSm.copyWith(color: fg)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
