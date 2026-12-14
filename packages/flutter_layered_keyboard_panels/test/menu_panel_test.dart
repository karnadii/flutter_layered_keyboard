import 'package:flutter/gestures.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<
    ({
      LayeredKeyboardController keyboard,
      ClipboardPanelController clipboard,
      TextEditingController field,
      List<LayeredKeyboardEvent> events,
    })
  >
  pumpInput(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    final clipboard = ClipboardPanelController();
    final field = TextEditingController(text: 'hello');
    final events = <LayeredKeyboardEvent>[];
    keyboard.addKeyEventListener(events.add);
    addTearDown(keyboard.dispose);
    addTearDown(clipboard.dispose);
    addTearDown(field.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboardInput(
          controller: keyboard,
          clipboardHistory: clipboard,
          keyboardBuilder: (context, details) => LayeredKeyboard(
            controller: details.controller,
            theme: KeyboardTheme.materialDark,
            feedback: details.feedback,
            panels: {
              ...MenuPanel.panels(),
              ...EmojiPanel.panels(),
              ...ClipboardPanel.panels(controller: clipboard),
              ...TextEditingPanel.panels(),
            },
          ),
          child: Scaffold(body: TextField(controller: field, autofocus: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (
      keyboard: keyboard,
      clipboard: clipboard,
      field: field,
      events: events,
    );
  }

  Future<void> openMenu(
    WidgetTester tester,
    LayeredKeyboardController keyboard,
  ) async {
    keyboard.panels.open(KeyboardPanelIds.menu);
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsOneWidget);
  }

  /// Whether the menu item announced as [label] is enabled.
  bool? itemEnabled(WidgetTester tester, String label) {
    return tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == label,
          ),
        )
        .properties
        .enabled;
  }

  /// Whether the menu item announced as [label] is selected.
  bool? itemSelected(WidgetTester tester, String label) {
    return tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == label,
          ),
        )
        .properties
        .selected;
  }

  /// Turns the menu's pages until [label] is built and visible.
  Future<void> scrollToLabel(WidgetTester tester, String label) async {
    final finder = find.text(label);
    if (finder.evaluate().isEmpty) {
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
      await tester.pumpAndSettle();
    }
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }
  }

  /// Taps the menu item announced as [label], scrolling it into view.
  Future<void> tapItem(WidgetTester tester, String label) async {
    await scrollToLabel(tester, label);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == label,
      ),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('items open their panels and placeholders are disabled', (
    tester,
  ) async {
    final env = await pumpInput(tester);
    await openMenu(tester, env.keyboard);

    // Undo and Redo share a row.
    expect(
      tester.getCenter(find.text('Undo')).dy,
      closeTo(tester.getCenter(find.text('Redo')).dy, 1),
    );

    // Emoji opens in place of the menu; closing it returns to the
    // keyboard, not to the menu.
    await tapItem(tester, 'Emoji');
    expect(find.byType(EmojiPanel), findsOneWidget);
    expect(env.keyboard.panels.stack, [KeyboardPanelIds.emoji]);
    env.keyboard.panels.close();
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsNothing);
    expect(env.keyboard.panels.stack, isEmpty);

    await openMenu(tester, env.keyboard);
    await tapItem(tester, 'Clipboard');
    expect(find.byType(ClipboardPanel), findsOneWidget);
    expect(env.keyboard.panels.stack, [KeyboardPanelIds.clipboard]);
    env.keyboard.panels.close();
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsNothing);

    await openMenu(tester, env.keyboard);
    await tapItem(tester, 'Text editing');
    expect(find.byType(TextEditingPanel), findsOneWidget);
    expect(env.keyboard.panels.stack, [KeyboardPanelIds.textEditing]);
    env.keyboard.panels.close();
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsNothing);

    await openMenu(tester, env.keyboard);

    // Undo and Redo dispatch their actions.
    env.events.clear();
    await tapItem(tester, 'Undo');
    expect(
      env.events.any(
        (event) => event.effectiveAction == const KeyboardAction.undo(),
      ),
      isTrue,
    );
    env.events.clear();
    await tapItem(tester, 'Redo');
    expect(
      env.events.any(
        (event) => event.effectiveAction == const KeyboardAction.redo(),
      ),
      isTrue,
    );

    // Private mode toggles from the menu and shows itself selected.
    await scrollToLabel(tester, 'Private mode');
    expect(itemEnabled(tester, 'Private mode'), isTrue);
    expect(itemSelected(tester, 'Private mode'), isFalse);
    await tapItem(tester, 'Private mode');
    expect(env.keyboard.isPrivateModeOn, isTrue);
    expect(itemSelected(tester, 'Private mode'), isTrue);
    expect(
      find.byIcon(KeyboardIcons.done),
      findsOneWidget,
      reason: 'the switched-on row carries a check',
    );
    expect(
      tester.widget<Icon>(find.byIcon(KeyboardIcons.privateMode)).fill,
      1,
      reason: 'the masks solidify while private',
    );
    await tapItem(tester, 'Private mode');
    expect(env.keyboard.isPrivateModeOn, isFalse);
    expect(itemSelected(tester, 'Private mode'), isFalse);
    expect(find.byIcon(KeyboardIcons.done), findsNothing);
    expect(
      tester.widget<Icon>(find.byIcon(KeyboardIcons.privateMode)).fill,
      0,
      reason: 'outline otherwise',
    );

    // Not built yet: they come after everything that works, on the
    // next page, shown but disabled.
    for (final label in ['One-handed', 'Resize', 'Floating']) {
      await scrollToLabel(tester, label);
      expect(itemEnabled(tester, label), isFalse, reason: label);
    }
  });

  testWidgets('emoji search still stacks over emoji opened from the menu', (
    tester,
  ) async {
    final env = await pumpInput(tester);
    await openMenu(tester, env.keyboard);

    await tapItem(tester, 'Emoji');
    expect(env.keyboard.panels.stack, [KeyboardPanelIds.emoji]);

    await tester.tap(find.byKey(const ValueKey('emoji-panel-search-pill')));
    await tester.pumpAndSettle();
    expect(env.keyboard.panels.stack, [
      KeyboardPanelIds.emoji,
      KeyboardPanelIds.emojiSearch,
    ]);

    // Closing search returns to emoji; closing emoji returns to the
    // keyboard. The menu is not reopened either way.
    env.keyboard.panels.close();
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPanel), findsOneWidget);

    env.keyboard.panels.close();
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPanel), findsNothing);
    expect(find.byType(MenuPanel), findsNothing);
    expect(env.keyboard.panels.stack, isEmpty);
  });

  testWidgets('dots turn pages; compact rows scroll instead of clipping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(keyboard.dispose);

    // A keyboard 200dp tall: three minimum rows, the header and the
    // dots do not all fit, so the last row must scroll into reach
    // instead of being cut off.
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(
            controller: keyboard,
            sizing: const KeyboardSizing.stretched(height: 200),
            behavior: const KeyboardBehavior(enableFocusNavigation: true),
            panels: MenuPanel.panels(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openMenu(tester, keyboard);

    // The dots are buttons that turn the page.
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Page 2',
      ),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    // Page two is the placeholders; page one, with Private mode, is gone.
    expect(find.text('One-handed'), findsOneWidget);
    expect(find.text('Private mode'), findsNothing);

    // Back to page one by its dot.
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Page 1',
      ),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Emoji'), findsOneWidget);

    // Private mode's row is clipped by the short panel until scrolled
    // to, but reachable: scrolling the page reveals it.
    await tester.ensureVisible(find.text('Private mode'));
    await tester.pumpAndSettle();
    await tapItem(tester, 'Private mode');
    expect(keyboard.isPrivateModeOn, isTrue);
  });

  testWidgets('page dots widen smoothly while turning', (tester) async {
    final env = await pumpInput(tester);
    await openMenu(tester, env.keyboard);

    double dotWidth(int page) => tester
        .getSize(find.byKey(ValueKey('menu-page-dot-visual-$page')))
        .width;

    // At rest the first dot is wide, the second narrow.
    expect(dotWidth(0), greaterThan(18));
    expect(dotWidth(1), lessThan(10));

    // Halfway between pages both dots are half-widened together.
    final pages = tester.widget<PageView>(find.byType(PageView));
    pages.controller!.jumpTo(pages.controller!.position.maxScrollExtent / 2);
    await tester.pump();
    expect(dotWidth(0), inInclusiveRange(10, 21));
    expect(dotWidth(1), inInclusiveRange(10, 21));
    expect((dotWidth(0) - dotWidth(1)).abs(), lessThan(2));
  });

  testWidgets('the panel is not built in by default', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(keyboard.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(controller: keyboard),
        ),
      ),
    );
    await tester.pumpAndSettle();

    keyboard.panels.open(KeyboardPanelIds.menu);
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsNothing);
  });
}
