import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Production builds must not log. The project's rule is that every `debugPrint` / `print` sits
/// behind `if (kDebugMode)` (release builds then drop the call). This fails if a new one does not.
void main() {
  test('every debugPrint / print in lib/ is behind kDebugMode', () {
    final call = RegExp(r'(?<![\w.])(debugPrint|print)\(');
    final offenders = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//') || !call.hasMatch(line)) continue;
        final from = i < 3 ? 0 : i - 3;
        final context = lines.sublist(from, i + 1).join('\n');
        if (!context.contains('kDebugMode')) {
          offenders.add('${f.path}:${i + 1}  ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'wrap these in `if (kDebugMode)` (and never log emails, phones, tokens or codes):\n'
            '${offenders.join('\n')}');
  });
}
