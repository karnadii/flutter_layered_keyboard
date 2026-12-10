import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<List<LayoutChild>> rowsOf(KeyboardKeymap keymap) {
    final layout = keymap.layoutFor(keymap.layers['default']!.layoutId)!;
    return [
      for (final row in (layout.root as ColumnNode).children)
        (row.node as RowNode).children,
    ];
  }

  final pads = <String, KeyboardKeymap>{
    'digit pad': DigitPadKeymap.defaultKeymap,
    'phone': PhoneKeymap.defaultKeymap,
    'date and time': DateTimeKeymap.defaultKeymap,
    'numeric': NumericKeymap.defaultKeymap,
    'decimal': NumericKeymap.decimalKeymap,
    'signed': NumericKeymap.signedKeymap,
    'calculator': CalculatorKeymap.defaultKeymap,
    'navigation': NavigationKeymap.defaultKeymap,
  };

  for (final MapEntry(key: name, value: keymap) in pads.entries) {
    test('every row of the $name pad has the same width', () {
      final widths = {
        for (final row in rowsOf(keymap))
          row.fold<double>(0, (sum, child) => sum + (child.flex ?? 0)),
      };
      expect(widths, hasLength(1));
    });
  }

  for (final name in ['phone', 'date and time', 'decimal', 'signed']) {
    test('the $name pad keeps Backspace above Enter', () {
      final keymap = pads[name]!;
      final bindings = keymap.layers['default']!.bindings;
      final lastColumn = [
        for (final row in rowsOf(keymap))
          bindings[(row.last.node as KeySlot).id]!.action,
      ];
      expect(lastColumn[2], isA<BackspaceAction>());
      expect(lastColumn[3], isA<EnterAction>());
    });
  }

  group('the phone pad', () {
    final keymap = PhoneKeymap.defaultKeymap;

    List<KeyBinding> rowBindings(String layer, int row) {
      final layout = keymap.layoutFor(keymap.layers[layer]!.layoutId)!;
      final rows = [
        for (final r in (layout.root as ColumnNode).children)
          (r.node as RowNode).children,
      ];
      return [
        for (final cell in rows[row])
          keymap.layers[layer]!.bindings[(cell.node as KeySlot).id]!,
      ];
    }

    test('has the digits and symbols layers of Gboard', () {
      expect(keymap.layers.keys, ['default', 'symbols']);

      // Digits: *# opens the symbols layer, 0 carries + beside it and
      // as a held alternate, and . is a plain key.
      expect(
        [for (final b in rowBindings('default', 3).take(3)) b.label],
        ['*#', '0', '.'],
      );
      expect(
        rowBindings('default', 3)[0].action,
        const KeyboardAction.layerTo('symbols'),
      );
      final zero = rowBindings('default', 3)[1];
      expect(zero.labelBuilder, isNotNull, reason: 'the + stands beside the 0');
      expect(
        zero.alternates.single.action,
        const KeyboardAction.character('+'),
      );
      expect(
        rowBindings('default', 3)[2].action,
        const KeyboardAction.character('.'),
      );

      // Symbols, as Gboard shows them, with 123 back to the digits.
      expect(
        [for (final b in rowBindings('symbols', 0).take(3)) b.label],
        ['(', '/', ')'],
      );
      expect(
        [for (final b in rowBindings('symbols', 1).take(3)) b.label],
        ['N', 'Pause', ','],
      );
      expect(
        [for (final b in rowBindings('symbols', 2).take(3)) b.label],
        ['*', 'Wait', '#'],
      );
      expect(
        [for (final b in rowBindings('symbols', 3).take(3)) b.label],
        ['123', '+', '.'],
      );
      expect(
        rowBindings('symbols', 3)[0].action,
        const KeyboardAction.layerTo('default'),
      );
      // Pause and Wait insert the comma and semicolon a dialled number
      // pauses and waits on.
      expect(
        rowBindings('symbols', 1)[1].action,
        const KeyboardAction.character(','),
      );
      expect(
        rowBindings('symbols', 2)[1].action,
        const KeyboardAction.character(';'),
      );

      // Both layers are 4 by 4 with the same widths in every row.
      for (final layer in keymap.layers.keys) {
        for (var row = 0; row < 4; row++) {
          expect(rowBindings(layer, row), hasLength(4), reason: '$layer $row');
        }
        expect(
          rowBindings(layer, 2).last.action,
          isA<BackspaceAction>(),
          reason: '$layer keeps Backspace above Enter',
        );
        expect(
          rowBindings(layer, 3).last.action,
          isA<EnterAction>(),
          reason: '$layer keeps Backspace above Enter',
        );
      }
    });

    test('*# and 123 switch layers; Pause and Wait type , and ;', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      controller.tapKey(rowBindings('default', 3)[0]);
      expect(controller.currentLayerName, 'symbols');

      controller.tapKey(rowBindings('symbols', 1)[1]);
      expect(events.last.effectiveAction, const KeyboardAction.character(','));

      controller.tapKey(rowBindings('symbols', 2)[1]);
      expect(events.last.effectiveAction, const KeyboardAction.character(';'));

      controller.tapKey(rowBindings('symbols', 3)[0]);
      expect(controller.currentLayerName, 'default');
    });

    test('every key is a stadium and Enter is no primary key', () {
      List<KeySlot> slotsOf(String layer) {
        final layout = keymap.layoutFor(keymap.layers[layer]!.layoutId)!;
        final slots = <KeySlot>[];
        void walk(LayoutNode node) {
          if (node is KeySlot) {
            slots.add(node);
          } else if (node is ColumnNode) {
            for (final child in node.children) {
              walk(child.node);
            }
          } else if (node is RowNode) {
            for (final child in node.children) {
              walk(child.node);
            }
          }
        }

        walk(layout.root);
        return slots;
      }

      for (final layer in keymap.layers.keys) {
        final slots = slotsOf(layer);
        expect(slots, hasLength(16), reason: '$layer is 4 by 4');
        for (final slot in slots) {
          expect(
            slot.shape,
            const KeyShape.stadium(),
            reason: '$layer ${slot.id} is a pill, as Gboard draws it',
          );
        }
      }

      // The whole right-hand column is action keys: Enter must not take
      // the theme's primary colour on this pad.
      expect(rowBindings('default', 3).last.effectiveRole, KeyRole.action);
      expect(rowBindings('symbols', 3).last.effectiveRole, KeyRole.action);
    });

    testWidgets('the letters stand right of the digit, not under it', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 390,
              child: LayeredKeyboard(
                controller: controller,
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final key = find.byWidgetPredicate(
        (widget) =>
            widget is LayeredKeyboardKey && widget.definition.label == '2',
      );
      final keyCenter = tester.getCenter(key);
      final digitCenter = tester.getCenter(find.text('2'));
      final lettersCenter = tester.getCenter(find.text('ABC'));

      expect(
        digitCenter.dx,
        lessThan(keyCenter.dx),
        reason: 'the big digit stands on the left',
      );
      expect(
        lettersCenter.dx,
        greaterThan(digitCenter.dx),
        reason: 'the letters stand on the right',
      );
      expect(
        lettersCenter.dy,
        closeTo(digitCenter.dy, 4),
        reason: 'on the same line, not under the digit',
      );
    });
  });

  test('the date and time pad types a full timestamp', () {
    final actions = DateTimeKeymap.defaultKeymap.layers['default']!.bindings;
    final typed = {
      for (final key in actions.values)
        if (key.action case CharacterAction(:final value)) value,
    };
    expect(typed, containsAll(['0', '9', '-', '/', ':']));
    expect(
      actions.values.map((key) => key.action),
      contains(isA<SpaceAction>()),
    );
  });

  for (final keymap in [EmailKeymap.defaultKeymap, UrlKeymap.defaultKeymap]) {
    test('${keymap.name} changes only the letters layer', () {
      for (final layer in UsEnKeymap.defaultKeymap.layers.values) {
        if (layer.name == 'default') continue;
        expect(keymap.layers[layer.name]!.bindings, layer.bindings);
      }
    });
  }
}
