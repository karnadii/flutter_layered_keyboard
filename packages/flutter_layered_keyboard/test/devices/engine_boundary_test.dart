import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Annotations only, and pure Dart as well.
const _meta = 'package:meta/meta.dart';

void main() {
  test('the engines are pure Dart without Flutter', () {
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    const allowed = {'dart:core', 'dart:math', 'dart:async'};
    final files = Directory('lib/src/devices/engines')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

    expect(files, isNotEmpty);

    for (final file in files) {
      for (final match in directive.allMatches(file.readAsStringSync())) {
        final uri = match[1]!;
        final isCollection =
            uri == 'package:collection' ||
            uri.startsWith('package:collection/');
        expect(
          allowed.contains(uri) || isCollection || uri == _meta,
          isTrue,
          reason: '${file.path} must not import $uri',
        );
      }
    }
  });
}
