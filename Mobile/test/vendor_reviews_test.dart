import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/vendor_reviews.dart';

Map<String, dynamic> r(int rating, {String comment = '', String name = 'Aline', String created = '2026-11-26T08:00:00Z', Object? reply, Object? order}) => {
      '_id': 'r$rating$name$created',
      'rating': rating,
      'comment': comment,
      'createdAt': created,
      'customer': {'firstName': name},
      if (reply != null) 'businessResponse': {'comment': reply},
      if (order != null) 'order': order,
    };

void main() {
  final now = DateTime.utc(2026, 11, 26, 12);

  group('summary', () {
    test('average to one decimal and shares that add to 100', () {
      final reviews = [
        for (var i = 0; i < 82; i++) r(5),
        for (var i = 0; i < 12; i++) r(4),
        for (var i = 0; i < 4; i++) r(3),
        r(2),
        r(1),
      ];
      final s = summarize(reviews);
      expect(s.count, 100);
      expect(s.average, 4.7); // (410+48+12+2+1)/100 = 4.73
      expect(s.percent, {5: 82, 4: 12, 3: 4, 2: 1, 1: 1});
      expect(s.percent.values.reduce((a, b) => a + b), 100);
    });

    test('shares still add to 100 when they do not divide evenly', () {
      final s = summarize([r(5), r(5), r(4)]);
      expect(s.percent.values.reduce((a, b) => a + b), 100);
      expect(s.percent[5], 67);
      expect(s.percent[4], 33);
    });

    test('counts reviews with words, and uses the server total when given', () {
      final s = summarize([r(5, comment: 'Great'), r(4), r(5, comment: '  ')], total: 86);
      expect(s.withComments, 1);
      expect(s.count, 86);
    });

    test('no reviews at all', () {
      final s = summarize([]);
      expect(s.average, 0);
      expect(s.count, 0);
      expect(s.percent[5], 0);
    });

    test('a review with no rating is left out of the average', () {
      expect(summarize([r(5), {'comment': 'hi'}]).average, 5.0);
    });
  });

  group('stars', () {
    test('full, half and empty', () {
      expect(starsFor(4.8), (full: 5, half: false, empty: 0));
      expect(starsFor(4.5), (full: 4, half: true, empty: 0));
      expect(starsFor(4.2), (full: 4, half: false, empty: 1));
      expect(starsFor(3.1), (full: 3, half: false, empty: 2));
      expect(starsFor(0), (full: 0, half: false, empty: 5));
      expect(starsFor(5), (full: 5, half: false, empty: 0));
    });
  });

  group('wording', () {
    test('names, initials, order label', () {
      expect(reviewerName(r(5, name: 'Emmanuel')), 'Emmanuel');
      expect(reviewerName({}), 'Customer');
      expect(reviewerInitial(r(5, name: 'grace')), 'G');
      // The public label is a first name and a last initial, never a full surname.
      expect(reviewerLabel({'customer': {'firstName': 'Jean', 'lastName': 'Kamanzi'}}), 'Jean K.');
      expect(reviewerLabel({'customer': {'firstName': 'Jean', 'lastName': 'k.'}}), 'Jean K.');
      expect(reviewerLabel({'customer': {'firstName': 'Jean'}}), 'Jean');
      expect(reviewerLabel({}), 'A customer');
      expect(reviewOrderLabel(r(5, order: {'orderNumber': 'CN-2841'})), 'Order #CN-2841');
      expect(reviewOrderLabel(r(5, order: {'orderNumber': '#2841'})), 'Order #2841');
      expect(reviewOrderLabel(r(5, order: 'someObjectId')), isNull);
      expect(reviewOrderLabel(r(5)), isNull);
    });

    test('when it was left, in Kigali time', () {
      // 15:15 UTC = 17:15 Kigali
      expect(reviewWhen(DateTime.utc(2026, 11, 26, 15, 15), now), 'Today at 5:15 PM');
      expect(reviewWhen(DateTime.utc(2026, 11, 25, 14, 40), now), 'Yesterday at 4:40 PM');
      expect(reviewWhen(DateTime.utc(2026, 11, 24, 10), now), '2 days ago');
      expect(reviewWhen(DateTime.utc(2026, 10, 14, 10), now), '14 Oct 2026');
      expect(reviewWhen(null, now), '');
    });
  });

  group('list', () {
    test('newest first; only those with words on request', () {
      final a = r(5, comment: 'old', created: '2026-11-24T08:00:00Z');
      final b = r(4, created: '2026-11-26T08:00:00Z');
      final c = r(5, comment: 'new', name: 'Grace', created: '2026-11-25T08:00:00Z');
      expect(shownReviews([a, b, c], onlyComments: false).map((e) => e['rating'] ?? 0), [4, 5, 5]);
      expect(shownReviews([a, b, c], onlyComments: true).map((e) => e['comment']), ['new', 'old']);
    });

    test('reply from the server', () {
      expect(replyOf(r(5, reply: ' Thank you! ')), 'Thank you!');
      expect(replyOf(r(5)), isNull);
      expect(replyOf(r(5, reply: '')), isNull);
    });
  });

  group('reply', () {
    test('empty and too long are refused', () {
      expect(replyProblem('  '), isNotNull);
      expect(replyProblem('Thanks!'), isNull);
      expect(replyProblem('x' * 500), isNull);
      expect(replyProblem('x' * 501), contains('500'));
    });

    test('the hint follows the rating', () {
      expect(replyHint(r(5)), contains('kind'));
      expect(replyHint(r(2)), contains('Apologize'));
    });
  });
}
