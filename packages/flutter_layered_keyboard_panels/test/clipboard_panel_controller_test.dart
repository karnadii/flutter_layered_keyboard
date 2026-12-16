import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final base = DateTime(2026, 1, 1, 12);

  String encode(String text, DateTime time, {bool isPinned = false}) =>
      jsonEncode({
        'text': text,
        'time': time.microsecondsSinceEpoch,
        'isPinned': isPinned,
      });

  List<String> storedTexts(List<String>? values) => [
    for (final raw in values ?? [])
      (jsonDecode(raw) as Map<String, Object?>)['text'] as String,
  ];

  /// Lets the sync's writes reach an in-memory store.
  Future<void> settleWrites() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  group('ClipboardPanelController', () {
    test('keeps newest first and pinned entries before the rest', () {
      var now = base;
      final controller = ClipboardPanelController(clock: () => now);
      addTearDown(controller.dispose);

      controller.add('first');
      now = now.add(const Duration(minutes: 1));
      controller.add('second');
      now = now.add(const Duration(minutes: 1));
      controller.add('third');

      expect(
        [for (final e in controller.entries) e.text],
        ['third', 'second', 'first'],
      );

      controller.pin(controller.entries.last);
      expect(
        [for (final e in controller.entries) e.text],
        ['first', 'third', 'second'],
      );
      expect(controller.entries.first.isPinned, isTrue);
    });

    test('adding the same text again moves it top and keeps its pin', () {
      var now = base;
      final controller = ClipboardPanelController(clock: () => now);
      addTearDown(controller.dispose);

      controller.add('again');
      controller.pin(controller.entries.single);
      now = now.add(const Duration(minutes: 5));
      controller.add('other');
      now = now.add(const Duration(minutes: 5));
      controller.add('again');

      expect(controller.entries, hasLength(2));
      final again = controller.entries.firstWhere((e) => e.text == 'again');
      expect(again.isPinned, isTrue);
      expect(again.time, now);
      // Pinned first, so the re-added text leads even over the newer copy.
      expect(controller.entries.first.text, 'again');
    });

    test('maxEntries caps unpinned entries only', () {
      var now = base;
      final controller = ClipboardPanelController(
        maxEntries: 2,
        clock: () => now,
      );
      addTearDown(controller.dispose);

      void add(String text) {
        now = now.add(const Duration(minutes: 1));
        controller.add(text);
      }

      add('pinned');
      controller.pin(controller.entries.first);
      add('a');
      add('b');
      add('c');
      add('d');

      // Two unpinned survive beside the pinned one, which never drops.
      expect(
        [for (final e in controller.entries) e.text],
        ['pinned', 'd', 'c'],
      );

      add('e');
      add('f');
      expect(
        [for (final e in controller.entries) e.text],
        ['pinned', 'f', 'e'],
      );
    });

    test('entries past maxAge expire when read, pinned ones stay', () {
      var now = base;
      final controller = ClipboardPanelController(
        maxAge: const Duration(hours: 1),
        clock: () => now,
      );
      addTearDown(controller.dispose);

      controller.add('old');
      now = now.add(const Duration(minutes: 30));
      controller.add('newer');
      controller.add('pinned-old');
      controller.pin(
        controller.entries.firstWhere((e) => e.text == 'pinned-old'),
      );

      now = now.add(const Duration(minutes: 31));
      // 'old' is 61 minutes old without a pin; the pinned one is the same
      // age but stays, and 'newer' is only 31 minutes old.
      expect(
        [for (final e in controller.entries) e.text],
        ['pinned-old', 'newer'],
      );

      now = now.add(const Duration(hours: 5));
      expect([for (final e in controller.entries) e.text], ['pinned-old']);
    });

    test('expired entries leave the store at the next write', () async {
      var now = base;
      final store = InMemoryKeyboardDataStore();
      final controller = ClipboardPanelController(
        store: store,
        maxAge: const Duration(hours: 1),
        clock: () => now,
      );
      addTearDown(controller.dispose);
      await controller.ready;

      controller.add('stale');
      await settleWrites();
      expect(storedTexts(await store.read(ClipboardPanelController.storeKey)), [
        'stale',
      ]);

      now = now.add(const Duration(hours: 2));
      expect(controller.entries, isEmpty);
      controller.add('fresh');
      await settleWrites();
      expect(storedTexts(await store.read(ClipboardPanelController.storeKey)), [
        'fresh',
      ]);
    });

    test('empty and over-long texts are not kept', () {
      final controller = ClipboardPanelController();
      addTearDown(controller.dispose);

      controller.add('');
      controller.add('x' * 10001);
      expect(controller.entries, isEmpty);

      controller.add('x' * 10000);
      expect(controller.entries.single.text, hasLength(10000));
    });

    test('pin, unpin, remove and clear match by text', () {
      final controller = ClipboardPanelController();
      addTearDown(controller.dispose);

      controller.add('keep');
      controller.add('drop');
      controller.pin(
        ClipboardEntry(text: 'keep', time: DateTime(2000)),
        // A stale copy of the entry still names the same text.
      );
      expect(controller.entries.first.text, 'keep');
      expect(controller.entries.first.isPinned, isTrue);

      controller.clear();
      expect([for (final e in controller.entries) e.text], ['keep']);

      controller.unpin(controller.entries.single);
      expect(controller.entries.single.isPinned, isFalse);

      controller.remove(controller.entries.single);
      expect(controller.entries, isEmpty);
    });

    test('entries go to the store and back', () async {
      final store = InMemoryKeyboardDataStore();
      final first = ClipboardPanelController(store: store, clock: () => base);
      addTearDown(first.dispose);
      await first.ready;

      first.add('one');
      first.add('two');
      first.pin(first.entries.last);
      await settleWrites();
      first.dispose();

      final second = ClipboardPanelController(
        store: store,
        clock: () => base.add(const Duration(minutes: 10)),
      );
      addTearDown(second.dispose);
      await second.ready;

      expect([for (final e in second.entries) e.text], ['one', 'two']);
      expect(second.entries.first.isPinned, isTrue);
      expect(second.entries.first.time, base);
    });

    test('stored entries that cannot be read are dropped', () async {
      final store = InMemoryKeyboardDataStore();
      await store.write(ClipboardPanelController.storeKey, [
        'not json',
        '{"text":42,"time":0}',
        '{"text":"no time"}',
        encode('readable', base),
        encode('x' * 10001, base),
      ]);
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );
      addTearDown(controller.dispose);
      await controller.ready;

      expect([for (final e in controller.entries) e.text], ['readable']);
    });

    test('adding while loading keeps the new entry first', () async {
      final store = _PendingReadStore([
        encode('stored', base),
        encode('older', base),
      ]);
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );
      addTearDown(controller.dispose);

      controller.add('local');
      store.completeRead();
      await controller.ready;
      await settleWrites();

      expect(
        [for (final e in controller.entries) e.text],
        ['local', 'stored', 'older'],
      );
      expect(storedTexts(store.writes.last), ['local', 'stored', 'older']);
    });

    test('clearing while loading keeps only stored pinned entries', () async {
      final store = _PendingReadStore([
        encode('pinned stored', base, isPinned: true),
        encode('plain stored', base),
      ]);
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );
      addTearDown(controller.dispose);

      controller.add('local');
      controller.clear();
      store.completeRead();
      await controller.ready;
      await settleWrites();

      expect([for (final e in controller.entries) e.text], ['pinned stored']);
      expect(storedTexts(store.writes.last), ['pinned stored']);
    });

    test('turning keeping off drops unpinned, hides pinned, blocks adds', () {
      final controller = ClipboardPanelController(clock: () => base);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.add('pinned');
      controller.pin(controller.entries.single);
      controller.add('plain');
      expect(notifications, 3);

      controller.isEnabled = false;
      expect(controller.isEnabled, isFalse);
      expect(controller.entries, isEmpty);
      expect(notifications, 4);

      controller.add('while off');
      expect(controller.entries, isEmpty);
      expect(notifications, 4);

      controller.isEnabled = false; // No change, no second word.
      expect(notifications, 4);

      controller.isEnabled = true;
      expect(notifications, 5);
      // The pinned entry is back; the unpinned one was dropped at once.
      expect([for (final e in controller.entries) e.text], ['pinned']);
      expect(controller.entries.single.isPinned, isTrue);
    });

    test('the off choice is saved and loaded', () async {
      final store = InMemoryKeyboardDataStore();
      final first = ClipboardPanelController(store: store, clock: () => base);
      addTearDown(first.dispose);
      await first.ready;

      first.add('pinned');
      first.pin(first.entries.single);
      first.add('plain');
      first.isEnabled = false;
      await settleWrites();
      expect(await store.read(ClipboardPanelController.enabledStoreKey), [
        'false',
      ]);
      expect(storedTexts(await store.read(ClipboardPanelController.storeKey)), [
        'pinned',
      ]);
      first.dispose();

      final second = ClipboardPanelController(
        store: store,
        clock: () => base.add(const Duration(minutes: 10)),
      );
      addTearDown(second.dispose);
      await second.ready;

      expect(second.isEnabled, isFalse);
      expect(second.entries, isEmpty);
      second.isEnabled = true;
      expect([for (final e in second.entries) e.text], ['pinned']);
    });

    test('a saved off choice that loads late drops unpinned entries', () async {
      final store = _PendingReadStore(
        [
          encode('pinned stored', base, isPinned: true),
          encode('plain stored', base),
        ],
        enabledStored: ['false'],
      );
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );
      addTearDown(controller.dispose);

      controller.add('local plain');
      store.completeRead();
      await controller.ready;
      await settleWrites();

      expect(controller.isEnabled, isFalse);
      expect(controller.entries, isEmpty);
      expect(storedTexts(store.writes.isEmpty ? null : store.writes.last), [
        'pinned stored',
      ]);

      controller.isEnabled = true;
      expect([for (final e in controller.entries) e.text], ['pinned stored']);
    });

    test('a choice made while the saved one loads wins', () async {
      final store = _PendingReadStore(
        [encode('stored', base)],
        enabledStored: ['false'],
      );
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );
      addTearDown(controller.dispose);

      // On is the starting value, but pressing it while the saved off is
      // still loading must count as the user's choice.
      controller.isEnabled = true;
      store.completeRead();
      await controller.ready;
      await settleWrites();

      expect(controller.isEnabled, isTrue);
      expect([for (final e in controller.entries) e.text], ['stored']);
      expect(store.enabledWrites, [
        ['true'],
      ]);
    });

    test('a throwing store leaves keeping on and entries working', () async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);

      final controller = ClipboardPanelController(
        store: _ThrowingStore(),
        clock: () => base,
      );
      addTearDown(controller.dispose);

      await controller.ready; // Completes despite the errors.
      expect(controller.isEnabled, isTrue);
      expect(errors, isNotEmpty);

      controller.add('kept in memory');
      expect([for (final e in controller.entries) e.text], ['kept in memory']);
      await settleWrites(); // The failed save breaks nothing.
      expect(controller.entries.single.text, 'kept in memory');
    });

    test('pinAll, unpinAll and removeAll save and notify once', () async {
      final store = _PendingReadStore([]);
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );
      addTearDown(controller.dispose);
      store.completeRead();
      await controller.ready;

      controller.add('a');
      controller.add('b');
      controller.add('c');
      await settleWrites();
      final writesBefore = store.writes.length;
      var notifications = 0;
      controller.addListener(() => notifications++);

      final byText = {for (final e in controller.entries) e.text: e};
      controller.pinAll([byText['a']!, byText['b']!]);
      expect(notifications, 1);
      await settleWrites();
      expect(store.writes, hasLength(writesBefore + 1));
      expect([
        for (final e in controller.entries)
          if (e.isPinned) e.text,
      ], containsAll(['a', 'b']));

      controller.pinAll([byText['a']!]); // Already pinned: no word, no write.
      expect(notifications, 1);
      await settleWrites();
      expect(store.writes, hasLength(writesBefore + 1));

      controller.unpinAll(controller.entries.where((e) => e.isPinned).toList());
      expect(notifications, 2);
      expect(controller.entries.every((e) => !e.isPinned), isTrue);

      controller.removeAll([
        controller.entries.firstWhere((e) => e.text == 'c'),
        ClipboardEntry(text: 'gone', time: base),
      ]);
      expect(notifications, 3);
      expect([for (final e in controller.entries) e.text], ['b', 'a']);
    });

    test('unpinAll past the limit drops the oldest unpinned', () {
      final controller = ClipboardPanelController(
        maxEntries: 1,
        clock: () => base,
      );
      addTearDown(controller.dispose);

      controller.add('old');
      controller.pin(controller.entries.single);
      controller.add('new');
      controller.unpinAll(controller.entries.toList());

      expect([for (final e in controller.entries) e.text], ['new']);
    });

    test('disposing while loading drops the load', () async {
      final store = _PendingReadStore([encode('stored', base)]);
      final controller = ClipboardPanelController(
        store: store,
        clock: () => base,
      );

      controller.dispose();
      store.completeRead();
      await controller.ready;

      expect(controller.entries, isEmpty);
      expect(store.writes, isEmpty);
    });
  });
}

/// A store whose reads complete only when [completeRead] is called.
///
/// The controller reads the entries and the on/off choice under two
/// keys, so a read is held per key: [completeRead] answers the entries
/// read with [stored] and the choice read with [enabledStored].
class _PendingReadStore implements KeyboardDataStore {
  _PendingReadStore(this.stored, {this.enabledStored});

  final List<String> stored;

  /// What the read of the on/off choice answers, or null for no choice.
  final List<String>? enabledStored;

  /// Every write of the entries attempted, oldest first.
  final List<List<String>> writes = [];

  /// Every write of the on/off choice attempted, oldest first.
  final List<List<String>> enabledWrites = [];

  final Map<String, Completer<List<String>?>> _pendingReads = {};

  /// Completes every held read.
  void completeRead() {
    final pending = Map<String, Completer<List<String>?>>.of(_pendingReads);
    _pendingReads.clear();
    for (final entry in pending.entries) {
      entry.value.complete(
        entry.key == ClipboardPanelController.enabledStoreKey
            ? enabledStored == null
                  ? null
                  : List<String>.of(enabledStored!)
            : List<String>.of(stored),
      );
    }
  }

  @override
  Future<List<String>?> read(String key) {
    final completer = Completer<List<String>?>();
    _pendingReads[key] = completer;
    return completer.future;
  }

  @override
  Future<void> write(String key, List<String> values) async {
    if (key == ClipboardPanelController.enabledStoreKey) {
      enabledWrites.add(List<String>.of(values));
    } else {
      writes.add(List<String>.of(values));
    }
  }

  @override
  Future<void> delete(String key) async {}
}

/// A store that throws on every read and write.
class _ThrowingStore implements KeyboardDataStore {
  @override
  Future<List<String>?> read(String key) async {
    throw StateError('read boom');
  }

  @override
  Future<void> write(String key, List<String> values) async {
    throw StateError('write boom');
  }

  @override
  Future<void> delete(String key) async {
    throw StateError('delete boom');
  }
}
