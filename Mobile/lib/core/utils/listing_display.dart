import 'package:intl/intl.dart';

import '../models/listing_model.dart';
import 'address_text.dart';

/// "RWF 2,400" - the price format used on every card.
String formatRwf(num amount) =>
    'RWF ${NumberFormat.decimalPattern('en').format(amount.round())}';

/// "6,000": an amount with thousands separators and no currency, for the
/// struck-through old price.
String formatPlainAmount(num amount) =>
    NumberFormat.decimalPattern('en').format(amount.round());

/// "5 to 7pm" / "5:30 to 7pm" / "9am to 12pm": a pickup window in plain words.
String _windowWords(DateTime from, DateTime until) {
  String hour(DateTime d, {required bool withSuffix}) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute == 0 ? '' : ':${d.minute.toString().padLeft(2, '0')}';
    final suffix = d.hour < 12 ? 'am' : 'pm';
    return withSuffix ? '$h$m$suffix' : '$h$m';
  }

  final sameHalf = (from.hour < 12) == (until.hour < 12);
  return '${hour(from, withSuffix: !sameHalf)} to ${hour(until, withSuffix: true)}';
}

/// Text the discovery cards show for a [Listing]. Kept out of the widgets so
/// the rules (what counts as "ending soon", how a distance reads) are tested
/// on their own.
extension ListingDisplay on Listing {
  /// A readable label for the server's category key.
  String get categoryLabel => switch (category) {
        'fruit-veg' => 'Produce',
        'baked-goods' => 'Bakery',
        'meals' => 'Meals',
        'dairy' => 'Dairy',
        'meat' => 'Meat',
        'beverages' => 'Drinks',
        'pantry' => 'Pantry',
        _ => 'Surplus',
      };

  /// The neighbourhood of the shop selling this, if the server sent one.
  String? get areaLabel {
    final raw = business?['address'];
    if (raw is Map) {
      for (final key in const ['neighborhood', 'neighbourhood', 'sector', 'area', 'street', 'city']) {
        final v = realAddressPart(raw[key]);
        if (v != null) return _firstPart(v);
      }
    } else {
      final v = realAddressPart(raw);
      if (v != null) return _firstPart(v);
    }
    return null;
  }

  /// The moment this deal stops being available.
  DateTime? get endsAt => availableUntil ?? expiresAt;

  /// "Ends in 1h 20m" / "Ends in 45m", or null when unknown or already over.
  String? endsInLabel(DateTime now) {
    final end = endsAt;
    if (end == null) return null;
    final left = end.difference(now);
    if (left.isNegative || left == Duration.zero) return null;
    final days = left.inDays;
    if (days >= 1) return 'Ends in ${days}d';
    final hours = left.inHours;
    final minutes = left.inMinutes % 60;
    if (hours >= 1) return minutes == 0 ? 'Ends in ${hours}h' : 'Ends in ${hours}h ${minutes}m';
    return 'Ends in ${left.inMinutes.clamp(1, 59)}m';
  }

  /// A bare copy that carries only a pickup window, for formatting a window
  /// that is the overlap of several listings.
  Listing copyWithWindow(DateTime? from, DateTime? until) => Listing(
        id: id,
        title: title,
        description: '',
        price: price,
        offerPrice: offerPrice,
        quantity: quantity,
        photos: const [],
        availableFrom: from,
        availableUntil: until,
      );

  /// True when the deal ends within [within] from [now].
  bool endsSoon(DateTime now, {Duration within = const Duration(hours: 6)}) {
    final end = endsAt;
    if (end == null) return false;
    final left = end.difference(now);
    return !left.isNegative && left <= within;
  }

  /// "Pickup 5:00 pm - 7:00 pm" in the phone's local time. A window that spans
  /// days names its days: "Pickup until Wed 30 Dec, 7:49 pm" once it is open,
  /// or "Pickup Fri 4 Dec, 9:00 am - Wed 30 Dec, 7:49 pm" before it opens.
  String? get pickupLabel => pickupLabelAt(DateTime.now());

  /// True when the pickup window starts on one day and ends on another.
  bool get windowSpansDays {
    final from = availableFrom?.toLocal();
    final until = endsAt?.toLocal();
    if (from == null || until == null) return false;
    return from.year != until.year ||
        from.month != until.month ||
        from.day != until.day;
  }

  String? pickupLabelAt(DateTime now) {
    final from = availableFrom?.toLocal();
    final until = endsAt?.toLocal();
    if (until == null) return null;
    String t(DateTime d) {
      final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final m = d.minute.toString().padLeft(2, '0');
      return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
    }

    String day(DateTime d) =>
        '${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]} ${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';

    if (from == null) return 'Pickup until ${t(until)}';
    final sameDay = from.year == until.year &&
        from.month == until.month &&
        from.day == until.day;
    if (sameDay) return 'Pickup ${t(from)} – ${t(until)}';
    if (!from.isAfter(now)) return 'Pickup until ${day(until)}, ${t(until)}';
    return 'Pickup ${day(from)}, ${t(from)} – ${day(until)}, ${t(until)}';
  }

  /// "Pickup today, 5 to 7pm" / "Pickup tomorrow, 9am to 12pm" / "Pickup Sat 12 Dec,
  /// 5 to 7pm": the window in plain words, in the phone's local time. With no
  /// start it reads "Pickup today until 7pm".
  String? pickupSentence(DateTime now) {
    final until = endsAt?.toLocal();
    if (until == null) return null;
    final from = availableFrom?.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    String dayWord(DateTime d) {
      final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
      if (diff == 0) return 'today';
      if (diff == 1) return 'tomorrow';
      return '${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]} ${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';
    }

    String clock(DateTime d) {
      final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final m = d.minute == 0 ? '' : ':${d.minute.toString().padLeft(2, '0')}';
      return '$h$m${d.hour < 12 ? 'am' : 'pm'}';
    }

    final when = dayWord(until);
    if (from == null) return 'Pickup $when until ${clock(until)}';
    final sameDay = from.year == until.year &&
        from.month == until.month &&
        from.day == until.day;
    if (sameDay) return 'Pickup $when, ${_windowWords(from, until)}';
    // A window that spans days: naming only the last day would read as a
    // same-day window, so say "until" once it is open, else give both ends.
    if (!from.isAfter(now)) return 'Pickup until $when, ${clock(until)}';
    return 'Pickup ${dayWord(from)}, ${clock(from)} to $when, ${clock(until)}';
  }

  /// "0.8 km" or "350 m"; null when the phone's position is unknown.
  String? get distanceLabel {
    final d = distance;
    if (d == null) return null;
    if (d < 1) return '${(d * 1000).round()} m';
    return '${d.toStringAsFixed(1)} km';
  }

  /// "Kiyovu • 0.8 km", with whichever parts exist.
  String? get whereLabel {
    final parts = [areaLabel, distanceLabel].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(' • ');
  }
}

String _firstPart(String v) => v.split(',').first.trim();
