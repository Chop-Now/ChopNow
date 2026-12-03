import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../ui/widgets/cn_top_bar.dart';

/// The top bar of the discovery-style inner screens (category, cart, shop,
/// map...): the compact Moringa bar with a back button, the logo and the
/// screen name as a small mono caption.
///
/// [showSearch] and [minimal] are kept so existing screens compile; the design
/// has neither (search lives in the page, the cart opens from Home).
class DiscoveryHeader extends StatelessWidget {
  const DiscoveryHeader({
    super.key,
    required this.title,
    this.back = false,
    this.showSearch = false,
    this.minimal = false,
    this.trailing,
    this.fallbackRoute = '/browse',
  });

  /// Caption under the logo.
  final String title;

  /// Show the white back button.
  final bool back;
  final bool showSearch;
  final bool minimal;

  /// A widget on the right (for example a "Clear cart" link).
  final Widget? trailing;

  /// Where back goes when there is nothing to pop.
  final String fallbackRoute;

  @override
  Widget build(BuildContext context) {
    return CnTopBar(
      caption: title,
      onBack: back
          ? () => context.canPop() ? context.pop() : context.go(fallbackRoute)
          : null,
      trailing: trailing,
    );
  }
}
