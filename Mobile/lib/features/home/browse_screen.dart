import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_guest_sheet.dart';
import '../../ui/widgets/cn_header_panel.dart';
import 'browse_view_toggle.dart';
import 'discovery_providers.dart';

/// Browse (design C3): a Moringa header with the cart and a search box, the
/// List | Map switch, and a photo tile for each category. A tile opens that
/// category's deals.
class BrowseScreen extends ConsumerWidget {
  const BrowseScreen({super.key});

  /// Tile colour, label colour and photo for each category, in order.
  static const _tiles = <_TileStyle>[
    _TileStyle(CnColors.secondaryContainer, CnColors.primaryContainer,
        'assets/images/hero_bread.jpg', 'Bakery & Breads'),
    _TileStyle(CnColors.primaryContainer, CnColors.inverseOnSurface,
        'assets/images/hero_veg.jpg', 'Organic Veggies'),
    _TileStyle(CnColors.tertiaryContainer, CnColors.inverseOnSurface,
        'assets/images/hero_bag.jpg', 'Fresh Fruits'),
    // No dairy photo yet either: an icon is better than a photo of pastries.
    _TileStyle(CnColors.surfaceContainerHigh, CnColors.primaryContainer, null,
        'Dairy Products'),
    _TileStyle(CnColors.primaryContainer, CnColors.inverseOnSurface,
        'assets/images/hero_bowl.jpg', 'Instant Food'),
    // No drinks photo yet: the tile draws an icon rather than reuse the bakery loaf.
    _TileStyle(CnColors.secondaryContainer, CnColors.primaryContainer, null,
        'Drinks'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(authProvider) is AuthAuthenticated;
    final cartCount = ref.watch(cartCountProvider);

    // Tiles follow the design's order (bakery first); the wide banner is the
    // grains category.
    final byLabel = {for (final c in kCategoryChips) c.label: c};
    final grid = [
      for (final t in _tiles)
        if (byLabel[t.label] != null) (byLabel[t.label]!, t),
    ];
    final wide = byLabel['Grains & Cereals'];

    void open(CategoryChip c) => context.push('/browse/category', extra: c.label);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          CnHeaderPanel(
            logoLeading: true,
            trailing: [
              CnHeaderCircle(
                icon: Symbols.shopping_bag,
                label: cartCount == 0
                    ? 'Cart'
                    : 'Cart ($cartCount ${cartCount == 1 ? 'item' : 'items'})',
                badge: cartCount,
                onTap: () => signedIn
                    ? context.push('/cart')
                    : showGuestPrompt(context),
              ),
            ],
            headline: 'Browse',
            headlineSize: 46,
            subtitle: 'Shop surplus food deals',
            rings: false,
            bottomPadding: 22,
            bottom: Semantics(
              button: true,
              label: 'Search all surplus categories',
              excludeSemantics: true,
              onTap: () => context.push('/search'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.push('/search'),
                child: Container(
                  height: 52,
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
                          'Search all surplus categories',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyLg
                              .copyWith(color: CnColors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CnSpace.margin - 4,
              16,
              CnSpace.margin - 4,
              CnSpace.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: BrowseViewToggle(
                    mapSelected: false,
                    onList: () {},
                    onMap: () => context.go('/browse/map'),
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < grid.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var j = i; j < math.min(i + 2, grid.length); j++) ...[
                        if (j > i) const SizedBox(width: 12),
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 171 / 150,
                            child: _CategoryTile(
                              chip: grid[j].$1,
                              style: grid[j].$2,
                              onTap: () => open(grid[j].$1),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (wide != null) ...[
                  const SizedBox(height: 12),
                  _WideTile(chip: wide, onTap: () => open(wide)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TileStyle {
  const _TileStyle(this.fill, this.ink, this.photo, this.label);
  final Color fill;
  final Color ink;
  final String? photo;
  final String label;
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.chip,
    required this.style,
    required this.onTap,
  });

  final CategoryChip chip;
  final _TileStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${chip.label}. Explore',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: style.fill,
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                width: 112,
                height: 100,
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(56),
                  ),
                  child: style.photo == null
                      ? ColoredBox(
                          color: style.ink.withValues(alpha: 0.12),
                          child: Align(
                            alignment: const Alignment(0.2, -0.1),
                            child: Icon(
                                style.label == 'Dairy Products'
                                    ? Symbols.local_drink
                                    : Symbols.local_cafe,
                                size: 44,
                                color: style.ink),
                          ),
                        )
                      : Image.asset(
                          style.photo!,
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          gaplessPlayback: true,
                        ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: Text(
                  chip.label.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.antonCustom(
                    size: 22,
                    line: 22,
                    color: style.ink,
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

class _WideTile extends StatelessWidget {
  const _WideTile({required this.chip, required this.onTap});

  final CategoryChip chip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${chip.label}. Local rice, millet, whole oats and dried legumes',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 100),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            color: CnColors.primaryContainer,
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chip.label.toUpperCase(),
                      style: CnText.antonCustom(
                        size: 28,
                        line: 30,
                        color: CnColors.secondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Symbols.arrow_forward,
                size: 26,
                color: CnColors.secondaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
