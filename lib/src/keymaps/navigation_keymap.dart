import '../icons/keyboard_icons.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// Navigation keys layout with arrows, home, end, page up, and page down.
abstract final class NavigationKeymap {
  /// The default navigation keyboard keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Navigation',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows('default', [
    [
      const RowGap(),
      const RowGap(),
      const KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
      const RowGap(),
      const RowGap(),
    ],
    [
      const KeyBinding(action: KeyboardAction.home(), label: 'Home'),
      const KeyBinding(action: KeyboardAction.pageUp(), label: 'PgUp'),
      const KeyBinding(action: KeyboardAction.pageDown(), label: 'PgDn'),
      const KeyBinding(action: KeyboardAction.end(), label: 'End'),
      const KeyBinding(
        action: KeyboardAction.backspace(),
        label: '⌫',
        icon: KeyboardIcons.backspace,
        id: KeyId('backspace'),
      ),
    ],
    [
      const RowGap(),
      const KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
      const KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
      const KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
      const RowGap(),
    ],
    [
      const KeyBinding(action: KeyboardAction.tab(), label: '⇥'),
      const RowSpan(KeyBinding.space(label: 'Space'), 3.0),
      const RowSpan(KeyBinding.enter(), 2.0),
    ],
  ]);
}
