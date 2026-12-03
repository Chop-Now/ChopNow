import 'package:chopnow/core/router/router.dart';
import 'package:chopnow/core/utils/app_features.dart';
import 'package:chopnow/core/utils/role_routes.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_firebase.dart';
import 'helpers/fake_secure_storage.dart';

/// The rider app is not part of this build (deliveries use the outside
/// courier), so rider pages are closed and rider accounts land on the
/// customer home. With the switch on, everything works as before.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    installFakeFirebase();
    FakeSecureStorage.install();
    AppFeatures.setRiderApp(false);
  });
  tearDown(() {
    AppFeatures.setRiderApp(false);
    FakeSecureStorage.uninstall();
  });

  test('the rider app is off by default', () {
    expect(AppFeatures.riderApp, isFalse);
  });

  test('a rider role lands on the customer home, unless the switch is on', () {
    expect(homePathForRole('rider'), '/home');
    expect(homePathForRole('business_owner'), '/business/dashboard');
    expect(homePathForRole('consumer'), '/home');
    AppFeatures.setRiderApp(true);
    expect(homePathForRole('rider'), '/rider/dashboard');
  });

  test('rider pages and the rider sign-up are closed in this build', () {
    for (final path in ['/rider/dashboard', '/rider/deliveries', '/rider/earnings', '/rider/requests/d1', '/rider/deliveries/d1', '/become-rider']) {
      expect(riderGate(path), '/home', reason: path);
    }
  });

  test('other pages are not touched by the rider gate', () {
    for (final path in ['/home', '/orders', '/riders-note', '/business/dashboard', '/profile', '/help']) {
      expect(riderGate(path), isNull, reason: path);
    }
  });

  test('with the switch on, rider pages are open', () {
    AppFeatures.setRiderApp(true);
    expect(riderGate('/rider/dashboard'), isNull);
    expect(riderGate('/become-rider'), isNull);
  });
}
