import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/panel_kit.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TextEditingController text;
  late UndoHistoryController history;
  late FocusNode focus;
  late TextEditingControllerTarget target;
  late LayeredKeyboardController keyboard;

  setUp(() {
    text = TextEditingController();
    history = UndoHistoryController();
    focus = FocusNode();
    target = TextEditingControllerTarget(text, undoController: history);
    keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    keyboard.attachTarget(target);
  });

  tearDown(() {
    keyboard.dispose();
    target.dispose();
    focus.dispose();
    history.dispose();
    text.dispose();
  });

  Future<void> pump(
    WidgetTester tester, {
    Widget? toolbar,
    double? bodyUnits,
    double width = 800,
    KeyboardTheme? theme,
    KeyboardStrings? strings,
    Map<String, KeyboardPanel> panels = const {},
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
                  theme: theme ?? KeyboardTheme.materialLight,
                  toolbar: toolbar,
                  strings: strings,
                  sizing: KeyboardSizing.stretched(bodyUnits: bodyUnits),
                  panels: panels,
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

  testWidgets('keymap tabs switch keymaps and bodyUnits holds the height', (
    tester,
  ) async {
    await pump(
      tester,
      bodyUnits: 6,
      toolbar: KeyboardToolbar(
        tabs: [
          KeyboardToolbarTab.keymap(UsEnKeymap.standard, label: 'ABC'),
          KeyboardToolbarTab.keymap(
            DigitPadKeymap.standard,
            icon: KeyboardIcons.calculator,
            semanticLabel: 'Digits',
          ),
        ],
      ),
    );
    final height = keyboardHeight(tester);

    await press(tester, 'Digits');

    expect(keyboard.keymap, DigitPadKeymap.standard);
    expect(isSelected(tester, 'Digits'), isTrue);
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
            isEnabled: false,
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
    KeyboardRuntime.of(keyboard).tapBinding(KeyBinding.character('a'));
    await tester.pump(const Duration(seconds: 1));
    KeyboardRuntime.of(keyboard).tapBinding(KeyBinding.character('b'));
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
    ('Gboard', KeyboardTheme.materialLight),
    ('iOS', KeyboardTheme.iosLight),
    ('Material', KeyboardTheme.materialLight),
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
        final key = find.byType(LayeredKeyboardKey).first;
        final keyRect = tester.getRect(key);
        final scope = LayeredKeyboardScope.of(tester.element(key));
        final keycapTop =
            keyRect.top + scope.theme.effectiveVerticalKeySpacing / 2;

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
            isEnabled: false,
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
    await tester.pumpAndSettle();
    expect(fill('?!'), isNotNull);

    await mouse.moveTo(tester.getCenter(button('ABC')));
    await tester.pumpAndSettle();
    expect(fill('?!'), isNull);
    expect(fill('ABC'), isNot(selected));

    await mouse.moveTo(tester.getCenter(button('Off')));
    await tester.pumpAndSettle();
    expect(fill('Off'), isNull);
  });

  Color? fillOf(WidgetTester tester, String label) =>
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

  testWidgets('only a prominent button is filled at rest', (tester) async {
    const theme = KeyboardTheme.materialLight;
    Future<void> show({required bool isOn}) async {
      await pump(
        tester,
        theme: theme,
        toolbar: KeyboardToolbar(
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Clipboard',
              icon: KeyboardIcons.undo,
              isSelected: isOn,
              onPressed: () {},
            ),
            KeyboardToolbarItem(
              semanticLabel: 'Voice',
              icon: KeyboardIcons.mic,
              isProminent: true,
              isSelected: isOn,
              onPressed: () {},
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(isOn: false);
    expect(fillOf(tester, 'Clipboard'), isNull);
    expect(fillOf(tester, 'Voice'), theme.actionKeyColor);

    await show(isOn: true);
    expect(
      fillOf(tester, 'Clipboard'),
      theme.primaryKeyColor!.withValues(alpha: 0.18),
    );
    expect(fillOf(tester, 'Voice'), theme.primaryKeyColor);
  });

  testWidgets('icon buttons are round and line up with the outer keys', (
    tester,
  ) async {
    await pump(
      tester,
      toolbar: KeyboardToolbar(
        tabs: const [
          KeyboardToolbarTab.layer(
            'default',
            icon: KeyboardIcons.language,
            semanticLabel: 'Letters',
          ),
        ],
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Voice',
            icon: KeyboardIcons.mic,
            onPressed: () {},
          ),
        ],
      ),
    );
    Rect surface(String label) => tester.getRect(
      find.descendant(of: button(label), matching: find.byType(DecoratedBox)),
    );
    final voice = surface('Voice');
    expect(voice.width, voice.height);

    final key = find.byType(LayeredKeyboardKey).first;
    final gap = LayeredKeyboardScope.of(
      tester.element(key),
    ).theme.effectiveHorizontalKeySpacing;
    final keyboard = tester.getRect(find.byType(LayeredKeyboard));
    expect(surface('Letters').left - keyboard.left, closeTo(gap, 0.1));
    expect(keyboard.right - voice.right, closeTo(gap, 0.1));
  });

  for (final width in [300.0, 390.0, 800.0]) {
    testWidgets('a panel header takes the place of the toolbar at $width', (
      tester,
    ) async {
      await pump(
        tester,
        width: width,
        panels: {
          'clips': KeyboardPanel(
            showToolbar: false,
            builder: (context, panel) => Column(
              children: [
                KeyboardPanelHeader(onBack: panel.close, title: 'Clipboard'),
                const Expanded(child: SizedBox.expand(key: Key('content'))),
              ],
            ),
          ),
        },
        toolbar: const KeyboardToolbar(
          tabs: [
            KeyboardToolbarTab.layer(
              'default',
              icon: KeyboardIcons.language,
              semanticLabel: 'Letters',
            ),
          ],
        ),
      );
      final tab = tester.getRect(button('Letters'));
      final height = keyboardHeight(tester);

      keyboard.panels.open('clips');
      await tester.pumpAndSettle();

      expect(tester.getRect(button('Back')).topLeft, tab.topLeft);
      expect(find.text('Clipboard'), findsOneWidget);
      final back = tester.getRect(
        find.descendant(
          of: button('Back'),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(
        tester.getRect(find.byKey(const Key('content'))).top - back.bottom,
        moreOrLessEquals(
          back.top - tester.getRect(find.byType(LayeredKeyboard)).top,
          epsilon: 0.1,
        ),
      );
      expect(keyboardHeight(tester), height);

      await press(tester, 'Back');
      expect(keyboard.panels.topPanelId, isNull);
    });
  }

  testWidgets('the private mode item shows the switch state', (tester) async {
    // The item is built once, as a host would, and kept in the toolbar.
    final item = KeyboardToolbarItem.privateMode(keyboard);
    expect(item.semanticLabel, isNull);
    expect(item.icon, KeyboardIcons.privateMode);
    expect(item.isProminent, isFalse);
    await pump(tester, toolbar: KeyboardToolbar(items: [item]));

    bool? enabled() =>
        tester.widget<Semantics>(button('Private mode')).properties.enabled;
    expect(button('Private mode'), findsOneWidget);
    expect(isSelected(tester, 'Private mode'), isFalse);
    expect(enabled(), isTrue);

    await press(tester, 'Private mode');
    expect(keyboard.isPrivateModeOn, isTrue);
    expect(keyboard.isPrivate, isTrue);
    expect(isSelected(tester, 'Private mode'), isTrue);
    expect(item.isProminent, isTrue, reason: 'filled while private');
    expect(item.fill, 1, reason: 'the masks solidify while private');
    expect(enabled(), isTrue);

    await press(tester, 'Private mode');
    expect(keyboard.isPrivateModeOn, isFalse);
    expect(isSelected(tester, 'Private mode'), isFalse);
    expect(item.isProminent, isFalse);
    expect(item.fill, 0, reason: 'outline otherwise');
    expect(enabled(), isTrue);

    // The field's wish selects it and turns it off for touches.
    KeyboardRuntime.of(keyboard).isFieldPrivate = true;
    await tester.pumpAndSettle();
    expect(isSelected(tester, 'Private mode'), isTrue);
    expect(item.isProminent, isTrue);
    expect(enabled(), isFalse);

    await press(tester, 'Private mode');
    expect(keyboard.isPrivateModeOn, isFalse);
    expect(keyboard.isPrivate, isTrue);
    expect(focus.hasFocus, isTrue);

    KeyboardRuntime.of(keyboard).isFieldPrivate = false;
    await tester.pumpAndSettle();
    expect(isSelected(tester, 'Private mode'), isFalse);
    expect(enabled(), isTrue);
  });

  testWidgets('the private mode item speaks the keyboard language', (
    tester,
  ) async {
    await pump(
      tester,
      strings: const KeyboardStrings(privateMode: 'Mode privé'),
      toolbar: KeyboardToolbar(
        items: [KeyboardToolbarItem.privateMode(keyboard)],
      ),
    );

    expect(button('Mode privé'), findsOneWidget);
    expect(button('Private mode'), findsNothing);

    // An explicit name wins over the keyboard's word.
    await pump(
      tester,
      strings: const KeyboardStrings(privateMode: 'Mode privé'),
      toolbar: KeyboardToolbar(
        items: [
          KeyboardToolbarItem.privateMode(
            keyboard,
            semanticLabel: 'Confidential',
          ),
        ],
      ),
    );

    expect(button('Confidential'), findsOneWidget);
    expect(button('Mode privé'), findsNothing);
  });

  testWidgets('leading items sit before the tabs at the far left', (
    tester,
  ) async {
    var presses = 0;
    await pump(
      tester,
      toolbar: KeyboardToolbar(
        leadingItems: [
          KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            fill: 1,
            onPressed: () => presses++,
          ),
        ],
        tabs: const [KeyboardToolbarTab.layer('default', label: 'ABC')],
        items: const [
          KeyboardToolbarItem(
            semanticLabel: 'Trail',
            icon: KeyboardIcons.undo,
            action: KeyboardAction.undo(),
          ),
        ],
      ),
    );

    final leadX = tester.getCenter(button('Menu')).dx;
    final tabX = tester.getCenter(button('ABC')).dx;
    final trailX = tester.getCenter(button('Trail')).dx;
    expect(leadX, lessThan(tabX));
    expect(tabX, lessThan(trailX));

    await press(tester, 'Menu');
    expect(presses, 1);
    expect(
      tester.widget<Icon>(find.byIcon(KeyboardIcons.gridView)).fill,
      1,
      reason: 'the item fill reaches the icon',
    );
  });

  testWidgets('without tabs every button spreads evenly across the width', (
    tester,
  ) async {
    await pump(
      tester,
      width: 390,
      toolbar: const KeyboardToolbar(
        leadingItems: [
          KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            fill: 1,
            action: KeyboardAction.noop(),
          ),
        ],
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'One',
            icon: KeyboardIcons.undo,
            action: KeyboardAction.undo(),
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Two',
            icon: KeyboardIcons.redo,
            action: KeyboardAction.redo(),
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Three',
            icon: KeyboardIcons.mic,
            action: KeyboardAction.noop(),
          ),
        ],
        trailingItems: [
          KeyboardToolbarItem(
            semanticLabel: 'Mic',
            icon: KeyboardIcons.mic,
            action: KeyboardAction.noop(),
          ),
        ],
      ),
    );

    double centerX(String label) => tester.getCenter(button(label)).dx;
    // Five buttons in equal shares of the 390 width: centres a fifth
    // of the way into each share, gaps all the same, left to right.
    const labels = ['Menu', 'One', 'Two', 'Three', 'Mic'];
    for (var i = 0; i < labels.length; i++) {
      expect(centerX(labels[i]), closeTo((i + 0.5) * 390 / 5, 2));
    }
    for (var i = 1; i < labels.length; i++) {
      expect(
        centerX(labels[i]) - centerX(labels[i - 1]),
        closeTo(390 / 5, 1),
        reason: '${labels[i - 1]} to ${labels[i]}',
      );
    }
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

  group('KeyboardBarButton hold, focus, metrics, and RTL header', () {
    testWidgets(
      'onHoldChanged fires false on disable, callback clear, and dispose, and '
      'ignores other pointers',
      (tester) async {
        final events = <bool>[];
        var enabled = true;
        var hasHold = true;
        var showButton = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(400, 800)),
              child: LayeredKeyboardOverlay(
                controller: keyboard,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setHostState = setState;
                    if (!showButton) return const SizedBox.shrink();
                    return KeyboardBar(
                      children: [
                        KeyboardBarButton(
                          semanticLabel: 'Hold',
                          label: 'Hold',
                          isEnabled: enabled,
                          onPressed: () {},
                          onHoldChanged: hasHold ? events.add : null,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final center = tester.getCenter(button('Hold'));
        final g1 = await tester.startGesture(center, pointer: 1);
        await tester.pump();
        expect(events, [true]);

        // Second pointer down/up must not interfere with the active hold.
        final g2 = await tester.startGesture(center, pointer: 2);
        await tester.pump();
        await g2.up();
        await tester.pump();
        expect(events, [true]);

        // Disabling while held releases the hold.
        setHostState(() => enabled = false);
        await tester.pump();
        expect(events, [true, false]);

        // Lifting the first pointer after disable does not emit a duplicate false.
        await g1.up();
        await tester.pump();
        expect(events, [true, false]);

        // Re-enable, hold again, then clear onHoldChanged -> calls old callback(false).
        setHostState(() => enabled = true);
        await tester.pump();
        final g3 = await tester.startGesture(center, pointer: 3);
        await tester.pump();
        expect(events, [true, false, true]);
        setHostState(() => hasHold = false);
        await tester.pump();
        expect(events, [true, false, true, false]);
        await g3.up();
        await tester.pump();

        // Restore hold, hold again, then dispose -> calls onHoldChanged(false).
        setHostState(() => hasHold = true);
        await tester.pump();
        final g4 = await tester.startGesture(center, pointer: 4);
        await tester.pump();
        expect(events, [true, false, true, false, true]);
        setHostState(() => showButton = false);
        await tester.pump();
        expect(events, [true, false, true, false, true, false]);
        await g4.up();
        await tester.pump();
      },
    );

    testWidgets('KeyboardBarMetrics compares by value', (tester) async {
      late KeyboardBarMetrics first;
      late KeyboardBarMetrics second;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: LayeredKeyboardOverlay(
              controller: keyboard,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
              child: Builder(
                builder: (context) {
                  final scope = LayeredKeyboardScope.of(context);
                  first = KeyboardBarMetrics.of(scope);
                  second = KeyboardBarMetrics.of(scope);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    testWidgets('KeyboardPanelHeader applies start padding in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: LayeredKeyboardOverlay(
              controller: keyboard,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
              child: SizedBox(
                width: 300,
                child: KeyboardPanelHeader(onBack: () {}, title: 'Panel'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final padding = tester.widget<Padding>(
        find
            .ancestor(of: find.text('Panel'), matching: find.byType(Padding))
            .first,
      );
      final resolved = padding.padding.resolve(TextDirection.rtl);
      expect(resolved.right, greaterThan(resolved.left));
    });
  });
}
