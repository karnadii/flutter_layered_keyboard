import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

void main() {
  group('UsEnKeymap', () {
    test('validates', () {
      expect(UsEnKeymap.defaultKeymap.validate, returnsNormally);
    });

    test('the first alternate is the one hinted in the corner', () {
      final bindings = UsEnKeymap
          .defaultKeymap
          .layers['symbols']!
          .bindings
          .values
          .toList();
      KeyBinding key(String label) =>
          bindings.firstWhere((binding) => binding.label == label);

      // The corner hint is the first alternate, so it must be the default
      // choice of the reference layout, not a rarely used one.
      expect(key('(').alternates.first.label, '<');
      expect(key(')').alternates.first.label, '>');
      expect(key('"').alternates.first.label, '„');
      expect(key("'").alternates.first.label, '‚');
      expect(key('_').alternates.first.label, '%');
    });

    test('the letters layer hints match the Gboard symbol rows', () {
      final bindings = UsEnKeymap
          .defaultKeymap
          .layers['default']!
          .bindings
          .values
          .toList();
      String? firstAlt(String label) => bindings
          .firstWhere((binding) => binding.label == label)
          .alternates
          .firstOrNull
          ?.label;

      expect(firstAlt('a'), '@');
      expect(firstAlt('s'), '#');
      expect(firstAlt('d'), '\$');
      expect(firstAlt('f'), '_');
      expect(firstAlt('g'), '&');
      expect(firstAlt('h'), '-');
      expect(firstAlt('j'), '+');
      expect(firstAlt('k'), '(');
      expect(firstAlt('l'), ')');
      expect(firstAlt('z'), '*');
      expect(firstAlt('x'), '"');
      expect(firstAlt('c'), "'");
      expect(firstAlt('v'), ':');
      expect(firstAlt('b'), ';');
      expect(firstAlt('n'), '!');
      expect(firstAlt('m'), '?');
    });

    test('symbolsAlt places section sign primary with pilcrow alternate', () {
      final bindings = UsEnKeymap
          .defaultKeymap
          .layers['symbolsAlt']!
          .bindings
          .values
          .toList();
      final section = bindings.firstWhere((binding) => binding.label == '§');
      expect(section.alternates.first.label, '¶');
    });

    test('the numbers layer has a scrollable operator strip', () {
      final keymap = UsEnKeymap.defaultKeymap;
      final layout = keymap.layoutFor('numbers')!;
      final strip = walkLayout(layout.root).whereType<ScrollNode>().single;

      expect(strip.id, 'numbers.operators');
      expect(strip.axis, Axis.vertical);

      final bindings = keymap.layers['numbers']!.bindings;
      final labels = [
        for (final slot in strip.children.whereType<KeySlot>())
          bindings[slot.id]!.label,
      ];
      expect(labels.take(4), ['+', '-', '*', '/']);
      expect(
        labels.length,
        greaterThan(strip.visibleUnits),
        reason: 'the strip has more operators than it shows',
      );
      expect(
        bindings[const KeyId('space')]?.action,
        const KeyboardAction.space(),
      );
    });

    testWidgets('all numbers bottom-row keys fit within keyboard width', (
      tester,
    ) async {
      final harness = await pumpKeymap(tester, UsEnKeymap.defaultKeymap);
      harness.controller.switchLayer('numbers');
      await tester.pumpAndSettle();

      final bodyRect = tester.getRect(find.byType(KeyboardBody));
      for (final label in ['ABC', ',', '!?#', '0', '=', '.']) {
        final rect = tester.getRect(find.text(label).last);
        expect(
          rect.left,
          greaterThanOrEqualTo(bodyRect.left),
          reason: '$label clipped on left',
        );
        expect(
          rect.right,
          lessThanOrEqualTo(bodyRect.right),
          reason: '$label clipped on right',
        );
      }
      final enterRect = tester.getRect(find.byIcon(KeyboardIcons.enter));
      expect(enterRect.left, greaterThanOrEqualTo(bodyRect.left));
      expect(enterRect.right, lessThanOrEqualTo(bodyRect.right));
    });

    testWidgets('dragging the operator strip scrolls it', (tester) async {
      final harness = await pumpKeymap(tester, UsEnKeymap.defaultKeymap);
      harness.controller.switchLayer('numbers');
      await tester.pumpAndSettle();

      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(KeyboardScrollStrip),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(position.pixels, 0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('+')),
      );
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();

      expect(position.pixels, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
