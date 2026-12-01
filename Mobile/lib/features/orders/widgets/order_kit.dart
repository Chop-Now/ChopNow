import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/order_model.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/utils/app_links.dart';
import '../../../core/utils/order_display.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_header_panel.dart' show CnHeaderCircle;
import '../../../ui/widgets/cn_image.dart';
import '../../../ui/widgets/cn_top_bar.dart';
import 'delivery_info_card.dart' show telUri;

/// The small pieces the order screens share (Stitch flow 6): the top bar with
/// back / help / profile, the status pill, the progress stepper, cards, and
/// the help sheet.

/// The Moringa top bar of the order screens: back, the logo with a small
/// caption ("ORDER CN-20481"), and a Help circle on the right.
class OrderTopBar extends ConsumerWidget {
  const OrderTopBar({super.key, this.orderId, this.onBack, this.caption});

  /// The order the Help sheet is about (offers "Report a problem" for it).
  final String? orderId;
  final VoidCallback? onBack;

  /// Mono line under the logo; defaults to "ORDERS".
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CnTopBar(
      caption: caption ?? 'Orders',
      onBack: onBack ??
          () => context.canPop() ? context.pop() : context.go('/orders'),
      trailing: CnHeaderCircle(
        icon: Symbols.help,
        label: 'Help and support',
        onTap: () => showOrderHelp(context, orderId: orderId),
      ),
    );
  }
}

/// A rounded status label ("Ready for pickup", "Completed"...).
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill(this.order, {super.key, this.uppercase = false});

  final Order order;

  /// The history cards print it in capitals, the detail header does not.
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (order.status) {
      'ready_for_pickup' => (
          CnColors.secondaryContainer,
          CnColors.onSecondaryContainer,
          null
        ),
      'out_for_delivery' => (
          CnColors.primaryContainer,
          CnColors.secondaryContainer,
          Symbols.two_wheeler
        ),
      'preparing' => (
          CnColors.secondaryFixed,
          CnColors.onSecondaryFixed,
          Symbols.skillet
        ),
      'completed' => (
          CnColors.primaryFixed,
          CnColors.onPrimaryFixedVariant,
          Symbols.check_circle
        ),
      'cancelled' => (
          CnColors.errorContainer,
          CnColors.onErrorContainer,
          Symbols.cancel
        ),
      'paid' || 'confirmed' => (
          CnColors.secondaryContainer,
          CnColors.onSecondaryContainer,
          null
        ),
      _ => (
          CnColors.surfaceContainerHigh,
          CnColors.onSurfaceVariant,
          Symbols.hourglass_empty
        ),
    };
    final label =
        uppercase ? order.statusLabel.toUpperCase() : order.statusLabel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, fill: 1, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CnText.labelSm.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// The round shop picture on a card, or a storefront if there is none.
class ShopAvatar extends StatelessWidget {
  const ShopAvatar({super.key, this.url, this.size = 48});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: ClipOval(
          child: CnImage(url, icon: Symbols.storefront, iconSize: size * 0.45),
        ),
      );
}

/// A white card with the design's soft shadow.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.child,
    this.color = CnColors.surfaceContainerLowest,
    this.padding = const EdgeInsets.all(CnSpace.md),
    this.radius = CnRadius.base,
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

/// The row of step bubbles on a line, filled up to where the order is.
class OrderStepper extends StatelessWidget {
  const OrderStepper({
    super.key,
    required this.steps,
    required this.delivery,
    this.compact = false,
  });

  final OrderSteps steps;
  final bool delivery;

  /// The 4-step version on the tracking screen (bigger bubbles).
  final bool compact;

  IconData _icon(int i) {
    final n = steps.labels.length;
    if (compact) {
      return const [
        Symbols.check,
        Symbols.skillet,
        Symbols.two_wheeler,
        Symbols.task_alt,
      ][i.clamp(0, 3)];
    }
    if (i == n - 1) return Symbols.done_all;
    if (i == n - 2) {
      return delivery ? Symbols.two_wheeler : Symbols.shopping_bag;
    }
    return const [
      Symbols.payments,
      Symbols.task_alt,
      Symbols.skillet
    ][i.clamp(0, 2)];
  }

  @override
  Widget build(BuildContext context) {
    final n = steps.labels.length;
    final base = compact ? 38.0 : 28.0;
    final big = compact ? 40.0 : 32.0;
    return LayoutBuilder(builder: (context, c) {
      final colW = c.maxWidth / n;
      final line = colW / 2;
      return Stack(
        children: [
          // The grey track and the filled part of it.
          Positioned(
            left: line,
            right: line,
            top: (big / 2) - (compact ? 1 : 2),
            child: Stack(
              children: [
                Container(
                  height: compact ? 2 : 4,
                  decoration: BoxDecoration(
                    color: compact
                        ? CnColors.outlineVariant
                        : CnColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                ),
                if (!compact)
                  FractionallySizedBox(
                    widthFactor: steps.progress,
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: CnColors.primaryContainer,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < n; i++)
                SizedBox(
                  width: colW,
                  child: Column(
                    children: [
                      SizedBox(
                        height: big,
                        child: Center(
                          child: _Bubble(
                            done: steps.isDone(i),
                            current: steps.isCurrent(i),
                            icon: _icon(i),
                            size: steps.isCurrent(i) ? big : base,
                            compact: compact,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 10 : 6),
                      // One line that shrinks a little rather than breaking a word.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          steps.labels[i],
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: (steps.isCurrent(i)
                                  ? (compact
                                          ? CnText.bodySemibold
                                          : CnText.labelSm)
                                      .copyWith(
                                          color: compact
                                              ? CnColors.primary
                                              : CnColors.onSurface)
                                  : (compact ? CnText.bodyMd : CnText.labelSm)
                                      .copyWith(
                                          color: steps.isDone(i)
                                              ? CnColors.primary
                                              : CnColors.onSurfaceVariant))
                              .copyWith(
                            fontWeight: steps.isCurrent(i) ||
                                    (compact && steps.isDone(i))
                                ? FontWeight.w700
                                : (compact ? FontWeight.w400 : FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      );
    });
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.done,
    required this.current,
    required this.icon,
    required this.size,
    required this.compact,
  });

  final bool done;
  final bool current;
  final IconData icon;
  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      // The tracking page: dark tick, yellow "now", empty ring still to come.
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: current
              ? CnColors.secondaryContainer
              : (done
                  ? CnColors.primaryContainer
                  : CnColors.surfaceContainerLowest),
          shape: BoxShape.circle,
          border: Border.all(
            color: current || done
                ? CnColors.primaryContainer
                : CnColors.outlineVariant,
            width: 3,
          ),
        ),
        child: done && !current
            ? Icon(Symbols.check,
                size: size * 0.5,
                weight: 700,
                color: CnColors.secondaryContainer)
            : null,
      );
    }
    final Color bg;
    final Color fg;
    final IconData shown;
    if (current) {
      bg = CnColors.secondaryContainer;
      fg = CnColors.onSecondaryContainer;
      shown = icon;
    } else if (done) {
      bg = CnColors.primaryContainer;
      fg = CnColors.onPrimary;
      shown = Symbols.check;
    } else {
      bg = CnColors.surfaceVariant;
      fg = CnColors.onSurfaceVariant;
      shown = icon;
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        boxShadow: current ? CnShadow.md : (done ? CnShadow.sm : null),
      ),
      child: Icon(shown,
          size: size * 0.57, fill: current || done ? 1 : 0, color: fg),
    );
  }
}

/// A "label ........ value" line (receipt rows, case details).
class OrderKeyValue extends StatelessWidget {
  const OrderKeyValue(this.label, this.value, {super.key, this.valueWidget});

  final String label;
  final String value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget ??
                  Text(
                    value,
                    textAlign: TextAlign.right,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                  ),
            ),
          ),
        ],
      );
}

/// Opens the Help sheet: report a problem with this order, call or email
/// support, read the FAQ. Only the contact details ChopNow has set are shown.
Future<void> showOrderHelp(BuildContext context, {String? orderId}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: CnColors.surfaceContainerLowest,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _HelpSheet(orderId: orderId, parentContext: context),
  );
}

class _HelpSheet extends ConsumerWidget {
  const _HelpSheet({required this.orderId, required this.parentContext});

  final String? orderId;
  final BuildContext parentContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final phone = settings?.supportPhone?.trim();
    final email = settings?.supportEmail?.trim();
    final hasPhone = phone != null && phone.isNotEmpty;
    final hasEmail = email != null && email.isNotEmpty;

    Widget row(
        IconData icon, String label, String? detail, VoidCallback onTap) {
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              children: [
                Icon(icon, size: 22, color: CnColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: CnText.bodySemibold
                              .copyWith(color: CnColors.onSurface)),
                      if (detail != null)
                        Text(detail,
                            style: CnText.labelMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  ),
                ),
                const Icon(Symbols.chevron_right,
                    size: 20, color: CnColors.outline),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        CnSpace.margin,
        12,
        CnSpace.margin,
        CnSpace.lg + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 6,
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('HOW CAN WE HELP?',
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 16),
          if (orderId != null) ...[
            row(Symbols.flag, 'Report a problem with this order', null, () {
              Navigator.of(context).pop();
              parentContext.push('/orders/$orderId/dispute');
            }),
            const SizedBox(height: 8),
          ],
          if (hasPhone) ...[
            row(Symbols.call, 'Call support', phone, () {
              HapticFeedback.lightImpact();
              AppLinks.open(telUri(phone));
            }),
            const SizedBox(height: 8),
          ],
          if (hasEmail) ...[
            row(Symbols.mail, 'Email support', email, () {
              AppLinks.open('mailto:$email');
            }),
            const SizedBox(height: 8),
          ],
          row(Symbols.help, 'Help centre', 'Questions and answers', () {
            AppLinks.open(AppLinks.faq);
          }),
        ],
      ),
    );
  }
}
