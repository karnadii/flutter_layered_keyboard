import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/panel_kit.dart';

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
///
/// The user can turn keeping off with [isEnabled]. While off, [add] keeps
/// nothing and [entries] is empty; unpinned entries are dropped at once,
/// pinned ones are kept and come back when it is turned on again. Cut,
/// copy and paste through the system clipboard are not affected.
class ClipboardPanelController extends ChangeNotifier
    implements ClipboardHistory {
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
       _enabledSync = StoredListSync(store: store, key: enabledStoreKey),
       _isLoading = store != null,
       _isLoadingEnabled = store != null {
    _sync.start(_applyLoaded);
    _enabledSync.start(_applyEnabledLoaded);
  }

  /// The key the entries are stored under in a [KeyboardDataStore].
  static const String storeKey = 'clipboard.entries';

  /// The key the on/off choice is stored under in a [KeyboardDataStore].
  static const String enabledStoreKey = 'clipboard.enabled';

  /// Texts longer than this are not kept.
  static const int _maxTextLength = 10000;

  /// Maximum number of unpinned entries retained. Pinned entries are not
  /// counted and are never dropped to meet this limit.
  final int maxEntries;

  /// How long an unpinned entry is kept.
  final Duration maxAge;

  final DateTime Function() _clock;
  final StoredListSync _sync;
  final StoredListSync _enabledSync;

  // Newest first, whatever their pin. [entries] partitions this list, so
  // entries with equal times keep the order they were copied in.
  final List<ClipboardEntry> _entries = [];

  bool _isDisposed = false;
  bool _isLoading;
  bool _isLoadingEnabled;
  bool _didClearWhileLoading = false;
  bool _isEnabled = true;
  Future<void>? _readyFuture;

  /// Completes when loading from the store ended, also after an error.
  ///
  /// The entries and the [isEnabled] choice load in parallel, and this
  /// completes only when both have. Without a store it is already complete.
  Future<void> get ready => _readyFuture ??= Future.wait<void>([
    _sync.ready,
    _enabledSync.ready,
  ]).then((_) {});

  /// Whether what the keyboard cuts or copies is kept here.
  ///
  /// On at first. While off, [add] does nothing, [entries] is empty, and
  /// unpinned entries are dropped at once; pinned entries are kept and
  /// return when it is turned on again. The choice is saved in the store
  /// under [enabledStoreKey] and loaded before [ready] completes, so a
  /// choice made while that load is still running wins over the saved one.
  bool get isEnabled => _isEnabled;

  /// Turns keeping on or off; see [isEnabled].
  set isEnabled(bool value) {
    if (_isDisposed) return;
    if (value == _isEnabled) {
      // Nothing changed, but while the saved choice is still loading the
      // press must be recorded, or the load would undo it.
      if (_isLoadingEnabled) {
        _enabledSync.save([value.toString()]);
      }
      return;
    }
    _isEnabled = value;
    if (!value) {
      _entries.removeWhere((entry) => !entry.isPinned);
      _save();
    }
    _enabledSync.save([value.toString()]);
    if (_isDisposed) return;
    notifyListeners();
  }

  /// The kept texts: pinned entries first, then newest first.
  ///
  /// Empty while [isEnabled] is off, also for the pinned entries kept
  /// behind it. Reading this drops unpinned entries older than [maxAge]
  /// from the list, so the next save no longer writes them.
  List<ClipboardEntry> get entries {
    if (!_isEnabled) return const [];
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
  @override
  void add(String text) {
    if (_isDisposed ||
        !_isEnabled ||
        text.isEmpty ||
        text.length > _maxTextLength) {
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

  /// Removes every entry with one of [entries]' texts.
  ///
  /// Entries are matched by text, like [remove]. Saves and notifies once,
  /// and does nothing when none of them is kept.
  void removeAll(Iterable<ClipboardEntry> entries) {
    if (_isDisposed) return;
    _pruneExpired(_entries);
    final texts = {for (final entry in entries) entry.text};
    final before = _entries.length;
    _entries.removeWhere((entry) => texts.contains(entry.text));
    if (_entries.length == before) return;
    _save();
    if (_isDisposed) return;
    notifyListeners();
  }

  /// Pins every kept entry with one of [entries]' texts.
  ///
  /// Entries are matched by text, like [pin]. Saves and notifies once, and
  /// does nothing when none of them changes.
  void pinAll(Iterable<ClipboardEntry> entries) => _setPinnedAll(entries, true);

  /// Unpins every kept entry with one of [entries]' texts.
  ///
  /// Entries are matched by text, like [unpin]. Saves and notifies once,
  /// and does nothing when none of them changes. While [isEnabled] is off
  /// the entries are dropped instead, as unpinned ones do not stay then.
  void unpinAll(Iterable<ClipboardEntry> entries) =>
      _setPinnedAll(entries, false);

  void _setPinnedAll(Iterable<ClipboardEntry> entries, bool isPinned) {
    if (_isDisposed) return;
    _pruneExpired(_entries);
    final texts = {for (final entry in entries) entry.text};
    var changed = false;
    if (!_isEnabled && !isPinned) {
      final before = _entries.length;
      _entries.removeWhere((entry) => texts.contains(entry.text));
      changed = _entries.length != before;
    } else {
      for (var i = 0; i < _entries.length; i++) {
        final old = _entries[i];
        if (texts.contains(old.text) && old.isPinned != isPinned) {
          _entries[i] = ClipboardEntry(
            text: old.text,
            time: old.time,
            isPinned: isPinned,
          );
          changed = true;
        }
      }
      if (changed && !isPinned) _enforceLimit(_entries);
    }
    if (!changed) return;
    _save();
    if (_isDisposed) return;
    notifyListeners();
  }

  void _setPinned(String text, bool isPinned) {
    if (_isDisposed) return;
    _pruneExpired(_entries);
    final index = _entries.indexWhere((entry) => entry.text == text);
    if (index < 0 || _entries[index].isPinned == isPinned) return;
    if (!_isEnabled && !isPinned) {
      // Unpinned entries do not stay while keeping is off.
      _entries.removeAt(index);
      _save();
      if (_isDisposed) return;
      notifyListeners();
      return;
    }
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

  /// Applies the saved on/off choice. A choice made while loading wins
  /// over it and is saved back; anything but a saved `false` means on.
  List<String>? _applyEnabledLoaded(
    List<String>? loaded,
    bool hasLocalChanges,
  ) {
    _isLoadingEnabled = false;
    if (_isDisposed) return null;
    if (hasLocalChanges) return [_isEnabled.toString()];
    final saved =
        !(loaded != null && loaded.isNotEmpty && loaded.first == 'false');
    if (saved == _isEnabled) return null;
    _isEnabled = saved;
    if (!saved) {
      _entries.removeWhere((entry) => !entry.isPinned);
      _save();
    }
    if (_isDisposed) return null;
    notifyListeners();
    return null;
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
    if (!_isEnabled) {
      // Keeping is off: stored unpinned entries do not come back, the
      // pinned ones stay for when it is turned on again.
      merged.removeWhere((entry) => !entry.isPinned);
    }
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
    _enabledSync.dispose();
    super.dispose();
  }
}
