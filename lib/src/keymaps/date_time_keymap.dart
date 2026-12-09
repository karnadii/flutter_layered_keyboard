import '../icons/keyboard_icons.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A 4×4 digit pad for dates and times.
///
/// The `-`, `/` and `:` separators have keys of their own, and Space goes
/// between a date and a time. Long-pressing `-` offers `.` and `,`, and `:`
/// offers AM and PM.
abstract final class DateTimeKeymap {
  /// The date and time keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Date and time',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(
        action: KeyboardAction.character('-'),
        label: '-',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
          KeyAlternate(action: KeyboardAction.character(','), label: ','),
        ],
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(
        action: KeyboardAction.space(),
        icon: KeyboardIcons.spaceBar,
        role: KeyRole.action,
        semanticLabel: 'Space',
        id: KeyId('space'),
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const KeyBinding.backspace(),
    ],
    [
      const KeyBinding(
        action: KeyboardAction.character('/'),
        label: '/',
        role: KeyRole.action,
      ),
      const KeyBinding(action: KeyboardAction.character('0'), label: '0'),
      const KeyBinding(
        action: KeyboardAction.character(':'),
        label: ':',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('AM'), label: 'AM'),
          KeyAlternate(action: KeyboardAction.character('PM'), label: 'PM'),
        ],
        role: KeyRole.action,
      ),
      const KeyBinding.enter(),
    ],
  ]);
}
