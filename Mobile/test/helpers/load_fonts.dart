import 'package:flutter/services.dart';

/// Loads the real brand fonts into the test engine so widget tests and
/// golden images render with Poppins and the Material Symbols icon font
/// instead of the blocky default test font.
Future<void> loadBrandFonts() async {
  final poppins = FontLoader('Poppins');
  for (final weight in ['Bold', 'ExtraBold']) {
    poppins.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
  }
  await poppins.load();

  final anton = FontLoader('Anton')
    ..addFont(rootBundle.load('assets/fonts/Anton-Regular.ttf'));
  await anton.load();

  final inter = FontLoader('Inter');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  }
  await inter.load();

  final mono = FontLoader('JetBrainsMono');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    mono.addFont(rootBundle.load('assets/fonts/JetBrainsMono-$weight.ttf'));
  }
  await mono.load();

  final symbols = FontLoader(
    'packages/material_symbols_icons/MaterialSymbolsOutlined',
  )..addFont(
      rootBundle.load(
        'packages/material_symbols_icons/lib/fonts/MaterialSymbolsOutlined.ttf',
      ),
    );
  await symbols.load();
}
