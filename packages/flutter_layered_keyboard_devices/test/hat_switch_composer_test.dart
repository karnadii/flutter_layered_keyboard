// ignore_for_file: experimental_member_use

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/src/devices/engines/hat_switch_composer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const composer = HatSwitchComposer();

  test('every cardinal combination composes with SOCD cleaning', () {
    const cases = <(Set<DPadDirection>, HatSwitchPosition)>[
      (<DPadDirection>{}, HatSwitchPosition.neutral),
      ({DPadDirection.up}, HatSwitchPosition.up),
      ({DPadDirection.down}, HatSwitchPosition.down),
      ({DPadDirection.up, DPadDirection.down}, HatSwitchPosition.neutral),
      ({DPadDirection.left}, HatSwitchPosition.left),
      ({DPadDirection.up, DPadDirection.left}, HatSwitchPosition.upLeft),
      ({DPadDirection.down, DPadDirection.left}, HatSwitchPosition.downLeft),
      (
        {DPadDirection.up, DPadDirection.down, DPadDirection.left},
        HatSwitchPosition.left,
      ),
      ({DPadDirection.right}, HatSwitchPosition.right),
      ({DPadDirection.up, DPadDirection.right}, HatSwitchPosition.upRight),
      ({DPadDirection.down, DPadDirection.right}, HatSwitchPosition.downRight),
      (
        {DPadDirection.up, DPadDirection.down, DPadDirection.right},
        HatSwitchPosition.right,
      ),
      ({DPadDirection.left, DPadDirection.right}, HatSwitchPosition.neutral),
      (
        {DPadDirection.up, DPadDirection.left, DPadDirection.right},
        HatSwitchPosition.up,
      ),
      (
        {DPadDirection.down, DPadDirection.left, DPadDirection.right},
        HatSwitchPosition.down,
      ),
      (
        {
          DPadDirection.up,
          DPadDirection.down,
          DPadDirection.left,
          DPadDirection.right,
        },
        HatSwitchPosition.neutral,
      ),
    ];

    for (final (held, expected) in cases) {
      expect(composer.compose(held), expected, reason: 'holding $held');
    }
  });
}
