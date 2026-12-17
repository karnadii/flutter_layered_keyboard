import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> ukrainianAccents = {'г': 'ґ', 'ь': "'"};

/// The Ukrainian letters layout: the standard ЙЦУКЕН rows with `ї` and `є`
/// in place, `ґ` and the apostrophe on a long press.
final LetterKeymap ukrainianKeymap = LetterKeymap.fromStrings(
  name: 'Ukrainian',
  rows: const ['йцукенгшщзхї', 'фівапролджє', 'ячсмитьбю'],
  alternates: letterAlternates(ukrainianAccents),
);
