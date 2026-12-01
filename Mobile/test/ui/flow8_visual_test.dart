@Tags(['golden'])
library;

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
import '../helpers/impact_kit.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';
import '../helpers/precache.dart';

/// Pictures of the flow 8 screens (notifications, profile, account, help,
/// legal, sell), to put next to the Stitch designs.
///
///   flutter test --run-skipped --tags golden --update-goldens test/ui/flow8_visual_test.dart

late List<Map<String, dynamic>> _notes;
Map<String, dynamic>? _detail;

Map<String, dynamic> _note(
  String id,
  String type, {
  bool read = false,
  required String title,
  required String message,
  required Duration ago,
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

AppUser _aline() => const AppUser(
      id: 'u1',
      firstName: 'Aline',
      lastName: 'Mugisha',
      email: 'aline.mugisha@gmail.com',
      phone: '0788123456',
      roles: ['consumer'],
      activeRole: 'consumer',
      addresses: [],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _notes = [];
    _detail = null;
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.notifications) {
        return FakeResponse(200, {'notifications': _notes});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.notificationsUnreadCount) {
        return const FakeResponse(200, {'count': 3});
      }
      if (o.method == 'GET' && o.path.startsWith('/notifications/')) {
        return _detail == null
            ? const FakeResponse(404, {'message': 'Notification not found'})
            : FakeResponse(200, _detail);
      }
      if (o.method == 'GET' && o.path == AppEndpoints.favorites) {
        return const FakeResponse(200, [
          {'_id': 'f1'}, {'_id': 'f2'}, {'_id': 'f3'}, {'_id': 'f4'}
        ]);
      }
      if (o.method == 'GET' && o.path.startsWith('/analytics/impact/my')) {
        return FakeResponse(200, impactJson());
      }
      if (o.method == 'GET' && o.path == '/orders/o1') return FakeResponse(200, orderJson());
      if (o.method == 'GET' && o.path.startsWith('/listings/')) {
        return FakeResponse(200, listingJson('l1', 'Artisanal Sourdough Loaf', endsIn: const Duration(hours: 1, minutes: 25)));
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {
          'supportEmail': 'support@chopnow.app',
          'supportPhone': '+250 781 727 394',
        });
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  void snap(
    String name,
    Size size,
    Widget Function() screen, {
    bool signedIn = true,
    AppUser? user,
    void Function()? setup,
    Future<void> Function(WidgetTester t)? act,
  }) {
    testWidgets(name, (tester) async {
      setup?.call();
      final c = await pumpOrderScreen(tester, screen(), Nav(),
          size: size,
          signedIn: signedIn,
          extraMarks: const ['/notifications/:id', '/help', '/contact', '/sell']);
      if (signedIn) {
        await tester.pump(const Duration(milliseconds: 50));
        // ignore: invalid_use_of_protected_member
        c.read(authProvider.notifier).state =
            AuthAuthenticated(token: 't', user: user ?? _aline());
        await tester.pump();
      }
      await settle(tester);
      await precacheBrandImages(tester);
      await act?.call(tester);
      await settle(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/flow8_$name.png'));
      await closeOrderSocket(tester);
    });
  }

  void sampleNotes() {
    _notes = [
      _note('n1', 'order_ready',
          title: 'Your order is ready for pickup',
          message: 'Brioche Bakery Kigali has packed your 2x Artisanal Sourdough (Order #CN-8492). Collect before 7:00 pm at KG 9 Ave.',
          ago: const Duration(minutes: 10, seconds: 20),
          order: {'_id': 'o1', 'orderNumber': 'CN-8492'}),
      _note('n2', 'payment_success',
          title: 'Payment received',
          message: '5,200 RWF via MTN Mobile Money confirmed for Order #CN-8492.',
          ago: const Duration(minutes: 25, seconds: 20),
          order: {'_id': 'o1'}),
      _note('n3', 'order_completed',
          read: true,
          title: 'Order delivered',
          message: 'Your Meze Fresh order #CN-8493 was successfully delivered by Emmanuel. Enjoy your meal!',
          ago: const Duration(hours: 20),
          order: {'_id': 'o2'}),
      _note('n4', 'system',
          read: true,
          title: 'New Badge Unlocked!',
          message: 'Murakoze! You earned the Food Waste Warrior badge for ordering 20+ delicious meals in Kigali.',
          ago: const Duration(days: 40)),
    ];
  }

  snap('01_notifications', const Size(390, 1000), () => const NotificationsScreen(), setup: sampleNotes);
  snap('02_notification_detail', const Size(390, 1300),
      () => NotificationDetailScreen(notificationId: 'n1', clock: () => DateTime.now()), setup: () {
    _detail = _note('n1', 'order_ready',
        title: 'Your order is ready for pickup',
        message: 'Good news! Brioche Bakery Kigali has freshly packed your surplus order. Your order contains 2x Artisanal Sourdough Loaf and is bagged and waiting for you at the counter.',
        ago: const Duration(minutes: 20),
        order: {'_id': 'o1', 'orderNumber': 'ORD-20261122-AB12CD34'},
        business: {'_id': 'b1', 'name': 'Brioche Bakery Kigali'});
  });
  snap('03_notifications_empty', const Size(390, 844), () => const NotificationsScreen());
  snap('04_profile', const Size(390, 1500), () => const ProfileScreen());
  snap('05_edit_profile', const Size(390, 900), () => const EditProfileScreen());
  snap('06_change_password', const Size(390, 900), () => const ChangePasswordScreen(), act: (t) async {
    await t.enterText(find.byType(TextField).at(0), 'OldPass123');
    await t.enterText(find.byType(TextField).at(1), 'NewPass456');
    await t.enterText(find.byType(TextField).at(2), 'NewPass456');
  });
  snap('07_delete_account', const Size(390, 900), () => const SettingsScreen(), act: (t) async {
    await t.ensureVisible(find.text('Delete account').last);
    await t.pump();
    await t.tap(find.text('Delete account').last);
  });
  snap('08_account_settings', const Size(390, 1300), () => const SettingsScreen());
  snap('09_help_faq', const Size(390, 1100), () => const HelpScreen(), signedIn: false, act: (t) async {
    await t.tap(find.text('How does ChopNow help me save money on food?'));
  });
  snap('10_contact', const Size(390, 1300), () => const ContactScreen());
  snap('11_message_sent', const Size(390, 844),
      () => MessageSentScreen(
            receipt: ContactReceipt(
                reference: 'MSG-1A2B3C4D', email: 'aline.mugisha@gmail.com', sentAt: DateTime(2026, 11, 26, 16, 15)),
            clock: () => DateTime(2026, 11, 26, 16, 20),
          ),
      signedIn: false);
  snap('12_privacy_policy', const Size(390, 1600), () => LegalScreen.privacy(), signedIn: false);
  snap('13_terms_of_service', const Size(390, 1600), () => LegalScreen.terms(), signedIn: false);
  snap('14_sell_surplus', const Size(390, 2000), () => const SellSurplusScreen(), signedIn: false);

  final withAddresses = AppUser(
    id: 'u1',
    firstName: 'Aline',
    lastName: 'Mugisha',
    email: 'aline.mugisha@gmail.com',
    phone: '0788123456',
    roles: const ['consumer'],
    activeRole: 'consumer',
    addresses: const [
      UserAddress(
          id: 'a1',
          label: 'Home',
          street: 'KG 11 Ave, Kimironko',
          city: 'Kigali',
          isDefault: true,
          coordinates: [30.1, -1.95]),
      UserAddress(id: 'a2', label: 'Mum', street: 'Gikondo, near the market', city: 'Kigali'),
    ],
  );
  snap('15_addresses', const Size(390, 900), () => const AddressesScreen(), user: withAddresses);
  snap('16_addresses_empty', const Size(390, 900), () => const AddressesScreen());
  snap('17_address_sheet', const Size(390, 900), () => const AddressesScreen(), user: withAddresses, act: (t) async {
    await t.tap(find.text('Add Address'));
  });
  snap('18_address_delete', const Size(390, 900), () => const AddressesScreen(), user: withAddresses, act: (t) async {
    await t.tap(find.text('Delete').first);
  });
}
