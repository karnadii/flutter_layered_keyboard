import '../models/key_alternate.dart';
import '../models/key_id.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import 'us_en_keymap.dart';

/// A letters keymap for email addresses and social handles.
///
/// The comma slot becomes `@` — holding it also offers `#`, for social
/// handles and tags typed on this pad — and the period offers common
/// domain endings. This is a canonical instance derived once from
/// [UsEnKeymap.withoutEmojiKey], so it keeps a stable identity for the
/// keyboard controller.
abstract final class EmailKeymap {
  /// The email keymap, with the US English layers.
  static final KeyboardKeymap defaultKeymap = UsEnKeymap.withoutEmojiKey
      .mapBindings(_replace)
      .copyWith(name: 'Email (US)');

  static KeyBinding _replace(String layer, KeyId id, KeyBinding key) {
    if (layer != 'default') return key;
    if (_isCharacter(key, ',')) {
      return key.copyWith(
        action: const KeyboardAction.character('@'),
        label: '@',
        shiftedLabel: '_',
        shiftedAction: const KeyboardAction.character('_'),
        hintLabel: '_',
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('_'), label: '_'),
          KeyAlternate(action: KeyboardAction.character('-'), label: '-'),
          KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
          KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
          KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
        ],
        semanticLabel: 'At sign',
      );
    }
    if (_isCharacter(key, '.')) {
      return key.copyWith(
        shiftedLabel: '.com',
        shiftedAction: const KeyboardAction.character('.com'),
        hintLabel: '.com',
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('.com'), label: '.com'),
          KeyAlternate(action: KeyboardAction.character('.org'), label: '.org'),
          KeyAlternate(action: KeyboardAction.character('.net'), label: '.net'),
          KeyAlternate(action: KeyboardAction.character('.io'), label: '.io'),
          KeyAlternate(action: KeyboardAction.character('.gov'), label: '.gov'),
          KeyAlternate(action: KeyboardAction.character('.edu'), label: '.edu'),
          KeyAlternate(action: KeyboardAction.character('.co'), label: '.co'),
          KeyAlternate(
            action: KeyboardAction.character('.co.uk'),
            label: '.co.uk',
          ),
        ],
        semanticLabel: 'Period',
      );
    }
    return key;
  }

  static bool _isCharacter(KeyBinding key, String value) =>
      key.action is CharacterAction &&
      (key.action as CharacterAction).value == value;
}
