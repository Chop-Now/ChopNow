import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/business_model.dart';
import '../../../core/models/listing_model.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_image.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart';
import 'listing_form_state.dart';
import '../../../ui/widgets/cn_sheet.dart';

/// Begins a fresh listing: clears anything left from a previous one.
void startNewListing(BuildContext context, WidgetRef ref) {
  ref.read(listingDraftProvider.notifier).reset();
  context.push('/business/listings/new');
}

/// Stitch flow 9B: the shop's listings, with search, status chips, the sold-out
/// Relist shortcut and the empty state.
class VendorListingsScreen extends ConsumerStatefulWidget {
  const VendorListingsScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<VendorListingsScreen> createState() => _VendorListingsScreenState();
}

class _VendorListingsScreenState extends ConsumerState<VendorListingsScreen> {
  final _search = TextEditingController();
  ListingTab _tab = ListingTab.all;
  ListingSort _sort = ListingSort.newest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(vendorListingsProvider);
    await ref.read(vendorListingsProvider.future);
  }

  Future<void> _sortSheet() async {
    final picked = await showCnChoiceSheet<ListingSort>(
      context,
      title: 'Sort listings',
      options: [for (final s in ListingSort.values) (s, s.label)],
      selected: _sort,
    );
    if (picked != null && mounted) setState(() => _sort = picked);
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final listings = ref.watch(vendorListingsProvider);
    final shop = ref.watch(myShopProvider).valueOrNull;

    return Scaffold(
      backgroundColor: CnColors.surface,
      floatingActionButton: _NewListingFab(onTap: () => startNewListing(context, ref)),
      body: Column(
        children: [
          VendorTopBar(
            title: 'Listings',
            onFilter: _sortSheet,
            filterLabel: 'Sort listings',
            search: VendorSearchBar(
              controller: _search,
              hint: 'Search listings by name, category...',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: listings.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your listings', onRetry: () => ref.invalidate(vendorListingsProvider)),
              data: (all) => _body(all, shop, now),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(List<Json> all, Business? shop, DateTime now) {
    final counts = tabCounts(all, now);
    final shown = visibleListings(all, _tab, _search.text, now, sort: _sort);
    final empty = counts[ListingTab.all] == 0;
    final area = shop?.address?.split(',').first.trim();

    return Column(
      children: [
        VendorTabs(
          labels: [for (final t in ListingTab.values) t.label],
          counts: [for (final t in ListingTab.values) counts[t] ?? 0],
          selected: ListingTab.values.indexOf(_tab),
          onSelect: (i) {
            HapticFeedback.selectionClick();
            setState(() => _tab = ListingTab.values[i]);
          },
        ),
        Expanded(
          child: RefreshIndicator(
            color: CnColors.primaryContainer,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnSpace.margin - 4, CnSpace.md, CnSpace.margin - 4, 110),
              children: [
          if (empty)
            const _EmptyState()
          else if (shown.isEmpty)
            _NothingMatches(
              searching: _search.text.trim().isNotEmpty,
              tab: _tab,
              onClear: () => setState(() {
                _search.clear();
                _tab = ListingTab.all;
              }),
            )
          else
            for (final l in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ListingCard(
                  listing: l,
                  now: now,
                  area: area,
                  onEdit: () => context.push('/business/listings/${l['_id']}/edit'),
                  onRelist: () => context.push('/business/listings/${l['_id']}/edit?relist=1'),
                ),
              ),
          const SizedBox(height: CnSpace.md),
          const VendorFooterCard(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NewListingFab extends StatelessWidget {
  const _NewListingFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Create new surplus food listing',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: CnColors.secondaryContainer,
              borderRadius: BorderRadius.circular(CnRadius.full),
              boxShadow: CnShadow.md,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Symbols.add, size: 24, color: CnColors.primaryContainer),
                SizedBox(width: 8),
                Text('New listing',
                    style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: CnColors.primaryContainer)),
              ],
            ),
          ),
        ),
      );
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.listing,
    required this.now,
    required this.area,
    required this.onEdit,
    required this.onRelist,
  });

  final Json listing;
  final DateTime now;
  final String? area;
  final VoidCallback onEdit;
  final VoidCallback onRelist;

  @override
  Widget build(BuildContext context) {
    final tab = tabOf(listing, now) ?? ListingTab.active;
    final original = originalPriceOf(listing), offer = offerPriceOf(listing);
    final off = discountPercent(original, offer);
    final photo = Listing.fromJson(listing).firstPhoto;
    final soldOut = tab == ListingTab.soldOut;
    final (pillBg, pillFg) = switch (tab) {
      ListingTab.active => (CnColors.primaryFixed, CnColors.onPrimaryFixedVariant),
      ListingTab.soldOut => (CnColors.surfaceContainerHigh, CnColors.onSurfaceVariant),
      ListingTab.expired => (CnColors.errorContainer, CnColors.onErrorContainer),
      ListingTab.draft => (CnColors.secondaryFixed, CnColors.onSecondaryContainer),
      _ => (CnColors.surfaceContainer, CnColors.onSurfaceVariant),
    };
    final pillText = switch (tab) {
      ListingTab.active => 'Active',
      ListingTab.soldOut => 'Sold out',
      ListingTab.expired => 'Expired',
      ListingTab.draft => 'Draft',
      _ => 'Paused',
    };
    final timeIcon = switch (tab) {
      ListingTab.soldOut => Symbols.check_circle,
      ListingTab.expired => Symbols.history,
      ListingTab.draft => Symbols.edit_note,
      ListingTab.paused => Symbols.pause_circle,
      _ => Symbols.schedule,
    };

    return Semantics(
      container: true,
      label: '${listing['title']}, $pillText',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onEdit,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            boxShadow: CnShadow.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(CnRadius.base),
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColorFiltered(
                        colorFilter: soldOut
                            ? const ColorFilter.mode(Color(0x99FFFFFF), BlendMode.lighten)
                            : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                        child: CnImage(photo),
                      ),
                      Positioned(
                        top: 6,
                        left: 6,
                        child: _Badge(
                          text: soldOut ? 'Sold Out' : (off == null ? null : '-$off%'),
                          dark: soldOut,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text('${listing['title']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.titleSm.copyWith(color: CnColors.primary)),
                        ),
                        if (!soldOut)
                          Semantics(
                            button: true,
                            label: 'Edit batch',
                            excludeSemantics: true,
                            onTap: onEdit,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onEdit,
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(Symbols.edit, size: 20, color: CnColors.onSurfaceVariant),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      [categoryLabel('${listing['category']}'), if (area != null && area!.isNotEmpty) area!].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(priceLabel(offer), style: CnText.titleSm.copyWith(color: CnColors.secondary)),
                        if (off != null)
                          Text(priceLabel(original),
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.outline,
                                  decoration: TextDecoration.lineThrough,
                                  fontWeight: FontWeight.w400)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(leftLabel(listing), style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: pillBg, borderRadius: BorderRadius.circular(CnRadius.full)),
                          child: Text(pillText, style: CnText.labelSm.copyWith(color: pillFg)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(timeIcon, size: 16, color: CnColors.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(timingLabel(listing, now),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                        ),
                      ],
                    ),
                    if (soldOut || tab == ListingTab.expired) ...[
                      const SizedBox(height: 8),
                      CnButton.outlined(label: 'Relist', height: 44, expand: false, onPressed: onRelist),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.dark});

  final String? text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: dark ? CnColors.onSurface : CnColors.secondaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Text(text!,
          style: CnText.labelSm.copyWith(color: dark ? CnColors.onPrimary : CnColors.primaryContainer)),
    );
  }
}

class _NothingMatches extends StatelessWidget {
  const _NothingMatches({required this.searching, required this.tab, required this.onClear});

  final bool searching;
  final ListingTab tab;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            const Icon(Symbols.search_off, size: 44, color: CnColors.outline),
            const SizedBox(height: 12),
            Text(searching ? 'No listings match your search' : 'No ${tab.label.toLowerCase()} listings',
                textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 16),
            CnButton.outlined(label: 'Show all listings', expand: false, onPressed: onClear),
          ],
        ),
      );
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        children: [
          const SizedBox(height: CnSpace.lg),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
            child: const Icon(Symbols.inventory_2, size: 44, color: CnColors.primaryContainer),
          ),
          const SizedBox(height: CnSpace.md),
          Text('NO LISTINGS YET', style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text(
            'Turn your daily unsold food into revenue and keep good meals out of Kigali landfills. Creating a surplus batch takes under 2 minutes.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: CnSpace.lg),
          CnButton.filled(
            label: 'Create your first listing',
            leading: Symbols.add_circle,
            onPressed: () => startNewListing(context, ref),
          ),
          const SizedBox(height: CnSpace.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(CnSpace.md),
            decoration: BoxDecoration(
              color: CnColors.secondaryFixed.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(CnRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Symbols.lightbulb, size: 20, color: CnColors.primaryContainer),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Tips for surplus listings:', style: CnText.titleSm.copyWith(color: CnColors.primary))),
                  ],
                ),
                const SizedBox(height: 10),
                for (final (i, t) in const [
                  'Keep descriptions clear and accurate.',
                  'Set realistic pickup hours before your store closes.',
                  'Update stock levels daily.',
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
                          child: Text('${i + 1}', style: CnText.labelSm.copyWith(color: CnColors.onPrimary)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(t, style: CnText.bodyMd.copyWith(color: CnColors.onSurface))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
}
