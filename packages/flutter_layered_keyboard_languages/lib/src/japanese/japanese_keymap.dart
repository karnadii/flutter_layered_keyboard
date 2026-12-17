import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Japanese romaji layout: US QWERTY, composed into kana by the
/// language's romaji stage.
final LetterKeymap japaneseKeymap = LetterKeymap.fromStrings(
  name: 'Japanese (Romaji)',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
);
