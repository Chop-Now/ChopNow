import 'order_helpers.dart' show Json;
import 'vendor_dashboard.dart' show kigaliTime;

/// What a shop's Customer Reviews screen says (Stitch flow 9C), from the
/// reviews the server returns for the shop (GET /reviews/business/:id).

Json _m(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

int ratingOf(Json r) =>
    (r['rating'] is num ? (r['rating'] as num).round() : 0).clamp(0, 5);

String commentOf(Json r) => '${r['comment'] ?? ''}'.trim();

bool hasComment(Json r) => commentOf(r).isNotEmpty;

/// The shop's reply, or null.
String? replyOf(Json r) {
  final c = '${_m(r['businessResponse'])['comment'] ?? ''}'.trim();
  return c.isEmpty ? null : c;
}

class ReviewSummary {
  const ReviewSummary({
    this.average = 0,
    this.count = 0,
    this.withComments = 0,
    this.percent = const {5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
  });

  /// One decimal place, e.g. 4.8; 0 when there are no reviews.
  final double average;
  final int count;
  final int withComments;

  /// Share of reviews at each star level, 0 to 100 (whole numbers).
  final Map<int, int> percent;
}

/// The numbers from the reviews in hand. [total] is how many the server says
/// there are (it may be more than were loaded); the average and the bars are
/// worked out from those loaded.
ReviewSummary summarize(List<Json> reviews, {int? total}) {
  final rated = [
    for (final r in reviews)
      if (ratingOf(r) > 0) r
  ];
  if (rated.isEmpty) return ReviewSummary(count: total ?? 0);
  final counts = {for (var i = 1; i <= 5; i++) i: 0};
  var sum = 0;
  for (final r in rated) {
    counts[ratingOf(r)] = counts[ratingOf(r)]! + 1;
    sum += ratingOf(r);
  }
  // Round the shares so they add to 100 where they can: largest remainder.
  final n = rated.length;
  final exact = {for (final e in counts.entries) e.key: e.value * 100 / n};
  final floors = {for (final e in exact.entries) e.key: e.value.floor()};
  var left = 100 - floors.values.fold(0, (a, b) => a + b);
  final byRemainder = exact.keys.toList()
    ..sort(
        (a, b) => (exact[b]! - floors[b]!).compareTo(exact[a]! - floors[a]!));
  for (final k in byRemainder) {
    if (left <= 0) break;
    if (counts[k]! > 0) {
      floors[k] = floors[k]! + 1;
      left--;
    }
  }
  return ReviewSummary(
    average: (sum / n * 10).round() / 10,
    count: total ?? n,
    withComments: reviews.where(hasComment).length,
    percent: {for (var i = 5; i >= 1; i--) i: floors[i]!},
  );
}

/// How many full, half and empty stars to draw for [average].
({int full, bool half, int empty}) starsFor(double average) {
  final whole = average.floor();
  final frac = average - whole;
  final half = frac >= 0.25 && frac < 0.75;
  final full = frac >= 0.75 ? whole + 1 : whole;
  final f = full.clamp(0, 5);
  final e = 5 - f - (half && f < 5 ? 1 : 0);
  return (full: f, half: half && f < 5, empty: e < 0 ? 0 : e);
}

/// "Aline", or "Customer".
String reviewerName(Json r) {
  final c = _m(r['customer']);
  final f = '${c['firstName'] ?? ''}'.trim();
  return f.isEmpty ? 'Customer' : f;
}

/// "Aline K." - first name and the initial of the last one, whatever the server
/// sent (an older server sends the whole surname; it is never shown in full).
String reviewerLabel(Json r) {
  final c = _m(r['customer']);
  final first = '${c['firstName'] ?? ''}'.trim();
  final last = '${c['lastName'] ?? ''}'.trim().replaceAll('.', '');
  if (first.isEmpty) return 'A customer';
  return last.isEmpty ? first : '$first ${last[0].toUpperCase()}.';
}

String reviewerInitial(Json r) => reviewerName(r)[0].toUpperCase();

/// "Order #CN-8501", or null when the server did not say.
String? reviewOrderLabel(Json r) {
  final o = r['order'];
  final n = o is Map ? '${o['orderNumber'] ?? ''}'.trim() : '';
  return n.isEmpty ? null : 'Order ${n.startsWith('#') ? n : '#$n'}';
}

/// "Today at 5:15 PM", "Yesterday at 4:40 PM", "2 days ago", "14 Oct 2026".
String reviewWhen(DateTime? t, DateTime now) {
  if (t == null) return '';
  final k = kigaliTime(t), n = kigaliTime(now);
  final days = DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(k.year, k.month, k.day))
      .inDays;
  final h = k.hour % 12 == 0 ? 12 : k.hour % 12;
  final time =
      '$h:${k.minute.toString().padLeft(2, '0')} ${k.hour < 12 ? 'AM' : 'PM'}';
  if (days <= 0) return 'Today at $time';
  if (days == 1) return 'Yesterday at $time';
  if (days < 7) return '$days days ago';
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${k.day} ${m[k.month - 1]} ${k.year}';
}

/// The reviews to show: all, or only those with words. Newest first.
List<Json> shownReviews(List<Json> reviews, {required bool onlyComments}) {
  final out = [
    for (final r in reviews)
      if (!onlyComments || hasComment(r)) r
  ];
  out.sort((a, b) {
    final x = DateTime.tryParse('${a['createdAt']}'),
        y = DateTime.tryParse('${b['createdAt']}');
    if (x == null || y == null) return 0;
    return y.compareTo(x);
  });
  return out;
}

const int kMaxReply = 500;

/// Why [text] cannot be sent as a reply; null when it can.
String? replyProblem(String text) {
  final t = text.trim();
  if (t.isEmpty) return 'Write a reply first.';
  if (t.length > kMaxReply) return 'Keep it to $kMaxReply characters.';
  return null;
}

/// A starting line for the reply box: a thank-you for good ratings, an
/// apology for low ones.
String replyHint(Json r) => ratingOf(r) >= 4
    ? 'Write a kind public response...'
    : 'Apologize or clarify...';

/// The words for a highlight a customer picked ("fresh_delicious" ->
/// "Fresh & Delicious"); null for one this app does not know.
String? reviewTagLabel(String id) => const {
      'fresh_delicious': 'Fresh & Delicious',
      'fast_delivery': 'Fast Delivery',
      'great_packaging': 'Great Packaging',
      'great_value': 'Great Value',
    }[id];
