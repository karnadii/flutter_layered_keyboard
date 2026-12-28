import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/suggestions/typed_word_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue at(String text, [int? cursor]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor ?? text.length),
);

void main() {
  late TypedWordTracker tracker;

  setUp(() => tracker = TypedWordTracker());

  /// Types each of [values] in turn and returns the finished words.
  List<SuggestionCommit> type(List<String> values) => [
    for (final value in values) ?tracker.typed(at(value)),
  ];

  test('a word ends at the first character that is not part of one', () {
    expect(type(['d', 'do', "don'", "don't"]), isEmpty);
    expect(type(["don't,"]), const [SuggestionCommit(word: "don't")]);
    expect(type(["don't, "]), isEmpty);
  });

  test('letters typed in the same frame as the space count', () {
    expect(type(['h', 'hey ']), const [SuggestionCommit(word: 'hey')]);
  });

  test('a corrected word says what was typed', () {
    expect(type(['teh', 'the ']), const [
      SuggestionCommit(word: 'the', typedWord: 'teh'),
    ]);
  });

  test('the text before the word comes with it, cut to a length', () {
    final before = 'a ' * 100;
    expect(type(['${before}b', '${before}b ']), [
      SuggestionCommit(word: 'b', textBefore: 'a ' * 50),
    ]);
  });

  test('a number is not a word to learn', () {
    expect(type(['4', '42', '42 ']), isEmpty);
    expect(type(['42 4', '42 4th', '42 4th ']), const [
      SuggestionCommit(word: '4th', textBefore: '42 '),
    ]);
  });

  test('Backspace inside the word keeps it, and past it gives it up', () {
    type(['h', 'he', 'hex']);
    tracker.moved(at('he'));
    expect(type(['hey', 'hey ']), const [SuggestionCommit(word: 'hey')]);

    // Backspace joins the finished word again: typing nothing more in it, a
    // new space doesn't teach it twice.
    tracker.moved(at('hey'));
    expect(type(['hey ']), isEmpty);
  });

  test('a word the cursor leaves is not finished', () {
    type(['hi yo']);
    tracker.moved(at('hi yo', 2));
    expect(tracker.typed(at('hi  yo', 3)), isNull);
  });

  test('Enter ends the word before or after the field handled it', () {
    type(['hi']);
    expect(tracker.end(at('hi')), const SuggestionCommit(word: 'hi'));
    expect(tracker.end(at('hi')), isNull);

    type(['yo']);
    expect(tracker.end(at('')), const SuggestionCommit(word: 'yo'));
    type(['yo']);
    expect(tracker.end(at('yo\n')), const SuggestionCommit(word: 'yo'));
  });
}
