import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The layout body owns the slot size so a custom `keyBuilder`
/// may wrap [LayeredKeyboardKey] in other widgets.
void main() {
  const firstKey = KeyBinding(
    action: KeyboardAction.character('a'),
    label: 'a',
  );
  const secondKey = KeyBinding(
    action: KeyboardAction.character('b'),
    label: 'b',
  );

  Keymap keymapWithSecondFlex(double secondFlex) => Keymap(
    name: 'key-builder-test',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [firstKey, RowSpan(secondKey, secondFlex)],
      ]),
    ],
  );

  Future<LayeredKeyboardController> pumpKeyboard(
    WidgetTester tester, {
    required double secondFlex,
    KeyBuilder? keyBuilder,
  }) async {
    final controller = LayeredKeyboardController(
      keymap: keymapWithSecondFlex(secondFlex),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: LayeredKeyboard(
              controller: controller,
              sizing: const KeyboardSizing.stretched(
                width: 400,
                minWidth: 400,
                maxWidth: 400,
              ),
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
              keyBuilder: keyBuilder,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  /// The width share the layout gives the slot holding [label].
  double slotWidth(WidgetTester tester, String label) =>
      tester.getSize(find.byKey(ValueKey<String>(label))).width;

  testWidgets('builder wrapping a key in Padding does not throw', (
    tester,
  ) async {
    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, details) {
        return Padding(padding: const EdgeInsets.all(2), child: details.child);
      },
    );

    expect(find.byType(LayeredKeyboardKey), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the builder is told the slot and the layer of a key', (
    tester,
  ) async {
    const same = KeyBinding(action: KeyboardAction.character('x'), label: 'x');
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'Twice',
        layers: [
          KeyboardLayer.rows('only', [
            [same, same],
          ], showKeyHints: false),
        ],
      ),
    );
    addTearDown(controller.dispose);
    final seen = <KeyBuilderDetails>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboard(
          controller: controller,
          keyBuilder: (context, details) {
            seen.add(details);
            return details.child;
          },
        ),
      ),
    );

    // One binding in two slots: only the slot tells them apart.
    expect(
      {for (final details in seen) details.slotId},
      {'auto:0:0', 'auto:0:1'},
    );
    for (final details in seen) {
      expect(details.binding, same);
      expect(details.layerName, 'only');
      expect(details.showHint, isFalse);
    }
  });

  testWidgets('builder wrapping a key in Tooltip does not throw', (
    tester,
  ) async {
    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, details) {
        return Tooltip(
          message: 'tip-${details.binding.label}',
          child: details.child,
        );
      },
    );

    expect(find.byType(LayeredKeyboardKey), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('builder wrapping a key in Semantics does not throw', (
    tester,
  ) async {
    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, details) {
        return Semantics(
          label: 'wrap-${details.binding.label}',
          child: details.child,
        );
      },
    );

    expect(find.byType(LayeredKeyboardKey), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plain builder widget honors KeyBinding.flex', (tester) async {
    Widget plainBuilder(BuildContext context, KeyBuilderDetails details) {
      return ColoredBox(
        key: ValueKey<String>(details.binding.label ?? ''),
        color: const Color(0xFF336699),
        child: const SizedBox(height: 40),
      );
    }

    await pumpKeyboard(tester, secondFlex: 2, keyBuilder: plainBuilder);
    final narrowWidth = tester.getSize(find.byKey(const ValueKey('a'))).width;
    final wideWidth = tester.getSize(find.byKey(const ValueKey('b'))).width;
    expect(wideWidth, greaterThan(narrowWidth));
    expect(wideWidth / narrowWidth, closeTo(2.0, 0.02));

    await pumpKeyboard(tester, secondFlex: 4, keyBuilder: plainBuilder);
    final narrowerWidth = tester.getSize(find.byKey(const ValueKey('a'))).width;
    final widerWidth = tester.getSize(find.byKey(const ValueKey('b'))).width;
    expect(widerWidth, greaterThan(narrowerWidth));
    expect(widerWidth / narrowerWidth, closeTo(4.0, 0.03));
    expect(widerWidth, greaterThan(wideWidth));
  });

  testWidgets('default keys still honor KeyBinding.flex', (tester) async {
    await pumpKeyboard(tester, secondFlex: 2);

    final keys = find.byType(LayeredKeyboardKey);
    expect(keys, findsNWidgets(2));
    final firstWidth = tester.getSize(keys.at(0)).width;
    final secondWidth = tester.getSize(keys.at(1)).width;
    expect(secondWidth, greaterThan(firstWidth));
    expect(secondWidth / firstWidth, closeTo(2.0, 0.02));
  });

  Widget plainBuilder(BuildContext context, KeyBuilderDetails details) {
    return ColoredBox(
      key: ValueKey<String>(details.binding.label ?? ''),
      color: const Color(0xFF336699),
      child: const SizedBox(height: 40),
    );
  }

  testWidgets('a tiny positive flex is clamped to 1', (tester) async {
    await pumpKeyboard(tester, secondFlex: 0.0001, keyBuilder: plainBuilder);

    // (0.0001 * 1000).round() == 0, which must be clamped up to 1 rather than
    // producing a zero-width slot.
    expect(
      slotWidth(tester, 'a') / slotWidth(tester, 'b'),
      closeTo(1000, 0.01),
    );
  });

  testWidgets('a large flex keeps its ratio', (tester) async {
    await pumpKeyboard(tester, secondFlex: 100000, keyBuilder: plainBuilder);

    // The weight is not capped, so the split follows it exactly.
    expect(
      slotWidth(tester, 'a') / slotWidth(tester, 'b'),
      closeTo(1 / 100000, 1e-9),
    );
  });

  testWidgets('standalone LayeredKeyboardKey has no Expanded descendant', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: keymapWithSecondFlex(1),
    );
    addTearDown(controller.dispose);
    final pressed = ValueNotifier<Set<KeyBinding>>(const <KeyBinding>{});
    addTearDown(pressed.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LayeredKeyboardScope.internal(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
              enableFocusNavigation: false,
              scaleFactor: 1,
              pressedBindings: pressed,
              child: const SizedBox(
                width: 120,
                height: 48,
                child: LayeredKeyboardKey(binding: firstKey),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LayeredKeyboardKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LayeredKeyboardKey),
        matching: find.byWidgetPredicate((widget) => widget is Expanded),
      ),
      findsNothing,
      reason: 'the layout body, not the key, sizes the slot',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a builder returning Expanded is rejected', (tester) async {
    // The layout body owns sizing, so a builder-supplied Expanded has no
    // Flex ancestor. Two keys produce two errors; capture them via the error
    // handler rather than letting the framework turn them into
    // unexpected-test-exceptions.
    final errors = <FlutterErrorDetails>[];
    final previousHandler = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previousHandler);

    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, details) {
        return Expanded(child: details.child);
      },
    );

    expect(errors, isNotEmpty, reason: 'builder-owned flex must be rejected');
    expect(
      errors.first.exception.toString(),
      contains('Incorrect use of ParentDataWidget'),
    );
  });
}
