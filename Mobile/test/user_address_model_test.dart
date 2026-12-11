import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/models/user_model.dart';

void main() {
  group('UserAddress', () {
    test('keeps its id when written to JSON and read back', () {
      final a = UserAddress.fromJson({
        '_id': 'a1',
        'label': 'Home',
        'street': 'KN 5 RD',
        'city': 'Kigali',
        'location': {
          'type': 'Point',
          'coordinates': [30.1, -1.9]
        },
      });
      final back = UserAddress.fromJson(a.toJson());
      expect(back.id, 'a1');
      expect(back.coordinates, [30.1, -1.9]);
    });

    test('two addresses stay different after a round trip (role switch)', () {
      UserAddress make(String id) => UserAddress.fromJson(
          {'_id': id, 'label': 'Home', 'street': 'KN 5 RD', 'city': 'Kigali'});
      final list = [make('a1'), make('a2')]
          .map((x) => UserAddress.fromJson(x.toJson()))
          .toList();
      expect(list[0].id, isNot(list[1].id));
    });
  });

  group('AppUser.afterAddressChange', () {
    final me = AppUser.fromJson({
      '_id': 'u1',
      'firstName': 'Homic',
      'lastName': 'Homic',
      'email': 'h@example.com',
      'roles': ['consumer', 'business_owner'],
      'activeRole': 'consumer',
      'addresses': [],
    });

    test('the server answers with only the address list: the person is kept', () {
      final after = AppUser.afterAddressChange(me, {
        'message': 'Address added successfully',
        'addresses': [
          {'_id': 'a1', 'label': 'Home', 'street': 'KG 7 Ave', 'city': 'Kigali'}
        ],
      });
      expect(after.id, 'u1');
      expect(after.fullName, 'Homic Homic');
      expect(after.roles, ['consumer', 'business_owner']);
      expect(after.isBusinessOwner, isTrue);
      expect(after.addresses.single.id, 'a1');
    });

    test('a reply that carries the whole person is used as it is', () {
      final after = AppUser.afterAddressChange(me, {
        'user': {
          '_id': 'u1',
          'firstName': 'New',
          'lastName': 'Name',
          'email': 'h@example.com',
          'roles': ['consumer'],
          'addresses': [],
        }
      });
      expect(after.firstName, 'New');
      expect(after.roles, ['consumer']);
    });

    test('an unexpected reply changes nothing', () {
      expect(identical(AppUser.afterAddressChange(me, 'oops'), me), isTrue);
    });
  });
}
