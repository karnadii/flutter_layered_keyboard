import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'japanese_keymap.dart';
import 'japanese_strings.dart';
import 'romaji_stage.dart';

/// Creates a fresh romaji composing stage for each input attaching to
/// Japanese.
List<InputStage> japaneseInputStages() => [RomajiStage()];

/// The Japanese language: a romaji QWERTY layout, a kana composing stage and
/// Japanese strings.
///
/// [KeyboardLanguage.alphabet] lists the romaji letters the layout types: the
/// kana are the stage's output, and kanji conversion belongs to a host word
/// stage.
final KeyboardLanguage japaneseLanguage = KeyboardLanguage(
  id: 'ja',
  name: 'Japanese',
  nativeName: '日本語',
  locales: const ['ja'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  letters: japaneseKeymap,
  strings: japaneseStrings,
  createInputStages: japaneseInputStages,
);
