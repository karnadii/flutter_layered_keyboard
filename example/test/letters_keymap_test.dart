import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/letters_keymap.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

/// The row units before [sensorId] in the default layout, or -1.
double unitsBeforeSensor(Keymap keymap, String sensorId) {
  final root = keymap.layoutFor(keymap.defaultLayerName)!.root;
  if (root is! ColumnNode) return -1;
  for (final row in root.children) {
    final node = row.node;
    if (node is! RowNode) continue;
    var units = 0.0;
    for (final cell in node.children) {
      final child = cell.node;
      if (child is SensorSlot && child.id == sensorId) return units;
      units += cell.flex ?? cell.units ?? 1;
    }
  }
  return -1;
}

KeyboardLanguage language(String id) =>
    KeyboardLanguages.all.firstWhere((language) => language.id == id);

void main() {
  test('the default letters have no stick and no edit menu', () {
    final keymap = lettersKeymap();
    expect(keymap.sensors, isEmpty);
    expect(keymap, UsEnKeymap.build(hasEmojiKey: true));
    expect(() => keymap.validate(), returnsNormally);
  });

  for (final id in ['ko', 'ar']) {
    test('$id keeps the stick and menu keys in the same place', () {
      final selected = language(id);
      final base = selected.letters!.build(hasEmojiKey: true);
      final rows = selected.letters!.buildRows(hasEmojiKey: true);

      final stick = lettersKeymap(
        stickKey: true,
        baseKeymap: base,
        letterRows: rows,
      );
      expect(stick.sensors, contains(UsEnKeymap.pointingStickId));
      expect(unitsBeforeSensor(stick, UsEnKeymap.pointingStickId), 5);
      expect(() => stick.validate(), returnsNormally);

      final menu = lettersKeymap(
        menuOwnKey: true,
        baseKeymap: base,
        letterRows: rows,
      );
      expect(menu.sensors, contains(editMenuId));
      expect(unitsBeforeSensor(menu, editMenuId), 5);
      expect(() => menu.validate(), returnsNormally);
    });
  }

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
    expect(ownKey.sensors.containsKey(UsEnKeymap.pointingStickId), isTrue);
    expect(() => ownKey.validate(), returnsNormally);
  });
}
