import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_layered_keyboard/src/layout/rows_layout_builder.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = KeyBinding(
  action: KeyboardAction.character('a'),
  label: 'a',
  id: KeyId('dup'),
);
const _b = KeyBinding(
  action: KeyboardAction.character('b'),
  label: 'b',
  id: KeyId('dup'),
);
const _c = KeyBinding(action: KeyboardAction.character('c'), label: 'c');

KeyboardKeymap _customKeymap() => KeyboardKeymap(
  name: 'custom',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer.rows('default', [
      [const RowSpan(_a, 2), const RowGap(), const RowSpan(_b, 3)],
      [_c],
    ]),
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
    theme: KeyboardThemes.materialLight.scaled(scale),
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
  double? bodyUnits,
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
              theme: KeyboardThemes.materialLight,
              feedback: KeyboardFeedback.none,
              height: height,
              bodyUnits: bodyUnits,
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
  final layout = layer.layout!;
  final expected = resolveLayoutFully(layout, metrics);

  final body = find.byKey(const ValueKey('layered-keyboard-body'));
  final origin = tester.getTopLeft(body);
  final elements = find.byType(LayeredKeyboardKey).evaluate().toList();
  final ids = layout.keyIds.where(layer.bindings.containsKey).toList();
  expect(elements, hasLength(ids.length));

  var index = 0;
  for (final id in ids) {
    final element = elements[index++];
    final key = element.widget as LayeredKeyboardKey;
    expect(
      key.definition,
      same(layer.bindings[id]),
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

  testWidgets('bodyUnits fixes the height in units', (tester) async {
    final keymap = UsEnKeymap.defaultKeymap;
    await _pumpKeyboard(tester, keymap, bodyUnits: 6);

    _expectRenderedMatchesResolver(
      tester,
      keymap.defaultLayer,
      _metrics(bodyUnits: 6),
    );
  });

  testWidgets('bodyUnits keeps the height when the layer changes', (
    tester,
  ) async {
    final keymap = UsEnKeymap.defaultKeymap;
    final controller = await _pumpKeyboard(tester, keymap, bodyUnits: 6);
    final body = find.byKey(const ValueKey('layered-keyboard-body'));
    final before = tester.getSize(body).height;

    controller.switchLayer('symbols');
    await tester.pumpAndSettle();

    expect(controller.currentLayerName, 'symbols');
    expect(tester.getSize(body).height, before);
  });

  group('a layout taller than bodyUnits', () {
    KeyboardLayer layer(String name, int rows) => KeyboardLayer.rows(name, [
      for (var row = 0; row < rows; row++) [KeyBinding.char('$row')],
    ]);
    final keymap = KeyboardKeymap(
      name: 'rows',
      defaultLayerName: 'short',
      layers: {'short': layer('short', 2), 'tall': layer('tall', 4)},
    );
    final body = find.byKey(const ValueKey('layered-keyboard-body'));
    final keys = find.byType(LayeredKeyboardKey);

    testWidgets('keeps its key size and the keyboard grows', (tester) async {
      final controller = await _pumpKeyboard(tester, keymap, bodyUnits: 2);
      final shortBody = tester.getSize(body).height;
      final keyHeight = tester.getSize(keys.first).height;

      controller.switchLayer('tall');
      await tester.pumpAndSettle();
      expect(tester.getSize(keys.first).height, moreOrLessEquals(keyHeight));
      expect(
        tester.getSize(body).height - shortBody,
        moreOrLessEquals(keyHeight * 2),
      );

      controller.switchLayer('short');
      await tester.pumpAndSettle();
      expect(tester.getSize(body).height, moreOrLessEquals(shortBody));
    });

    testWidgets('eases to its height with the lower rows fixed', (
      tester,
    ) async {
      final controller = await _pumpKeyboard(tester, keymap, bodyUnits: 2);
      double height() => tester.getSize(body).height;
      double lastKeyFromBottom() =>
          tester.getRect(body).bottom - tester.getRect(keys.last).bottom;
      final short = height();
      final margin = lastKeyFromBottom();

      controller.switchLayer('tall');
      await tester.pump();
      expect(height(), moreOrLessEquals(short));
      await tester.pump(const Duration(milliseconds: 60));
      final middle = height();
      expect(middle, greaterThan(short));
      expect(lastKeyFromBottom(), moreOrLessEquals(margin));

      // Turning back half way starts from the height on screen.
      controller.switchLayer('short');
      await tester.pump();
      expect(height(), moreOrLessEquals(middle));
      await tester.pumpAndSettle();
      expect(height(), moreOrLessEquals(short));
    });

    testWidgets('changes height at once with reduced motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final controller = await _pumpKeyboard(tester, keymap, bodyUnits: 2);
      controller.switchLayer('tall');
      await tester.pump();
      final height = tester.getSize(body).height;
      await tester.pumpAndSettle();
      expect(tester.getSize(body).height, height);
    });

    testWidgets('is squeezed only by an exact height', (tester) async {
      final controller = await _pumpKeyboard(tester, keymap, height: 120);
      controller.switchLayer('tall');
      await tester.pumpAndSettle();
      expect(tester.getSize(body).height, 120);
    });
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
