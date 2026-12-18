import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard_example/app_keyboard.dart';
import 'package:flutter_layered_keyboard_example/showcase_pages.dart';
import 'package:flutter_test/flutter_test.dart';

/// The page labels in the README's tables, in order.
List<String> _readmePageLabels() {
  final labels = <String>[];
  for (final line in File('README.md').readAsLinesSync()) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('|')) continue;
    final cells = trimmed.split('|').map((cell) => cell.trim()).toList();
    if (cells.length < 4) continue;
    final first = cells[1];
    if (first == 'Page' || RegExp(r'^[-: ]+$').hasMatch(first)) continue;
    labels.add(first);
  }
  return labels;
}

/// The section headings in the README, in order.
List<String> _readmeSectionLabels() {
  const prefix = '### ';
  return [
    for (final line in File('README.md').readAsLinesSync())
      if (line.startsWith(prefix)) line.substring(prefix.length).trim(),
  ];
}

void main() {
  group('the showcase guide', () {
    test('documents every page and section in the README', () {
      final settings = AppKeyboardSettings();
      addTearDown(settings.dispose);
      final pages = showcasePages(settings);

      expect(_readmePageLabels(), [for (final page in pages) page.label]);
      expect(_readmeSectionLabels(), [
        for (final section in ShowcaseSection.values) section.label,
      ]);
    });

    for (final (name, size) in <(String, Size)>[
      ('a phone', const Size(390, 844)),
      ('a wide screen', const Size(1280, 900)),
    ]) {
      testWidgets('every page builds on $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final settings = AppKeyboardSettings();
        addTearDown(settings.dispose);

        for (final page in showcasePages(settings)) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: Builder(builder: page.builder)),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester.takeException(),
            isNull,
            reason: '${page.label} at ${size.width}x${size.height}',
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      });
    }
  });
}
