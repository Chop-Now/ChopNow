import 'dart:async';

import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/services/socket_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_dio_adapter.dart';
import 'fake_firebase.dart';
import 'fake_secure_storage.dart';

/// A fixed "now" so countdowns and pickup windows are exact in tests.
final DateTime kNow = DateTime(2026, 11, 22, 14, 0);

/// A raw listing map as the server sends it.
Map<String, dynamic> listingJson(
  String id,
  String title, {
  String shop = 'Brioche Bakery Kigali',
  String shopId = 'b1',
  String category = 'baked-goods',
  double price = 2400,
  double original = 6000,
  Duration endsIn = const Duration(hours: 1, minutes: 20),
  double? distance = 0.8,
  int quantity = 5,
  String street = 'Nyarutarama, KG 9 Ave',
  double? rating = 4.8,
  // The shop's map point as the server sends it: [longitude, latitude].
  List<double>? shopPoint,
  String? shopType,
  double? shopRating,
  int shopReviews = 0,
  // 'pickup' or 'delivery' (the server's default is pickup); omitted when null.
  String? fulfillment,
}) =>
    {
      '_id': id,
      'title': title,
      'description': 'Fresh surplus $title',
      'category': category,
      'pricing': {'price': price, 'originalPrice': original},
      'inventory': {'quantity': quantity},
      if (fulfillment != null) 'fulfillment': fulfillment,
      'images': const <String>[],
      'timeWindow': {
        'availableFrom':
            kNow.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
        'availableUntil': kNow.add(endsIn).toUtc().toIso8601String(),
      },
      'business': {
        '_id': shopId,
        'name': shop,
        'address': {'street': street},
        if (shopType != null) 'type': shopType,
        if (shopPoint != null)
          'location': {'type': 'Point', 'coordinates': shopPoint},
        if (shopRating != null)
          'rating': {'average': shopRating, 'count': shopReviews},
      },
      if (distance != null) 'distance': distance,
      if (rating != null) 'rating': rating,
    };

/// Three deals across three shops and categories.
List<Map<String, dynamic>> sampleDeals() => [
      listingJson('a', 'Artisanal Sourdough'),
      listingJson('b', 'Hass Avocados',
          shop: 'Kimironko Farmers Market',
          shopId: 'b2',
          category: 'fruit-veg',
          price: 1800,
          original: 4500,
          endsIn: const Duration(minutes: 45),
          distance: 1.4,
          street: 'Kimironko'),
      listingJson('c', 'Milk & Yogurt Pack',
          shop: 'Gikondo Fresh Dairy',
          shopId: 'b3',
          category: 'dairy',
          price: 1500,
          original: 3000,
          endsIn: const Duration(hours: 30),
          distance: 3.2,
          street: 'Gikondo'),
    ];

Map<String, dynamic> userJson() => {
      '_id': 'u1',
      'firstName': 'Keza',
      'lastName': 'Kalisa',
      'email': 'keza@chopnow.rw',
      'roles': ['consumer'],
      'activeRole': 'consumer',
      'emailVerified': true,
      'addresses': [
        {'label': 'Home', 'street': 'KG 674 St, Kimironko', 'isDefault': true},
      ],
    };

/// A handler that returns null to mean "use the default answer". It may answer
/// later (a Future), to test the in-flight state.
typedef MaybeHandler = FutureOr<FakeResponse?> Function(RequestOptions options);

/// Installs the fake server and fake storage; call from `setUp`.
/// Returns the recorded requests. [extra] is asked first; return null from it
/// to fall back to the defaults (profile, favourites, unread count...).
List<RequestOptions> installFakeApi({MaybeHandler? extra}) {
  installFakeFirebase();
  FakeSecureStorage.install();
  final calls = <RequestOptions>[];
  ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) async {
    calls.add(o);
    final custom = await extra?.call(o);
    if (custom != null) return custom;
    if (o.path == AppEndpoints.profile) {
      return FakeResponse(200, {'user': userJson()});
    }
    if (o.path == AppEndpoints.favorites) return const FakeResponse(200, []);
    if (o.path == AppEndpoints.notificationsUnreadCount) {
      return const FakeResponse(200, {'count': 0});
    }
    if (o.path == AppEndpoints.toggleFavorite) {
      return const FakeResponse(200, {'action': 'added'});
    }
    return const FakeResponse(200, {});
  });
  return calls;
}

/// Signing in opens the real Socket.IO client, which keeps a 20 second timer.
/// Close it and let that timer run out so the test ends with nothing pending.
Future<void> closeSocket(WidgetTester tester) async {
  SocketService().disconnect();
  await tester.pump(const Duration(seconds: 21));
}
