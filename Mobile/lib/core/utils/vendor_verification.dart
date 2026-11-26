import '../models/business_model.dart';
import 'delivery_spot.dart';
import 'order_display.dart' show clockLabel;
import 'rwanda_phone.dart';

/// A kind of shop in the verification form (Stitch flow 9A, step 1).
class ShopTypeOption {
  const ShopTypeOption(this.key, this.label, this.subtitle);

  /// The server's `type` value.
  final String key;
  final String label;
  final String subtitle;
}

const List<ShopTypeOption> kShopTypes = [
  ShopTypeOption('farmer', 'Farmer', 'Crops & organic produce'),
  ShopTypeOption('supermarket', 'Supermarket', 'Groceries & packaged goods'),
  ShopTypeOption('bakery', 'Bakery', 'Bread, pastries & sweets'),
  ShopTypeOption('restaurant', 'Restaurant', 'Cooked surplus meals'),
];

/// The options to show: the four above, plus the shop's own type when the
/// server holds one the design has no card for ("cafe", "other"), so it is
/// never silently changed.
List<ShopTypeOption> shopTypeOptions(String? current) {
  if (current == null || kShopTypes.any((t) => t.key == current)) return kShopTypes;
  final label = shopTypeLabelFor(current);
  return [...kShopTypes, ShopTypeOption(current, label, 'Your current type')];
}

String shopTypeLabelFor(String? key) {
  for (final t in kShopTypes) {
    if (t.key == key) return t.label;
  }
  return switch (key) {
    'cafe' => 'Cafe',
    'other' => 'Other',
    _ => 'Shop',
  };
}

/// Where a vendor is in getting verified.
enum VerificationStage {
  /// Nothing sent yet: show the three-step form.
  details,

  /// Sent in, waiting for ChopNow to review.
  pending,

  /// ChopNow wants something changed (not approved, or more information).
  needsAction,

  /// Approved: the vendor can sell.
  approved,
}

VerificationStage stageOf(Business b) {
  if (b.isApproved) return VerificationStage.approved;
  if (b.isPending) return VerificationStage.pending;
  if (b.verificationStatus == 'rejected' ||
      b.verificationStatus == 'info_requested') {
    return VerificationStage.needsAction;
  }
  return VerificationStage.details;
}

/// A short reference the vendor can quote to support, from the shop's id
/// ("VND-" and the last 8 characters). The server has no separate reference.
String applicationReference(String businessId) {
  final id = businessId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
  final tail = id.length <= 8 ? id : id.substring(id.length - 8);
  return 'VND-$tail';
}

/// What the reviewer wrote, when it is something to act on.
String? reviewerMessage(Business b) => b.infoRequestMessage ?? b.rejectionReason;

/// "Submitted today, 2:15 pm", "Submitted yesterday, 2:15 pm", "Submitted 24 Nov".
String submittedLabel(DateTime when, DateTime now) {
  final t = when.toLocal();
  final n = now.toLocal();
  final days = DateTime(n.year, n.month, n.day).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days == 0) return 'Submitted today, ${clockLabel(t)}';
  if (days == 1) return 'Submitted yesterday, ${clockLabel(t)}';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return 'Submitted ${t.day} ${months[t.month - 1]}';
}

// ── documents ────────────────────────────────────────────────────────────────

const int kMaxDocumentBytes = 10 * 1024 * 1024;
const List<String> kDocumentExtensions = ['pdf', 'png', 'jpg', 'jpeg'];

String _ext(String name) {
  final i = name.lastIndexOf('.');
  return i < 0 ? '' : name.substring(i + 1).toLowerCase();
}

/// Why a chosen file cannot be used, or null when it can.
String? documentProblem({required String name, required int bytes}) {
  if (!kDocumentExtensions.contains(_ext(name))) {
    return 'Please choose a PDF, PNG or JPG file.';
  }
  if (bytes <= 0) return 'That file looks empty. Please choose another.';
  if (bytes > kMaxDocumentBytes) return 'That file is over 10 MB. Please choose a smaller one.';
  return null;
}

bool isPdf(String name) => _ext(name) == 'pdf';

/// "2.4 MB", "340 KB", "900 B".
String fileSizeLabel(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}

// ── step 1 ───────────────────────────────────────────────────────────────────

/// What is wrong with the business details, field by field (null = fine). The
/// phone and location rules are the server's (`businessReadiness.js`).
({String? type, String? name, String? phone, String? location}) detailsProblems({
  required String? type,
  required String name,
  required String phone,
  required List<double>? coordinates,
  required String address,
}) {
  final hasAddress = address.trim().isNotEmpty;
  return (
    type: type == null ? 'Please choose your business type.' : null,
    name: name.trim().length < 2 ? 'Please enter your registered business name.' : null,
    phone: normalizeRwandaMobile(phone) == null
        ? 'Enter a Rwandan mobile number, like 788 123 456.'
        : null,
    // A point is needed, but it can be found from the typed address when the
    // form is submitted, so a typed address is enough here.
    location: (coordinates != null || hasAddress)
        ? (coordinates != null ? shopLocationProblem(coordinates) : null)
        : 'Please set your shop location on the map or type its address.',
  );
}
