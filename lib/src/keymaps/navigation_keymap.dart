import '../icons/keyboard_icons.dart';
import '../models/key_definition.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// Navigation keys layout with arrows, home, end, page up, and page down.
abstract final class NavigationKeymap {
  /// The default navigation keyboard keymap.
  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Navigation',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static const KeyboardLayer _defaultLayer = KeyboardLayer(
    name: 'default',
    rows: [
      [
        KeyDefinition.spacer(),
        KeyDefinition.spacer(),
        KeyDefinition(action: KeyboardAction.arrowUp(), label: '↑'),
        KeyDefinition.spacer(),
        KeyDefinition.spacer(),
      ],
      [
        KeyDefinition(action: KeyboardAction.home(), label: 'Home'),
        KeyDefinition(action: KeyboardAction.pageUp(), label: 'PgUp'),
        KeyDefinition(action: KeyboardAction.pageDown(), label: 'PgDn'),
        KeyDefinition(action: KeyboardAction.end(), label: 'End'),
        KeyDefinition(
          action: KeyboardAction.backspace(),
          label: '⌫',
          icon: KeyboardIcons.backspace,
          id: KeyId('backspace'),
        ),
      ],
      [
        KeyDefinition.spacer(),
        KeyDefinition(action: KeyboardAction.arrowLeft(), label: '←'),
        KeyDefinition(action: KeyboardAction.arrowDown(), label: '↓'),
        KeyDefinition(action: KeyboardAction.arrowRight(), label: '→'),
        KeyDefinition.spacer(),
      ],
      [
        KeyDefinition(action: KeyboardAction.tab(), label: '⇥'),
        KeyDefinition.space(label: 'Space', flex: 3.0),
        KeyDefinition.enter(flex: 2.0),
      ],
    ],
  );
}
