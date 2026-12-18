import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> russianAccents = {'е': 'ё', 'ь': 'ъ'};

/// The Russian letters layout: the standard ЙЦУКЕН rows, with `ё` and `ъ`
/// on a long press.
final LetterKeymap russianKeymap = LetterKeymap.fromStrings(
  name: 'Russian',
  rows: const ['йцукенгшщзх', 'фывапролджэ', 'ячсмитьбю'],
  alternates: letterAlternates(russianAccents),
);
