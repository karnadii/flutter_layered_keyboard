import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/panel_kit.dart';

import 'emoji_data.dart';

/// Holds shared state across `EmojiPanel` and `EmojiSearchPanel`, such as
/// recently used emojis.
///
/// With a [KeyboardDataStore], the recents load from it once and are saved
/// back after every change, as the emoji characters under [storeKey].
class EmojiPanelController extends ChangeNotifier {
  /// Creates an emoji panel controller.
  ///
  /// [initialRecents] seeds the Recent Emoji section (for example, loaded from
  /// local storage). [maxRecents] caps how many recent entries are kept. With
  /// a [store], stored recents load once and every change is saved back;
  /// emoji recorded while loading stay first and the loaded ones follow.
  EmojiPanelController({
    List<EmojiEntry> initialRecents = const [],
    this.maxRecents = 36,
    this.onRecentsChanged,
    KeyboardDataStore? store,
  }) : assert(maxRecents >= 0, 'maxRecents must not be negative'),
       _recents = List<EmojiEntry>.from(initialRecents.take(maxRecents)),
       _sync = StoredListSync(store: store, key: storeKey),
       _isLoading = store != null {
    _sync.start(_applyLoaded);
  }

  /// The key the recents are stored under in a [KeyboardDataStore].
  static const String storeKey = 'emoji.recents';

  /// Every entry the built-in catalog knows, by its character.
  ///
  /// Stored characters the catalog does not know, such as a custom emoji
  /// from another catalog, are dropped when loading.
  static final Map<String, EmojiEntry> _catalogByChar = () {
    final byChar = <String, EmojiEntry>{};
    for (final category in EmojiCatalog.defaultCategories) {
      for (final entry in category.emojis) {
        byChar.putIfAbsent(entry.character, () => entry);
      }
    }
    for (final category in EmojiCatalog.defaultKaomojiCategories) {
      for (final entry in category.emojis) {
        byChar.putIfAbsent(entry.character, () => entry);
      }
    }
    return Map<String, EmojiEntry>.unmodifiable(byChar);
  }();

  /// Maximum number of recent emojis retained.
  final int maxRecents;

  /// Called whenever the recent emojis list changes.
  final ValueChanged<List<EmojiEntry>>? onRecentsChanged;

  final List<EmojiEntry> _recents;
  final StoredListSync _sync;

  bool _isDisposed = false;
  bool _isLoading;
  bool _didClearWhileLoading = false;

  /// Completes when loading from the store ended, also after an error.
  ///
  /// Without a store it is already complete.
  Future<void> get ready => _sync.ready;

  /// The recently used emojis, most recent first.
  UnmodifiableListView<EmojiEntry> get recentEmojis =>
      UnmodifiableListView<EmojiEntry>(_recents);

  /// Records [entry] as the most recently used emoji.
  void record(EmojiEntry entry) {
    if (_isDisposed || maxRecents == 0) return;
    _recents.removeWhere((existing) => existing.character == entry.character);
    _recents.insert(0, entry);
    if (_recents.length > maxRecents) {
      _recents.removeRange(maxRecents, _recents.length);
    }
    onRecentsChanged?.call(List<EmojiEntry>.unmodifiable(_recents));
    if (_isDisposed) return;
    _sync.save(_chars);
    if (_isDisposed) return;
    notifyListeners();
  }

  /// Clears all recent emojis.
  void clearRecents() {
    if (_isDisposed) return;
    if (_isLoading) {
      _didClearWhileLoading = true;
    }
    if (_recents.isEmpty) {
      if (_isLoading) {
        _sync.save(const []);
      }
      return;
    }
    _recents.clear();
    onRecentsChanged?.call(const []);
    if (_isDisposed) return;
    _sync.save(const []);
    if (_isDisposed) return;
    notifyListeners();
  }

  /// Merges the stored [loaded] characters behind everything recorded
  /// already, and returns what to save back, if anything changed locally
  /// while loading.
  List<String>? _applyLoaded(List<String>? loaded, bool hasLocalChanges) {
    _isLoading = false;
    if (_isDisposed) return null;

    final merged = _mergedWithLoaded(loaded);
    _didClearWhileLoading = false;
    if (!listEquals(_charsOf(merged), _charsOf(_recents))) {
      _recents
        ..clear()
        ..addAll(merged);
      onRecentsChanged?.call(List<EmojiEntry>.unmodifiable(_recents));
      if (_isDisposed) return null;
      notifyListeners();
    }
    return hasLocalChanges ? _chars : null;
  }

  /// Everything already held, then the stored emoji the catalog knows.
  List<EmojiEntry> _mergedWithLoaded(List<String>? loaded) {
    if (loaded == null || loaded.isEmpty || _didClearWhileLoading) {
      return List<EmojiEntry>.of(_recents);
    }
    final merged = <EmojiEntry>[];
    final seenChars = <String>{};
    for (final entry in _recents) {
      if (seenChars.add(entry.character)) {
        merged.add(entry);
      }
    }
    for (final char in loaded) {
      if (merged.length >= maxRecents) break;
      final entry = _catalogByChar[char];
      if (entry != null && seenChars.add(entry.character)) {
        merged.add(entry);
      }
    }
    return merged;
  }

  List<String> get _chars => _charsOf(_recents);

  static List<String> _charsOf(List<EmojiEntry> entries) => [
    for (final entry in entries) entry.character,
  ];

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _sync.dispose();
    super.dispose();
  }
}
