import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/letters_keymap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the default letters have no stick and no edit menu', () {
    final keymap = lettersKeymap();
    expect(keymap.sensors, isEmpty);
    expect(identical(keymap, UsEnKeymap.defaultKeymap), isTrue);
    expect(() => keymap.validate(), returnsNormally);
  });

  test('the menu keeps clear of the stick', () {
    for (final stick in [null, ...PointingStickPlacement.values]) {
      // On the stick's own corner the menu is left out.
      final same = lettersKeymap(stick: stick, menu: stick);
      expect(same.sensors.containsKey(editMenuId), isFalse);
      expect(() => same.validate(), returnsNormally);

      // Beside the stick, on another corner, it shows.
      if (stick != null) {
        final other = stick == PointingStickPlacement.ghvb
            ? PointingStickPlacement.fgcv
            : PointingStickPlacement.ghvb;
        final beside = lettersKeymap(stick: stick, menu: other);
        expect(beside.sensors.containsKey(editMenuId), isTrue);
        expect(() => beside.validate(), returnsNormally);
      }
    }

    // As its own key it shows beside a floating stick too.
    final ownKey = lettersKeymap(
      stick: PointingStickPlacement.ghvb,
      menuOwnKey: true,
    );
    expect(ownKey.sensors.containsKey(editMenuId), isTrue);
    expect(
      ownKey.sensors.containsKey(UsEnKeymap.pointingStickId),
      isTrue,
    );
    expect(() => ownKey.validate(), returnsNormally);
  });
}
