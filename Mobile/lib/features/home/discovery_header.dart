import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/notifications_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_guest_sheet.dart';
import 'home_screen.dart' show defaultArea;

/// The top bar of the discovery screens (Browse, Favourites, category and
/// vendor pages).
///
///  - Browse / Favourites: a location pill and the screen name.
///  - A category or a vendor: a back arrow and the title.
///
/// On the right: search or the bell, the cart bag with its count, and the
/// profile circle (or a log-in circle for a signed-out visitor).
class DiscoveryHeader extends ConsumerWidget {
  const DiscoveryHeader({
    super.key,
    required this.title,
    this.back = false,
    this.showSearch = false,
    this.minimal = false,
  });

  final String title;

  /// Back arrow + title instead of the location pill.
  final bool back;

  /// A search icon instead of the bell.
  final bool showSearch;

  /// Only the profile circle on the right (the cart screen itself).
  final bool minimal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth is AuthAuthenticated ? auth.user : null;
    final signedIn = user != null;
    final cartCount = ref.watch(cartCountProvider);
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final area = defaultArea(user);
    final where = area == null ? 'Kigali' : '$area, Kigali';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.95),
        boxShadow: const [
          BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 8),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            child: Row(
              children: [
                Expanded(
                  child: back
                      ? Row(
                          children: [
                            _IconBtn(
                              icon: Symbols.arrow_back,
                              label: 'Go back',
                              onTap: () => context.canPop()
                                  ? context.pop()
                                  : context.go('/browse'),
                            ),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.headlineMd
                                    .copyWith(color: CnColors.onSurface),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Flexible(
                              child: _LocationPill(
                                label: where,
                                onTap: () => signedIn
                                    ? context.push('/profile/addresses')
                                    : showGuestPrompt(
                                        context,
                                        title: 'Log in to set your location',
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.labelMd
                                    .copyWith(color: CnColors.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                ),
                if (minimal)
                  const SizedBox.shrink()
                else if (showSearch)
                  _IconBtn(
                    icon: Symbols.search,
                    label: 'Search',
                    onTap: () => context.push('/search'),
                  )
                else
                  _IconBtn(
                    icon: Symbols.notifications,
                    label: 'Notifications',
                    dot: unread > 0,
                    onTap: () => signedIn
                        ? context.push('/notifications')
                        : showGuestPrompt(
                            context,
                            title: 'Log in to see notifications',
                          ),
                  ),
                if (!minimal)
                _IconBtn(
                  icon: Symbols.shopping_bag,
                  label: cartCount == 0
                      ? 'Cart'
                      : 'Cart ($cartCount ${cartCount == 1 ? 'item' : 'items'})',
                  badge: cartCount,
                  onTap: () =>
                      signedIn ? context.push('/cart') : showGuestPrompt(context),
                ),
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: signedIn ? 'Profile' : 'Log in',
                  excludeSemantics: true,
                  onTap: () =>
                      signedIn ? context.go('/profile') : context.go('/auth/login'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => signedIn
                        ? context.go('/profile')
                        : context.go('/auth/login'),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: CnColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Symbols.person,
                        size: 18,
                        color: CnColors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationPill extends StatelessWidget {
  const _LocationPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Select neighbourhood location',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.location_on, size: 20, color: CnColors.secondary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.labelMd.copyWith(color: CnColors.onSurface),
                ),
              ),
              const Icon(
                Symbols.keyboard_arrow_down,
                size: 18,
                color: CnColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.dot = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 24, color: CnColors.onSurface),
              if (badge > 0)
                Positioned(
                  top: 6,
                  right: 4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: CnColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: CnText.labelSm.copyWith(
                        fontSize: 10,
                        height: 1,
                        color: CnColors.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
              if (dot)
                Positioned(
                  top: 10,
                  right: 11,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: CnColors.orange,
                      shape: BoxShape.circle,
                      border: Border.all(color: CnColors.surface, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
