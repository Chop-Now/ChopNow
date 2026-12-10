import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/services/google_auth_service.dart';

void main() {
  group('Google sign-in messages', () {
    test('a developer error says the app version cannot use Google sign-in', () {
      expect(
        GoogleAuthService.friendlyMessage('sign_in_failed',
            'com.google.android.gms.common.api.ApiException: 10: '),
        contains('not available in this version'),
      );
    });

    test('an unknown failure carries Google\'s error number', () {
      expect(
        GoogleAuthService.friendlyMessage('sign_in_failed',
            'com.google.android.gms.common.api.ApiException: 12500: '),
        'Google sign-in failed (error 12500). Please try again, or use your email and password.',
      );
    });

    test('without a number it falls back to the plugin code', () {
      expect(
        GoogleAuthService.friendlyMessage('sign_in_failed', ''),
        contains('(error sign_in_failed)'),
      );
    });

    test('network trouble is explained as a connection problem', () {
      expect(GoogleAuthService.friendlyMessage('network_error'),
          contains('No connection'));
    });
  });
}
