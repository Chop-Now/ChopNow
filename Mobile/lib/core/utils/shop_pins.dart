import '../models/listing_model.dart';
import 'address_text.dart';
import 'delivery_spot.dart';
import 'listing_display.dart' show ListingDisplay;

/// One shop on the Browse map (Stitch flow 3, map view): where it is and what
/// it has on offer right now.
class ShopPin {
  const ShopPin({
    required this.businessId,
    required this.name,
    required this.type,
    required this.lat,
    required this.lng,
    required this.deals,
    required this.fromPrice,
    required this.maxDiscount,
    this.area,
    this.photo,
    this.rating,
    this.ratingCount = 0,
    this.distanceKm,
    this.from,
    this.until,
  });

  final String businessId;
  final String name;

  /// The server's shop type: "bakery", "restaurant", "cafe"...
  final String type;
  final double lat;
  final double lng;

  /// How many separate deals the shop has live.
  final int deals;

  /// The cheapest price among them, in RWF.
  final double fromPrice;

  /// The biggest discount among them, in percent (0 when none).
  final int maxDiscount;
  final String? area;
  final String? photo;

  /// The shop's average rating, or null until it has reviews.
  final double? rating;
  final int ratingCount;
  final double? distanceKm;

  /// The pickup window shared by the shop's deals: earliest start, latest end.
  final DateTime? from;
  final DateTime? until;
}

/// Groups [listings] by shop and returns a pin for each shop that has a REAL
/// map point: the server's point must be a genuine place in Rwanda and not the
/// made-up fallback the app once saved for shops it could not locate
/// ([shopLocationProblem]). A shop without one is left off the map rather than
/// drawn in the wrong place. Sorted nearest first when distances are known.
List<ShopPin> shopPins(Iterable<Listing> listings) {
  final groups = <String, List<Listing>>{};
  for (final l in listings) {
    if (l.businessId.isEmpty) continue;
    groups.putIfAbsent(l.businessId, () => []).add(l);
  }

  final pins = <ShopPin>[];
  for (final entry in groups.entries) {
    final first = entry.value.first;
    final b = first.business;
    final loc = b?['location'];
    final coords = loc is Map ? loc['coordinates'] : null;
    if (coords is! List || coords.length < 2 || coords[0] is! num || coords[1] is! num) {
      continue;
    }
    final point = [(coords[0] as num).toDouble(), (coords[1] as num).toDouble()];
    if (shopLocationProblem(point) != null) continue;

    final prices = entry.value.map((l) => l.offerPrice).where((p) => p > 0);
    final distances = entry.value.map((l) => l.distance).whereType<double>();
    final froms = entry.value.map((l) => l.availableFrom).whereType<DateTime>();
    final untils = entry.value.map((l) => l.endsAt).whereType<DateTime>();
    final rating = b?['rating'];
    final avg = rating is Map ? (rating['average'] as num?)?.toDouble() : null;
    final count = rating is Map ? ((rating['count'] as num?)?.toInt() ?? 0) : 0;

    pins.add(ShopPin(
      businessId: entry.key,
      name: first.businessName.isEmpty ? 'Shop' : first.businessName,
      type: (b?['type'] ?? '').toString(),
      lat: point[1],
      lng: point[0],
      area: _area(b),
      photo: entry.value
          .map((l) => l.photos.isEmpty ? null : l.photos.first)
          .whereType<String>()
          .firstOrNull,
      deals: entry.value.length,
      fromPrice: prices.isEmpty ? 0 : prices.reduce((a, b) => a < b ? a : b),
      maxDiscount: entry.value
          .map((l) => l.discountPercent)
          .fold<int>(0, (a, b) => a > b ? a : b),
      rating: (avg != null && avg > 0 && count > 0) ? avg : null,
      ratingCount: count,
      distanceKm: distances.isEmpty ? null : distances.reduce((a, b) => a < b ? a : b),
      from: froms.isEmpty ? null : froms.reduce((a, b) => a.isBefore(b) ? a : b),
      until: untils.isEmpty ? null : untils.reduce((a, b) => a.isAfter(b) ? a : b),
    ));
  }

  pins.sort((a, b) {
    final da = a.distanceKm, db = b.distanceKm;
    if (da != null && db != null) return da.compareTo(db);
    if (da != null) return -1;
    if (db != null) return 1;
    return a.name.compareTo(b.name);
  });
  return pins;
}

String? _area(Map<String, dynamic>? business) {
  final a = business?['address'];
  if (a is Map) {
    for (final key in const ['neighborhood', 'neighbourhood', 'sector', 'area', 'street', 'city']) {
      final v = realAddressPart(a[key]);
      if (v != null) return v.split(',').first.trim();
    }
  } else {
    final v = realAddressPart(a);
    if (v != null) return v.split(',').first.trim();
  }
  return null;
}

/// "Bakery", "Cafe"... from the server's type, for the card's second line.
String shopTypeLabel(String type) {
  final t = type.trim();
  if (t.isEmpty) return 'Shop';
  final words = t.replaceAll(RegExp(r'[_-]+'), ' ').split(' ');
  return words
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

/// "1.2 km" from kilometres, or "850 m" under a kilometre.
String distanceLabel(double km) =>
    km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';

/// "4 surplus deals" (singular for one).
String dealsLabel(int n) => '$n surplus ${n == 1 ? 'deal' : 'deals'}';
