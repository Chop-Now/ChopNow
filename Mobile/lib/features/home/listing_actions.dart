import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/listing_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/favorites_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_guest_sheet.dart';

/// The ids of the listings the signed-in person has saved.
final favouriteIdsProvider = Provider<Set<String>>((ref) {
  final list = ref.watch(favoritesProvider).valueOrNull ?? const [];
  final ids = <String>{};
  for (final f in list) {
    final fav = f is Map ? f : const {};
    final id = fav['listing'] is Map
        ? fav['listing']['_id']
        : (fav['listingId'] ?? fav['_id']);
    if (id is String && id.isNotEmpty) ids.add(id);
  }
  return ids;
});

bool _signedIn(WidgetRef ref) => ref.read(authProvider) is AuthAuthenticated;

/// Puts [listing] in the cart. A signed-out visitor is asked to log in first.
void addListingToCart(BuildContext context, WidgetRef ref, Listing listing) {
  if (!_signedIn(ref)) {
    showGuestPrompt(context);
    return;
  }
  if (listing.isSoldOut) return;
  HapticFeedback.lightImpact();
  final before = ref.read(cartProvider.notifier).quantityOf(listing.id);
  ref.read(cartProvider.notifier).addItem(listing);
  final after = ref.read(cartProvider.notifier).quantityOf(listing.id);

  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: CnColors.forest,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      duration: const Duration(seconds: 3),
      content: Text(
        after == before
            ? 'That is all that is left of ${listing.title}.'
            : 'Added to your cart',
        style: CnText.labelLg.copyWith(color: CnColors.cream),
      ),
      action: SnackBarAction(
        label: 'View cart',
        textColor: CnColors.secondaryContainer,
        onPressed: () => context.push('/cart'),
      ),
    ),
  );
}

/// Saves or un-saves [listing]. A signed-out visitor is asked to log in first.
Future<void> toggleListingFavourite(
  BuildContext context,
  WidgetRef ref,
  Listing listing,
) async {
  if (!_signedIn(ref)) {
    await showGuestPrompt(context, title: 'Log in to save favourites');
    return;
  }
  HapticFeedback.selectionClick();
  try {
    await ref.read(favoritesProvider.notifier).toggle(listing.id);
  } catch (e) {
    if (kDebugMode) debugPrint('Favourite toggle failed');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not update favourites. Try again.')),
    );
  }
}
