import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

void main() {
  group('ZMK layer stack & transparent fall-through', () {
    final keymap = KeyboardKeymap(
      name: 'zmk-stack',
      defaultLayerName: 'base',
      conditionalLayers: const [
        ConditionalLayer(ifLayers: {'lower', 'raise'}, thenLayer: 'adjust'),
      ],
      layers: {
        'base': KeyboardLayer.rows('base', [
          [KeyBinding.char('q'), KeyBinding.char('w')],
          [
            RowSpan(KeyBinding.layerToggle('lower', label: 'LWR'), 1.5),
            const RowSpan(KeyBinding.space(), 3.0),
            const RowSpan(KeyBinding.enter(), 1.5),
          ],
        ]),
        'lower': KeyboardLayer.rows('lower', [
          [KeyBinding.char('1'), const KeyBinding.transparent()],
          const [
            KeyBinding.transparent(),
            KeyBinding.transparent(),
            KeyBinding.transparent(),
          ],
        ]),
        'raise': KeyboardLayer.rows('raise', [
          [const KeyBinding.transparent(), KeyBinding.char('!')],
          [
            const KeyBinding.transparent(),
            const KeyBinding.transparent(),
            KeyBinding.char('?'),
          ],
        ]),
        'adjust': KeyboardLayer.rows('adjust', [
          [KeyBinding.macro('ADJ'), const KeyBinding.transparent()],
          const [
            KeyBinding.transparent(),
            KeyBinding.transparent(),
            KeyBinding.transparent(),
          ],
        ]),
      },
    );

    test('base layer starts alone on activeLayerNames', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      expect(c.activeLayerNames, ['base']);
      expect(c.baseLayerName, 'base');
      expect(c.currentLayerName, 'base');
      expect(c.toggledLayerNames, isEmpty);
      expect(c.stickyLayerName, isNull);
      expect(c.isLayerActive('base'), isTrue);
      expect(c.isLayerActive('lower'), isFalse);
    });

    test('&trans falls through across multiple stacked layers', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      c.toggleLayer('lower');
      expect(c.activeLayerNames, ['base', 'lower']);
      expect(c.currentLayerName, 'lower');

      final lowerResolved = c.currentLayer;
      // Row 0: col 0 is '1', col 1 falls through via &trans to base ('w').
      expect(
        _bindingAt(lowerResolved, 0, 0).action,
        const KeyboardAction.character('1'),
      );
      expect(
        _bindingAt(lowerResolved, 0, 1).action,
        const KeyboardAction.character('w'),
      );
      // Row 1: col 1 falls through via &trans to Space. The slot keeps its
      // own width: size belongs to the layer's layout, not the borrowed key.
      expect(
        _bindingAt(lowerResolved, 1, 1).action,
        const KeyboardAction.space(),
      );
      expect(_widthAt(keymap, lowerResolved, 1, 1), 1.0);
    });

    test('&tog toggles overlay layers on and off without losing base', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      KeyboardRuntime.of(c).tapBinding(KeyBinding.layerToggle('lower'));
      expect(c.activeLayerNames, ['base', 'lower']);
      expect(c.toggledLayerNames, {'lower'});

      KeyboardRuntime.of(c).tapBinding(KeyBinding.layerToggle('lower'));
      expect(c.activeLayerNames, ['base']);
      expect(c.toggledLayerNames, isEmpty);
    });

    test('&sl arms one-shot sticky layer and auto-pops after text tap', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      final stickyKey = KeyBinding.layerSticky('raise');
      KeyboardRuntime.of(c).tapBinding(stickyKey);
      expect(c.stickyLayerName, 'raise');
      expect(c.activeLayerNames, ['base', 'raise']);

      // Modifiers keep the sticky layer armed for modified keystrokes.
      KeyboardRuntime.of(c).tapBinding(const KeyBinding.shift());
      expect(c.stickyLayerName, 'raise');
      expect(c.isShifted, isTrue);

      // Re-tapping sticky layer cancels it.
      KeyboardRuntime.of(c).tapBinding(stickyKey);
      expect(c.stickyLayerName, isNull);
      expect(c.activeLayerNames, ['base']);

      // Re-arm and consume with a character tap.
      KeyboardRuntime.of(c).tapBinding(stickyKey);
      expect(c.currentLayerName, 'raise');
      KeyboardRuntime.of(c).tapBinding(KeyBinding.char('!'));
      expect(c.stickyLayerName, isNull);
      expect(c.activeLayerNames, ['base']);
    });

    test('conditional tri-layer activates and resolves stacked &trans', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      final moRaise = KeyBinding.layerMomentary('raise');
      c.toggleLayer('lower');
      expect(c.activeLayerNames, ['base', 'lower']);

      // Holding raise while lower is toggled triggers adjust tri-layer.
      KeyboardRuntime.of(c).pressBinding(moRaise);
      expect(c.activeLayerNames, ['base', 'lower', 'raise', 'adjust']);
      expect(c.currentLayerName, 'adjust');

      final adjustResolved = c.currentLayer;
      // Row 0: col 0 is ADJ, col 1 falls through adjust -> raise ('!').
      expect(
        _bindingAt(adjustResolved, 0, 0).action,
        const KeyboardAction.macro('ADJ'),
      );
      expect(
        _bindingAt(adjustResolved, 0, 1).action,
        const KeyboardAction.character('!'),
      );
      // Row 1: col 1 falls through adjust -> raise -> lower -> base (Space).
      expect(
        _bindingAt(adjustResolved, 1, 1).action,
        const KeyboardAction.space(),
      );

      // Releasing momentary raise removes adjust cleanly, keeping lower active.
      KeyboardRuntime.of(c).releaseBinding(moRaise);
      expect(c.activeLayerNames, ['base', 'lower']);
    });

    test('&to and resetLayers clear overlays and restore persistent base', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      c.toggleLayer('lower');
      c.setStickyLayer('raise');
      expect(c.activeLayerNames, ['base', 'lower', 'raise', 'adjust']);

      c.resetLayers();
      expect(c.activeLayerNames, ['base']);
      expect(c.toggledLayerNames, isEmpty);
      expect(c.stickyLayerName, isNull);

      KeyboardRuntime.of(c).tapBinding(KeyBinding.layerTo('lower'));
      expect(c.baseLayerName, 'lower');
      expect(c.activeLayerNames, ['lower']);
    });
  });
}

/// The resolved binding of the slot at [row], [column].
KeyBinding _bindingAt(KeyboardLayer layer, int row, int column) =>
    layer.bindings[KeyId('auto:$row:$column')]!;

/// The width in units of the slot at [row], [column].
double _widthAt(
  KeyboardKeymap keymap,
  KeyboardLayer layer,
  int row,
  int column,
) {
  final root = keymap.layoutFor(layer.layoutId)!.root as ColumnNode;
  final cells = (root.children[row].node as RowNode).children;
  return cells[column].flex!;
}
