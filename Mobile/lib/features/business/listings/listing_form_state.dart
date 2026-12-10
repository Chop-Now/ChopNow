import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_listing.dart';

/// A photo the shop just took.
class TakenPhoto {
  const TakenPhoto({required this.path, required this.name, required this.bytes});
  final String path;
  final String name;
  final int bytes;

  String get sizeLabel {
    if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).round()} KB';
  }
}

/// Opens the camera. Replaceable in tests. The server wants LIVE photos, so
/// there is no gallery option.
typedef PhotoTaker = Future<TakenPhoto?> Function();

final listingPhotoTakerProvider = Provider<PhotoTaker>((ref) {
  return () async {
    final shot = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
    if (shot == null) return null;
    return TakenPhoto(path: shot.path, name: shot.name, bytes: await shot.length());
  };
});

/// Uploads a photo to a listing and returns the listing's photo links.
/// Replaceable in tests (real file IO does not mix with the fake clock).
typedef PhotoUploader = Future<List<String>> Function(String listingId, String path);

final listingPhotoUploaderProvider = Provider<PhotoUploader>((ref) => uploadListingPhoto);

/// Everything typed into the new-listing form across its two steps.
class ListingDraft {
  const ListingDraft({
    this.photo,
    this.name = '',
    this.category,
    this.description = '',
    this.original = '',
    this.offer = '',
    this.stock = '10',
    this.unit = 'items',
    this.day,
    this.endDay,
    this.from,
    this.to,
    this.allergens = const [],
    this.dietary = const [],
    this.delivery = false,
    this.createdId,
    this.photoUploaded = false,
  });

  final TakenPhoto? photo;
  final String name;
  final String? category;
  final String description;
  final String original;
  final String offer;
  final String stock;
  final String unit;

  /// Any moment on the day the listing goes live (Kigali).
  final DateTime? day;

  /// Any moment on the day it ends (Kigali); the start day when null.
  final DateTime? endDay;
  final TimeOfDayLite? from;
  final TimeOfDayLite? to;
  final List<String> allergens;
  final List<String> dietary;

  /// The shop also offers delivery (pickup is always available).
  final bool delivery;

  /// Set once the server has made the listing, so a retry never makes a second.
  final String? createdId;
  final bool photoUploaded;

  ListingDraft copyWith({
    TakenPhoto? photo,
    bool clearPhoto = false,
    String? name,
    String? category,
    String? description,
    String? original,
    String? offer,
    String? stock,
    String? unit,
    DateTime? day,
    DateTime? endDay,
    TimeOfDayLite? from,
    TimeOfDayLite? to,
    List<String>? allergens,
    List<String>? dietary,
    bool? delivery,
    String? createdId,
    bool? photoUploaded,
  }) =>
      ListingDraft(
        photo: clearPhoto ? null : (photo ?? this.photo),
        name: name ?? this.name,
        category: category ?? this.category,
        description: description ?? this.description,
        original: original ?? this.original,
        offer: offer ?? this.offer,
        stock: stock ?? this.stock,
        unit: unit ?? this.unit,
        day: day ?? this.day,
        endDay: endDay ?? this.endDay,
        from: from ?? this.from,
        to: to ?? this.to,
        allergens: allergens ?? this.allergens,
        dietary: dietary ?? this.dietary,
        delivery: delivery ?? this.delivery,
        createdId: createdId ?? this.createdId,
        photoUploaded: photoUploaded ?? this.photoUploaded,
      );

  num get originalNum => int.tryParse(original.replaceAll(RegExp(r'[ ,]'), '')) ?? 0;
  num get offerNum => int.tryParse(offer.replaceAll(RegExp(r'[ ,]'), '')) ?? 0;
  int get stockNum => int.tryParse(stock.trim()) ?? 0;
}

class ListingDraftNotifier extends StateNotifier<ListingDraft> {
  ListingDraftNotifier() : super(const ListingDraft());

  void reset() => state = const ListingDraft();
  void update(ListingDraft Function(ListingDraft d) change) => state = change(state);

  void toggleDietary(String key) {
    final has = state.dietary.contains(key);
    final next = [...state.dietary];
    has ? next.remove(key) : next.add(key);
    state = state.copyWith(dietary: next);
  }

  /// Adds an allergen once, ignoring case and blanks.
  void addAllergen(String raw) {
    final a = raw.trim();
    if (a.isEmpty || a.length > 40) return;
    if (state.allergens.any((e) => e.toLowerCase() == a.toLowerCase())) return;
    if (state.allergens.length >= 12) return;
    state = state.copyWith(allergens: [...state.allergens, a]);
  }

  void removeAllergen(String a) {
    final next = [...state.allergens]..remove(a);
    state = state.copyWith(allergens: next);
  }
}

final listingDraftProvider =
    StateNotifierProvider<ListingDraftNotifier, ListingDraft>((ref) => ListingDraftNotifier());

/// What came of saving or publishing.
class ListingSaved {
  const ListingSaved({required this.listing, required this.published});
  final Json listing;
  final bool published;
}

class ListingSaveException implements Exception {
  const ListingSaveException(this.message, {this.savedAsDraft = false});
  final String message;

  /// The listing exists on the server as a draft even though the last step failed.
  final bool savedAsDraft;

  @override
  String toString() => message;
}

String _words(Object e) {
  if (e is DioException) return ApiException.fromDioError(e).message;
  if (e is ApiException) return e.message;
  return "Something went wrong. Please try again.";
}

/// Saves the new-listing form: make it (always as a draft first), upload the
/// photo, then go live if asked. A failure part-way leaves a draft the shop can
/// retry from the same screen without making a second listing.
Future<ListingSaved> saveNewListing(
  Ref ref, {
  required bool publish,
}) async {
  final notifier = ref.read(listingDraftProvider.notifier);
  var d = ref.read(listingDraftProvider);
  final shops = await ref.read(myBusinessesProvider.future);
  if (shops.isEmpty) throw const ListingSaveException('Add your shop first.');
  final from = d.from, to = d.to, day = d.day, category = d.category;
  if (from == null || to == null || day == null || category == null) {
    throw const ListingSaveException('Fill in the details first.');
  }
  final window = pickupWindowFor(day, from, to, endDay: d.endDay);

  final body = listingPayload(
    businessId: shops.first.id,
    name: d.name,
    description: d.description,
    category: category,
    original: d.originalNum,
    offer: d.offerNum,
    stock: d.stockNum,
    unit: d.unit,
    from: window.from,
    until: window.until,
    allergens: d.allergens,
    dietary: d.dietary,
    delivery: d.delivery,
    draft: true,
    forUpdate: d.createdId != null,
  );

  String? id = d.createdId;
  try {
    if (id == null) {
      final res = await ApiClient.instance.post(AppEndpoints.listings, data: body);
      id = _idOf(res.data);
      if (id == null) throw const ListingSaveException("The server didn't confirm the listing. Please try again.");
      notifier.update((x) => x.copyWith(createdId: id));
    } else {
      await ApiClient.instance.put(AppEndpoints.listingById(id), data: body);
    }
  } on ListingSaveException {
    rethrow;
  } catch (e) {
    throw ListingSaveException(_words(e));
  }

  d = ref.read(listingDraftProvider);
  final photo = d.photo;
  if (photo != null && !d.photoUploaded) {
    try {
      await ref.read(listingPhotoUploaderProvider)(id, photo.path);
      notifier.update((x) => x.copyWith(photoUploaded: true));
    } catch (e) {
      throw ListingSaveException(
        "Your listing is saved as a draft, but the photo didn't upload. ${_words(e)}",
        savedAsDraft: true,
      );
    }
  }

  Json saved;
  try {
    if (publish) {
      final res = await ApiClient.instance.put(AppEndpoints.listingById(id), data: {'status': 'active'});
      saved = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {'_id': id};
    } else {
      final res = await ApiClient.instance.get(AppEndpoints.listingById(id));
      saved = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {'_id': id};
    }
  } catch (e) {
    throw ListingSaveException(
      publish
          ? "Your listing is saved as a draft, but it didn't go live. ${_words(e)}"
          : _words(e),
      savedAsDraft: true,
    );
  }
  ref.invalidate(vendorListingsProvider);
  return ListingSaved(listing: saved, published: publish);
}

String? _idOf(dynamic data) {
  if (data is Map) {
    final v = data['_id'] ?? data['id'] ?? (data['listing'] is Map ? (data['listing'] as Map)['_id'] : null);
    return v?.toString();
  }
  return null;
}

/// Uploads one live photo to a listing; returns the listing's photo links.
Future<List<String>> uploadListingPhoto(String listingId, String path) async {
  final form = FormData.fromMap({'photos': await MultipartFile.fromFile(path, filename: path.split(RegExp(r'[\\/]')).last)});
  final res = await ApiClient.instance.post(AppEndpoints.listingPhotos(listingId), data: form);
  final imgs = res.data is Map ? (res.data as Map)['images'] : null;
  return imgs is List ? [for (final e in imgs) '$e'] : <String>[];
}

/// Small calls the Listings and Edit screens make.
class ListingService {
  const ListingService({this.uploader = uploadListingPhoto});

  final PhotoUploader uploader;

  Future<Json> update(String id, Json body) async {
    try {
      final res = await ApiClient.instance.put(AppEndpoints.listingById(id), data: body);
      return res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
    } catch (e) {
      throw ListingSaveException(_words(e));
    }
  }

  Future<void> delete(String id) async {
    try {
      await ApiClient.instance.delete(AppEndpoints.listingById(id));
    } catch (e) {
      throw ListingSaveException(_words(e));
    }
  }

  /// Takes the new photo as the listing's only photo.
  Future<void> replacePhoto(String id, String path) async {
    try {
      final all = await uploader(id, path);
      if (all.length > 1) {
        await ApiClient.instance.put(AppEndpoints.listingById(id), data: {'images': [all.last]});
      }
    } catch (e) {
      throw ListingSaveException(_words(e));
    }
  }
}

final listingServiceProvider =
    Provider<ListingService>((ref) => ListingService(uploader: ref.read(listingPhotoUploaderProvider)));

/// What the form screens call: `ref.read(listingSaverProvider)(publish: true)`.
typedef ListingSaver = Future<ListingSaved> Function({required bool publish});

final listingSaverProvider = Provider<ListingSaver>((ref) => ({required bool publish}) => saveNewListing(ref, publish: publish));
