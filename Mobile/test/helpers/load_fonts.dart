import 'package:flutter/services.dart';

/// Loads the real brand fonts into the test engine so widget tests and
/// golden images render with Poppins and the Material Symbols icon font
/// instead of the blocky default test font.
Future<void> loadBrandFonts() async {
  final poppins = FontLoader('Poppins');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    poppins.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
  }
  await poppins.load();

  final symbols = FontLoader(
    'packages/material_symbols_icons/MaterialSymbolsOutlined',
  )..addFont(
      rootBundle.load(
        'packages/material_symbols_icons/lib/fonts/MaterialSymbolsOutlined.ttf',
      ),
    );
  await symbols.load();
}
