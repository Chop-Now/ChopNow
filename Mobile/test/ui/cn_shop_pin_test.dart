import 'package:chopnow/ui/widgets/cn_shop_pin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PinDetail.forZoom', () {
    test('only the pin when zoomed out', () {
      expect(PinDetail.forZoom(8), PinDetail.none);
      expect(PinDetail.forZoom(13.4), PinDetail.none);
    });
    test('the name at street-block level', () {
      expect(PinDetail.forZoom(13.5), PinDetail.name);
      expect(PinDetail.forZoom(15.4), PinDetail.name);
    });
    test('the price line when zoomed right in', () {
      expect(PinDetail.forZoom(15.5), PinDetail.nameAndPrice);
      expect(PinDetail.forZoom(18), PinDetail.nameAndPrice);
    });
  });

  group('marker geometry', () {
    test('a bare pin is anchored by its bottom edge', () {
      expect(CnShopPin.anchorFor(selected: false), Alignment.topCenter);
      expect(CnShopPin.anchorFor(selected: true), Alignment.topCenter);
    });

    test('with text under it the tip still sits on the coordinate', () {
      for (final selected in [false, true]) {
        for (final detail in [null, 'from RWF 2,400']) {
          final size = CnShopPin.sizeFor(selected: selected, label: 'Luvio', detail: detail);
          final a = CnShopPin.anchorFor(selected: selected, label: 'Luvio', detail: detail);
          // Alignment -> the marker's centre is offset by (a * size / 2) from the
          // coordinate, so the coordinate is at (size/2 - offset) inside the box.
          final tipX = size.width / 2 - a.x * size.width / 2;
          final tipY = size.height / 2 - a.y * size.height / 2;
          final pinH = CnShopPin.sizeFor(selected: selected).height;
          expect(tipX, closeTo(size.width / 2, 0.001));
          expect(tipY, closeTo(pinH, 0.001), reason: 'selected=$selected detail=$detail');
        }
      }
    });

    test('text makes the box taller, the price line more so', () {
      final bare = CnShopPin.sizeFor(selected: false);
      final named = CnShopPin.sizeFor(selected: false, label: 'Luvio');
      final priced = CnShopPin.sizeFor(selected: false, label: 'Luvio', detail: 'from RWF 1');
      expect(named.height, greaterThan(bare.height));
      expect(priced.height, greaterThan(named.height));
    });
  });

  group('CnShopPin', () {
    Future<void> pump(WidgetTester t, CnShopPin pin) => t.pumpWidget(
          MaterialApp(home: Scaffold(body: Center(child: pin))),
        );

    testWidgets('shows no text without a label', (t) async {
      await pump(t, const CnShopPin());
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('shows the name and the price line', (t) async {
      await pump(t, const CnShopPin(label: 'Luvio Agency', detail: 'from RWF 7,000'));
      expect(find.text('Luvio Agency'), findsOneWidget);
      expect(find.text('from RWF 7,000'), findsOneWidget);
    });

    testWidgets('a long name does not overflow its box', (t) async {
      await pump(
        t,
        const CnShopPin(
          selected: true,
          label: 'The Extraordinarily Long Named Kigali Surplus Bakery & Deli',
          detail: 'from RWF 1,250,000',
        ),
      );
      expect(t.takeException(), isNull);
    });
  });
}
