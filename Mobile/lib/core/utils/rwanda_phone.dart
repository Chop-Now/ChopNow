/// Rwandan mobile numbers are written "0788 123 456", "+250 788 123 456" or
/// "250788123456". Returns the canonical digits "250788123456", or null when
/// the input is not a Rwandan mobile number (7 followed by 8 more digits).
///
/// This is a line-for-line port of `normalizeRwandaMobile` in
/// Backend/utils/phone.js, so the app and the server agree on what a valid
/// number is (the server is the one that enforces it).
String? normalizeRwandaMobile(String? input) {
  if (input == null) return null;
  var digits = input.replaceAll(RegExp(r'[\s\-().]'), '');
  if (!RegExp(r'^\+?\d+$').hasMatch(digits)) return null;
  digits = digits.replaceFirst(RegExp(r'^\+'), '');
  if (digits.startsWith('250')) {
    digits = digits.substring(3);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return RegExp(r'^7\d{8}$').hasMatch(digits) ? '250$digits' : null;
}

/// True when [input] is a Rwandan mobile number the server will accept.
bool isRwandaMobile(String? input) => normalizeRwandaMobile(input) != null;

/// The number in the "+250788123456" form the server stores, or null.
String? toInternationalRwandaMobile(String? input) {
  final canonical = normalizeRwandaMobile(input);
  return canonical == null ? null : '+$canonical';
}

/// A readable "+250 788 123 456" for showing a number on screen.
String formatRwandaMobile(String? input) {
  final canonical = normalizeRwandaMobile(input);
  if (canonical == null) return input ?? '';
  final n = canonical.substring(3);
  return '+250 ${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}';
}
