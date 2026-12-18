import 'dart:convert';
import 'dart:io';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The key area widths the layout is recorded at.
const _widths = <double>[320, 400, 800];

/// Where the recorded layout lives.
const _recordedPath = 'test/goldens/key_rectangles.json';

final _keymaps = <String, Keymap>{
  'indonesian': KeyboardLanguages.indonesian.resolvedTextKeymap!,
  'spanish': KeyboardLanguages.spanish.resolvedTextKeymap!,
  'french': KeyboardLanguages.french.resolvedTextKeymap!,
  'german': KeyboardLanguages.german.resolvedTextKeymap!,
  'portuguese': KeyboardLanguages.portuguese.resolvedTextKeymap!,
  'arabic': KeyboardLanguages.arabic.resolvedTextKeymap!,
  'korean': KeyboardLanguages.korean.resolvedTextKeymap!,
  'russian': KeyboardLanguages.russian.resolvedTextKeymap!,
  'ukrainian': KeyboardLanguages.ukrainian.resolvedTextKeymap!,
  'greek': KeyboardLanguages.greek.resolvedTextKeymap!,
  'hebrew': KeyboardLanguages.hebrew.resolvedTextKeymap!,
  'turkish': KeyboardLanguages.turkish.resolvedTextKeymap!,
  'polish': KeyboardLanguages.polish.resolvedTextKeymap!,
  'persian': KeyboardLanguages.persian.resolvedTextKeymap!,
  'urdu': KeyboardLanguages.urdu.resolvedTextKeymap!,
  'vietnamese': KeyboardLanguages.vietnamese.resolvedTextKeymap!,
  'japanese': KeyboardLanguages.japanese.resolvedTextKeymap!,
  'hindi': KeyboardLanguages.hindi.resolvedTextKeymap!,
  'bengali': KeyboardLanguages.bengali.resolvedTextKeymap!,
  'tamil': KeyboardLanguages.tamil.resolvedTextKeymap!,
  'telugu': KeyboardLanguages.telugu.resolvedTextKeymap!,
  'thai': KeyboardLanguages.thai.resolvedTextKeymap!,
  'lao': KeyboardLanguages.lao.resolvedTextKeymap!,
  'khmer': KeyboardLanguages.khmer.resolvedTextKeymap!,
  'burmese': KeyboardLanguages.burmese.resolvedTextKeymap!,
  'chinese': KeyboardLanguages.chinese.resolvedTextKeymap!,
  'malay': KeyboardLanguages.malay.resolvedTextKeymap!,
  'filipino': KeyboardLanguages.filipino.resolvedTextKeymap!,
  'marathi': KeyboardLanguages.marathi.resolvedTextKeymap!,
  'swahili': KeyboardLanguages.swahili.resolvedTextKeymap!,
  'hausa': KeyboardLanguages.hausa.resolvedTextKeymap!,
  'punjabi': KeyboardLanguages.punjabi.resolvedTextKeymap!,
  'italian': KeyboardLanguages.italian.resolvedTextKeymap!,
  'sundanese': KeyboardLanguages.sundanese.resolvedTextKeymap!,
  'javanese': KeyboardLanguages.javanese.resolvedTextKeymap!,
  'balinese': KeyboardLanguages.balinese.resolvedTextKeymap!,
};

void main() {
  // Records the touch rectangle of every slot, from the keyboard body's
  // top-left corner, with the key it resolves to. It covers hit targets and
  // the body size, not the painted keycap or the space between keys. Layers are
  // recorded one at a time as base layers, not as composed stacks.
  testWidgets('every language key keeps its position, size and action', (
    tester,
  ) async {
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
        for (final layerName in keymap.layerNames) {
          controller.switchLayer(layerName);
          await tester.pumpAndSettle();
          expect(
            controller.currentLayerName,
            layerName,
            reason: '${entry.key} at $width did not switch to $layerName',
          );
          byLayer[layerName] = _recordLayer(
            tester,
            keymap,
            keymap.layer(layerName)!,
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
    final differences = <String>[];
    _compare(expected, recorded, '', differences);
    expect(
      differences,
      isEmpty,
      reason:
          'The key layout changed:\n${differences.join('\n')}\n'
          'If the change is intended, run flutter test --update-goldens.',
    );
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

/// Records the body size and each slot of [layer] as
/// `left,top,width,height action`, or `spacer` for a slot that draws nothing.
///
/// A layer built from plain rows keeps its positional slot names. Any other
/// layout, such as the US English numbers pad with its scroll strip, records
/// each key by id instead.
Map<String, String> _recordLayer(
  WidgetTester tester,
  Keymap keymap,
  KeyboardLayer layer, {
  required String reason,
}) {
  final body = find.byKey(const ValueKey('layered-keyboard-body'));
  final origin = tester.getTopLeft(body);
  final bodySize = tester.getSize(body);
  final keys = find.byType(LayeredKeyboardKey).evaluate().toList();
  var next = 0;
  final recorded = <String, String>{
    '__body__': '${_round(bodySize.width)},${_round(bodySize.height)}',
  };

  final layout = keymap.layoutFor(layer.layoutId)!;
  final ids = layout.keyIds.toList();
  expect(
    ids.length,
    keys.length,
    reason: '$reason: ${ids.length} slot(s) but ${keys.length} key(s)',
  );

  String record() {
    final element = keys[next++];
    final box = element.renderObject! as RenderBox;
    final rect = (box.localToGlobal(Offset.zero) - origin) & box.size;
    final widget = element.widget as LayeredKeyboardKey;
    return '${_round(rect.left)},${_round(rect.top)},'
        '${_round(rect.width)},${_round(rect.height)} '
        '${_describe(widget.binding.action)}';
  }

  final root = layout.root;
  final rows = _plainRows(root);
  if (rows != null) {
    for (var row = 0; row < rows.length; row++) {
      final cells = (rows[row].node as RowNode).children;
      for (var col = 0; col < cells.length; col++) {
        final slot = '${row + 1},${col + 1}';
        if (cells[col].node is Gap) {
          recorded[slot] = 'spacer';
          continue;
        }
        expect(
          next,
          lessThan(keys.length),
          reason: '$reason: no key for slot $slot',
        );
        recorded[slot] = record();
      }
    }
  } else {
    for (final id in ids) {
      recorded['key:$id'] = record();
    }
  }
  expect(
    next,
    keys.length,
    reason: '$reason: ${keys.length - next} key(s) not in the layer data',
  );
  return recorded;
}

/// Names [action] for the record. Both sides of a hold-tap are named, since
/// the default semantic label only describes the tap.
String _describe(KeyboardAction action) => switch (action) {
  HoldTapAction(:final tap, :final hold) =>
    'lt:${_describe(tap)}/${_describe(hold)}',
  _ => action.defaultSemanticLabel,
};

/// The rows of [root] when it is a column of rows of plain slots and gaps.
List<LayoutChild>? _plainRows(LayoutNode root) {
  if (root is! ColumnNode) return null;
  for (final row in root.children) {
    final node = row.node;
    if (node is! RowNode) return null;
    for (final cell in node.children) {
      if (cell.node is! KeySlot && cell.node is! Gap) return null;
    }
  }
  return root.children;
}

/// Rounds to a tenth of a pixel, far below any visible difference, so that
/// floating-point noise cannot fail the test. A value exactly on a rounding
/// boundary could still differ between platforms.
String _round(double value) => ((value * 10).round() / 10).toStringAsFixed(1);

/// Walks [expected] and [actual] together and lists every difference, including
/// entries that exist on only one side.
void _compare(
  Object? expected,
  Object? actual,
  String path,
  List<String> differences,
) {
  if (expected is Map && actual is Map) {
    final expectedKeys = expected.keys.toSet();
    final actualKeys = actual.keys.toSet();
    for (final key in expectedKeys.difference(actualKeys)) {
      differences.add('${_join(path, key)}: missing');
    }
    for (final key in actualKeys.difference(expectedKeys)) {
      differences.add('${_join(path, key)}: unexpected');
    }
    for (final key in expectedKeys.intersection(actualKeys)) {
      _compare(expected[key], actual[key], _join(path, key), differences);
    }
    return;
  }
  if (expected != actual) {
    differences.add('$path: expected $expected, got $actual');
  }
}

String _join(String path, Object? key) => path.isEmpty ? '$key' : '$path/$key';
