import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/notifications_provider.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';

/// The top bar of the vendor tabs (Listings, Orders, Payouts, More): the screen
/// name on the left, the bell and the account circle on the right.
class VendorTopBar extends ConsumerWidget {
  const VendorTopBar({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.95),
        boxShadow: const [BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 8)],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, 8, CnSpace.margin - 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.headlineLg.copyWith(color: CnColors.primary)),
                    if (subtitle != null)
                      Text(subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.labelMd.copyWith(
                              color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
              VendorBarIcon(
                icon: Symbols.notifications,
                label: 'Notifications',
                dot: unread > 0,
                onTap: () => context.push('/notifications'),
              ),
              VendorBarIcon(
                icon: Symbols.person,
                label: 'More',
                filled: true,
                onTap: () => context.go('/business/more'),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
