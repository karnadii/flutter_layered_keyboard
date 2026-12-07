import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The row owns [Expanded] so a custom `keyBuilder`
/// may wrap [LayeredKeyboardKey] in other widgets.
void main() {
  const firstKey = KeyDefinition(
    action: KeyboardAction.character('a'),
    label: 'a',
  );
  const secondKey = KeyDefinition(
    action: KeyboardAction.character('b'),
    label: 'b',
  );

  KeyboardKeymap keymapWithSecondFlex(double secondFlex) => KeyboardKeymap(
    name: 'key-builder-test',
    defaultLayerName: 'default',
    layers: {
      'default': KeyboardLayer(
        name: 'default',
        rows: [
          [firstKey.copyWith(flex: 1), secondKey.copyWith(flex: secondFlex)],
        ],
      ),
    },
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
              width: 400,
              minWidth: 400,
              maxWidth: 400,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
              keyBuilder: keyBuilder,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  /// The flex of the [Expanded] the row installed for the slot holding [label].
  int slotFlex(WidgetTester tester, String label) {
    return tester
        .widget<Expanded>(
          find.ancestor(
            of: find.byKey(ValueKey<String>(label)),
            matching: find.byWidgetPredicate((widget) => widget is Expanded),
          ),
        )
        .flex;
  }

  testWidgets('builder wrapping a key in Padding does not throw', (
    tester,
  ) async {
    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, definition, child) {
        return Padding(padding: const EdgeInsets.all(2), child: child);
      },
    );

    expect(find.byType(LayeredKeyboardKey), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('builder wrapping a key in Tooltip does not throw', (
    tester,
  ) async {
    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, definition, child) {
        return Tooltip(message: 'tip-${definition.label}', child: child);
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
      keyBuilder: (context, definition, child) {
        return Semantics(label: 'wrap-${definition.label}', child: child);
      },
    );

    expect(find.byType(LayeredKeyboardKey), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plain builder widget honors KeyDefinition.flex', (
    tester,
  ) async {
    Widget plainBuilder(
      BuildContext context,
      KeyDefinition definition,
      Widget child,
    ) {
      return ColoredBox(
        key: ValueKey<String>(definition.label ?? ''),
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

  testWidgets('default keys still honor KeyDefinition.flex', (tester) async {
    await pumpKeyboard(tester, secondFlex: 2);

    final keys = find.byType(LayeredKeyboardKey);
    expect(keys, findsNWidgets(2));
    final firstWidth = tester.getSize(keys.at(0)).width;
    final secondWidth = tester.getSize(keys.at(1)).width;
    expect(secondWidth, greaterThan(firstWidth));
    expect(secondWidth / firstWidth, closeTo(2.0, 0.02));
  });

  Widget plainBuilder(
    BuildContext context,
    KeyDefinition definition,
    Widget child,
  ) {
    return ColoredBox(
      key: ValueKey<String>(definition.label ?? ''),
      color: const Color(0xFF336699),
      child: const SizedBox(height: 40),
    );
  }

  testWidgets('a tiny positive flex is clamped to 1', (tester) async {
    await pumpKeyboard(tester, secondFlex: 0.0001, keyBuilder: plainBuilder);

    // (0.0001 * 1000).round() == 0, which must be clamped up to 1 rather than
    // producing a zero-flex Expanded.
    expect(slotFlex(tester, 'a'), 1000);
    expect(slotFlex(tester, 'b'), 1);
  });

  testWidgets('a large flex is clamped to 10000', (tester) async {
    await pumpKeyboard(tester, secondFlex: 100000, keyBuilder: plainBuilder);

    // (100000 * 1000) is clamped down to the row's maximum flex of 10000.
    expect(slotFlex(tester, 'a'), 1000);
    expect(slotFlex(tester, 'b'), 10000);
  });

  testWidgets('standalone LayeredKeyboardKey has no Expanded descendant', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: keymapWithSecondFlex(1),
    );
    addTearDown(controller.dispose);
    final pressed = ValueNotifier<Set<KeyDefinition>>(const <KeyDefinition>{});
    addTearDown(pressed.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LayeredKeyboardScope(
              controller: controller,
              theme: KeyboardThemes.gboardLight,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
              enableFocusNavigation: false,
              scaleFactor: 1,
              pressedKeys: pressed,
              child: const SizedBox(
                width: 120,
                height: 48,
                child: LayeredKeyboardKey(definition: firstKey),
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
      reason: 'the row, not the key, owns the flex wrapper',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a builder returning Expanded is rejected', (tester) async {
    // The row owns flex, so a builder-supplied Expanded competes with it. Two
    // keys produce two errors; capture them via the error handler rather than
    // letting the framework turn them into unexpected-test-exceptions.
    final errors = <FlutterErrorDetails>[];
    final previousHandler = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previousHandler);

    await pumpKeyboard(
      tester,
      secondFlex: 1,
      keyBuilder: (context, definition, child) {
        return Expanded(child: child);
      },
    );

    expect(errors, isNotEmpty, reason: 'builder-owned flex must be rejected');
    expect(
      errors.first.exception.toString(),
      contains('Incorrect use of ParentDataWidget'),
    );
  });
}
