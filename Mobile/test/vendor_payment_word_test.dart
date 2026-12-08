import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/vendor_order_display.dart';

Map<String, dynamic> order(String status, {String method = 'mobile_money'}) => {
      'fulfillmentType': 'pickup',
      'payment': {'paymentMethod': method, 'paymentStatus': status},
    };

void main() {
  test('a refunded or refunding mobile-money order was still paid first', () {
    expect(vendorPaymentWord(order('completed')), 'MoMo Paid');
    expect(vendorPaymentWord(order('refund_pending')), 'MoMo Paid');
    expect(vendorPaymentWord(order('refunded')), 'MoMo Refunded');
  });

  test('an unpaid mobile-money order still says awaiting payment', () {
    expect(vendorPaymentWord(order('pending')), 'Awaiting payment');
    expect(vendorPaymentWord(order('failed')), 'Awaiting payment');
  });

  test('cash orders keep their own wording', () {
    expect(vendorPaymentWord(order('pending', method: 'cash')), 'Cash on pickup');
  });
}
