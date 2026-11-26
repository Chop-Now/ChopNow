import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_bottom_nav.dart';

/// The rider app frame (Stitch flow 10): the page and the four-tab bar (Home,
/// Deliveries, Earnings, Profile), in the same dark bar as the other roles.
class RiderShell extends StatelessWidget {
  const RiderShell({super.key, required this.child});

  final Widget child;

  static int indexFor(String location) {
    if (location.startsWith('/rider/deliveries')) return 1;
    if (location.startsWith('/rider/earnings')) return 2;
    if (location.startsWith('/rider/profile')) return 3;
    if (location.startsWith('/rider/dashboard')) return 0;
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final current = indexFor(GoRouterState.of(context).uri.path);
    // Tab switches replace the page stack, so handle the system back gesture here.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (current != 0) {
          context.go('/rider/dashboard');
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: child,
        bottomNavigationBar: CnBottomNav(
          items: kRiderTabs,
          current: current,
          onSelected: (i) => context.go(kRiderTabs[i].path),
        ),
      ),
    );
  }
}
