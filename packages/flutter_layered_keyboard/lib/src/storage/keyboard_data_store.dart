import 'dart:async';

/// Keeps small lists between runs. The app implements it, for example on top
/// of shared_preferences, so the keyboard itself needs no storage plugin.
///
/// These three methods are all it will ever have.
abstract interface class KeyboardDataStore {
  /// Reads the values stored under [key], or null when nothing is there.
  Future<List<String>?> read(String key);

  /// Stores [values] under [key], replacing what was there.
  Future<void> write(String key, List<String> values);

  /// Removes whatever was stored under [key].
  Future<void> delete(String key);
}

/// A [KeyboardDataStore] that keeps values in memory only.
///
/// Nothing survives the app closing. It is for tests and as a default where
/// keeping recents between runs does not matter.
final class InMemoryKeyboardDataStore implements KeyboardDataStore {
  final Map<String, List<String>> _values = {};

  @override
  Future<List<String>?> read(String key) async {
    final values = _values[key];
    return values == null ? null : List<String>.of(values);
  }

  @override
  Future<void> write(String key, List<String> values) async {
    _values[key] = List<String>.of(values);
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}
