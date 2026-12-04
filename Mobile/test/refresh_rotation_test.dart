import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/core/services/biometric_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_firebase.dart';
import 'helpers/fake_secure_storage.dart';

/// The server hands back a NEW refresh token on every refresh and refuses the old one a few
/// seconds later, so the app must keep the new one - and spend it only once at a time.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHandler handler;

  setUp(() async {
    installFakeFirebase();
    FakeSecureStorage.install();
    ApiClient.instance.httpClientAdapter =
        FakeHttpClientAdapter((options) => handler(options));
    handler = (o) => throw StateError('Unstubbed ${o.method} ${o.path}');
    await AuthService.saveAccessToken('old-access');
    await AuthService.saveRefreshToken('refresh-1');
  });
  tearDown(FakeSecureStorage.uninstall);

  test('a refresh saves the new refresh token and the new access token',
      () async {
    final seenRefresh = <String>[];
    handler = (o) {
      if (o.path.endsWith('/users/refresh-token')) {
        seenRefresh.add((o.data as Map)['refreshToken'] as String);
        return const FakeResponse(
            200, {'token': 'new-access', 'refreshToken': 'refresh-2'});
      }
      return o.headers['Authorization'] == 'Bearer new-access'
          ? const FakeResponse(200, {'ok': true})
          : const FakeResponse(401, {'message': 'expired'});
    };

    final res = await ApiClient.instance.get('/something');
    expect(res.statusCode, 200);
    expect(seenRefresh, ['refresh-1']);
    expect(await AuthService.getAccessToken(), 'new-access');
    expect(await AuthService.getRefreshToken(), 'refresh-2');
  });

  test('the Face ID copy is kept current when biometric sign-in is on',
      () async {
    await BiometricService.setEnabled(true);
    await BiometricService.saveRefreshToken('refresh-1');
    handler = (o) {
      if (o.path.endsWith('/users/refresh-token')) {
        return const FakeResponse(
            200, {'token': 'new-access', 'refreshToken': 'refresh-2'});
      }
      return o.headers['Authorization'] == 'Bearer new-access'
          ? const FakeResponse(200, {'ok': true})
          : const FakeResponse(401, {});
    };
    await ApiClient.instance.get('/something');
    expect(await BiometricService.getRefreshToken(), 'refresh-2');
  });

  test('biometric copy is not created when biometric sign-in is off', () async {
    handler = (o) {
      if (o.path.endsWith('/users/refresh-token')) {
        return const FakeResponse(
            200, {'token': 'new-access', 'refreshToken': 'refresh-2'});
      }
      return o.headers['Authorization'] == 'Bearer new-access'
          ? const FakeResponse(200, {'ok': true})
          : const FakeResponse(401, {});
    };
    await ApiClient.instance.get('/something');
    expect(await BiometricService.getRefreshToken(), isNull);
  });

  test('several requests failing at once spend the refresh token only once',
      () async {
    var refreshCalls = 0;
    handler = (o) async {
      if (o.path.endsWith('/users/refresh-token')) {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        if ((o.data as Map)['refreshToken'] != 'refresh-1') {
          // a spent token: the server would revoke the whole login
          return const FakeResponse(401, {'message': 'reuse'});
        }
        return const FakeResponse(
            200, {'token': 'new-access', 'refreshToken': 'refresh-2'});
      }
      return o.headers['Authorization'] == 'Bearer new-access'
          ? const FakeResponse(200, {'ok': true})
          : const FakeResponse(401, {});
    };

    final results = await Future.wait([
      ApiClient.instance.get('/a'),
      ApiClient.instance.get('/b'),
      ApiClient.instance.get('/c'),
    ]);
    expect(results.map((r) => r.statusCode), [200, 200, 200]);
    expect(refreshCalls, 1);
    expect(await AuthService.getRefreshToken(), 'refresh-2');
  });

  test('a refresh the server refuses signs the person out (clears the login)',
      () async {
    handler = (o) {
      if (o.path.endsWith('/users/refresh-token')) {
        return const FakeResponse(401, {'message': 'revoked'});
      }
      return const FakeResponse(401, {});
    };
    await expectLater(ApiClient.instance.get('/something'), throwsA(anything));
    expect(await AuthService.getRefreshToken(), isNull);
    expect(await AuthService.getAccessToken(), isNull);
  });

  test('logout tells the server to forget this phone\'s refresh token',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // start-up auth check finds a login and asks for the profile: let it fail and
    // settle first, then put the login back as a signed-in phone would have it
    handler = (o) => const FakeResponse(500, {});
    final notifier = container.read(authProvider.notifier);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await AuthService.saveAccessToken('old-access');
    await AuthService.saveRefreshToken('refresh-1');

    String? sent;
    handler = (o) {
      if (o.method == 'DELETE' && o.path.endsWith('/users/sessions/current')) {
        sent = (o.data as Map)['refreshToken'] as String?;
        return const FakeResponse(200, {'message': 'ok'});
      }
      return const FakeResponse(200, {});
    };
    await notifier.logout();
    expect(sent, 'refresh-1');
    expect(await AuthService.getRefreshToken(), isNull);
    expect(container.read(authProvider), isA<AuthUnauthenticated>());
  });

  test('logout still signs out when the server cannot be reached', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // start-up auth check finds a login and asks for the profile: let it fail and
    // settle first, then put the login back as a signed-in phone would have it
    handler = (o) => const FakeResponse(500, {});
    final notifier = container.read(authProvider.notifier);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await AuthService.saveAccessToken('old-access');
    await AuthService.saveRefreshToken('refresh-1');

    handler = (o) {
      if (o.method == 'DELETE') {
        return const FakeResponse(500, {'message': 'boom'});
      }
      return const FakeResponse(200, {});
    };
    await notifier.logout();
    expect(await AuthService.getRefreshToken(), isNull);
    expect(container.read(authProvider), isA<AuthUnauthenticated>());
  });
}
