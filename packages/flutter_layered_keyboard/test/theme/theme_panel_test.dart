import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A keyboard whose theme the picker changes, as a host app would.
class _ThemeHost extends StatefulWidget {
  const _ThemeHost({required this.controller, required this.picked});

  /// The keyboard controller, kept by the test so it can open panels.
  final LayeredKeyboardController controller;

  /// Every theme the picker applied, in tap order.
  final List<KeyboardTheme> picked;

  @override
  State<_ThemeHost> createState() => _ThemeHostState();
}

class _ThemeHostState extends State<_ThemeHost> {
  KeyboardTheme _theme = KeyboardThemes.materialLight;

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: widget.controller,
      theme: _theme,
      feedback: KeyboardFeedback.none,
      panels: {
        ...MenuPanel.panels(),
        ...ThemePanel.panels(
          onThemeSelected: (theme) {
            widget.picked.add(theme);
            setState(() => _theme = theme);
          },
        ),
      },
      toolbar: const KeyboardToolbar(
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            action: KeyboardAction.openPanel(MenuPanel.defaultPanelId),
          ),
        ],
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({LayeredKeyboardController keyboard, List<KeyboardTheme> picked})>
  pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(keyboard.dispose);
    final picked = <KeyboardTheme>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: _ThemeHost(controller: keyboard, picked: picked),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (keyboard: keyboard, picked: picked);
  }

  /// Whether the theme row named [name] says it is selected.
  bool? rowSelected(WidgetTester tester, String name) {
    return tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == name,
          ),
        )
        .properties
        .selected;
  }

  /// Turns the pages forward until the card for [name] is built.
  Future<void> turnToTheme(WidgetTester tester, String name) async {
    final row = find.byKey(ValueKey('theme-option-$name'));
    var turns = 0;
    while (row.evaluate().isEmpty && turns < 5) {
      // A drag of most of a page width turns exactly one page; a fling
      // can ballistically skip one and never build its rows.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      turns++;
    }
    expect(row, findsOneWidget, reason: name);
  }

  testWidgets('lists the built-in themes, previews them and applies a tap', (
    tester,
  ) async {
    final env = await pumpHost(tester);

    env.keyboard.openPanel(ThemePanel.defaultPanelId);
    await tester.pumpAndSettle();
    expect(find.byType(ThemePanel), findsOneWidget);

    // Two themes per page, side by side, like the menu's items:
    // the built-ins make three pages.
    expect(
      find.byKey(const ValueKey('theme-page-dot-visual-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('theme-page-dot-visual-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('theme-page-dot-visual-2')),
      findsOneWidget,
    );

    for (final option in KeyboardThemeOption.builtIns) {
      await turnToTheme(tester, option.name);
      expect(find.text(option.name), findsOneWidget, reason: option.name);
    }

    // The Windows Dark row previews in its own colors.
    final row = find.byKey(const ValueKey('theme-option-Windows Dark'));
    expect(
      find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color ==
                  KeyboardThemes.windowsDark.backgroundColor,
        ),
      ),
      findsWidgets,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(env.picked, [KeyboardThemes.windowsDark]);
    // The panel stays open, on the theme it just applied.
    expect(find.byType(ThemePanel), findsOneWidget);
    expect(rowSelected(tester, 'Windows Dark'), isTrue);

    // Back to the first page, where the Material cards are built.
    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(rowSelected(tester, 'Material Light'), isFalse);
  });

  testWidgets('the theme the keyboard shows starts out selected', (
    tester,
  ) async {
    final env = await pumpHost(tester);

    env.keyboard.openPanel(ThemePanel.defaultPanelId);
    await tester.pumpAndSettle();

    expect(rowSelected(tester, 'Material Light'), isTrue);
    expect(rowSelected(tester, 'Material Dark'), isFalse);

    await turnToTheme(tester, 'iOS Light');
    expect(rowSelected(tester, 'iOS Light'), isFalse);
  });

  testWidgets("the menu's Theme item opens the picker", (tester) async {
    final env = await pumpHost(tester);

    env.keyboard.openPanel(MenuPanel.defaultPanelId);
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();

    expect(find.byType(ThemePanel), findsOneWidget);
    expect(env.keyboard.panelStack, [ThemePanel.defaultPanelId]);
  });
}
