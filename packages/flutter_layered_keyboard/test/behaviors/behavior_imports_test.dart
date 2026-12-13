import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('behaviors/ imports only dart, flutter and the main library', () {
    final directory = Directory('lib/src/behaviors');
    expect(directory.existsSync(), isTrue);
    final files =
        directory
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files.map((file) => file.uri.pathSegments.last), [
      'key_behavior.dart',
      'mod_morph_behavior.dart',
      'tap_dance_behavior.dart',
    ]);

    final directives = RegExp(
      r"^\s*(?:import|export)\s+'([^']+)'",
      multiLine: true,
    );
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final match in directives.allMatches(source)) {
        final uri = match.group(1)!;
        final allowed =
            uri.startsWith('dart:') ||
            uri.startsWith('package:flutter/') ||
            uri ==
                'package:flutter_layered_keyboard/'
                    'flutter_layered_keyboard.dart';
        expect(
          allowed,
          isTrue,
          reason: '${file.path} imports $uri, which a host cannot',
        );
      }
      expect(source, isNot(contains('/src/')));
    }
  });
}
