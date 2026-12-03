import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/utils/app_features.dart';
import 'package:chopnow/features/help/contact_screen.dart';
import 'package:chopnow/features/help/help_screen.dart';
import 'package:chopnow/features/help/legal_screen.dart';
import 'package:chopnow/features/help/message_sent_screen.dart';
import 'package:chopnow/features/help/sell_surplus_screen.dart';
import 'package:chopnow/features/notifications/notification_detail_screen.dart';
import 'package:chopnow/features/notifications/notifications_screen.dart';
import 'package:chopnow/features/profile/addresses_screen.dart';
import 'package:chopnow/features/profile/change_password_screen.dart';
import 'package:chopnow/features/profile/edit_profile_screen.dart';
import 'package:chopnow/features/profile/profile_screen.dart';
import 'package:chopnow/features/profile/settings_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/impact_kit.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';

late List<RequestOptions> _calls;
late List<Map<String, dynamic>> _notes;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late Nav _nav;

const _settings = {
  'courierHelpPhone': '+250 781 727 394',
  'supportEmail': 'help@chopnow.app',
  'supportPhone': '+250 788 000 111',
};

/// Pages the screens navigate to, on top of the order screens' list.
const _marks = [
  '/notifications/:id',
  '/profile/edit',
  '/profile/settings',
  '/profile/password',
  '/profile/favorites',
  '/help',
  '/contact',
  '/contact/sent',
  '/legal/privacy',
  '/legal/terms',
  '/sell',
  '/become-rider',
  '/auth/register/vendor',
  '/business/create',
  '/business/dashboard',
  '/listings/:id',
];

Iterable<RequestOptions> _sent(String method, String path) =>
    _calls.where((c) => c.method == method && c.path == path);

Map<String, dynamic> note(
  String id,
  String type, {
  bool read = false,
  String title = 'Your order is ready for pickup',
  String message = 'Collect it before 7:00 pm.',
  Duration ago = const Duration(minutes: 10, seconds: 20),
  Map<String, dynamic>? order,
  Map<String, dynamic>? business,
  String? listing,
}) =>
    {
      '_id': id,
      'type': type,
      'title': title,
      'message': message,
      'read': read,
      'createdAt': DateTime.now().subtract(ago).toUtc().toIso8601String(),
      if (order != null) 'relatedOrder': order,
      if (business != null) 'relatedBusiness': business,
      if (listing != null) 'relatedListing': listing,
    };

Future<ProviderContainer> open(
  WidgetTester t,
  Widget screen, {
  bool signedIn = true,
  double scale = 1.0,
  Size size = const Size(390, 2600),
}) async {
  final c = await pumpOrderScreen(t, screen, _nav,
      signedIn: signedIn, scale: scale, size: size, extraMarks: _marks);
  if (signedIn) {
    // The app's own start-up check ("is there a saved login?") finishes a
    // moment after the test signs in and would sign the test user out again.
    await t.pump(const Duration(milliseconds: 50));
    // ignore: invalid_use_of_protected_member
    c.read(authProvider.notifier).state = const AuthAuthenticated(
      token: 't',
      user: AppUser(
        id: 'u1',
        firstName: 'Ama',
        lastName: 'K',
        email: 'a@b.rw',
        phone: '0788000000',
        roles: ['consumer'],
        activeRole: 'consumer',
        addresses: [],
      ),
    );
    await t.pump();
  }
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _notes = [];
    _override = null;
    _nav = Nav();
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.notifications) {
        return FakeResponse(200, {'notifications': _notes, 'unreadCount': 0});
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, _settings);
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Notifications ─────────────────────────
  group('Notifications', () {
    testWidgets('lists them, counts the unread, and filters by tab', (t) async {
      _notes = [
        note('n1', 'order_ready', order: {'_id': 'o1', 'orderNumber': 'CN-8492'}),
        note('n2', 'payment_success', title: 'Payment received', order: {'_id': 'o1'}),
        note('n3', 'order_completed', read: true, title: 'Order delivered'),
        note('n4', 'system', title: 'Welcome to ChopNow', message: 'Hello'),
      ];
      await open(t, const NotificationsScreen());
      await settle(t);

      expect(find.text('Your order is ready for pickup'), findsOneWidget);
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.text('Order delivered'), findsOneWidget);
      expect(find.text('10 MINS AGO'), findsWidgets);
      expect(find.text('View code'), findsOneWidget);
      expect(find.text('Receipt'), findsOneWidget);

      await tapIt(t, find.text('Payments'));
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.text('Order delivered'), findsNothing);

      await tapIt(t, find.text('Unread'));
      expect(find.text('Order delivered'), findsNothing);
      expect(find.text('Welcome to ChopNow'), findsOneWidget);

      await tapIt(t, find.text('Orders'));
      expect(find.text('Your order is ready for pickup'), findsOneWidget);
      expect(find.text('Welcome to ChopNow'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('mark all read clears the badge and tells the server', (t) async {
      _notes = [note('n1', 'order_ready'), note('n2', 'system', title: 'Hi')];
      await open(t, const NotificationsScreen());
      await settle(t);
      await tapIt(t, find.text('Mark all read'));
      expect(_sent('PUT', AppEndpoints.notificationsMarkAllRead), hasLength(1));
      await closeOrderSocket(t);
    });

    testWidgets('opening one marks it read and shows its detail', (t) async {
      _notes = [note('n1', 'system', title: 'Welcome to ChopNow')];
      await open(t, const NotificationsScreen());
      await settle(t);

      await tapIt(t, find.text('Welcome to ChopNow'));
      expect(_sent('PUT', AppEndpoints.markNotificationRead('n1')), hasLength(1));
      expect(_nav.last, '/notifications/n1');
      await closeOrderSocket(t);
    });

    testWidgets('the small action link opens the order directly', (t) async {
      _notes = [
        note('n1', 'order_ready', order: {'_id': 'o9', 'orderNumber': 'CN-1'}),
      ];
      await open(t, const NotificationsScreen());
      await settle(t);

      await tapIt(t, find.text('View code'));
      expect(_nav.last, '/orders/o9');
      await closeOrderSocket(t);
    });

    testWidgets('swiping a card away deletes it', (t) async {
      _notes = [note('n1', 'system', title: 'Welcome to ChopNow')];
      await open(t, const NotificationsScreen());
      await settle(t);

      await t.drag(find.text('Welcome to ChopNow'), const Offset(-500, 0));
      await settle(t);
      expect(find.text('Welcome to ChopNow'), findsNothing);
      expect(_sent('DELETE', AppEndpoints.deleteNotification('n1')), hasLength(1));
      await closeOrderSocket(t);
    });

    testWidgets('empty: says so and offers the deals', (t) async {
      await open(t, const NotificationsScreen());
      await settle(t);

      expect(find.text('NO NOTIFICATIONS TO DISPLAY'), findsOneWidget);
      expect(find.text('Notification Preferences'), findsOneWidget);
      await tapIt(t, find.text('Explore surplus food'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('a failed load can be retried', (t) async {
      var fail = true;
      _override = (o) {
        if (o.path == AppEndpoints.notifications && fail) {
          return const FakeResponse(500, {'message': 'down'});
        }
        return null;
      };
      await open(t, const NotificationsScreen());
      await settle(t);
      expect(find.text("We couldn't load your notifications"), findsOneWidget);

      fail = false;
      _notes = [note('n1', 'system', title: 'Back again')];
      await tapIt(t, find.text('Try again'));
      expect(find.text('Back again'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('Notification detail', () {
    void serve(Map<String, dynamic> n, {Map<String, dynamic>? order}) {
      _override = (o) {
        if (o.method == 'GET' && o.path == AppEndpoints.notificationById(n['_id'] as String)) {
          return FakeResponse(200, n);
        }
        if (order != null && o.method == 'GET' && o.path == '/orders/o1') {
          return FakeResponse(200, order);
        }
        if (o.method == 'GET' && o.path.startsWith('/listings/')) {
          return FakeResponse(
              200, listingJson('l1', 'Artisanal Sourdough Loaf', endsIn: const Duration(hours: 1, minutes: 25)));
        }
        return null;
      };
    }

    testWidgets('ready for pickup shows the code, QR and shop', (t) async {
      final n = note('n1', 'order_ready',
          order: {'_id': 'o1', 'orderNumber': 'ORD-20261122-AB12CD34'},
          business: {'_id': 'b1', 'name': 'Brioche Bakery Kigali'});
      serve(n, order: orderJson());
      await open(t, NotificationDetailScreen(notificationId: 'n1', clock: () => DateTime.now()));
      await settle(t);

      expect(find.text('YOUR ORDER IS READY FOR PICKUP'), findsOneWidget);
      expect(find.text('Order update · Ready for pickup'), findsOneWidget);
      expect(find.text('KGL482'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('Brioche Bakery Kigali'), findsWidgets);

      await tapIt(t, find.text('View order'));
      expect(_nav.last, '/orders/o1');
      await closeOrderSocket(t);
    });

    testWidgets('a plain notification shows its message and no code', (t) async {
      serve(note('n2', 'system', title: 'Welcome to ChopNow', message: 'Glad you are here.'));
      await open(t, NotificationDetailScreen(notificationId: 'n2', clock: () => DateTime.now()));
      await settle(t);

      expect(find.text('WELCOME TO CHOPNOW'), findsOneWidget);
      expect(find.text('Glad you are here.'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Back to notifications'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a completed order has no code to show any more', (t) async {
      final n = note('n1', 'order_ready', order: {'_id': 'o1'});
      serve(n, order: orderJson(status: 'completed'));
      await open(t, NotificationDetailScreen(notificationId: 'n1', clock: () => DateTime.now()));
      await settle(t);
      expect(find.byType(QrImageView), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a notification that cannot be opened offers a retry', (t) async {
      _override = (o) => o.path == AppEndpoints.notificationById('gone')
          ? const FakeResponse(404, {'message': 'Notification not found'})
          : null;
      await open(t, NotificationDetailScreen(notificationId: 'gone', clock: () => DateTime.now()));
      await settle(t);
      expect(find.text("We couldn't open this notification"), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Profile hub ─────────────────────────
  group('Profile', () {
    Future<void> openProfile(WidgetTester t) async {
      _override = (o) {
        if (o.path == AppEndpoints.favorites) {
          return const FakeResponse(200, [
            {'_id': 'f1'}, {'_id': 'f2'}, {'_id': 'f3'}, {'_id': 'f4'}
          ]);
        }
        if (o.path == AppEndpoints.notificationsUnreadCount) {
          return const FakeResponse(200, {'count': 3});
        }
        if (o.path.startsWith('/analytics/impact/my')) {
          return FakeResponse(200, impactJson());
        }
        return null;
      };
      await open(t, const ProfileScreen());
      await settle(t);
    }

    testWidgets('shows the person, the counts, and every way out', (t) async {
      await openProfile(t);

      expect(find.text('AMA K'), findsOneWidget);
      expect(find.text('a@b.rw'), findsOneWidget);
      expect(find.text('AK'), findsOneWidget);
      expect(find.text('4 items'), findsOneWidget);
      expect(find.text('24 meals'), findsOneWidget);
      expect(find.text('3 new'), findsOneWidget);
      for (final s in [
        'Profile details',
        'Password & Security',
        'My addresses',
        'Help & FAQ',
        'Contact us',
        'Terms of Service',
        'Privacy Policy',
        'Log out',
        'Sell Surplus on ChopNow',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      // The rider app is not in this build, so there is no rider invitation.
      expect(find.text('Become a ChopNow rider'), findsNothing);
      expect(find.textContaining('ChopNow Rwanda v1.0.0'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('each row goes to its screen', (t) async {
      await openProfile(t);
      final routes = {
        'Profile details': '/profile/edit',
        'Password & Security': '/profile/settings',
        'My addresses': '/profile/addresses',
        'Favourites': '/profile/favorites',
        'My Impact': '/impact',
        'Notifications': '/notifications',
        'Help & FAQ': '/help',
        'Contact us': '/contact',
        'Terms of Service': '/legal/terms',
        'Privacy Policy': '/legal/privacy',
        'Register as a Vendor': '/sell',
      };
      for (final e in routes.entries) {
        await tapIt(t, find.text(e.key));
        expect(_nav.last, e.value, reason: e.key);
        await openProfile(t);
      }
      await closeOrderSocket(t);
    });

    testWidgets('with the rider app switched on, Profile invites people to become a rider', (t) async {
      AppFeatures.setRiderApp(true);
      addTearDown(() => AppFeatures.setRiderApp(false));
      await openProfile(t);
      expect(find.text('Become a ChopNow rider'), findsOneWidget);
      await tapIt(t, find.text('Become a rider'));
      expect(_nav.last, '/become-rider');
      await closeOrderSocket(t);
    });

    testWidgets('log out asks first, and Stay signed in keeps you in', (t) async {
      await openProfile(t);
      await tapIt(t, find.text('Log out'));
      expect(find.text('LOG OUT?'), findsOneWidget);
      await tapIt(t, find.text('Stay signed in'));
      expect(find.text('LOG OUT?'), findsNothing);
      expect(find.text('AMA K'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Edit profile ─────────────────────────
  group('Edit profile', () {
    Future<void> openEdit(WidgetTester t) async {
      await open(t, const EditProfileScreen());
      await settle(t);
    }

    testWidgets('starts with what is saved, and the email is not editable', (t) async {
      await openEdit(t);
      final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields[0].controller!.text, 'Ama');
      expect(fields[1].controller!.text, 'K');
      expect(fields[2].controller!.text, '788 000 000'); // saved as 0788000000
      expect(fields[3].controller!.text, 'a@b.rw');
      expect(fields[3].enabled, isFalse);
      await closeOrderSocket(t);
    });

    testWidgets('refuses a missing name or a bad number before asking the server', (t) async {
      await openEdit(t);
      await t.enterText(find.byType(TextField).at(1), '');
      await t.enterText(find.byType(TextField).at(2), '12345');
      await tapIt(t, find.text('Save changes'));
      expect(find.text('Please enter your last name.'), findsOneWidget);
      expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.profile), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('saves the name and the number in international form', (t) async {
      _override = (o) => o.method == 'PUT' && o.path == AppEndpoints.profile
          ? FakeResponse(200, {'user': {...userJson(), 'firstName': 'Amina', 'lastName': 'Kayitesi', 'phone': '+250788123456'}})
          : null;
      await openEdit(t);
      await t.enterText(find.byType(TextField).at(0), 'Amina');
      await t.enterText(find.byType(TextField).at(1), 'Kayitesi');
      await t.enterText(find.byType(TextField).at(2), '0788 123 456');
      await tapIt(t, find.text('Save changes'));

      final body = _sent('PUT', AppEndpoints.profile).single.data as Map;
      expect(body['firstName'], 'Amina');
      expect(body['lastName'], 'Kayitesi');
      expect(body['phone'], '+250788123456');
      expect(find.text('Profile updated.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets("shows the server's reason when it refuses", (t) async {
      _override = (o) => o.method == 'PUT' && o.path == AppEndpoints.profile
          ? const FakeResponse(400, {'message': 'Please provide a valid phone number'})
          : null;
      await openEdit(t);
      await tapIt(t, find.text('Save changes'));
      expect(find.text('Please provide a valid phone number'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Change password ─────────────────────────
  group('Change password', () {
    Future<ProviderContainer> openForm(WidgetTester t) async {
      final c = await open(t, const ChangePasswordScreen());
      await settle(t);
      return c;
    }

    Future<void> fillForm(WidgetTester t, {String cur = 'OldPass123', String nw = 'NewPass456', String again = 'NewPass456'}) async {
      await t.enterText(find.byType(TextField).at(0), cur);
      await t.enterText(find.byType(TextField).at(1), nw);
      await t.enterText(find.byType(TextField).at(2), again);
      await t.pump();
    }

    testWidgets('the button stays off until the password is valid and repeated', (t) async {
      await openForm(t);
      await fillForm(t, nw: 'short', again: 'short');
      await tapIt(t, find.text('Update password'));
      expect(_sent('POST', AppEndpoints.passwordRequestOtp), isEmpty);

      await fillForm(t, again: 'Different789');
      expect(find.text("The two passwords don't match."), findsOneWidget);
      await tapIt(t, find.text('Update password'));
      expect(_sent('POST', AppEndpoints.passwordRequestOtp), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a wrong current password stays on the form with the reason', (t) async {
      _override = (o) => o.path == AppEndpoints.passwordRequestOtp
          ? const FakeResponse(400, {'message': 'Current password is incorrect'})
          : null;
      await openForm(t);
      await fillForm(t);
      await tapIt(t, find.text('Update password'));
      expect(find.text('Current password is incorrect'), findsOneWidget);
      expect(find.text('CHECK YOUR EMAIL'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('emailed code, then the change, then signed out with a notice', (t) async {
      _override = (o) {
        if (o.path == AppEndpoints.passwordRequestOtp) {
          return const FakeResponse(200, {'message': 'OTP sent'});
        }
        if (o.method == 'PUT' && o.path == AppEndpoints.changePassword) {
          return const FakeResponse(200, {'message': 'Password changed'});
        }
        return null;
      };
      final c = await openForm(t);
      await fillForm(t);
      await tapIt(t, find.text('Update password'));

      expect((_sent('POST', AppEndpoints.passwordRequestOtp).single.data as Map)['currentPassword'], 'OldPass123');
      expect(find.text('CHECK YOUR EMAIL'), findsOneWidget);
      expect(find.textContaining('a@b.rw'), findsOneWidget);

      await t.enterText(find.byType(TextField), '123456');
      await settle(t);
      final body = _sent('PUT', AppEndpoints.changePassword).single.data as Map;
      expect(body['otp'], '123456');
      expect(body['newPassword'], 'NewPass456');
      // The server ends every session, so this device signs out too.
      expect(c.read(authProvider), isA<AuthUnauthenticated>());
      expect(c.read(loginNoticeProvider), 'Password updated. Log in with your new password.');
      await closeOrderSocket(t);
    });

    testWidgets('a wrong code says so and nothing is signed out', (t) async {
      _override = (o) {
        if (o.path == AppEndpoints.passwordRequestOtp) return const FakeResponse(200, {});
        if (o.method == 'PUT' && o.path == AppEndpoints.changePassword) {
          return const FakeResponse(400, {'message': 'Invalid OTP'});
        }
        return null;
      };
      final c = await openForm(t);
      await fillForm(t);
      await tapIt(t, find.text('Update password'));
      await t.enterText(find.byType(TextField), '000000');
      await settle(t);

      expect(find.text('Invalid OTP'), findsOneWidget);
      expect(c.read(authProvider), isA<AuthAuthenticated>());
      expect(c.read(loginNoticeProvider), isNull);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Account settings + delete ─────────────────────────
  group('Account settings and deleting the account', () {
    Future<ProviderContainer> openSettings(WidgetTester t) async {
      final c = await open(t, const SettingsScreen());
      await settle(t);
      return c;
    }

    testWidgets('change password opens its own screen', (t) async {
      await openSettings(t);
      await tapIt(t, find.text('Change Password'));
      expect(_nav.last, '/profile/password');
      await closeOrderSocket(t);
    });

    testWidgets('a notification switch is remembered', (t) async {
      await openSettings(t);
      await t.ensureVisible(find.byType(Switch).last);
      await t.pump();
      await t.tap(find.byType(Switch).last);
      await settle(t);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().any((k) => k.contains('promo')), isTrue);
      await closeOrderSocket(t);
    });

    testWidgets('delete asks, tells the truth, and signs out on success', (t) async {
      _override = (o) => o.method == 'DELETE' && o.path == AppEndpoints.profile
          ? const FakeResponse(200, {'message': 'Account deleted successfully'})
          : null;
      final c = await openSettings(t);
      await tapIt(t, find.text('Delete account').last);

      expect(find.text('DELETE YOUR ACCOUNT?'), findsOneWidget);
      expect(find.textContaining('Past orders and payment records stay'), findsOneWidget);
      expect(find.textContaining('no order is in progress'), findsOneWidget);
      expect(find.textContaining('permanently erased'), findsNothing);

      await tapIt(t, find.text('Delete my account'));
      expect(_sent('DELETE', AppEndpoints.profile), hasLength(1));
      expect(c.read(authProvider), isA<AuthUnauthenticated>());
      await closeOrderSocket(t);
    });

    testWidgets('an order in progress blocks it, and the reason is shown', (t) async {
      _override = (o) => o.method == 'DELETE' && o.path == AppEndpoints.profile
          ? const FakeResponse(409, {
              'message': 'This account has an order in progress. It can be deleted once the order is completed or cancelled.'
            })
          : null;
      final c = await openSettings(t);
      await tapIt(t, find.text('Delete account').last);
      await tapIt(t, find.text('Delete my account'));

      expect(find.textContaining('has an order in progress'), findsOneWidget);
      expect(find.text('DELETE YOUR ACCOUNT?'), findsOneWidget);
      expect(c.read(authProvider), isA<AuthAuthenticated>());

      await tapIt(t, find.text('Keep my account'));
      expect(find.text('DELETE YOUR ACCOUNT?'), findsNothing);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Help & FAQ ─────────────────────────
  group('Help & FAQ', () {
    testWidgets('a question opens to its answer, and closes again', (t) async {
      await open(t, const HelpScreen(), signedIn: false);
      await settle(t);

      expect(find.text('HELP & FAQ'), findsNWidgets(2)); // top bar + title
      expect(find.textContaining('verified businesses'), findsNothing);
      await tapIt(t, find.text('Is the food on ChopNow safe to eat?'));
      expect(find.textContaining('verified businesses'), findsOneWidget);
      await tapIt(t, find.text('Is the food on ChopNow safe to eat?'));
      expect(find.textContaining('verified businesses'), findsNothing);
    });

    testWidgets('tabs and search narrow the list', (t) async {
      await open(t, const HelpScreen(), signedIn: false);
      await settle(t);

      await tapIt(t, find.text('Payments'));
      expect(find.text('What payment methods do you support?'), findsOneWidget);
      expect(find.text('Is the food on ChopNow safe to eat?'), findsNothing);

      await tapIt(t, find.text('All'));
      await t.enterText(find.byType(TextField), 'pick up');
      await settle(t);
      expect(find.text('How do I pick up my order?'), findsOneWidget);
      expect(find.text('What payment methods do you support?'), findsNothing);

      await t.enterText(find.byType(TextField), 'zzzzzz');
      await settle(t);
      expect(find.text('No questions match'), findsOneWidget);
    });

    testWidgets('still need help: message us, and the support lines the server gave', (t) async {
      await open(t, const HelpScreen(), signedIn: false);
      await settle(t);

      expect(find.text('help@chopnow.app'), findsOneWidget);
      expect(find.text('Helpline: +250 788 000 111'), findsOneWidget);
      await tapIt(t, find.text('Send us a message'));
      expect(_nav.last, '/contact');
    });
  });

  // ───────────────────────── Contact + message sent ─────────────────────────
  group('Contact us', () {
    Future<void> openContact(WidgetTester t) async {
      await open(t, ContactScreen(clock: () => DateTime(2026, 11, 26, 16, 15)));
      await settle(t);
    }

    testWidgets('starts with your name and email', (t) async {
      await openContact(t);
      final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields[0].controller!.text, 'Ama K');
      expect(fields[1].controller!.text, 'a@b.rw');
      expect(find.text('0 / 2000'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a short message is refused before anything is sent', (t) async {
      await openContact(t);
      await t.enterText(find.byType(TextField).at(3), 'short');
      await tapIt(t, find.text('Send message'));
      expect(find.text('Please write at least 10 characters.'), findsOneWidget);
      expect(_sent('POST', AppEndpoints.contact), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('sends the topic and order number, then shows the reference', (t) async {
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.contact
          ? const FakeResponse(202, {'message': 'Thanks', 'reference': 'MSG-1A2B3C4D'})
          : null;
      await openContact(t);
      await t.enterText(find.byType(TextField).at(2), 'CN-84920');
      await t.enterText(find.byType(TextField).at(3), 'Where is my order, please?');
      // Open the topic list and choose another one.
      await tapIt(t, find.text('General Inquiry / Order Support'));
      await tapIt(t, find.text('Payment or Refund Inquiry'));
      await tapIt(t, find.text('Send message'));

      final body = _sent('POST', AppEndpoints.contact).single.data as Map;
      expect(body['name'], 'Ama K');
      expect(body['email'], 'a@b.rw');
      expect(body['message'], 'Where is my order, please?');
      expect(body['orderNumber'], 'CN-84920');
      expect(body['subject'], 'Payment or Refund Inquiry');
      expect(_nav.last, '/contact/sent');
      final receipt = _nav.extra as ContactReceipt;
      expect(receipt.reference, 'MSG-1A2B3C4D');
      expect(receipt.email, 'a@b.rw');
      await closeOrderSocket(t);
    });

    testWidgets("shows the server's reason when it cannot send", (t) async {
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.contact
          ? const FakeResponse(503, {'message': 'We could not send your message right now. Please email chopnow.app@gmail.com instead.'})
          : null;
      await openContact(t);
      await t.enterText(find.byType(TextField).at(3), 'Where is my order, please?');
      await tapIt(t, find.text('Send message'));
      expect(find.textContaining('We could not send your message right now'), findsOneWidget);
      expect(_nav.visited, isNot(contains('/contact/sent')));
      await closeOrderSocket(t);
    });
  });

  group('Message sent', () {
    testWidgets('shows who we will reply to, the reference and the time', (t) async {
      await open(
        t,
        MessageSentScreen(
          receipt: ContactReceipt(
              reference: 'MSG-1A2B3C4D', email: 'a@b.rw', sentAt: DateTime(2026, 11, 26, 16, 15)),
          clock: () => DateTime(2026, 11, 26, 16, 20),
        ),
        signedIn: false,
      );
      await settle(t);

      expect(find.text('THANKS, YOUR MESSAGE HAS BEEN SENT!'), findsOneWidget);
      expect(find.textContaining('a@b.rw'), findsOneWidget);
      expect(find.text('REFERENCE MSG-1A2B3C4D'), findsOneWidget);
      expect(find.text('Today at 4:15 pm'), findsOneWidget);
      expect(find.textContaining('Urgent?'), findsOneWidget);
      await tapIt(t, find.text('View Help & FAQ'));
      expect(_nav.last, '/help');
    });

    testWidgets('opened without a receipt it still reads well', (t) async {
      await open(t, const MessageSentScreen(), signedIn: false);
      await settle(t);
      expect(find.text('THANKS, YOUR MESSAGE HAS BEEN SENT!'), findsOneWidget);
      expect(find.textContaining('REFERENCE'), findsNothing);
    });
  });

  // ───────────────────────── Legal ─────────────────────────
  group('Privacy Policy and Terms', () {
    testWidgets('privacy: the whole policy, with a table of contents that jumps', (t) async {
      await open(t, LegalScreen.privacy(), signedIn: false, size: const Size(390, 844));
      await settle(t);

      expect(find.text('Table of Contents'), findsOneWidget);
      expect(find.textContaining('Last updated:'), findsOneWidget);
      await t.tap(find.text('14. Data Protection Officer'));
      await t.pumpAndSettle();
      expect(find.text('14. DATA PROTECTION OFFICER'), findsOneWidget);
      expect(find.textContaining('chopnow.app@gmail.com'), findsWidgets);
    });

    testWidgets('terms: opens, and the contact link goes to the form', (t) async {
      await open(t, LegalScreen.terms(), signedIn: false, size: const Size(390, 844));
      await settle(t);
      expect(find.text('TERMS OF SERVICE'), findsWidgets);
      await t.ensureVisible(find.text('Contact us').last);
      await t.pump();
      await t.pump();
      await t.tap(find.text('Contact us').last);
      await t.pumpAndSettle();
      expect(_nav.last, '/contact');
    });
  });

  // ───────────────────────── Sell surplus ─────────────────────────
  group('Sell surplus', () {
    testWidgets('a visitor starts vendor sign-up, or logs in', (t) async {
      await open(t, const SellSurplusScreen(), signedIn: false);
      await settle(t);
      expect(find.text('SELL YOUR SURPLUS FOOD'), findsOneWidget);
      expect(find.text('MTN MoMo'), findsOneWidget);
      expect(find.text('Bakeries'), findsOneWidget);

      await tapIt(t, find.text('Register your business'));
      expect(_nav.last, '/auth/register/vendor');
    });

    testWidgets('a customer confirms, gets the business role, and starts a shop', (t) async {
      _override = (o) {
        if (o.method == 'POST' && o.path == AppEndpoints.addRole) {
          return FakeResponse(200, {
            'user': {
              ...userJson(),
              'roles': ['consumer', 'business_owner']
            }
          });
        }
        return null;
      };
      await open(t, const SellSurplusScreen());
      await settle(t);

      await tapIt(t, find.text('Register your business'));
      expect(find.text('ADD A BUSINESS TO YOUR ACCOUNT?'), findsOneWidget);
      await tapIt(t, find.text('Continue'));

      expect((_sent('POST', AppEndpoints.addRole).single.data as Map)['role'], 'business_owner');
      expect(_nav.last, '/business/create');
      await closeOrderSocket(t);
    });

    testWidgets('"Not now" changes nothing', (t) async {
      await open(t, const SellSurplusScreen());
      await settle(t);
      await tapIt(t, find.text('Register your business'));
      await tapIt(t, find.text('Not now'));
      expect(_sent('POST', AppEndpoints.addRole), isEmpty);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── My addresses ─────────────────────────
  group('My addresses', () {
    Future<ProviderContainer> openWith(WidgetTester t, List<UserAddress> list) async {
      final c = await open(t, const AddressesScreen());
      // ignore: invalid_use_of_protected_member
      c.read(authProvider.notifier).state = AuthAuthenticated(
        token: 't',
        user: AppUser(
          id: 'u1',
          firstName: 'Ama',
          lastName: 'K',
          email: 'a@b.rw',
          phone: '0788000000',
          roles: const ['consumer'],
          activeRole: 'consumer',
          addresses: list,
        ),
      );
      await settle(t);
      return c;
    }

    testWidgets('no addresses yet: says so and offers Add Address', (t) async {
      await openWith(t, const []);
      expect(find.text('MY ADDRESSES'), findsNWidgets(2)); // top bar + title
      expect(find.text('NO ADDRESSES YET'), findsOneWidget);
      expect(find.text('Add a delivery address to make checkout faster'), findsOneWidget);
      expect(find.text('Add Address'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('lists them with Default, Edit and Delete, and flags one not on the map', (t) async {
      await openWith(t, const [
        UserAddress(
            id: 'a1',
            label: 'Home',
            street: 'KG 11 Ave, Kimironko',
            city: 'Kigali',
            isDefault: true,
            coordinates: [30.1, -1.95]),
        UserAddress(id: 'a2', label: 'Mum', street: 'Gikondo, near the market', city: 'Kigali'),
      ]);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
      expect(find.text('KG 11 Ave, Kimironko, Kigali'), findsOneWidget);
      expect(find.text('Edit'), findsNWidgets(2));
      expect(find.text('Delete'), findsNWidgets(2));
      expect(find.textContaining('Not located on the map'), findsOneWidget);
      expect(find.text('NO ADDRESSES YET'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('Delete asks first; Cancel keeps it, Delete tells the server', (t) async {
      _override = (o) => o.method == 'DELETE' && o.path == AppEndpoints.address('a1')
          ? const FakeResponse(200, {
              'user': {
                '_id': 'u1',
                'firstName': 'Ama',
                'lastName': 'K',
                'email': 'a@b.rw',
                'roles': ['consumer'],
                'activeRole': 'consumer',
                'addresses': [],
              }
            })
          : null;
      await openWith(t, const [
        UserAddress(id: 'a1', label: 'Home', street: 'KG 11 Ave', city: 'Kigali', coordinates: [30.1, -1.95]),
      ]);
      await tapIt(t, find.text('Delete'));
      expect(find.text('REMOVE THIS ADDRESS?'), findsOneWidget);
      expect(find.textContaining('KG 11 Ave, Kigali will be removed'), findsOneWidget);
      await tapIt(t, find.text('Cancel'));
      expect(_sent('DELETE', AppEndpoints.address('a1')), isEmpty);

      await tapIt(t, find.text('Delete'));
      await tapIt(t, find.text('Delete').last);
      expect(_sent('DELETE', AppEndpoints.address('a1')), hasLength(1));
      await closeOrderSocket(t);
    });

    testWidgets('Add Address opens the sheet with its fields', (t) async {
      await openWith(t, const []);
      await tapIt(t, find.text('Add Address'));
      expect(find.text('ADD ADDRESS'), findsOneWidget);
      expect(find.text('Autofill GPS'), findsOneWidget);
      expect(find.text('Street Address'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });
}
