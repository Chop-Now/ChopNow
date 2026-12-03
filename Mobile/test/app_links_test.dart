import 'dart:io';

import 'package:chopnow/core/utils/app_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('legal and help links are on the real website domain', () {
    for (final url in [
      AppLinks.privacyPolicy,
      AppLinks.termsOfService,
      AppLinks.faq,
      AppLinks.contact,
      AppLinks.deleteAccount,
    ]) {
      final uri = Uri.parse(url);
      expect(uri.scheme, 'https');
      expect(uri.host, 'www.chopnow.app', reason: url);
    }
  });

  test('every link points at a page the website really serves', () {
    // The store reviewers open the privacy policy link; a 404 there is a rejection.
    final app = File('../Frontend/src/App.jsx');
    if (!app.existsSync()) {
      markTestSkipped('Frontend source not next to Mobile in this checkout');
      return;
    }
    final routes = app.readAsStringSync();
    for (final url in [
      AppLinks.privacyPolicy,
      AppLinks.termsOfService,
      AppLinks.faq,
      AppLinks.contact,
      AppLinks.deleteAccount,
    ]) {
      final path = Uri.parse(url).path;
      expect(routes.contains('path="$path"'), isTrue,
          reason: 'Frontend/src/App.jsx has no route for $path');
    }
  });

  test('the old broken addresses are gone from the app source', () {
    final lib = Directory('lib');
    final offenders = <String>[];
    for (final f in lib.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      for (final bad in [
        'chopnow.app/privacy"',
        "chopnow.app/privacy'",
        "chopnow.app/terms'",
        'chopnow.app/terms"',
        'chopnow.com',
      ]) {
        if (text.contains(bad)) offenders.add('${f.path}: $bad');
      }
    }
    expect(offenders, isEmpty);
  });
}
