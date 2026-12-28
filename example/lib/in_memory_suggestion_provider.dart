import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A tiny in-memory word list for the example.
///
/// It offers the words that start with what is typed and remembers the ones
/// the user picked or typed, so those are suggested again. A real app would
/// back this with a dictionary, a frequency list or a service, and learn a
/// typed word only once it has come up a few times.
final class InMemorySuggestionProvider with SuggestionProvider {
  /// Starts with [words], or a short English list.
  InMemorySuggestionProvider([Iterable<String>? words])
    : _words = {...(words ?? _defaultWords)};

  static const List<String> _defaultWords = [
    'the',
    'there',
    'these',
    'they',
    'this',
    'hello',
    'help',
    'held',
    'world',
    'word',
    'work',
    'keyboard',
    'keys',
    'flutter',
    'suggestion',
    'suggestions',
  ];

  final Set<String> _words;

  /// The words known now, learned ones included.
  Set<String> get words => Set.unmodifiable(_words);

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async {
    final typed = query.word.toLowerCase();
    if (typed.isEmpty) return const [];
    final matches = _words.where((word) => word.startsWith(typed)).toList()
      ..sort((a, b) {
        final byLength = a.length.compareTo(b.length);
        return byLength != 0 ? byLength : a.compareTo(b);
      });
    cancel.throwIfCancelled();
    return [
      if (_words.contains(typed))
        Suggestion(typed, kind: SuggestionKind.typedWord),
      for (final match in matches.where((match) => match != typed).take(4))
        Suggestion(
          match,
          kind: match.length == typed.length
              ? SuggestionKind.correction
              : SuggestionKind.completion,
        ),
    ];
  }

  @override
  void learn(SuggestionCommit commit) {
    final word = commit.word.trim().toLowerCase();
    if (word.isNotEmpty) _words.add(word);
  }
}
