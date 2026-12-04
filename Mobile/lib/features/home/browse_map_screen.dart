import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/utils/listing_display.dart' show ListingDisplay, formatRwf;
import '../../core/utils/order_display.dart' show clockLabel;
import '../../core/utils/shop_pins.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/shop_location_map.dart';
import 'browse_view_toggle.dart';
import 'discovery_providers.dart';
import 'filters_sheet.dart';

/// Browse, map view (design frame C4): the shops that have a real map point are
/// name tags on the map, the person's own spot is a blue dot inside the "food
/// surplus radius", and the selected shop has one card with a View Store button.
/// Swipe the card to move to the next shop, or tap a tag.
///
/// Shops the server has no real location for are left off the map rather than
/// drawn in the wrong place.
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

/// How far from the person the shaded "food surplus radius" reaches.
const double kSurplusRadiusKm = 3;

/// How tall the card area is: the card plus its shadow, taller when the person
/// has made text larger.
double stripHeight(BuildContext context) {
  final f = MediaQuery.textScalerOf(context).scale(10) / 10;
  // Narrow phones wrap the shop's name and deal line onto more lines.
  final narrow = MediaQuery.sizeOf(context).width < 360 ? 24.0 : 0.0;
  return 200 + narrow + (f - 1) * 190;
}

/// The chips along the top.
const _chipOrder = [
  'All',
  'Organic Veggies',
  'Fresh Fruits',
  'Bakery & Breads',
  'Dairy Products',
  'Instant Food',
  'Drinks',
  'Grains & Cereals',
];

IconData shopIcon(String type) => switch (type.toLowerCase()) {
      'bakery' => Symbols.bakery_dining,
      'cafe' || 'coffee_shop' || 'coffee' => Symbols.local_cafe,
      'restaurant' => Symbols.restaurant,
      'juice_bar' || 'juice' => Symbols.local_drink,
      _ => Symbols.storefront,
    };

/// The short name on a map tag: the last word of a longer name ("Kimihurura
/// Bakehouse" -> "Bakehouse"), so tags stay small and do not cover each other.
String pinTag(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  var tag = words.length > 1 && words.last.length >= 4 ? words.last : name.trim();
  if (tag.length > 14) tag = '${tag.substring(0, 13)}…';
  return tag;
}

/// Two letters for the shop's round badge: "Kimihurura Bakehouse" -> "KB".
String shopInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
  return (words.first.substring(0, 1) + words[1].substring(0, 1)).toUpperCase();
}

/// "Pickup 6 to 8pm" (or "Pickup 11am to 2pm"), or null when the window is unknown.
String? pickupSummary(DateTime? from, DateTime? until, {DateTime? now}) {
  if (until == null) return null;
  // A window that spans days must name them ("Pickup until Wed 30 Dec, 7:49pm");
  // bare clock times would read like a same-day window.
  if (from != null) {
    final f = from.toLocal();
    final u = until.toLocal();
    if (f.year != u.year || f.month != u.month || f.day != u.day) {
      return Listing(
        id: '',
        title: '',
        description: '',
        price: 0,
        offerPrice: 0,
        quantity: 1,
        photos: const [],
        availableFrom: from,
        availableUntil: until,
      ).pickupSentence(now ?? DateTime.now());
    }
  }
  String hour(DateTime d) {
    final t = clockLabel(d); // "6:00 pm"
    final parts = t.split(' ');
    final clock = parts.first.endsWith(':00')
        ? parts.first.substring(0, parts.first.length - 3)
        : parts.first;
    return '$clock${parts.last}';
  }

  if (from == null) return 'Pickup until ${hour(until)}';
  final a = hour(from);
  final b = hour(until);
  // "6 to 8pm" when both are in the same half of the day.
  final sameHalf = a.substring(a.length - 2) == b.substring(b.length - 2);
  return 'Pickup ${sameHalf ? a.substring(0, a.length - 2) : a} to $b';
}

class _BrowseMapScreenState extends ConsumerState<BrowseMapScreen> {
  final _map = MapController();
  final _cards = PageController();
  int _selected = 0;
  bool _fitted = false;

  @override
  void dispose() {
    _cards.dispose();
    _map.dispose();
    super.dispose();
  }

  void _select(List<ShopPin> pins, int i, {bool moveMap = true, bool animateCard = true}) {
    if (i < 0 || i >= pins.length) return;
    setState(() => _selected = i);
    if (moveMap) {
      final z = _map.camera.zoom;
      _map.move(LatLng(pins[i].lat, pins[i].lng), z < 13 ? 14 : z);
    }
    if (animateCard && _cards.hasClients && (_cards.page?.round() ?? 0) != i) {
      _cards.animateToPage(
        i,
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
          padding: const EdgeInsets.fromLTRB(70, 230, 70, 260),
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
    final top = MediaQuery.paddingOf(context).top;

    final pins = async.maybeWhen(
      data: (raw) => shopPins(
        raw.map((x) => Listing.fromJson(x as Map<String, dynamic>)),
      ),
      orElse: () => const <ShopPin>[],
    );
    if (pins.isNotEmpty) _fitOnce(pins, me);
    final sel = pins.isEmpty ? 0 : _selected.clamp(0, pins.length - 1);
    final center = me != null ? LatLng(me.lat, me.lng) : _kigali;
    final cardsHeight = stripHeight(context);

    return Scaffold(
      backgroundColor: CnColors.cream,
      body: Stack(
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
                  backgroundColor: const Color(0xFFEFE5CF),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  if (widget.showTiles)
                    cnTileLayer(),
                  if (me != null)
                    CircleLayer(circles: [
                      CircleMarker(
                        point: LatLng(me.lat, me.lng),
                        radius: kSurplusRadiusKm * 1000,
                        useRadiusInMeter: true,
                        color: CnColors.secondaryContainer.withValues(alpha: 0.28),
                        borderColor: CnColors.primaryContainer.withValues(alpha: 0.45),
                        borderStrokeWidth: 1.5,
                      ),
                    ]),
                  MarkerLayer(markers: [
                    if (me != null)
                      Marker(
                        point: _southOf(LatLng(me.lat, me.lng), kSurplusRadiusKm),
                        width: 190,
                        height: 30,
                        child: const _RadiusLabel(),
                      ),
                    if (me != null)
                      Marker(
                        point: LatLng(me.lat, me.lng),
                        width: 44,
                        height: 44,
                        child: const _MeDot(),
                      ),
                    for (var i = 0; i < pins.length; i++)
                      if (i != sel)
                        Marker(
                          point: LatLng(pins[i].lat, pins[i].lng),
                          width: 132,
                          height: 40,
                          child: _Tag(
                            pin: pins[i],
                            selected: false,
                            onTap: () => _select(pins, i),
                          ),
                        ),
                    // Drawn last so the selected tag sits on top.
                    if (pins.isNotEmpty)
                      Marker(
                        point: LatLng(pins[sel].lat, pins[sel].lng),
                        width: 132,
                        height: 40,
                        child: _Tag(pin: pins[sel], selected: true, onTap: () {}),
                      ),
                  ]),
                ],
              ),
            ),
          ),
          if (widget.showTiles)
            const Positioned(right: 4, bottom: 2, child: CnMapCredit()),
          // Back, search, filters, category chips, logo and the List | Map switch.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Padding(
              padding: EdgeInsets.only(top: top + 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
                    child: Row(
                      children: [
                        _CircleButton(
                          icon: Symbols.chevron_left,
                          label: 'Back to Browse',
                          size: 46,
                          onTap: () =>
                              context.canPop() ? context.pop() : context.go('/browse'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _SearchPill(onSearch: () => context.push('/search'))),
                        const SizedBox(width: 10),
                        _CircleButton(
                          icon: Symbols.filter_list,
                          label: 'Filters',
                          size: 52,
                          filled: true,
                          onTap: () async {
                            var raw = <dynamic>[];
                            try {
                              raw = await ref.read(listingsProvider.future);
                            } catch (_) {}
                            if (!context.mounted) return;
                            showFiltersSheet(context, ref, raw: raw);
                          },
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(
                        CnSpace.margin, 12, CnSpace.margin, 0),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        CnSpace.margin, 12, CnSpace.margin, 0),
                    child: Row(
                      children: [
                        const Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _LogoChip(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          flex: 2,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: BrowseViewToggle(
                              mapSelected: true,
                              translucent: true,
                              onList: () => context.canPop()
                                  ? context.pop()
                                  : context.go('/browse'),
                              onMap: () {},
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Locate button.
          Positioned(
            right: CnSpace.margin,
            bottom: cardsHeight + 16,
            child: _CircleButton(
              icon: Symbols.navigation,
              label: 'Center on my location',
              size: 52,
              onTap: () {
                HapticFeedback.selectionClick();
                _map.move(center, me == null ? 13 : 15);
                if (me == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Turn on location to see where you are.'),
                    duration: Duration(seconds: 2),
                  ));
                }
              },
            ),
          ),
          // The shop card, or why there is none.
          Positioned(
            left: 0,
            right: 0,
            bottom: 22,
            height: cardsHeight,
            child: _Bottom(
              async: async,
              pins: pins,
              controller: _cards,
              now: widget.clock(),
              onRetry: () => ref.invalidate(listingsProvider),
              onPage: (i) => _select(pins, i, animateCard: false),
            ),
          ),
        ],
      ),
    );
  }
}

/// A point [km] south of [from], where the radius label sits on the circle's edge.
LatLng _southOf(LatLng from, double km) =>
    LatLng(from.latitude - km / 111.32, from.longitude);

class _MeDot extends StatelessWidget {
  const _MeDot();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Your location',
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
              boxShadow: CnShadow.sm,
            ),
            alignment: Alignment.center,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: const Color(0xFF2F6BFF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
        ),
      );
}

class _RadiusLabel extends StatelessWidget {
  const _RadiusLabel();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(CnRadius.sm),
              boxShadow: CnShadow.sm,
            ),
            child: Text(
              'FOOD SURPLUS RADIUS',
              maxLines: 1,
              softWrap: false,
              style: CnText.monoCustom(
                  size: 10, line: 14, tracking: 0.15, color: CnColors.primaryContainer),
            ),
          ),
        ),
      );
}

/// A shop's name tag on the map.
class _Tag extends StatelessWidget {
  const _Tag({required this.pin, required this.selected, required this.onTap});

  final ShopPin pin;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${pin.name}, from ${formatRwf(pin.fromPrice)}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? CnColors.secondaryContainer : CnColors.primaryContainer,
              borderRadius: BorderRadius.circular(CnRadius.md),
              border: selected
                  ? Border.all(color: CnColors.primaryContainer, width: 2)
                  : null,
              boxShadow: CnShadow.md,
            ),
            child: Text(
              pinTag(pin.name),
              maxLines: 1,
              softWrap: false,
              style: CnText.bodySemibold.copyWith(
                  color: selected ? CnColors.primaryContainer : Colors.white,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 48,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;

  /// Yellow, for the filters button.
  final bool filled;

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
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: filled ? CnColors.secondaryContainer : Colors.white,
            shape: BoxShape.circle,
            boxShadow: CnShadow.md,
          ),
          child: Icon(icon, size: 24, color: CnColors.primaryContainer),
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Search vendors or food',
      excludeSemantics: true,
      onTap: onSearch,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSearch,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.full),
            boxShadow: CnShadow.md,
          ),
          child: Row(
            children: [
              const Icon(Symbols.search, size: 24, color: CnColors.primaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Search vendors or food...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoChip extends StatelessWidget {
  const _LogoChip();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: CnColors.primaryContainer,
          borderRadius: BorderRadius.circular(CnRadius.full),
          boxShadow: CnShadow.md,
        ),
        child: const CnLogoLockup(fontSize: 22, textColor: Colors.white),
      );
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
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: selected ? CnColors.primaryContainer : Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: selected ? null : Border.all(color: CnColors.hairline, width: 1.5),
            boxShadow: CnShadow.sm,
          ),
          child: Text(
            label,
            style: CnText.bodySemibold.copyWith(
                color: selected ? Colors.white : CnColors.primaryContainer),
          ),
        ),
      ),
    );
  }
}

/// The shop cards (one at a time, swipe for the next), or a message when there
/// is nothing to show.
class _Bottom extends StatelessWidget {
  const _Bottom({
    required this.async,
    required this.pins,
    required this.controller,
    required this.now,
    required this.onRetry,
    required this.onPage,
  });

  final AsyncValue<List<dynamic>> async;
  final List<ShopPin> pins;
  final PageController controller;
  final DateTime now;
  final VoidCallback onRetry;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    Widget message(String title, String body, {bool retry = false}) => Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(CnSpace.md),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(CnRadius.xl),
                boxShadow: CnShadow.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
                  const SizedBox(height: 4),
                  Text(body,
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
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
          ),
        );

    if (async.isLoading && pins.isEmpty) {
      return message('Finding vendors near you...', 'One moment.');
    }
    if (async.hasError && pins.isEmpty) {
      return message("We couldn't load vendors", 'Check your connection and try again.',
          retry: true);
    }
    if (pins.isEmpty) {
      return message('No vendors on the map yet',
          'No shop with deals right now has a map location. Try another category, or switch to List.');
    }
    return PageView.builder(
      controller: controller,
      itemCount: pins.length,
      onPageChanged: onPage,
      itemBuilder: (context, i) => Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
          child: _ShopCard(
            pin: pins[i],
            now: now,
            onOpen: () => context.push('/business/${pins[i].businessId}/profile'),
          ),
        ),
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.pin, required this.now, required this.onOpen});

  final ShopPin pin;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final kind = shopTypeLabel(pin.type).toUpperCase();
    final dist = pin.distanceKm == null ? '' : ' · ${distanceLabel(pin.distanceKm!).toUpperCase()}';
    final deals = pin.deals == 1 ? '1 deal' : '${pin.deals} deals';
    final pickup = pickupSummary(pin.from, pin.until);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        boxShadow: CnShadow.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  shopInitials(pin.name),
                  style: CnText.antonCustom(
                      size: 24, line: 26, color: CnColors.primaryContainer),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$kind$dist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.monoCustom(
                          size: 11,
                          line: 16,
                          tracking: 0.15,
                          color: CnColors.onSurfaceVariant),
                    ),
                    Text(
                      pin.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.titleSm.copyWith(
                          color: CnColors.primaryContainer,
                          fontSize: 19,
                          fontWeight: FontWeight.w800),
                    ),
                    Text(
                      [deals, if (pickup != null) pickup].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CnButton.dark(
            label: 'View Store',
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}
