import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/models/listing_model.dart';
import '../../core/services/local_storage_service.dart';
import '../../core/utils/listing_display.dart';
import '../system/system_flows.dart' show manualLocationProvider;

// ── Providers & Filters ────────────────────────────────────────────────────────
/// Largest value on the distance slider (km); also the radius fetched.
const double kMaxDistanceKm = 15.0;

class UserPosition {
  final double lat;
  final double lng;
  const UserPosition(this.lat, this.lng);
}

/// The device's current position, or null when location services are off or
/// permission was refused. Listings then have no distance, which the UI
/// surfaces instead of pretending every deal is 0 km away.
final currentPositionProvider =
    FutureProvider.autoDispose<UserPosition?>((ref) async {
  try {
    // An address the person typed instead of sharing their location wins.
    final typed = await ref.watch(manualLocationProvider.future);
    if (typed != null) return UserPosition(typed.lat, typed.lng);
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    // The phone's own prompt is shown by the "Find surplus food near you"
    // screen, with a reason, not out of the blue here.
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return UserPosition(pos.latitude, pos.longitude);
  } catch (_) {
    return null;
  }
});

final listingsProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final position = await ref.watch(currentPositionProvider.future);

  List<dynamic> unpack(dynamic data) => data is Map && data['listings'] != null
      ? List.from(data['listings'])
      : data is List
          ? List.from(data)
          : const [];

  // No `status` on purpose: when the app names a status the server skips its
  // "inside the pickup window now" filter and returns deals whose window ended
  // weeks ago. Without it the server shows only what can be collected right now.
  Future<List<dynamic>> everything() async => unpack((await ApiClient.instance
          .get(AppEndpoints.listings, queryParameters: {
    'sort': 'offerPrice',
    'limit': 20,
  }))
      .data);

  if (position == null) return everything();

  // With a location, /listings/nearby returns each listing's real distance
  // (km) so the distance filter and sort actually work.
  final nearby = unpack((await ApiClient.instance
          .get(AppEndpoints.nearbyListings, queryParameters: {
    'lat': position.lat,
    'lng': position.lng,
    'radius': (kMaxDistanceKm * 1000).round(),
    'limit': 100,
  }))
      .data);
  // Nothing within reach (someone visiting from abroad, or a quiet corner of
  // town): show what is on offer anywhere, without distances, instead of an
  // empty app that looks like nobody sells here.
  return nearby.isNotEmpty ? nearby : everything();
});

/// What people have been searching for lately in Kigali (words searched at
/// least 3 times in the last week). Empty if there is nothing yet or the
/// server cannot say; the Search screen then shows no "trending" section.
final trendingSearchesProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  try {
    final response = await ApiClient.instance
        .get(AppEndpoints.trendingSearches, queryParameters: {'limit': 5});
    final data = response.data;
    final terms = data is Map ? data['terms'] : null;
    if (terms is! List) return const [];
    return [
      for (final t in terms)
        if (t is Map && '${t['term']}'.trim().isNotEmpty) '${t['term']}'.trim(),
    ];
  } catch (_) {
    return const [];
  }
});

/// How the result list is ordered.
enum ListingSort {
  ending('Ending soonest'),
  distance('Nearest'),
  priceAsc('Lowest price'),
  priceDesc('Highest price'),
  rating('Top rated');

  const ListingSort(this.label);
  final String label;
}

/// Top of the price range on the filter sheet (RWF).
const double kMaxPrice = 15000.0;

/// The allergens someone can ask to avoid. A listing is only left out when its
/// shop says it contains one, so this is "as listed", not a guarantee.
const List<String> kAllergenChoices = [
  'Gluten',
  'Dairy',
  'Nuts',
  'Eggs',
  'Soy'
];

const Object _keep = Object();

class ListingFilters {
  final ListingSort sort;
  final double minPrice;
  final double maxPrice;
  final double maxDistance;
  final List<String> selectedAllergens;

  /// Dietary tags every shown deal must have (vegan counts as vegetarian).
  final List<String> dietary;

  /// 'delivery' keeps only deals the shop offers delivery for; null or
  /// 'pickup' keeps everything (every deal can be collected).
  final String? fulfillment;

  const ListingFilters({
    this.sort = ListingSort.ending,
    this.minPrice = 0,
    this.maxPrice = kMaxPrice,
    this.maxDistance = kMaxDistanceKm,
    this.selectedAllergens = const [],
    this.dietary = const [],
    this.fulfillment,
  });

  /// The sort as the short key older call sites use.
  String get sortBy => switch (sort) {
        ListingSort.ending => 'ending',
        ListingSort.distance => 'distance',
        ListingSort.priceAsc => 'price_asc',
        ListingSort.priceDesc => 'price_desc',
        ListingSort.rating => 'rating',
      };

  /// True when a price, distance or allergen limit is set (sorting aside).
  bool get narrows =>
      minPrice > 0 ||
      maxPrice < kMaxPrice ||
      maxDistance < kMaxDistanceKm ||
      selectedAllergens.isNotEmpty ||
      dietary.isNotEmpty ||
      fulfillment == 'delivery';

  ListingFilters copyWith({
    ListingSort? sort,
    String? sortBy,
    double? minPrice,
    double? maxPrice,
    double? maxDistance,
    List<String>? selectedAllergens,
    List<String>? dietary,
    Object? fulfillment = _keep,
  }) {
    return ListingFilters(
      sort: sort ?? _sortFromKey(sortBy) ?? this.sort,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      maxDistance: maxDistance ?? this.maxDistance,
      selectedAllergens: selectedAllergens ?? this.selectedAllergens,
      dietary: dietary ?? this.dietary,
      fulfillment: identical(fulfillment, _keep)
          ? this.fulfillment
          : fulfillment as String?,
    );
  }

  static ListingSort? _sortFromKey(String? key) => switch (key) {
        'ending' => ListingSort.ending,
        'distance' => ListingSort.distance,
        'price_asc' => ListingSort.priceAsc,
        'price_desc' => ListingSort.priceDesc,
        'rating' => ListingSort.rating,
        _ => null,
      };
}

final listingFiltersProvider =
    StateProvider<ListingFilters>((ref) => const ListingFilters());

/// The chip label picked on Home/Browse, or 'All'.
final selectedCategoryProvider = StateProvider<String>((ref) => 'All');
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Applies the search text, category and filters to raw listing maps and
/// returns the matching raw maps in the chosen order. Pure, so the filters
/// sheet can show a live count without touching any provider.
List<dynamic> filterListings(
  List<dynamic> rawList, {
  required String category,
  required String query,
  required ListingFilters filters,
}) {
  var entries = rawList
      .map((x) => MapEntry(Listing.fromJson(x as Map<String, dynamic>), x))
      .toList();

  // Category (the chip's label picks the server category key).
  final categoryKey = categoryKeyFor(category);
  if (categoryKey != null) {
    entries = entries.where((e) => e.key.category == categoryKey).toList();
  }

  // Search text: title, description or shop name.
  final q = query.trim().toLowerCase();
  if (q.isNotEmpty) {
    entries = entries.where((e) {
      final l = e.key;
      return l.title.toLowerCase().contains(q) ||
          l.description.toLowerCase().contains(q) ||
          l.businessName.toLowerCase().contains(q);
    }).toList();
  }

  // Price range.
  entries = entries
      .where((e) =>
          e.key.offerPrice >= filters.minPrice &&
          e.key.offerPrice <= filters.maxPrice)
      .toList();

  // Distance. A listing with an unknown distance (no location permission)
  // can't be claimed to be within the radius, so it is excluded rather than
  // silently treated as 0 km away.
  if (filters.maxDistance < kMaxDistanceKm) {
    entries = entries.where((e) {
      final d = e.key.distance;
      return d != null && d <= filters.maxDistance;
    }).toList();
  }

  // Dietary needs: every chosen tag must be on the deal (vegan is vegetarian).
  if (filters.dietary.isNotEmpty) {
    entries = entries.where((e) {
      final tags = e.key.dietary;
      return filters.dietary.every((need) =>
          tags.contains(need) ||
          (need == 'vegetarian' && tags.contains('vegan')));
    }).toList();
  }

  // Delivery: only deals the shop offers delivery for.
  if (filters.fulfillment == 'delivery') {
    entries = entries.where((e) => e.key.offersDelivery).toList();
  }

  // Allergens the shop says are in it.
  if (filters.selectedAllergens.isNotEmpty) {
    entries = entries.where((e) {
      final has = e.key.allergens?.map((a) => a.toLowerCase()).toList() ?? [];
      return !filters.selectedAllergens
          .any((a) => has.contains(a.toLowerCase()));
    }).toList();
  }

  // Order. Unknowns always go last.
  int cmpDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  int cmpNum(num? a, num? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  switch (filters.sort) {
    case ListingSort.ending:
      entries.sort((a, b) => cmpDate(a.key.endsAt, b.key.endsAt));
    case ListingSort.distance:
      entries.sort((a, b) => cmpNum(a.key.distance, b.key.distance));
    case ListingSort.priceAsc:
      entries.sort((a, b) => a.key.offerPrice.compareTo(b.key.offerPrice));
    case ListingSort.priceDesc:
      entries.sort((a, b) => b.key.offerPrice.compareTo(a.key.offerPrice));
    case ListingSort.rating:
      entries
          .sort((a, b) => (b.key.rating ?? 0.0).compareTo(a.key.rating ?? 0.0));
  }
  return entries.map((e) => e.value).toList();
}

final filteredListingsProvider =
    Provider.autoDispose<AsyncValue<List<dynamic>>>((ref) {
  final listingsAsync = ref.watch(listingsProvider);
  final category = ref.watch(selectedCategoryProvider);
  final query = ref.watch(searchQueryProvider);
  final filters = ref.watch(listingFiltersProvider);
  return listingsAsync.whenData((raw) => filterListings(
        raw,
        category: category,
        query: query,
        filters: filters,
      ));
});

/// What someone typed into search before, newest first, kept on the phone.
class RecentSearches extends StateNotifier<List<String>> {
  RecentSearches() : super(const []) {
    _load();
  }

  static const int _max = 8;

  Future<void> _load() async {
    try {
      state = await LocalStorageService.loadRecentSearches();
    } catch (_) {
      // Recent searches are a convenience; start empty if they cannot load.
    }
  }

  void add(String query) {
    final q = query.trim();
    if (q.length < 2) return;
    final next = [
      q,
      ...state.where((s) => s.toLowerCase() != q.toLowerCase()),
    ].take(_max).toList();
    state = next;
    LocalStorageService.saveRecentSearches(next);
  }

  void remove(String query) {
    state = state.where((s) => s != query).toList();
    LocalStorageService.saveRecentSearches(state);
  }

  void clear() {
    state = const [];
    LocalStorageService.saveRecentSearches(const []);
  }
}

final recentSearchesProvider =
    StateNotifierProvider<RecentSearches, List<String>>(
        (ref) => RecentSearches());

/// A category chip on Home and Browse. Several chips can share a server
/// category (the server only has `fruit-veg`, for example, not separate veg
/// and fruit lists).
class CategoryChip {
  const CategoryChip(this.label, this.emoji, this.key);
  final String label;
  final String emoji;

  /// The server's category key.
  final String key;
}

const List<CategoryChip> kCategoryChips = [
  CategoryChip('Organic Veggies', '\u{1F966}', 'fruit-veg'),
  CategoryChip('Fresh Fruits', '\u{1F96D}', 'fruit-veg'),
  CategoryChip('Drinks', '\u{1F9C3}', 'beverages'),
  CategoryChip('Instant Food', '\u{1F372}', 'meals'),
  CategoryChip('Dairy Products', '\u{1F95B}', 'dairy'),
  CategoryChip('Bakery & Breads', '\u{1F950}', 'baked-goods'),
  CategoryChip('Grains & Cereals', '\u{1F33E}', 'pantry'),
];

/// The server category key for a chip label, or null for "All".
String? categoryKeyFor(String label) {
  for (final c in kCategoryChips) {
    if (c.label == label) return c.key;
  }
  return null;
}
