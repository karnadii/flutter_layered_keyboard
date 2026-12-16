import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A keyboard whose language the picker changes, as a host app would.
class _LanguageHost extends StatefulWidget {
  const _LanguageHost({
    required this.controller,
    required this.registry,
    required this.picked,
    required this.withLanguagePanel,
  });

  /// The keyboard controller, kept by the test so it can open panels.
  final LayeredKeyboardController controller;

  /// The languages on offer.
  final KeyboardLanguageRegistry registry;

  /// Every language the picker reported, in tap order.
  final List<KeyboardLanguage> picked;

  /// Whether the language panel is registered at all.
  final bool withLanguagePanel;

  @override
  State<_LanguageHost> createState() => _LanguageHostState();
}

class _LanguageHostState extends State<_LanguageHost> {
  String _selectedLanguageId = 'en';

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: widget.controller,
      theme: KeyboardTheme.materialDark,
      feedback: KeyboardFeedback.none,
      panels: widget.withLanguagePanel
          ? LanguagePanel.panels(
              registry: widget.registry,
              selectedLanguageId: _selectedLanguageId,
              onLanguageSelected: (language) {
                widget.picked.add(language);
                setState(() => _selectedLanguageId = language.id);
              },
            )
          : const {},
    );
  }
}

/// A small French entry with the strings the menu panel shows.
const KeyboardLanguage _french = KeyboardLanguage(
  id: 'fr',
  name: 'French',
  nativeName: 'Français',
  strings: KeyboardStrings(
    clipboard: 'Presse-papiers',
    cancel: 'Annuler',
    undo: 'Annuler',
  ),
);

/// A small Arabic entry to exercise the right-to-left mark.
const KeyboardLanguage _arabic = KeyboardLanguage(
  id: 'ar',
  name: 'Arabic',
  nativeName: 'العربية',
  direction: TextDirection.rtl,
);

/// A small Indonesian entry.
const KeyboardLanguage _indonesian = KeyboardLanguage(
  id: 'id',
  name: 'Indonesian',
  nativeName: 'Bahasa Indonesia',
);

/// The languages the picker tests offer.
final KeyboardLanguageRegistry _registry = KeyboardLanguageRegistry([
  KeyboardLanguage.usEnglish,
  _indonesian,
  _french,
  _arabic,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({LayeredKeyboardController keyboard, List<KeyboardLanguage> picked})>
  pumpKeyboard(WidgetTester tester, {bool withLanguagePanel = true}) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(keyboard.dispose);
    final picked = <KeyboardLanguage>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: _LanguageHost(
              controller: keyboard,
              registry: _registry,
              picked: picked,
              withLanguagePanel: withLanguagePanel,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (keyboard: keyboard, picked: picked);
  }

  Finder spacebar() => find.byWidgetPredicate(
    (widget) =>
        widget is LayeredKeyboardKey && widget.binding.action is SpaceAction,
  );

  /// Turns the picker list until [text] is built and visible.
  Future<void> scrollToText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      100,
      scrollable: find.descendant(
        of: find.byType(LanguagePanel),
        matching: find.byType(Scrollable),
      ),
    );
  }

  testWidgets('a long press of the spacebar opens the picker', (tester) async {
    final env = await pumpKeyboard(tester);

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();

    expect(find.byType(LanguagePanel), findsOneWidget);
    expect(env.keyboard.panels.stack, [KeyboardPanelIds.language]);
    // Built-ins in registry order, native names first.
    expect(find.text('English (US)'), findsOneWidget);
    expect(find.text('Bahasa Indonesia'), findsOneWidget);
  });

  testWidgets('tapping a language reports it and closes the picker', (
    tester,
  ) async {
    final env = await pumpKeyboard(tester);

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();
    await scrollToText(tester, 'Français');
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();

    expect(env.picked.map((language) => language.id), ['fr']);
    expect(find.byType(LanguagePanel), findsNothing);
    expect(env.keyboard.panels.stack, isEmpty);

    // Reopening with French selected marks its row.
    env.keyboard.panels.open(KeyboardPanelIds.language);
    await tester.pumpAndSettle();
    await scrollToText(tester, 'Français');
    final selected = tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == 'Français',
          ),
        )
        .properties
        .selected;
    expect(selected, isTrue);
  });

  testWidgets('Arabic carries an RTL mark', (tester) async {
    await pumpKeyboard(tester);

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();
    await scrollToText(tester, 'RTL');

    expect(find.text('العربية'), findsOneWidget);
    expect(find.text('RTL'), findsOneWidget);
  });

  testWidgets('without the panel registered the spacebar long press is inert', (
    tester,
  ) async {
    final env = await pumpKeyboard(tester, withLanguagePanel: false);

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();

    expect(find.byType(LanguagePanel), findsNothing);
    expect(env.keyboard.panels.stack, isEmpty);
  });

  testWidgets('panels speak the strings the keyboard was given', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final french = _french;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardTheme.materialDark,
              strings: french.strings,
              feedback: KeyboardFeedback.none,
              panels: MenuPanel.panels(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    controller.panels.open(KeyboardPanelIds.menu);
    await tester.pumpAndSettle();

    expect(find.text('Presse-papiers'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
    expect(find.text('Clipboard'), findsNothing);
  });
}
