import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/business_model.dart';
import '../../../core/utils/delivery_spot.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_verification.dart' show kDocumentExtensions;

/// A document the vendor chose to upload.
class PickedDoc {
  const PickedDoc({required this.path, required this.name, required this.bytes});

  final String path;
  final String name;
  final int bytes;
}

/// What the vendor has filled in across the three verification steps.
class VerificationDraft {
  const VerificationDraft({
    this.seededFor,
    this.type,
    this.name = '',
    this.phone = '',
    this.address = '',
    this.coords,
    this.coordsFor,
    this.document,
  });

  /// The shop id the form was filled from, so it is only prefilled once.
  final String? seededFor;
  final String? type;
  final String name;

  /// What was typed: "788 123 456" or any Rwandan form.
  final String phone;
  final String address;

  /// [longitude, latitude] of a REAL place, or null.
  final List<double>? coords;

  /// The address text [coords] belong to. If the text changes the point is
  /// looked up again instead of keeping a stale pin.
  final String? coordsFor;
  final PickedDoc? document;

  VerificationDraft copyWith({
    String? seededFor,
    String? type,
    String? name,
    String? phone,
    String? address,
    List<double>? coords,
    bool clearCoords = false,
    String? coordsFor,
    PickedDoc? document,
    bool clearDocument = false,
  }) =>
      VerificationDraft(
        seededFor: seededFor ?? this.seededFor,
        type: type ?? this.type,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        coords: clearCoords ? null : (coords ?? this.coords),
        coordsFor: clearCoords ? null : (coordsFor ?? this.coordsFor),
        document: clearDocument ? null : (document ?? this.document),
      );
}

class VerificationDraftNotifier extends StateNotifier<VerificationDraft> {
  VerificationDraftNotifier() : super(const VerificationDraft());

  /// Fills the form from the shop on file, once per shop. A location on file
  /// is kept unless it is the made-up fallback the app once saved.
  void seed(Business b) {
    if (state.seededFor == b.id) return;
    final coords = (b.locationCoords != null && shopLocationProblem(b.locationCoords) == null)
        ? b.locationCoords
        : null;
    final national = normalizeRwandaMobile(b.phone);
    state = VerificationDraft(
      seededFor: b.id,
      type: b.type,
      name: b.name,
      phone: national == null ? (b.phone ?? '') : national.substring(3),
      address: b.address ?? '',
      coords: coords,
      coordsFor: coords == null ? null : (b.address ?? ''),
    );
  }

  void setType(String type) => state = state.copyWith(type: type);
  void setName(String v) => state = state.copyWith(name: v);
  void setPhone(String v) => state = state.copyWith(phone: v);

  /// Typing a different address drops the pin that belonged to the old one.
  void setAddress(String v) {
    final stale = state.coords != null && state.coordsFor != v.trim();
    state = state.copyWith(address: v, clearCoords: stale);
  }

  void setPlace({required String address, required List<double> coords}) =>
      state = state.copyWith(
        address: address,
        coords: coords,
        coordsFor: address.trim(),
      );

  void setDocument(PickedDoc d) => state = state.copyWith(document: d);
  void clearDocument() => state = state.copyWith(clearDocument: true);
  void reset() => state = const VerificationDraft();
}

final verificationDraftProvider =
    StateNotifierProvider<VerificationDraftNotifier, VerificationDraft>(
  (ref) => VerificationDraftNotifier(),
);

// ── finding the shop on the map ──────────────────────────────────────────────

/// Where the shop is. Replaceable in tests (the real one uses GPS and the
/// phone's address search).
abstract class ShopLocator {
  /// The phone's current place, or throws a [String] message people can read.
  Future<({List<double> coords, String address})> current();

  /// The point for a typed address in Kigali, or null when none is found.
  Future<List<double>?> lookup(String address);
}

class DeviceShopLocator implements ShopLocator {
  const DeviceShopLocator();

  @override
  Future<({List<double> coords, String address})> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'Location services are off. Turn them on, or type the address.';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw 'Location permission was refused. You can type the address instead.';
    }
    if (permission == LocationPermission.deniedForever) {
      throw 'Location is blocked for ChopNow. Turn it on in Settings, or type the address.';
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
    var address = '';
    try {
      final marks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (marks.isNotEmpty) {
        final m = marks.first;
        address = [m.street, m.subLocality, m.locality]
            .where((s) => s != null && s.isNotEmpty)
            .join(', ');
      }
    } catch (_) {
      // The point is what matters; the person can type the address.
    }
    return (coords: [pos.longitude, pos.latitude], address: address);
  }

  @override
  Future<List<double>?> lookup(String address) async {
    try {
      final found = await locationFromAddress('$address, Kigali');
      return found.isEmpty ? null : [found.first.longitude, found.first.latitude];
    } catch (_) {
      return null;
    }
  }
}

final shopLocatorProvider = Provider<ShopLocator>((ref) => const DeviceShopLocator());

// ── sending the application ──────────────────────────────────────────────────

/// Why an application could not be sent, in words for the vendor.
class VerificationException implements Exception {
  VerificationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Sends the application: name and type if they changed, then the documents,
/// phone, address and the shop's REAL location (never a guess), which puts the
/// shop in the "pending" state. The caller refreshes `myBusinessesProvider`.
Future<void> submitApplication({
  required ShopLocator locator,
  required Business business,
  required VerificationDraft draft,
}) async {
  final doc = draft.document;
  if (doc == null) {
    throw VerificationException('Please upload a document to verify your business.');
  }
  final typed = draft.address.trim();
  final coords = await pickShopLocation(
    current: draft.coords,
    currentFor: draft.coordsFor,
    typedAddress: typed,
    lookup: locator.lookup,
  );
  final locationIssue = shopLocationProblem(coords);
  if (locationIssue != null) throw VerificationException(locationIssue);

  try {
    final name = draft.name.trim();
    final type = draft.type;
    if (name != business.name || (type != null && type != business.type)) {
      await ApiClient.instance.put(AppEndpoints.businessById(business.id), data: {
        'name': name,
        if (type != null) 'type': type,
      });
    }
    final form = FormData();
    form.fields
      ..add(MapEntry('phone', toInternationalRwandaMobile(draft.phone) ?? draft.phone.trim()))
      ..add(MapEntry('address', typed))
      ..add(MapEntry('location', '{"lat": ${coords![1]}, "lng": ${coords[0]}}'));
    form.files.add(MapEntry(
      'documents',
      await MultipartFile.fromFile(doc.path, filename: doc.name),
    ));
    await ApiClient.instance.post(AppEndpoints.businessKyc(business.id), data: form);
  } on DioException catch (e) {
    throw VerificationException(ApiException.fromDioError(e).message);
  }
}

// ── choosing the document ────────────────────────────────────────────────────

/// Opens the phone's file chooser for a PDF, PNG or JPG. Null when cancelled.
/// Replaceable in tests.
typedef DocumentPicker = Future<PickedDoc?> Function();

final documentPickerProvider = Provider<DocumentPicker>((ref) {
  return () async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: kDocumentExtensions,
      allowMultiple: false,
    );
    final f = (result == null || result.files.isEmpty) ? null : result.files.first;
    if (f == null || f.path == null) return null;
    return PickedDoc(path: f.path!, name: f.name, bytes: f.size);
  };
});

// ── the one-time "You are approved" screen ───────────────────────────────────

String _seenKey(String businessId) => 'vendor_approved_seen_$businessId';

/// Whether this shop has already been shown the approval screen on this phone.
Future<bool> approvalSeen(String businessId) async {
  try {
    return (await SharedPreferences.getInstance()).getBool(_seenKey(businessId)) ?? false;
  } catch (_) {
    return true; // never trap a vendor on a celebration screen
  }
}

Future<void> markApprovalSeen(String businessId) async {
  try {
    await (await SharedPreferences.getInstance()).setBool(_seenKey(businessId), true);
  } catch (_) {}
}
