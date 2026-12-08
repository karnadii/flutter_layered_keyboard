import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A digit pad for date and time entry, with the separators both platforms
/// make readily available.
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
      const KeyBinding(action: KeyboardAction.character(':'), label: ':'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(action: KeyboardAction.character('-'), label: '-'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const KeyBinding(action: KeyboardAction.character('/'), label: '/'),
    ],
    [
      const RowSpan(KeyBinding.backspace(), 1.5),
      const RowSpan(
        KeyBinding(action: KeyboardAction.character('0'), label: '0'),
        2,
      ),
      const KeyBinding(action: KeyboardAction.character('.'), label: '.'),
      const RowSpan(KeyBinding.enter(), 1.5),
    ],
  ]);
}
