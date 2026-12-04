import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/discovery_kit.dart';
import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_secure_storage.dart';

/// Home lists what is near the phone; when nothing is near (a visitor from
/// abroad, a quiet corner of town) it must show what is on offer anywhere
/// instead of an empty app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(FakeSecureStorage.uninstall);

  Future<List<dynamic>> load({
    required UserPosition? where,
    required List<Map<String, dynamic>> near,
    required List<Map<String, dynamic>> all,
    required List<String> paths,
  }) async {
    installFakeApi(extra: (o) {
      paths.add(o.path);
      if (o.path == AppEndpoints.nearbyListings) {
        return FakeResponse(200, {'listings': near});
      }
      if (o.path == AppEndpoints.listings) {
        return FakeResponse(200, {'listings': all});
      }
      return null;
    });
    final c = ProviderContainer(overrides: [
      currentPositionProvider.overrideWith((ref) async => where),
    ]);
    addTearDown(c.dispose);
    return c.read(listingsProvider.future);
  }

  final deal = {'_id': 'a', 'title': 'Sourdough'};

  test('something nearby: only the nearby list is asked for', () async {
    final paths = <String>[];
    final got = await load(
        where: const UserPosition(-1.94, 30.06), near: [deal], all: [], paths: paths);
    expect(got, hasLength(1));
    expect(paths, contains(AppEndpoints.nearbyListings));
    expect(paths, isNot(contains(AppEndpoints.listings)));
  });

  test('nothing nearby: falls back to everything on offer', () async {
    final paths = <String>[];
    final got = await load(
        where: const UserPosition(37.42, -122.08), near: [], all: [deal], paths: paths);
    expect(got, hasLength(1));
    expect(paths, containsAll([AppEndpoints.nearbyListings, AppEndpoints.listings]));
  });

  test('no location: the general list, no nearby call', () async {
    final paths = <String>[];
    final got = await load(where: null, near: [], all: [deal], paths: paths);
    expect(got, hasLength(1));
    expect(paths, isNot(contains(AppEndpoints.nearbyListings)));
  });
}
