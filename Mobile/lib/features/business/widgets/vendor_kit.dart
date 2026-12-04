import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/notifications_provider.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_button.dart';

/// The header of the vendor tabs (Listings, Orders, Payouts, More): the logo and
/// the bell on a Moringa panel, then the screen name in Anton with an optional
/// line of support text.
class VendorTopBar extends ConsumerWidget {
  const VendorTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.search,
    this.onFilter,
    this.filterLabel = 'Filter options',
    this.filterActive = false,
    this.bell = true,
  });

  /// Shows the notifications bell when there is no filter button.
  final bool bell;

  final String title;
  final String? subtitle;

  /// A search pill drawn inside the panel (design I8, I13).
  final Widget? search;

  /// When set, a yellow filter circle replaces the bell.
  final VoidCallback? onFilter;
  final String filterLabel;
  final bool filterActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return CnHeaderPanel(
      logoLeading: true,
      rings: false,
      trailing: [
        if (onFilter != null)
          Semantics(
            button: true,
            label: filterLabel,
            excludeSemantics: true,
            onTap: onFilter,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onFilter,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: CnColors.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      filterActive ? Symbols.filter_alt : Symbols.filter_list,
                      size: 24,
                      color: CnColors.primaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          )
        else if (bell)
          CnHeaderCircle(
            icon: Symbols.notifications,
            label: 'Notifications',
            badge: unread,
            onTap: () => context.push('/notifications'),
          ),
      ],
      headline: title,
      headlineSize: 44,
      subtitle: subtitle,
      bottom: search,
      bottomPadding: 20,
    );
  }
}

/// The cream search pill inside a vendor header.
class VendorSearchBar extends StatelessWidget {
  const VendorSearchBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 52,
        padding: const EdgeInsets.only(left: 16),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.md),
        ),
        child: Row(
          children: [
            const Icon(Symbols.search, size: 22, color: CnColors.primaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer),
                decoration: InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  hintText: hint,
                  hintStyle: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              Semantics(
                button: true,
                label: 'Clear search',
                excludeSemantics: true,
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    controller.clear();
                    onChanged('');
                  },
                  child: const SizedBox(
                    width: 48,
                    height: 52,
                    child: Icon(Symbols.close, size: 20, color: CnColors.primaryContainer),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Text tabs with a yellow underline on the open one: "Pending 3".
class VendorTabs extends StatelessWidget {
  const VendorTabs({
    super.key,
    required this.labels,
    required this.counts,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final List<int> counts;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: CnColors.hairline)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 8),
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Semantics(
                  button: true,
                  selected: i == selected,
                  label: '${labels[i]}, ${counts[i]}',
                  excludeSemantics: true,
                  onTap: () => onSelect(i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52, minWidth: 44),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: i == selected ? CnColors.secondaryContainer : Colors.transparent,
                              width: 4,
                            ),
                          ),
                        ),
                        child: Text(
                          '${labels[i]} ${counts[i]}',
                          style: CnText.bodyMd.copyWith(
                            color: CnColors.primaryContainer,
                            fontWeight: i == selected ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class VendorBarIcon extends StatelessWidget {
  const VendorBarIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.dot = false,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dot;
  final bool filled;

  @override
  Widget build(BuildContext context) => Semantics(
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
              alignment: Alignment.center,
              children: [
                if (filled)
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(color: CnColors.primary, shape: BoxShape.circle),
                    child: Icon(icon, size: 18, color: CnColors.onPrimary),
                  )
                else
                  Icon(icon, size: 26, color: CnColors.primary),
                if (dot)
                  Positioned(
                    top: 11,
                    right: 12,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(color: CnColors.orange, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

/// A rounded filter chip with a count: "Active (4)".
class VendorChip extends StatelessWidget {
  const VendorChip({super.key, required this.label, required this.count, required this.selected, required this.onTap});

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '$label, $count',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? CnColors.forest : CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: Border.all(color: selected ? CnColors.forest : CnColors.outlineVariant),
                ),
                child: Text('$label $count',
                    style: CnText.labelMd.copyWith(color: selected ? CnColors.onPrimary : CnColors.primary)),
              ),
            ),
          ),
        ),
      );
}

/// A "could not load" panel with Try again, for the vendor tabs.
class VendorLoadFailed extends StatelessWidget {
  const VendorLoadFailed({super.key, required this.what, required this.onRetry});

  final String what;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 80),
          const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
          const SizedBox(height: 12),
          Text("We couldn't load $what",
              textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 6),
          Text('Check your connection and try again.',
              textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 20),
          Center(child: CnButton.filled(label: 'Try again', expand: false, onPressed: onRetry)),
        ],
      );
}

/// The "Good Food, Not Waste" footer card the vendor tabs end with.
class VendorFooterCard extends StatelessWidget {
  const VendorFooterCard({super.key, this.text = 'Connecting quality surplus food with local customers across Kigali.'});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(CnSpace.md),
        decoration: BoxDecoration(
          color: CnColors.primaryFixed.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(CnRadius.lg),
        ),
        child: Row(
          children: [
            const Icon(Symbols.eco, size: 28, color: CnColors.primaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Good Food, Not Waste', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                  Text(text, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
          ],
        ),
      );
}
