import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the package builds only on the core public libraries', () {
    const core = {
      'package:flutter_layered_keyboard/flutter_layered_keyboard.dart',
      'package:flutter_layered_keyboard/panel_kit.dart',
      'package:flutter_layered_keyboard/sensor_kit.dart',
    };
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);

    final violations = <String>[];
    for (final file in files) {
      final source = file.readAsStringSync();
      if (source.contains('invalid_use_of_internal_member')) {
        violations.add('${file.path} uses an @internal member');
      }
      for (final match in directive.allMatches(source)) {
        final uri = match[1]!;
        if (uri.startsWith('package:flutter_layered_keyboard') &&
            !core.contains(uri)) {
          violations.add('${file.path} imports $uri');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
