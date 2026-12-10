import 'package:chopnow/core/router/router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isPublicShopPage', () {
    test('a shop page is open to everyone', () {
      expect(isPublicShopPage('/business/6a34fac4457cd7e8dac4f27b/profile'),
          isTrue);
      expect(isPublicShopPage('/business/b1/profile/'), isTrue);
    });

    test("the owner's own screens are not public", () {
      expect(isPublicShopPage('/business/profile'), isFalse);
      expect(isPublicShopPage('/business/orders'), isFalse);
      expect(isPublicShopPage('/business/orders/o1'), isFalse);
      expect(isPublicShopPage('/business/dashboard'), isFalse);
      expect(isPublicShopPage('/business/b1/profile/edit'), isFalse);
      expect(isPublicShopPage('/business//profile'), isFalse);
    });
  });

  group('isGuestBrowsable', () {
    test('a guest can browse, read help and answer the location question', () {
      for (final p in [
        '/home',
        '/browse',
        '/search',
        '/listings/l1',
        '/location/allow',
        '/location/off',
        '/help',
        '/legal/privacy',
        '/sell',
      ]) {
        expect(isGuestBrowsable(p), isTrue, reason: p);
      }
    });

    test('account pages still need a login', () {
      for (final p in ['/cart', '/checkout', '/orders', '/profile', '/profile/addresses']) {
        expect(isGuestBrowsable(p), isFalse, reason: p);
      }
    });
  });
}
