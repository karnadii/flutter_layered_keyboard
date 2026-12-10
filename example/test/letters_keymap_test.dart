import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/letters_keymap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the menu keeps clear of the stick', () {
    for (final stick in [null, ...PointingStickPlacement.values]) {
      final keymap = lettersKeymap(stick: stick);
      expect(
        keymap.sensors.containsKey(editMenuId),
        stick != PointingStickPlacement.gv,
      );
      expect(
        keymap.sensors.containsKey(UsEnKeymap.pointingStickId),
        stick != null,
      );
    }
  });
}
