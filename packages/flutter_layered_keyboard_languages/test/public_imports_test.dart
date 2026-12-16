import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the package builds only on the core public library', () {
    const core =
        'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
    final violations = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      if (source.contains('@internal')) {
        violations.add('${file.path} uses an @internal member');
      }
      for (final line in source.split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ') && !trimmed.startsWith('export ')) {
          continue;
        }
        final match = RegExp(r'''['"]([^'"]+)['"]''').firstMatch(trimmed);
        final uri = match?.group(1);
        if (uri == null) continue;
        if (uri.contains('flutter_layered_keyboard/src/')) {
          violations.add('${file.path} imports the core source: $uri');
        } else if (uri.startsWith('package:flutter_layered_keyboard/') &&
            uri != core) {
          violations.add('${file.path} imports a non-public library: $uri');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
