import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// What the backend needs to verify an Apple sign-in.
class AppleSignInResult {
  /// The JWT Apple signed. The backend checks its signature, issuer, audience
  /// (our bundle id), expiry and nonce.
  final String identityToken;

  /// The original (un-hashed) nonce. Apple puts its SHA-256 inside the token;
  /// the backend recomputes it, so a stolen token can't be replayed.
  final String rawNonce;

  /// Apple only sends the person's name the very first time they sign in to
  /// the app, so it must be passed on now or it is gone.
  final String? firstName;
  final String? lastName;

  const AppleSignInResult({
    required this.identityToken,
    required this.rawNonce,
    this.firstName,
    this.lastName,
  });
}

/// AppleAuthService — wraps sign_in_with_apple. Apple requires apps that offer
/// another third-party login (we offer Google) to offer Sign in with Apple
/// too, so it is shown on iPhone/iPad wherever the Google button appears.
/// The backend side is `appleLogin` in Backend/controllers/userController.js.
class AppleAuthService {
  /// Sign in with Apple is only offered on iOS in this app.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static const _nonceChars =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';

  /// A cryptographically secure random string for the sign-in nonce.
  static String generateNonce([int length = 32]) {
    final random = Random.secure();
    return List.generate(
      length,
      (_) => _nonceChars[random.nextInt(_nonceChars.length)],
    ).join();
  }

  /// Lower-case hex SHA-256, the form the backend compares against.
  static String sha256Of(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  /// Runs the interactive Apple sign-in sheet. Returns null if the person
  /// cancelled or Apple returned no identity token.
  static Future<AppleSignInResult?> signIn() async {
    final rawNonce = generateNonce();
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256Of(rawNonce),
      );
      final token = credential.identityToken;
      if (token == null || token.isEmpty) return null;
      return AppleSignInResult(
        identityToken: token,
        rawNonce: rawNonce,
        firstName: credential.givenName,
        lastName: credential.familyName,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
}
