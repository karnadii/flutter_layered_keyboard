import 'package:flutter/foundation.dart';

import 'suggestion.dart';

/// Runs the queries of one suggestion strip.
///
/// The newest query wins: starting one cancels the previous, and a result is
/// only kept when it belongs to the query that is still current. A provider
/// that throws or answers late therefore changes nothing on screen, and its
/// error is reported without reaching the typing path.
class SuggestionSession extends ChangeNotifier {
  /// Runs queries against a provider.
  SuggestionSession(this._provider);

  SuggestionProvider? _provider;
  SuggestionCancellation? _cancellation;
  SuggestionQuery? _query;
  List<Suggestion> _suggestions = const [];
  int _generation = 0;
  bool _disposed = false;

  /// The current query, or null while there is no word.
  SuggestionQuery? get query => _query;

  /// The suggestions of the current query, best first.
  List<Suggestion> get suggestions => _suggestions;

  /// Switches to [provider], dropping what the old one showed.
  void setProvider(SuggestionProvider? provider) {
    if (_disposed) return;
    if (identical(provider, _provider)) return;
    _provider = provider;
    final current = _query;
    _query = null;
    update(current);
  }

  /// Starts the query for [query], or clears everything when it is null.
  ///
  /// A query equal to the current one is ignored, so callers may update on
  /// every key event.
  void update(SuggestionQuery? query) {
    if (_disposed) return;
    if (query == _query) return;
    _cancelCurrent();
    _query = query;
    if (query == null || _provider == null) {
      _setSuggestions(const []);
      return;
    }
    final cancellation = SuggestionCancellation();
    _cancellation = cancellation;
    final generation = _generation;
    Future<List<Suggestion>> pending;
    try {
      pending = _provider!.suggest(query, cancellation);
    } catch (error, stack) {
      _report(error, stack);
      _setSuggestions(const []);
      return;
    }
    pending.then<void>(
      (result) {
        if (!_isCurrent(generation, cancellation)) return;
        _setSuggestions(List.unmodifiable(result));
      },
      onError: (Object error, StackTrace stack) {
        if (!_isCurrent(generation, cancellation)) return;
        _report(error, stack);
        _setSuggestions(const []);
      },
    );
  }

  /// Hides the current suggestions until the query changes, as when the
  /// strip's back button is pressed.
  ///
  /// The current query is kept, so re-reporting the same word does not bring
  /// them back; typing on starts a new query.
  void dismiss() {
    if (_disposed) return;
    _cancelCurrent();
    _setSuggestions(const []);
  }

  /// Offers [commit] to the provider.
  void learn(SuggestionCommit commit) {
    if (_disposed) return;
    try {
      _provider?.learn(commit);
    } catch (error, stack) {
      _report(error, stack);
    }
  }

  bool _isCurrent(int generation, SuggestionCancellation cancellation) =>
      !_disposed &&
      generation == _generation &&
      identical(cancellation, _cancellation) &&
      !cancellation.isCancelled;

  void _cancelCurrent() {
    _cancellation?.cancel();
    _cancellation = null;
    _generation++;
  }

  void _setSuggestions(List<Suggestion> suggestions) {
    if (_disposed || listEquals(suggestions, _suggestions)) return;
    _suggestions = suggestions;
    notifyListeners();
  }

  void _report(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'flutter_layered_keyboard',
        context: ErrorDescription('while loading suggestions'),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelCurrent();
    super.dispose();
  }
}
