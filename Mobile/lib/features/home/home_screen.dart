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
import '../../ui/widgets/cn_logo.dart';
import 'discovery_providers.dart';
import 'listing_actions.dart';
import 'listing_collection.dart';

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

/// Home (design C1): a Moringa header with where you are and the search box,
/// the "Ready to rescue good food today?" headline, a location note, your
/// impact, the categories, deals about to end and everything near you.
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: RefreshIndicator(
          color: CnColors.primary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              _HomeHeader(user: user),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4,
                  22,
                  CnSpace.margin - 4,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greetingFor(now).toUpperCase(),
                      style: CnText.monoCustom(
                        size: 11,
                        line: 14,
                        tracking: 0.2,
                        color: CnColors.tertiaryContainer,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'READY TO RESCUE GOOD FOOD TODAY?',
                      style: CnText.antonCustom(
                        size: 36,
                        line: 34,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                    if (noLocation) ...[
                      const SizedBox(height: 22),
                      _LocationNote(
                        onTap: () => context.push('/location/off'),
                      ),
                    ],
                    const SizedBox(height: 22),
                    _ImpactBanner(onTap: () => context.go('/impact')),
                    const SizedBox(height: 22),
                  ],
                ),
              ),
              _CategoryChips(
                selected: selected,
                onSelected: (label) =>
                    ref.read(selectedCategoryProvider.notifier).state =
                        label == 'All' || selected == label ? 'All' : label,
              ),
              const SizedBox(height: 24),
              ...async.when(
                loading: () => [const _HomeSkeleton()],
                error: (_, __) => [_HomeError(onRetry: _refresh)],
                data: (raw) => _sections(
                  context,
                  raw.map(_parse).toList(),
                  now: now,
                  favourites: favourites,
                  noLocation: noLocation,
                  categoryActive: selected != 'All',
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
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
          title: 'Ending soon',
          linkLabel: 'See all',
          onLink: () => context.go('/browse'),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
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
                  if (l != endingShown.last) const SizedBox(width: 14),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
      ],
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  // "Near you" only when the server measured a distance; with no
                  // location (or nothing nearby) these are simply the deals on now.
                  nearShown.any((l) => l.distance != null)
                      ? 'NEAR YOU'
                      : 'ON OFFER NOW',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.antonCustom(
                    size: 28,
                    line: 30,
                    color: CnColors.primaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const CnLayoutToggle(),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
        child: CnListingCollection(
          listings: nearShown,
          now: now,
          favourites: favourites,
          onFavourite: (l) => toggleListingFavourite(context, ref, l),
          onOpen: _open,
          onAdd: (l) => addListingToCart(context, ref, l),
        ),
      ),
      if (near.length > nearShown.length || near.length > 3) ...[
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
          child: CnButton.outlined(
            label: 'See all ${near.length} deals',
            trailing: Symbols.arrow_forward,
            onPressed: () => context.go('/browse'),
          ),
        ),
      ],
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
    final initials = user == null
        ? ''
        : '${user!.firstName.trim().isEmpty ? '' : user!.firstName.trim()[0]}'
                '${user!.lastName.trim().isEmpty ? '' : user!.lastName.trim()[0]}'
            .toUpperCase();
    final insetTop = MediaQuery.of(context).padding.top;

    void toLocation() => signedIn
        ? context.push('/profile/addresses')
        : showGuestPrompt(context, title: 'Log in to set your location');

    return ColoredBox(
      color: CnColors.forest,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          CnSpace.margin - 4,
          insetTop + (insetTop > 0 ? 8 : 13),
          CnSpace.margin - 4,
          20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child:
                          CnLogoLockup(fontSize: 24, textColor: Colors.white),
                    ),
                  ),
                ),
                _HeaderCircle(
                  icon: Symbols.notifications,
                  label: 'Notifications',
                  badge: unread,
                  onTap: () => signedIn
                      ? context.push('/notifications')
                      : showGuestPrompt(
                          context,
                          title: 'Log in to see notifications',
                        ),
                ),
                const SizedBox(width: 10),
                _HeaderCircle(
                  icon: Symbols.shopping_bag,
                  label: cartCount == 0
                      ? 'Cart'
                      : 'Cart ($cartCount ${cartCount == 1 ? 'item' : 'items'})',
                  badge: cartCount,
                  onTap: () => signedIn
                      ? context.push('/cart')
                      : showGuestPrompt(context),
                ),
                const SizedBox(width: 10),
                Semantics(
                  button: true,
                  label: signedIn ? 'Profile' : 'Log in',
                  excludeSemantics: true,
                  onTap: () => signedIn
                      ? context.go('/profile')
                      : context.go('/auth/login'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => signedIn
                        ? context.go('/profile')
                        : context.go('/auth/login'),
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: CnColors.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: initials.isEmpty
                          ? const Icon(
                              Symbols.person,
                              size: 22,
                              color: CnColors.primaryContainer,
                            )
                          : Text(
                              initials,
                              style: CnText.antonCustom(
                                size: 18,
                                line: 20,
                                color: CnColors.primaryContainer,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Semantics(
              button: true,
              label: 'Select neighbourhood location',
              excludeSemantics: true,
              onTap: toLocation,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: toLocation,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Symbols.location_on,
                      size: 26,
                      weight: 500,
                      color: CnColors.secondaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DELIVER TO',
                            style: CnText.monoCustom(
                              size: 11,
                              line: 14,
                              tracking: 0.2,
                              color: CnColors.secondaryContainer,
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
                                  style: CnText.custom(
                                    size: 20,
                                    line: 26,
                                    weight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Symbols.keyboard_arrow_down,
                                size: 22,
                                color: Colors.white,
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
            const SizedBox(height: 14),
            _SearchRow(
              onSearch: () => context.push('/search'),
              onFilter: () => context.push('/search', extra: 'filters'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 44px outlined circle with an icon and an optional yellow count badge.
class _HeaderCircle extends StatelessWidget {
  const _HeaderCircle({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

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
          width: 48,
          height: 48,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CnColors.inverseOnSurface.withValues(alpha: 0.28),
                  ),
                ),
                child: Icon(icon, size: 22, color: CnColors.inverseOnSurface),
              ),
              if (badge > 0)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: CnColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: CnText.custom(
                        size: 12,
                        line: 14,
                        weight: FontWeight.w700,
                        color: CnColors.primaryContainer,
                      ),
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

// ── Search, notes, impact, categories ─────────────────────────────────────────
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
            label: 'Search food and shops',
            excludeSemantics: true,
            onTap: onSearch,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSearch,
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.md),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Symbols.search,
                      size: 24,
                      color: CnColors.primaryContainer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Search food and shops',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodyLg.copyWith(
                          color: CnColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: 'Filter listings',
          excludeSemantics: true,
          onTap: onFilter,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onFilter,
            child: Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                color: CnColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Symbols.tune,
                size: 24,
                color: CnColors.primaryContainer,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Location is off." note with a dashed Pepper outline (design C1).
class _LocationNote extends StatelessWidget {
  const _LocationNote({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Location is off. Turn on location to see how far each deal is.',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          painter: const _DashedRRect(
            color: CnColors.tertiaryContainer,
            radius: CnRadius.md,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                const Icon(
                  Symbols.location_on,
                  size: 24,
                  color: CnColors.tertiaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: CnText.custom(
                        size: 16,
                        line: 22,
                        color: CnColors.primaryContainer,
                      ),
                      children: [
                        TextSpan(
                          text: 'Location is off.',
                          style: CnText.custom(
                            size: 16,
                            line: 22,
                            weight: FontWeight.w700,
                            color: CnColors.primaryContainer,
                          ),
                        ),
                        const TextSpan(
                          text:
                              ' Turn on location to see how far each deal is.',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Symbols.chevron_right,
                  size: 24,
                  color: CnColors.primaryContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  const _DashedRRect({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).deflate(0.75);
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) =>
      old.color != color || old.radius != radius;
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
          padding: const EdgeInsets.fromLTRB(14, 18, 18, 18),
          decoration: BoxDecoration(
            color: CnColors.secondaryContainer,
            borderRadius: BorderRadius.circular(CnRadius.xl - 4),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: CnColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Symbols.eco,
                  size: 30,
                  color: CnColors.secondaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SEE YOUR IMPACT',
                      style: CnText.antonCustom(
                        size: 26,
                        line: 28,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                    Text(
                      'Your meals rescued and food saved',
                      style: CnText.custom(
                        size: 16,
                        line: 22,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Symbols.arrow_forward,
                size: 26,
                color: CnColors.primaryContainer,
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
    final labels = ['All', for (final c in kCategoryChips) c.label];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
      child: Row(
        children: [
          for (final label in labels) ...[
            _Chip(
              label: label,
              selected: selected == label,
              onTap: () => onSelected(label),
            ),
            if (label != labels.last) const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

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
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? CnColors.primaryContainer
                : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: Border.all(
              color: selected
                  ? CnColors.primaryContainer
                  : CnColors.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: CnText.custom(
              size: 16,
              line: 20,
              weight: FontWeight.w600,
              color: selected ? Colors.white : CnColors.primaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.linkLabel,
    required this.onLink,
  });

  final String title;
  final String linkLabel;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CnText.antonCustom(
                size: 28,
                line: 30,
                color: CnColors.primaryContainer,
              ),
            ),
          ),
          CnInlineLink(
            label: linkLabel,
            style: CnText.custom(
              size: 16,
              line: 20,
              weight: FontWeight.w700,
            ).copyWith(decoration: TextDecoration.underline),
            onTap: onLink,
          ),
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
            color: CnColors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Same shape as the loaded "Near you" section (a two-column grid),
            // so the page does not change layout when the deals arrive.
            block(34, w: 150),
            const SizedBox(height: 18),
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              Row(children: [
                Expanded(child: block(300)),
                const SizedBox(width: 12),
                Expanded(child: block(300)),
              ]),
            ],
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
            'WE COULD NOT LOAD DEALS',
            textAlign: TextAlign.center,
            style: CnText.antonCustom(
              size: 26,
              line: 28,
              color: CnColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 8),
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
          const Icon(Symbols.shopping_basket,
              size: 48, color: CnColors.outline),
          const SizedBox(height: 12),
          Text(
            filtered ? 'NOTHING IN THIS CATEGORY' : 'NO DEALS RIGHT NOW',
            textAlign: TextAlign.center,
            style: CnText.antonCustom(
              size: 26,
              line: 28,
              color: CnColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 8),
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
