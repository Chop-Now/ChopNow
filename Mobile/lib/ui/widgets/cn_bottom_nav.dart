import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

class CnNavItem {
  const CnNavItem(this.label, this.icon, this.path);
  final String label;
  final IconData icon;
  final String path;
}

/// The bottom bar (design): a white bar with a hairline top border and five
/// tabs. The selected tab is Moringa and bold with a short Now Yellow
/// underline; the others are grey-green. Sits at the bottom of the screen
/// (inside the safe area), not floating. Same bar for customer, vendor and
/// rider so it never changes between screens.
class CnBottomNav extends StatelessWidget {
  const CnBottomNav({
    super.key,
    required this.items,
    required this.current,
    required this.onSelected,
  });

  final List<CnNavItem> items;
  final int current;
  final ValueChanged<int> onSelected;

  static const double barHeight = 68;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: CnColors.outlineVariant, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: barHeight,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _Tab(
                    item: items[i],
                    selected: i == current,
                    onTap: () {
                      if (i != current) HapticFeedback.selectionClick();
                      onSelected(i);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.selected, required this.onTap});

  final CnNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? CnColors.primaryContainer : CnColors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              item.icon,
              size: 26,
              weight: selected ? 600 : 400,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              style: CnText.custom(
                size: 12,
                line: 16,
                weight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              width: selected ? 22 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: CnColors.secondaryContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The default tabs of the consumer app.
const List<CnNavItem> kConsumerTabs = [
  CnNavItem('Home', Symbols.home, '/home'),
  CnNavItem('Browse', Symbols.explore, '/browse'),
  CnNavItem('Orders', Symbols.receipt_long, '/orders'),
  CnNavItem('Impact', Symbols.eco, '/impact'),
  CnNavItem('Profile', Symbols.person, '/profile'),
];

/// The rider bottom bar (Stitch flow 10): Home, Deliveries, Earnings, Profile.
const List<CnNavItem> kRiderTabs = [
  CnNavItem('Home', Symbols.two_wheeler, '/rider/dashboard'),
  CnNavItem('Deliveries', Symbols.local_shipping, '/rider/deliveries'),
  CnNavItem('Earnings', Symbols.payments, '/rider/earnings'),
  CnNavItem('Profile', Symbols.account_circle, '/rider/profile'),
];

/// The vendor bottom bar (Stitch flow 9): Home, Listings, Orders, Payouts, More.
const List<CnNavItem> kVendorTabs = [
  CnNavItem('Home', Symbols.dashboard, '/business/dashboard'),
  CnNavItem('Listings', Symbols.inventory_2, '/business/listings'),
  CnNavItem('Orders', Symbols.receipt_long, '/business/orders'),
  CnNavItem('Payouts', Symbols.payments, '/business/payouts'),
  CnNavItem('More', Symbols.more_horiz, '/business/more'),
];
