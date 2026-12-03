import 'package:flutter/material.dart';

import '../cn_tokens.dart';

/// The design's on/off switch: a 48 x 28 pill, forest with a yellow knob when
/// on, sand with a white knob when off.
class CnSwitch extends StatelessWidget {
  const CnSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Read out by screen readers when this switch is not inside a labelled row.
  final String? label;

  static const Color _sand = Color(0xFFE8DCC0);

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Semantics(
      container: true,
      label: label,
      toggled: value,
      enabled: enabled,
      onTap: enabled ? () => onChanged!(!value) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: SizedBox(
          width: 56,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 48,
              height: 28,
              padding: const EdgeInsets.all(3),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: value ? CnColors.primaryContainer : _sand,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: value ? CnColors.sunnyYellow : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: value ? CnColors.primaryContainer : _sand,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
