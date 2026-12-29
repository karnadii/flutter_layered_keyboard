// A screen reader speaks the language of the keyboard's strings.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_announcement.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Words with SuggestionProvider {
  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async => query.word.isEmpty ? const [] : const [Suggestion('hallo')];
  @override
  void learn(SuggestionCommit commit) {}
}

const _german = KeyboardStrings(
  backspace: 'Löschen',
  back: 'Zurück',
  search: 'Suchen',
);

Future<LayeredKeyboardController> _pump(
  WidgetTester tester, {
  SuggestionProvider? provider,
  TextTarget? target,
}) async {
  final controller = LayeredKeyboardController(
    keymap: Keymap(
      name: 'k',
      layers: [
        KeyboardLayer.rows('base', [
          [
            KeyBinding.character('h'),
            const KeyBinding.backspace(),
            const KeyBinding.enter(),
          ],
        ]),
      ],
    ),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Overlay.wrap(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: 400,
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              strings: _german,
              textInputAction: TextInputAction.search,
              feedback: KeyboardFeedback.none,
              suggestionProvider: provider,
              suggestionTarget: target,
              toolbar: const KeyboardToolbar(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('Backspace is spoken in the language of the strings', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.bySemanticsLabel('Löschen'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the Enter action is spoken in the language of the strings', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.bySemanticsLabel('Suchen'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the suggestion strip back button uses strings.back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final text = TextEditingController(text: 'h')
      ..selection = const TextSelection.collapsed(offset: 1);
    addTearDown(text.dispose);
    final target = TextEditingControllerTarget(text);
    addTearDown(target.dispose);
    await _pump(tester, provider: _Words(), target: target);
    await tester.pumpAndSettle();
    expect(find.text('hallo'), findsOneWidget);
    expect(find.bySemanticsLabel('Zurück'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a set with no word of its own keeps the English names', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: LayeredKeyboard(
            controller: LayeredKeyboardController(
              keymap: Keymap(
                name: 'k',
                layers: [
                  KeyboardLayer.rows('base', const [
                    [
                      KeyBinding(action: KeyboardAction.arrowLeft()),
                      KeyBinding(action: KeyboardAction.arrowRight()),
                    ],
                  ]),
                ],
              ),
            ),
            theme: KeyboardTheme.materialLight,
            strings: const KeyboardStrings(moveCursorRight: 'Nach rechts'),
            feedback: KeyboardFeedback.none,
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Left arrow'), findsOneWidget);
    expect(find.bySemanticsLabel('Nach rechts'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a layer is called by its spoken name', (tester) async {
    final semantics = tester.ensureSemantics();
    final said = <String>[];
    debugKeyboardAnnouncementSender = (_, message, _) async =>
        said.add(message);
    addTearDown(() => debugKeyboardAnnouncementSender = null);
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'k',
        layers: [
          KeyboardLayer.rows('base', const [
            [
              KeyBinding(action: KeyboardAction.layerTo('num_sym')),
              KeyBinding(action: KeyboardAction.layerToggle('num_sym')),
            ],
          ]),
          KeyboardLayer.rows('num_sym', const [
            [
              KeyBinding(action: KeyboardAction.layerTo('base')),
              KeyBinding.transparent(),
            ],
          ], semanticLabel: 'Zahlen'),
        ],
      ),
    );
    addTearDown(controller.dispose);
    Future<void> pump(KeyboardStrings strings) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            strings: strings,
            feedback: KeyboardFeedback.none,
          ),
        ),
      ),
    );
    await pump(KeyboardStrings.english);
    expect(find.bySemanticsLabel('Switch to Zahlen layer'), findsOneWidget);
    expect(find.bySemanticsLabel('Toggle Zahlen layer'), findsOneWidget);

    await pump(
      const KeyboardStrings(
        layer: 'Ebene {name}',
        switchToLayer: 'Zur Ebene {name}',
      ),
    );
    expect(find.bySemanticsLabel('Zur Ebene Zahlen'), findsNWidgets(2));
    controller.switchLayer('num_sym');
    await tester.pump();
    expect(said, ['Ebene Zahlen']);

    // A word on its own is said after the name, as before.
    await pump(const KeyboardStrings(layer: 'lapisan'));
    controller.switchLayer('base');
    await tester.pump();
    expect(said.last, 'base lapisan');
    semantics.dispose();
  });

  test('every action that has a word says it', () {
    const strings = KeyboardStrings(
      space: 'Leertaste',
      shift: 'Umschalttaste',
      cut: 'Ausschneiden',
      hideKeyboard: 'Tastatur ausblenden',
      emoji: 'Emojis',
      openPanel: '{name} öffnen',
      closePanel: 'Schließen',
    );
    String name(KeyBinding key) => key.resolveSemanticLabel(
      isShifted: false,
      isCapsLocked: false,
      strings: strings,
    );
    expect(name(const KeyBinding.space()), 'Leertaste');
    expect(name(const KeyBinding.shift()), 'Umschalttaste');
    expect(
      name(
        const KeyBinding(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.space(),
            hold: KeyboardAction.shift(),
          ),
        ),
      ),
      'Leertaste',
    );
    expect(
      name(const KeyBinding(action: KeyboardAction.cut())),
      'Ausschneiden',
    );
    expect(
      name(const KeyBinding(action: KeyboardAction.dismissKeyboard())),
      'Tastatur ausblenden',
    );
    expect(
      name(const KeyBinding(action: KeyboardAction.openPanel('emoji'))),
      'Emojis öffnen',
    );
    expect(
      name(const KeyBinding(action: KeyboardAction.openPanel('stickers'))),
      'stickers öffnen',
    );
    expect(
      name(const KeyBinding(action: KeyboardAction.closePanel())),
      'Schließen',
    );
    expect(name(KeyBinding.character('a')), 'a');
    expect(name(const KeyBinding.space(semanticLabel: 'Lücke')), 'Lücke');
  });

  test('in English nothing changes', () {
    const actions = [
      KeyboardAction.backspace(),
      KeyboardAction.deleteWord(),
      KeyboardAction.enter(),
      KeyboardAction.space(),
      KeyboardAction.shift(),
      KeyboardAction.capsLock(),
      KeyboardAction.arrowLeft(),
      KeyboardAction.arrowRight(),
      KeyboardAction.arrowUp(),
      KeyboardAction.arrowDown(),
      KeyboardAction.home(),
      KeyboardAction.end(),
      KeyboardAction.selectAll(),
      KeyboardAction.undo(),
      KeyboardAction.redo(),
      KeyboardAction.cut(),
      KeyboardAction.copy(),
      KeyboardAction.paste(),
      KeyboardAction.dismissKeyboard(),
      KeyboardAction.closePanel(),
      KeyboardAction.openPanel('emoji'),
      KeyboardAction.openPanel('stickers'),
      KeyboardAction.layerTo('symbols'),
      KeyboardAction.layerMomentary('symbols'),
      KeyboardAction.layerToggle('symbols'),
      KeyboardAction.layerSticky('symbols'),
      KeyboardAction.macroSequence([
        KeyboardAction.character('a'),
        KeyboardAction.space(),
      ]),
    ];
    for (final action in actions) {
      expect(
        KeyBinding(
          action: action,
        ).resolveSemanticLabel(isShifted: false, isCapsLocked: false),
        action.defaultSemanticLabel,
      );
    }
  });
}
