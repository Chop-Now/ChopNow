import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Every public web page the app links to, in one place.
///
/// These addresses must match real routes on the website (Frontend/src/App.jsx):
/// the App Store and Google Play reviewers open the privacy policy link, and a
/// 404 there is a rejection. `test/app_links_test.dart` checks they stay in
/// step with the website's route list.
class AppLinks {
  AppLinks._();

  static const String website = 'https://www.chopnow.app';
  static const String privacyPolicy = '$website/privacy-policy';
  static const String termsOfService = '$website/terms-of-service';
  static const String faq = '$website/faq';
  static const String contact = '$website/contact-us';
  static const String deleteAccount = '$website/delete-account';

  /// Where "Update ChopNow" sends the person. Android has a real Play Store page; until
  /// the App Store listing exists (it needs its numeric id) iOS opens the website.
  static String get storePage => defaultTargetPlatform == TargetPlatform.android
      ? 'https://play.google.com/store/apps/details?id=com.chopnow.chopnow'
      : website;

  /// Opens [url] in the person's browser (or the mail / phone / SMS / maps app).
  ///
  /// Returns whether something opened. It launches directly instead of asking
  /// `canLaunchUrl` first: on Android 11+ that check says "no" for every scheme
  /// not listed in the manifest `<queries>`, which made Call / Email / Directions
  /// do nothing. A phone with no app for the link (a tablet with no dialler) gives
  /// false rather than an exception.
  static Future<bool> open(String url) async {
    try {
      return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
