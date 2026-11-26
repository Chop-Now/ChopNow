import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_bottom_nav.dart';

/// The consumer app frame: the page, and the five-tab bar from the design
/// (Home, Browse, Orders, Impact, Profile). The cart is opened from the
/// header bag icon, not from a tab, so on /cart no tab is highlighted.
class ConsumerShell extends StatelessWidget {
  final Widget child;
  const ConsumerShell({super.key, required this.child});

  /// Which tab the current page belongs to, or -1 for none.
  static int indexFor(String location) {
    if (location.startsWith('/browse')) return 1;
    if (location.startsWith('/orders')) return 2;
    if (location.startsWith('/impact')) return 3;
    if (location.startsWith('/profile')) return 4;
    if (location.startsWith('/home')) return 0;
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final current = indexFor(GoRouterState.of(context).uri.path);

    // Tab switches use context.go(), which replaces GoRouter's whole page
    // stack rather than pushing - so a bottom-nav tab is frequently the only
    // page GoRouter knows about. A system back gesture (iOS edge-swipe,
    // Android back button) reaching GoRouter's own pop with nothing left to
    // pop to crashes with a 'currentConfiguration.isNotEmpty' assertion.
    // Block that here and handle it ourselves instead.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (current != 0) {
          context.go('/home');
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: child,
        bottomNavigationBar: CnBottomNav(
          items: kConsumerTabs,
          current: current,
          onSelected: (i) => context.go(kConsumerTabs[i].path),
        ),
      ),
    );
  }
}
