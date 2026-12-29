// A keyboard too small for its key spacing still lays out: its keys get the
// spacing that fits.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// The L of an ISO Enter, from the doc comment of PolygonKeyShape.
const _isoEnter = KeyShape.polygon([
  Offset(0.35, 0),
  Offset(1, 0),
  Offset(1, 1),
  Offset(0, 1),
  Offset(0, 0.5),
  Offset(0.35, 0.5),
]);

Keymap _keymap(LayoutNode node, Map<String, KeyBinding> bindings) => Keymap(
  name: 'small',
  layers: [KeyboardLayer(name: 'a', bindings: bindings)],
  layouts: [KeyboardLayout('a', node)],
);

Keymap _oneKey(KeyShape shape) => _keymap(
  CanvasNode(
    width: 1.5,
    height: 2,
    children: [
      CanvasChild(
        KeySlot('enter', shape: shape),
        x: 0,
        y: 0,
        width: 1.5,
        height: 2,
      ),
    ],
  ),
  const {'enter': KeyBinding.enter()},
);

Future<Object?> _pumpAt(
  WidgetTester tester,
  Keymap keymap,
  double width,
) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      builder: (context, _) => Overlay.wrap(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: width,
            child: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      ),
    ),
  );
  return tester.takeException();
}

void main() {
  // The control: the same key with a shape that is not spaced by outline.
  for (final width in [400.0, 10.0, 0.0]) {
    testWidgets('an elliptic key is laid out at width $width', (tester) async {
      final error = await _pumpAt(
        tester,
        _oneKey(const KeyShape.ellipse()),
        width,
      );
      expect(error, isNull);
    });
    testWidgets('a polygon key is laid out at width $width', (tester) async {
      final error = await _pumpAt(tester, _oneKey(_isoEnter), width);
      expect(error, isNull);
    });
    testWidgets('a D-pad group is laid out at width $width', (tester) async {
      final error = await _pumpAt(
        tester,
        _keymap(KeyGroups.dPad(id: 'pad'), {
          'pad.up': const KeyBinding(action: KeyboardAction.arrowUp()),
          'pad.right': const KeyBinding(action: KeyboardAction.arrowRight()),
          'pad.down': const KeyBinding(action: KeyboardAction.arrowDown()),
          'pad.left': const KeyBinding(action: KeyboardAction.arrowLeft()),
        }),
        width,
      );
      expect(error, isNull);
    });
  }
}
