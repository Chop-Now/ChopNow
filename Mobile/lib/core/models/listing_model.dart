class Listing {
  final String id;
  final String title;
  final String description;
  final double price;
  final double offerPrice;
  final int quantity;
  final List<String> photos;
  final String? category;
  final String? status;
  final DateTime? expiresAt;
  final DateTime? availableFrom;
  final DateTime? availableUntil;
  final Map<String, dynamic>? business;
  final double? distance;
  final double? rating;
  final int? reviewCount;
  final List<String>? allergens;
  final int? co2Saved;
  final int? calories;
  final double? protein;
  final double? carbs;
  final double? fats;

  /// Dietary tags the shop vouches for: vegetarian, vegan, halal, gluten-free.
  final List<String> dietary;

  /// What is in it, as the shop wrote it.
  final String? ingredients;

  /// The most one person may buy across their orders; null = no limit.
  final int? limitPerCustomer;

  /// 'pickup' or 'delivery': whether the shop offers delivery for this deal.
  final String? fulfillment;

  const Listing({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.offerPrice,
    required this.quantity,
    required this.photos,
    this.category,
    this.status,
    this.expiresAt,
    this.availableFrom,
    this.availableUntil,
    this.business,
    this.distance,
    this.rating,
    this.reviewCount,
    this.allergens,
    this.co2Saved,
    this.calories,
    this.protein,
    this.carbs,
    this.fats,
    this.dietary = const [],
    this.ingredients,
    this.limitPerCustomer,
    this.fulfillment,
  });

  factory Listing.fromJson(Map<String, dynamic> json) {
    // 1. Parse pricing info (support nested "pricing" map or flat fields)
    double parsedPrice = 0;
    double parsedOfferPrice = 0;
    final rawPricing = json['pricing'];
    if (rawPricing is Map) {
      parsedPrice = (rawPricing['originalPrice'] as num?)?.toDouble() ??
          (rawPricing['price'] as num?)?.toDouble() ??
          0;
      parsedOfferPrice =
          (rawPricing['price'] as num?)?.toDouble() ?? parsedPrice;
    } else {
      parsedPrice = (json['price'] as num?)?.toDouble() ?? 0;
      parsedOfferPrice =
          (json['offerPrice'] as num?)?.toDouble() ?? parsedPrice;
    }

    // 2. Parse inventory quantity (support nested "inventory" map or flat fields)
    int parsedQuantity = 0;
    final rawInventory = json['inventory'];
    if (rawInventory is Map) {
      parsedQuantity = (rawInventory['quantity'] as num?)?.toInt() ?? 0;
    } else {
      parsedQuantity = (json['quantity'] as num?)?.toInt() ?? 0;
    }

    // 3. Parse photos / images (support lists in "photos", "images", "image" or single String)
    List<String> parsedPhotos = [];
    final rawPhotos = json['photos'];
    final rawImages = json['images'];
    final rawImage = json['image'];
    if (rawPhotos is List) {
      parsedPhotos = rawPhotos.map((e) => e.toString()).toList();
    } else if (rawImages is List) {
      parsedPhotos = rawImages.map((e) => e.toString()).toList();
    } else if (rawImage is List) {
      parsedPhotos = rawImage.map((e) => e.toString()).toList();
    } else if (rawImage is String) {
      parsedPhotos = [rawImage.toString()];
    }

    // 4. Parse availableUntil / timeWindow
    final parsedAvailableUntil = json['availableUntil'] != null
        ? DateTime.tryParse(json['availableUntil'].toString())
        : (json['timeWindow'] is Map &&
                (json['timeWindow'] as Map)['availableUntil'] != null
            ? DateTime.tryParse(
                (json['timeWindow'] as Map)['availableUntil'].toString())
            : null);

    final parsedAvailableFrom = json['availableFrom'] != null
        ? DateTime.tryParse(json['availableFrom'].toString())
        : (json['timeWindow'] is Map &&
                (json['timeWindow'] as Map)['availableFrom'] != null
            ? DateTime.tryParse(
                (json['timeWindow'] as Map)['availableFrom'].toString())
            : null);

    // 5. Parse business info safely
    Map<String, dynamic>? businessMap;
    final rawBusiness = json['business'];
    if (rawBusiness is Map) {
      businessMap = Map<String, dynamic>.from(rawBusiness);
    } else if (rawBusiness is String) {
      businessMap = {'_id': rawBusiness, 'name': ''};
    }

    // 6. Parse allergens (support allergens list or nested in nutritionalInfo)
    List<String>? allergensList;
    final rawAllergens = json['allergens'];
    final rawNutritional = json['nutritionalInfo'];
    if (rawAllergens is List) {
      allergensList = rawAllergens.map((e) => e.toString()).toList();
    } else if (rawNutritional is Map && rawNutritional['allergens'] is List) {
      allergensList = (rawNutritional['allergens'] as List)
          .map((e) => e.toString())
          .toList();
    }

    // 7. Parse co2Saved (from flat or nested stats/nutritionalInfo if present)
    int? parsedCo2;
    if (json['co2Saved'] is num) {
      parsedCo2 = (json['co2Saved'] as num).toInt();
    } else if (rawNutritional is Map && rawNutritional['co2Saved'] is num) {
      parsedCo2 = (rawNutritional['co2Saved'] as num).toInt();
    }

    // 8. Parse macros
    int? parsedCalories;
    double? parsedProtein;
    double? parsedCarbs;
    double? parsedFats;
    if (rawNutritional is Map) {
      parsedCalories = (rawNutritional['calories'] as num?)?.toInt();
      parsedProtein = (rawNutritional['protein'] as num?)?.toDouble();
      parsedCarbs = (rawNutritional['carbs'] as num?)?.toDouble();
      parsedFats = (rawNutritional['fats'] as num?)?.toDouble();
    }

    // 9. Dietary tags, ingredients, per-customer limit, delivery
    final rawDietary = json['dietary'];
    final dietaryList = rawDietary is List
        ? rawDietary.map((e) => e.toString()).toList()
        : <String>[];
    final rawIngredients = json['ingredients']?.toString().trim();
    final rawLimit = json['limitPerCustomer'];

    return Listing(
      id: json['_id'] ?? json['id'] ?? '',
      title: json['title'] ?? json['name'] ?? '',
      description: json['description'] ?? '',
      price: parsedPrice,
      offerPrice: parsedOfferPrice,
      quantity: parsedQuantity,
      photos: parsedPhotos,
      category: json['category']?.toString(),
      status: json['status']?.toString(),
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : parsedAvailableUntil,
      availableFrom: parsedAvailableFrom,
      availableUntil: parsedAvailableUntil,
      business: businessMap,
      distance: (json['distance'] as num?)?.toDouble(),
      rating: (json['rating'] as num?)?.toDouble(),
      reviewCount: (json['reviewCount'] as num?)?.toInt(),
      allergens: allergensList,
      co2Saved: parsedCo2,
      calories: parsedCalories,
      protein: parsedProtein,
      carbs: parsedCarbs,
      fats: parsedFats,
      dietary: dietaryList,
      ingredients:
          rawIngredients == null || rawIngredients.isEmpty ? null : rawIngredients,
      limitPerCustomer:
          rawLimit is num && rawLimit >= 1 ? rawLimit.toInt() : null,
      fulfillment: json['fulfillment']?.toString(),
    );
  }

  /// Flat shape matching the non-nested branches `fromJson` already parses -
  /// used for local persistence (M22), not sent to the backend.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'price': price,
        'offerPrice': offerPrice,
        'quantity': quantity,
        'photos': photos,
        'category': category,
        'status': status,
        'expiresAt': expiresAt?.toIso8601String(),
        'availableFrom': availableFrom?.toIso8601String(),
        'availableUntil': availableUntil?.toIso8601String(),
        'business': business,
        'distance': distance,
        'rating': rating,
        'reviewCount': reviewCount,
        'allergens': allergens,
        'co2Saved': co2Saved,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fats': fats,
        'dietary': dietary,
        'ingredients': ingredients,
        'limitPerCustomer': limitPerCustomer,
        'fulfillment': fulfillment,
      };

  int get discountPercent {
    if (price <= 0) return 0;
    return ((price - offerPrice) / price * 100).round();
  }

  /// The shop offers delivery for this deal (every deal can be collected).
  bool get offersDelivery => fulfillment == 'delivery';

  /// Vegetarian, or vegan (which is vegetarian too).
  bool get isVegetarian =>
      dietary.contains('vegetarian') || dietary.contains('vegan');

  /// The most this person can put in a cart: the stock, or the limit if lower.
  int get maxPerCart {
    final limit = limitPerCustomer;
    return limit == null || limit > quantity ? quantity : limit;
  }

  bool get isLowStock => quantity > 0 && quantity <= 3;
  bool get isSoldOut => quantity <= 0 || status == 'sold_out';

  String get businessName =>
      business?['name'] ?? business?['businessName'] ?? '';
  String get businessId => business?['_id'] ?? business?['id'] ?? '';

  /// The shop switched off new orders (an older server sends nothing: orders are taken).
  bool get shopPaused => business?['acceptingOrders'] == false;
  String? get firstPhoto => photos.isNotEmpty ? photos.first : null;
}
