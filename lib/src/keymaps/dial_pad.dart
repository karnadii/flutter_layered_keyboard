import 'package:flutter/foundation.dart';

import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_layer.dart';

/// The one dial-pad layout behind the phone, date and time, decimal
/// and signed number pads: digits in phone order, an action column at
/// the right, a per-variant key at the bottom left, rounded-corner
/// keys and a primary-coloured Enter, with no press popup on any key.
///
/// Variants differ only where their input type does: the bottom-left
/// key (`*#`, `/:` held, `,`, space), the second-row action key
/// (space, or `+` when signed), whether the digits carry letters
/// beside them, and any alternates on `-` and `.`.

/// The `-` key of the dial pads, in the action tone.
@internal
const KeyBinding dialMinusKey = KeyBinding(
  showPressPopup: false,
  action: KeyboardAction.character('-'),
  label: '-',
  role: KeyRole.action,
);

/// The `-` key with `+` held, as on AOSP's number and phone pads: the
/// corner hint shows the `+`, and holding `-` picks it.
@internal
const KeyBinding dialMinusPlusKey = KeyBinding(
  showPressPopup: false,
  action: KeyboardAction.character('-'),
  label: '-',
  role: KeyRole.action,
  alternates: [KeyAlternate(action: KeyboardAction.character('+'), label: '+')],
);

/// The space key of the dial pads.
@internal
const KeyBinding dialSpaceKey = KeyBinding(
  action: KeyboardAction.space(),
  icon: KeyboardIcons.spaceBar,
  role: KeyRole.action,
  semanticLabel: 'Space',
  id: KeyId('space'),
);

/// The `.` key of the dial pads, in the digit tone.
@internal
const KeyBinding dialDotKey = KeyBinding(
  showPressPopup: false,
  action: KeyboardAction.character('.'),
  label: '.',
);

/// The corner radius, as a fraction of a key's shorter side, of every
/// number-pad key: a square with rounded corners, not a pill.
@internal
const double numberPadCornerRadius = 0.15;

/// Enter on the dial pads: the primary key, in the theme's primary
/// colour. Its slot shape keeps its corners square like the rest.
@internal
const KeyBinding dialEnterKey = KeyBinding.enter();

/// Plain centred digit keys `0` to `9`, by index, for dial pads whose
/// digits carry no letters.
@internal
List<KeyBinding> plainDialDigits() => [
  for (var digit = 0; digit <= 9; digit++)
    KeyBinding(
      showPressPopup: false,
      action: KeyboardAction.character('$digit'),
      label: '$digit',
    ),
];

/// Builds one dial-pad layer named [name] from its ten digit keys
/// ([digits] indexed by digit, zero first) and the pieces that differ
/// per input type, with every slot a rounded rectangle of the common
/// corner radius.
@internal
KeyboardLayer dialPadLayer({
  required String name,
  required List<KeyBinding> digits,
  required KeyBinding bottomLeft,
  KeyBinding secondRowAction = dialSpaceKey,
  KeyBinding minusKey = dialMinusKey,
  KeyBinding dotKey = dialDotKey,
}) {
  assert(digits.length == 10);
  return KeyboardLayer.rows(name, [
    [digits[1], digits[2], digits[3], minusKey],
    [digits[4], digits[5], digits[6], secondRowAction],
    [digits[7], digits[8], digits[9], const KeyBinding.backspace()],
    [bottomLeft, digits[0], dotKey, dialEnterKey],
  ]).withSlotShape(
    const KeyShape.roundedRectangle(radius: numberPadCornerRadius),
  );
}
