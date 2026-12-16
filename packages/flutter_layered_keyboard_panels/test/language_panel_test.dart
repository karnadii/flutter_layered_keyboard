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
    required this.followed,
    required this.withLanguagePanel,
    required this.withFollowSystem,
    this.strings,
  });

  /// The keyboard controller, kept by the test so it can open panels.
  final LayeredKeyboardController controller;

  /// The languages on offer.
  final KeyboardLanguageRegistry registry;

  /// Every language the picker reported, in tap order.
  final List<KeyboardLanguage> picked;

  /// Every tap of the follow-system row.
  final List<bool> followed;

  /// Whether the language panel is registered at all.
  final bool withLanguagePanel;

  /// Whether the picker offers the follow-system row.
  final bool withFollowSystem;

  /// The keyboard's own words, or null for English.
  final KeyboardStrings? strings;

  @override
  State<_LanguageHost> createState() => _LanguageHostState();
}

class _LanguageHostState extends State<_LanguageHost> {
  String? _selectedLanguageId = 'en';

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: widget.controller,
      theme: KeyboardTheme.materialDark,
      strings: widget.strings,
      feedback: KeyboardFeedback.none,
      panels: widget.withLanguagePanel
          ? LanguagePanel.panels(
              registry: widget.registry,
              selectedLanguageId: _selectedLanguageId,
              onLanguageSelected: (language) {
                widget.picked.add(language);
                setState(() => _selectedLanguageId = language.id);
              },
              onFollowSystem: widget.withFollowSystem
                  ? () {
                      widget.followed.add(true);
                      setState(() => _selectedLanguageId = null);
                    }
                  : null,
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

  Future<
    ({
      LayeredKeyboardController keyboard,
      List<KeyboardLanguage> picked,
      List<bool> followed,
    })
  >
  pumpKeyboard(
    WidgetTester tester, {
    bool withLanguagePanel = true,
    bool withFollowSystem = false,
    KeyboardStrings? strings,
    TextScaler textScaler = TextScaler.noScaling,
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(keyboard.dispose);
    final picked = <KeyboardLanguage>[];
    final followed = <bool>[];

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: _LanguageHost(
              controller: keyboard,
              registry: _registry,
              picked: picked,
              followed: followed,
              withLanguagePanel: withLanguagePanel,
              withFollowSystem: withFollowSystem,
              strings: strings,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (keyboard: keyboard, picked: picked, followed: followed);
  }

  Finder spacebar() => find.byWidgetPredicate(
    (widget) =>
        widget is LayeredKeyboardKey && widget.binding.action is SpaceAction,
  );

  /// Turns the picker list until [text] is built and centred.
  Future<void> scrollToText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      100,
      scrollable: find.descendant(
        of: find.byType(LanguagePanel),
        matching: find.byType(Scrollable),
      ),
    );
    await Scrollable.ensureVisible(
      tester.element(find.text(text)),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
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

  test('the panel name follows the keyboard words', () {
    final panel = LanguagePanel.panels(
      registry: _registry,
      selectedLanguageId: 'en',
      onLanguageSelected: (_) {},
    )[KeyboardPanelIds.language]!;

    expect(panel.semanticLabel, isNull);
    expect(
      panel.semanticLabelBuilder!(const KeyboardStrings(languages: 'Idiomas')),
      'Idiomas',
    );
  });

  testWidgets('follow system is left out without a callback', (tester) async {
    await pumpKeyboard(tester);

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();

    expect(find.text('Follow system'), findsNothing);
  });

  testWidgets('tapping follow system reports it, closes and checks it', (
    tester,
  ) async {
    final env = await pumpKeyboard(tester, withFollowSystem: true);

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();
    expect(find.text('Follow system'), findsOneWidget);
    await tester.tap(find.text('Follow system'));
    await tester.pumpAndSettle();

    expect(env.followed, [true]);
    expect(find.byType(LanguagePanel), findsNothing);
    expect(env.keyboard.panels.stack, isEmpty);

    // Reopened with no language selected, the row is checked.
    env.keyboard.panels.open(KeyboardPanelIds.language);
    await tester.pumpAndSettle();
    final semantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Follow system',
      ),
    );
    expect(semantics.properties.selected, isTrue);
  });

  testWidgets('rows build with large text and reduced motion', (tester) async {
    await pumpKeyboard(
      tester,
      withFollowSystem: true,
      textScaler: const TextScaler.linear(2),
      disableAnimations: true,
    );

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();

    expect(find.text('Follow system'), findsOneWidget);
    expect(find.text('English (US)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the picker speaks the strings the keyboard was given', (
    tester,
  ) async {
    await pumpKeyboard(
      tester,
      withFollowSystem: true,
      strings: const KeyboardStrings(
        languages: 'Idiomas',
        followSystem: 'Seguir el sistema',
      ),
    );

    await tester.longPress(spacebar());
    await tester.pumpAndSettle();

    expect(find.text('Idiomas'), findsOneWidget);
    expect(find.text('Seguir el sistema'), findsOneWidget);
    expect(find.text('Languages'), findsNothing);
    expect(find.text('Follow system'), findsNothing);
  });
}
