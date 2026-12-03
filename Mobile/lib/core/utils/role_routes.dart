import 'app_features.dart';

/// Where a signed-in person lands for each role.
String homePathForRole(String role) {
  switch (role) {
    case 'business_owner':
      return '/business/dashboard';
    case 'rider':
      return AppFeatures.riderApp ? '/rider/dashboard' : '/home';
    default:
      return '/home';
  }
}
