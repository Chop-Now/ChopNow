import 'package:chopnow/core/models/business_model.dart';
import 'package:chopnow/core/utils/vendor_verification.dart';
import 'package:flutter_test/flutter_test.dart';

Business shop({
  String status = 'active',
  String verification = 'unverified',
  Map<String, dynamic>? extra,
}) =>
    Business.fromJson({
      '_id': '65f0c1d2e3a4b5c6d7e8f9a0',
      'name': 'Brioche Artisan Bakery Ltd',
      'type': 'bakery',
      'status': status,
      'phone': '+250788345678',
      'address': {'street': 'KG 9 Ave, House 14'},
      'location': {'type': 'Point', 'coordinates': [30.09, -1.95]},
      'verification': {'status': verification, ...?extra},
    });

void main() {
  group('where a vendor is in verification', () {
    test('each server status maps to a stage', () {
      expect(stageOf(shop()), VerificationStage.details);
      expect(stageOf(shop(verification: 'pending')), VerificationStage.pending);
      expect(stageOf(shop(verification: 'rejected')), VerificationStage.needsAction);
      expect(stageOf(shop(verification: 'info_requested')), VerificationStage.needsAction);
      expect(stageOf(shop(verification: 'approved')), VerificationStage.approved);
      expect(stageOf(shop(verification: 'verified')), VerificationStage.approved);
    });

    test('an approved but suspended shop is not "approved"', () {
      expect(stageOf(shop(status: 'suspended', verification: 'approved')),
          isNot(VerificationStage.approved));
    });

    test('the reviewer message prefers a request for information', () {
      final b = shop(verification: 'rejected', extra: {
        'rejectionReason': 'Blurry license',
        'infoRequestMessage': 'Please send the TIN certificate',
      });
      expect(reviewerMessage(b), 'Please send the TIN certificate');
      expect(reviewerMessage(shop(verification: 'rejected', extra: {'rejectionReason': 'Blurry'})), 'Blurry');
      expect(reviewerMessage(shop()), isNull);
    });
  });

  group('the shop on file', () {
    test('review details and the map point are read', () {
      final b = shop(verification: 'pending', extra: {
        'submittedAt': '2026-11-24T12:15:00.000Z',
        'documents': [
          {'url': 'a'},
          {'url': 'b'}
        ],
        'approvalMessage': ' Welcome ',
      });
      expect(b.locationCoords, [30.09, -1.95]);
      expect(b.documentCount, 2);
      expect(b.submittedAt, isNotNull);
      expect(b.approvalMessage, 'Welcome');
      expect(b.rejectionReason, isNull);
    });

    test('a shop with no location or review details still parses', () {
      final b = Business.fromJson({'_id': 'x', 'name': 'N'});
      expect(b.locationCoords, isNull);
      expect(b.documentCount, 0);
      expect(stageOf(b), VerificationStage.details);
    });
  });

  group('words on the status screens', () {
    test('reference is the last 8 characters of the shop id', () {
      expect(applicationReference('65f0c1d2e3a4b5c6d7e8f9a0'), 'VND-D7E8F9A0');
      expect(applicationReference('ab12'), 'VND-AB12');
    });

    test('when it was sent', () {
      final now = DateTime(2026, 11, 26, 18, 0);
      expect(submittedLabel(DateTime(2026, 11, 26, 14, 15), now), 'Submitted today, 2:15 pm');
      expect(submittedLabel(DateTime(2026, 11, 25, 9, 5), now), 'Submitted yesterday, 9:05 am');
      expect(submittedLabel(DateTime(2026, 11, 20, 9, 5), now), 'Submitted 20 Nov');
    });
  });

  group('documents', () {
    test('PDF, PNG and JPG up to 10 MB are fine', () {
      expect(documentProblem(name: 'license.pdf', bytes: 2400000), isNull);
      expect(documentProblem(name: 'LICENSE.PNG', bytes: 1000), isNull);
      expect(documentProblem(name: 'a.b.jpeg', bytes: 1000), isNull);
      expect(documentProblem(name: 'big.pdf', bytes: kMaxDocumentBytes), isNull);
    });

    test('anything else is refused with a reason', () {
      expect(documentProblem(name: 'notes.docx', bytes: 1000), contains('PDF, PNG or JPG'));
      expect(documentProblem(name: 'noextension', bytes: 1000), isNotNull);
      expect(documentProblem(name: 'empty.pdf', bytes: 0), contains('empty'));
      expect(documentProblem(name: 'huge.pdf', bytes: kMaxDocumentBytes + 1), contains('10 MB'));
    });

    test('sizes read like people say them', () {
      expect(fileSizeLabel(2516582), '2.4 MB');
      expect(fileSizeLabel(340 * 1024), '340 KB');
      expect(fileSizeLabel(900), '900 B');
      expect(isPdf('x.PDF'), isTrue);
      expect(isPdf('x.png'), isFalse);
    });
  });

  group('step 1 rules', () {
    ({String? type, String? name, String? phone, String? location}) check({
      String? type = 'bakery',
      String name = 'Brioche',
      String phone = '788 345 678',
      List<double>? coords = const [30.09, -1.95],
      String address = 'KG 9 Ave',
    }) =>
        detailsProblems(type: type, name: name, phone: phone, coordinates: coords, address: address);

    test('good details have no problems', () {
      final p = check();
      expect((p.type, p.name, p.phone, p.location), (null, null, null, null));
    });

    test('each field is checked', () {
      expect(check(type: null).type, isNotNull);
      expect(check(name: ' B ').name, isNotNull);
      expect(check(phone: '12345').phone, isNotNull);
      expect(check(phone: '0788 345 678').phone, isNull);
    });

    test('a typed address is enough to continue; a bad point is not', () {
      expect(check(coords: null).location, isNull); // found at submit time
      expect(check(coords: null, address: ' ').location, isNotNull);
      expect(check(coords: const [3.38, 6.52]).location, isNotNull); // Lagos
      expect(check(coords: const [30.0619, -1.9403]).location, isNotNull); // old made-up point
    });

    test('the shop type cards', () {
      expect(kShopTypes.map((t) => t.key), ['farmer', 'supermarket', 'bakery', 'restaurant']);
      expect(shopTypeOptions('bakery'), hasLength(4));
      expect(shopTypeOptions(null), hasLength(4));
      final withCafe = shopTypeOptions('cafe');
      expect(withCafe, hasLength(5));
      expect(withCafe.last.label, 'Cafe');
      expect(shopTypeLabelFor('farmer'), 'Farmer');
      expect(shopTypeLabelFor('weird'), 'Shop');
    });
  });
}
