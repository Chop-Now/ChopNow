import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/utils/listing_display.dart' show formatRwf;
import '../../core/utils/order_display.dart' show windowLabel;
import '../../core/utils/shop_pins.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'browse_view_toggle.dart';
import 'discovery_header.dart';
import 'discovery_providers.dart';
import 'filters_sheet.dart';

/// Stitch flow 3: Browse, map view ("Nearby vendors"). Each shop with a real
/// map point is a pin; the selected one shows its cheapest price, and the card
/// strip at the bottom has the shop's deals summary and a "View Store" link.
///
/// Not built from Stitch: the heart on each card (favourites are per deal, not
/// per shop). Shops the server has no real location for are left off the map.
class BrowseMapScreen extends ConsumerStatefulWidget {
  const BrowseMapScreen({
    super.key,
    this.showTiles = true,
    this.clock = DateTime.now,
  });

  /// Map pictures come from the internet; tests turn them off.
  final bool showTiles;
  final DateTime Function() clock;

  @override
  ConsumerState<BrowseMapScreen> createState() => _BrowseMapScreenState();
}

const _kigali = LatLng(-1.9441, 30.0619);
const double _cardWidth = 310;
const double _cardGap = 12;

/// How tall the card strip is: the card plus its shadow, taller when the
/// person has made text larger.
double stripHeight(BuildContext context) {
  final f = MediaQuery.textScalerOf(context).scale(10) / 10;
  return 152 + (f - 1) * 100;
}

/// The chips along the top, in the order Stitch draws them.
const _chipOrder = [
  'All',
  'Bakery & Breads',
  'Organic Veggies',
  'Fresh Fruits',
  'Dairy Products',
  'Instant Food',
  'Drinks',
  'Grains & Cereals',
];

IconData _chipIcon(String label) => switch (label) {
      'Bakery & Breads' => Symbols.bakery_dining,
      'Organic Veggies' => Symbols.eco,
      'Fresh Fruits' => Symbols.nutrition,
      'Dairy Products' => Symbols.egg,
      'Instant Food' => Symbols.fastfood,
      'Drinks' => Symbols.coffee,
      'Grains & Cereals' => Symbols.grain,
      _ => Symbols.apps,
    };

IconData shopIcon(String type) => switch (type.toLowerCase()) {
      'bakery' => Symbols.bakery_dining,
      'cafe' || 'coffee_shop' || 'coffee' => Symbols.local_cafe,
      'restaurant' => Symbols.restaurant,
      'juice_bar' || 'juice' => Symbols.local_drink,
      _ => Symbols.storefront,
    };

class _BrowseMapScreenState extends ConsumerState<BrowseMapScreen> {
  final _map = MapController();
  final _strip = ScrollController();
  int _selected = 0;
  bool _fitted = false;
  bool _showRadius = false;

  @override
  void dispose() {
    _strip.dispose();
    _map.dispose();
    super.dispose();
  }

  void _select(List<ShopPin> pins, int i, {bool moveMap = true, bool scroll = true}) {
    if (i < 0 || i >= pins.length) return;
    setState(() => _selected = i);
    if (moveMap) {
      final z = _map.camera.zoom;
      _map.move(LatLng(pins[i].lat, pins[i].lng), z < 13 ? 14 : z);
    }
    if (scroll && _strip.hasClients) {
      _strip.animateTo(
        (i * (_cardWidth + _cardGap)).clamp(0, _strip.position.maxScrollExtent),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _fitOnce(List<ShopPin> pins, UserPosition? me) {
    if (_fitted) return;
    _fitted = true;
    final pts = [
      for (final p in pins) LatLng(p.lat, p.lng),
      if (me != null) LatLng(me.lat, me.lng),
    ];
    if (pts.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (pts.length == 1) {
        _map.move(pts.first, 14);
      } else {
        _map.fitCamera(CameraFit.coordinates(
          coordinates: pts,
          padding: const EdgeInsets.fromLTRB(96, 200, 96, 240),
          maxZoom: 15,
        ));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(filteredListingsProvider);
    final me = ref.watch(currentPositionProvider).valueOrNull;
    final category = ref.watch(selectedCategoryProvider);

    final pins = async.maybeWhen(
      data: (raw) => shopPins(
        raw.map((x) => Listing.fromJson(x as Map<String, dynamic>)),
      ),
      orElse: () => const <ShopPin>[],
    );
    if (pins.isNotEmpty) _fitOnce(pins, me);
    final selected = pins.isEmpty ? null : pins[_selected.clamp(0, pins.length - 1)];
    final center = me != null ? LatLng(me.lat, me.lng) : _kigali;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const DiscoveryHeader(title: 'Nearby vendors'),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    label: 'Map of nearby vendors',
                    child: FlutterMap(
                      mapController: _map,
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom: 13,
                        minZoom: 8,
                        maxZoom: 18,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                      ),
                      children: [
                        if (widget.showTiles)
                          TileLayer(
                            urlTemplate:
                                'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                            subdomains: const ['a', 'b', 'c', 'd'],
                            userAgentPackageName: 'com.chopnow.chopnow',
                          ),
                        if (me != null && _showRadius)
                          CircleLayer(circles: [
                            CircleMarker(
                              point: LatLng(me.lat, me.lng),
                              radius: kMaxDistanceKm * 1000,
                              useRadiusInMeter: true,
                              color: CnColors.primaryContainer.withValues(alpha: 0.08),
                              borderColor: CnColors.primaryContainer.withValues(alpha: 0.5),
                              borderStrokeWidth: 2,
                            ),
                          ]),
                        MarkerLayer(markers: [
                          if (me != null)
                            Marker(
                              point: LatLng(me.lat, me.lng),
                              width: 22,
                              height: 22,
                              child: const _MeDot(),
                            ),
                          for (var i = 0; i < pins.length; i++)
                            if (i != _selected)
                              Marker(
                                point: LatLng(pins[i].lat, pins[i].lng),
                                width: 44,
                                height: 44,
                                child: _Pin(
                                  pin: pins[i],
                                  selected: false,
                                  onTap: () => _select(pins, i),
                                ),
                              ),
                          // Drawn last so the selected pin sits on top.
                          if (selected != null)
                            Marker(
                              point: LatLng(selected.lat, selected.lng),
                              width: 56,
                              height: 56,
                              child: _Pin(
                                pin: selected,
                                selected: true,
                                onTap: () {},
                              ),
                            ),
                        ]),
                      ],
                    ),
                  ),
                ),
                // Search, view switch and category chips.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            CnSpace.margin, CnSpace.sm, CnSpace.margin, 0),
                        child: _SearchPill(
                          onSearch: () => context.push('/search'),
                          onFilters: () async {
                            var raw = <dynamic>[];
                            try {
                              raw = await ref.read(listingsProvider.future);
                            } catch (_) {}
                            if (!context.mounted) return;
                            showFiltersSheet(context, ref, raw: raw);
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            CnSpace.margin, CnSpace.sm, CnSpace.margin, 0),
                        child: BrowseViewToggle(
                          mapSelected: true,
                          translucent: true,
                          onList: () => context.canPop()
                              ? context.pop()
                              : context.go('/browse'),
                          onMap: () {},
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(
                            CnSpace.margin, CnSpace.sm, CnSpace.margin, 4),
                        child: Row(
                          children: [
                            for (final label in _chipOrder) ...[
                              _CategoryChip(
                                label: label,
                                selected: label == category,
                                onTap: () {
                                  ref.read(selectedCategoryProvider.notifier).state = label;
                                  setState(() => _selected = 0);
                                },
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Map buttons.
                Positioned(
                  right: CnSpace.margin,
                  bottom: stripHeight(context) + 24,
                  child: Column(
                    children: [
                      _RoundButton(
                        icon: Symbols.my_location,
                        label: 'Center on my location',
                        onTap: () {
                          _map.move(center, me == null ? 13 : 15);
                          if (me == null) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('Turn on location to see where you are.'),
                              duration: Duration(seconds: 2),
                            ));
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      _RoundButton(
                        icon: Symbols.radar,
                        label: 'Food surplus radius',
                        active: _showRadius,
                        onTap: () {
                          if (me == null) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('Turn on location to see your area.'),
                              duration: Duration(seconds: 2),
                            ));
                            return;
                          }
                          setState(() => _showRadius = !_showRadius);
                        },
                      ),
                    ],
                  ),
                ),
                // The shop cards, or why there are none.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: CnSpace.sm,
                  child: _Bottom(
                    async: async,
                    pins: pins,
                    controller: _strip,
                    selected: _selected,
                    now: widget.clock(),
                    onRetry: () => ref.invalidate(listingsProvider),
                    onSettled: (i) => _select(pins, i, scroll: false),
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

class _MeDot extends StatelessWidget {
  const _MeDot();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Your location',
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF2F6BFF),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: CnShadow.sm,
          ),
        ),
      );
}

class _Pin extends StatelessWidget {
  const _Pin({required this.pin, required this.selected, required this.onTap});

  final ShopPin pin;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = selected ? 48.0 : 36.0;
    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? CnColors.secondaryContainer : CnColors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: CnShadow.md,
      ),
      child: Icon(
        shopIcon(pin.type),
        size: selected ? 26 : 20,
        color: selected ? CnColors.onSecondaryContainer : CnColors.onPrimary,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '${pin.name}, from ${formatRwf(pin.fromPrice)}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            circle,
            if (selected && pin.fromPrice > 0)
              Positioned(
                bottom: 52,
                child: UnconstrainedBox(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: CnColors.primary,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                      boxShadow: CnShadow.md,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: CnColors.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text('from ${formatRwf(pin.fromPrice)}',
                            softWrap: false,
                            style: CnText.labelSm
                                .copyWith(color: CnColors.onPrimary)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onSearch, required this.onFilters});

  final VoidCallback onSearch;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(CnRadius.full),
        boxShadow: CnShadow.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Search vendors or food',
              excludeSemantics: true,
              onTap: onSearch,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSearch,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: CnColors.surfaceContainerHigh,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Symbols.search,
                            size: 22, color: CnColors.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Search vendors or food...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Filters',
            excludeSemantics: true,
            onTap: onFilters,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onFilters,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: CnColors.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.tune,
                      size: 20, color: CnColors.onSurface),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected
                ? CnColors.primary
                : CnColors.surfaceContainerLowest.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(CnRadius.full),
            boxShadow: selected ? CnShadow.sm : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != 'All') ...[
                Icon(_chipIcon(label),
                    size: 18,
                    color: selected ? CnColors.sunnyYellow : CnColors.secondary),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: CnText.labelMd.copyWith(
                      color: selected ? CnColors.onPrimary : CnColors.onSurface)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: active ? CnColors.primary : CnColors.surfaceContainerLowest,
            shape: BoxShape.circle,
            boxShadow: CnShadow.md,
          ),
          child: Icon(icon,
              size: 24, color: active ? CnColors.sunnyYellow : CnColors.primary),
        ),
      ),
    );
  }
}

/// The strip of shop cards, or a message when there is nothing to show.
class _Bottom extends StatelessWidget {
  const _Bottom({
    required this.async,
    required this.pins,
    required this.controller,
    required this.selected,
    required this.now,
    required this.onRetry,
    required this.onSettled,
  });

  final AsyncValue<List<dynamic>> async;
  final List<ShopPin> pins;
  final ScrollController controller;
  final int selected;
  final DateTime now;
  final VoidCallback onRetry;
  final ValueChanged<int> onSettled;

  @override
  Widget build(BuildContext context) {
    Widget message(String title, String body, {bool retry = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
          child: Container(
            padding: const EdgeInsets.all(CnSpace.md),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              boxShadow: CnShadow.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: CnText.titleSm.copyWith(color: CnColors.primary)),
                const SizedBox(height: 4),
                Text(body,
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
                if (retry) ...[
                  const SizedBox(height: CnSpace.sm),
                  CnButton.filled(
                    label: 'Try again',
                    expand: false,
                    height: 44,
                    onPressed: onRetry,
                  ),
                ],
              ],
            ),
          ),
        );

    if (async.isLoading && pins.isEmpty) {
      return message('Finding vendors near you...', 'One moment.');
    }
    if (async.hasError && pins.isEmpty) {
      return message("We couldn't load vendors",
          'Check your connection and try again.',
          retry: true);
    }
    if (pins.isEmpty) {
      return message('No vendors on the map yet',
          'No shop with deals right now has a map location. Try another category, or switch to List.');
    }
    return SizedBox(
      height: stripHeight(context),
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (n) {
          if (n.metrics.axis != Axis.horizontal) return false;
          final i = (n.metrics.pixels / (_cardWidth + _cardGap)).round();
          if (i != selected) onSettled(i);
          return false;
        },
        child: ListView.separated(
          controller: controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin, vertical: 8),
          itemCount: pins.length,
          separatorBuilder: (_, __) => const SizedBox(width: _cardGap),
          itemBuilder: (context, i) => _ShopCard(
            pin: pins[i],
            active: i == selected,
            now: now,
            onOpen: () => context.push('/business/${pins[i].businessId}/profile'),
          ),
        ),
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({
    required this.pin,
    required this.active,
    required this.now,
    required this.onOpen,
  });

  final ShopPin pin;
  final bool active;
  final DateTime now;
  final VoidCallback onOpen;

  String? _window() {
    final label = windowLabel((from: pin.from, until: pin.until));
    if (label == null) return null;
    final u = pin.until;
    final today = u != null &&
        u.toLocal().year == now.year &&
        u.toLocal().month == now.month &&
        u.toLocal().day == now.day;
    return today ? 'Today $label' : label;
  }

  @override
  Widget build(BuildContext context) {
    final sub = [
      shopTypeLabel(pin.type),
      if (pin.area != null) pin.area!,
    ].join(' • ');
    final dist = pin.distanceKm == null ? '' : ' (${distanceLabel(pin.distanceKm!)})';
    final window = _window();

    return Semantics(
      button: true,
      label: '${pin.name}. ${dealsLabel(pin.deals)}. View store',
      excludeSemantics: true,
      onTap: onOpen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Opacity(
          opacity: active ? 1 : 0.92,
          child: Container(
            width: _cardWidth,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              boxShadow: active ? CnShadow.md : CnShadow.sm,
              border: active
                  ? Border.all(color: CnColors.secondaryContainer, width: 2)
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Thumb(pin: pin),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(pin.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.headlineMd.copyWith(
                                  fontSize: 17, color: CnColors.onSurface)),
                          Text('$sub$dist',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.bodyMd.copyWith(
                                  color: CnColors.onSurfaceVariant)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (pin.rating != null) ...[
                                const Icon(Symbols.star,
                                    size: 14, color: CnColors.secondary, fill: 1),
                                const SizedBox(width: 2),
                                Text(pin.rating!.toStringAsFixed(1),
                                    style: CnText.labelSm
                                        .copyWith(color: CnColors.secondary)),
                                if (pin.ratingCount > 0)
                                  Text(' (${pin.ratingCount})',
                                      style: CnText.labelSm.copyWith(
                                          color: CnColors.onSurfaceVariant,
                                          fontWeight: FontWeight.w400)),
                                if (window != null)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 6),
                                    child: SizedBox(
                                      width: 4,
                                      height: 4,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: CnColors.outlineVariant,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              if (window != null)
                                Flexible(
                                  child: Text(window,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: CnText.labelSm.copyWith(
                                          color: CnColors.onSurfaceVariant,
                                          fontWeight: FontWeight.w500)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: CnColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.shopping_basket,
                                size: 16, color: CnColors.primaryContainer),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(dealsLabel(pin.deals),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.labelSm.copyWith(
                                      color: CnColors.primaryContainer)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('View Store',
                        style: CnText.labelMd.copyWith(color: CnColors.secondary)),
                    const Icon(Symbols.arrow_forward,
                        size: 16, color: CnColors.secondary),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.pin});

  final ShopPin pin;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: CnColors.surfaceContainer,
      alignment: Alignment.center,
      child: Icon(shopIcon(pin.type), size: 28, color: CnColors.primary),
    );
    final url = pin.photo;
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: (url == null || !url.startsWith('http'))
                ? fallback
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback,
                    loadingBuilder: (_, child, p) => p == null ? child : fallback,
                  ),
          ),
          if (pin.maxDiscount > 0)
            Positioned(
              left: 4,
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: CnColors.tertiary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('-${math.min(pin.maxDiscount, 99)}%',
                    style: CnText.labelSm.copyWith(color: Colors.white, fontSize: 10)),
              ),
            ),
        ],
      ),
    );
  }
}
