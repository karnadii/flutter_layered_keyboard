import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the library needs no design system or math renderer', () {
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final packages = {
      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart')))
        for (final match in directive.allMatches(file.readAsStringSync()))
          if (match[1]!.startsWith('package:')) match[1]!.split('/').first,
    };

    expect(packages, {
      'package:flutter',
      'package:collection',
      'package:material_symbols_icons',
    });
  });
}
