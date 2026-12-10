import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../storage/keyboard_data_store.dart';
import '../storage/stored_list_sync.dart';

/// One text the keyboard cut or copied, kept for the clipboard panel.
@immutable
class ClipboardEntry {
  /// Creates an entry holding [text], copied at [time].
  const ClipboardEntry({
    required this.text,
    required this.time,
    this.isPinned = false,
  });

  /// The copied text.
  final String text;

  /// When the text was copied, by the controller's clock.
  final DateTime time;

  /// Whether the user pinned this entry, so it stays past [ClipboardPanelController.maxAge]
  /// and past the entry limit.
  final bool isPinned;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClipboardEntry &&
          other.text == text &&
          other.time == time &&
          other.isPinned == isPinned;

  @override
  int get hashCode => Object.hash(text, time, isPinned);

  @override
  String toString() =>
      'ClipboardEntry($text, $time${isPinned ? ', pinned' : ''})';
}

/// Holds the texts cut or copied with the keyboard, for a clipboard panel.
///
/// The system clipboard is never read by this controller: only what the
/// keyboard itself cut or copied is kept, through [add]. With a
/// [KeyboardDataStore], entries load once and are saved back after every
/// change, one JSON string per entry. An entry that cannot be read back is
/// dropped.
///
/// Entries expire after [maxAge], except pinned ones. Expiry needs no
/// timer: expired entries simply stop showing in [entries], and leave the
/// store at the next write.
class ClipboardPanelController extends ChangeNotifier {
  /// Creates a clipboard panel controller.
  ///
  /// [maxEntries] caps the unpinned entries kept; pinned entries do not
  /// count towards it. Entries older than [maxAge] expire, pinned ones
  /// stay. [clock] replaces [DateTime.now], for tests. Texts over
  /// [_maxTextLength] characters are not kept.
  ClipboardPanelController({
    KeyboardDataStore? store,
    this.maxEntries = 20,
    this.maxAge = const Duration(hours: 1),
    DateTime Function()? clock,
  }) : assert(maxEntries >= 0, 'maxEntries must not be negative'),
       assert(!maxAge.isNegative, 'maxAge must not be negative'),
       _clock = clock ?? DateTime.now,
       _sync = StoredListSync(store: store, key: storeKey),
       _isLoading = store != null {
    _sync.start(_applyLoaded);
  }

  /// The key the entries are stored under in a [KeyboardDataStore].
  static const String storeKey = 'clipboard.entries';

  /// Texts longer than this are not kept.
  static const int _maxTextLength = 10000;

  /// Maximum number of unpinned entries retained. Pinned entries are not
  /// counted and are never dropped to meet this limit.
  final int maxEntries;

  /// How long an unpinned entry is kept.
  final Duration maxAge;

  final DateTime Function() _clock;
  final StoredListSync _sync;

  // Newest first, whatever their pin. [entries] partitions this list, so
  // entries with equal times keep the order they were copied in.
  final List<ClipboardEntry> _entries = [];

  bool _isDisposed = false;
  bool _isLoading;
  bool _didClearWhileLoading = false;

  /// Completes when loading from the store ended, also after an error.
  ///
  /// Without a store it is already complete.
  Future<void> get ready => _sync.ready;

  /// The kept texts: pinned entries first, then newest first.
  ///
  /// Reading this drops unpinned entries older than [maxAge] from the
  /// list, so the next save no longer writes them.
  List<ClipboardEntry> get entries {
    _pruneExpired(_entries);
    return List<ClipboardEntry>.unmodifiable([
      for (final entry in _entries)
        if (entry.isPinned) entry,
      for (final entry in _entries)
        if (!entry.isPinned) entry,
    ]);
  }

  /// Keeps [text] as the newest entry.
  ///
  /// Copying the same text again moves its entry to the top instead of
  /// adding a second one, and keeps its pin. Empty texts and texts over
  /// [_maxTextLength] characters are not kept.
  void add(String text) {
    if (_isDisposed || text.isEmpty || text.length > _maxTextLength) {
      return;
    }
    _pruneExpired(_entries);
    final index = _entries.indexWhere((entry) => entry.text == text);
    final ClipboardEntry entry;
    if (index >= 0) {
      entry = ClipboardEntry(
        text: text,
        time: _clock(),
        isPinned: _entries[index].isPinned,
      );
      _entries.removeAt(index);
    } else {
      entry = ClipboardEntry(text: text, time: _clock());
    }
    _entries.insert(0, entry);
    _enforceLimit(_entries);
    _save();
    if (_isDisposed) return;
    notifyListeners();
  }

  /// Pins the entry with [entry]'s text, so it no longer expires or counts
  /// towards [maxEntries].
  void pin(ClipboardEntry entry) => _setPinned(entry.text, true);

  /// Unpins the entry with [entry]'s text.
  void unpin(ClipboardEntry entry) => _setPinned(entry.text, false);

  /// Removes the entry with [entry]'s text.
  void remove(ClipboardEntry entry) {
    if (_isDisposed) return;
    _pruneExpired(_entries);
    final index = _entries.indexWhere((e) => e.text == entry.text);
    if (index < 0) return;
    _entries.removeAt(index);
    _save();
    if (_isDisposed) return;
    notifyListeners();
  }

  /// Removes every unpinned entry. Pinned entries stay.
  void clear() {
    if (_isDisposed) return;
    if (_isLoading) {
      _didClearWhileLoading = true;
    }
    final kept = _entries.where((entry) => entry.isPinned).length;
    if (_entries.length == kept) {
      // Nothing of ours to drop, but a load still running must hear that
      // the clear happened, so stored unpinned entries do not come back.
      if (_isLoading) _sync.save(_encoded(_entries));
      return;
    }
    _entries.removeWhere((entry) => !entry.isPinned);
    _save();
    if (_isDisposed) return;
    notifyListeners();
  }

  void _setPinned(String text, bool isPinned) {
    if (_isDisposed) return;
    _pruneExpired(_entries);
    final index = _entries.indexWhere((entry) => entry.text == text);
    if (index < 0 || _entries[index].isPinned == isPinned) return;
    final old = _entries[index];
    _entries[index] = ClipboardEntry(
      text: old.text,
      time: old.time,
      isPinned: isPinned,
    );
    if (!isPinned) {
      _enforceLimit(_entries);
      if (!_entries.any((entry) => entry.text == text)) {
        _save();
        if (_isDisposed) return;
        notifyListeners();
        return;
      }
    }
    _save();
    if (_isDisposed) return;
    notifyListeners();
  }

  /// Drops unpinned entries older than [maxAge] from [list].
  void _pruneExpired(List<ClipboardEntry> list) {
    final now = _clock();
    list.removeWhere(
      (entry) => !entry.isPinned && now.difference(entry.time) > maxAge,
    );
  }

  /// Drops the oldest unpinned entries over [maxEntries] from [list].
  /// Pinned entries neither count nor are dropped.
  void _enforceLimit(List<ClipboardEntry> list) {
    var excess = list.where((entry) => !entry.isPinned).length - maxEntries;
    for (var i = list.length - 1; i >= 0 && excess > 0; i--) {
      if (!list[i].isPinned) {
        list.removeAt(i);
        excess--;
      }
    }
  }

  void _save() {
    _pruneExpired(_entries);
    _sync.save(_encoded(_entries));
  }

  /// Merges the stored [loaded] entries behind everything held already,
  /// and returns what to save back, if anything changed locally while
  /// loading.
  List<String>? _applyLoaded(List<String>? loaded, bool hasLocalChanges) {
    _isLoading = false;
    if (_isDisposed) return null;

    final merged = _mergedWithLoaded(loaded);
    final didClear = _didClearWhileLoading;
    _didClearWhileLoading = false;
    if (!_listEquals(_encoded(merged), _encoded(_entries))) {
      _entries
        ..clear()
        ..addAll(merged);
      if (_isDisposed) return null;
      notifyListeners();
    }
    return hasLocalChanges || didClear ? _encoded(_entries) : null;
  }

  /// Everything already held, then the stored entries not already held.
  ///
  /// A text held on both sides keeps the held copy's time, and its pin if
  /// either side pinned it. After a clear while loading, stored unpinned
  /// entries stay out; stored pinned ones still come in.
  List<ClipboardEntry> _mergedWithLoaded(List<String>? loaded) {
    final merged = List<ClipboardEntry>.of(_entries);
    if (loaded != null) {
      final seen = <String>{for (final entry in merged) entry.text};
      for (final raw in loaded) {
        final entry = _decodeEntry(raw);
        if (entry == null) continue;
        if (_didClearWhileLoading && !entry.isPinned) continue;
        if (!seen.add(entry.text)) {
          if (entry.isPinned) {
            final index = merged.indexWhere((e) => e.text == entry.text);
            if (index >= 0 && !merged[index].isPinned) {
              merged[index] = ClipboardEntry(
                text: entry.text,
                time: merged[index].time,
                isPinned: true,
              );
            }
          }
          continue;
        }
        merged.add(entry);
      }
    }
    _pruneExpired(merged);
    _enforceLimit(merged);
    return merged;
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static List<String> _encoded(List<ClipboardEntry> entries) => [
    for (final entry in entries) _encodeEntry(entry),
  ];

  static String _encodeEntry(ClipboardEntry entry) => jsonEncode({
    'text': entry.text,
    'time': entry.time.microsecondsSinceEpoch,
    'isPinned': entry.isPinned,
  });

  /// The entry [raw] holds, or null when it cannot be read as one.
  static ClipboardEntry? _decodeEntry(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;
    final text = decoded['text'];
    final time = decoded['time'];
    if (text is! String ||
        text.isEmpty ||
        text.length > _maxTextLength ||
        time is! int) {
      return null;
    }
    return ClipboardEntry(
      text: text,
      time: DateTime.fromMicrosecondsSinceEpoch(time),
      isPinned: decoded['isPinned'] == true,
    );
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _sync.dispose();
    super.dispose();
  }
}
