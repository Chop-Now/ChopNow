import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/business_model.dart';
import '../../../core/models/listing_model.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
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
              // A background re-read (new order, 45 s poll) keeps what is on screen.
              skipLoadingOnReload: true,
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
    // Active, but its pickup window has not opened: customers cannot see it yet.
    final opens = opensAt(listing);
    final scheduled =
        tab == ListingTab.active && opens != null && opens.isAfter(now);
    final (pillBg, pillFg) = switch (tab) {
      ListingTab.active when scheduled =>
        (CnColors.surfaceContainer, CnColors.primaryContainer),
      ListingTab.active => (CnColors.secondaryContainer, CnColors.primaryContainer),
      ListingTab.soldOut => (CnColors.tertiaryContainer, Colors.white),
      ListingTab.expired => (CnColors.errorContainer, CnColors.onErrorContainer),
      ListingTab.draft => (CnColors.surfaceContainerLow, CnColors.primary),
      _ => (CnColors.surfaceContainer, CnColors.onSurfaceVariant),
    };
    final pillText = switch (tab) {
      ListingTab.active when scheduled => 'Scheduled',
      ListingTab.active => 'Active',
      ListingTab.soldOut => 'Sold out',
      ListingTab.expired => 'Expired',
      ListingTab.draft => 'Draft',
      _ => 'Paused',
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
            border: Border.all(color: CnColors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(CnRadius.md),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: ColorFiltered(
                        colorFilter: soldOut
                            ? const ColorFilter.mode(Color(0x99FFFFFF), BlendMode.lighten)
                            : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                        child: CnImage(photo),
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
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration:
                                  BoxDecoration(color: pillBg, borderRadius: BorderRadius.circular(CnRadius.full)),
                              child: Text(pillText, style: CnText.labelMd.copyWith(color: pillFg)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 8,
                          children: [
                            Text('RWF ${groupedNumber(offer)}',
                                style: CnText.antonCustom(size: 22, line: 26, color: CnColors.primary)),
                            if (off != null)
                              Text(groupedNumber(original),
                                  style: CnText.labelMd.copyWith(
                                      color: CnColors.outline,
                                      decoration: TextDecoration.lineThrough,
                                      fontWeight: FontWeight.w400)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(leftLabel(listing),
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                            Text('·', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                            Text(timingLabel(listing, now),
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: CnButton.outlined(
                      label: 'Edit batch',
                      height: 44,
                      textStyle: CnText.labelMd.copyWith(fontWeight: FontWeight.w700),
                      onPressed: onEdit,
                    ),
                  ),
                  if (tab != ListingTab.draft) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: CnButton.filled(
                        label: 'Relist',
                        height: 44,
                        background: CnColors.surfaceContainerLow,
                        foreground: CnColors.primary,
                        border: CnColors.outlineVariant,
                        shadow: const [],
                        textStyle: CnText.labelMd.copyWith(fontWeight: FontWeight.w700),
                        onPressed: onRelist,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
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
