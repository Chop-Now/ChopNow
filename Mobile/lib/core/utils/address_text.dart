/// New shops are saved with the placeholder "To be updated" for the parts of
/// the address they have not filled in (the website hides it too). Customers
/// must never see it as if it were an address.
String withoutAddressPlaceholder(String address) => address
    .split(',')
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty && p.toLowerCase() != 'to be updated')
    .join(', ');

/// One address part ("street", "city"...) cleaned of the placeholder, or null
/// when nothing real is left.
String? realAddressPart(Object? value) {
  if (value is! String) return null;
  final clean = withoutAddressPlaceholder(value);
  return clean.isEmpty ? null : clean;
}

/// A shop's address as sent by the server (a string, or {street, city, ...}),
/// as "street, city" without placeholders; null when there is nothing real.
String? shopAddressText(Object? raw) {
  if (raw is Map) {
    final parts = [raw['street'], raw['city']]
        .map(realAddressPart)
        .whereType<String>()
        .toList();
    return parts.isEmpty ? null : parts.join(', ');
  }
  return realAddressPart(raw);
}
