import '../models/key_alternate.dart';
import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import 'us_en_keymap.dart';

/// A letters keymap for email addresses and social handles.
///
/// The comma slot becomes `@`, and the period offers common domain endings.
/// This is a canonical instance derived once from [UsEnKeymap.defaultKeymap],
/// so it keeps a stable identity for the keyboard controller.
abstract final class EmailKeymap {
  /// The email keymap, with the US English layers.
  static final KeyboardKeymap defaultKeymap = UsEnKeymap.defaultKeymap
      .mapKeys(_replace)
      .copyWith(name: 'Email (US)');

  static KeyDefinition _replace(
    String layer,
    int row,
    int col,
    KeyDefinition key,
  ) {
    if (_isCharacter(key, ',')) {
      return key.copyWith(
        action: const KeyboardAction.character('@'),
        label: '@',
        shiftedLabel: null,
        shiftedAction: null,
        hintLabel: '#',
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
          KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
          KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
        ],
        semanticLabel: 'At sign',
      );
    }
    if (_isCharacter(key, '.')) {
      return key.copyWith(
        hintLabel: '.com',
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('.com'), label: '.com'),
          KeyAlternate(action: KeyboardAction.character('.org'), label: '.org'),
          KeyAlternate(action: KeyboardAction.character('.net'), label: '.net'),
          KeyAlternate(action: KeyboardAction.character('.io'), label: '.io'),
          KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
        ],
        semanticLabel: 'Period',
      );
    }
    return key;
  }

  static bool _isCharacter(KeyDefinition key, String value) =>
      key.action is CharacterAction &&
      (key.action as CharacterAction).value == value;
}
