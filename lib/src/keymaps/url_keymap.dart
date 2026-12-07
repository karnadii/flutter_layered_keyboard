import '../models/key_alternate.dart';
import '../models/key_id.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import 'us_en_keymap.dart';

/// A letters keymap for URLs.
///
/// The comma slot becomes `/` and the period offers common domain endings.
/// The instance is created once so it keeps a stable identity.
abstract final class UrlKeymap {
  /// The URL keymap, with the US English layers.
  static final KeyboardKeymap defaultKeymap = UsEnKeymap.defaultKeymap
      .mapBindings(_replace)
      .copyWith(name: 'URL (US)');

  static KeyBinding _replace(String layer, KeyId id, KeyBinding key) {
    if (_isCharacter(key, ',')) {
      return key.copyWith(
        action: const KeyboardAction.character('/'),
        label: '/',
        shiftedLabel: null,
        shiftedAction: null,
        hintLabel: ':',
        alternates: const [
          KeyAlternate(action: KeyboardAction.character(':'), label: ':'),
          KeyAlternate(action: KeyboardAction.character('\\'), label: '\\'),
          KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
        ],
        semanticLabel: 'Slash',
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

  static bool _isCharacter(KeyBinding key, String value) =>
      key.action is CharacterAction &&
      (key.action as CharacterAction).value == value;
}
