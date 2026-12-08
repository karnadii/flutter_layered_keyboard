import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the library exports what a host app builds with', () {
    const key = KeyDefinition(
      action: KeyboardAction.character('a'),
      label: 'a',
    );
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);

    final widgets = <Widget>[
      LayeredKeyboard(controller: controller),
      LayeredKeyboardHost(
        controller: controller,
        theme: KeyboardThemes.gboardLight,
        child: const LayeredKeyboardKey(definition: key),
      ),
      const ModifierIndicatorBar(),
      const KeyboardToolbar(),
      const LayeredKeyboardInput(
        child: LayeredKeyboardInputOptions.system(child: SizedBox()),
      ),
    ];
    const KeyboardFeedback feedback = KeyboardHapticFeedback();

    final textController = TextEditingController();
    addTearDown(textController.dispose);
    final target = TextEditingControllerTarget(textController);
    addTearDown(target.dispose);
    final words = _TestWordComposer();
    final composer = InputComposer(wordComposer: words);
    composer.handle(
      const LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyDefinition(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
        character: 'a',
      ),
      target,
    );

    expect(widgets, hasLength(5));
    expect(feedback, isNot(KeyboardFeedback.none));
    expect(const KeyId('space'), const KeyId('space'));
    expect(target.value.text, 'a');
    expect(target.hints, const TextTargetHints());
    expect(
      const TextTargetHints(isAutocorrectEnabled: false).isAutocorrectEnabled,
      isFalse,
    );
    expect(composer.enableDoubleSpacePeriod, isFalse);
    expect(words.handled, 1);
    expect(TextTarget, isA<Type>());
    expect(TextInputClientTarget, isA<Type>());
    expect(InputComposer, isA<Type>());
    expect(WordComposer, isA<Type>());
  });

  test('every built-in keymap starts on a layer it defines', () {
    for (final keymap in [
      UsEnKeymap.defaultKeymap,
      EmailKeymap.defaultKeymap,
      UrlKeymap.defaultKeymap,
      PasswordKeymap.defaultKeymap,
      DigitPadKeymap.defaultKeymap,
      PhoneKeymap.defaultKeymap,
      DateTimeKeymap.defaultKeymap,
      NumericKeymap.decimalKeymap,
      NumericKeymap.signedKeymap,
      NumericKeymap.defaultKeymap,
      CalculatorKeymap.defaultKeymap,
      NavigationKeymap.defaultKeymap,
      ProgrammerKeymap.defaultKeymap,
    ]) {
      expect(keymap.layers, contains(keymap.defaultLayerName));
    }
  });
}

/// A host-side word composer, to show the interface is implementable.
class _TestWordComposer implements WordComposer {
  int handled = 0;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    handled++;
    return false;
  }

  @override
  void reset() {}
}
