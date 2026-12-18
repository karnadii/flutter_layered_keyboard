import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> vietnameseAccents = {
  'a': 'ăâáàảãạ',
  'd': 'đ',
  'e': 'êéèẻẽẹ',
  'i': 'íìỉĩị',
  'o': 'ôơóòỏõọ',
  'u': 'ưúùủũụ',
  'y': 'ýỳỷỹỵ',
};

/// The Vietnamese letters layout: US QWERTY with the Vietnamese letters on a
/// long press, composed further by the Telex stage.
final LetterKeymap vietnameseKeymap = LetterKeymap.fromStrings(
  name: 'Vietnamese',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(vietnameseAccents),
);
