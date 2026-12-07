import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_layered_keyboard/src/layout/rows_layout_builder.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = KeyDefinition(
  action: KeyboardAction.character('a'),
  label: 'a',
  id: KeyId('dup'),
  flex: 2,
);
const _b = KeyDefinition(
  action: KeyboardAction.character('b'),
  label: 'b',
  id: KeyId('dup'),
  flex: 3,
);
const _c = KeyDefinition(action: KeyboardAction.character('c'), label: 'c');

KeyboardKeymap _customKeymap() => const KeyboardKeymap(
  name: 'custom',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      rows: [
        [_a, KeyDefinition.spacer(flex: 1), _b],
        [_c],
      ],
    ),
  },
);

/// The metrics the keyboard derives at [width], mirroring its own scaling.
LayoutMetrics _metrics({
  double width = 400,
  double? height,
  double? bodyUnits,
}) {
  final scale = (width / 400).clamp(0.85, 1.4);
  return keyboardBodyMetrics(
    width: width,
    theme: KeyboardThemes.gboardLight.scaled(scale),
    scaleFactor: scale,
    height: height,
    bodyUnits: bodyUnits,
  );
}

Future<LayeredKeyboardController> _pumpKeyboard(
  WidgetTester tester,
  KeyboardKeymap keymap, {
  double width = 400,
  double? height,
  int? rowCount,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardThemes.gboardLight,
              feedback: KeyboardFeedback.none,
              height: height,
              rowCount: rowCount,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// Asserts that every rendered key sits exactly where the resolver puts it.
void _expectRenderedMatchesResolver(
  WidgetTester tester,
  KeyboardLayer layer,
  LayoutMetrics metrics,
) {
  final rows = buildRowsLayout(layer.name, layer.rows);
  final expected = resolveLayoutFully(rows.layout, metrics);

  final body = find.byKey(const ValueKey('layered-keyboard-body'));
  final origin = tester.getTopLeft(body);
  final elements = find.byType(LayeredKeyboardKey).evaluate().toList();
  expect(elements, hasLength(rows.layout.keyIds.length));

  var index = 0;
  for (final id in rows.layout.keyIds) {
    final element = elements[index++];
    final key = element.widget as LayeredKeyboardKey;
    expect(
      key.definition,
      same(rows.keys[id]),
      reason: 'the widget of ${id.value} shows its binding',
    );

    final box = element.renderObject! as RenderBox;
    final actual = (box.localToGlobal(Offset.zero) - origin) & box.size;
    final wanted = expected.geometry[id]!.hitBounds;
    final reason = id.value;
    expect(
      actual.left,
      moreOrLessEquals(wanted.left, epsilon: 0.001),
      reason: '$reason left',
    );
    expect(
      actual.top,
      moreOrLessEquals(wanted.top, epsilon: 0.001),
      reason: '$reason top',
    );
    expect(
      actual.width,
      moreOrLessEquals(wanted.width, epsilon: 0.001),
      reason: '$reason width',
    );
    expect(
      actual.height,
      moreOrLessEquals(wanted.height, epsilon: 0.001),
      reason: '$reason height',
    );
  }

  final bodySize = tester.getSize(body);
  expect(bodySize.width, moreOrLessEquals(expected.size.width, epsilon: 0.001));
  expect(
    bodySize.height,
    moreOrLessEquals(expected.size.height, epsilon: 0.001),
  );
}

void main() {
  testWidgets('keys render at the rectangles of spacers, uneven flex and a '
      'repeated id', (tester) async {
    final keymap = _customKeymap();
    await _pumpKeyboard(tester, keymap);

    _expectRenderedMatchesResolver(tester, keymap.defaultLayer, _metrics());

    // Both keys of the repeated id are there, each with its own slot.
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    expect(
      tester.getCenter(find.text('a')).dx,
      lessThan(tester.getCenter(find.text('b')).dx),
    );
  });

  testWidgets('an explicit height sets the unit', (tester) async {
    final keymap = UsEnKeymap.defaultKeymap;
    await _pumpKeyboard(tester, keymap, height: 300);

    _expectRenderedMatchesResolver(
      tester,
      keymap.defaultLayer,
      _metrics(height: 300),
    );
  });

  testWidgets('rowCount fixes the height in units', (tester) async {
    final keymap = UsEnKeymap.defaultKeymap;
    await _pumpKeyboard(tester, keymap, rowCount: 6);

    _expectRenderedMatchesResolver(
      tester,
      keymap.defaultLayer,
      _metrics(bodyUnits: 6),
    );
  });

  testWidgets('rowCount keeps the height when the layer changes', (
    tester,
  ) async {
    final keymap = UsEnKeymap.defaultKeymap;
    final controller = await _pumpKeyboard(tester, keymap, rowCount: 6);
    final body = find.byKey(const ValueKey('layered-keyboard-body'));
    final before = tester.getSize(body).height;

    controller.switchLayer('symbols');
    await tester.pumpAndSettle();

    expect(controller.currentLayerName, 'symbols');
    expect(tester.getSize(body).height, before);
  });

  testWidgets('a rebuild keeps keys, a width change relayouts them', (
    tester,
  ) async {
    final keymap = UsEnKeymap.defaultKeymap;
    await _pumpKeyboard(tester, keymap);
    final firstElement = find.byType(LayeredKeyboardKey).evaluate().first;
    final firstRect = tester.getRect(find.byType(LayeredKeyboardKey).first);

    await _pumpKeyboard(tester, keymap);
    expect(
      find.byType(LayeredKeyboardKey).evaluate().first,
      same(firstElement),
    );
    final rebuiltRect = tester.getRect(find.byType(LayeredKeyboardKey).first);
    expect(rebuiltRect.left, moreOrLessEquals(firstRect.left, epsilon: 0.001));
    expect(rebuiltRect.top, moreOrLessEquals(firstRect.top, epsilon: 0.001));
    expect(
      rebuiltRect.width,
      moreOrLessEquals(firstRect.width, epsilon: 0.001),
    );

    await _pumpKeyboard(tester, keymap, width: 500);
    _expectRenderedMatchesResolver(
      tester,
      keymap.defaultLayer,
      _metrics(width: 500),
    );
  });

  test('the body delegate relayouts only when the geometry changes', () {
    final layout = buildRowsLayout('two', const [
      [_a, _b],
    ]).layout;
    final first = resolveLayoutFully(layout, _metrics());
    final wider = resolveLayoutFully(layout, _metrics(width: 500));

    final delegate = KeyboardBodyLayout(first.geometry);
    expect(
      delegate.shouldRelayout(KeyboardBodyLayout(first.geometry)),
      isFalse,
    );
    expect(delegate.shouldRelayout(KeyboardBodyLayout(wider.geometry)), isTrue);
  });
}
