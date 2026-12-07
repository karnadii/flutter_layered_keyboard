import '../models/key_alternate.dart';
import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A phone dial pad with letter captions and `+` on the zero key.
abstract final class PhoneKeymap {
  /// The phone keymap.
  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Phone',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static const KeyboardLayer _defaultLayer = KeyboardLayer(
    name: 'default',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('1'), label: '1'),
        k2,
        k3,
        KeyDefinition.backspace(),
      ],
      [
        k4,
        k5,
        k6,
        KeyDefinition(action: KeyboardAction.character('*'), label: '*'),
      ],
      [
        k7,
        k8,
        k9,
        KeyDefinition(action: KeyboardAction.character('#'), label: '#'),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          hintLabel: '+',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
          ],
          semanticLabel: '0, plus',
        ),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition.space(flex: 2),
        KeyDefinition.enter(),
      ],
    ],
  );

  /// The `2` key, captioned ABC.
  static const KeyDefinition k2 = KeyDefinition(
    action: KeyboardAction.character('2'),
    label: '2',
    caption: 'ABC',
    semanticLabel: '2, ABC',
  );

  /// The `3` key, captioned DEF.
  static const KeyDefinition k3 = KeyDefinition(
    action: KeyboardAction.character('3'),
    label: '3',
    caption: 'DEF',
    semanticLabel: '3, DEF',
  );

  /// The `4` key, captioned GHI.
  static const KeyDefinition k4 = KeyDefinition(
    action: KeyboardAction.character('4'),
    label: '4',
    caption: 'GHI',
    semanticLabel: '4, GHI',
  );

  /// The `5` key, captioned JKL.
  static const KeyDefinition k5 = KeyDefinition(
    action: KeyboardAction.character('5'),
    label: '5',
    caption: 'JKL',
    semanticLabel: '5, JKL',
  );

  /// The `6` key, captioned MNO.
  static const KeyDefinition k6 = KeyDefinition(
    action: KeyboardAction.character('6'),
    label: '6',
    caption: 'MNO',
    semanticLabel: '6, MNO',
  );

  /// The `7` key, captioned PQRS.
  static const KeyDefinition k7 = KeyDefinition(
    action: KeyboardAction.character('7'),
    label: '7',
    caption: 'PQRS',
    semanticLabel: '7, PQRS',
  );

  /// The `8` key, captioned TUV.
  static const KeyDefinition k8 = KeyDefinition(
    action: KeyboardAction.character('8'),
    label: '8',
    caption: 'TUV',
    semanticLabel: '8, TUV',
  );

  /// The `9` key, captioned WXYZ.
  static const KeyDefinition k9 = KeyDefinition(
    action: KeyboardAction.character('9'),
    label: '9',
    caption: 'WXYZ',
    semanticLabel: '9, WXYZ',
  );
}
