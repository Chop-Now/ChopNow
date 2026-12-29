class AppConstants {
  /// Shown on the Profile screen. `test/app_version_test.dart` checks it matches pubspec.yaml.
  static const String appVersion = '1.0.0';

  AppConstants._();

  // API base URL: the production API on our own domain. api.chopnow.app is a CNAME to the Render
  // service (valid certificate; the API, Socket.IO and CORS all answer through it), so the app does
  // not depend on the hosting provider's address and the backend can move without a new release.
  // The pawaPay callback is NOT this URL: it stays on the onrender.com address set in the pawaPay
  // dashboard. Shares the same MongoDB Atlas DB as the web app.
  // To point at a local backend instead (e.g. for testing backend changes),
  // override at run time:
  //   flutter run --dart-define=API_BASE_URL=http://<your-lan-ip>:5001/api/v1   //               --dart-define=SOCKET_URL=http://<your-lan-ip>:5001
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL',
      defaultValue: 'https://api.chopnow.app/api/v1');

  static const String socketUrl = String.fromEnvironment('SOCKET_URL',
      defaultValue: 'https://api.chopnow.app');

  // Token keys for secure storage
  static const String accessTokenKey = 'chopnow_access_token';
  static const String refreshTokenKey = 'chopnow_refresh_token';
  static const String userIdKey = 'chopnow_user_id';
  static const String activeRoleKey = 'chopnow_active_role';

  // Timeouts
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
  /// Anything that waits on the courier: a little longer than the server itself
  /// waits (150 s), so the server's own answer always arrives first.
  static const Duration courierTimeout = Duration(seconds: 160);

  // Pagination
  static const int pageSize = 20;

  // Map defaults (Kigali, Rwanda)
  static const double defaultLat = -1.9441;
  static const double defaultLng = 30.0619;
  static const double defaultSearchRadius = 5.0; // km

  // OTP
  static const int otpResendSeconds = 60;
  static const int otpLength = 6;

  // Upload limits
  static const int maxImageSizeBytes = 5 * 1024 * 1024; // 5MB

  // Currency
  static const String currency = 'RWF';

  // Onboarding
  static const String onboardingCompletedKey = 'chopnow_onboarding_done';
}
