import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the person wants to get their order: `pickup` or `delivery`.
///
/// Chosen on the cart screen and carried into checkout, which prices a
/// delivery with the courier for the exact address.
final fulfillmentProvider = StateProvider<String>((ref) => 'pickup');

/// A note for the courier ("blue gate, call on arrival"), typed on the cart
/// screen and sent with the delivery.
final deliveryNotesProvider = StateProvider<String>((ref) => '');
