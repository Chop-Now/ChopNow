import 'order_helpers.dart' show Json;
import 'vendor_dashboard.dart' show kigaliTime, groupedNumber;

/// Pure rules for a shop's own listings (Stitch flow 9B): which tab a listing
/// is in, what its card says, and whether the new-listing form is complete.

/// The filter chips on the Listings screen.
enum ListingTab { all, draft, active, soldOut, expired, paused }

extension ListingTabLabel on ListingTab {
  String get label => switch (this) {
        ListingTab.all => 'All',
        ListingTab.draft => 'Draft',
        ListingTab.active => 'Active',
        ListingTab.soldOut => 'Sold out',
        ListingTab.expired => 'Expired',
        ListingTab.paused => 'Paused',
      };
}

/// The categories a shop can pick, with the server's key and the words shown.
const kListingCategories = <({String key, String label})>[
  (key: 'baked-goods', label: 'Bakery & Breads'),
  (key: 'meals', label: 'Prepared Meals'),
  (key: 'fruit-veg', label: 'Fruits & Vegetables'),
  (key: 'dairy', label: 'Dairy Products'),
  (key: 'meat', label: 'Meat & Fish'),
  (key: 'pantry', label: 'Grains & Pantry'),
  (key: 'beverages', label: 'Drinks'),
  (key: 'other', label: 'Other surplus'),
];

String categoryLabel(String? key) {
  for (final c in kListingCategories) {
    if (c.key == key) return c.label;
  }
  return 'Other surplus';
}

/// Units a shop counts its stock in. The first is the default.
const kListingUnits = ['items', 'loaves', 'boxes', 'packs', 'portions', 'kg', 'litres'];

/// The four dietary tags the server accepts, with the words shown.
const kDietaryTags = <({String key, String label})>[
  (key: 'vegetarian', label: 'Vegetarian'),
  (key: 'vegan', label: 'Vegan'),
  (key: 'halal', label: 'Halal'),
  (key: 'gluten-free', label: 'Gluten-free'),
];

/// Allergens offered as one-tap chips.
const kQuickAllergens = ['Dairy', 'Eggs', 'Nuts', 'Soy', 'Gluten'];

Json _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse('$v');

num _num(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

/// Listing status as the server stores it.
String statusOf(Json l) => '${l['status']}';

DateTime? closesAt(Json l) => _date(_map(l['timeWindow'])['availableUntil']);

DateTime? opensAt(Json l) => _date(_map(l['timeWindow'])['availableFrom']);

int stockOf(Json l) => _num(_map(l['inventory'])['quantity']).toInt();

num offerPriceOf(Json l) => _num(_map(l['pricing'])['price']);

num originalPriceOf(Json l) {
  final p = _map(l['pricing']);
  final o = p['originalPrice'];
  return o == null ? _num(p['price']) : _num(o);
}

/// Which chip a listing is under. Deleted listings are in none.
ListingTab? tabOf(Json l, DateTime now) {
  switch (statusOf(l)) {
    case 'draft':
      return ListingTab.draft;
    case 'inactive':
      return ListingTab.paused;
    case 'sold_out':
      return ListingTab.soldOut;
    case 'expired':
      return ListingTab.expired;
    case 'active':
      final until = closesAt(l);
      if (until != null && !until.isAfter(now)) return ListingTab.expired;
      if (stockOf(l) <= 0) return ListingTab.soldOut;
      return ListingTab.active;
    default:
      return null;
  }
}

/// How many listings are under each chip ("All" counts everything shown).
Map<ListingTab, int> tabCounts(List<Json> listings, DateTime now) {
  final out = {for (final t in ListingTab.values) t: 0};
  for (final l in listings) {
    final t = tabOf(l, now);
    if (t == null) continue;
    out[t] = out[t]! + 1;
    out[ListingTab.all] = out[ListingTab.all]! + 1;
  }
  return out;
}

/// How the list is ordered (the "tune" button on the Listings screen).
enum ListingSort { newest, closingSoon, lowestStock }

extension ListingSortLabel on ListingSort {
  String get label => switch (this) {
        ListingSort.newest => 'Newest first',
        ListingSort.closingSoon => 'Closing soonest',
        ListingSort.lowestStock => 'Lowest stock',
      };
}

/// The listings under a chip that match the search words, in the chosen order.
List<Json> visibleListings(List<Json> listings, ListingTab tab, String query, DateTime now,
    {ListingSort sort = ListingSort.newest}) {
  final q = query.trim().toLowerCase();
  final out = <Json>[];
  for (final l in listings) {
    final t = tabOf(l, now);
    if (t == null) continue;
    if (tab != ListingTab.all && t != tab) continue;
    if (q.isNotEmpty) {
      final hay = '${l['title']} ${categoryLabel('${l['category']}')} ${l['description'] ?? ''}'.toLowerCase();
      if (!q.split(RegExp(r'\s+')).every(hay.contains)) continue;
    }
    out.add(l);
  }
  int newest(Json a, Json b) {
    final x = _date(a['createdAt']), y = _date(b['createdAt']);
    if (x == null || y == null) return 0;
    return y.compareTo(x);
  }

  out.sort((a, b) {
    switch (sort) {
      case ListingSort.newest:
        return newest(a, b);
      case ListingSort.closingSoon:
        final x = closesAt(a), y = closesAt(b);
        if (x == null || y == null) return newest(a, b);
        final c = x.compareTo(y);
        return c != 0 ? c : newest(a, b);
      case ListingSort.lowestStock:
        final c = stockOf(a).compareTo(stockOf(b));
        return c != 0 ? c : newest(a, b);
    }
  });
  return out;
}

/// Percent off, rounded, or null when there is no real discount.
int? discountPercent(num original, num offer) {
  if (original <= 0 || offer < 0 || offer >= original) return null;
  return (((original - offer) / original) * 100).round();
}

/// "4 left", "4 loaves left", "Sold out".
String leftLabel(Json l) {
  final q = stockOf(l);
  if (q <= 0) return '0 left';
  final unit = '${_map(l['inventory'])['unit'] ?? 'item'}';
  final plain = unit == 'item' || unit == 'items' || unit.isEmpty;
  return plain ? '$q left' : '$q $unit left';
}

/// "7:00 pm" in Kigali time.
String kigaliClock(DateTime t) {
  final k = kigaliTime(t);
  final h = k.hour % 12 == 0 ? 12 : k.hour % 12;
  final m = k.minute.toString().padLeft(2, '0');
  return '$h:$m ${k.hour < 12 ? 'am' : 'pm'}';
}

/// "5:00 PM" in Kigali time (the form's own style).
String kigaliClockUpper(DateTime t) => kigaliClock(t).toUpperCase();

String _duration(Duration d) {
  final mins = d.inMinutes;
  if (mins >= 60 * 24) {
    final days = d.inDays;
    return '$days day${days == 1 ? '' : 's'}';
  }
  final h = mins ~/ 60, m = mins % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// What the card says about timing: "Closes in 2h 15m (7:00 pm)", "Opens in
/// 1h 5m", "Closed at 7:00 pm", or "Sold out today".
String timingLabel(Json l, DateTime now) {
  final tab = tabOf(l, now);
  final until = closesAt(l);
  final from = opensAt(l);
  switch (tab) {
    case ListingTab.soldOut:
      return 'Sold out today';
    case ListingTab.expired:
      return until == null ? 'Expired' : 'Closed at ${kigaliClock(until)}';
    case ListingTab.paused:
      return 'Paused: customers cannot see it';
    case ListingTab.draft:
      return 'Not published yet';
    case ListingTab.active:
    case ListingTab.all:
    case null:
      if (from != null && from.isAfter(now)) {
        return 'Opens in ${_duration(from.difference(now))} (${kigaliClock(from)}), hidden until then';
      }
      if (until == null) return 'Live now';
      return 'Closes in ${_duration(until.difference(now))} (${kigaliClock(until)})';
  }
}

String priceLabel(num n) => '${groupedNumber(n)} RWF';

// ── the new / edit listing form ──────────────────────────────────────────────

/// A time of day, hour and minute, in Kigali.
class TimeOfDayLite {
  const TimeOfDayLite(this.hour, this.minute);
  final int hour;
  final int minute;

  int get minutes => hour * 60 + minute;

  String get label {
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  bool operator ==(Object other) => other is TimeOfDayLite && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);
}

/// The instants a listing is live: it starts on [day] at [from] and ends on
/// [endDay] (the same day when null) at [to]. Each day is any moment on that
/// Kigali day.
({DateTime from, DateTime until}) pickupWindowFor(
  DateTime day,
  TimeOfDayLite from,
  TimeOfDayLite to, {
  DateTime? endDay,
}) {
  DateTime at(DateTime d, TimeOfDayLite t) {
    final k = kigaliTime(d);
    return DateTime.utc(k.year, k.month, k.day, t.hour, t.minute).subtract(const Duration(hours: 2));
  }

  return (from: at(day, from), until: at(endDay ?? day, to));
}

/// "Today, 11 Dec", "Tomorrow, 12 Dec" or "Tue 15 Dec" for a moment, in Kigali.
String dayLabel(DateTime t, DateTime now) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final a = kigaliTime(t), b = kigaliTime(now), n = kigaliTime(now.add(const Duration(days: 1)));
  final date = '${a.day} ${months[a.month - 1]}';
  if (a.year == b.year && a.month == b.month && a.day == b.day) return 'Today, $date';
  if (a.year == n.year && a.month == n.month && a.day == n.day) return 'Tomorrow, $date';
  return '${days[a.weekday - 1]} $date';
}

/// How long a listing stays live, in words: "5-hour window", "Live for 4 days".
String liveForLabel(DateTime from, DateTime until) {
  final m = until.difference(from).inMinutes;
  if (m <= 0) return '';
  if (m < 24 * 60) {
    final h = m / 60;
    return '${h == h.roundToDouble() ? h.round() : h.toStringAsFixed(1)}-hour window';
  }
  final days = (m / (24 * 60)).floor();
  final hours = ((m - days * 24 * 60) / 60).round();
  final d = 'Live for $days ${days == 1 ? 'day' : 'days'}';
  return hours == 0 ? d : '$d, $hours ${hours == 1 ? 'hour' : 'hours'}';
}

/// The day a new listing should start on: today, unless the default closing
/// time has already passed, then tomorrow.
DateTime defaultStartDay(DateTime now, TimeOfDayLite to) {
  final k = kigaliTime(now);
  return k.hour * 60 + k.minute >= to.minutes ? now.add(const Duration(days: 1)) : now;
}

class ListingFormProblems {
  const ListingFormProblems({this.photo, this.name, this.category, this.description, this.original, this.offer, this.stock});

  final String? photo;
  final String? name;
  final String? category;
  final String? description;
  final String? original;
  final String? offer;
  final String? stock;

  bool get any => [photo, name, category, description, original, offer, stock].any((e) => e != null);
}

/// Checks step 1 with the server's own limits. [hasPhoto] is whether a photo
/// is taken (or the listing already has one).
ListingFormProblems step1Problems({
  required bool hasPhoto,
  required String name,
  required String? category,
  required String description,
  required String original,
  required String offer,
  required String stock,
}) {
  String? nameP;
  final n = name.trim();
  if (n.isEmpty) {
    nameP = 'Enter a product name';
  } else if (n.length < 3) {
    nameP = 'Use at least 3 characters';
  } else if (n.length > 200) {
    nameP = 'Use 200 characters or fewer';
  }

  String? descP;
  final d = description.trim();
  if (d.isEmpty) {
    descP = 'Describe your product';
  } else if (d.length < 10) {
    descP = 'Use at least 10 characters';
  } else if (d.length > 500) {
    descP = 'Use 500 characters or fewer';
  }

  final o = int.tryParse(original.replaceAll(RegExp(r'[ ,]'), ''));
  final p = int.tryParse(offer.replaceAll(RegExp(r'[ ,]'), ''));
  String? origP, offerP;
  if (o == null || o <= 0) origP = 'Enter the normal price';
  if (p == null || p < 0) {
    offerP = 'Enter your offer price';
  } else if (o != null && o > 0 && p >= o) {
    offerP = 'Must be lower than the normal price';
  }

  String? stockP;
  final s = int.tryParse(stock.trim());
  if (s == null || s < 1) {
    stockP = 'Enter how many you have (at least 1)';
  } else if (s > 10000) {
    stockP = 'That is too many';
  }

  return ListingFormProblems(
    photo: hasPhoto ? null : 'Take a photo of your food',
    name: nameP,
    category: category == null ? 'Choose a category' : null,
    description: descP,
    original: origP,
    offer: offerP,
    stock: stockP,
  );
}

/// Checks the pickup window. [now] is the current instant. Null when fine.
String? windowProblem(DateTime from, DateTime until, DateTime now) {
  if (!until.isAfter(from)) return 'The end must be after the start. Check the dates and times.';
  if (!until.isAfter(now)) return 'That window has already ended. Pick a later time or day.';
  return null;
}

/// The next sensible default window: today 17:00 to 19:00 Kigali, or, if that
/// is over, an hour from now to two hours after that.
({TimeOfDayLite from, TimeOfDayLite to}) defaultWindow(DateTime now) {
  final k = kigaliTime(now);
  if (k.hour < 17) return (from: const TimeOfDayLite(17, 0), to: const TimeOfDayLite(19, 0));
  if (k.hour < 21) {
    final start = (k.hour + 1).clamp(0, 22);
    return (from: TimeOfDayLite(start, 0), to: TimeOfDayLite((start + 2).clamp(0, 23), 0));
  }
  return (from: const TimeOfDayLite(17, 0), to: const TimeOfDayLite(19, 0));
}

/// "Today, 26 Nov 2026 at 7:00 PM" for the window's end.
String untilLabel(DateTime until, DateTime now) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final u = kigaliTime(until), n = kigaliTime(now);
  final same = u.year == n.year && u.month == n.month && u.day == n.day;
  final tomorrow = kigaliTime(now.add(const Duration(days: 1)));
  final isTomorrow = u.year == tomorrow.year && u.month == tomorrow.month && u.day == tomorrow.day;
  final day = same ? 'Today' : (isTomorrow ? 'Tomorrow' : '');
  final date = '${u.day} ${months[u.month - 1]} ${u.year}';
  return '${day.isEmpty ? '' : '$day, '}$date at ${kigaliClockUpper(until)}';
}

/// The save-as-listing body the server expects.
Json listingPayload({
  required String businessId,
  required String name,
  required String description,
  required String category,
  required num original,
  required num offer,
  required int stock,
  required String unit,
  required DateTime from,
  required DateTime until,
  required List<String> allergens,
  required List<String> dietary,
  bool delivery = false,
  bool draft = false,
  bool forUpdate = false,
}) =>
    {
      'title': name.trim(),
      'description': description.trim(),
      'category': category,
      if (!forUpdate) 'business': businessId,
      'pricing': {'price': offer, 'originalPrice': original, 'currency': 'RWF'},
      'inventory': {'quantity': stock, 'unit': unit},
      'timeWindow': {
        'availableFrom': from.toUtc().toIso8601String(),
        'availableUntil': until.toUtc().toIso8601String(),
      },
      'nutritionalInfo': {'allergens': allergens},
      'dietary': dietary,
      // Pickup is always possible; "delivery" also lets customers ask for a courier.
      'fulfillment': delivery ? 'delivery' : 'pickup',
      if (draft && !forUpdate) 'status': 'draft',
    };

/// "#LST-8902"-style reference from the listing id: the last 4 characters.
String listingReference(String id) => '#LST-${id.length <= 4 ? id : id.substring(id.length - 4)}'.toUpperCase();

/// "loaves" -> "loaf", for "You save customers 2,700 RWF per loaf".
String unitSingular(String unit) => switch (unit) {
      'items' || 'item' || '' => 'item',
      'loaves' => 'loaf',
      'boxes' => 'box',
      'packs' => 'pack',
      'portions' => 'portion',
      'litres' => 'litre',
      _ => unit,
    };

/// What a shopper saves per unit, in RWF, or null when there is no discount.
num? savingPerUnit(num original, num offer) => (original > 0 && offer >= 0 && offer < original) ? original - offer : null;


/// One line for a listing's window, in Kigali time. A same-day window reads
/// "Pickup today, 5:00 PM – 7:00 PM"; one that runs for days names both ends:
/// "Live today, 12:00 AM until Tue 15 Dec, 7:00 PM".
String windowLine(DateTime from, DateTime until, DateTime now) {
  String day(DateTime t) {
    final l = dayLabel(t, now);
    return l.startsWith('Today') ? 'today' : l.startsWith('Tomorrow') ? 'tomorrow' : l;
  }

  String clock(DateTime t) {
    final k = kigaliTime(t);
    final h = k.hour % 12 == 0 ? 12 : k.hour % 12;
    return '$h:${k.minute.toString().padLeft(2, '0')} ${k.hour < 12 ? 'AM' : 'PM'}';
  }

  final a = kigaliTime(from), b = kigaliTime(until);
  if (a.year == b.year && a.month == b.month && a.day == b.day) {
    return 'Pickup ${day(from)}, ${clock(from)} – ${clock(until)}';
  }
  return 'Live ${day(from)}, ${clock(from)} until ${day(until)}, ${clock(until)}';
}
