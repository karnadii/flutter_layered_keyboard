import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'hangul_stage.dart';
import 'korean_keymap.dart';
import 'korean_strings.dart';

/// Creates a fresh Hangul composing stage for each input attaching to
/// Korean.
List<InputStage> koreanInputStages() => [HangulStage()];

/// The Korean language: two-set Hangul jamo with Shift doubles, a Hangul
/// composing stage and Korean strings.
final KeyboardLanguage koreanLanguage = KeyboardLanguage(
  id: 'ko',
  name: 'Korean',
  nativeName: '한국어',
  locales: const ['ko'],
  // The compatibility jamo the Korean layout types; syllables are composed
  // by the language's Hangul stage.
  alphabet:
      'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ'
      'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅛㅜㅠㅡㅣ',
  letters: koreanKeymap,
  strings: koreanStrings,
  createInputStages: koreanInputStages,
);
