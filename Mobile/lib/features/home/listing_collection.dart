import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/services/local_storage_service.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_listing_cards.dart';

/// How a list of deals is drawn: one wide row each, or two boxes to a row.
enum ListingLayout { list, grid }

/// The person's choice, kept on the phone so Home, Search and the category
/// pages all follow it.
class ListingLayoutNotifier extends StateNotifier<ListingLayout> {
  ListingLayoutNotifier() : super(ListingLayout.list) {
    _load();
  }

  Future<void> _load() async {
    try {
      final saved = await LocalStorageService.loadListingLayout();
      if (saved == 'grid' && mounted) state = ListingLayout.grid;
    } catch (_) {
      // A layout preference is a convenience; keep the default if it cannot load.
    }
  }

  void set(ListingLayout layout) {
    if (state == layout) return;
    state = layout;
    LocalStorageService.saveListingLayout(layout.name);
  }
}

final listingLayoutProvider =
    StateNotifierProvider<ListingLayoutNotifier, ListingLayout>(
        (ref) => ListingLayoutNotifier());

/// The two-icon switch: rows | boxes.
class CnLayoutToggle extends ConsumerWidget {
  const CnLayoutToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(listingLayoutProvider);
    void pick(ListingLayout l) =>
        ref.read(listingLayoutProvider.notifier).set(l);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.full),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LayoutSegment(
            icon: Symbols.view_agenda,
            label: 'List view',
            selected: layout == ListingLayout.list,
            onTap: () => pick(ListingLayout.list),
          ),
          _LayoutSegment(
            icon: Symbols.grid_view,
            label: 'Grid view',
            selected: layout == ListingLayout.grid,
            onTap: () => pick(ListingLayout.grid),
          ),
        ],
      ),
    );
  }
}

class _LayoutSegment extends StatelessWidget {
  const _LayoutSegment({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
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
            width: 44,
            height: 38,
            decoration: BoxDecoration(
              color: selected ? CnColors.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(CnRadius.full),
            ),
            child: Icon(
              icon,
              size: 20,
              fill: selected ? 1 : 0,
              color: selected ? Colors.white : CnColors.primaryContainer,
            ),
          ),
        ),
      );
}

/// A list of deals in the person's chosen layout. It does not scroll by
/// itself: put it inside a ListView or SingleChildScrollView.
class CnListingCollection extends ConsumerWidget {
  const CnListingCollection({
    super.key,
    required this.listings,
    required this.now,
    required this.onOpen,
    required this.onAdd,
    this.favourites,
    this.onFavourite,
    this.gap = 12,
  });

  final List<Listing> listings;
  final DateTime now;
  final void Function(Listing) onOpen;
  final void Function(Listing) onAdd;

  /// When [onFavourite] is set a heart is drawn on each photo.
  final Set<String>? favourites;
  final void Function(Listing)? onFavourite;
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(listingLayoutProvider);
    if (layout == ListingLayout.list) {
      return Column(
        children: [
          for (var i = 0; i < listings.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            CnNearbyCard(
              listing: listings[i],
              now: now,
              favourite: favourites?.contains(listings[i].id) ?? false,
              onFavourite:
                  onFavourite == null ? null : () => onFavourite!(listings[i]),
              onTap: () => onOpen(listings[i]),
              onAdd: () => onAdd(listings[i]),
            ),
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - gap) / 2;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final extent = width * 3 / 4 + CnResultCard.bodyHeight(scale);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: listings.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: extent,
          ),
          itemBuilder: (_, i) => CnResultCard(
            listing: listings[i],
            now: now,
            favourite: favourites?.contains(listings[i].id) ?? false,
            onFavourite:
                onFavourite == null ? null : () => onFavourite!(listings[i]),
            onTap: () => onOpen(listings[i]),
            onAdd: () => onAdd(listings[i]),
          ),
        );
      },
    );
  }
}
