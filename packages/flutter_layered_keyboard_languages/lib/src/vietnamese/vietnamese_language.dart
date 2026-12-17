import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'telex_stage.dart';
import 'vietnamese_keymap.dart';
import 'vietnamese_strings.dart';

/// Creates a fresh Telex composing stage for each input attaching to
/// Vietnamese.
List<InputStage> vietnameseInputStages() => [TelexStage()];

/// The Vietnamese language: US QWERTY with Vietnamese letters on a long
/// press, a Telex composing stage and Vietnamese strings.
final KeyboardLanguage vietnameseLanguage = KeyboardLanguage(
  id: 'vi',
  name: 'Vietnamese',
  nativeName: 'Tiếng Việt',
  locales: const ['vi'],
  alphabet: 'aăâbcdđeêghiklmnoôơpqrstuưvxy',
  accents: vietnameseAccents,
  letters: vietnameseKeymap,
  strings: vietnameseStrings,
  createInputStages: vietnameseInputStages,
);
