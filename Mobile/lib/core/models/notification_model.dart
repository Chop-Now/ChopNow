import 'package:flutter/material.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final DateTime? createdAt;
  final Map<String, dynamic>? metadata;

  /// What the notification is about, when the server links it to something.
  /// `GET /notifications` fills these (order number and status only);
  /// `GET /notifications/:id` fills the full order.
  final String? orderId;
  final String? orderNumber;
  final String? listingId;
  final String? businessId;
  final String? businessName;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    this.createdAt,
    this.metadata,
    this.orderId,
    this.orderNumber,
    this.listingId,
    this.businessId,
    this.businessName,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    // A related record is either a bare id or a populated object.
    String? idOf(dynamic v) {
      if (v is Map) return (v['_id'] ?? v['id'])?.toString();
      final s = v?.toString();
      return (s == null || s.isEmpty) ? null : s;
    }

    final order = json['relatedOrder'];
    final business = json['relatedBusiness'];
    return AppNotification(
      id: json['_id'] ?? json['id'] ?? '',
      title: json['title'] ?? '',
      body: json['body'] ?? json['message'] ?? '',
      type: json['type'] ?? 'general',
      isRead: json['isRead'] == true || json['read'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : null,
      orderId: idOf(order),
      orderNumber: order is Map ? order['orderNumber']?.toString() : null,
      listingId: idOf(json['relatedListing']),
      businessId: idOf(business),
      businessName: business is Map ? business['name']?.toString() : null,
    );
  }

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        title: title,
        body: body,
        type: type,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
        metadata: metadata,
        orderId: orderId,
        orderNumber: orderNumber,
        listingId: listingId,
        businessId: businessId,
        businessName: businessName,
      );

  /// An icon for each kind of notification the server sends
  /// (Backend/models/Notification.js). The last few are older names kept so
  /// existing notifications still look right.
  IconData get iconData => switch (type) {
        'order_confirmed' => Icons.verified_rounded,
        'order_ready' => Icons.stars_rounded,
        'order_out_for_delivery' || 'delivery_assigned' => Icons.delivery_dining_rounded,
        'order_completed' => Icons.check_circle_rounded,
        'order_cancelled' => Icons.cancel_rounded,
        'new_order' => Icons.shopping_bag_outlined,
        'order_status_changed' || 'order_reminder' => Icons.inventory_2_outlined,
        'payment_success' || 'payout_update' || 'refund_completed' => Icons.payments_rounded,
        'refund_failed' => Icons.error_outline_rounded,
        'dispute_opened' || 'dispute_resolved' => Icons.flag_outlined,
        'new_review' || 'review_response' => Icons.star_rounded,
        'new_listing_nearby' ||
        'favorite_business_new_listing' ||
        'promotion' =>
          Icons.local_offer_rounded,
        'order_placed' => Icons.shopping_bag_outlined,
        'payment' => Icons.payments_rounded,
        'business' => Icons.storefront_rounded,
        'impact' => Icons.eco_rounded,
        _ => Icons.notifications_rounded,
      };
}
