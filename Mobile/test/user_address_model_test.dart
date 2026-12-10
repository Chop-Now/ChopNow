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
}
