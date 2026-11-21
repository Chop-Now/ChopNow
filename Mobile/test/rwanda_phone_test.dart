import 'package:chopnow/core/utils/rwanda_phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeRwandaMobile matches the server (Backend/utils/phone.js)', () {
    // Expected values were produced by running the server's own function on
    // each input, so a drift between the app and the server fails here.
    const table = <(String, String?)>[
      ("0788123456", "250788123456"),
      ("+250 788 123 456", "250788123456"),
      ("250788123456", "250788123456"),
      ("0788-123-456", "250788123456"),
      ("(0788) 123.456", "250788123456"),
      ("0788 123 456", "250788123456"),
      ("788123456", "250788123456"),
      ("+250788123456", "250788123456"),
      ("0738123456", "250738123456"),
      ("0728123456", "250728123456"),
      ("0798123456", "250798123456"),
      ("0788 123 45", null),
      ("07881234567", null),
      ("12345", null),
      ("abc", null),
      ("", null),
      ("  ", null),
      ("0688123456", null),
      ("+254788123456", null),
      ("+250 7881 2345", null),
      ("2507881234", null),
      ("+2507881234567", null),
      ("00250788123456", null),
      ("0 788 123 456", "250788123456"),
      ("07-88-12-34-56", "250788123456"),
      ("+25 0788123456", "250788123456"),
      ("0788123456 ", "250788123456"),
      ("+0788123456", "250788123456"),
      ("25078812345a", null),
    ];

    for (final (input, expected) in table) {
      test('"$input" -> ${expected ?? 'not a valid number'}', () {
        expect(normalizeRwandaMobile(input), expected);
      });
    }

    test('null is not a number', () {
      expect(normalizeRwandaMobile(null), isNull);
      expect(isRwandaMobile(null), isFalse);
    });
  });

  test('toInternationalRwandaMobile gives the +250 form the server stores', () {
    expect(toInternationalRwandaMobile('0788 123 456'), '+250788123456');
    expect(toInternationalRwandaMobile('nope'), isNull);
  });

  test('formatRwandaMobile is readable, and leaves bad input as typed', () {
    expect(formatRwandaMobile('0788123456'), '+250 788 123 456');
    expect(formatRwandaMobile('hello'), 'hello');
    expect(formatRwandaMobile(null), '');
  });
}
