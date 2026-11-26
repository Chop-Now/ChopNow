import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import 'browse_view_toggle.dart';
import 'discovery_header.dart';
import 'discovery_providers.dart';

/// Browse (Stitch: "Shop surplus food deals"): a tile for each category. A tile
/// opens that category's deals.
class BrowseScreen extends ConsumerWidget {
  const BrowseScreen({super.key});

  /// Each tile's colours, all from the brand palette with cream text on top.
  static const _tints = <(Color, Color)>[
    (CnColors.forest, CnColors.forestLight),
    (CnColors.forestLight, CnColors.primaryContainer),
    (CnColors.onSecondaryContainer, Color(0xFF8A6500)),
    (CnColors.tertiaryContainer, Color(0xFF8A2A12)),
    (CnColors.primary, CnColors.forest),
    (CnColors.forestDark, CnColors.forestLight),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Six photo tiles in a grid, then the seventh as a wide banner.
    final grid = kCategoryChips.take(6).toList();
    final wide = kCategoryChips.length > 6 ? kCategoryChips[6] : null;

    void open(CategoryChip c) => context.push('/browse/category', extra: c.label);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const DiscoveryHeader(title: 'Browse'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                CnSpace.margin,
                CnSpace.md,
                CnSpace.margin,
                CnSpace.lg,
              ),
              children: [
                Text(
                  'Shop surplus food deals',
                  style: CnText.displayMd.copyWith(color: CnColors.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  "Explore today's rescued surplus from top bakeries, "
                  'groceries & cafes across Kigali.',
                  style: CnText.bodyMd.copyWith(
                    color: CnColors.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: BrowseViewToggle(
                    mapSelected: false,
                    onList: () {},
                    onMap: () => context.go('/browse/map'),
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                Semantics(
                  button: true,
                  label: 'Search all surplus categories',
                  excludeSemantics: true,
                  onTap: () => context.push('/search'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => context.push('/search'),
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.only(left: 16, right: 8),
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
                              'Search all surplus categories...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.bodyMd.copyWith(
                                color: CnColors.onSurfaceVariant
                                    .withValues(alpha: 0.7),
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: CnColors.surfaceContainerLowest,
                              shape: BoxShape.circle,
                              boxShadow: CnShadow.sm,
                            ),
                            child: const Icon(
                              Symbols.tune,
                              size: 20,
                              color: CnColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                Text(
                  'All Categories',
                  style: CnText.titleSm.copyWith(color: CnColors.primary),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < grid.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 14),
                  Row(
                    children: [
                      for (var j = i; j < i + 2; j++) ...[
                        if (j > i) const SizedBox(width: 14),
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 4 / 5,
                            child: _CategoryTile(
                              chip: grid[j],
                              tint: _tints[j % _tints.length],
                              onTap: () => open(grid[j]),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (wide != null) ...[
                  const SizedBox(height: 14),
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

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.chip,
    required this.tint,
    required this.onTap,
  });

  final CategoryChip chip;
  final (Color, Color) tint;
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
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: CnShadow.sm,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [tint.$1, tint.$2],
            ),
          ),
          child: Stack(
            children: [
              // A soft oversized emoji stands in for the category photo.
              Positioned(
                top: -6,
                right: -4,
                child: Opacity(
                  opacity: 0.9,
                  child: Text(
                    chip.emoji,
                    style: const TextStyle(fontSize: 56, height: 1),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chip.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.titleSm.copyWith(
                        color: CnColors.cream,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Explore',
                          style: CnText.labelSm.copyWith(
                            color: CnColors.primaryFixed,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Symbols.arrow_forward,
                          size: 14,
                          color: CnColors.primaryFixed,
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
          constraints: const BoxConstraints(minHeight: 160),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: CnShadow.sm,
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [CnColors.forest, CnColors.forestLight],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: 0,
                top: 0,
                child: Text(chip.emoji, style: const TextStyle(fontSize: 64, height: 1)),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.only(right: 56),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chip.label,
                        style: CnText.headlineMd.copyWith(color: CnColors.cream),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Local rice, millet, whole oats & dried legumes',
                        style: CnText.bodyMd.copyWith(
                          color: CnColors.primaryFixed,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: CnShadow.md,
                  ),
                  child: const Icon(
                    Symbols.arrow_forward,
                    size: 20,
                    color: CnColors.onSecondaryContainer,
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
