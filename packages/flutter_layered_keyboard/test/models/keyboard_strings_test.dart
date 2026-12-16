import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardStrings.toMap', () {
    test('covers every field of the English set', () {
      final map = KeyboardStrings.english.toMap();

      // One entry per constructor field; update both when a word is added.
      expect(map, hasLength(70));
      for (final entry in map.entries) {
        expect(entry.value, isNotEmpty, reason: entry.key);
      }
    });

    test('keys are the field names and values the words', () {
      const strings = KeyboardStrings(search: 'Cari', backspace: 'Hapus');

      final map = strings.toMap();

      expect(map['search'], 'Cari');
      expect(map['backspace'], 'Hapus');
      expect(map['emoji'], KeyboardStrings.english.emoji);
    });
  });
}
