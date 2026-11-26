// Rules for the rider application (Stitch flow 10A): vehicle, identity,
// documents, and how a submitted application reads.

class VehicleOption {
  const VehicleOption(this.key, this.label, this.icon);
  final String key;
  final String label;

  /// Material Symbols name, so this file stays free of Flutter.
  final String icon;
}

/// What the server accepts for `riderDetails.vehicleType` (it also knows
/// "walking", which the design does not offer).
const kVehicles = <VehicleOption>[
  VehicleOption('bicycle', 'Bicycle', 'pedal_bike'),
  VehicleOption('motorcycle', 'Motorcycle', 'two_wheeler'),
  VehicleOption('car', 'Car', 'directions_car'),
];

String vehicleLabel(String? key) {
  for (final v in kVehicles) {
    if (v.key == key) return v.label;
  }
  return key == 'walking' ? 'On foot' : 'Vehicle';
}

/// A motorcycle or a car needs a plate (the server insists).
bool needsPlate(String? vehicle) => vehicle == 'motorcycle' || vehicle == 'car';

/// The National ID digits only (spaces and dashes are allowed when typing).
String cleanNationalId(String raw) => raw.replaceAll(RegExp(r'[\s-]'), '');

/// A Rwandan National ID (NIDA) is exactly 16 digits.
String? nationalIdProblem(String raw) {
  final id = cleanNationalId(raw);
  if (id.isEmpty) return 'Enter your National ID number.';
  if (!RegExp(r'^\d+$').hasMatch(id)) return 'Use digits only.';
  if (id.length != 16) return 'Must be a valid 16-digit Rwandan National ID.';
  return null;
}

/// "RA 123 A": letters, digits and spaces, 4 to 12 characters, upper case.
String cleanPlate(String raw) => raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

String? plateProblem(String raw, String? vehicle) {
  if (!needsPlate(vehicle)) return null;
  final p = cleanPlate(raw);
  if (p.isEmpty) return 'Enter your plate number.';
  if (!RegExp(r'^[A-Z0-9 ]{4,12}$').hasMatch(p)) return 'Use letters and digits only, like RA 123 A.';
  return null;
}

/// Which step is incomplete, in words; null when the application can go.
({String? vehicle, String? id, String? plate, String? vehiclePhoto, String? idPhoto}) applicationProblems({
  required String? vehicle,
  required String nationalId,
  required String plate,
  required bool hasVehiclePhoto,
  required bool hasIdPhoto,
}) =>
    (
      vehicle: vehicle == null ? 'Choose how you will deliver.' : null,
      id: nationalIdProblem(nationalId),
      plate: plateProblem(plate, vehicle),
      vehiclePhoto: hasVehiclePhoto ? null : 'Add a photo of your vehicle or its registration.',
      idPhoto: hasIdPhoto ? null : 'Add a photo of your National ID or passport.',
    );

/// "RDR-5192": the last four characters of the account id, for talking to support.
String riderReference(String userId) {
  final id = userId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
  return 'RDR-${id.length <= 4 ? id : id.substring(id.length - 4)}';
}

/// "Today, 3:30 PM", "Yesterday, 3:30 PM", "24 Nov, 3:30 PM" (Kigali time).
String appliedLabel(DateTime? when, DateTime now) {
  if (when == null) return 'Just now';
  DateTime k(DateTime t) => t.toUtc().add(const Duration(hours: 2));
  final a = k(when), b = k(now);
  final days = DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  final h = a.hour % 12 == 0 ? 12 : a.hour % 12;
  final time = '$h:${a.minute.toString().padLeft(2, '0')} ${a.hour < 12 ? 'AM' : 'PM'}';
  if (days <= 0) return 'Today, $time';
  if (days == 1) return 'Yesterday, $time';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${a.day} ${m[a.month - 1]}, $time';
}
