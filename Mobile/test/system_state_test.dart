import 'dart:async';

import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/core/system/system_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_secure_storage.dart';

class _Probe implements ConnectivityProbe {
  bool isOnline = true;
  final _c = StreamController<bool>.broadcast();

  @override
  Future<bool> online() async => isOnline;

  @override
  Stream<bool> get changes => _c.stream;

  void change(bool v) {
    isOnline = v;
    _c.add(v);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('versionIsOlder', () {
    test('compares part by part, not as text', () {
      expect(versionIsOlder('1.0.0', '1.0.1'), isTrue);
      expect(versionIsOlder('1.9.0', '1.10.0'), isTrue);
      expect(versionIsOlder('2.0.0', '1.99.99'), isFalse);
      expect(versionIsOlder('1.2.3', '1.2.3'), isFalse);
      expect(versionIsOlder('1.2.4', '1.2.3'), isFalse);
    });

    test('short versions and build numbers', () {
      expect(versionIsOlder('1.0', '1.0.1'), isTrue);
      expect(versionIsOlder('1.0.0+7', '1.0.0'), isFalse);
      expect(versionIsOlder('1.0.0', '1'), isFalse);
    });

    test('a blank or unreadable minimum never blocks anyone', () {
      expect(versionIsOlder('1.0.0', null), isFalse);
      expect(versionIsOlder('1.0.0', ''), isFalse);
      expect(versionIsOlder('1.0.0', 'soon'), isFalse);
      expect(versionIsOlder('1.0.0', '1.2.3.4'), isFalse);
    });

    test('an unreadable own version counts as oldest', () {
      expect(versionIsOlder('dev', '0.0.1'), isTrue);
    });
  });

  group('SystemNotifier', () {
    late _Probe probe;
    late ({bool maintenance, String? minimumVersion})? reply;
    late int asked;

    ProviderContainer make({String version = '1.0.0'}) {
      final c = ProviderContainer(overrides: [
        connectivityProbeProvider.overrideWithValue(probe),
        platformProbeProvider.overrideWithValue(() async {
          asked++;
          return reply;
        }),
        systemProvider.overrideWith((ref) => SystemNotifier(ref, appVersion: version)),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      probe = _Probe();
      reply = (maintenance: false, minimumVersion: null);
      asked = 0;
    });

    test('starts fine and stays fine when the server says so', () async {
      final c = make();
      expect(c.read(systemProvider).kind, SystemKind.none);
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.none);
      expect(asked, 1);
    });

    test('too old a version asks for an update, and says which', () async {
      reply = (maintenance: false, minimumVersion: '1.2.0');
      final c = make();
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.updateRequired);
      expect(c.read(systemProvider).minimumVersion, '1.2.0');
    });

    test('an app that is new enough is not asked to update', () async {
      reply = (maintenance: false, minimumVersion: '1.0.0');
      final c = make();
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.none);
    });

    test('maintenance from the settings, and it ends when the server says so', () async {
      reply = (maintenance: true, minimumVersion: null);
      final c = make();
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.maintenance);
      reply = (maintenance: false, minimumVersion: null);
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.none);
    });

    test('an update is more urgent than maintenance', () async {
      reply = (maintenance: true, minimumVersion: '9.0.0');
      final c = make();
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.updateRequired);
    });

    test('maintenance reported by the API client', () async {
      final c = make();
      c.read(systemProvider);
      SystemEvents.maintenance!();
      expect(c.read(systemProvider).kind, SystemKind.maintenance);
    });

    test('a server that cannot be reached is not "offline" while the phone is online', () async {
      reply = null;
      final c = make();
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.none);
      SystemEvents.unreachable!();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(systemProvider).kind, SystemKind.none);
    });

    test('offline when the phone has no connection, and back automatically when it returns', () async {
      final c = make();
      c.read(systemProvider);
      probe.isOnline = false;
      SystemEvents.unreachable!();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(systemProvider).kind, SystemKind.offline);
      probe.change(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.read(systemProvider).kind, SystemKind.none);
      expect(asked, 1, reason: 'coming back online re-checks with the server');
    });

    test('losing the connection shows offline straight away', () async {
      final c = make();
      c.read(systemProvider);
      probe.change(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.read(systemProvider).kind, SystemKind.offline);
    });

    test('Try again while still offline stays offline without asking the server', () async {
      final c = make();
      probe.isOnline = false;
      await c.read(systemProvider.notifier).check();
      expect(c.read(systemProvider).kind, SystemKind.offline);
      expect(asked, 0);
    });
  });

  group('the API client reports what it sees', () {
    setUp(() {
      FakeSecureStorage.install();
    });
    tearDown(FakeSecureStorage.uninstall);

    var maintenance = 0, unreachable = 0, expired = 0;

    setUp(() {
      maintenance = unreachable = expired = 0;
      SystemEvents.maintenance = () => maintenance++;
      SystemEvents.unreachable = () => unreachable++;
      SystemEvents.sessionExpired = () => expired++;
    });

    tearDown(() {
      SystemEvents.maintenance = null;
      SystemEvents.unreachable = null;
      SystemEvents.sessionExpired = null;
    });

    test('a read that times out while the server wakes is tried once more', () async {
      final adapter = _TimeoutThenOk();
      ApiClient.instance.httpClientAdapter = adapter;
      final res = await ApiClient.instance.get('/listings');
      expect(res.statusCode, 200);
      expect(adapter.calls, 2);
      expect(unreachable, 0);
    });

    test('a write that times out is never repeated (no double payment or order)', () async {
      final adapter = _TimeoutThenOk();
      ApiClient.instance.httpClientAdapter = adapter;
      await expectLater(ApiClient.instance.post('/orders', data: {}), throwsA(isA<DioException>()));
      expect(adapter.calls, 1);
    });

    test('a read that keeps timing out gives up after the one retry', () async {
      final adapter = _TimeoutThenOk(okAfter: 99);
      ApiClient.instance.httpClientAdapter = adapter;
      await expectLater(ApiClient.instance.get('/listings'), throwsA(isA<DioException>()));
      expect(adapter.calls, 2);
    });

    test('a 503 with maintenanceMode raises the maintenance state', () async {
      ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter(
          (o) async => const FakeResponse(503, {'message': 'Platform is currently under maintenance.', 'maintenanceMode': true}));
      await expectLater(ApiClient.instance.get('/listings'), throwsA(isA<DioException>()));
      expect(maintenance, 1);
    });

    test('a 503 without the flag is just an error', () async {
      ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) async => const FakeResponse(503, {'message': 'busy'}));
      await expectLater(ApiClient.instance.get('/listings'), throwsA(isA<DioException>()));
      expect(maintenance, 0);
    });

    test('a request that never reaches the server tells the app', () async {
      ApiClient.instance.httpClientAdapter = _Throwing(DioExceptionType.connectionError);
      await expectLater(ApiClient.instance.get('/listings'), throwsA(isA<DioException>()));
      expect(unreachable, 1);
    });

    test('a 500 is not "unreachable"', () async {
      ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) async => const FakeResponse(500, {'message': 'boom'}));
      await expectLater(ApiClient.instance.get('/listings'), throwsA(isA<DioException>()));
      expect(unreachable, 0);
    });

    test('a signed-in request refused with 401 and a refused refresh means the session ended', () async {
      await AuthService.saveAccessToken('old');
      await AuthService.saveRefreshToken('bad');
      ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) async {
        if (o.path == AppEndpoints.refreshToken) return const FakeResponse(401, {'message': 'invalid'});
        return const FakeResponse(401, {'message': 'expired'});
      });
      await expectLater(ApiClient.instance.get('/orders'), throwsA(isA<DioException>()));
      expect(expired, 1);
    });

    test('a request with no token that gets 401 (a wrong password) never ends a session', () async {
      ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) async => const FakeResponse(401, {'message': 'Invalid credentials'}));
      await expectLater(ApiClient.instance.post('/users/login', data: {}), throwsA(isA<DioException>()));
      expect(expired, 0);
    });
  });
}

class _Throwing implements HttpClientAdapter {
  _Throwing(this.type);

  final DioExceptionType type;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) {
    throw DioException(requestOptions: options, type: type, error: 'no route to host');
  }
}

/// Times out on the first [okAfter] calls, then answers 200.
class _TimeoutThenOk implements HttpClientAdapter {
  _TimeoutThenOk({this.okAfter = 1});

  final int okAfter;
  int calls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    if (calls <= okAfter) {
      throw DioException(requestOptions: options, type: DioExceptionType.connectionTimeout);
    }
    return ResponseBody.fromString('{}', 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }
}
