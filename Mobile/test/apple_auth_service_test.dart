import 'package:chopnow/core/services/apple_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppleAuthService nonce helpers', () {
    test('sha256Of matches the standard SHA-256 test vector (the backend compares this form)', () {
      expect(
        AppleAuthService.sha256Of('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('sha256Of is lower-case hex of the right length', () {
      final hash = AppleAuthService.sha256Of('some-nonce');
      expect(hash, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('generateNonce returns the requested length from the allowed characters', () {
      final nonce = AppleAuthService.generateNonce(48);
      expect(nonce.length, 48);
      expect(nonce, matches(RegExp(r'^[0-9A-Za-z\-._]+$')));
    });

    test('generateNonce defaults to 32 characters and never repeats', () {
      final seen = <String>{};
      for (var i = 0; i < 200; i++) {
        final nonce = AppleAuthService.generateNonce();
        expect(nonce.length, 32);
        expect(seen.add(nonce), isTrue, reason: 'nonce repeated');
      }
    });

    test('Sign in with Apple is not offered off iOS (the tests run on a desktop host)', () {
      expect(AppleAuthService.isSupported, isFalse);
    });
  });
}
