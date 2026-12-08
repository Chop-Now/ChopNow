import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_bottom_nav.dart';

/// The vendor app frame (Stitch flow 9): the page and the five-tab bar
/// (Home, Listings, Orders, Payouts, More), in the same dark forest bar as
/// the customer app so the two roles feel like one product.
class BusinessShell extends StatelessWidget {
  const BusinessShell({super.key, required this.child});

  final Widget child;

  /// Which tab a page belongs to, or -1 for none (for example the analytics
  /// page, which is opened from More).
  static int indexFor(String location) {
    if (location.startsWith('/business/listings')) return 1;
    if (location.startsWith('/business/orders')) return 2;
    if (location.startsWith('/business/payouts')) return 3;
    if (location.startsWith('/business/more') ||
        location.startsWith('/business/analytics') ||
        location.startsWith('/business/reviews') ||
        location.startsWith('/business/reports')) {
      return 4;
    }
    if (location.startsWith('/business/dashboard')) return 0;
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final current = indexFor(GoRouterState.of(context).uri.path);

    // Tab switches use context.go(), which replaces GoRouter's page stack, so a
    // system back gesture could pop the last page and trip a
    // 'currentConfiguration.isNotEmpty' assertion. Handle back ourselves.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (current != 0) {
          context.go('/business/dashboard');
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: child,
        bottomNavigationBar: CnBottomNav(
          items: kVendorTabs,
          current: current,
          onSelected: (i) => context.go(kVendorTabs[i].path),
        ),
      ),
    );
  }
}
