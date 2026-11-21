import 'package:chopnow/core/utils/order_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> order({
  String status = 'confirmed',
  String type = 'pickup',
  String method = 'mobile_money',
  String? courierRef,
  Map<String, dynamic>? extra,
}) =>
    {
      '_id': 'o1',
      'status': status,
      'fulfillmentType': type,
      'payment': {'paymentMethod': method},
      if (courierRef != null) 'courier': {'bookingReference': courierRef},
      ...?extra,
    };

void main() {
  group('vendorActionsFor: pickup orders', () {
    test('a paid new order can be accepted or declined', () {
      expect(vendorActionsFor(order(status: 'paid')),
          [VendorAction.accept, VendorAction.decline]);
    });

    test('a cash order waiting for handover is also new', () {
      expect(vendorActionsFor(order(status: 'pending_payment', method: 'cash')),
          [VendorAction.accept, VendorAction.decline]);
    });

    test('an unpaid mobile-money order offers nothing', () {
      expect(vendorActionsFor(order(status: 'pending_payment')), isEmpty);
    });

    test('confirmed -> start preparing (or cancel)', () {
      expect(vendorActionsFor(order(status: 'confirmed')),
          [VendorAction.startPreparing, VendorAction.cancel]);
    });

    test('preparing -> mark ready (or cancel)', () {
      expect(vendorActionsFor(order(status: 'preparing')),
          [VendorAction.markReady, VendorAction.cancel]);
    });

    test('ready -> verify the pickup code (or cancel)', () {
      expect(vendorActionsFor(order(status: 'ready_for_pickup')),
          [VendorAction.verifyPickup, VendorAction.cancel]);
    });

    test('a pickup order is never "sent out" or "delivered"', () {
      for (final status in ['confirmed', 'preparing', 'ready_for_pickup']) {
        final actions = vendorActionsFor(order(status: status));
        expect(actions, isNot(contains(VendorAction.sendOut)));
        expect(actions, isNot(contains(VendorAction.markDelivered)));
      }
    });

    test('finished orders offer nothing', () {
      expect(vendorActionsFor(order(status: 'completed')), isEmpty);
      expect(vendorActionsFor(order(status: 'cancelled')), isEmpty);
    });
  });

  group('vendorActionsFor: delivery orders', () {
    test('a delivery is sent out, not asked for a pickup code', () {
      for (final status in ['confirmed', 'preparing', 'ready_for_pickup']) {
        final actions = vendorActionsFor(order(status: status, type: 'delivery'));
        expect(actions, contains(VendorAction.sendOut), reason: status);
        expect(actions, isNot(contains(VendorAction.verifyPickup)), reason: status);
      }
    });

    test('out for delivery with a courier booked: no buttons (ChopNow confirms it)', () {
      expect(
          vendorActionsFor(order(
              status: 'out_for_delivery', type: 'delivery', courierRef: 'MM-123')),
          isEmpty);
    });

    test('out for delivery with no courier (shop\'s own rider): can mark delivered', () {
      expect(vendorActionsFor(order(status: 'out_for_delivery', type: 'delivery')),
          [VendorAction.markDelivered]);
    });

    test('a shop can never cancel once the rider is booked (no cancel is offered out for delivery)', () {
      final actions = vendorActionsFor(order(
          status: 'out_for_delivery', type: 'delivery', courierRef: 'MM-1'));
      expect(actions, isNot(contains(VendorAction.cancel)));
      expect(actions, isNot(contains(VendorAction.markDelivered)));
    });
  });

  group('vendorTabFor', () {
    test('new orders', () {
      expect(vendorTabFor(order(status: 'paid')), 'new');
      expect(vendorTabFor(order(status: 'pending_payment', method: 'cash')), 'new');
    });
    test('an order on its way stays visible under Active (it used to vanish)', () {
      expect(vendorTabFor(order(status: 'out_for_delivery', type: 'delivery')), 'active');
    });
    test('accepted orders are active', () {
      for (final s in ['confirmed', 'preparing', 'ready_for_pickup']) {
        expect(vendorTabFor(order(status: s)), 'active');
      }
    });
    test('finished orders are done', () {
      expect(vendorTabFor(order(status: 'completed')), 'done');
      expect(vendorTabFor(order(status: 'cancelled')), 'done');
    });
    test('an unpaid mobile-money order is hidden from the shop', () {
      expect(vendorTabFor(order(status: 'pending_payment')), 'hidden');
    });
    test('an unknown status is shown, not silently dropped', () {
      expect(vendorTabFor(order(status: 'something_new')), 'active');
    });
  });

  group('customerCanCancel', () {
    test('before the shop starts', () {
      for (final s in ['pending_payment', 'paid', 'confirmed']) {
        expect(customerCanCancel(order(status: s)), isTrue, reason: s);
      }
    });
    test('not once preparing or later', () {
      for (final s in ['preparing', 'ready_for_pickup', 'out_for_delivery', 'completed', 'cancelled']) {
        expect(customerCanCancel(order(status: s)), isFalse, reason: s);
      }
    });
    test('never once a courier rider is booked, even if the status would allow it', () {
      expect(customerCanCancel(order(status: 'confirmed', type: 'delivery', courierRef: 'MM-9')), isFalse);
    });
  });

  group('reading an order', () {
    test('orderTotal: top-level, pricing.total or legacy', () {
      expect(orderTotal({'total': 5000}), 5000);
      expect(orderTotal({'pricing': {'total': 6500}}), 6500);
      expect(orderTotal({'totalAmount': 1200}), 1200);
      expect(orderTotal({}), 0);
    });

    test('a shop\'s copy: total is the food only, vendorAmount is what they receive', () {
      final o = {'pricing': {'total': 5000, 'subtotal': 5000, 'vendorAmount': 4500}};
      expect(orderTotal(o), 5000);
      expect(vendorAmount(o), 4500);
      expect(vendorAmount({'pricing': {'total': 1}}), isNull);
    });

    test('delivery type comes from fulfillmentType (the field the server sends)', () {
      expect(isDeliveryOrder({'fulfillmentType': 'delivery'}), isTrue);
      expect(isDeliveryOrder({'fulfillmentType': 'pickup'}), isFalse);
      expect(isDeliveryOrder({}), isFalse);
    });

    test('courier reference and booked flag', () {
      expect(courierReference({'courier': {'bookingReference': 'MM-1'}}), 'MM-1');
      expect(isCourierBooked({'courier': {'bookingReference': 'MM-1'}}), isTrue);
      expect(isCourierBooked({'courier': {'quotedRwf': 1370}}), isFalse);
      expect(isCourierBooked({'courier': {'bookingReference': ''}}), isFalse);
      expect(isCourierBooked({}), isFalse);
    });

    test('courier estimate', () {
      final e = courierEstimate({'courier': {'distanceKm': 4.2, 'estMinutes': 18}});
      expect(e.distanceKm, 4.2);
      expect(e.estMinutes, 18);
      expect(courierEstimate({}).distanceKm, isNull);
    });

    test('recipient name and phone', () {
      final r = recipientOf({'deliveryDetails': {'recipientName': ' Amina ', 'recipientPhone': '+250788123456'}});
      expect(r.name, 'Amina');
      expect(r.phone, '+250788123456');
      expect(recipientOf({}).phone, isNull);
    });

    test('delivery address from a string or an object', () {
      expect(deliveryAddressText({'deliveryDetails': {'address': 'KG 1 Ave, Kigali'}}), 'KG 1 Ave, Kigali');
      expect(deliveryAddressText({'deliveryDetails': {'address': {'street': 'KG 2 St', 'city': 'Kigali'}}}), 'KG 2 St, Kigali');
      expect(deliveryAddressText({'deliveryDetails': {'address': {'street': 'KG 2 St'}}}), 'KG 2 St');
      expect(deliveryAddressText({}), '');
    });

    test('shop phone from business.phone or business.contact.phone', () {
      expect(businessPhone({'business': {'phone': '+250788000111'}}), '+250788000111');
      expect(businessPhone({'business': {'contact': {'phone': '0788000222'}}}), '0788000222');
      expect(businessPhone({'business': {}}), isNull);
      expect(businessPhone({'business': 'abc'}), isNull);
    });
  });
}
