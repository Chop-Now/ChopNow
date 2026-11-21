import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chopnow/core/providers/platform_settings_provider.dart';
import 'package:chopnow/features/orders/widgets/delivery_info_card.dart';

Map<String, dynamic> _delivery({
  String status = 'out_for_delivery',
  String? courierRef = 'MM-2026-0042',
  Map<String, dynamic>? business,
  Map<String, dynamic>? courier,
}) =>
    {
      '_id': 'o1',
      'status': status,
      'fulfillmentType': 'delivery',
      'deliveryDetails': {
        'address': {'street': 'KG 11 Ave', 'city': 'Kigali'},
        'recipientName': 'Amina Uwase',
        'recipientPhone': '+250788123456',
      },
      'business': business ?? {'name': 'Kigali Bakery', 'phone': '+250788000111'},
      if (courierRef != null || courier != null)
        'courier': {
          if (courierRef != null) 'provider': 'moving_man',
          if (courierRef != null) 'bookingReference': courierRef,
          ...?courier,
        },
    };

Future<void> pumpCard(
  WidgetTester tester,
  Map<String, dynamic> order, {
  bool forVendor = false,
  PlatformSettings? settings,
  bool settingsFail = false,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      platformSettingsProvider.overrideWith((ref) async {
        if (settingsFail) throw Exception('offline');
        return settings ?? const PlatformSettings();
      }),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: DeliveryInfoCard(order: order, forVendor: forVendor),
        ),
      ),
    ),
  ));
  await tester.pump();
  await tester.pump();
}

void main() {
  group('for the customer', () {
    testWidgets('a booked rider: reference, help line, a note that it cannot be cancelled, and a call to the shop',
        (tester) async {
      await pumpCard(tester, _delivery());

      expect(find.text('Delivery'), findsOneWidget);
      expect(find.text('KG 11 Ave, Kigali'), findsOneWidget);
      expect(find.text('A courier rider has been booked.'), findsOneWidget);
      expect(find.text('MM-2026-0042'), findsOneWidget);
      expect(find.text('+250 781 727 394 (quote the reference)'), findsOneWidget);
      expect(find.textContaining('can no longer be cancelled'), findsOneWidget);
      expect(find.text('Call shop'), findsOneWidget);
      expect(find.text('Kigali Bakery'), findsOneWidget);
    });

    testWidgets('uses the help line the server sends', (tester) async {
      await pumpCard(
          tester, _delivery(),
          settings: const PlatformSettings(courierHelpPhone: '+250 700 000 000'));
      expect(find.text('+250 700 000 000 (quote the reference)'), findsOneWidget);
      expect(find.textContaining('781 727 394'), findsNothing);
    });

    testWidgets('still shows the help line if the settings cannot be fetched',
        (tester) async {
      await pumpCard(tester, _delivery(), settingsFail: true);
      expect(find.text('+250 781 727 394 (quote the reference)'), findsOneWidget);
    });

    testWidgets('no rider booked yet: no booking box, no "cannot cancel" note', (tester) async {
      await pumpCard(tester, _delivery(status: 'confirmed', courierRef: null));
      expect(find.text('A courier rider has been booked.'), findsNothing);
      expect(find.textContaining('can no longer be cancelled'), findsNothing);
      expect(find.text('KG 11 Ave, Kigali'), findsOneWidget);
    });

    testWidgets('once delivered the booking box goes away', (tester) async {
      await pumpCard(tester, _delivery(status: 'completed'));
      expect(find.text('A courier rider has been booked.'), findsNothing);
    });

    testWidgets('shows the quoted distance and time while it is on the way, not after',
        (tester) async {
      final order = _delivery(
          courierRef: null, courier: {'distanceKm': 4.2, 'estMinutes': 18});
      await pumpCard(tester, order);
      expect(find.text('About 4.2 km · around 18 min'), findsOneWidget);

      await pumpCard(tester, {...order, 'status': 'completed'});
      expect(find.textContaining('About 4.2 km'), findsNothing);
    });

    testWidgets('never shows what the courier charged', (tester) async {
      await pumpCard(
          tester,
          _delivery(courier: {'quotedRwf': 1370, 'bookedRwf': 1500}));
      expect(find.textContaining('1370'), findsNothing);
      expect(find.textContaining('1500'), findsNothing);
      expect(find.textContaining('charged'), findsNothing);
    });

    testWidgets('a shop with no phone on file has no call button', (tester) async {
      await pumpCard(tester, _delivery(business: {'name': 'Kigali Bakery'}));
      expect(find.text('Call shop'), findsNothing);
    });
  });

  group('for the shop', () {
    testWidgets('shows who receives it with a call button, and that ChopNow completes a courier delivery',
        (tester) async {
      await pumpCard(tester, _delivery(), forVendor: true);

      expect(find.text('Who receives it'), findsOneWidget);
      expect(find.text('Amina Uwase'), findsOneWidget);
      expect(find.text('A courier rider has been booked.'), findsOneWidget);
      expect(find.text('MM-2026-0042'), findsOneWidget);
      expect(find.textContaining('ChopNow marks this order delivered'), findsOneWidget);
      // The shop never sees the customer-only text, nor a "call the shop" row.
      expect(find.textContaining('can no longer be cancelled'), findsNothing);
      expect(find.text('Call shop'), findsNothing);
    });
  });

  testWidgets('a pickup order shows nothing at all', (tester) async {
    await pumpCard(tester, {'_id': 'o1', 'status': 'confirmed', 'fulfillmentType': 'pickup'});
    expect(find.text('Delivery'), findsNothing);
    expect(find.byType(Container), findsNothing);
  });

  test('telUri strips spaces so the dialler gets a clean number', () {
    expect(telUri('+250 781 727 394'), 'tel:+250781727394');
    expect(telUri('0788 123 456'), 'tel:0788123456');
  });
}
