import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/vendor_payouts.dart';

void main() {
  final now = DateTime.utc(2026, 11, 26, 12);

  PayoutSummary summary({num available = 68400, num minimum = 5000, DateTime? next}) => PayoutSummary(
        balance: 82600,
        available: available,
        held: 14200,
        pending: 14200,
        minimum: minimum,
        nextRequestAt: next,
      );

  group('summary', () {
    test('reads the server reply', () {
      final s = PayoutSummary.fromJson({
        'balance': 82600,
        'availableBalance': 68400,
        'heldAmount': 14200,
        'pendingAmount': 5000,
        'minimumWithdrawal': 5000,
        'holdDays': 3,
        'intervalDays': 7,
        'nextRequestAt': '2026-12-01T00:00:00Z',
        'releases': [
          {'amount': 14200, 'availableAt': '2026-11-28T10:00:00Z'},
          {'amount': 1, 'availableAt': 'nonsense'},
        ],
        'payouts': [
          {'_id': 'p1', 'status': 'completed'},
          'junk',
        ],
      });
      expect(s.available, 68400);
      expect(s.held, 14200);
      expect(s.pending, 5000);
      expect(s.minimum, 5000);
      expect(s.holdDays, 3);
      expect(s.releases.single.amount, 14200);
      expect(s.payouts.single['_id'], 'p1');
      expect(s.nextRequestAt, DateTime.utc(2026, 12, 1));
    });

    test('an empty or odd reply is all zero', () {
      final s = PayoutSummary.fromJson(null);
      expect(s.available, 0);
      expect(s.payouts, isEmpty);
    });
  });

  group('can a payout be requested', () {
    test('a good amount', () => expect(payoutProblem(summary(), 20000, now, hasDestination: true), isNull));

    test('needs a destination first', () {
      expect(payoutProblem(summary(), 20000, now, hasDestination: false), 'Add your payout details first.');
    });

    test('below the minimum, above what is available, nothing, or nothing available', () {
      expect(payoutProblem(summary(), 1000, now, hasDestination: true), 'The minimum payout is 5,000 RWF.');
      expect(payoutProblem(summary(), 70000, now, hasDestination: true), 'You can request up to 68,400 RWF now.');
      expect(payoutProblem(summary(), null, now, hasDestination: true), 'Enter an amount.');
      expect(payoutProblem(summary(), 0, now, hasDestination: true), 'Enter an amount.');
      expect(payoutProblem(summary(available: 0), 6000, now, hasDestination: true), 'There is nothing available to pay out yet.');
    });

    test('one request per interval: says when the next is allowed', () {
      final s = summary(next: DateTime.utc(2026, 11, 29, 8));
      expect(payoutProblem(s, 20000, now, hasDestination: true), 'You can request your next payout in 3 days.');
      expect(nextRequestLabel(DateTime.utc(2026, 11, 27, 12), now), 'tomorrow');
      expect(nextRequestLabel(DateTime.utc(2026, 11, 26, 20), now), 'later today');
      expect(nextRequestLabel(DateTime.utc(2026, 12, 14, 12), now), 'on 14 Dec 2026');
      // A date already past no longer blocks.
      expect(payoutProblem(summary(next: DateTime.utc(2026, 11, 25)), 20000, now, hasDestination: true), isNull);
    });
  });

  group('words', () {
    test('status words and tones', () {
      expect(payoutStatusWord('completed'), 'Paid');
      expect(payoutStatusWord('requested'), 'Pending');
      expect(payoutStatusWord('processing'), 'Processing');
      expect(payoutStatusWord('failed'), 'Failed');
      expect(payoutStatusWord('cancelled'), 'Cancelled');
      expect(payoutTone('completed'), PayoutTone.paid);
      expect(payoutTone('processing'), PayoutTone.waiting);
      expect(payoutTone('failed'), PayoutTone.trouble);
    });

    test('a row is dated by when it was paid, else asked for', () {
      expect(payoutWhen({'processedAt': '2026-10-14T10:00:00Z', 'createdAt': '2026-10-10T10:00:00Z'}), DateTime.utc(2026, 10, 14, 10));
      expect(payoutWhen({'createdAt': '2026-10-10T10:00:00Z'}), DateTime.utc(2026, 10, 10, 10));
      expect(payoutWhen({}), isNull);
      expect(payoutDate(DateTime.utc(2026, 10, 14, 10)), '14 Oct 2026');
    });
  });

  group('destination', () {
    test('mobile money with a name', () {
      final d = destinationOf({'preferredMethod': 'mobile', 'mobileProvider': 'MTN', 'mobilePhone': '+250788345678', 'mobileAccountName': 'Brioche Ltd'})!;
      expect(d.method, 'mobile');
      expect(d.title, 'Mobile Money (MTN MoMo)');
      expect(d.detail, 'Brioche Ltd • +250788345678');
      expect(d.phone, '+250788345678');
    });

    test('Airtel is named as Airtel Money', () {
      expect(destinationOf({'mobileProvider': 'Airtel', 'mobilePhone': '+250722111222'})!.title, 'Mobile Money (Airtel Money)');
    });

    test('a bank account hides all but the last four digits', () {
      final d = destinationOf({'preferredMethod': 'bank', 'bankName': 'Bank of Kigali', 'accountHolder': 'Brioche Ltd', 'accountNumber': '00112233445'})!;
      expect(d.method, 'bank');
      expect(d.title, 'Bank transfer (Bank of Kigali)');
      expect(d.detail, 'Brioche Ltd • ••••3445');
    });

    test('follows the server: the preferred method only counts when it is complete', () {
      // Prefers bank but the bank details are missing: falls back to mobile, as the server cannot pay the bank.
      final d = destinationOf({'preferredMethod': 'bank', 'bankName': 'BK', 'mobilePhone': '+250788345678'})!;
      expect(d.method, 'mobile');
      expect(destinationOf({'preferredMethod': 'mobile', 'bankName': 'BK', 'accountNumber': '12345678'})!.method, 'bank');
    });

    test('nothing complete: no destination', () {
      expect(destinationOf(null), isNull);
      expect(destinationOf({'preferredMethod': 'mobile'}), isNull);
      expect(destinationOf({'bankName': 'BK'}), isNull);
    });
  });

  group('payout form', () {
    test('mobile needs a good number and a name', () {
      final p = payoutFormProblems(method: 'mobile', phone: '', name: '', bankName: '', holder: '', account: '', phoneOk: false);
      expect(p.phone, isNotNull);
      expect(p.name, isNotNull);
      expect(payoutFormProblems(method: 'mobile', phone: '123', name: 'A', bankName: '', holder: '', account: '', phoneOk: false).phone, contains('Rwandan'));
      final ok = payoutFormProblems(method: 'mobile', phone: '788 123 456', name: 'Amina', bankName: '', holder: '', account: '', phoneOk: true);
      expect(ok.phone, isNull);
      expect(ok.name, isNull);
    });

    test('bank needs a bank, a holder and an account number', () {
      final p = payoutFormProblems(method: 'bank', phone: '', name: '', bankName: '', holder: '', account: '12', phoneOk: false);
      expect(p.bank, isNotNull);
      expect(p.holder, isNotNull);
      expect(p.account, isNotNull);
      final ok = payoutFormProblems(method: 'bank', phone: '', name: '', bankName: 'BK', holder: 'A', account: '0011223344', phoneOk: false);
      expect(ok.bank, isNull);
      expect(ok.account, isNull);
    });
  });

  group('statement', () {
    test('a CSV with a header, quoted commas and the order number', () {
      final csv = statementCsv([
        {
          'createdAt': '2026-10-14T10:00:00Z',
          'description': 'Order earning, bakery "special"',
          'amount': 3240,
          'balanceAfter': 68400,
          'order': {'orderNumber': 'CN-8501'},
        },
        {'createdAt': '2026-10-15T10:00:00Z', 'description': 'Payout requested', 'amount': -20000},
      ], shopName: 'Brioche');
      final lines = csv.trim().split('\n');
      expect(lines.first, 'ChopNow statement for Brioche');
      expect(lines[1], 'Date,Description,Order,Amount (RWF),Balance after (RWF)');
      expect(lines[2], '14 Oct 2026,"Order earning, bakery ""special""",CN-8501,3240,68400');
      expect(lines[3], '15 Oct 2026,Payout requested,,-20000,');
    });

    test('no entries: just the header', () {
      expect(statementCsv([]).trim(), 'Date,Description,Order,Amount (RWF),Balance after (RWF)');
    });
  });
}
