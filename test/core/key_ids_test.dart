import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _builtInKeymaps = <KeyboardKeymap>[
  UsEnKeymap.defaultKeymap,
  EmailKeymap.defaultKeymap,
  UrlKeymap.defaultKeymap,
  PasswordKeymap.defaultKeymap,
  DigitPadKeymap.defaultKeymap,
  PhoneKeymap.defaultKeymap,
  DateTimeKeymap.defaultKeymap,
  NumericKeymap.defaultKeymap,
  NumericKeymap.decimalKeymap,
  NumericKeymap.signedKeymap,
  CalculatorKeymap.defaultKeymap,
  ProgrammerKeymap.defaultKeymap,
  NavigationKeymap.defaultKeymap,
];

KeyboardKeymap _keymap() => KeyboardKeymap(
  name: 'ids',
  defaultLayerName: 'base',
  layers: {
    'base': KeyboardLayer.rows('base', [
      [KeyBinding.char('a'), const KeyBinding.space(), KeyBinding.char('b')],
    ]),
    'upper': KeyboardLayer.rows('upper', [
      [
        const KeyBinding.transparent(id: KeyId('space')),
        KeyBinding.char('x'),
        KeyBinding.char('y'),
      ],
    ]),
  },
);

/// The test keymap with [middle] and, optionally, [plain] stacked between the
/// base and upper layers. Toggled layers stack in declaration order.
KeyboardKeymap _stackedKeymap(KeyboardLayer middle, {KeyboardLayer? plain}) {
  final base = _keymap();
  return KeyboardKeymap(
    name: base.name,
    defaultLayerName: base.defaultLayerName,
    layers: {
      'base': base.layers['base']!,
      'middle': middle,
      'plain': ?plain,
      'upper': base.layers['upper']!,
    },
  );
}

void main() {
  group('KeyId', () {
    test('is equal by value', () {
      expect(const KeyId('space'), const KeyId('space'));
      expect(const KeyId('space'), isNot(const KeyId('enter')));
    });
  });

  group('KeyBinding ids', () {
    test('function keys carry theirs', () {
      expect(const KeyBinding.space().id, const KeyId('space'));
      expect(const KeyBinding.enter().id, const KeyId('enter'));
      expect(const KeyBinding.backspace().id, const KeyId('backspace'));
      expect(const KeyBinding.shift().id, const KeyId('shift'));
    });

    test('every built-in function key carries its id', () {
      for (final keymap in _builtInKeymaps) {
        for (final layer in keymap.layers.values) {
          for (final key in layer.bindings.values) {
            final expected = switch (key.action) {
              SpaceAction() => const KeyId('space'),
              EnterAction() => const KeyId('enter'),
              BackspaceAction() => const KeyId('backspace'),
              ShiftAction() => const KeyId('shift'),
              _ => null,
            };
            if (expected == null) continue;
            expect(
              key.id,
              expected,
              reason: '${keymap.name} "${layer.name}" ${key.action}',
            );
          }
        }
      }
    });

    test('other keys have none', () {
      expect(KeyBinding.char('a').id, isNull);
      expect(const KeyBinding.transparent().id, isNull);
    });

    test('copyWith keeps or replaces it', () {
      final key = KeyBinding.char('a').copyWith(id: const KeyId('a'));
      expect(key.id, const KeyId('a'));
      expect(key.copyWith(label: 'A').id, const KeyId('a'));
      expect(key.copyWith(id: const KeyId('b')).id, const KeyId('b'));
    });

    test('copyWith keeps the id when the action changes', () {
      final key = const KeyBinding.space().copyWith(
        action: const KeyboardAction.character('x'),
      );
      expect(key.id, const KeyId('space'));
    });

    test('keys that differ only by id are not equal', () {
      expect(
        const KeyBinding.space(),
        isNot(const KeyBinding.space().copyWith(id: const KeyId('other'))),
      );
    });
  });

  group('transparent keys with an id', () {
    test('fall through to the same id in another position', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);

      controller.toggleLayer('upper');

      expect(_slot(controller.currentLayer, 0, 0).action, isA<SpaceAction>());
    });

    test('still fall through by position without an id', () {
      final keymap = _keymap().withLayer(
        KeyboardLayer.rows('positional', [
          [
            const KeyBinding.transparent(),
            KeyBinding.char('x'),
            KeyBinding.char('y'),
          ],
        ]),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.toggleLayer('positional');

      final resolved = _slot(controller.currentLayer, 0, 0);
      expect(resolved.action, const KeyboardAction.character('a'));
    });

    test('skip a matching id that is itself transparent', () {
      final keymap = _stackedKeymap(
        KeyboardLayer.rows('middle', [
          [
            const KeyBinding.transparent(id: KeyId('space')),
            KeyBinding.char('m'),
            KeyBinding.char('n'),
          ],
        ]),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller
        ..toggleLayer('middle')
        ..toggleLayer('upper');

      expect(_slot(controller.currentLayer, 0, 0).action, isA<SpaceAction>());
    });

    test('an id found nowhere does nothing', () {
      final keymap = _keymap().withLayer(
        KeyboardLayer.rows('unknown', [
          [
            const KeyBinding.transparent(id: KeyId('missing')),
            KeyBinding.char('x'),
            KeyBinding.char('y'),
          ],
        ]),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.toggleLayer('unknown');

      expect(_slot(controller.currentLayer, 0, 0).action, isA<NoopAction>());
    });

    test('finds the id in another row', () {
      final keymap = KeyboardKeymap(
        name: 'rows',
        defaultLayerName: 'base',
        layers: {
          'base': KeyboardLayer.rows('base', [
            [KeyBinding.char('a'), KeyBinding.char('b')],
            [KeyBinding.char('c'), const KeyBinding.space()],
          ]),
          'upper': KeyboardLayer.rows('upper', [
            [
              const KeyBinding.transparent(id: KeyId('space')),
              KeyBinding.char('x'),
            ],
            [KeyBinding.char('y'), KeyBinding.char('z')],
          ]),
        },
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.toggleLayer('upper');

      expect(_slot(controller.currentLayer, 0, 0).action, isA<SpaceAction>());
    });

    test('a middle layer without the id is skipped', () {
      final keymap = _stackedKeymap(
        KeyboardLayer.rows('middle', [
          [KeyBinding.char('m'), KeyBinding.char('n'), KeyBinding.char('o')],
        ]),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller
        ..toggleLayer('middle')
        ..toggleLayer('upper');

      expect(_slot(controller.currentLayer, 0, 0).action, isA<SpaceAction>());
    });

    test('the first real key wins when ids repeat', () {
      final keymap = _stackedKeymap(
        KeyboardLayer.rows('middle', [
          [
            const KeyBinding.transparent(id: KeyId('space')),
            KeyBinding.char('m').copyWith(id: const KeyId('space')),
            KeyBinding.char('n'),
          ],
        ]),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller
        ..toggleLayer('middle')
        ..toggleLayer('upper');

      expect(
        _slot(controller.currentLayer, 0, 0).action,
        const KeyboardAction.character('m'),
      );
    });

    test('a lower transparent key redirects the search', () {
      final keymap = _stackedKeymap(
        KeyboardLayer.rows('middle', [
          [
            const KeyBinding.transparent(id: KeyId('space')),
            KeyBinding.char('m'),
            KeyBinding.char('n'),
          ],
        ]),
        plain: KeyboardLayer.rows('plain', [
          [
            const KeyBinding.transparent(),
            KeyBinding.char('x'),
            KeyBinding.char('y'),
          ],
        ]),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.toggleLayer('middle');
      final middleAlone = _slot(controller.currentLayer, 0, 0);
      expect(middleAlone.action, isA<SpaceAction>());
      expect(_slotWidth(keymap, controller.currentLayer, 0, 0), 1.0);

      controller.toggleLayer('plain');

      // The plain transparent key at the same slot finds the middle layer's
      // redirect to space, not the base layer's 'a' at that position, and
      // keeps the redirecting key's width instead of the spacebar's 5 units.
      final redirected = _slot(controller.currentLayer, 0, 0);
      expect(redirected.action, isA<SpaceAction>());
      expect(_slotWidth(keymap, controller.currentLayer, 0, 0), 1.0);
    });

    test('an explicit id keeps the slot width', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);

      controller.toggleLayer('upper');

      // The spacebar is 5 units wide, but the slot is 1.
      expect(_slotWidth(controller.keymap, controller.currentLayer, 0, 0), 1.0);
    });

    testWidgets('a resolved key is tappable', (tester) async {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      controller.toggleLayer('upper');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is LayeredKeyboardKey &&
              widget.definition.action is SpaceAction,
        ),
      );
      await tester.pump();

      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        isNotEmpty,
      );
      expect(
        events
            .lastWhere((event) => event.type == LayeredKeyboardEventType.keyTap)
            .effectiveAction,
        isA<SpaceAction>(),
      );
    });
  });
}

/// The resolved binding of the slot at [row], [column] of a rows-built layer.
KeyBinding _slot(KeyboardLayer layer, int row, int column) =>
    layer.bindings[KeyId('auto:$row:$column')]!;

/// The width in units of the slot at [row], [column].
double _slotWidth(
  KeyboardKeymap keymap,
  KeyboardLayer layer,
  int row,
  int column,
) {
  final rows = keymap.layoutFor(layer.layoutId)!.root as ColumnNode;
  final cells = (rows.children[row].node as RowNode).children;
  return cells[column].flex!;
}
