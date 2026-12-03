import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/rider_application.dart';

void main() {
  test('vehicles the server accepts, and which need a plate', () {
    expect(kVehicles.map((v) => v.key), ['bicycle', 'motorcycle', 'car']);
    expect(needsPlate('motorcycle'), isTrue);
    expect(needsPlate('car'), isTrue);
    expect(needsPlate('bicycle'), isFalse);
    expect(needsPlate(null), isFalse);
    expect(vehicleLabel('motorcycle'), 'Motorcycle');
    expect(vehicleLabel('walking'), 'On foot');
    expect(vehicleLabel(null), 'Vehicle');
  });

  group('National ID', () {
    test('exactly 16 digits, spaces and dashes allowed', () {
      expect(nationalIdProblem('1199080012345678'), isNull);
      expect(nationalIdProblem('1 1990 8 0012345678'), isNull);
      expect(nationalIdProblem('1199-0800-1234-5678'), isNull);
      expect(cleanNationalId('1 199-08'), '119908');
    });

    test('empty, letters and wrong length are explained', () {
      expect(nationalIdProblem(''), 'Enter your National ID number.');
      expect(nationalIdProblem('11990800123456AB'), 'Use digits only.');
      expect(nationalIdProblem('12345'), contains('16-digit'));
      expect(nationalIdProblem('11990800123456789'), contains('16-digit'));
    });
  });

  group('plate', () {
    test('only motor vehicles are checked, and it is tidied', () {
      expect(plateProblem('', 'bicycle'), isNull);
      expect(plateProblem('', 'motorcycle'), 'Enter your plate number.');
      expect(plateProblem('ra 123 a', 'motorcycle'), isNull);
      expect(plateProblem('RA-123', 'car'), contains('letters and digits'));
      expect(plateProblem('RA', 'car'), contains('letters and digits'));
      expect(cleanPlate('  ra   123 a '), 'RA 123 A');
    });
  });

  test('the whole application names each gap', () {
    final p = applicationProblems(vehicle: null, nationalId: '', plate: '', hasVehiclePhoto: false, hasIdPhoto: false);
    expect(p.vehicle, isNotNull);
    expect(p.id, isNotNull);
    expect(p.vehiclePhoto, isNotNull);
    expect(p.idPhoto, isNotNull);
    final ok = applicationProblems(vehicle: 'bicycle', nationalId: '1199080012345678', plate: '', hasVehiclePhoto: true, hasIdPhoto: true);
    expect([ok.vehicle, ok.id, ok.plate, ok.vehiclePhoto, ok.idPhoto], everyElement(isNull));
  });

  test('reference and submitted time', () {
    expect(riderReference('65f0c1d2e3a4b5c6d7e85192'), 'RDR-5192');
    expect(riderReference('ab'), 'RDR-AB');
    final now = DateTime.utc(2026, 11, 26, 12);
    expect(appliedLabel(DateTime.utc(2026, 11, 26, 13, 30), now), 'Today, 3:30 PM');
    expect(appliedLabel(DateTime.utc(2026, 11, 25, 13, 30), now), 'Yesterday, 3:30 PM');
    expect(appliedLabel(DateTime.utc(2026, 11, 20, 13, 30), now), '20 Nov, 3:30 PM');
    expect(appliedLabel(null, now), 'Just now');
  });
}
