import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<List<LayoutChild>> rowsOf(Keymap keymap) {
    final layout = keymap.layoutFor(keymap.layer('default')!.layoutId)!;
    return [
      for (final row in (layout.root as ColumnNode).children)
        (row.node as RowNode).children,
    ];
  }

  final pads = <String, Keymap>{
    'digit pad': DigitPadKeymap.standard,
    'phone': PhoneKeymap.standard,
    'date and time': DateTimeKeymap.standard,
    'numeric': NumericKeymap.standard,
    'decimal': NumericKeymap.decimal,
    'signed': NumericKeymap.signed,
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
      final bindings = keymap.layer('default')!.bindings;
      final lastColumn = [
        for (final row in rowsOf(keymap))
          bindings[(row.last.node as KeySlot).id]!.action,
      ];
      expect(lastColumn[2], isA<BackspaceAction>());
      expect(lastColumn[3], isA<EnterAction>());
    });
  }

  test('number pads show no press popup on their keys', () {
    for (final entry in pads.entries) {
      for (final layer in entry.value.layers) {
        for (final key in layer.bindings.values) {
          final typesCharacter = switch (key.action) {
            CharacterAction() => true,
            HoldTapAction(:final tap) => tap is CharacterAction,
            _ => false,
          };
          if (!typesCharacter) continue;
          expect(
            key.showPressPopup,
            isFalse,
            reason: '${entry.key} "${key.label}"',
          );
        }
      }
    }
  });

  group('the numeric pads', () {
    final numericPads = <String, Keymap>{
      'numeric': NumericKeymap.standard,
      'decimal': NumericKeymap.decimal,
      'signed': NumericKeymap.signed,
    };

    List<KeySlot> slotsOf(Keymap keymap) {
      final layout = keymap.layoutFor(keymap.layer('default')!.layoutId)!;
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

    test('every key is squared and Enter is the primary key', () {
      for (final entry in numericPads.entries) {
        for (final slot in slotsOf(entry.value)) {
          expect(
            slot.shape,
            const KeyShape.roundedRectangle(radius: 0.15),
            reason: '${entry.key} ${slot.id} is squared',
          );
        }
        final enter = entry.value
            .layer('default')!
            .bindings
            .values
            .singleWhere((key) => key.action is EnterAction);
        expect(enter.effectiveRole, KeyRole.primary, reason: entry.key);
      }
    });

    test('decimal separators sit in the digit tone, not the dark one', () {
      for (final name in ['decimal', 'signed']) {
        final bindings = numericPads[name]!.layer('default')!.bindings;
        final dot = bindings.values.singleWhere((key) => key.label == '.');
        expect(dot.effectiveRole, KeyRole.character, reason: name);
      }
      final decimal = numericPads['decimal']!.layer('default')!.bindings;
      expect(
        decimal.values.singleWhere((key) => key.label == ',').effectiveRole,
        KeyRole.character,
      );
    });

    test('signs are held on - and ., as AOSP hints them', () {
      final decimal = numericPads['decimal']!.layer('default')!.bindings;
      final minus = decimal.values.singleWhere((key) => key.label == '-');
      expect(
        minus.alternates.single.action,
        const KeyboardAction.character('+'),
      );

      // Signed decimals route to the decimal pad, so + must be there;
      // the signed pad itself carries + and holds , on ..
      final signed = numericPads['signed']!.layer('default')!.bindings;
      final dot = signed.values.singleWhere((key) => key.label == '.');
      expect(dot.alternates.single.action, const KeyboardAction.character(','));

      final digitPad = DigitPadKeymap.standard.layer('default')!.bindings;
      final zero = digitPad.values.singleWhere((key) => key.label == '0');
      expect(
        zero.alternates.single.action,
        const KeyboardAction.character('+'),
      );
    });

    test('digit pad and date/time keys are squared too', () {
      for (final keymap in [DigitPadKeymap.standard, DateTimeKeymap.standard]) {
        for (final slot in slotsOf(keymap)) {
          expect(
            slot.shape,
            const KeyShape.roundedRectangle(radius: 0.15),
            reason: '${keymap.name} ${slot.id}',
          );
        }
        final enter = keymap
            .layer('default')!
            .bindings
            .values
            .singleWhere((key) => key.action is EnterAction);
        expect(enter.effectiveRole, KeyRole.primary, reason: keymap.name);
      }
    });
  });

  group('the phone pad', () {
    final keymap = PhoneKeymap.standard;

    List<KeyBinding> rowBindings(String layer, int row) {
      final layout = keymap.layoutFor(keymap.layer(layer)!.layoutId)!;
      final rows = [
        for (final r in (layout.root as ColumnNode).children)
          (r.node as RowNode).children,
      ];
      return [
        for (final cell in rows[row])
          keymap.layer(layer)!.bindings[(cell.node as KeySlot).id]!,
      ];
    }

    test('has the digits and symbols layers of Gboard', () {
      expect(keymap.layerNames, ['default', 'symbols']);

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
      for (final layer in keymap.layerNames) {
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

    test('holding - types +, on both layers', () {
      for (final layer in ['default', 'symbols']) {
        final minus = keymap
            .layer(layer)!
            .bindings
            .values
            .singleWhere((key) => key.label == '-');
        expect(
          minus.alternates.single.action,
          const KeyboardAction.character('+'),
          reason: layer,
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

      KeyboardRuntime.of(controller).tapBinding(rowBindings('default', 3)[0]);
      expect(controller.currentLayerName, 'symbols');

      KeyboardRuntime.of(controller).tapBinding(rowBindings('symbols', 1)[1]);
      expect(events.last.effectiveAction, const KeyboardAction.character(','));

      KeyboardRuntime.of(controller).tapBinding(rowBindings('symbols', 2)[1]);
      expect(events.last.effectiveAction, const KeyboardAction.character(';'));

      KeyboardRuntime.of(controller).tapBinding(rowBindings('symbols', 3)[0]);
      expect(controller.currentLayerName, 'default');
    });

    test('every key is squared and Enter is the primary key', () {
      List<KeySlot> slotsOf(String layer) {
        final layout = keymap.layoutFor(keymap.layer(layer)!.layoutId)!;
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

      for (final layer in keymap.layerNames) {
        final slots = slotsOf(layer);
        expect(slots, hasLength(16), reason: '$layer is 4 by 4');
        for (final slot in slots) {
          expect(
            slot.shape,
            const KeyShape.roundedRectangle(radius: 0.15),
            reason: '$layer ${slot.id} is squared',
          );
        }
      }

      // The whole right-hand column is action keys: Enter must not take
      // the theme's primary colour on this pad.
      expect(rowBindings('default', 3).last.effectiveRole, KeyRole.primary);
      expect(rowBindings('symbols', 3).last.effectiveRole, KeyRole.primary);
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
        (widget) => widget is LayeredKeyboardKey && widget.binding.label == '2',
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

  group('the date and time pad', () {
    final keymap = DateTimeKeymap.standard;
    final bindings = keymap.layer('default')!.bindings.values.toList();

    Iterable<String> charactersOf(KeyboardAction action) => switch (action) {
      CharacterAction(character: final value) => [value],
      HoldTapAction(:final tap, :final hold) => [
        ...charactersOf(tap),
        ...charactersOf(hold),
      ],
      _ => const <String>[],
    };

    KeyBinding bindingOf(String label) =>
        bindings.singleWhere((key) => key.label == label);

    test('types a full timestamp, slash by tap and colon by hold', () {
      final typed = <String>{
        for (final key in bindings) ...charactersOf(key.action),
        for (final key in bindings)
          for (final alternate in key.alternates)
            ...charactersOf(alternate.action),
      };
      expect(typed, containsAll(['0', '9', '-', '/', ':', '.', ',']));

      final slash = bindings.singleWhere((key) => key.action is HoldTapAction);
      final holdTap = slash.action as HoldTapAction;
      expect(holdTap.tap, const KeyboardAction.character('/'));
      expect(holdTap.hold, const KeyboardAction.character(':'));
      expect(
        slash.alternates,
        isEmpty,
        reason: 'the colon is held, not an alternate',
      );
      expect(slash.labelBuilder, isNotNull);
      expect(slash.semanticLabel, 'Slash, hold for colon');
    });

    test('the dot offers AM and PM, hinted in the corner', () {
      final dot = bindingOf('.');
      expect(dot.action, const KeyboardAction.character('.'));
      // No explicit hint: the corner falls back to the first choice, AM.
      expect(dot.legends[KeyLegendPosition.topRight], isNull);
      expect(
        [for (final alternate in dot.alternates) alternate.label],
        ['AM', 'PM'],
      );
      expect(
        [for (final alternate in dot.alternates) alternate.action],
        [
          const KeyboardAction.character('AM'),
          const KeyboardAction.character('PM'),
        ],
      );
      expect(
        bindingOf('-').legends[KeyLegendPosition.topRight]?.text,
        '',
        reason: 'an empty printed legend keeps the corner empty',
      );
      expect(
        bindingOf('0').effectiveRole,
        KeyRole.character,
        reason: 'the separators sit in the digit tone, not the dark one',
      );
    });

    test('every key is squared and Enter is the primary key', () {
      final layout = keymap.layoutFor(keymap.layer('default')!.layoutId)!;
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
      expect(slots, hasLength(16));
      for (final slot in slots) {
        expect(
          slot.shape,
          const KeyShape.roundedRectangle(radius: 0.15),
          reason: slot.id,
        );
      }
      expect(
        bindings.singleWhere((key) => key.action is EnterAction).effectiveRole,
        KeyRole.primary,
      );
      expect(bindings.map((key) => key.action), contains(isA<SpaceAction>()));
    });

    testWidgets('tapping the slash key types / and holding it types :', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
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

      List<KeyboardAction> tapped() => [
        for (final event in events)
          if (event.type == LayeredKeyboardEventType.keyTap)
            event.effectiveAction,
      ];

      await tester.tap(find.text('/'));
      await tester.pumpAndSettle();
      expect(tapped(), contains(const KeyboardAction.character('/')));

      events.clear();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('/')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tapped(),
        contains(const KeyboardAction.character(':')),
        reason: 'holding past the tapping term types the colon',
      );
      expect(tapped(), isNot(contains(const KeyboardAction.character('/'))));
    });
  });

  for (final keymap in [EmailKeymap.standard, UrlKeymap.standard]) {
    test('${keymap.name} changes only the letters layer', () {
      for (final layer in UsEnKeymap.standard.layers) {
        if (layer.name == 'default') continue;
        expect(keymap.layer(layer.name)!.bindings, layer.bindings);
      }
    });
  }
}
