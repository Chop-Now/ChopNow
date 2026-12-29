import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/fulfillment_provider.dart';
import '../../core/utils/address_text.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_image.dart';
import '../../ui/widgets/cn_top_bar.dart';
import '../home/discovery_header.dart';
import '../../ui/widgets/cn_sheet.dart';
import 'address_picker.dart';

/// Cart (Stitch: "Cart - Pickup" and "Cart - Delivery"): your items grouped by
/// shop, a Pickup / Delivery switch, where and when to collect or where it
/// goes, and the order summary. Delivery is priced by the courier for the exact
/// address at checkout, so the cart says so instead of guessing a fee.
class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    _notes = TextEditingController(text: ref.read(deliveryNotesProvider));
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirmClear() async {
    HapticFeedback.mediumImpact();
    final yes = await showCnConfirm(
      context,
      title: 'Clear cart?',
      message: 'Remove all items from your cart?',
      cancelLabel: 'Keep items',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (yes) ref.read(cartProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(cartProvider);
    final fulfillment = ref.watch(effectiveFulfillmentProvider);
    final pickupOnly = ref.watch(pickupOnlyItemsProvider);
    final user = ref.watch(currentUserProvider);
    final selectedId = ref.watch(selectedAddressIdProvider);
    final address = resolveDeliveryAddress(
        user?.addresses ?? const <UserAddress>[], selectedId);
    final now = widget.clock();
    final count = items.fold<int>(0, (s, i) => s + i.quantity);

    // Group by shop, keeping the order they were added.
    final shops = <String, List<CartItem>>{};
    for (final i in items) {
      shops.putIfAbsent(i.listing.businessId, () => []).add(i);
    }

    final subtotal =
        items.fold<double>(0, (s, i) => s + i.listing.price * i.quantity);
    final total = items.fold<double>(0, (s, i) => s + i.subtotal);
    final saved = (subtotal - total).clamp(0, double.infinity).toDouble();
    final delivery = fulfillment == 'delivery';

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          DiscoveryHeader(
            title: 'Your cart',
            back: true,
            fallbackRoute: '/home',
            trailing: items.isEmpty
                ? null
                : CnTopBarLink(label: 'Clear cart', onTap: _confirmClear),
          ),
          Expanded(
            child: items.isEmpty
                ? const _Empty()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                        CnSpace.margin - 4, 20, CnSpace.margin - 4, 24),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              'YOUR CART',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.antonCustom(
                                size: 44,
                                line: 44,
                                color: CnColors.primaryContainer,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: CnColors.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text(
                              count == 1 ? '1 item' : '$count items',
                              style: CnText.custom(
                                size: 14,
                                line: 18,
                                weight: FontWeight.w700,
                                color: CnColors.primaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _Toggle(
                        value: fulfillment,
                        deliveryOff: pickupOnly.isNotEmpty,
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          ref.read(fulfillmentProvider.notifier).state = v;
                        },
                      ),
                      if (pickupOnly.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _PickupOnlyNote(
                            names: pickupOnly,
                            wholeCart: pickupOnly.length == items.length),
                      ],
                      const SizedBox(height: 16),
                      if (delivery) ...[
                        const _CourierBanner(),
                        const SizedBox(height: 16),
                        _AddressCard(address: address, notes: _notes),
                        const SizedBox(height: 16),
                      ],
                      for (final e in shops.entries) ...[
                        _ShopCard(
                          items: e.value,
                          now: now,
                          pickup: !delivery,
                        ),
                        const SizedBox(height: 16),
                      ],
                      _Summary(
                        count: count,
                        subtotal: subtotal,
                        saved: saved,
                        total: total,
                        delivery: delivery,
                      ),
                    ],
                  ),
          ),
          if (items.isNotEmpty)
            _CheckoutBar(
              total: total,
              delivery: delivery,
              needsAddress: delivery && address == null,
            ),
        ],
      ),
    );
  }
}

// ── Pieces ────────────────────────────────────────────────────────────────────
class _Toggle extends StatelessWidget {
  const _Toggle(
      {required this.value, required this.onChanged, this.deliveryOff = false});

  final String value;
  final ValueChanged<String> onChanged;

  /// A shop in the cart is pickup only: the Delivery side is greyed out.
  final bool deliveryOff;

  @override
  Widget build(BuildContext context) {
    Widget seg(String key, IconData icon, String label) {
      final on = value == key;
      final off = deliveryOff && key == 'delivery';
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          enabled: !off,
          label: off ? '$label, not available for this cart' : label,
          excludeSemantics: true,
          onTap: off ? null : () => onChanged(key),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: off ? null : () => onChanged(key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: on ? CnColors.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(CnRadius.md),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: CnText.labelLg.copyWith(
                      fontWeight: FontWeight.w700,
                      color: on
                          ? Colors.white
                          : off
                              ? CnColors.onSurfaceVariant
                                  .withValues(alpha: 0.45)
                              : CnColors.primaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.base),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        children: [
          seg('pickup', Symbols.storefront, 'Pickup'),
          seg('delivery', Symbols.two_wheeler, 'Delivery'),
        ],
      ),
    );
  }
}

class _PickupOnlyNote extends StatelessWidget {
  const _PickupOnlyNote({required this.names, required this.wholeCart});

  final List<String> names;

  /// Nothing would be left to deliver without these items.
  final bool wholeCart;

  @override
  Widget build(BuildContext context) {
    final one = names.length == 1;
    final what = switch (names.length) {
      1 => '${names.first} is',
      2 => '${names.first} and ${names.last} are',
      _ => '${names.length} items are',
    };
    final rest = wholeCart
        ? ''
        : ', or remove ${one ? 'it' : 'them'} to have the rest delivered';
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.base),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Symbols.storefront,
                size: 20, color: CnColors.primaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$what pickup only, so this cart cannot be delivered. Collect your order yourself$rest.',
                style: CnText.bodyMd.copyWith(
                    color: CnColors.primaryContainer,
                    fontWeight: FontWeight.w400),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourierBanner extends StatelessWidget {
  const _CourierBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: CnColors.primaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: CnColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(Symbols.electric_moped,
                size: 26, color: CnColors.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CHOPNOW COURIER',
                  style: CnText.labelSm.copyWith(
                    color: CnColors.secondaryContainer,
                    letterSpacing: 0.05 * 11,
                  ),
                ),
                Text('Delivered to your door',
                    style:
                        CnText.headlineMd.copyWith(color: CnColors.onPrimary)),
                Text(
                  'The delivery price and arrival time are confirmed at checkout.',
                  style: CnText.bodyMd.copyWith(
                      color: CnColors.primaryFixedDim,
                      fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddressCard extends ConsumerWidget {
  const _AddressCard({required this.address, required this.notes});

  final UserAddress? address;
  final TextEditingController notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = address;
    void choose() {
      HapticFeedback.selectionClick();
      chooseDeliveryAddress(context, ref);
    }

    return Container(
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        boxShadow: CnShadow.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.location_on,
                  size: 22, color: CnColors.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Delivery address',
                    style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
              ),
              CnInlineLink(
                label: a == null ? 'Add address' : 'Edit address',
                color: CnColors.secondary,
                style: CnText.labelMd,
                onTap: () => a == null
                    ? addDeliveryAddress(context, ref)
                    : editDeliveryAddress(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            button: true,
            label: a == null
                ? 'Add where we should deliver'
                : 'Delivering to ${a.label}, ${a.street}. Tap to choose another address',
            excludeSemantics: true,
            onTap: choose,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: choose,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.base),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                          color: CnColors.surfaceContainer,
                          shape: BoxShape.circle),
                      child: Icon(
                          a == null
                              ? Symbols.add_location
                              : (a.label.toLowerCase() == 'work'
                                  ? Symbols.work
                                  : Symbols.home),
                          size: 18,
                          color: CnColors.onSurface),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: a == null
                          ? Text(
                              'Add where we should deliver',
                              style: CnText.bodySemibold
                                  .copyWith(color: CnColors.onSurface),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.labelMd.copyWith(
                                      color: CnColors.onSurfaceVariant),
                                ),
                                Text(
                                  a.street,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.bodySemibold
                                      .copyWith(color: CnColors.onSurface),
                                ),
                                Text(
                                  a.city ?? 'Kigali',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.bodyMd.copyWith(
                                      color: CnColors.onSurfaceVariant,
                                      fontWeight: FontWeight.w400),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Symbols.chevron_right,
                        size: 22, color: CnColors.primaryContainer),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Delivery notes for courier',
              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: notes,
                    maxLength: 200,
                    maxLines: 2,
                    minLines: 1,
                    textInputAction: TextInputAction.done,
                    onChanged: (v) =>
                        ref.read(deliveryNotesProvider.notifier).state = v,
                    cursorColor: CnColors.primary,
                    style: CnText.bodyMd.copyWith(
                        color: CnColors.onSurface, fontWeight: FontWeight.w400),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      hintText: 'e.g. Blue gate, call on arrival',
                      hintStyle: CnText.bodyMd.copyWith(
                        color: CnColors.onSurfaceVariant.withValues(alpha: 0.6),
                        fontWeight: FontWeight.w400,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                const Icon(Symbols.edit_note,
                    size: 22, color: CnColors.outline),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShopCard extends ConsumerWidget {
  const _ShopCard(
      {required this.items, required this.now, required this.pickup});

  final List<CartItem> items;
  final DateTime now;
  final bool pickup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = items.first.listing;
    final distance = items
        .map((i) => i.listing.distance)
        .whereType<double>()
        .fold<double?>(null, (a, b) => a == null || b < a ? b : a);
    final area = first.areaLabel;
    final km = distance == null
        ? null
        : (distance < 1
            ? '${(distance * 1000).round()} m away'
            : '${distance.toStringAsFixed(1)} km away');
    final where = [km, area].whereType<String>().join(' • ');

    // The pickup window that fits every item: latest start, earliest end.
    final ends = items
        .map((i) => i.listing.endsAt)
        .whereType<DateTime>()
        .toList()
      ..sort();
    final starts = items
        .map((i) => i.listing.availableFrom)
        .whereType<DateTime>()
        .toList()
      ..sort();
    final windowListing = ends.isEmpty
        ? null
        : first.copyWithWindow(starts.isEmpty ? null : starts.last, ends.first);
    final window = windowListing?.pickupLabel?.replaceFirst('Pickup ', '');
    final closes =
        windowListing?.endsInLabel(now)?.replaceFirst('Ends in ', 'Closes in ');
    final addressText = shopAddressText(first.business?['address']);

    return Container(
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        boxShadow: CnShadow.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: CnColors.secondaryFixed, shape: BoxShape.circle),
                child: const Icon(Symbols.storefront,
                    size: 22, color: CnColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      first.businessName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.titleSm.copyWith(color: CnColors.onSurface),
                    ),
                    if (where.isNotEmpty)
                      Text(
                        where,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final i in items) ...[
            _ItemRow(item: i),
            const SizedBox(height: 10),
          ],
          if (pickup)
            Container(
              padding: const EdgeInsets.all(CnSpace.md),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Symbols.location_on,
                            size: 18, color: CnColors.primary),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${first.businessName} Pickup Counter',
                          style:
                              CnText.labelMd.copyWith(color: CnColors.primary),
                        ),
                      ),
                    ],
                  ),
                  if (closes != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: CnColors.tertiary,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Symbols.schedule,
                              size: 14, color: CnColors.onPrimary),
                          const SizedBox(width: 4),
                          Text(closes,
                              style: CnText.labelSm
                                  .copyWith(color: CnColors.onPrimary)),
                        ],
                      ),
                    ),
                  ],
                  if (addressText != null && addressText.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      addressText,
                      style: CnText.bodyMd.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w400),
                    ),
                  ],
                  if (window != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Symbols.timer,
                            size: 16, color: CnColors.secondary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            windowListing!.windowSpansDays
                                ? '${window[0].toUpperCase()}${window.substring(1)}'
                                : 'Today, $window',
                            style: CnText.labelSm.copyWith(
                                color: CnColors.onSurface,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 4),
                  CnInlineLink(
                    label: 'View directions on map',
                    trailing: Symbols.arrow_forward,
                    style: CnText.labelMd,
                    onTap: () => AppLinks.openDirections(
                      label: '${addressText ?? first.businessName}, Kigali',
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({required this.item});

  final CartItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = item.listing;
    final cart = ref.read(cartProvider.notifier);
    final off = l.discountPercent;
    final atMax = item.quantity >= l.quantity;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 64,
              height: 64,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CnImage(l.firstPhoto),
                  if (off > 0)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: CnColors.tertiaryContainer,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                        ),
                        child: Text('-$off%',
                            style: CnText.labelSm.copyWith(
                                fontSize: 9, color: CnColors.onPrimary)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      CnText.bodySemibold.copyWith(color: CnColors.onSurface),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 6,
                  children: [
                    Text(formatRwf(l.offerPrice),
                        style: CnText.priceDisplay
                            .copyWith(color: CnColors.primary, fontSize: 16)),
                    if (l.price > l.offerPrice)
                      Text(
                        formatRwf(l.price),
                        style: CnText.labelSm.copyWith(
                          color:
                              CnColors.onSurfaceVariant.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                  ],
                ),
                if (atMax)
                  Text(
                    'That is all they have',
                    style: CnText.labelSm.copyWith(
                        color: CnColors.tertiary, fontWeight: FontWeight.w500),
                  ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RoundBtn(
                        icon: item.quantity <= 1
                            ? Symbols.delete
                            : Symbols.remove,
                        label: item.quantity <= 1
                            ? 'Remove item'
                            : 'Decrease quantity',
                        danger: item.quantity <= 1,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          cart.decrementItem(l.id);
                        },
                      ),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${item.quantity}',
                          textAlign: TextAlign.center,
                          style: CnText.labelLg
                              .copyWith(color: CnColors.onSurface),
                        ),
                      ),
                      _RoundBtn(
                        icon: Symbols.add,
                        label: 'Add more',
                        filled: true,
                        enabled: !atMax,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          cart.addItem(l);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.danger = false,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final bool danger;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Opacity(
              opacity: enabled ? 1 : 0.4,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: filled ? CnColors.primary : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: filled
                      ? CnColors.onPrimary
                      : (danger ? CnColors.error : CnColors.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.count,
    required this.subtotal,
    required this.saved,
    required this.total,
    required this.delivery,
  });

  final int count;
  final double subtotal;
  final double saved;
  final double total;
  final bool delivery;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, Widget value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: CnText.bodyMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400)),
              ),
              value,
            ],
          ),
        );
    Text v(String t, {Color color = CnColors.onSurface}) =>
        Text(t, style: CnText.bodySemibold.copyWith(color: color));

    return Container(
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        boxShadow: CnShadow.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(delivery ? 'ORDER BREAKDOWN' : 'ORDER SUMMARY',
              style: CnText.antonCustom(
                  size: 24, line: 26, color: CnColors.primaryContainer)),
          const SizedBox(height: 12),
          line(count == 1 ? 'Subtotal (1 item)' : 'Subtotal ($count items)',
              v(formatRwf(subtotal))),
          if (saved > 0)
            line('Discount (Saved)',
                v('-${formatRwf(saved)}', color: CnColors.secondary)),
          if (delivery)
            line('Delivery fee',
                v('Confirmed at checkout', color: CnColors.primary))
          else
            line('Pickup Fee', v('Free', color: CnColors.primary)),
          Container(height: 1, color: CnColors.surfaceContainerHigh),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(delivery ? 'Items total' : 'Total',
                    style: CnText.headlineMd.copyWith(color: CnColors.primary)),
              ),
              Text(formatRwf(total),
                  style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckoutBar extends ConsumerWidget {
  const _CheckoutBar(
      {required this.total,
      required this.delivery,
      required this.needsAddress});

  final double total;
  final bool delivery;
  final bool needsAddress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.97),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1A161410), offset: Offset(0, -8), blurRadius: 24)
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(CnSpace.margin, 12, CnSpace.margin, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (needsAddress)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Add a delivery address to continue.',
                    style: CnText.labelMd.copyWith(color: CnColors.tertiary),
                  ),
                ),
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        delivery ? 'Items total' : 'Total',
                        style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w500),
                      ),
                      Text(formatRwf(total),
                          style: CnText.priceDisplay
                              .copyWith(color: CnColors.primary)),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: CnButton.cta(
                      label: 'Checkout',
                      trailing: Symbols.arrow_forward,
                      shadow: CnShadow.md,
                      onPressed: needsAddress
                          ? () => addDeliveryAddress(context, ref)
                          : () => context.push('/checkout'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(CnSpace.margin),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 144,
              height: 144,
              decoration: BoxDecoration(
                color: CnColors.secondaryContainer.withValues(alpha: 0.4),
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.shopping_bag,
                  size: 64, fill: 1, color: CnColors.primary),
            ),
          ),
          const SizedBox(height: 20),
          Text('YOUR CART IS EMPTY',
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text(
            'Find discounted meals near you and rescue them from waste.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(
                color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
          ),
          const SizedBox(height: 24),
          CnButton.cta(
            label: 'Browse deals',
            trailing: Symbols.arrow_forward,
            shadow: CnShadow.md,
            onPressed: () => context.go('/browse'),
          ),
        ],
      ),
    );
  }
}
