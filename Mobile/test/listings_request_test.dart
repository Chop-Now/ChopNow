import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/discovery_kit.dart';
import 'helpers/fake_secure_storage.dart';

/// The server only applies its "inside the pickup window right now" filter when
/// the request does NOT name a status. Sending `status=active` made Home list
/// deals whose pickup window ended weeks ago (when location was off).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(FakeSecureStorage.uninstall);

  test('without a location, Home asks for listings without naming a status',
      () async {
    final calls = installFakeApi();
    final container = ProviderContainer(overrides: [
      currentPositionProvider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);

    await container.read(listingsProvider.future);

    final request = calls.singleWhere((c) => c.path == AppEndpoints.listings);
    expect(request.queryParameters.containsKey('status'), isFalse);
  });
}
