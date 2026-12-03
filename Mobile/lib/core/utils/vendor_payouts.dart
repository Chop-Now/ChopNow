import 'order_helpers.dart' show Json;
import 'vendor_dashboard.dart' show groupedNumber, kigaliTime;

/// What a shop's Payouts screen says (Stitch flow 9C). The numbers all come
/// from the server (GET /payouts/me, /payouts/ledger); this only reads and
/// words them.

Json _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

DateTime? _d(dynamic v) => v == null ? null : DateTime.tryParse('$v');

/// A coming release of held money.
class PayoutRelease {
  const PayoutRelease({required this.amount, required this.availableAt});
  final num amount;
  final DateTime availableAt;
}

/// The balance picture from GET /payouts/me.
class PayoutSummary {
  const PayoutSummary({
    this.balance = 0,
    this.available = 0,
    this.held = 0,
    this.pending = 0,
    this.minimum = 0,
    this.holdDays = 0,
    this.intervalDays = 0,
    this.nextRequestAt,
    this.releases = const [],
    this.payouts = const [],
  });

  /// Earned and not yet paid out.
  final num balance;

  /// What can be requested right now.
  final num available;

  /// Earned but still inside the hold period.
  final num held;

  /// Already requested, not yet paid.
  final num pending;
  final num minimum;
  final int holdDays;
  final int intervalDays;
  final DateTime? nextRequestAt;
  final List<PayoutRelease> releases;
  final List<Json> payouts;

  factory PayoutSummary.fromJson(dynamic data) {
    final j = _m(data);
    return PayoutSummary(
      balance: _n(j['balance']),
      available: _n(j['availableBalance']),
      held: _n(j['heldAmount']),
      pending: _n(j['pendingAmount']),
      minimum: _n(j['minimumWithdrawal']),
      holdDays: _n(j['holdDays']).toInt(),
      intervalDays: _n(j['intervalDays']).toInt(),
      nextRequestAt: _d(j['nextRequestAt']),
      releases: [
        if (j['releases'] is List)
          for (final r in j['releases'] as List)
            if (r is Map && _d(r['availableAt']) != null)
              PayoutRelease(amount: _n(r['amount']), availableAt: _d(r['availableAt'])!),
      ],
      payouts: [
        if (j['payouts'] is List)
          for (final p in j['payouts'] as List)
            if (p is Map) Map<String, dynamic>.from(p),
      ],
    );
  }
}

/// Why a payout of [amount] cannot be requested now, in words; null when it can.
String? payoutProblem(PayoutSummary s, num? amount, DateTime now, {required bool hasDestination}) {
  if (!hasDestination) return 'Add your payout details first.';
  final next = s.nextRequestAt;
  if (next != null && next.isAfter(now)) {
    return 'You can request your next payout ${nextRequestLabel(next, now)}.';
  }
  if (s.available <= 0) return 'There is nothing available to pay out yet.';
  if (amount == null || amount <= 0) return 'Enter an amount.';
  if (s.minimum > 0 && amount < s.minimum) return 'The minimum payout is ${rwf(s.minimum)}.';
  if (amount > s.available) return 'You can request up to ${rwf(s.available)} now.';
  return null;
}

/// "14,200 RWF".
String rwf(num n) => '${groupedNumber(n)} RWF';

String _date(DateTime t) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final k = kigaliTime(t);
  return '${k.day.toString().padLeft(2, '0')} ${m[k.month - 1]} ${k.year}';
}

/// "14 Oct 2026".
String payoutDate(DateTime t) => _date(t);

/// "tomorrow", "in 3 days", "on 14 Oct 2026".
String nextRequestLabel(DateTime next, DateTime now) {
  final days = DateTime.utc(kigaliTime(next).year, kigaliTime(next).month, kigaliTime(next).day)
      .difference(DateTime.utc(kigaliTime(now).year, kigaliTime(now).month, kigaliTime(now).day))
      .inDays;
  if (days <= 0) return 'later today';
  if (days == 1) return 'tomorrow';
  if (days < 7) return 'in $days days';
  return 'on ${_date(next)}';
}

/// The shop's words for a payout's status.
String payoutStatusWord(String status) => switch (status) {
      'completed' => 'Paid',
      'failed' => 'Failed',
      'cancelled' => 'Cancelled',
      'processing' => 'Processing',
      _ => 'Pending',
    };

/// Which family a status belongs to, for colour: paid, waiting, or trouble.
enum PayoutTone { paid, waiting, trouble }

PayoutTone payoutTone(String status) => switch (status) {
      'completed' => PayoutTone.paid,
      'failed' || 'cancelled' => PayoutTone.trouble,
      _ => PayoutTone.waiting,
    };

/// "Weekly Settlement" in the design; the server's payouts are requests, so
/// "Payout request".
String payoutTitle(Json p) => 'Payout request';

/// The date a payout row shows: when it was paid, else when it was asked for.
DateTime? payoutWhen(Json p) => _d(p['processedAt']) ?? _d(p['completedAt']) ?? _d(p['createdAt']);

// ── destination ──────────────────────────────────────────────────────────────

/// How the shop gets paid, from its saved payout details.
class PayoutDestination {
  const PayoutDestination({required this.method, required this.title, required this.detail, this.phone});

  /// 'mobile' or 'bank'.
  final String method;
  final String title;

  /// "Brioche Artisan Bakery Ltd • +250 788 345 678".
  final String detail;
  final String? phone;
}

/// The destination the server will pay, or null when none is complete. It
/// follows the server's own rule (Backend payoutController.resolveDestination):
/// mobile needs a phone, bank needs an account number and a bank name.
PayoutDestination? destinationOf(Json? info) {
  final i = info ?? const <String, dynamic>{};
  String t(String k) => '${i[k] ?? ''}'.trim();
  final preferred = t('preferredMethod');
  final mobileOk = t('mobilePhone').isNotEmpty;
  final bankOk = t('accountNumber').isNotEmpty && t('bankName').isNotEmpty;

  PayoutDestination mobile() {
    final provider = t('mobileProvider').isEmpty ? 'MTN' : t('mobileProvider');
    final word = provider.toUpperCase() == 'AIRTEL' ? 'Airtel Money' : 'MTN MoMo';
    return PayoutDestination(
      method: 'mobile',
      title: 'Mobile Money ($word)',
      detail: [if (t('mobileAccountName').isNotEmpty) t('mobileAccountName'), t('mobilePhone')].join(' • '),
      phone: t('mobilePhone'),
    );
  }

  PayoutDestination bank() {
    final n = t('accountNumber');
    final tail = n.length <= 4 ? n : '••••${n.substring(n.length - 4)}';
    return PayoutDestination(
      method: 'bank',
      title: 'Bank transfer (${t('bankName')})',
      detail: [if (t('accountHolder').isNotEmpty) t('accountHolder'), tail].join(' • '),
    );
  }

  if (preferred == 'bank' && bankOk) return bank();
  if (preferred == 'mobile' && mobileOk) return mobile();
  if (mobileOk) return mobile();
  if (bankOk) return bank();
  return null;
}

/// Problems with a payout-method form; each null when fine.
({String? provider, String? phone, String? name, String? bank, String? holder, String? account}) payoutFormProblems({
  required String method,
  required String phone,
  required String name,
  required String bankName,
  required String holder,
  required String account,
  required bool phoneOk,
}) {
  if (method == 'mobile') {
    return (
      provider: null,
      phone: phone.trim().isEmpty ? 'Enter your mobile money number.' : (phoneOk ? null : 'Enter a Rwandan mobile number, like 788 123 456.'),
      name: name.trim().isEmpty ? 'Enter the name the number is registered in.' : null,
      bank: null,
      holder: null,
      account: null,
    );
  }
  return (
    provider: null,
    phone: null,
    name: null,
    bank: bankName.trim().isEmpty ? 'Enter your bank name.' : null,
    holder: holder.trim().isEmpty ? 'Enter the account holder name.' : null,
    account: account.trim().length < 5 ? 'Enter your account number.' : null,
  );
}

// ── statement ────────────────────────────────────────────────────────────────

String _csv(String v) => (v.contains(',') || v.contains('"') || v.contains('\n')) ? '"${v.replaceAll('"', '""')}"' : v;

/// The shop's balance history as a CSV: date, what happened, order, amount,
/// balance after. [entries] are GET /payouts/ledger rows.
String statementCsv(List<Json> entries, {String shopName = ''}) {
  final b = StringBuffer();
  if (shopName.isNotEmpty) b.writeln(_csv('ChopNow statement for $shopName'));
  b.writeln('Date,Description,Order,Amount (RWF),Balance after (RWF)');
  for (final e in entries) {
    final when = _d(e['createdAt']);
    final order = _m(e['order'])['orderNumber'] ?? '';
    b.writeln([
      when == null ? '' : _date(when),
      _csv('${e['description'] ?? ''}'),
      _csv('$order'),
      '${_n(e['amount']).round()}',
      e['balanceAfter'] == null ? '' : '${_n(e['balanceAfter']).round()}',
    ].join(','));
  }
  return b.toString();
}
