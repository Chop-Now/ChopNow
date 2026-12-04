import '../utils/address_text.dart';

class Business {
  final String id;
  final String name;
  final String? type;
  final String? description;
  final String? logo;
  final String? coverImage;
  final List<String> photos;
  final String status; // 'active', 'inactive', 'suspended'
  final String
      verificationStatus; // 'unverified', 'pending', 'verified', 'approved', 'rejected', 'info_requested'
  final String? address;
  final String? phone;
  final String? email;
  final double? rating;
  final int? reviewCount;
  final Map<String, dynamic>? owner;
  final double balance;
  final Map<String, dynamic>? stats;
  final Map<String, dynamic>? payoutInfo;

  /// The shop's map point as the server stores it: [longitude, latitude].
  final List<double>? locationCoords;

  /// How many verification documents are on file, and when the application
  /// was sent in.
  final int documentCount;
  final DateTime? submittedAt;

  /// What the reviewer said: why it was not approved, what is still needed, or
  /// a welcome note on approval.
  final String? rejectionReason;
  final String? infoRequestMessage;
  final String? approvalMessage;

  /// Opening hours, one entry per weekday the shop has set.
  final List<DayHours> hours;

  /// The shop's "pause orders" switch: false while the owner has paused new orders.
  final bool acceptingOrders;

  const Business({
    required this.id,
    required this.name,
    this.type,
    this.description,
    this.logo,
    this.coverImage,
    required this.photos,
    required this.status,
    required this.verificationStatus,
    this.address,
    this.phone,
    this.email,
    this.rating,
    this.reviewCount,
    this.owner,
    this.balance = 0.0,
    this.stats,
    this.payoutInfo,
    this.locationCoords,
    this.documentCount = 0,
    this.submittedAt,
    this.rejectionReason,
    this.infoRequestMessage,
    this.approvalMessage,
    this.hours = const [],
    this.acceptingOrders = true,
  });

  bool get isPending => verificationStatus == 'pending';
  bool get isApproved =>
      status == 'active' &&
      (verificationStatus == 'verified' || verificationStatus == 'approved');
  bool get isRejected => verificationStatus == 'rejected';
  bool get isSuspended => status == 'suspended';
  bool get isUnverified => verificationStatus == 'unverified';

  factory Business.fromJson(Map<String, dynamic> json) {
    final verification =
        json['verification'] is Map ? json['verification'] as Map : const {};
    String? text(dynamic v) {
      final t = v?.toString().trim();
      return (t == null || t.isEmpty) ? null : t;
    }

    List<double>? coords;
    final rawCoords =
        json['location'] is Map ? json['location']['coordinates'] : null;
    if (rawCoords is List &&
        rawCoords.length >= 2 &&
        rawCoords[0] is num &&
        rawCoords[1] is num) {
      coords = [
        (rawCoords[0] as num).toDouble(),
        (rawCoords[1] as num).toDouble()
      ];
    }

    // Address can be a string or a structured object (e.g. { street, city, text })
    String? addressStr;
    if (json['address'] != null) {
      if (json['address'] is Map) {
        addressStr = withoutAddressPlaceholder(
            '${json['address']['text'] ?? json['address']['street'] ?? ''}');
      } else {
        addressStr = withoutAddressPlaceholder(json['address'].toString());
      }
    }

    return Business(
      id: json['_id'] ?? json['id'] ?? '',
      name: json['name'] ?? json['businessName'] ?? '',
      type: json['type'],
      description: json['description'],
      logo: json['logo'],
      coverImage: json['coverImage'],
      photos:
          (json['photos'] as List?)?.map((p) => p.toString()).toList() ?? [],
      status: json['status'] ?? 'active',
      verificationStatus: json['verification'] is Map
          ? (json['verification']['status'] ?? 'unverified')
          : (json['verificationStatus'] ?? 'unverified'),
      address: addressStr,
      phone: json['phone'] ?? json['contact']?['phone'],
      email: json['email'] ?? json['contact']?['email'],
      rating: json['rating'] is Map
          ? (json['rating']['average'] as num?)?.toDouble()
          : (json['rating'] is num
              ? (json['rating'] as num).toDouble()
              : (json['stats']?['averageRating'] as num?)?.toDouble()),
      reviewCount: json['rating'] is Map
          ? (json['rating']['count'] as num?)?.toInt()
          : (json['reviewCount'] is num
              ? (json['reviewCount'] as num).toInt()
              : (json['stats']?['reviewCount'] as num?)?.toInt()),
      owner: json['owner'] is Map
          ? Map<String, dynamic>.from(json['owner'] as Map)
          : (json['owner'] is String ? {'_id': json['owner']} : null),
      balance: (json['stats']?['balance'] as num?)?.toDouble() ?? 0.0,
      stats: json['stats'] is Map
          ? Map<String, dynamic>.from(json['stats'] as Map)
          : null,
      payoutInfo: json['payoutInfo'] is Map
          ? Map<String, dynamic>.from(json['payoutInfo'] as Map)
          : null,
      locationCoords: coords,
      documentCount: verification['documents'] is List
          ? (verification['documents'] as List).length
          : 0,
      submittedAt: DateTime.tryParse('${verification['submittedAt']}'),
      rejectionReason: text(verification['rejectionReason']),
      infoRequestMessage: text(verification['infoRequestMessage']),
      approvalMessage: text(verification['approvalMessage']),
      hours: json['businessHours'] is List
          ? [
              for (final h in json['businessHours'] as List)
                if (h is Map) DayHours.fromJson(Map<String, dynamic>.from(h)),
            ]
          : const [],
      // only an explicit false pauses; an older server sends nothing
      acceptingOrders: json['acceptingOrders'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        if (type != null) 'type': type,
        if (description != null) 'description': description,
        if (address != null) 'address': address,
        if (phone != null) 'phone': phone,
        if (email != null) 'email': email,
        if (payoutInfo != null) 'payoutInfo': payoutInfo,
      };
}

/// One weekday's opening hours: "Monday 08:00 to 20:00", or closed.
class DayHours {
  const DayHours({required this.day, this.from, this.to, this.closed = false});

  /// English day name, as the server stores it ("Monday").
  final String day;

  /// "HH:mm" or null when not set.
  final String? from;
  final String? to;
  final bool closed;

  factory DayHours.fromJson(Map<String, dynamic> j) {
    String? t(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return DayHours(
      day: '${j['day']}',
      from: t(j['from']),
      to: t(j['to']),
      closed: j['closed'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'day': day,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        'closed': closed,
      };
}
