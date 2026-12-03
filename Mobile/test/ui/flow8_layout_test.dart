import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';
import '../helpers/screen_harness.dart';

/// Every flow 8 screen at every supported phone width and at 130% text, with
/// long names, long messages and big counts. The surface is tall so everything
/// is built.

late List<Map<String, dynamic>> _notes;
Map<String, dynamic>? _detail;
bool _failNotes = false;
int _unread = 3;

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

AppUser _user({
  String first = 'Aline',
  String last = 'Mugisha',
  String email = 'aline.mugisha@gmail.com',
  List<String> roles = const ['consumer'],
}) =>
    AppUser(
      id: 'u1',
      firstName: first,
      lastName: last,
      email: email,
      phone: '0788123456',
      roles: roles,
      activeRole: 'consumer',
      addresses: const [],
    );

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

Future<void> _show(
  WidgetTester t,
  Widget screen,
  double scale,
  Size size, {
  bool signedIn = true,
  AppUser? user,
  Future<void> Function()? act,
}) async {
  final c = await pumpOrderScreen(t, screen, Nav(),
      size: size, scale: scale, signedIn: signedIn, extraMarks: _marks);
  if (signedIn) {
    await t.pump(const Duration(milliseconds: 50));
    // ignore: invalid_use_of_protected_member
    c.read(authProvider.notifier).state =
        AuthAuthenticated(token: 't', user: user ?? _user());
    await t.pump();
  }
  await settle(t);
  await act?.call();
  await settle(t);
}

Map<String, dynamic> _note(
  String id,
  String type, {
  bool read = false,
  String title = 'Your order is ready for pickup',
  String message = 'Brioche Bakery Kigali has packed your 2x Artisanal Sourdough. Collect before 7:00 pm.',
  Duration ago = const Duration(minutes: 10),
  Map<String, dynamic>? order,
  Map<String, dynamic>? business,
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
    };

void _manyNotes() {
  const long = 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights has packed your '
      '12x Artisanal Sourdough Loaf with Rosemary, Sea Salt and Olive Oil. Collect before 7:00 pm.';
  _notes = [
    _note('n1', 'order_ready', title: 'Your order is ready for pickup and waiting at the counter now', message: long, order: {'_id': 'o1', 'orderNumber': 'CN-8492'}),
    _note('n2', 'payment_success', title: 'Payment received', message: '5,200 RWF via MTN Mobile Money confirmed for Order #CN-8492.', ago: const Duration(minutes: 25), order: {'_id': 'o1'}),
    _note('n3', 'order_completed', read: true, title: 'Order delivered', message: long, ago: const Duration(days: 1), order: {'_id': 'o2'}),
    _note('n4', 'system', read: true, title: 'New Badge Unlocked!', message: 'You earned the Food Waste Warrior badge.', ago: const Duration(days: 40)),
    _note('n5', 'refund_failed', title: 'We could not refund your payment automatically', message: long, ago: const Duration(hours: 5), order: {'_id': 'o3'}),
    _note('n6', 'listing_back_in_stock', title: 'Back in stock', message: 'Butter Croissants Box is available again.', ago: const Duration(hours: 30)),
  ];
}

final _cases = <_Case>[
  _Case('notifications', (t, s, z) async {
    _manyNotes();
    await _show(t, const NotificationsScreen(), s, z);
  }),
  _Case('notifications 100+ unread', (t, s, z) async {
    _manyNotes();
    _unread = 120;
    await _show(t, const NotificationsScreen(), s, z);
  }),
  _Case('notifications orders tab', (t, s, z) async {
    _manyNotes();
    await _show(t, const NotificationsScreen(), s, z, act: () async {
      await t.tap(find.text('Orders'));
    });
  }),
  _Case('notifications unread tab empty', (t, s, z) async {
    _notes = [_note('n1', 'system', read: true, title: 'Read one')];
    await _show(t, const NotificationsScreen(), s, z, act: () async {
      await t.tap(find.text('Unread'));
    });
  }),
  _Case('notifications empty', (t, s, z) => _show(t, const NotificationsScreen(), s, z)),
  _Case('notifications error', (t, s, z) async {
    _failNotes = true;
    await _show(t, const NotificationsScreen(), s, z);
  }),

  _Case('notification detail ready', (t, s, z) async {
    _detail = _note('n1', 'order_ready',
        order: {'_id': 'o1', 'orderNumber': 'ORD-20261122-AB12CD34'},
        business: {'_id': 'b1', 'name': 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights'});
    await _show(t, NotificationDetailScreen(notificationId: 'n1', clock: () => DateTime.now()), s, z);
  }),
  _Case('notification detail plain long', (t, s, z) async {
    _detail = _note('n2', 'system',
        title: 'A very long notification title that goes on and on across several lines of text',
        message: 'Lorem ipsum dolor sit amet, consectetur adipiscing elit. ' * 6);
    await _show(t, NotificationDetailScreen(notificationId: 'n2', clock: () => DateTime.now()), s, z);
  }),
  _Case('notification detail error', (t, s, z) async {
    _detail = null;
    await _show(t, NotificationDetailScreen(notificationId: 'missing', clock: () => DateTime.now()), s, z);
  }),

  _Case('profile', (t, s, z) => _show(t, const ProfileScreen(), s, z)),
  _Case('profile long name and email', (t, s, z) => _show(
        t,
        const ProfileScreen(),
        s,
        z,
        user: _user(
          first: 'Maximiliano-Bartholomew',
          last: 'Ndayisaba-Uwimana-Habimana',
          email: 'maximiliano.bartholomew.ndayisaba.uwimana@a-very-long-company-domain.co.rw',
          roles: const ['consumer', 'business_owner', 'rider'],
        ),
      )),

  _Case('addresses empty', (t, s, z) => _show(t, const AddressesScreen(), s, z)),
  _Case('addresses with long text', (t, s, z) => _show(
        t,
        const AddressesScreen(),
        s,
        z,
        user: const AppUser(
          id: 'u1',
          firstName: 'Aline',
          lastName: 'Mugisha',
          email: 'a@b.rw',
          phone: '0788123456',
          roles: ['consumer'],
          activeRole: 'consumer',
          addresses: [
            UserAddress(
                id: 'a1',
                label: 'Home sweet home with a very long label',
                street: 'KG 11 Avenue, House number 24, Kimironko sector, near the roundabout',
                city: 'Kigali',
                isDefault: true,
                coordinates: [30.1, -1.95]),
            UserAddress(id: 'a2', label: 'Mum', street: 'Gikondo, near the market'),
          ],
        ),
      )),
  _Case('address sheet', (t, s, z) => _show(t, const AddressesScreen(), s, z, act: () async {
        await t.tap(find.text('Add Address'));
      })),
  _Case('address delete dialog', (t, s, z) => _show(
        t,
        const AddressesScreen(),
        s,
        z,
        user: const AppUser(
          id: 'u1',
          firstName: 'Aline',
          lastName: 'Mugisha',
          email: 'a@b.rw',
          phone: '0788123456',
          roles: ['consumer'],
          activeRole: 'consumer',
          addresses: [
            UserAddress(id: 'a1', label: 'Home', street: 'KG 11 Ave, Kimironko', city: 'Kigali', coordinates: [30.1, -1.95]),
          ],
        ),
        act: () async {
          await t.tap(find.text('Delete'));
        },
      )),

  _Case('edit profile', (t, s, z) => _show(t, const EditProfileScreen(), s, z)),
  _Case('edit profile with errors', (t, s, z) => _show(t, const EditProfileScreen(), s, z, act: () async {
        await t.enterText(find.byType(TextField).at(0), '');
        await t.enterText(find.byType(TextField).at(2), '123');
        await t.tap(find.text('Save changes'));
      })),

  _Case('change password', (t, s, z) => _show(t, const ChangePasswordScreen(), s, z)),
  _Case('change password filled, not matching', (t, s, z) => _show(t, const ChangePasswordScreen(), s, z, act: () async {
        await t.enterText(find.byType(TextField).at(0), 'OldPass123');
        await t.enterText(find.byType(TextField).at(1), 'NewPass456');
        await t.enterText(find.byType(TextField).at(2), 'Different');
      })),
  _Case('change password code step', (t, s, z) => _show(t, const ChangePasswordScreen(), s, z, act: () async {
        await t.enterText(find.byType(TextField).at(0), 'OldPass123');
        await t.enterText(find.byType(TextField).at(1), 'NewPass456');
        await t.enterText(find.byType(TextField).at(2), 'NewPass456');
        await t.pump();
        await t.tap(find.text('Update password'));
      })),

  _Case('account settings', (t, s, z) => _show(t, const SettingsScreen(), s, z)),
  _Case('account settings business owner', (t, s, z) => _show(
        t, const SettingsScreen(), s, z,
        user: _user(roles: const ['consumer', 'business_owner']))),
  _Case('delete account dialog', (t, s, z) => _show(t, const SettingsScreen(), s, z, act: () async {
        await t.ensureVisible(find.text('Delete account').last);
        await t.pump();
        await t.tap(find.text('Delete account').last);
      })),
  _Case('delete account dialog business owner', (t, s, z) => _show(
        t, const SettingsScreen(), s, z,
        user: _user(roles: const ['consumer', 'business_owner']), act: () async {
      await t.ensureVisible(find.text('Delete account').last);
      await t.pump();
      await t.tap(find.text('Delete account').last);
    })),

  _Case('help', (t, s, z) => _show(t, const HelpScreen(), s, z, signedIn: false)),
  _Case('help one answer open', (t, s, z) => _show(t, const HelpScreen(), s, z, signedIn: false, act: () async {
        await t.tap(find.text('What if I can\'t make it to pick up my order?'));
      })),
  _Case('help nothing found', (t, s, z) => _show(t, const HelpScreen(), s, z, signedIn: false, act: () async {
        await t.enterText(find.byType(TextField), 'zzzzzz');
      })),

  _Case('contact', (t, s, z) => _show(t, const ContactScreen(), s, z)),
  _Case('contact with errors', (t, s, z) => _show(t, const ContactScreen(), s, z, act: () async {
        await t.enterText(find.byType(TextField).at(0), '');
        await t.enterText(find.byType(TextField).at(1), 'nope');
        await t.tap(find.text('Send message'));
      })),
  _Case('contact long message', (t, s, z) => _show(t, const ContactScreen(), s, z, act: () async {
        await t.enterText(find.byType(TextField).at(3), 'This is a long message about my order. ' * 40);
      })),

  _Case('message sent', (t, s, z) => _show(
        t,
        MessageSentScreen(
          receipt: ContactReceipt(
            reference: 'MSG-1A2B3C4D',
            email: 'maximiliano.bartholomew.ndayisaba@a-very-long-company-domain.co.rw',
            sentAt: DateTime(2026, 11, 26, 16, 15),
          ),
          clock: () => DateTime(2026, 11, 26, 16, 20),
        ),
        s,
        z,
        signedIn: false,
      )),
  _Case('message sent no receipt', (t, s, z) => _show(t, const MessageSentScreen(), s, z, signedIn: false)),

  _Case('privacy policy', (t, s, z) => _show(t, LegalScreen.privacy(), s, z, signedIn: false)),
  _Case('terms of service', (t, s, z) => _show(t, LegalScreen.terms(), s, z, signedIn: false)),

  _Case('sell surplus signed out', (t, s, z) => _show(t, const SellSurplusScreen(), s, z, signedIn: false)),
  _Case('sell surplus customer', (t, s, z) => _show(t, const SellSurplusScreen(), s, z)),
  _Case('sell surplus asking', (t, s, z) => _show(t, const SellSurplusScreen(), s, z, act: () async {
        await t.ensureVisible(find.text('Register your business'));
        await t.pump();
        await t.tap(find.text('Register your business'));
      })),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _notes = [];
    _detail = null;
    _failNotes = false;
    _unread = 3;
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.notifications) {
        return _failNotes
            ? const FakeResponse(500, {'message': 'down'})
            : FakeResponse(200, {'notifications': _notes});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.notificationsUnreadCount) {
        return FakeResponse(200, {'count': _unread});
      }
      if (o.method == 'GET' && o.path.startsWith('/notifications/')) {
        return _detail == null
            ? const FakeResponse(404, {'message': 'Notification not found'})
            : FakeResponse(200, _detail);
      }
      if (o.method == 'GET' && o.path == '/orders/o1') {
        return FakeResponse(200, orderJson(shop: 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights'));
      }
      if (o.method == 'GET' && o.path.startsWith('/listings/')) {
        return FakeResponse(200, listingJson('l1', 'Artisanal Sourdough Loaf', endsIn: const Duration(hours: 1, minutes: 25)));
      }
      if (o.method == 'POST' && o.path == AppEndpoints.passwordRequestOtp) {
        return const FakeResponse(200, {'message': 'sent'});
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {
          'courierHelpPhone': '+250 781 727 394',
          'supportEmail': 'a-rather-long-support-address@chopnow.app',
          'supportPhone': '+250 788 000 111',
        });
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          await c.run(tester, scale, Size(size.value.width, 3200));
          expect(tester.takeException(), isNull);
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow8_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
