import 'rwanda_phone.dart';

/// The delivery spot a courier rider is sent to, as a real map point.
///
/// With the courier, a delivery is priced and booked for an exact spot, so a
/// guessed point means a wrong price and a rider sent to the wrong place. The
/// app used to quietly fall back to a fixed point in Kigali when an address
/// could not be found; that is exactly what must never happen.

/// Rough box around Rwanda, the same one the server uses to catch a stray fix
/// or a typo'd pin (Backend/utils/businessReadiness.js).
const double _minLat = -2.9, _maxLat = -1.0, _minLng = 28.8, _maxLng = 31.0;

/// The old "could not find it, pretend it is Kigali" point for a customer's
/// address, as [lng, lat]. An address saved with these exact numbers was never
/// really located.
const List<double> legacyFallbackCoordinates = [30.0619, -1.9441];

/// The same made-up fallback the app used when a SHOP's address could not be
/// found. A shop saved with these numbers was never really located, and the
/// courier collects from the shop's pin.
const List<double> legacyShopFallbackCoordinates = [30.0619, -1.9403];

bool _isLegacyFallback(double lng, double lat) =>
    (lng == legacyFallbackCoordinates[0] && lat == legacyFallbackCoordinates[1]) ||
    (lng == legacyShopFallbackCoordinates[0] &&
        lat == legacyShopFallbackCoordinates[1]);

/// A latitude/longitude pair.
class DeliverySpot {
  final double lat;
  final double lng;
  const DeliverySpot(this.lat, this.lng);
}

/// Why a saved address cannot be used for a delivery, or null if it can.
/// [coordinates] is the server's order: [longitude, latitude].
String? deliverySpotProblem(List<double>? coordinates) {
  if (coordinates == null || coordinates.length < 2) {
    return 'This address has no map location. Please add it again with the GPS button.';
  }
  final lng = coordinates[0], lat = coordinates[1];
  if (!lng.isFinite || !lat.isFinite || (lat == 0 && lng == 0)) {
    return 'This address has no map location. Please add it again with the GPS button.';
  }
  if (_isLegacyFallback(lng, lat)) {
    return 'This address was never located on the map. Please add it again with the GPS button.';
  }
  if (lat < _minLat || lat > _maxLat || lng < _minLng || lng > _maxLng) {
    return 'That address is outside Rwanda, so we cannot deliver there.';
  }
  return null;
}

/// Why a SHOP's location cannot be used, or null if it is a real spot in Rwanda.
/// The words match the server's own (Backend/utils/businessReadiness.js), so a
/// shop sees the same message whether the app or the server catches it.
String? shopLocationProblem(List<double>? coordinates) {
  if (coordinates == null || coordinates.length < 2) {
    return 'Please set your shop location on the map (or tap "Use my current location").';
  }
  final lng = coordinates[0], lat = coordinates[1];
  if (!lng.isFinite || !lat.isFinite || (lat == 0 && lng == 0)) {
    return 'Please set your shop location on the map (or tap "Use my current location").';
  }
  if (_isLegacyFallback(lng, lat)) {
    return 'Your shop location was never set on the map. Please set where your shop really is (or tap "Use my current location").';
  }
  if (lat < _minLat || lat > _maxLat || lng < _minLng || lng > _maxLng) {
    return 'That location is outside Rwanda. Please set where your shop really is.';
  }
  return null;
}

/// Which point to use for a shop's address when it is submitted.
///
/// A point already captured (the phone's GPS, or the one on file) is kept only
/// while the address text still matches the one it was captured for; if the
/// address was edited, the new text is looked up instead, so a stale pin is
/// never sent. Returns null when no real point can be found - never a guess.
/// [lookup] turns an address into [longitude, latitude], or null if not found.
Future<List<double>?> pickShopLocation({
  required List<double>? current,
  required String? currentFor,
  required String typedAddress,
  required Future<List<double>?> Function(String address) lookup,
}) async {
  final typed = typedAddress.trim();
  if (current != null && (currentFor == null || typed == currentFor.trim())) {
    return current;
  }
  if (typed.isEmpty) return null;
  return lookup(typed);
}

/// The spot for [coordinates] ([longitude, latitude]), or null if unusable.
DeliverySpot? deliverySpotFrom(List<double>? coordinates) {
  if (deliverySpotProblem(coordinates) != null) return null;
  return DeliverySpot(coordinates![1], coordinates[0]);
}

/// The `deliveryDetails` the server expects on a quote or checkout.
///
/// [recipientPhone] is only sent when given (a quote does not need it; the
/// order does). It is sent in the "+250788123456" form the server stores.
/// Returns null when there is no usable spot, so callers cannot send a guess.
Map<String, dynamic>? buildDeliveryDetails({
  required String addressText,
  required List<double>? coordinates,
  String? recipientPhone,
  String? recipientName,
  String? instructions,
}) {
  final spot = deliverySpotFrom(coordinates);
  if (spot == null) return null;
  final phone = toInternationalRwandaMobile(recipientPhone);
  return {
    'address': addressText,
    'location': {'lat': spot.lat, 'lng': spot.lng},
    if (phone != null) 'recipientPhone': phone,
    if (recipientName != null && recipientName.trim().isNotEmpty)
      'recipientName': recipientName.trim(),
    // A note for the courier, kept short so it fits the courier's notes field.
    if (instructions != null && instructions.trim().isNotEmpty)
      'instructions': instructions.trim().length > 200
          ? instructions.trim().substring(0, 200)
          : instructions.trim(),
  };
}

/// Text for a Rwandan phone field: null when fine, else what to tell the person.
String? recipientPhoneProblem(String? input) {
  if (input == null || input.trim().isEmpty) {
    return 'Please add a phone number the rider can call';
  }
  if (!isRwandaMobile(input)) {
    return 'Please enter a Rwandan mobile number the rider can call, for example 0788 123 456';
  }
  return null;
}
