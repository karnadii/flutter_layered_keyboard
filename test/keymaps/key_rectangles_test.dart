import 'dart:convert';
import 'dart:io';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The key area widths the layout is recorded at.
const _widths = <double>[320, 400, 800];

/// Where the recorded rectangles live.
const _recordedPath = 'test/goldens/key_rectangles.json';

final _keymaps = <String, KeyboardKeymap>{
  'us_en': UsEnKeymap.defaultKeymap,
  'email': EmailKeymap.defaultKeymap,
  'url': UrlKeymap.defaultKeymap,
  'password': PasswordKeymap.defaultKeymap,
  'digit_pad': DigitPadKeymap.defaultKeymap,
  'phone': PhoneKeymap.defaultKeymap,
  'date_time': DateTimeKeymap.defaultKeymap,
  'numeric': NumericKeymap.defaultKeymap,
  'numeric_decimal': NumericKeymap.decimalKeymap,
  'numeric_signed': NumericKeymap.signedKeymap,
  'calculator': CalculatorKeymap.defaultKeymap,
  'programmer': ProgrammerKeymap.defaultKeymap,
  'navigation': NavigationKeymap.defaultKeymap,
};

void main() {
  testWidgets('every built-in key keeps its position and size', (tester) async {
    final recorded = <String, Map<String, Map<String, Map<String, String>>>>{};

    for (final entry in _keymaps.entries) {
      final keymap = entry.value;
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      final byWidth = <String, Map<String, Map<String, String>>>{};
      for (final width in _widths) {
        await tester.pumpWidget(_app(width, controller));
        await tester.pump();

        final byLayer = <String, Map<String, String>>{};
        for (final layerName in keymap.layers.keys) {
          controller.switchLayer(layerName);
          await tester.pump();
          byLayer[layerName] = _recordLayer(
            tester,
            keymap.layers[layerName]!,
            reason: '${entry.key} "$layerName" at $width',
          );
        }
        byWidth[width.toInt().toString()] = byLayer;
      }
      recorded[entry.key] = byWidth;
    }

    final file = File(_recordedPath);
    if (autoUpdateGoldenFiles) {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(recorded)}\n',
        );
      return;
    }

    expect(
      file.existsSync(),
      isTrue,
      reason: 'Run flutter test --update-goldens to create $_recordedPath',
    );
    final expected =
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    _expectSameLayout(expected, recorded);
  });
}

Widget _app(double width, LayeredKeyboardController controller) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: LayeredKeyboard(
            controller: controller,
            feedback: KeyboardFeedback.none,
          ),
        ),
      ),
    ),
  );
}

/// Records each slot of [layer] as `left,top,width,height` from the keyboard's
/// top-left corner, or `spacer` for a slot that draws nothing.
Map<String, String> _recordLayer(
  WidgetTester tester,
  KeyboardLayer layer, {
  required String reason,
}) {
  final origin = tester.getTopLeft(
    find.byKey(const ValueKey('layered-keyboard-body')),
  );
  final keys = find.byType(LayeredKeyboardKey).evaluate().toList();
  var next = 0;
  final recorded = <String, String>{};

  for (var row = 0; row < layer.rows.length; row++) {
    for (var col = 0; col < layer.rows[row].length; col++) {
      final slot = '${row + 1},${col + 1}';
      if (layer.rows[row][col].action is SpacerAction) {
        recorded[slot] = 'spacer';
        continue;
      }
      expect(
        next,
        lessThan(keys.length),
        reason: '$reason: no key for slot $slot',
      );
      final box = keys[next++].renderObject! as RenderBox;
      final rect = (box.localToGlobal(Offset.zero) - origin) & box.size;
      recorded[slot] =
          '${_round(rect.left)},${_round(rect.top)},'
          '${_round(rect.width)},${_round(rect.height)}';
    }
  }
  expect(
    next,
    keys.length,
    reason: '$reason: ${keys.length - next} key(s) not in the layer data',
  );
  return recorded;
}

/// Rounds to a tenth of a pixel, far below any visible difference, so that
/// floating-point noise cannot fail the test.
String _round(double value) => ((value * 10).round() / 10).toStringAsFixed(1);

void _expectSameLayout(
  Map<String, dynamic> expected,
  Map<String, Map<String, Map<String, Map<String, String>>>> actual,
) {
  final differences = <String>[];
  for (final keymapEntry in actual.entries) {
    final expectedWidths = expected[keymapEntry.key] as Map<String, dynamic>?;
    if (expectedWidths == null) {
      differences.add('${keymapEntry.key}: not recorded');
      continue;
    }
    for (final widthEntry in keymapEntry.value.entries) {
      final expectedLayers =
          expectedWidths[widthEntry.key] as Map<String, dynamic>?;
      if (expectedLayers == null) {
        differences.add(
          '${keymapEntry.key} at ${widthEntry.key}: not recorded',
        );
        continue;
      }
      for (final layerEntry in widthEntry.value.entries) {
        final expectedSlots =
            expectedLayers[layerEntry.key] as Map<String, dynamic>?;
        if (expectedSlots == null) {
          differences.add(
            '${keymapEntry.key} at ${widthEntry.key} '
            '"${layerEntry.key}": not recorded',
          );
          continue;
        }
        for (final slotEntry in layerEntry.value.entries) {
          final wanted = expectedSlots[slotEntry.key] as String?;
          if (wanted != slotEntry.value) {
            differences.add(
              '${keymapEntry.key} at ${widthEntry.key} "${layerEntry.key}" '
              'slot ${slotEntry.key}: expected $wanted, '
              'got ${slotEntry.value}',
            );
          }
        }
        for (final slot in expectedSlots.keys) {
          if (!layerEntry.value.containsKey(slot)) {
            differences.add(
              '${keymapEntry.key} at ${widthEntry.key} "${layerEntry.key}" '
              'slot $slot: missing',
            );
          }
        }
      }
    }
  }
  expect(
    differences,
    isEmpty,
    reason:
        'The key layout changed:\n${differences.join('\n')}\n'
        'If the change is intended, run flutter test --update-goldens.',
  );
}
