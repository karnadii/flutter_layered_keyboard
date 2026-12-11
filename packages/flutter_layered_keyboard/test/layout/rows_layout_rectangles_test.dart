import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Brightness, Size;

import 'package:flutter/foundation.dart'
    show
        TargetPlatform,
        debugDefaultTargetPlatformOverride,
        defaultTargetPlatform;
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

/// The key area widths the layout is recorded at.
const _widths = <double>[320, 400, 800];

/// Where the recorded layout lives.
const _recordedPath = 'test/goldens/key_rectangles.json';

final _keymaps = <String, KeyboardKeymap>{
  'us_en': UsEnKeymap.defaultKeymap,
  'email': EmailKeymap.defaultKeymap,
  'url': UrlKeymap.defaultKeymap,
  'password': PasswordKeymap.defaultKeymap,
  'digit_pad': DigitPadKeymap.defaultKeymap,
  'phone': PhoneKeymap.defaultKeymap,
  'keypad_text': KeypadTextKeymap.defaultKeymap,
  'date_time': DateTimeKeymap.defaultKeymap,
  'numeric': NumericKeymap.defaultKeymap,
  'numeric_decimal': NumericKeymap.decimalKeymap,
  'numeric_signed': NumericKeymap.signedKeymap,
  'calculator': CalculatorKeymap.defaultKeymap,
  'programmer': ProgrammerKeymap.defaultKeymap,
  'navigation': NavigationKeymap.defaultKeymap,
};

void main() {
  setUp(() {
    // The recording used the default Android theme, which is materialLight.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('rows-built layouts reproduce the recorded key rectangles', () {
    final recorded =
        jsonDecode(File(_recordedPath).readAsStringSync())
            as Map<String, dynamic>;
    final differences = <String>[];

    for (final entry in _keymaps.entries) {
      final keymap = entry.value;
      for (final width in _widths) {
        final scale = (width / 400).clamp(0.85, 1.4);
        final theme = KeyboardThemes.forPlatform(
          defaultTargetPlatform,
          Brightness.light,
        ).scaled(scale);
        final unitHeight = theme.keyHeight * scale;
        final gap = Size(
          theme.effectiveHorizontalKeySpacing,
          theme.effectiveVerticalKeySpacing,
        );
        final keyboardPadding = theme.keyboardPadding;
        final padding = EdgeInsets.fromLTRB(
          keyboardPadding.left * scale + gap.width / 2,
          keyboardPadding.top * scale,
          keyboardPadding.right * scale + gap.width / 2,
          keyboardPadding.bottom * scale,
        );

        for (final layerName in keymap.layers.keys) {
          final layer = keymap.layers[layerName]!;
          final layout = keymap.layoutFor(layer.layoutId)!;
          // Layers written as a plain tree of rows are checked slot by slot;
          // the widget golden test covers custom layouts such as the numbers
          // pad with its scroll strip.
          if (!_isPlainRows(layout)) continue;
          final metrics = LayoutMetrics(
            width: width,
            unitHeight: unitHeight,
            keyGap: gap,
            padding: padding,
          );
          final geometry = resolveLayout(layout, metrics);
          final size = resolveLayoutSize(layout, metrics);
          final expected =
              recorded[entry.key][width.toInt().toString()][layerName]
                  as Map<String, dynamic>;
          final path = '${entry.key}/${width.toInt()}/$layerName';

          final expectedBody = expected['__body__'] as String;
          final actualBody = '${_round(size.width)},${_round(size.height)}';
          if (actualBody != expectedBody) {
            differences.add(
              '$path/__body__: expected $expectedBody, '
              'got $actualBody',
            );
          }

          var next = 0;
          final rows = layout.root as ColumnNode;
          for (var row = 0; row < rows.children.length; row++) {
            final cells = (rows.children[row].node as RowNode).children;
            for (var column = 0; column < cells.length; column++) {
              final slot = '${row + 1},${column + 1}';
              final recordedSlot = expected[slot] as String;
              if (recordedSlot == 'spacer') continue;
              final cell = cells[column].node;
              if (cell is Gap) continue;
              next++;
              final keyId = (cell as KeySlot).id;
              final hitBounds = geometry[keyId]!.hitBounds;
              final actual =
                  '${_round(hitBounds.left)},${_round(hitBounds.top)},'
                  '${_round(hitBounds.width)},${_round(hitBounds.height)}';
              final expectedRect = recordedSlot.split(' ').first;
              if (actual != expectedRect) {
                differences.add(
                  '$path/$slot (${keyId.value}): '
                  'expected $expectedRect, got $actual',
                );
              }
            }
          }
          if (next != geometry.length) {
            differences.add(
              '$path: ${geometry.length - next} key(s) not in the layer data',
            );
          }
        }
      }
    }

    expect(
      differences,
      isEmpty,
      reason:
          'Resolved rectangles differ from $_recordedPath:\n'
          '${differences.take(40).join('\n')}',
    );
  });
}

/// Rounds to a tenth of a pixel, as the recording does.
String _round(double value) => ((value * 10).round() / 10).toStringAsFixed(1);

/// Whether [layout] is a column of rows of plain key slots and gaps.
bool _isPlainRows(KeyboardLayout layout) {
  final root = layout.root;
  if (root is! ColumnNode) return false;
  for (final row in root.children) {
    final node = row.node;
    if (node is! RowNode) return false;
    for (final cell in node.children) {
      if (cell.node is! KeySlot && cell.node is! Gap) return false;
    }
  }
  return true;
}
