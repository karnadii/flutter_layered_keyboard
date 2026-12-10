import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_label_builder.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A 4×4 digit pad for dates and times, drawn as Gboard draws it.
///
/// The `/` key types a slash and, held, a colon — a hold-tap, not a
/// long-press choice — and its face shows both, the slash big and the
/// colon small beside it. The `.` key offers AM and PM on long press
/// with no hint shown, as does `-` for `.` and `,`. Space goes between
/// a date and a time. Every key is a stadium, Enter is an action key
/// rather than a primary one, so the right-hand column is one colour,
/// and no key shows a press popup.
abstract final class DateTimeKeymap {
  /// The date and time keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Date and time',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('1'),
        label: '1',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('2'),
        label: '2',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('3'),
        label: '3',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('-'),
        label: '-',
        // No corner hint, as Gboard shows none on this pad.
        hintLabel: '',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
          KeyAlternate(action: KeyboardAction.character(','), label: ','),
        ],
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('4'),
        label: '4',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('5'),
        label: '5',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('6'),
        label: '6',
      ),
      const KeyBinding(
        action: KeyboardAction.space(),
        icon: KeyboardIcons.spaceBar,
        role: KeyRole.action,
        semanticLabel: 'Space',
        id: KeyId('space'),
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('7'),
        label: '7',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('8'),
        label: '8',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('9'),
        label: '9',
      ),
      const KeyBinding.backspace(),
    ],
    [
      _slashColon,
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('0'),
        label: '0',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('.'),
        label: '.',
        // AM and PM are offered on long press, with no hint shown.
        hintLabel: '',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('AM'), label: 'AM'),
          KeyAlternate(action: KeyboardAction.character('PM'), label: 'PM'),
        ],
      ),
      _enter,
    ],
  ]).withSlotShape(const KeyShape.stadium());

  static final KeyBinding _slashColon = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.holdTap(
      tap: KeyboardAction.character('/'),
      hold: KeyboardAction.character(':'),
    ),
    label: '/',
    semanticLabel: 'Slash, hold for colon',
    labelBuilder: leftRightLabel('/', ':'),
  );

  // An action key, not a primary one: Gboard colours the whole column.
  static const KeyBinding _enter = KeyBinding.enter(role: KeyRole.action);
}
