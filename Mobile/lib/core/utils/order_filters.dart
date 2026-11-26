import '../models/listing_model.dart';
import '../models/order_model.dart';
import 'listing_display.dart';
import 'order_display.dart';

/// Filtering the order history and working out a reorder. Pure functions, so
/// they are tested without a screen.

enum PastStatus { all, completed, cancelled }

enum DateRange {
  any('Any time'),
  week('Last 7 days'),
  month('Last 30 days'),
  quarter('Last 3 months');

  const DateRange(this.label);
  final String label;

  Duration? get span => switch (this) {
        DateRange.any => null,
        DateRange.week => const Duration(days: 7),
        DateRange.month => const Duration(days: 30),
        DateRange.quarter => const Duration(days: 90),
      };
}

extension OrderBucket on Order {
  /// Finished, one way or the other.
  bool get isPast => isCompleted || isCancelled;
}

/// Keeps the orders whose shop name (or order number) contains [query].
List<Order> matchingQuery(List<Order> orders, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return orders;
  return orders
      .where((o) =>
          o.shopName.toLowerCase().contains(q) || o.number.toLowerCase().contains(q))
      .toList();
}

/// The past orders that match the chips on the Past tab.
List<Order> filterPast(
  List<Order> past, {
  PastStatus status = PastStatus.all,
  DateRange range = DateRange.any,
  required DateTime now,
}) {
  final span = range.span;
  return past.where((o) {
    if (status == PastStatus.completed && !o.isCompleted) return false;
    if (status == PastStatus.cancelled && !o.isCancelled) return false;
    if (span != null) {
      final placed = o.createdAt;
      if (placed != null && now.difference(placed) > span) return false;
    }
    return true;
  }).toList();
}

/// Meals rescued across finished orders, for "You've rescued N meals!".
int mealsRescued(List<Order> orders) {
  final total = orders.fold<double>(0, (sum, o) => sum + (o.rescuedMeals ?? 0));
  return total.round();
}

/// What a reorder can put in the cart right now.
class ReorderPlan {
  const ReorderPlan(this.available, this.missing);

  /// Listings still on offer, with how many to add.
  final List<({Listing listing, int quantity})> available;

  /// How many of the order's items are no longer on offer.
  final int missing;

  bool get isEmpty => available.isEmpty;
}

/// Surplus deals are one-off, so a reorder only adds what is still on offer
/// (and never more than the shop has left).
ReorderPlan planReorder(Order order, List<Listing> live, DateTime now) {
  final byId = {for (final l in live) l.id: l};
  final available = <({Listing listing, int quantity})>[];
  var missing = 0;
  for (final item in order.items) {
    final l = byId[item.listingId];
    final end = l?.endsAt;
    final open = l != null && !l.isSoldOut && (end == null || end.isAfter(now));
    if (!open) {
      missing++;
      continue;
    }
    final qty = item.quantity < l.quantity ? item.quantity : l.quantity;
    available.add((listing: l, quantity: qty < 1 ? 1 : qty));
  }
  return ReorderPlan(available, missing);
}
