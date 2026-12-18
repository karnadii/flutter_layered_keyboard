import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Composes hiragana from romaji typed on a Latin keymap.
///
/// The usual Hepburn spellings convert as they finish: `ka` is `か`, `sha` is
/// `しゃ`, `xtu` is `っ`. A doubled consonant becomes a small `っ` (`kka` is
/// `っか`), `n` before a consonant becomes `ん`, `nn` is `ん` right away
/// (`honnya` is `ほんや`), and an apostrophe separates it (`n'ya` is `んや`).
/// `-` types the long vowel mark `ー`.
///
/// A spelling still waiting for its next letter stays visible as romaji
/// (`k` on the way to `ka`), so Backspace removes it one character at a time.
/// On commit, a waiting `n` becomes `ん`.
///
/// Kanji conversion is a dictionary concern and belongs to a host word stage,
/// not to this stage: it composes kana only.
final class RomajiStage extends InputStage {
  /// Creates a romaji composing stage.
  RomajiStage();

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is CharacterAction) {
      return _type(target, event.character ?? action.character);
    }
    if (action is BackspaceAction) return _backspace(target);
    _finishWord(target);
    return false;
  }

  /// Commits the word being composed, turning a waiting `n` into `ん`.
  @override
  void finish(TextTarget target) => _finishWord(target);

  @override
  void reset() {}

  @override
  void dispose() {}

  bool _type(TextTarget target, String char) {
    final value = target.value;
    final hasComposing = _hasComposingIn(value);
    if (hasComposing && !_atEndOf(value)) {
      // The cursor left the composing word: commit it and start a new one
      // from the typed character, still converting romaji.
      target.finishComposing();
      if (!_isRomaji(char)) return false;
      final (kana, pending) = _convert(char.toLowerCase());
      target.setComposing('$kana$pending');
      return true;
    }
    final word = hasComposing
        ? value.text.substring(value.composing.start, value.composing.end)
        : '';
    final tail = _romajiTail(word);
    final prefix = word.substring(0, word.length - tail.length);
    if (!_isRomaji(char)) {
      // Settle a waiting n before the separator, so `hon.` is ほん, then let
      // the punctuation type after the committed word.
      final settled = _settle(tail);
      if (settled != tail) target.setComposing('$prefix$settled');
      target.finishComposing();
      return false;
    }
    final (kana, pending) = _convert(tail + char.toLowerCase());
    target.setComposing('$prefix$kana$pending');
    return true;
  }

  bool _backspace(TextTarget target) {
    final value = target.value;
    if (!_hasComposingIn(value)) return false;
    if (!_atEndOf(value)) {
      target.finishComposing();
      return false;
    }
    final composing = value.composing;
    final word = value.text.substring(composing.start, composing.end);
    target.setComposing(word.characters.skipLast(1).toString());
    return true;
  }

  static void _finishWord(TextTarget target) {
    final value = target.value;
    if (!_hasComposingIn(value)) return;
    final composing = value.composing;
    final word = value.text.substring(composing.start, composing.end);
    // Only touch the text while the stage still owns the range: a moved
    // cursor or selection means someone else is composing now.
    if (_atEndOf(value)) {
      final tail = _romajiTail(word);
      final settled = _settle(tail);
      if (settled != tail) {
        target.setComposing(
          '${word.substring(0, word.length - tail.length)}$settled',
        );
      }
    }
    target.finishComposing();
  }

  /// A waiting `n` becomes ん when the word ends; other pending romaji stays.
  static String _settle(String tail) {
    if (tail.endsWith('nn')) {
      return '${tail.substring(0, tail.length - 2)}ん';
    }
    if (tail.endsWith('n')) {
      return '${tail.substring(0, tail.length - 1)}ん';
    }
    return tail;
  }

  /// Converts the longest spellings of [buffer] to kana, returning the kana
  /// and the romaji still waiting for its next letter.
  static (String, String) _convert(String buffer) {
    final out = StringBuffer();
    var rest = buffer;
    while (rest.isNotEmpty) {
      // Hepburn `tch` is a small tsu before ち: `matcha` is まっちゃ.
      if (rest.startsWith('tch')) {
        out.write('っ');
        rest = rest.substring(1);
        continue;
      }
      // A doubled consonant is a small tsu: `kka` is `っか`.
      if (rest.length >= 2 &&
          rest[0] == rest[1] &&
          _consonants.contains(rest[0]) &&
          rest[0] != 'n') {
        out.write('っ');
        rest = rest.substring(1);
        continue;
      }
      if (rest.length >= 2 && rest[0] == 'n') {
        final next = rest[1];
        if (next == "'") {
          out.write('ん');
          rest = rest.substring(2);
          continue;
        }
        if (next == 'n') {
          // `nn` is ん right away, as in Japanese IMEs: `honni` is ほんい,
          // and `nnna` starts the next syllable with the third n.
          out.write('ん');
          rest = rest.substring(2);
          continue;
        }
        // Before a consonant (but not y, as in `nya`) it is ん.
        if (!_vowels.contains(next) && next != 'y') {
          out.write('ん');
          rest = rest.substring(1);
          continue;
        }
      }
      final match = _longestMatch(rest);
      if (match != null) {
        out.write(_table[match]);
        rest = rest.substring(match.length);
        continue;
      }
      // A prefix of a spelling waits for its next letter.
      if (_table.keys.any((key) => key.startsWith(rest))) break;
      out.write(rest[0]);
      rest = rest.substring(1);
    }
    return (out.toString(), rest);
  }

  static String? _longestMatch(String buffer) {
    String? match;
    for (final key in _table.keys) {
      if (buffer.startsWith(key) && key.length > (match?.length ?? 0)) {
        match = key;
      }
    }
    return match;
  }

  /// The trailing run of romaji in [word], which is still being converted.
  static String _romajiTail(String word) {
    var start = word.length;
    while (start > 0 && _isRomaji(word[start - 1])) {
      start--;
    }
    return word.substring(start);
  }

  static bool _isRomaji(String char) =>
      char.length == 1 && _romajiRegExp.hasMatch(char);

  static final RegExp _romajiRegExp = RegExp(r"[A-Za-z'\-]");

  static const String _vowels = 'aiueo';

  static const String _consonants = 'bcdfghjklmnpqrstvwxyz';

  static bool _hasComposingIn(TextEditingValue value) {
    final composing = value.composing;
    return composing.isValid &&
        !composing.isCollapsed &&
        composing.start <= composing.end &&
        composing.end <= value.text.length;
  }

  static bool _atEndOf(TextEditingValue value) {
    final selection = value.selection;
    return selection.isValid &&
        selection.isCollapsed &&
        selection.extentOffset == value.composing.end;
  }

  /// Romaji spellings and their kana, Hepburn first with the common
  /// kunrei-shiki alternatives beside them.
  static const Map<String, String> _table = {
    'a': 'あ',
    'i': 'い',
    'u': 'う',
    'e': 'え',
    'o': 'お',
    'ka': 'か',
    'ki': 'き',
    'ku': 'く',
    'ke': 'け',
    'ko': 'こ',
    'sa': 'さ',
    'si': 'し',
    'shi': 'し',
    'su': 'す',
    'se': 'せ',
    'so': 'そ',
    'ta': 'た',
    'ti': 'ち',
    'chi': 'ち',
    'tu': 'つ',
    'tsu': 'つ',
    'tsa': 'つぁ',
    'tsi': 'つぃ',
    'tse': 'つぇ',
    'tso': 'つぉ',
    'te': 'て',
    'thi': 'てぃ',
    'tha': 'てゃ',
    'thu': 'てゅ',
    'tho': 'てょ',
    'to': 'と',
    'twu': 'とぅ',
    'na': 'な',
    'ni': 'に',
    'nu': 'ぬ',
    'ne': 'ね',
    'no': 'の',
    'ha': 'は',
    'hi': 'ひ',
    'hu': 'ふ',
    'fu': 'ふ',
    'fa': 'ふぁ',
    'fi': 'ふぃ',
    'fe': 'ふぇ',
    'fo': 'ふぉ',
    'fyu': 'ふゅ',
    'he': 'へ',
    'ho': 'ほ',
    'ma': 'ま',
    'mi': 'み',
    'mu': 'む',
    'me': 'め',
    'mo': 'も',
    'ya': 'や',
    'yu': 'ゆ',
    'yo': 'よ',
    'ra': 'ら',
    'ri': 'り',
    'ru': 'る',
    're': 'れ',
    'ro': 'ろ',
    'wa': 'わ',
    'wi': 'うぃ',
    'we': 'うぇ',
    'wyi': 'ゐ',
    'wye': 'ゑ',
    'wo': 'を',
    'wha': 'うぁ',
    'whi': 'うぃ',
    'whe': 'うぇ',
    'who': 'うぉ',
    'ye': 'いぇ',
    'ga': 'が',
    'gi': 'ぎ',
    'gu': 'ぐ',
    'ge': 'げ',
    'go': 'ご',
    'za': 'ざ',
    'zi': 'じ',
    'ji': 'じ',
    'zu': 'ず',
    'ze': 'ぜ',
    'zo': 'ぞ',
    'da': 'だ',
    'di': 'ぢ',
    'du': 'づ',
    'dzu': 'づ',
    'de': 'で',
    'do': 'ど',
    'dya': 'ぢゃ',
    'dyu': 'ぢゅ',
    'dyo': 'ぢょ',
    'dha': 'でゃ',
    'dhi': 'でぃ',
    'dhu': 'でゅ',
    'dho': 'でょ',
    'dwu': 'どぅ',
    'ba': 'ば',
    'bi': 'び',
    'bu': 'ぶ',
    'be': 'べ',
    'bo': 'ぼ',
    'pa': 'ぱ',
    'pi': 'ぴ',
    'pu': 'ぷ',
    'pe': 'ぺ',
    'po': 'ぽ',
    'vu': 'ゔ',
    'va': 'ゔぁ',
    'vi': 'ゔぃ',
    've': 'ゔぇ',
    'vo': 'ゔぉ',
    'kya': 'きゃ',
    'kyu': 'きゅ',
    'kyo': 'きょ',
    'gya': 'ぎゃ',
    'gyu': 'ぎゅ',
    'gyo': 'ぎょ',
    'sha': 'しゃ',
    'shu': 'しゅ',
    'sho': 'しょ',
    'sya': 'しゃ',
    'syu': 'しゅ',
    'syo': 'しょ',
    'ja': 'じゃ',
    'ju': 'じゅ',
    'jo': 'じょ',
    'jya': 'じゃ',
    'jyu': 'じゅ',
    'jyo': 'じょ',
    'je': 'じぇ',
    'jye': 'じぇ',
    'zya': 'じゃ',
    'zyu': 'じゅ',
    'zyo': 'じょ',
    'zye': 'じぇ',
    'cha': 'ちゃ',
    'chu': 'ちゅ',
    'cho': 'ちょ',
    'che': 'ちぇ',
    'cya': 'ちゃ',
    'cyu': 'ちゅ',
    'cyo': 'ちょ',
    'cye': 'ちぇ',
    'tya': 'ちゃ',
    'tyu': 'ちゅ',
    'tyo': 'ちょ',
    'tye': 'ちぇ',
    'sye': 'しぇ',
    'she': 'しぇ',
    'nya': 'にゃ',
    'nyu': 'にゅ',
    'nyo': 'にょ',
    'hya': 'ひゃ',
    'hyu': 'ひゅ',
    'hyo': 'ひょ',
    'bya': 'びゃ',
    'byu': 'びゅ',
    'byo': 'びょ',
    'pya': 'ぴゃ',
    'pyu': 'ぴゅ',
    'pyo': 'ぴょ',
    'mya': 'みゃ',
    'myu': 'みゅ',
    'myo': 'みょ',
    'rya': 'りゃ',
    'ryu': 'りゅ',
    'ryo': 'りょ',
    'xa': 'ぁ',
    'la': 'ぁ',
    'xi': 'ぃ',
    'li': 'ぃ',
    'xu': 'ぅ',
    'lu': 'ぅ',
    'xe': 'ぇ',
    'le': 'ぇ',
    'xo': 'ぉ',
    'lo': 'ぉ',
    'xtu': 'っ',
    'xtsu': 'っ',
    'ltu': 'っ',
    'ltsu': 'っ',
    'xya': 'ゃ',
    'lya': 'ゃ',
    'xyu': 'ゅ',
    'lyu': 'ゅ',
    'xyo': 'ょ',
    'lyo': 'ょ',
    'xwa': 'ゎ',
    'lwa': 'ゎ',
    'xn': 'ん',
    '-': 'ー',
  };
}
