// A combo names its keys by slot, by their own id or by what they type.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a combo of F and J works on a rows layer', (tester) async {
    final keymap = Keymap(
      name: 'combo',
      layers: [
        KeyboardLayer.rows('letters', [
          [KeyBinding.character('f'), KeyBinding.character('j')],
        ]),
      ],
      // Copied from the doc comment of KeyCombo.
      combos: const [
        KeyCombo(
          keyIds: {'f', 'j'},
          binding: KeyBinding(
            action: KeyboardAction.dismissKeyboard(),
            label: 'esc',
          ),
        ),
      ],
    );

    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    final taps = <KeyboardAction>[];
    controller.addKeyEventListener((event) {
      if (event.type == LayeredKeyboardEventType.keyTap) {
        taps.add(event.effectiveAction);
      }
    });

    controller
      ..pressKey('auto:0:0')
      ..pressKey('auto:0:1');
    await tester.pump(const Duration(milliseconds: 100));
    controller
      ..releaseKey('auto:0:0')
      ..releaseKey('auto:0:1');
    await tester.pump(const Duration(seconds: 1));

    expect(taps, [const KeyboardAction.dismissKeyboard()]);
  });

  Keymap keymap(Set<String> keyIds, {Set<String>? layerNames}) => Keymap(
    name: 'combo',
    layers: [
      KeyboardLayer.rows('letters', [
        [KeyBinding.character('f'), KeyBinding.character('j')],
      ]),
      KeyboardLayer.rows('swapped', [
        [KeyBinding.character('j'), KeyBinding.character('x')],
        [KeyBinding.character('f'), const KeyBinding.shift()],
      ]),
      KeyboardLayer.rows('symbols', [
        [KeyBinding.character('!'), const KeyBinding.transparent()],
      ]),
    ],
    combos: [
      KeyCombo(
        keyIds: keyIds,
        layerNames: layerNames,
        binding: const KeyBinding(
          action: KeyboardAction.dismissKeyboard(),
          label: 'esc',
        ),
      ),
    ],
  );

  Future<List<KeyboardAction>> press(
    WidgetTester tester,
    Keymap keymap,
    String layerName,
    List<String> slotIds,
  ) async {
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    final taps = <KeyboardAction>[];
    controller
      ..switchLayer(layerName)
      ..onTap(taps);
    slotIds.forEach(controller.pressKey);
    await tester.pump(const Duration(milliseconds: 100));
    slotIds.forEach(controller.releaseKey);
    await tester.pump(const Duration(seconds: 1));
    return taps;
  }

  const esc = [KeyboardAction.dismissKeyboard()];

  testWidgets('it goes by the keys of the layer that is shown', (tester) async {
    final map = keymap({'f', 'j'});
    expect(await press(tester, map, 'swapped', ['auto:0:0', 'auto:1:0']), esc);
    expect(
      await press(tester, map, 'swapped', ['auto:0:0', 'auto:0:1']),
      const [KeyboardAction.character('j'), KeyboardAction.character('x')],
    );
    // Nothing types f there.
    expect(
      await press(tester, map, 'symbols', ['auto:0:0', 'auto:0:1']),
      const [KeyboardAction.character('!'), KeyboardAction.noop()],
    );
  });

  testWidgets('a slot id stays at its place on every layer', (tester) async {
    final map = keymap({'auto:0:0', 'auto:0:1'});
    for (final layer in ['letters', 'swapped', 'symbols']) {
      expect(await press(tester, map, layer, ['auto:0:0', 'auto:0:1']), esc);
    }
  });

  testWidgets("a key's own id names it", (tester) async {
    final map = keymap({'f', 'shift'});
    expect(await press(tester, map, 'swapped', ['auto:1:0', 'auto:1:1']), esc);
  });

  test('a name that no key has is rejected', () {
    expect(
      () => LayeredKeyboardController(keymap: keymap({'f', 'q'})),
      throwsA(
        isA<ArgumentError>().having((e) => e.invalidValue, 'invalidValue', 'q'),
      ),
    );
  });
}

extension on LayeredKeyboardController {
  void onTap(List<KeyboardAction> taps) => addKeyEventListener((event) {
    if (event.type == LayeredKeyboardEventType.keyTap) {
      taps.add(event.effectiveAction);
    }
  });
}
