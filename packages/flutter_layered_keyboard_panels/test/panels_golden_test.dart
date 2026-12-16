import 'dart:typed_data';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Allows minor cross-platform font anti-aliasing differences (e.g. macOS vs
/// Linux Skia) while still failing on real visual or layout regressions.
class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile, {required this.threshold});

  final double threshold;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (!result.passed && result.diffPercent <= threshold) {
      return true;
    }
    if (!result.passed) {
      final error = await generateFailureOutput(result, golden, basedir);
      throw FlutterError(error);
    }
    return true;
  }
}

void main() {
  const surfaceSize = Size(400, 400);
  late GoldenFileComparator previousComparator;

  setUpAll(() {
    previousComparator = goldenFileComparator;
    goldenFileComparator = _TolerantGoldenComparator(
      Uri.file('test/panels_golden_test.dart'),
      threshold: 0.015,
    );
  });

  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  Future<LayeredKeyboardController> pumpKeyboard(
    WidgetTester tester, {
    KeyboardTheme? theme,
    double? height,
    Map<String, KeyboardPanel> panels = const {},
  }) async {
    final c = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(c.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: surfaceSize,
              child: LayeredKeyboard(
                controller: c,
                theme: theme,
                sizing: KeyboardSizing.stretched(height: height),
                panels: panels,
                behavior: const KeyboardBehavior(showPressPopups: false),
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  for (final (name, theme) in [
    ('light', KeyboardTheme.materialLight),
    ('dark', KeyboardTheme.materialDark),
  ]) {
    for (final mode in ['normal', 'edit', 'off']) {
      testWidgets('clipboard panel $name $mode golden', (tester) async {
        final clipboard = ClipboardPanelController()
          ..add('A pinned note about the trip')
          ..add('first line\nsecond line\nthird line\nfourth line')
          ..add('short');
        addTearDown(clipboard.dispose);
        clipboard.pin(clipboard.entries.last);
        if (mode == 'off') clipboard.isEnabled = false;

        final controller = await pumpKeyboard(
          tester,
          theme: theme,
          height: surfaceSize.height,
          panels: ClipboardPanel.panels(controller: clipboard),
        );
        controller.panels.open(KeyboardPanelIds.clipboard);
        await tester.pumpAndSettle();
        if (mode == 'edit') {
          await tester.longPress(find.text('short'));
          await tester.pumpAndSettle();
        }
        final suffix = mode == 'normal' ? '' : '_$mode';
        await expectLater(
          find.byType(LayeredKeyboard),
          matchesGoldenFile(
            'goldens/layered_keyboard_clipboard_$name$suffix.png',
          ),
        );
      });
    }
  }

  for (final (name, theme) in [
    ('light', KeyboardTheme.materialLight),
    ('dark', KeyboardTheme.materialDark),
  ]) {
    testWidgets('text editing panel $name golden', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        theme: theme,
        height: surfaceSize.height,
        panels: TextEditingPanel.panels(),
      );
      controller.panels.open(KeyboardPanelIds.textEditing);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile('goldens/layered_keyboard_text_editing_$name.png'),
      );
    });
  }

  for (final (name, theme) in [
    ('light', KeyboardTheme.materialLight),
    ('dark', KeyboardTheme.materialDark),
  ]) {
    testWidgets('menu panel $name golden', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        theme: theme,
        height: surfaceSize.height,
        panels: MenuPanel.panels(),
      );
      controller.panels.open(KeyboardPanelIds.menu);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile('goldens/layered_keyboard_menu_$name.png'),
      );
    });
  }

  testWidgets('menu panel short height golden', (tester) async {
    // A short keyboard cuts nothing: rows shrink to the height the
    // panel actually has, dots included.
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardTheme.materialDark,
      height: 260,
      panels: MenuPanel.panels(),
    );
    controller.panels.open(KeyboardPanelIds.menu);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('goldens/layered_keyboard_menu_short.png'),
    );
  });
}
