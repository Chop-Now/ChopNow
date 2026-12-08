import 'order_display.dart' show rwf;
import 'order_helpers.dart' show Json;

/// What a shop sees about a complaint a customer filed against it, kept out of
/// the widgets so the wording (what was decided, what was taken, why) is tested
/// on its own. Reads `GET /disputes/business`; nothing here is invented: a line
/// is left out when the server did not send the value.

Json _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
num? _n(dynamic v) => v is num ? v : num.tryParse('$v');
String _s(dynamic v) => v == null ? '' : '$v'.trim();

/// How a complaint was settled.
enum ReportOutcome {
  open,
  refundVendor,
  refundPlatform,

  /// Settled before the server recorded who paid: we cannot say what it cost the shop.
  refundUnrecorded,
  replacement,
  closed,
}

class VendorReport {
  const VendorReport({
    required this.id,
    required this.reference,
    required this.orderNumber,
    required this.customer,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.resolved,
    required this.outcome,
    required this.refundAmount,
    required this.vendorDeduction,
    required this.comment,
    required this.photos,
  });

  final String id;

  /// The reference quoted to support, for example "TKT-3F9A12C4".
  final String reference;
  final String orderNumber;

  /// First and last name: a shop already sees who ordered. Never an email.
  final String customer;
  final String title;
  final String description;
  final DateTime? createdAt;
  final bool resolved;
  final ReportOutcome outcome;

  /// What the customer was refunded, when it was a refund.
  final num? refundAmount;

  /// What came out of the shop's earnings (0 when ChopNow paid).
  final num vendorDeduction;

  /// The ChopNow team's reason.
  final String comment;
  final int photos;

  bool get isRefund =>
      outcome == ReportOutcome.refundVendor ||
      outcome == ReportOutcome.refundPlatform ||
      outcome == ReportOutcome.refundUnrecorded;

  /// "ChopNow decided" line for a resolved report.
  String get decision => switch (outcome) {
        ReportOutcome.open => 'Under review by the ChopNow team',
        ReportOutcome.refundVendor ||
        ReportOutcome.refundPlatform ||
        ReportOutcome.refundUnrecorded =>
          refundAmount == null
              ? 'The customer was refunded'
              : 'The customer was refunded ${rwf(refundAmount!)}',
        ReportOutcome.replacement => 'The customer was offered a replacement',
        ReportOutcome.closed => 'Closed without a refund',
      };

  /// What this cost the shop, in plain words.
  String get shopCost => switch (outcome) {
        ReportOutcome.open => 'Nothing has been taken from you.',
        ReportOutcome.refundVendor when vendorDeduction > 0 =>
          '${rwf(vendorDeduction)} was taken from your earnings on this order.',
        ReportOutcome.refundVendor =>
          'Nothing was taken from you (the order had not earned anything yet).',
        ReportOutcome.refundPlatform =>
          'Nothing was taken from you. ChopNow covered this refund.',
        ReportOutcome.refundUnrecorded =>
          'This was settled before we kept a record of who paid. Open Payouts and '
              '"Balance history" to see exactly what, if anything, came out of your earnings.',
        _ => 'Nothing was taken from you.',
      };
}

/// Reads one dispute from the server.
VendorReport reportOf(Json d) {
  final resolution = _m(d['resolution']);
  final status = _s(d['status']);
  final resolved =
      status == 'resolved' || status == 'closed' || status == 'rejected';
  final action = _s(resolution['action']);
  final fundedBy = _s(resolution['fundedBy']);
  final isRefund = action == 'full_refund' || action == 'partial_refund';
  final customer = _m(d['customer']);
  final name =
      '${_s(customer['firstName'])} ${_s(customer['lastName'])}'.trim();
  final order = _m(d['order']);
  final evidence = d['evidence'];

  ReportOutcome outcome;
  if (!resolved) {
    outcome = ReportOutcome.open;
  } else if (isRefund) {
    // Disputes settled before the server recorded who paid: never claim ChopNow
    // covered it (or that the shop paid) unless a figure was really recorded.
    final deduction = _n(resolution['vendorDeduction']) ?? 0;
    if (fundedBy == 'platform') {
      outcome = ReportOutcome.refundPlatform;
    } else if (fundedBy == 'vendor' || deduction > 0) {
      outcome = ReportOutcome.refundVendor;
    } else {
      outcome = ReportOutcome.refundUnrecorded;
    }
  } else if (action == 'replacement') {
    outcome = ReportOutcome.replacement;
  } else {
    outcome = ReportOutcome.closed;
  }

  return VendorReport(
    id: _s(d['_id']),
    reference: _s(d['ticketNumber']),
    orderNumber: _s(order['orderNumber']),
    customer: name.isEmpty ? 'A customer' : name,
    title: _s(d['title']).isEmpty ? 'Problem reported' : _s(d['title']),
    description: _s(d['description']),
    createdAt: DateTime.tryParse(_s(d['createdAt'])),
    resolved: resolved,
    outcome: outcome,
    refundAmount: isRefund ? _n(resolution['amount']) : null,
    vendorDeduction: _n(resolution['vendorDeduction']) ?? 0,
    comment: _s(resolution['comment']),
    photos: evidence is List ? evidence.length : 0,
  );
}

/// Newest first; open ones before resolved ones.
List<VendorReport> sortedReports(List<Json> raw) {
  final all = [for (final d in raw) reportOf(d)];
  all.sort((a, b) {
    if (a.resolved != b.resolved) return a.resolved ? 1 : -1;
    final x = a.createdAt, y = b.createdAt;
    if (x == null || y == null) return 0;
    return y.compareTo(x);
  });
  return all;
}
