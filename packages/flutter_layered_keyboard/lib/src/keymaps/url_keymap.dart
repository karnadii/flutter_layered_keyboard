import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';
import 'punctuation_slots.dart';
import 'us_en_keymap.dart';

/// A letters keymap for URLs and web searches.
///
/// The comma slot becomes `/` and the period offers common domain endings.
/// Holding `/` also offers `,`, which web searches need for ordinary
/// phrases. [standard] is created once so it keeps a stable identity.
abstract final class UrlKeymap {
  /// The URL keymap, with the US English layers.
  static final Keymap standard = from(
    UsEnKeymap.standard,
  ).copyWith(name: 'URL (US)');

  /// [base] with the punctuation keys beside its spacebar made URL keys.
  ///
  /// The comma slot types `/` and the period slot offers domain endings.
  /// The slots are matched by position (see [PunctuationSlots]), so a
  /// language that types its own punctuation there keeps both within reach.
  static Keymap from(Keymap base) {
    final slots = PunctuationSlots.of(base);
    return base
        .mapBindings((layer, id, key) {
          if (layer != base.defaultLayerName) return key;
          if (id == slots.comma) return _slash(key);
          if (id == slots.period) return _domains(key);
          return key;
        })
        .copyWith(name: 'URL (${base.name})');
  }

  static KeyBinding _slash(KeyBinding key) {
    return key.copyWith(
      action: const KeyboardAction.character('/'),
      label: '/',
      shiftedLabel: ':',
      shiftedAction: const KeyboardAction.character(':'),
      alternates: const [
        KeyAlternate(action: KeyboardAction.character(':'), label: ':'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
        KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
        KeyAlternate(action: KeyboardAction.character('='), label: '='),
        KeyAlternate(action: KeyboardAction.character('-'), label: '-'),
        KeyAlternate(action: KeyboardAction.character('_'), label: '_'),
        KeyAlternate(action: KeyboardAction.character(','), label: ','),
      ],
      semanticLabel: 'Slash',
    );
  }

  static KeyBinding _domains(KeyBinding key) {
    return key.copyWith(
      shiftedLabel: '.com',
      shiftedAction: const KeyboardAction.character('.com'),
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
}
