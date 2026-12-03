import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// Shared bottom sheet and dialog shells (designs S01-S19 and X01-X12).
///
/// Sheets: a white panel with 28px top corners, a drag handle, an Anton title
/// with a round close button, then the body. Dialogs: a white 28px card with an
/// Anton title, a line of text, and two buttons side by side (a cream "keep"
/// button and a Moringa or Pepper action).
///
/// Both use the local navigator (`useRootNavigator: false`); see
/// Mobile/CLAUDE.md on the GoRouter dialog crash.

const Color kCnScrim = Color(0xB30C2D22);

/// Opens a sheet. [builder] draws everything under the title row.
Future<T?> showCnSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  bool showClose = true,
  bool dismissible = true,
  String? eyebrow,
  Widget? leading,
  bool showTitle = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: Colors.transparent,
    barrierColor: kCnScrim,
    builder: (ctx) => CnSheet(
      title: title,
      eyebrow: eyebrow,
      leading: leading,
      showTitle: showTitle,
      showClose: showClose,
      child: Builder(builder: builder),
    ),
  );
}

/// The sheet panel itself, so a sheet that needs its own state can use it.
class CnSheet extends StatelessWidget {
  const CnSheet({
    super.key,
    required this.title,
    required this.child,
    this.showClose = true,
    this.onClose,
    this.eyebrow,
    this.leading,
    this.showTitle = true,
  });

  /// False when the body draws its own header (the close button stays).
  final bool showTitle;

  /// A widget before the title (a round tick, an icon).
  final Widget? leading;

  /// Small mono line above the title ("ORDER ACTION").
  final String? eyebrow;
  final String title;
  final Widget child;
  final bool showClose;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 480,
              maxHeight: media.size.height - media.padding.top - 24,
            ),
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.xl)),
              ),
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: CnColors.outlineVariant,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (eyebrow != null) ...[
                    Text(
                      eyebrow!.toUpperCase(),
                      style: CnText.monoCustom(
                        size: 11,
                        line: 16,
                        tracking: 0.2,
                        color: CnColors.tertiaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (leading != null) ...[leading!, const SizedBox(width: 14)],
                      if (!showTitle) const Spacer(),
                      if (showTitle)
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title.toUpperCase(),
                            style: CnText.antonCustom(
                              size: 30,
                              line: 32,
                              color: CnColors.primaryContainer,
                            ),
                          ),
                        ),
                      ),
                      if (showClose) ...[
                        const SizedBox(width: 8),
                        CnSheetClose(onTap: onClose ?? () => Navigator.of(context).maybePop()),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Flexible(child: SingleChildScrollView(child: child)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The round "x" at the top right of a sheet.
class CnSheetClose extends StatelessWidget {
  const CnSheetClose({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Close',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: CnColors.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            child: const Icon(Symbols.close, size: 22, color: CnColors.primaryContainer),
          ),
        ),
      );
}

/// A bordered choice. [radio] draws the round marker (single choice); without
/// it a chevron shows (a menu row).
class CnOptionTile extends StatelessWidget {
  const CnOptionTile({
    super.key,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.selected = false,
    this.radio = true,
    this.leading,
    this.trailing,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final bool radio;
  final IconData? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: radio,
      checked: radio ? selected : null,
      label: subtitle == null ? label : '$label, $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? CnColors.surfaceContainerLow : Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.base),
            border: Border.all(
              color: selected ? CnColors.primaryContainer : CnColors.hairline,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              if (radio) ...[
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: CnColors.primaryContainer, width: 2),
                  ),
                  child: selected
                      ? Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: CnColors.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
              ] else if (leading != null) ...[
                Icon(leading, size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!]
              else if (!radio)
                const Icon(Symbols.chevron_right, size: 22, color: CnColors.primaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sheet of single-choice rows (design S11-S16): tapping one closes the
/// sheet with that value.
Future<T?> showCnChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T? selected,
  String? Function(T value)? subtitleOf,
}) {
  return showCnSheet<T>(
    context,
    title: title,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (v, label) in options) ...[
          CnOptionTile(
            label: label,
            subtitle: subtitleOf?.call(v),
            selected: v == selected,
            onTap: () => Navigator.of(ctx).pop(v),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ),
  );
}

// ── Dialogs ─────────────────────────────────────────────────────────────────

/// A confirm dialog: Anton title, a line of text, then a cream button and an
/// action button side by side. Returns true when the action is chosen.
Future<bool> showCnConfirm(
  BuildContext context, {
  required String title,
  String? message,
  Widget? content,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  bool barrierDismissible = true,
}) async {
  final r = await showDialog<bool>(
    context: context,
    useRootNavigator: false,
    barrierDismissible: barrierDismissible,
    barrierColor: kCnScrim,
    builder: (ctx) => CnDialog(
      title: title,
      message: message,
      content: content,
      actions: [
        CnDialogButton(
          label: cancelLabel,
          onTap: () => Navigator.of(ctx).pop(false),
        ),
        CnDialogButton(
          label: confirmLabel,
          kind: destructive ? CnDialogKind.danger : CnDialogKind.primary,
          onTap: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return r == true;
}

/// The dialog card, for dialogs that need their own actions or state.
class CnDialog extends StatelessWidget {
  const CnDialog({
    super.key,
    required this.title,
    this.message,
    this.content,
    this.actions = const [],
    this.stackActions = false,
  });

  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  /// Put the buttons one under the other (long labels).
  final bool stackActions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnRadius.xl)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title.toUpperCase(),
                  style: CnText.antonCustom(
                    size: 30,
                    line: 32,
                    color: CnColors.primaryContainer,
                  ),
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 10),
                Text(message!,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              ],
              if (content != null) ...[const SizedBox(height: 12), content!],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 18),
                if (stackActions)
                  for (var i = actions.length - 1; i >= 0; i--) ...[
                    actions[i],
                    if (i > 0) const SizedBox(height: 10),
                  ]
                else
                  Row(
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(child: actions[i]),
                      ],
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum CnDialogKind { neutral, primary, danger }

/// One dialog button: cream (neutral), Moringa (primary) or Pepper (danger).
class CnDialogButton extends StatelessWidget {
  const CnDialogButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = CnDialogKind.neutral,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final CnDialogKind kind;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      CnDialogKind.neutral => (CnColors.surfaceContainerLow, CnColors.primaryContainer),
      CnDialogKind.primary => (CnColors.primaryContainer, CnColors.inverseOnSurface),
      CnDialogKind.danger => (CnColors.tertiaryContainer, Colors.white),
    };
    final enabled = onTap != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onTap!();
              }
            : null,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: busy
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
                  )
                : Text(
                    label,
                    textAlign: TextAlign.center,
                    style: CnText.titleSm.copyWith(color: fg),
                  ),
          ),
        ),
      ),
    );
  }
}
