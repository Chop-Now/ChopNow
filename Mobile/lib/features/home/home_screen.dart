import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../system/system_flows.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/notifications_provider.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_guest_sheet.dart';
import '../../ui/widgets/cn_listing_cards.dart';
import 'discovery_providers.dart';
import 'listing_actions.dart';

export 'discovery_providers.dart';

/// "Good morning" / "Good afternoon" / "Good evening".
String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 17) return 'Good afternoon';
  return 'Good evening';
}

/// The neighbourhood of the person's default address ("Kimironko" from
/// "KG 674 St, Kimironko"), or the first part when there is only one, or null.
String? defaultArea(AppUser? user) {
  if (user == null || user.addresses.isEmpty) return null;
  final a = user.addresses.firstWhere(
    (x) => x.isDefault,
    orElse: () => user.addresses.first,
  );
  final parts = a.street
      .split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return null;
  final area = parts.length > 1 ? parts[1] : parts.first;
  return area.toLowerCase() == 'kigali' ? null : area;
}

/// Home (Stitch: "1. Home"): where you are, a search box, your impact, the
/// categories, deals about to end and everything near you.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.clock = DateTime.now});

  /// Injected so tests can pin "now" (the countdowns depend on it).
  final DateTime Function() clock;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keep the "Ends in 45m" badges honest while the screen stays open.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    // First visit: explain why we want location, then (for a signed-in person)
    // why we want to send notifications, before the phone's own prompts.
    WidgetsBinding.instance.addPostFrameCallback((_) => _askPermissions());
  }

  Future<void> _askPermissions() async {
    if (!mounted) return;
    await maybeShowLocationPrimer(context, ref);
    if (!mounted) return;
    await maybeShowNotificationPrimer(context, ref);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Listing _parse(dynamic raw) => Listing.fromJson(raw as Map<String, dynamic>);

  Future<void> _refresh() async {
    ref.invalidate(listingsProvider);
    ref.invalidate(currentPositionProvider);
    try {
      await ref.read(listingsProvider.future);
    } catch (_) {}
  }

  void _open(Listing l) => context.push('/listings/${l.id}');

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final auth = ref.watch(authProvider);
    final user = auth is AuthAuthenticated ? auth.user : null;
    final async = ref.watch(filteredListingsProvider);
    final favourites = ref.watch(favouriteIdsProvider);
    final selected = ref.watch(selectedCategoryProvider);
    final noLocation = ref.watch(currentPositionProvider).maybeWhen(
          data: (p) => p == null,
          orElse: () => false,
        );

    final name = user?.firstName.trim() ?? '';
    final greeting =
        name.isEmpty ? '${greetingFor(now)} \u{1F44B}' : '${greetingFor(now)}, $name \u{1F44B}';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: Column(
          children: [
            _HomeHeader(user: user),
            Expanded(
              child: RefreshIndicator(
                color: CnColors.primary,
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CnSpace.margin,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting,
                            style: CnText.displayMd.copyWith(
                              color: CnColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ready to rescue good food today?',
                            style: CnText.bodyMd.copyWith(
                              color: CnColors.onSurfaceVariant,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: CnSpace.lg),
                          _SearchRow(
                            onSearch: () => context.push('/search'),
                            onFilter: () =>
                                context.push('/search', extra: 'filters'),
                          ),
                          const SizedBox(height: CnSpace.lg),
                          _ImpactBanner(onTap: () => context.go('/impact')),
                          const SizedBox(height: CnSpace.lg),
                          Text(
                            'Categories',
                            style: CnText.headlineMd.copyWith(
                              color: CnColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    _CategoryChips(
                      selected: selected,
                      onSelected: (label) => ref
                          .read(selectedCategoryProvider.notifier)
                          .state = selected == label ? 'All' : label,
                    ),
                    const SizedBox(height: CnSpace.lg),
                    ...async.when(
                      loading: () => [const _HomeSkeleton()],
                      error: (_, __) => [
                        _HomeError(onRetry: _refresh),
                      ],
                      data: (raw) => _sections(
                        context,
                        raw.map(_parse).toList(),
                        now: now,
                        favourites: favourites,
                        noLocation: noLocation,
                        categoryActive: selected != 'All',
                        area: defaultArea(user) ?? 'Kigali',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    List<Listing> all, {
    required DateTime now,
    required Set<String> favourites,
    required bool noLocation,
    required bool categoryActive,
    required String area,
  }) {
    if (all.isEmpty) {
      return [
        _HomeEmpty(
          filtered: categoryActive,
          onReset: () =>
              ref.read(selectedCategoryProvider.notifier).state = 'All',
          onBrowse: () => context.go('/browse'),
        ),
      ];
    }

    final ending = all.where((l) => l.endsSoon(now)).toList()
      ..sort((a, b) => a.endsAt!.compareTo(b.endsAt!));
    final endingShown = ending.take(8).toList();

    final near = [...all];
    if (!noLocation) {
      near.sort((a, b) {
        final da = a.distance, db = b.distance;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    }
    final nearShown = near.take(10).toList();

    return [
      if (endingShown.isNotEmpty) ...[
        _SectionTitle(
          icon: Symbols.timer,
          iconColor: CnColors.tertiaryContainer,
          title: 'Ending soon',
          trailing: CnInlineLink(
            label: 'See all',
            color: CnColors.secondary,
            style: CnText.labelMd,
            onTap: () => context.go('/browse'),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(
            horizontal: CnSpace.margin,
            vertical: 4,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final l in endingShown) ...[
                  CnDealCard(
                    listing: l,
                    now: now,
                    favourite: favourites.contains(l.id),
                    onTap: () => _open(l),
                    onFavourite: () => toggleListingFavourite(context, ref, l),
                    onAdd: () => addListingToCart(context, ref, l),
                  ),
                  if (l != endingShown.last) const SizedBox(width: 16),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: CnSpace.lg),
      ],
      _SectionTitle(
        icon: Symbols.near_me,
        iconColor: CnColors.primary,
        title: 'Near you',
        trailing: Flexible(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: noLocation ? () => context.push('/location/off') : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: noLocation ? 44 : 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  noLocation ? 'Location is off' : '$area area',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.labelSm.copyWith(
                    color: noLocation ? CnColors.secondary : CnColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                    decoration: noLocation ? TextDecoration.underline : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      if (noLocation)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CnSpace.margin,
            6,
            CnSpace.margin,
            0,
          ),
          child: Text(
            'Turn on location to see how far each deal is.',
            style: CnText.labelMd.copyWith(
              color: CnColors.onSurfaceVariant,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
        child: Column(
          children: [
            for (final l in nearShown) ...[
              CnNearbyCard(
                listing: l,
                onTap: () => _open(l),
                onAdd: () => addListingToCart(context, ref, l),
              ),
              const SizedBox(height: 14),
            ],
            if (near.length > nearShown.length)
              CnButton.outlined(
                label: 'See all ${near.length} deals',
                onPressed: () => context.go('/browse'),
              ),
          ],
        ),
      ),
    ];
  }
}

// ── Header ─────────────────────────────────────────────────────────────────────
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.user});

  final AppUser? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartCount = ref.watch(cartCountProvider);
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final signedIn = user != null;
    final area = defaultArea(user);
    final where = area == null ? 'Kigali' : '$area, Kigali';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.97),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            offset: Offset(0, 1),
            blurRadius: 8,
          ),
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
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      button: true,
                      label: 'Select neighbourhood location',
                      excludeSemantics: true,
                      onTap: () => signedIn
                          ? context.push('/profile/addresses')
                          : showGuestPrompt(
                              context,
                              title: 'Log in to set your location',
                            ),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => signedIn
                            ? context.push('/profile/addresses')
                            : showGuestPrompt(
                                context,
                                title: 'Log in to set your location',
                              ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Symbols.location_on,
                                size: 22,
                                color: CnColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'DELIVER TO',
                                      style: CnText.labelSm.copyWith(
                                        color: CnColors.onSurfaceVariant,
                                        fontSize: 10,
                                        height: 1.2,
                                        letterSpacing: 0.05 * 11,
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            where,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: CnText.titleSm.copyWith(
                                              color: CnColors.onSurface,
                                              fontSize: 15,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Symbols.keyboard_arrow_down,
                                          size: 18,
                                          color: CnColors.onSurfaceVariant,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _HeaderIcon(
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
                _HeaderIcon(
                  icon: Symbols.shopping_bag,
                  label: cartCount == 0
                      ? 'Cart'
                      : 'Cart ($cartCount ${cartCount == 1 ? 'item' : 'items'})',
                  badge: cartCount,
                  onTap: () => signedIn
                      ? context.push('/cart')
                      : showGuestPrompt(context),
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

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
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

// ── Search, impact, categories ────────────────────────────────────────────────
class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.onSearch, required this.onFilter});

  final VoidCallback onSearch;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Search bakeries, meals and groceries',
            excludeSemantics: true,
            onTap: onSearch,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSearch,
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  boxShadow: CnShadow.sm,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Symbols.search,
                      size: 22,
                      color: CnColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Search bakeries, meals and groceries',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodyMd.copyWith(
                          color: CnColors.onSurfaceVariant
                              .withValues(alpha: 0.7),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Filter listings',
          excludeSemantics: true,
          onTap: onFilter,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onFilter,
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: CnColors.surfaceContainerLowest,
                shape: BoxShape.circle,
                boxShadow: CnShadow.sm,
              ),
              child: const Icon(Symbols.tune, size: 22, color: CnColors.primary),
            ),
          ),
        ),
      ],
    );
  }
}

class _ImpactBanner extends StatelessWidget {
  const _ImpactBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'See your impact. Your meals rescued and food saved',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CnColors.primaryContainer,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            boxShadow: CnShadow.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Symbols.eco,
                  size: 24,
                  color: CnColors.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'See your impact',
                      style: CnText.titleSm.copyWith(
                        color: CnColors.surfaceContainerLowest,
                      ),
                    ),
                    Text(
                      'Your meals rescued and food saved',
                      style: CnText.labelSm.copyWith(
                        color: CnColors.surfaceVariant.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: CnColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Symbols.arrow_forward,
                  size: 20,
                  color: CnColors.surfaceContainerLowest,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: CnSpace.margin,
        vertical: 4,
      ),
      child: Row(
        children: [
          for (final c in kCategoryChips) ...[
            _Chip(
              emoji: c.emoji,
              label: c.label,
              selected: selected == c.label,
              onTap: () => onSelected(c.label),
            ),
            if (c != kCategoryChips.last) const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? CnColors.primary : CnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 16, height: 1)),
              const SizedBox(width: 8),
              Text(
                label,
                style: CnText.labelMd.copyWith(
                  color: selected
                      ? CnColors.secondaryContainer
                      : CnColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: Row(
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 6),
          Text(
            title,
            style: CnText.headlineMd.copyWith(
              color: CnColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          trailing,
        ],
      ),
    );
  }
}

// ── States ─────────────────────────────────────────────────────────────────────
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget block(double h, {double? w}) => Container(
          height: h,
          width: w,
          decoration: BoxDecoration(
            color: CnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            block(22, w: 140),
            const SizedBox(height: 12),
            Row(children: [Expanded(child: block(250)), const SizedBox(width: 16), block(250, w: 60)]),
            const SizedBox(height: 24),
            block(22, w: 110),
            const SizedBox(height: 12),
            block(150),
            const SizedBox(height: 14),
            block(150),
          ],
        ),
      ),
    );
  }
}

class _HomeError extends StatelessWidget {
  const _HomeError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: Column(
        children: [
          const SizedBox(height: 24),
          const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
          const SizedBox(height: 12),
          Text(
            'We could not load deals',
            style: CnText.headlineMd.copyWith(color: CnColors.primary),
          ),
          const SizedBox(height: 4),
          Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          CnButton.cta(label: 'Try again', onPressed: onRetry),
        ],
      ),
    );
  }
}

class _HomeEmpty extends StatelessWidget {
  const _HomeEmpty({
    required this.filtered,
    required this.onReset,
    required this.onBrowse,
  });

  final bool filtered;
  final VoidCallback onReset;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: Column(
        children: [
          const SizedBox(height: 24),
          const Icon(Symbols.shopping_basket, size: 48, color: CnColors.outline),
          const SizedBox(height: 12),
          Text(
            filtered ? 'Nothing in this category' : 'No deals right now',
            style: CnText.headlineMd.copyWith(color: CnColors.primary),
          ),
          const SizedBox(height: 4),
          Text(
            filtered
                ? 'Try another category to see more surplus food.'
                : 'New surplus food is posted every day. Check back soon.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          CnButton.cta(
            label: filtered ? 'Show all deals' : 'Browse shops',
            onPressed: filtered ? onReset : onBrowse,
          ),
        ],
      ),
    );
  }
}
