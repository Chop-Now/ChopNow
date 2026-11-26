import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/system/system_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_firebase.dart';
import 'helpers/fake_secure_storage.dart';

AppUser _user() => AppUser(
      id: 'u1',
      firstName: 'Ama',
      lastName: 'K',
      email: 'a@b.rw',
      phone: '0788000000',
      roles: const ['consumer'],
      activeRole: 'consumer',
      addresses: const [],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    installFakeFirebase();
    FakeSecureStorage.install();
  });
  tearDown(FakeSecureStorage.uninstall);

  ProviderContainer make() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  test('a signed-in person whose login stops working is signed out and flagged', () async {
    final c = make();
    c.read(authProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // ignore: invalid_use_of_protected_member
    c.read(authProvider.notifier).state = AuthAuthenticated(token: 't', user: _user());
    expect(c.read(sessionExpiredProvider), isFalse);

    SystemEvents.sessionExpired!();

    expect(c.read(authProvider), isA<AuthUnauthenticated>());
    expect(c.read(sessionExpiredProvider), isTrue);
  });

  test('someone who is not signed in is not told their session ended', () async {
    final c = make();
    c.read(authProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.read(authProvider), isA<AuthUnauthenticated>());

    SystemEvents.sessionExpired!();

    expect(c.read(sessionExpiredProvider), isFalse);
  });
}
