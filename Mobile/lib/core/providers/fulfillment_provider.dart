import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_model.dart';
import 'cart_provider.dart';

/// How the person wants to get their order: `pickup` or `delivery`.
///
/// Chosen on the cart screen and carried into checkout, which prices a
/// delivery with the courier for the exact address.
final fulfillmentProvider = StateProvider<String>((ref) => 'pickup');

/// A note for the courier ("blue gate, call on arrival"), typed on the cart
/// screen and sent with the delivery.
final deliveryNotesProvider = StateProvider<String>((ref) => '');

/// The names of the shops in the cart that only do pickup. Delivery is possible
/// only when this is empty, so nobody fills in the delivery details just to be
/// told at the end that a shop does not deliver.
final pickupOnlyShopsProvider = Provider<List<String>>((ref) {
  final names = <String>[];
  for (final i in ref.watch(cartProvider)) {
    if (i.listing.offersDelivery) continue;
    final name =
        i.listing.businessName.isEmpty ? 'a shop' : i.listing.businessName;
    if (!names.contains(name)) names.add(name);
  }
  return names;
});

/// What the cart and checkout actually use: the person's choice, but always
/// `pickup` while any shop in the cart is pickup only.
final effectiveFulfillmentProvider = Provider<String>((ref) =>
    ref.watch(pickupOnlyShopsProvider).isNotEmpty
        ? 'pickup'
        : ref.watch(fulfillmentProvider));

/// The saved address picked for THIS order (the default stays the default).
/// Null means "use the default".
final selectedAddressIdProvider = StateProvider<String?>((ref) => null);

/// The address to deliver to: the one picked for this order if it still
/// exists, otherwise the default, otherwise the first saved one.
UserAddress? resolveDeliveryAddress(List<UserAddress> list, String? pickedId) {
  if (list.isEmpty) return null;
  if (pickedId != null) {
    for (final a in list) {
      if (a.id == pickedId) return a;
    }
  }
  return list.firstWhere((a) => a.isDefault, orElse: () => list.first);
}
