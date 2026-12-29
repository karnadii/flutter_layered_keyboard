// What one Backspace takes back at the end of a text.
import 'package:flutter_layered_keyboard/src/composer/composer_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, text, left) in [
    ('a letter', 'ab', 'a'),
    ('a letter outside the basic plane', 'a𐐀', 'a'),
    ('a precomposed accent', 'cafe\u0301'.replaceAll('e\u0301', 'é'), 'caf'),
    ('a separate accent with its letter', 'cafe\u0301', 'caf'),
    ('an emoji with a skin tone', 'a👍🏽', 'a'),
    ('a family', 'a👨‍👩‍👧', 'a'),
    ('a flag', '🇮🇩🇯🇵', '🇮🇩'),
    ('a keycap', '1️⃣', ''),
    ('a heart with a variation selector', 'a❤️', 'a'),
    ('a Hangul syllable of separate parts', '\u1112\u1161\u11AB', ''),
    ('a Thai tone mark', 'ที่', 'ที'),
    ('a Thai sara am', 'นำ', 'น'),
    ('a joined Hindi letter', 'क्ष', 'क्'),
    ('a virama', 'क्', 'क'),
    ('a Burmese asat', 'ကော်', 'ကော'),
    ('an Arabic vowel mark', 'بَ', 'ب'),
    ('a line break of two characters', 'a\r\n', 'a'),
    ('nothing', '', ''),
  ]) {
    test('$name: "$text" leaves "$left"', () {
      expect(text.substring(0, text.length - backspaceLength(text)), left);
    });
  }
}
