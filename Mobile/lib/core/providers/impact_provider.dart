import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../models/impact_model.dart';
import '../utils/impact_badges.dart';
import '../utils/impact_series.dart';

Map<String, dynamic> _body(dynamic data) {
  if (data is! Map) return const {};
  final inner = data['data'] ?? data['impact'] ?? data;
  return inner is Map ? Map<String, dynamic>.from(inner) : const {};
}

/// The signed-in person's rescue impact.
final impactProvider = FutureProvider<Impact>((ref) async {
  final response = await ApiClient.instance.get(AppEndpoints.userImpact);
  return Impact.fromJson(_body(response.data));
});

/// How impact is estimated (public): the factor table and its sources.
final impactMethodProvider = FutureProvider<ImpactMethod>((ref) async {
  final response = await ApiClient.instance.get(AppEndpoints.impactMethodology);
  return ImpactMethod.fromJson(_body(response.data));
});

/// The person's badges as the server works them out, or null when it cannot
/// (an older server): the screens then work them out from the totals.
final impactBadgesProvider = FutureProvider<List<BadgeProgress>?>((ref) async {
  try {
    final response = await ApiClient.instance.get(AppEndpoints.impactBadges);
    final data = response.data;
    return badgesFromServer(data is Map ? data['badges'] : null);
  } catch (_) {
    return null;
  }
});

/// Impact over a week, a year or all years, as the server buckets it; null when
/// it cannot (an older server).
final impactSeriesProvider =
    FutureProvider.autoDispose.family<ImpactSeries?, ImpactRange>((ref, range) async {
  try {
    final response = await ApiClient.instance
        .get(AppEndpoints.impactSeries, queryParameters: {'range': range.name});
    return seriesFromServer(response.data, range);
  } catch (_) {
    return null;
  }
});
