import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('behaviors/ imports only files the main library exports', () {
    final lib = Directory('lib');
    final directive = RegExp(
      r"^\s*(?:import|export)\s+'([^']+)'",
      multiLine: true,
    );
    final exportDirective = RegExp(r"^\s*export\s+'([^']+)'", multiLine: true);

    String resolve(String fromPath, String uri) =>
        Uri.file(fromPath).resolve(uri).toFilePath();

    // Every file the main library exports, directly or through an exported
    // file's own exports: what a host package could import.
    final exported = <String>{};
    final queue = [File('lib/flutter_layered_keyboard.dart').absolute.path];
    while (queue.isNotEmpty) {
      final path = queue.removeLast();
      final source = File(path).readAsStringSync();
      for (final match in exportDirective.allMatches(source)) {
        final uri = match.group(1)!;
        if (uri.startsWith('package:') || uri.startsWith('dart:')) continue;
        final target = resolve(path, uri);
        if (exported.add(target)) queue.add(target);
      }
    }
    expect(exported, isNotEmpty);
    expect(lib.existsSync(), isTrue);

    final directory = Directory('lib/src/behaviors');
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

    for (final file in files) {
      final source = file.readAsStringSync();
      for (final match in directive.allMatches(source)) {
        final uri = match.group(1)!;
        if (uri.startsWith('dart:') || uri.startsWith('package:flutter/')) {
          continue;
        }
        expect(
          uri.startsWith('package:'),
          isFalse,
          reason: '${file.path} imports $uri, which a host cannot',
        );
        expect(
          exported,
          contains(resolve(file.absolute.path, uri)),
          reason:
              '${file.path} imports $uri, which the main library '
              'does not export',
        );
      }
    }
  });
}
