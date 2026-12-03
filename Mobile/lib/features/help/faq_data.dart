import 'legal_content.dart';

/// The tabs on the Help & FAQ screen (Stitch flow 8B).
const faqCategories = ['All', 'Ordering', 'Payments', 'Pickup & Delivery'];

/// Answers the website's FAQ does not cover, written from how the app pays.
/// (Flow 5: mobile money is approved on the person's own phone; a decline
/// charges nothing; an approval can still arrive after our wait.)
const appFaqs = <FaqItem>[
  FaqItem(
    'What payment methods do you support?',
    'You can pay with MTN Mobile Money or Airtel Money, or choose to pay in '
        'person when you collect your order. We never see your Mobile Money '
        'PIN: you approve each payment on your own phone.',
    'Payments',
  ),
  FaqItem(
    'What if my Mobile Money payment fails?',
    'If your provider declines the payment, no money is taken and you can '
        'try again. If you approved it but we are still waiting to hear back, '
        'your order updates on its own once the payment is confirmed, so check '
        'My Orders before paying again.',
    'Payments',
  ),
];

/// Every question shown in the app: the website's buyer FAQ, then the extras.
List<FaqItem> get allFaqs => [...websiteFaqs, ...appFaqs];

/// The questions that match the chosen tab and the search text. A search
/// matches any word typed (all of them must appear) in the question or answer,
/// ignoring case.
List<FaqItem> filterFaqs(
  List<FaqItem> all, {
  String category = 'All',
  String query = '',
}) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  return all.where((f) {
    if (category != 'All' && f.category != category) return false;
    if (words.isEmpty) return true;
    final hay = '${f.question} ${f.answer}'.toLowerCase();
    return words.every(hay.contains);
  }).toList();
}
