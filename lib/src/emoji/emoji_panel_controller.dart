import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'emoji_data.dart';

/// Holds shared state across `EmojiPanel` and `EmojiSearchPanel`, such as
/// recently used emojis.
class EmojiPanelController extends ChangeNotifier {
  /// Creates an emoji panel controller.
  ///
  /// [initialRecents] seeds the Recent Emoji section (for example, loaded from
  /// local storage). [maxRecents] caps how many recent entries are kept.
  EmojiPanelController({
    List<EmojiEntry> initialRecents = const [],
    this.maxRecents = 36,
    this.onRecentsChanged,
  }) : assert(maxRecents >= 0, 'maxRecents must not be negative'),
       _recents = List<EmojiEntry>.from(initialRecents.take(maxRecents));

  /// Maximum number of recent emojis retained.
  final int maxRecents;

  /// Called whenever the recent emojis list changes.
  final ValueChanged<List<EmojiEntry>>? onRecentsChanged;

  final List<EmojiEntry> _recents;

  /// The recently used emojis, most recent first.
  UnmodifiableListView<EmojiEntry> get recentEmojis =>
      UnmodifiableListView<EmojiEntry>(_recents);

  /// Records [entry] as the most recently used emoji.
  void record(EmojiEntry entry) {
    if (maxRecents == 0) return;
    _recents.removeWhere((existing) => existing.char == entry.char);
    _recents.insert(0, entry);
    if (_recents.length > maxRecents) {
      _recents.removeRange(maxRecents, _recents.length);
    }
    onRecentsChanged?.call(List<EmojiEntry>.unmodifiable(_recents));
    notifyListeners();
  }

  /// Clears all recent emojis.
  void clearRecents() {
    if (_recents.isEmpty) return;
    _recents.clear();
    onRecentsChanged?.call(const []);
    notifyListeners();
  }
}
