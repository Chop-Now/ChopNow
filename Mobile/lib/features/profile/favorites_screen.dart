import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/favorites_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_listing_cards.dart';
import '../home/discovery_header.dart';
import '../home/discovery_providers.dart';
import '../home/listing_actions.dart';

/// Favourites (Stitch: "Favourites" and "Favourites - empty"): the deals
/// someone saved, filtered by category, or a friendly empty state.
class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  String _category = 'All';

  List<Listing> _saved(List<dynamic> raw) {
    final out = <Listing>[];
    for (final f in raw) {
      final map = f is Map ? f : const {};
      final l = map['listing'];
      if (l is Map) out.add(Listing.fromJson(Map<String, dynamic>.from(l)));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authProvider) is AuthAuthenticated;
    final async = ref.watch(favoritesProvider);
    final now = widget.clock();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          DiscoveryHeader(
            title: 'Favourites',
            back: context.canPop(),
          ),
          Expanded(
            child: !signedIn
                ? _SignedOut(onLogin: () => context.go('/auth/login'))
                : RefreshIndicator(
                    color: CnColors.primary,
                    onRefresh: () async =>
                        ref.refresh(favoritesProvider.future),
                    child: async.when(
                      loading: () => ListView(
                        padding: const EdgeInsets.all(CnSpace.margin),
                        children: const [_Skeleton()],
                      ),
                      error: (_, __) => ListView(
                        padding: const EdgeInsets.all(CnSpace.margin),
                        children: [
                          const SizedBox(height: 32),
                          const Icon(Symbols.cloud_off,
                              size: 48, color: CnColors.outline),
                          const SizedBox(height: 12),
                          Text(
                            'We could not load your favourites',
                            textAlign: TextAlign.center,
                            style: CnText.headlineMd
                                .copyWith(color: CnColors.primary),
                          ),
                          const SizedBox(height: 20),
                          CnButton.cta(
                            label: 'Try again',
                            onPressed: () => ref.invalidate(favoritesProvider),
                          ),
                        ],
                      ),
                      data: (raw) {
                        final saved = _saved(raw);
                        if (saved.isEmpty) {
                          return _Empty(now: now);
                        }
                        final cats = <String>[];
                        for (final c in kCategoryChips) {
                          if (saved.any((l) => l.category == c.key) &&
                              !cats.contains(c.label)) {
                            cats.add(c.label);
                          }
                        }
                        final key = categoryKeyFor(_category);
                        final shown = key == null
                            ? saved
                            : saved.where((l) => l.category == key).toList();
                        return _Saved(
                          saved: shown,
                          total: saved.length,
                          categories: cats,
                          selected: _category,
                          onSelect: (c) => setState(() => _category = c),
                          now: now,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Saved extends ConsumerWidget {
  const _Saved({
    required this.saved,
    required this.total,
    required this.categories,
    required this.selected,
    required this.onSelect,
    required this.now,
  });

  final List<Listing> saved;
  final int total;
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelect;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: CnSpace.lg, bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SAVED DROPS',
                style: CnText.monoCustom(
                  size: 11,
                  line: 14,
                  tracking: 0.2,
                  color: CnColors.tertiaryContainer,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'FAVOURITES',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.antonCustom(
                        size: 44,
                        line: 44,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: CnColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text(
                      '$total ${total == 1 ? 'item' : 'items'}',
                      style: CnText.custom(
                        size: 14,
                        line: 18,
                        weight: FontWeight.w700,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (categories.length > 1) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
            child: Row(
              children: [
                for (final c in ['All', ...categories]) ...[
                  _Chip(
                      label: c,
                      selected: c == selected,
                      onTap: () => onSelect(c)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
          child: Column(
            children: [
              for (final l in saved) ...[
                CnNearbyCard(
                  listing: l,
                  now: now,
                  favourite: true,
                  onFavourite: () => toggleListingFavourite(context, ref, l),
                  onTap: () => context.push('/listings/${l.id}'),
                  onAdd: () => addListingToCart(context, ref, l),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
      {required this.label, required this.selected, required this.onTap});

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
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 18),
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
            style: CnText.labelLg.copyWith(
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : CnColors.primaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

/// Nothing saved yet: an invitation, then deals to start from.
class _Empty extends ConsumerWidget {
  const _Empty({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deals = (ref.watch(listingsProvider).valueOrNull ?? const [])
        .map((e) => Listing.fromJson(e as Map<String, dynamic>))
        .where((l) => !l.isSoldOut)
        .take(3)
        .toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin, CnSpace.md, CnSpace.margin, 32),
      children: [
        Row(
          children: [
            Text('FAVOURITES',
                style: CnText.headlineLg.copyWith(color: CnColors.primary)),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.favorite,
                      size: 14, color: CnColors.tertiary),
                  const SizedBox(width: 6),
                  Text(
                    '0 items',
                    style: CnText.labelSm
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            boxShadow: CnShadow.sm,
          ),
          child: Column(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 144,
                  height: 144,
                  decoration: BoxDecoration(
                    color: CnColors.secondaryContainer.withValues(alpha: 0.4),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Symbols.favorite,
                    size: 64,
                    fill: 1,
                    color: CnColors.tertiaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'NOTHING SAVED YET',
                textAlign: TextAlign.center,
                style: CnText.headlineLg.copyWith(color: CnColors.primary),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap the heart icon on any surplus bakery, meal or grocery '
                'deal to save it here for fast rescue.',
                textAlign: TextAlign.center,
                style: CnText.bodyMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 20),
              CnButton.cta(
                label: 'Browse surplus food',
                trailing: Symbols.arrow_forward,
                shadow: CnShadow.md,
                textStyle: CnText.bodySemibold,
                onPressed: () => context.go('/browse'),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Symbols.eco,
                      size: 16, color: CnColors.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Every saved meal prevents food waste in Kigali',
                      textAlign: TextAlign.center,
                      style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (deals.isNotEmpty) ...[
          const SizedBox(height: CnSpace.lg),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trending in Kigali right now',
                      style: CnText.titleSm.copyWith(color: CnColors.primary),
                    ),
                    Text(
                      'Popular surplus picks selling quickly today',
                      style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              CnInlineLink(
                label: 'See all',
                color: CnColors.secondary,
                style: CnText.labelMd,
                onTap: () => context.go('/browse'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final l in deals) ...[
            CnNearbyCard(
              listing: l,
              onTap: () => context.push('/listings/${l.id}'),
              onAdd: () => addListingToCart(context, ref, l),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(CnSpace.margin),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Symbols.favorite,
              size: 56, color: CnColors.tertiaryContainer),
          const SizedBox(height: 16),
          Text(
            'LOG IN TO SEE YOUR FAVOURITES',
            textAlign: TextAlign.center,
            style: CnText.headlineLg.copyWith(color: CnColors.primary),
          ),
          const SizedBox(height: 8),
          Text(
            'Save deals you love and find them here any time.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(
              color: CnColors.onSurfaceVariant,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 24),
          CnButton.cta(label: 'Log in', onPressed: onLogin),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    Widget tile() => Expanded(
          child: Container(
            height: 230,
            decoration: BoxDecoration(
              color: CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(CnRadius.lg),
            ),
          ),
        );
    return ExcludeSemantics(
      child: Column(
        children: [
          Row(children: [tile(), const SizedBox(width: 12), tile()]),
          const SizedBox(height: 12),
          Row(children: [tile(), const SizedBox(width: 12), tile()]),
        ],
      ),
    );
  }
}
