import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'chinese_keymap.dart';
import 'chinese_strings.dart';
import 'pinyin_stage.dart';

/// Creates a fresh pinyin composing stage for each input attaching to
/// Chinese.
List<InputStage> chineseInputStages() => [PinyinStage()];

/// The Chinese language: a pinyin QWERTY layout, a tone-mark composing stage
/// and Simplified Chinese strings.
///
/// [KeyboardLanguage.alphabet] lists the pinyin letters the layout types.
/// Hanzi conversion needs a dictionary and a candidate list, so it stays a
/// host word stage with a `SuggestionProvider`.
final KeyboardLanguage chineseLanguage = KeyboardLanguage(
  id: 'zh',
  name: 'Chinese',
  nativeName: '中文',
  locales: const ['zh'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  letters: chineseKeymap,
  strings: chineseStrings,
  createInputStages: chineseInputStages,
);
