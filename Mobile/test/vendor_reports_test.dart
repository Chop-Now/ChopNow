import 'package:chopnow/core/utils/vendor_reports.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> dispute({
  String id = 'd1',
  String status = 'open',
  Map<String, dynamic>? resolution,
  String created = '2026-12-08T12:48:00Z',
}) =>
    {
      '_id': id,
      'ticketNumber': 'TKT-AAAA1111',
      'status': status,
      'title': 'Food quality issue',
      'description': 'It came in spoilt and smelling',
      'createdAt': created,
      'customer': {'firstName': 'Ada', 'lastName': 'Obi'},
      'order': {'orderNumber': 'ORD-20261208-C4D78EA7'},
      'evidence': ['a', 'b'],
      if (resolution != null) 'resolution': resolution,
    };

void main() {
  test('an open report shows who, which order, and that nothing was taken yet',
      () {
    final r = reportOf(dispute());
    expect(r.customer, 'Ada Obi');
    expect(r.orderNumber, 'ORD-20261208-C4D78EA7');
    expect(r.reference, 'TKT-AAAA1111');
    expect(r.photos, 2);
    expect(r.resolved, isFalse);
    expect(r.outcome, ReportOutcome.open);
    expect(r.shopCost, 'Nothing has been taken from you.');
  });

  test("a refund that was the shop's fault says exactly what was taken", () {
    final r = reportOf(dispute(status: 'resolved', resolution: {
      'action': 'partial_refund',
      'amount': 10,
      'fundedBy': 'vendor',
      'vendorDeduction': 9,
      'comment': 'Confirmed with the customer',
    }));
    expect(r.outcome, ReportOutcome.refundVendor);
    expect(r.decision, 'The customer was refunded 10 RWF');
    expect(r.shopCost, '9 RWF was taken from your earnings on this order.');
    expect(r.comment, 'Confirmed with the customer');
  });

  test('a refund ChopNow paid says nothing was taken from the shop', () {
    final r = reportOf(dispute(status: 'resolved', resolution: {
      'action': 'full_refund',
      'amount': 20,
      'fundedBy': 'platform',
      'vendorDeduction': 0,
    }));
    expect(r.outcome, ReportOutcome.refundPlatform);
    expect(r.shopCost, contains('ChopNow covered this refund'));
  });

  test(
      'an older refund with no record of who paid claims neither side and points to the balance history',
      () {
    final r = reportOf(dispute(
        status: 'resolved',
        resolution: {'action': 'full_refund', 'amount': 20}));
    expect(r.outcome, ReportOutcome.refundUnrecorded);
    expect(r.isRefund, isTrue);
    expect(r.decision, 'The customer was refunded 20 RWF');
    expect(r.shopCost, isNot(contains('ChopNow covered')));
    expect(r.shopCost, contains('Balance history'));
  });

  test('a rejected report is closed with nothing taken', () {
    final r = reportOf(dispute(
        status: 'resolved',
        resolution: {'action': 'rejected', 'comment': 'No evidence'}));
    expect(r.outcome, ReportOutcome.closed);
    expect(r.decision, 'Closed without a refund');
    expect(r.shopCost, 'Nothing was taken from you.');
    expect(r.refundAmount, isNull);
  });

  test('missing customer or title never shows "null"', () {
    final r = reportOf({'_id': 'x', 'status': 'open', 'description': 'd'});
    expect(r.customer, 'A customer');
    expect(r.title, 'Problem reported');
    expect(r.orderNumber, '');
  });

  test('open reports come first, then newest first', () {
    final list = sortedReports([
      dispute(id: 'old-open', created: '2026-12-01T10:00:00Z'),
      dispute(
          id: 'new-resolved',
          status: 'resolved',
          created: '2026-12-08T10:00:00Z',
          resolution: {'action': 'rejected'}),
      dispute(id: 'new-open', created: '2026-12-07T10:00:00Z'),
    ]);
    expect(list.map((r) => r.id), ['new-open', 'old-open', 'new-resolved']);
  });
}
