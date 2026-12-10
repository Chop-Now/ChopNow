import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// GoogleAuthService — wraps google_sign_in to obtain an ID token, mirroring
/// the web app's GoogleLogin flow (Frontend/src/Pages/Login.jsx). The backend
/// (Backend/controllers/userController.js googleLogin) verifies this token's
/// signature, issuer, expiry and audience (H5 fix) - it must be an ID token,
/// never a bare access token.
///
/// [serverClientId] is the project's OAuth "Web" client id (client_type 3 in
/// Mobile/android/app/google-services.json) - the same audience the backend
/// checks the token against. It's a public identifier, not a secret.
class GoogleAuthService {
  static const _serverClientId =
      '369024297315-bopdf7jqbtgcfa6r9visauts8ao07i81.apps.googleusercontent.com';

  /// The iOS OAuth client id (same value as CLIENT_ID in GoogleService-Info.plist
  /// and `ios.iosClientId` in firebase_options.dart). Passed in code so iOS
  /// sign-in does not depend on that plist being bundled into the app.
  static const _iosClientId =
      '369024297315-vbs41mq0fj07ej14oqm39u6lr7p12f1p.apps.googleusercontent.com';

  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: Platform.isIOS ? _iosClientId : null,
    serverClientId: _serverClientId,
  );

  /// Runs the interactive Google sign-in flow and returns the ID token to
  /// send to the backend, or null if the user cancelled or no ID token came
  /// back (e.g. Play Services unavailable).
  static Future<String?> signIn() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) return null;
      final auth = await account.authentication;
      final token = auth.idToken;
      if (token == null || token.isEmpty) {
        throw const GoogleSignInProblem(
            'Google did not return a sign-in token. Please try again.');
      }
      return token;
    } on PlatformException catch (e) {
      // Only the error code is logged (never the account or token).
      if (kDebugMode) debugPrint('Google sign-in failed: ${e.code}');
      throw GoogleSignInProblem(friendlyMessage(e.code, e.message));
    }
  }

  /// Plain words for the codes the Google plugin reports.
  @visibleForTesting
  static String friendlyMessage(String code, [String? detail]) {
    final d = detail ?? '';
    if (code == GoogleSignIn.kNetworkError || d.contains('NETWORK_ERROR')) {
      return 'No connection. Check your internet and try again.';
    }
    if (code == GoogleSignIn.kSignInCanceledError) {
      return 'Google sign-in was cancelled.';
    }
    if (d.contains('ApiException: 10') || d.contains('DEVELOPER_ERROR')) {
      return 'Google sign-in is not available in this version of the app. Please use your email and password, or update the app.';
    }
    if (d.contains('ApiException: 7')) {
      return 'No connection. Check your internet and try again.';
    }
    // Add the short Google error number (never anything about the account) so a
    // failure on a real phone can be told apart from another one.
    final n = RegExp(r'ApiException: (-?\d+)').firstMatch(d)?.group(1);
    final suffix = n == null ? (code.isEmpty ? '' : ' (error $code)') : ' (error $n)';
    return 'Google sign-in failed$suffix. Please try again, or use your email and password.';
  }

  static Future<void> signOut() => _googleSignIn.signOut();
}

/// A Google sign-in failure with a message that is safe to show.
class GoogleSignInProblem implements Exception {
  const GoogleSignInProblem(this.message);
  final String message;
  @override
  String toString() => message;
}
