import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../copy_with.dart';
import '../input/text_target.dart';
import 'word_characters.dart';

/// What a [Suggestion] is, for styling and for provider bookkeeping.
///
/// A minor release may add values: end a `switch` with a default case.
enum SuggestionKind {
  /// An ordinary candidate, such as a completion.
  plain,

  /// The word exactly as the user typed it.
  typedWord,

  /// A longer word that starts with the typed one.
  completion,

  /// A replacement for a misspelled word.
  correction,
}

/// One word the suggestion strip offers to insert.
///
/// [text] is what gets typed, [label] is what the strip shows when it differs
/// (for example a shorter form of a long candidate) and [kind] lets the strip
/// style the entry and a provider tell its own results apart.
@immutable
final class Suggestion {
  /// Creates a suggestion of [text].
  const Suggestion(this.text, {this.label, this.kind = SuggestionKind.plain})
    : assert(text != '', 'A suggestion needs text to insert');

  /// The text inserted when the suggestion is picked.
  final String text;

  /// The text shown in the strip. Defaults to [text].
  final String? label;

  /// What kind of candidate this is.
  final SuggestionKind kind;

  /// The text the strip shows: [label], or [text] when there is none.
  String get displayText => label ?? text;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  Suggestion Function({String text, String? label, SuggestionKind kind})
  get copyWith => _copyWith;

  Suggestion _copyWith({
    Object? text = unset,
    Object? label = unset,
    Object? kind = unset,
  }) => Suggestion(
    given(text, this.text),
    label: given(label, this.label),
    kind: given(kind, this.kind),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Suggestion &&
          other.text == text &&
          other.label == label &&
          other.kind == kind;

  @override
  int get hashCode => Object.hash(text, label, kind);

  @override
  String toString() => 'Suggestion($text, label: $label, kind: $kind)';
}

/// What a [SuggestionProvider] is asked about the text being typed.
///
/// Build one from a field's value with [forValue], which takes the composing
/// word when there is one and the word before the cursor otherwise.
@immutable
final class SuggestionQuery {
  /// Creates a query for [word] with the text before the cursor around it.
  const SuggestionQuery({
    required this.word,
    required this.textBeforeCursor,
    this.locale,
  }) : assert(word != '', 'A query needs a word');

  /// The longest [textBeforeCursor] keeps, in UTF-16 code units.
  ///
  /// Providers rarely need the whole field, and a bounded string keeps a long
  /// document cheap to compare and to send over a network.
  static const int maxTextBeforeCursorLength = 100;

  /// The word being typed: the composing word, or the word before the cursor.
  final String word;

  /// The text from the start of the field up to the cursor, at most
  /// [maxTextBeforeCursorLength] code units of it.
  final String textBeforeCursor;

  /// The locale of the text, when the app's locale is known.
  final Locale? locale;

  /// The query for [value], or null when there is no word at the cursor.
  ///
  /// [locale] is passed through for providers that have dictionaries per
  /// language.
  static SuggestionQuery? forValue(TextEditingValue value, {Locale? locale}) {
    final range = wordRange(value);
    final text = value.text;
    if (range.isCollapsed || range.start < 0 || range.end > text.length) {
      return null;
    }
    final word = text.substring(range.start, range.end);
    if (word.isEmpty) return null;
    final selection = value.selection;
    final cursor = (selection.isValid ? selection.extentOffset : range.end)
        .clamp(0, text.length);
    return SuggestionQuery(
      word: word,
      textBeforeCursor: textBefore(text, cursor),
      locale: locale,
    );
  }

  /// The range of the word [forValue] uses.
  ///
  /// It is the composing range when the field is composing, so a replacement
  /// keeps the field's own idea of the word, and otherwise the run of letters,
  /// digits, marks and apostrophes before the cursor.
  static TextRange wordRange(TextEditingValue value) {
    final text = value.text;
    final composing = value.composing;
    if (composing.isValid &&
        !composing.isCollapsed &&
        composing.start >= 0 &&
        composing.start <= composing.end &&
        composing.end <= text.length) {
      return composing;
    }
    final selection = value.selection;
    final cursor = (selection.isValid ? selection.extentOffset : text.length)
        .clamp(0, text.length);
    var start = cursor;
    while (start > 0) {
      final charStart = _stepBackRune(text, start);
      if (!_isWordCharacter(text.substring(charStart, start))) break;
      start = charStart;
    }
    return TextRange(start: start, end: cursor);
  }

  static final RegExp _wordCharacter = RegExp(
    wordCharacterPattern,
    unicode: true,
  );

  static bool _isWordCharacter(String unit) => _wordCharacter.hasMatch(unit);

  /// The part of [text] before [offset], at most [maxTextBeforeCursorLength]
  /// code units of it.
  @internal
  static String textBefore(String text, int offset) {
    if (offset <= maxTextBeforeCursorLength) return text.substring(0, offset);
    var start = offset - maxTextBeforeCursorLength;
    // Never cut a surrogate pair in half.
    if (start > 0 && _isLowSurrogate(text.codeUnitAt(start))) start++;
    return text.substring(start, offset);
  }

  static int _stepBackRune(String text, int offset) {
    final prev = offset - 1;
    if (prev > 0 &&
        _isLowSurrogate(text.codeUnitAt(prev)) &&
        _isHighSurrogate(text.codeUnitAt(prev - 1))) {
      return prev - 1;
    }
    return prev;
  }

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  SuggestionQuery Function({
    String word,
    String textBeforeCursor,
    Locale? locale,
  })
  get copyWith => _copyWith;

  SuggestionQuery _copyWith({
    Object? word = unset,
    Object? textBeforeCursor = unset,
    Object? locale = unset,
  }) => SuggestionQuery(
    word: given(word, this.word),
    textBeforeCursor: given(textBeforeCursor, this.textBeforeCursor),
    locale: given(locale, this.locale),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SuggestionQuery &&
          other.word == word &&
          other.textBeforeCursor == textBeforeCursor &&
          other.locale == locale;

  @override
  int get hashCode => Object.hash(word, textBeforeCursor, locale);

  @override
  String toString() =>
      'SuggestionQuery(word: $word, '
      'textBeforeCursor: $textBeforeCursor, locale: $locale)';
}

/// Tells a [SuggestionProvider] that its answer is no longer wanted.
///
/// The keyboard cancels a query as soon as the text changes again. A provider
/// can poll [isCancelled], await [whenCancelled] to race it against slow work,
/// or call [throwIfCancelled] between steps. It is plain Dart, so a provider
/// can use it off the UI isolate.
final class SuggestionCancellation {
  /// Creates a cancellation that starts out live.
  SuggestionCancellation();

  final Completer<void> _cancelled = Completer<void>();

  /// Whether the query has been cancelled.
  bool get isCancelled => _cancelled.isCompleted;

  /// Completes when the query is cancelled, and never otherwise.
  Future<void> get whenCancelled => _cancelled.future;

  /// Throws [SuggestionCancelledException] when the query was cancelled.
  ///
  /// A provider can call it between expensive steps instead of checking
  /// [isCancelled] itself.
  void throwIfCancelled() {
    if (isCancelled) throw const SuggestionCancelledException();
  }

  /// Cancels the query.
  ///
  /// The keyboard calls this; a provider only reads the result. Later calls do
  /// nothing.
  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }
}

/// Thrown by [SuggestionCancellation.throwIfCancelled] after cancellation.
final class SuggestionCancelledException implements Exception {
  /// Creates the exception.
  const SuggestionCancelledException();

  @override
  String toString() => 'SuggestionCancelledException: the query was cancelled';
}

/// A word the user committed, for [SuggestionProvider.learn].
@immutable
final class SuggestionCommit {
  /// Creates the commit of [word].
  const SuggestionCommit({
    required this.word,
    this.typedWord,
    this.textBefore = '',
    this.locale,
    this.isPicked = false,
  }) : assert(word != '', 'A commit needs a word');

  /// The word as it stands in the field.
  final String word;

  /// What the user had typed when another word replaced it: the start of a
  /// picked word, or the word a correction changed. Null when [word] was
  /// typed as it is.
  final String? typedWord;

  /// The text before the word, at most
  /// [SuggestionQuery.maxTextBeforeCursorLength] code units of it.
  final String textBefore;

  /// The locale of the text, when the app's locale is known.
  final Locale? locale;

  /// Whether the user picked the word in the suggestion strip. False for a
  /// word they typed and ended with a space, punctuation or Enter.
  final bool isPicked;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SuggestionCommit &&
          other.word == word &&
          other.typedWord == typedWord &&
          other.textBefore == textBefore &&
          other.locale == locale &&
          other.isPicked == isPicked;

  @override
  int get hashCode =>
      Object.hash(word, typedWord, textBefore, locale, isPicked);

  @override
  String toString() =>
      'SuggestionCommit(word: $word, typedWord: $typedWord, '
      'textBefore: $textBefore, locale: $locale, isPicked: $isPicked)';
}

/// Supplies the words the suggestion strip shows.
///
/// The strip calls [suggest] after every change of the word, cancelling the
/// previous query first. An implementation may be slow: a cancelled or
/// superseded result is dropped. Errors are reported to `FlutterError` and
/// never break typing.
///
/// Mix it in, or extend it. Only [suggest] has no default, and members added
/// later come with one:
///
/// ```dart
/// final class MyProvider with SuggestionProvider {
///   @override
///   Future<List<Suggestion>> suggest(
///     SuggestionQuery query,
///     SuggestionCancellation cancel,
///   ) async {
///     final words = await dictionary.lookup(query.word);
///     cancel.throwIfCancelled();
///     return [for (final word in words) Suggestion(word)];
///   }
///
///   @override
///   void learn(SuggestionCommit commit) => dictionary.add(commit.word);
/// }
/// ```
abstract base mixin class SuggestionProvider {
  /// The suggestions for [query], best first.
  ///
  /// Return an empty list for none. Check [cancel] or await its
  /// [SuggestionCancellation.whenCancelled] before expensive work finishes.
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  );

  /// Called with each word the user commits, picked or typed, so the provider
  /// can learn it. By default it does nothing.
  ///
  /// It runs only where [allowsSuggestions] says yes and the field allows
  /// learning: never for obscured fields, and never while typing is private.
  void learn(SuggestionCommit commit) {}
}

/// Whether [hints] allow suggestions to be queried, shown or learned.
///
/// Obscured fields, fields that forbid learning and fields for content that is
/// not prose — email, URL, web search, number, phone, date/time, twitter,
/// visible password, name and street address input — never get suggestions.
/// This matches the input types `allowsWordWork` refuses. A field with
/// autocorrect off still may: suggestions are useful without correction.
bool allowsSuggestions(TextTargetHints hints) {
  if (hints.isObscured || !hints.isLearningAllowed) return false;
  final index = hints.inputType.index;
  return index != TextInputType.emailAddress.index &&
      index != TextInputType.url.index &&
      index != TextInputType.webSearch.index &&
      index != TextInputType.number.index &&
      index != TextInputType.phone.index &&
      index != TextInputType.datetime.index &&
      index != TextInputType.twitter.index &&
      index != TextInputType.visiblePassword.index &&
      index != TextInputType.name.index &&
      index != TextInputType.streetAddress.index;
}
