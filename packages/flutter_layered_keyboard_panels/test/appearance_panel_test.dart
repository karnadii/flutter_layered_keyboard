import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A keyboard whose appearance the panel changes, as a host app would.
class _AppearanceHost extends StatefulWidget {
  const _AppearanceHost({
    required this.controller,
    required this.pickedThemes,
    required this.pickedFonts,
    required this.pickedEmojiFonts,
    required this.pickedIconPacks,
  });

  /// The keyboard controller, kept by the test so it can open panels.
  final LayeredKeyboardController controller;

  /// Every theme the picker applied, in tap order.
  final List<KeyboardTheme> pickedThemes;

  /// Every font the picker applied, in tap order.
  final List<KeyboardFontOption> pickedFonts;

  /// Every emoji font the picker applied, in tap order.
  final List<KeyboardEmojiFontOption> pickedEmojiFonts;

  /// Every icon pack the picker applied, in tap order.
  final List<KeyboardIconPack> pickedIconPacks;

  @override
  State<_AppearanceHost> createState() => _AppearanceHostState();
}

class _AppearanceHostState extends State<_AppearanceHost> {
  KeyboardTheme _theme = KeyboardThemes.materialLight;
  String? _fontFamily;
  String? _emojiFamily;
  String _iconFamily = 'MaterialSymbolsRounded';

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: widget.controller,
      theme: _theme,
      feedback: KeyboardFeedback.none,
      panels: {
        ...MenuPanel.panels(),
        ...EmojiPanel.panels(emojiFontFamily: _emojiFamily),
        ...AppearancePanel.panels(
          onThemeSelected: (theme) {
            widget.pickedThemes.add(theme);
            setState(() => _theme = theme);
          },
          onFontSelected: (option) {
            widget.pickedFonts.add(option);
            setState(() => _fontFamily = option.textStyle?.fontFamily);
          },
          selectedFontFamily: _fontFamily,
          fontOptions: const [
            KeyboardFontOption.system(),
            KeyboardFontOption('Inter', TextStyle(fontFamily: 'Inter')),
            KeyboardFontOption(
              'Roboto Mono',
              TextStyle(fontFamily: 'Roboto Mono'),
            ),
          ],
          onEmojiFontSelected: (option) {
            widget.pickedEmojiFonts.add(option);
            setState(() => _emojiFamily = option.fontFamily);
          },
          selectedEmojiFontFamily: _emojiFamily,
          emojiFontOptions: const [
            KeyboardEmojiFontOption.system(),
            KeyboardEmojiFontOption('Noto Color Emoji', 'Noto Color Emoji'),
          ],
          onIconPackSelected: (pack) {
            widget.pickedIconPacks.add(pack);
            setState(() => _iconFamily = pack.fontFamily);
            widget.controller.keymap = widget.controller.keymap
                .withIconFontFamily(pack.fontFamily);
          },
          selectedIconFontFamily: _iconFamily,
        ),
      },
      toolbar: const KeyboardToolbar(
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            action: KeyboardAction.openPanel(KeyboardPanelIds.menu),
          ),
        ],
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<
    ({
      LayeredKeyboardController keyboard,
      List<KeyboardTheme> pickedThemes,
      List<KeyboardFontOption> pickedFonts,
      List<KeyboardEmojiFontOption> pickedEmojiFonts,
      List<KeyboardIconPack> pickedIconPacks,
    })
  >
  pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(keyboard.dispose);
    final pickedThemes = <KeyboardTheme>[];
    final pickedFonts = <KeyboardFontOption>[];
    final pickedEmojiFonts = <KeyboardEmojiFontOption>[];
    final pickedIconPacks = <KeyboardIconPack>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: _AppearanceHost(
              controller: keyboard,
              pickedThemes: pickedThemes,
              pickedFonts: pickedFonts,
              pickedEmojiFonts: pickedEmojiFonts,
              pickedIconPacks: pickedIconPacks,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (
      keyboard: keyboard,
      pickedThemes: pickedThemes,
      pickedFonts: pickedFonts,
      pickedEmojiFonts: pickedEmojiFonts,
      pickedIconPacks: pickedIconPacks,
    );
  }

  /// Whether the card announced as [label] says it is selected.
  bool? cardSelected(WidgetTester tester, String label) {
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

  /// Turns the pages forward until the card for [name] is built.
  Future<void> turnToTheme(WidgetTester tester, String name) async {
    final row = find.byKey(ValueKey('theme-option-$name'));
    var turns = 0;
    while (row.evaluate().isEmpty && turns < 5) {
      // A drag of most of a page width turns exactly one page; a fling
      // can ballistically skip one and never build its cards.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      turns++;
    }
    expect(row, findsOneWidget, reason: name);
  }

  Future<void> openAppearance(
    WidgetTester tester,
    LayeredKeyboardController keyboard,
  ) async {
    keyboard.panels.open(KeyboardPanelIds.appearance);
    await tester.pumpAndSettle();
    expect(find.byType(AppearancePanel), findsOneWidget);
  }

  testWidgets('lists the built-in themes, previews them and applies a tap', (
    tester,
  ) async {
    final env = await pumpHost(tester);

    await openAppearance(tester, env.keyboard);

    // Two themes per page, side by side, like the menu's items:
    // the built-ins make three pages.
    expect(
      find.byKey(const ValueKey('appearance-page-dot-visual-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('appearance-page-dot-visual-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('appearance-page-dot-visual-2')),
      findsOneWidget,
    );

    for (final option in KeyboardThemeOption.builtIns) {
      await turnToTheme(tester, option.name);
      expect(find.text(option.name), findsOneWidget, reason: option.name);
    }

    // The Windows Dark card previews in its own colors.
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

    expect(env.pickedThemes, [KeyboardThemes.windowsDark]);
    // The panel stays open, on the theme it just applied.
    expect(find.byType(AppearancePanel), findsOneWidget);
    expect(cardSelected(tester, 'Windows Dark'), isTrue);

    // Back to the first page, where the Material cards are built.
    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(cardSelected(tester, 'Material Light'), isFalse);
  });

  testWidgets('the theme the keyboard shows starts out selected', (
    tester,
  ) async {
    final env = await pumpHost(tester);

    await openAppearance(tester, env.keyboard);

    expect(cardSelected(tester, 'Material Light'), isTrue);
    expect(cardSelected(tester, 'Material Dark'), isFalse);

    await turnToTheme(tester, 'iOS Light');
    expect(cardSelected(tester, 'iOS Light'), isFalse);
  });

  testWidgets("the menu's Appearance item opens the panel", (tester) async {
    final env = await pumpHost(tester);

    env.keyboard.panels.open(KeyboardPanelIds.menu);
    await tester.pumpAndSettle();
    expect(find.byType(MenuPanel), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text('Appearance'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppearancePanel), findsOneWidget);
    expect(env.keyboard.panels.stack, [KeyboardPanelIds.appearance]);
  });

  testWidgets('the Fonts tab applies the tapped font', (tester) async {
    final env = await pumpHost(tester);

    await openAppearance(tester, env.keyboard);
    await tester.tap(find.text('Fonts'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('font-option-Inter')));
    await tester.pumpAndSettle();

    expect(env.pickedFonts.map((option) => option.name), ['Inter']);
    expect(cardSelected(tester, 'Inter'), isTrue);
    expect(cardSelected(tester, 'System default'), isFalse);

    // The wide monospace pangram fits its card on the next page
    // instead of overflowing it (the test binding fails on overflow).
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('font-option-Roboto Mono')),
      findsOneWidget,
    );
    expect(
      find.text('The quick brown fox jumps over the lazy dog'),
      findsWidgets,
    );
  });

  testWidgets('the Emoji tab applies a font the emoji panel draws with', (
    tester,
  ) async {
    final env = await pumpHost(tester);

    await openAppearance(tester, env.keyboard);
    await tester.tap(find.text('Emoji'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('emoji-option-Noto Color Emoji')),
    );
    await tester.pumpAndSettle();

    expect(env.pickedEmojiFonts.map((option) => option.fontFamily), [
      'Noto Color Emoji',
    ]);
    expect(cardSelected(tester, 'Noto Color Emoji'), isTrue);

    // The emoji panel now draws its glyphs with that family.
    env.keyboard.panels.close();
    await tester.pumpAndSettle();
    env.keyboard.panels.open(KeyboardPanelIds.emoji);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<Text>(find.byType(Text))
          .any((text) => text.style?.fontFamily == 'Noto Color Emoji'),
      isTrue,
    );
  });

  testWidgets('the Icons tab restyles the key glyphs', (tester) async {
    final env = await pumpHost(tester);

    await openAppearance(tester, env.keyboard);
    await tester.tap(find.text('Icons'));
    await tester.pumpAndSettle();

    // Sharp is alone on the second page.
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('icon-option-Sharp')));
    await tester.pumpAndSettle();

    expect(env.pickedIconPacks.map((pack) => pack.name), ['Sharp']);
    // Swapping the keymap closes the panel (a panel belongs to the
    // keyboard it was opened on), showing the restyled keys at once.
    expect(find.byType(AppearancePanel), findsNothing);
    expect(find.byIcon(Symbols.backspace_sharp), findsWidgets);
    expect(find.byIcon(Symbols.backspace_rounded), findsNothing);
  });

  testWidgets('tabs without a callback are disabled', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(keyboard.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: LayeredKeyboard(
              controller: keyboard,
              feedback: KeyboardFeedback.none,
              panels: AppearancePanel.panels(onThemeSelected: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openAppearance(tester, keyboard);

    bool? tabEnabled(String label) => tester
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

    expect(tabEnabled('Themes'), isTrue);
    expect(tabEnabled('Icons'), isFalse);
    expect(tabEnabled('Emoji'), isFalse);
    expect(tabEnabled('Fonts'), isFalse);
  });
}
