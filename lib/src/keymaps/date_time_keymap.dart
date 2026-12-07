import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A digit pad for date and time entry, with the separators both platforms
/// make readily available.
abstract final class DateTimeKeymap {
  /// The date and time keymap.
  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Date and time',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static const KeyboardLayer _defaultLayer = KeyboardLayer(
    name: 'default',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('1'), label: '1'),
        KeyDefinition(action: KeyboardAction.character('2'), label: '2'),
        KeyDefinition(action: KeyboardAction.character('3'), label: '3'),
        KeyDefinition(action: KeyboardAction.character(':'), label: ':'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('4'), label: '4'),
        KeyDefinition(action: KeyboardAction.character('5'), label: '5'),
        KeyDefinition(action: KeyboardAction.character('6'), label: '6'),
        KeyDefinition(action: KeyboardAction.character('-'), label: '-'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('7'), label: '7'),
        KeyDefinition(action: KeyboardAction.character('8'), label: '8'),
        KeyDefinition(action: KeyboardAction.character('9'), label: '9'),
        KeyDefinition(action: KeyboardAction.character('/'), label: '/'),
      ],
      [
        KeyDefinition.backspace(),
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          flex: 2,
        ),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition.enter(),
      ],
    ],
  );
}
