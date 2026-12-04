import 'package:chopnow/core/utils/address_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the "To be updated" placeholder is never shown as an address', () {
    expect(withoutAddressPlaceholder('Gasabo District, Kigali City, Rwanda, To be updated'),
        'Gasabo District, Kigali City, Rwanda');
    expect(withoutAddressPlaceholder('to be updated'), '');
    expect(withoutAddressPlaceholder('KG 9 Ave, Kigali'), 'KG 9 Ave, Kigali');
  });

  test('shopAddressText joins street and city and drops placeholders', () {
    expect(shopAddressText({'street': 'KG 9 Ave', 'city': 'Kigali'}), 'KG 9 Ave, Kigali');
    expect(shopAddressText({'street': 'To be updated', 'city': 'Kigali'}), 'Kigali');
    expect(shopAddressText({'street': 'To be updated', 'city': 'To be updated'}), isNull);
    expect(shopAddressText('Gasabo, To be updated'), 'Gasabo');
    expect(shopAddressText(null), isNull);
  });

  test('realAddressPart ignores non-strings and blanks', () {
    expect(realAddressPart(3), isNull);
    expect(realAddressPart('  '), isNull);
    expect(realAddressPart(' Remera '), 'Remera');
  });
}
