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

/// The consumer bottom bar (Stitch): five tabs on a forest-green bar with a
/// rounded top; the selected tab is Now Yellow with a filled icon. Sits at the
/// bottom of the screen, not floating.
///
/// Stitch drew this bar light on a few screens and dark on others; the app
/// uses the dark one everywhere so the bar never changes between screens.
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

  static const double barHeight = 64;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.primary.withValues(alpha: 0.97),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(CnRadius.lg),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2600281C),
            offset: Offset(0, -4),
            blurRadius: 20,
          ),
        ],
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
    final color = selected
        ? CnColors.secondaryContainer
        : CnColors.inverseOnSurface.withValues(alpha: 0.7);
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
            Icon(item.icon, size: 22, fill: selected ? 1 : 0, color: color),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              style: CnText.labelSm.copyWith(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
