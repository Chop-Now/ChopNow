import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';

/// The List | Map switch at the top of Browse and of the map (Stitch flow 3).
class BrowseViewToggle extends StatelessWidget {
  const BrowseViewToggle({
    super.key,
    required this.mapSelected,
    required this.onList,
    required this.onMap,
    this.translucent = false,
  });

  final bool mapSelected;
  final VoidCallback onList;
  final VoidCallback onMap;

  /// A frosted pill for use over the map.
  final bool translucent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: translucent
            ? CnColors.surfaceContainerLowest.withValues(alpha: 0.95)
            : CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.full),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Segment(
            icon: Symbols.format_list_bulleted,
            label: 'List',
            selected: !mapSelected,
            onTap: onList,
          ),
          _Segment(
            icon: Symbols.map,
            label: 'Map',
            selected: mapSelected,
            onTap: onMap,
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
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
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label view',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40, minWidth: 76),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? CnColors.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 18,
                  color: selected ? Colors.white : CnColors.primaryContainer),
              const SizedBox(width: 6),
              Text(label,
                  style: CnText.labelLg.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : CnColors.primaryContainer,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
