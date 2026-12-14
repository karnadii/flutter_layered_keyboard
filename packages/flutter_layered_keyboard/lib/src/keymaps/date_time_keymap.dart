import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_label_builder.dart';
import '../models/key_legend.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import 'dial_pad.dart';

/// A 4×4 digit pad for dates and times, drawn as Gboard draws it.
///
/// The `/` key types a slash and, held, a colon — a hold-tap, not a
/// long-press choice — and its face shows both, the slash big and the
/// colon small beside it. The `.` key offers AM and PM on long press,
/// with the first choice hinted in its corner. The `-` key offers `.`
/// and `,` on long press with its hint hidden, as Gboard shows none
/// there. Space goes between a date and a time. Every key is a square
/// with a small corner radius, Enter takes the theme's primary colour,
/// and no key shows a press popup. It is the shared dial-pad layout
/// the phone, decimal and signed pads also use, with plain digits.
abstract final class DateTimeKeymap {
  /// The date and time keymap.
  static final Keymap standard = Keymap(
    name: 'Date and time',
    defaultLayerName: 'default',
    layers: [_defaultLayer],
  );

  static final KeyboardLayer _defaultLayer = dialPadLayer(
    name: 'default',
    digits: plainDialDigits(),
    bottomLeft: _slashColon,
    minusKey: _minus,
    dotKey: _dot,
  );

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

  static const KeyBinding _minus = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character('-'),
    label: '-',
    // No corner hint, as Gboard shows none on this pad.
    legends: {KeyLegendPosition.topRight: KeyLegend('')},
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
    ],
    role: KeyRole.action,
  );

  static const KeyBinding _dot = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character('.'),
    label: '.',
    // AM and PM are offered on long press; the corner hint falls back
    // to the first choice, AM.
    alternates: [
      KeyAlternate(action: KeyboardAction.character('AM'), label: 'AM'),
      KeyAlternate(action: KeyboardAction.character('PM'), label: 'PM'),
    ],
  );
}
