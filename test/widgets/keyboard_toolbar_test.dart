import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_row.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TextEditingController text;
  late UndoHistoryController history;
  late FocusNode focus;
  late TextInputHandler handler;
  late LayeredKeyboardController keyboard;

  setUp(() {
    text = TextEditingController();
    history = UndoHistoryController();
    focus = FocusNode();
    handler = TextInputHandler();
    keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
      onKeyEvent: (event) => handler.applyAndCapitalize(
        text,
        keyboard,
        event,
        undoController: history,
      ),
    );
  });

  tearDown(() {
    keyboard.dispose();
    focus.dispose();
    history.dispose();
    text.dispose();
  });

  Future<void> pump(
    WidgetTester tester, {
    Widget? toolbar,
    int? rowCount,
    double width = 800,
    KeyboardTheme? theme,
  }) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                EditableText(
                  controller: text,
                  undoController: history,
                  focusNode: focus,
                  autofocus: true,
                  keyboardType: TextInputType.none,
                  style: const TextStyle(fontSize: 16),
                  cursorColor: const Color(0xFF000000),
                  backgroundCursorColor: const Color(0xFF000000),
                ),
                const Spacer(),
                LayeredKeyboard(
                  controller: keyboard,
                  theme: theme ?? KeyboardThemes.gboardLight,
                  toolbar: toolbar,
                  rowCount: rowCount,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder button(String semanticLabel) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.button == true &&
        widget.properties.label == semanticLabel,
  );

  bool? isSelected(WidgetTester tester, String semanticLabel) =>
      tester.widget<Semantics>(button(semanticLabel)).properties.selected;

  Future<void> press(WidgetTester tester, String semanticLabel) async {
    await tester.tap(button(semanticLabel), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  double keyboardHeight(WidgetTester tester) =>
      tester.getSize(find.byType(LayeredKeyboard)).height;

  testWidgets('layer tabs switch layers and show the selected one', (
    tester,
  ) async {
    await pump(
      tester,
      toolbar: const KeyboardToolbar(
        tabs: [
          KeyboardToolbarTab.layer('default', label: 'ABC'),
          KeyboardToolbarTab.layer('symbols', label: '?!'),
          KeyboardToolbarTab.layer('missing', label: 'none'),
        ],
      ),
    );
    expect(isSelected(tester, 'ABC'), isTrue);

    await press(tester, '?!');

    expect(keyboard.currentLayerName, 'symbols');
    expect(isSelected(tester, '?!'), isTrue);
    expect(isSelected(tester, 'ABC'), isFalse);
    expect(
      tester.widget<Semantics>(button('none')).properties.enabled,
      isFalse,
    );
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('keymap tabs switch keymaps and rowCount holds the height', (
    tester,
  ) async {
    await pump(
      tester,
      rowCount: 4,
      toolbar: const KeyboardToolbar(
        tabs: [
          KeyboardToolbarTab.keymap(UsEnKeymap.defaultKeymap, label: 'ABC'),
          KeyboardToolbarTab.keymap(
            CalculatorKeymap.defaultKeymap,
            icon: KeyboardIcons.calculator,
            semanticLabel: 'Calculator',
          ),
        ],
      ),
    );
    final height = keyboardHeight(tester);

    await press(tester, 'Calculator');

    expect(keyboard.keymap, CalculatorKeymap.defaultKeymap);
    expect(isSelected(tester, 'Calculator'), isTrue);
    expect(keyboardHeight(tester), height);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an action button reaches onKeyEvent like a key', (tester) async {
    final events = <KeyboardAction>[];
    keyboard.addKeyEventListener((event) => events.add(event.effectiveAction));
    var recording = 0;
    await pump(
      tester,
      toolbar: KeyboardToolbar(
        items: [
          const KeyboardToolbarItem(
            semanticLabel: 'Select all',
            label: 'All',
            action: KeyboardAction.selectAll(),
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Voice',
            icon: KeyboardIcons.mic,
            onPressed: () => recording++,
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Off',
            label: 'Off',
            enabled: false,
            onPressed: () => recording += 100,
          ),
        ],
      ),
    );

    await press(tester, 'Select all');
    await press(tester, 'Voice');
    await press(tester, 'Off');

    expect(events, [const KeyboardAction.selectAll()]);
    expect(recording, 1);
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('undo and redo drive the text field history', (tester) async {
    await pump(
      tester,
      toolbar: const KeyboardToolbar(
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Undo',
            icon: KeyboardIcons.undo,
            action: KeyboardAction.undo(),
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Redo',
            icon: KeyboardIcons.redo,
            action: KeyboardAction.redo(),
          ),
        ],
      ),
    );
    // The field records history in 500 ms groups.
    await tester.pump(const Duration(seconds: 1));
    keyboard.tapKey(KeyDefinition.char('a'));
    await tester.pump(const Duration(seconds: 1));
    keyboard.tapKey(KeyDefinition.char('b'));
    await tester.pump(const Duration(seconds: 1));
    expect(text.text, 'ab');

    await press(tester, 'Undo');
    expect(text.text, 'a');

    await press(tester, 'Redo');
    expect(text.text, 'ab');
  });

  testWidgets('a crowded toolbar scrolls without overflowing', (tester) async {
    await pump(
      tester,
      width: 280,
      toolbar: KeyboardToolbar(
        tabs: [
          for (var i = 0; i < 8; i++)
            KeyboardToolbarTab.layer('default', label: 'Tab $i'),
        ],
        items: [
          for (var i = 0; i < 8; i++)
            KeyboardToolbarItem(
              semanticLabel: 'Item $i',
              icon: KeyboardIcons.mic,
              onPressed: () {},
            ),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    // The trailing action stays visible.
    expect(button('Item 7').hitTestable(), findsOneWidget);
  });

  for (final (name, theme) in [
    ('Gboard', KeyboardThemes.gboardLight),
    ('iOS', KeyboardThemes.iosLight),
    ('Material', KeyboardThemes.materialLight),
  ]) {
    for (final width in [390.0, 800.0]) {
      testWidgets('$name buttons are evenly spaced at width $width', (
        tester,
      ) async {
        await pump(
          tester,
          width: width,
          theme: theme,
          toolbar: const KeyboardToolbar(
            tabs: [KeyboardToolbarTab.layer('default', label: 'ABC')],
          ),
        );

        final pill = tester.getRect(
          find.descendant(
            of: button('ABC'),
            matching: find.byType(DecoratedBox),
          ),
        );
        final strip = tester.getRect(find.byType(KeyboardToolbar));
        final row = tester.getRect(find.byType(KeyboardRow).first);
        final scaled = tester.widget<KeyboardRow>(
          find.byType(KeyboardRow).first,
        );
        final scope = LayeredKeyboardScope.of(
          tester.element(find.byWidget(scaled)),
        );
        final keycapTop = row.top + scope.theme.effectiveVerticalKeySpacing / 2;

        expect(
          pill.top - strip.top,
          moreOrLessEquals(keycapTop - pill.bottom, epsilon: 0.5),
        );
      });
    }
  }

  testWidgets('hovering highlights enabled buttons only', (tester) async {
    await pump(
      tester,
      toolbar: KeyboardToolbar(
        tabs: const [
          KeyboardToolbarTab.layer('default', label: 'ABC'),
          KeyboardToolbarTab.layer('symbols', label: '?!'),
        ],
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Off',
            label: 'Off',
            enabled: false,
            onPressed: () {},
          ),
        ],
      ),
    );
    Color? fill(String label) =>
        (tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: button(label),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration
                as ShapeDecoration)
            .color;
    final selected = fill('ABC');
    expect(fill('?!'), isNull);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);

    await mouse.moveTo(tester.getCenter(button('?!')));
    await tester.pump();
    expect(fill('?!'), isNotNull);

    await mouse.moveTo(tester.getCenter(button('ABC')));
    await tester.pump();
    expect(fill('?!'), isNull);
    expect(fill('ABC'), isNot(selected));

    await mouse.moveTo(tester.getCenter(button('Off')));
    await tester.pump();
    expect(fill('Off'), isNull);
  });

  testWidgets('the toolbar takes no height when absent', (tester) async {
    await pump(tester);
    final plain = keyboardHeight(tester);

    await pump(
      tester,
      toolbar: const KeyboardToolbar(
        tabs: [KeyboardToolbarTab.layer('default', label: 'ABC')],
      ),
    );

    expect(keyboardHeight(tester), greaterThan(plain));
    expect(keyboardHeight(tester) - plain, lessThanOrEqualTo(48));
  });
}
