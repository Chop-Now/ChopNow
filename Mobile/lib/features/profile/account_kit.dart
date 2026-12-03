import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_top_bar.dart';

/// Pieces shared by the account, notification, help and legal screens
/// (Stitch flows 8A and 8B).

/// Back arrow, the screen's name, and an optional action on the right
/// (for example "Mark all read"). [fallback] is where Back goes when the
/// screen was opened with nothing behind it (a notification tap, a deep link).
class AccountTopBar extends StatelessWidget {
  const AccountTopBar({
    super.key,
    required this.title,
    this.trailing,
    this.fallback = '/profile',
    this.centerTitle = true,
    this.onBackOverride,
  });

  final String title;
  final Widget? trailing;
  final String fallback;
  final bool centerTitle;

  /// Replaces the normal Back (for a screen with steps, where Back first
  /// returns to the previous step).
  final VoidCallback? onBackOverride;

  @override
  Widget build(BuildContext context) {
    return CnTopBar(
      caption: title,
      onBack: () => _back(context),
      trailing: trailing,
    );
  }

  void _back(BuildContext context) {
    if (onBackOverride != null) return onBackOverride!();
    context.canPop() ? context.pop() : context.go(fallback);
  }
}

/// A small text action for the top bar ("Mark all read").
class TopBarTextAction extends StatelessWidget {
  const TopBarTextAction({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, maxWidth: 110),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.end,
              maxLines: 2,
              style: CnText.labelMd.copyWith(
                fontWeight: FontWeight.w700,
                color: onTap == null
                    ? CnColors.onPrimaryContainer.withValues(alpha: 0.6)
                    : CnColors.sunnyYellow,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A white (or tinted) rounded card with the design's soft shadow.
class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.child,
    this.color = CnColors.surfaceContainerLowest,
    this.padding = const EdgeInsets.all(CnSpace.md),
    this.radius = CnRadius.lg,
    this.shadow = CnShadow.sm,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final List<BoxShadow> shadow;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: shadow,
        ),
        child: child,
      );
}

/// "ACCOUNT & FEATURES", "SUPPORT & LEGAL" and similar small caps labels.
class AccountSectionLabel extends StatelessWidget {
  const AccountSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, CnSpace.md, 4, CnSpace.sm),
        child: Text(
          text.toUpperCase(),
          style: CnText.labelSm.copyWith(
            color: CnColors.onSurfaceVariant,
            letterSpacing: 0.8,
          ),
        ),
      );
}

/// One tappable row: a round icon tile, a label, an optional small badge or
/// hint on the right, then a chevron.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.hint,
    this.hintColor = CnColors.secondaryFixed,
    this.hintTextColor = CnColors.onSecondaryContainer,
    this.iconBackground = CnColors.primaryFixed,
    this.iconColor = CnColors.primaryContainer,
    this.labelColor = CnColors.primary,
    this.chevron = true,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;
  final String? hint;
  final Color hintColor;
  final Color hintTextColor;
  final Color iconBackground;
  final Color iconColor;
  final Color labelColor;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(width: CnSpace.md - 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style:
                              CnText.bodySemibold.copyWith(color: labelColor)),
                      if (subtitle != null)
                        Text(subtitle!,
                            style: CnText.labelMd.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w400)),
                    ],
                  ),
                ),
                if (hint != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: hintColor,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(
                        hint!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelSm.copyWith(color: hintTextColor),
                      ),
                    ),
                  ),
                ],
                if (chevron) ...[
                  const SizedBox(width: 4),
                  const Icon(Symbols.chevron_right,
                      size: 22, color: CnColors.outline),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin divider between rows inside one card.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 36 + CnSpace.md - 4),
        child: Container(height: 1, color: const Color(0x14123F30)),
      );
}

/// The white hairline card of the profile and settings frames: a sand outline
/// and a thin sand shadow along the bottom edge.
class HairlineCard extends StatelessWidget {
  const HairlineCard({
    super.key,
    required this.child,
    this.borderColor = CnColors.outlineVariant,
    this.color = Colors.white,
  });

  final Widget child;
  final Color borderColor;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(color: borderColor, offset: const Offset(0, 2))
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CnRadius.xl - 1),
          child: child,
        ),
      );
}

/// Rows inside a [HairlineCard], with a hairline between each.
class HairlineRows extends StatelessWidget {
  const HairlineRows({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => HairlineCard(
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Container(height: 1, color: CnColors.outlineVariant),
              rows[i],
            ],
          ],
        ),
      );
}

/// One row of the profile frame: a plain outline icon, a green label, an
/// optional grey note and a chevron.
class HairlineRow extends StatelessWidget {
  const HairlineRow({
    super.key,
    required this.icon,
    required this.label,
    this.note,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: note == null ? label : '$label, $note',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(icon, size: 24, color: CnColors.primaryContainer),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(label,
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.primaryContainer)),
                  ),
                  if (note != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: Text(note!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                    ),
                  ],
                  const SizedBox(width: 6),
                  const Icon(Symbols.chevron_right,
                      size: 22, color: CnColors.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      );
}

/// The small spaced mono caption above a group ("ACCOUNT & FEATURES").
class MonoSectionLabel extends StatelessWidget {
  const MonoSectionLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          header: true,
          child: Text(
            text.toUpperCase(),
            style: CnText.monoCustom(
              size: 11,
              line: 16,
              tracking: 0.24,
              color: color ?? CnColors.onSurfaceVariant,
            ),
          ),
        ),
      );
}

/// The app's name for a person: first and last name, or a fallback.
String displayName(String? first, String? last, {String fallback = 'You'}) {
  final n = '${first ?? ''} ${last ?? ''}'.trim();
  return n.isEmpty ? fallback : n;
}

/// "AM" for Aline Mugisha; "?" when there is no name at all.
String initialsOf(String? first, String? last) {
  String ch(String? s) {
    final t = (s ?? '').trim();
    return t.isEmpty ? '' : t.substring(0, 1).toUpperCase();
  }

  final v = '${ch(first)}${ch(last)}';
  return v.isEmpty ? '?' : v;
}

/// A round profile picture, or the person's initials when there is none
/// (or it fails to load).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.initials,
    this.url,
    this.size = 56,
    this.background = CnColors.forest,
    this.foreground = CnColors.sunnyYellow,
  });

  final String initials;
  final String? url;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        initials,
        style: CnText.antonCustom(
          size: size * 0.46,
          line: size * 0.5,
          color: foreground,
        ),
      ),
    );
    final u = url;
    if (u == null || u.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        u,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}
