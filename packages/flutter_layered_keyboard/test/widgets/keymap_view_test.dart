import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _twoLayerKeymap() => Keymap(
  name: 'view',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [KeyBinding.character('a'), KeyBinding.character('b')],
    ]),
    KeyboardLayer.rows('lower', [
      [KeyBinding.character('x'), KeyBinding.character('y')],
    ]),
  ],
);

Keymap _otherKeymap() => Keymap(
  name: 'view',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [KeyBinding.character('c'), KeyBinding.character('d')],
    ]),
    KeyboardLayer.rows('lower', [
      [KeyBinding.character('z'), KeyBinding.character('w')],
    ]),
  ],
);

Widget _hosted(Widget child) {
  return WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, _) => Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: 400, child: child),
    ),
  );
}

void main() {
  group('KeymapView', () {
    testWidgets('shows the default layer in display mode', (tester) async {
      await tester.pumpWidget(_hosted(KeymapView(keymap: _twoLayerKeymap())));
      await tester.pumpAndSettle();

      expect(find.text('a'), findsOneWidget);
      expect(find.text('b'), findsOneWidget);
      expect(find.text('x'), findsNothing);

      await tester.tap(find.text('a'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('a'), findsOneWidget);
    });

    testWidgets('shows the named layer', (tester) async {
      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _twoLayerKeymap(), layerName: 'lower')),
      );
      await tester.pumpAndSettle();

      expect(find.text('x'), findsOneWidget);
      expect(find.text('a'), findsNothing);
    });

    testWidgets('switches when the layer name changes', (tester) async {
      await tester.pumpWidget(_hosted(KeymapView(keymap: _twoLayerKeymap())));
      await tester.pumpAndSettle();
      expect(find.text('a'), findsOneWidget);

      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _twoLayerKeymap(), layerName: 'lower')),
      );
      await tester.pumpAndSettle();

      expect(find.text('x'), findsOneWidget);
      expect(find.text('a'), findsNothing);
    });

    testWidgets('switches when the keymap changes', (tester) async {
      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _twoLayerKeymap(), layerName: 'lower')),
      );
      await tester.pumpAndSettle();
      expect(find.text('x'), findsOneWidget);

      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _otherKeymap(), layerName: 'lower')),
      );
      await tester.pumpAndSettle();

      expect(find.text('z'), findsOneWidget);
      expect(find.text('x'), findsNothing);
    });

    testWidgets('keeps its derived theme between rebuilds', (tester) async {
      final keymap = _twoLayerKeymap();
      await tester.pumpWidget(_hosted(KeymapView(keymap: keymap)));
      await tester.pumpAndSettle();
      KeyboardTheme shownTheme() =>
          tester.widget<LayeredKeyboard>(find.byType(LayeredKeyboard)).theme!;
      final first = shownTheme();

      await tester.pumpWidget(_hosted(KeymapView(keymap: keymap)));
      await tester.pumpAndSettle();
      expect(identical(shownTheme(), first), isTrue);

      // The platform preset passed explicitly is another input: a host theme
      // keeps its board, while the view's own default is transparent.
      await tester.pumpWidget(
        _hosted(KeymapView(keymap: keymap, theme: KeyboardTheme.materialLight)),
      );
      await tester.pumpAndSettle();
      expect(
        shownTheme().board.backgroundColor,
        KeyboardTheme.materialLight.board.backgroundColor,
      );

      await tester.pumpWidget(
        _hosted(KeymapView(keymap: keymap, theme: KeyboardTheme.materialDark)),
      );
      await tester.pumpAndSettle();
      expect(identical(shownTheme(), first), isFalse);
    });

    testWidgets('several views show several layers at once', (tester) async {
      final keymap = _twoLayerKeymap();
      await tester.pumpWidget(
        _hosted(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KeymapView(keymap: keymap),
              KeymapView(keymap: keymap, layerName: 'lower'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(KeymapView), findsNWidgets(2));
      expect(find.text('a'), findsOneWidget);
      expect(find.text('x'), findsOneWidget);
    });

    testWidgets('an outside controller is switched and not disposed', (
      tester,
    ) async {
      final keymap = _twoLayerKeymap();
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _hosted(
          KeymapView(
            keymap: keymap,
            layerName: 'lower',
            controller: controller,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.currentLayerName, 'lower');
      expect(find.text('x'), findsOneWidget);

      await tester.pumpWidget(_hosted(const SizedBox.shrink()));
      await tester.pumpAndSettle();
      // Still the host's controller to use and dispose.
      expect(controller.keymap, keymap);
      controller.showPressed('auto:0:0', isPressed: true);
      expect(controller.pressedKeyIds.value, {'auto:0:0'});
      controller.clearShownPressed();
    });

    testWidgets('select mode forwards selections', (tester) async {
      final selections = <KeySelection>[];
      await tester.pumpWidget(
        _hosted(
          KeymapView(
            keymap: _twoLayerKeymap(),
            interaction: KeyboardInteraction.select,
            onKeySelected: selections.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('b'));
      await tester.pumpAndSettle();

      expect(selections, hasLength(1));
      expect(selections.single.slotId, 'auto:0:1');
      expect(selections.single.layerName, 'base');
    });

    testWidgets('strings are spoken for preset marks', (tester) async {
      final marks = KeyMarks({'auto:0:0': const KeyMark.success()});
      addTearDown(marks.dispose);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _hosted(
          KeymapView(
            keymap: _twoLayerKeymap(),
            marks: marks,
            strings: const KeyboardStrings(tested: 'essayé'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final data = tester.getSemantics(find.text('a')).getSemanticsData();
      expect(data.label, 'a, essayé');
      handle.dispose();
    });

    test('typing interaction is rejected', () {
      expect(
        () => KeymapView(
          keymap: _twoLayerKeymap(),
          interaction: KeyboardInteraction.typing,
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('select or display'),
          ),
        ),
      );
    });

    testWidgets('an unknown layer name is an error', (tester) async {
      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _twoLayerKeymap(), layerName: 'missing')),
      );
      await tester.pumpAndSettle();

      final error = tester.takeException();
      expect(
        error,
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          allOf(contains('missing'), contains('view')),
        ),
      );
    });

    testWidgets('switching to an unknown layer name is an error', (
      tester,
    ) async {
      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _twoLayerKeymap(), layerName: 'lower')),
      );
      await tester.pumpAndSettle();
      expect(find.text('x'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _hosted(KeymapView(keymap: _twoLayerKeymap(), layerName: 'missing')),
      );
      await tester.pumpAndSettle();

      final error = tester.takeException();
      expect(
        error,
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('missing'),
        ),
      );
    });

    testWidgets(
      'swapping from internal controller to external controller does not throw',
      (tester) async {
        final keymap = _twoLayerKeymap();
        await tester.pumpWidget(_hosted(KeymapView(keymap: keymap)));
        await tester.pumpAndSettle();

        final external = LayeredKeyboardController(keymap: keymap);
        addTearDown(external.dispose);
        await tester.pumpWidget(
          _hosted(KeymapView(keymap: keymap, controller: external)),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('a'), findsOneWidget);
      },
    );
  });
}
