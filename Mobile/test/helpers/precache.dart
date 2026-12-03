import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bundled photos. Golden images are taken before an image would have
/// finished decoding, so decode them first.
const brandImages = [
  'assets/images/hero_bread.jpg',
  'assets/images/hero_veg.jpg',
  'assets/images/hero_bowl.jpg',
  'assets/images/hero_pastry.jpg',
  'assets/images/hero_bag.jpg',
];

Future<void> precacheBrandImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold).first);
    for (final path in brandImages) {
      await precacheImage(AssetImage(path), context);
    }
  });
  await tester.pumpAndSettle();
}
