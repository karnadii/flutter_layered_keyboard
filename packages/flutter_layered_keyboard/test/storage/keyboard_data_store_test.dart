import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// The characters of [controller]'s recents, most recent first.
List<String> charsOf(EmojiPanelController controller) => [
  for (final entry in controller.recentEmojis) entry.char,
];

const grin = EmojiEntry('😀', 'Grinning face');
const fire = EmojiEntry('🔥', 'Fire');
const rocket = EmojiEntry('🚀', 'Rocket');
const dog = EmojiEntry('🐶', 'Dog face');

void main() {
  group('InMemoryKeyboardDataStore', () {
    test('reads back what was written and forgets deletions', () async {
      final store = InMemoryKeyboardDataStore();
      expect(await store.read('emoji.recents'), isNull);

      await store.write('emoji.recents', ['😀', '🔥']);
      expect(await store.read('emoji.recents'), ['😀', '🔥']);

      await store.delete('emoji.recents');
      expect(await store.read('emoji.recents'), isNull);
    });

    test('copies lists in and out', () async {
      final store = InMemoryKeyboardDataStore();
      final written = ['😀'];
      await store.write('key', written);
      written.add('🔥');
      expect(await store.read('key'), ['😀']);

      final read = await store.read('key');
      read!.add('🚀');
      expect(await store.read('key'), ['😀']);
    });
  });

  group('EmojiPanelController with a store', () {
    test('saves and loads recents as characters', () async {
      final store = _FakeDataStore();

      final first = EmojiPanelController(store: store);
      addTearDown(first.dispose);
      await first.ready; // Nothing stored yet.
      expect(first.recentEmojis, isEmpty);
      expect(store.readCount, 1);

      first.record(fire);
      first.record(grin);
      await pumpEventQueue();

      expect(store.writes, [
        ['🔥'],
        ['😀', '🔥'],
      ]);
      expect(store.values[EmojiPanelController.storeKey], ['😀', '🔥']);

      final second = EmojiPanelController(store: store);
      addTearDown(second.dispose);
      await second.ready;
      expect(charsOf(second), ['😀', '🔥']);
      expect(second.recentEmojis.first.name, 'Grinning face');
      // Loading alone writes nothing back.
      expect(store.writes, hasLength(2));
    });

    test('ready is already complete without a store', () async {
      final controller = EmojiPanelController(initialRecents: const [grin]);
      addTearDown(controller.dispose);

      await controller.ready;
      expect(charsOf(controller), ['😀']);
    });

    test('loading merges behind initial recents and reports them', () async {
      final store = _FakeDataStore({
        EmojiPanelController.storeKey: ['🔥'],
      });
      final changes = <List<String>>[];
      final controller = EmojiPanelController(
        initialRecents: const [grin],
        onRecentsChanged: (entries) =>
            changes.add([for (final entry in entries) entry.char]),
        store: store,
      );
      addTearDown(controller.dispose);

      await controller.ready;
      expect(charsOf(controller), ['😀', '🔥']);
      expect(changes, [
        ['😀', '🔥'],
      ]);
      expect(store.writes, isEmpty);
    });

    test('recording while loading stays first, then one write', () async {
      final store = _FakeDataStore()..holdRead = true;
      final controller = EmojiPanelController(store: store);
      addTearDown(controller.dispose);

      controller.record(rocket);
      controller.record(grin);
      expect(charsOf(controller), ['😀', '🚀']);
      expect(store.writes, isEmpty);

      store.completeRead('emoji.recents', ['😀', '🔥', '🚀', '🐶']);
      await controller.ready;
      await pumpEventQueue();

      expect(charsOf(controller), ['😀', '🚀', '🔥', '🐶']);
      expect(store.writes, [
        ['😀', '🚀', '🔥', '🐶'],
      ]);
      expect(store.readCount, 1);
    });

    test('recording while loading respects maxRecents', () async {
      final store = _FakeDataStore()..holdRead = true;
      final controller = EmojiPanelController(maxRecents: 2, store: store);
      addTearDown(controller.dispose);

      controller.record(rocket);
      store.completeRead('emoji.recents', ['😀', '🔥']);
      await controller.ready;
      await pumpEventQueue();

      expect(charsOf(controller), ['🚀', '😀']);
      expect(store.writes, [
        ['🚀', '😀'],
      ]);
    });

    test('clearing while loading keeps the loaded recents out', () async {
      final store = _FakeDataStore()..holdRead = true;
      final controller = EmojiPanelController(
        initialRecents: const [grin],
        store: store,
      );
      addTearDown(controller.dispose);

      controller.clearRecents();
      controller.record(rocket);
      store.completeRead('emoji.recents', ['🔥', '😀']);
      await controller.ready;
      await pumpEventQueue();

      expect(charsOf(controller), ['🚀']);
      expect(store.writes, [
        ['🚀'],
      ]);
    });

    test(
      'quick changes write once at a time, the last state winning',
      () async {
        final store = _FakeDataStore()..holdWrites = true;
        final controller = EmojiPanelController(store: store);
        addTearDown(controller.dispose);
        await controller.ready;

        controller.record(grin);
        controller.record(fire);
        controller.record(rocket);
        // The first write is still running; the rest have not started.
        expect(store.writes, [
          ['😀'],
        ]);

        store.completeWrites();
        await pumpEventQueue();
        // Intermediate states were skipped; the latest state is written next.
        expect(store.writes, [
          ['😀'],
          ['🚀', '🔥', '😀'],
        ]);

        store.completeWrites();
        await pumpEventQueue();
        expect(store.values[EmojiPanelController.storeKey], ['🚀', '🔥', '😀']);
        expect(store.writes, hasLength(2));
      },
    );

    test('a throwing store is reported once and never breaks it', () async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);

      final readBoom = StateError('read boom');
      final store = _FakeDataStore()..readError = readBoom;
      final controller = EmojiPanelController(store: store);
      addTearDown(controller.dispose);

      await controller.ready; // Completes despite the error.
      await pumpEventQueue();
      expect(errors, hasLength(1));
      expect(errors.single.exception, readBoom);
      expect(controller.recentEmojis, isEmpty);

      final writeBoom = StateError('write boom');
      store.writeError = writeBoom;
      controller.record(grin);
      controller.record(fire);
      await pumpEventQueue();

      expect(charsOf(controller), ['🔥', '😀']);
      expect(store.writes, hasLength(2)); // Both writes were attempted.
      expect(errors, hasLength(1)); // ...but only the first failure reported.
    });

    test('disposing while loading drops the load and pending save', () async {
      final store = _FakeDataStore()..holdRead = true;
      final controller = EmojiPanelController(store: store);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.record(grin);
      expect(notifications, 1);

      controller.dispose();
      store.completeRead('emoji.recents', ['🔥']);
      await controller.ready;
      await pumpEventQueue();

      expect(notifications, 1);
      expect(store.writes, isEmpty);
      expect(charsOf(controller), ['😀']);

      controller.record(fire);
      await pumpEventQueue();
      expect(notifications, 1);
      expect(store.writes, isEmpty);
      expect(charsOf(controller), ['😀']);
    });

    test('a write running at dispose finishes, nothing follows it', () async {
      final store = _FakeDataStore()..holdWrites = true;
      final controller = EmojiPanelController(store: store);
      addTearDown(controller.dispose);
      await controller.ready;

      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.record(grin); // Starts the held write.
      controller.record(fire); // Queued behind it.
      expect(store.writes, [
        ['😀'],
      ]);
      final beforeDispose = notifications;

      controller.dispose();
      store.completeWrites();
      await pumpEventQueue();

      expect(store.writes, [
        ['😀'],
      ]);
      expect(notifications, beforeDispose);
    });

    test('unknown characters in the data are dropped', () async {
      final store = _FakeDataStore({
        EmojiPanelController.storeKey: [
          '😀',
          '',
          'not an emoji',
          ':-)',
          'custom-thing',
          '🔥',
          '😀',
        ],
      });
      final controller = EmojiPanelController(store: store);
      addTearDown(controller.dispose);

      await controller.ready;

      expect(charsOf(controller), ['😀', ':-)', '🔥']);
      expect(controller.recentEmojis[1].name, 'Smile');
      expect(store.writes, isEmpty);
    });

    test('clearing saves the empty list', () async {
      final store = _FakeDataStore({
        EmojiPanelController.storeKey: ['😀'],
      });
      final controller = EmojiPanelController(store: store);
      addTearDown(controller.dispose);
      await controller.ready;

      controller.clearRecents();
      await pumpEventQueue();

      expect(controller.recentEmojis, isEmpty);
      expect(store.writes, [<String>[]]);
      expect(store.values[EmojiPanelController.storeKey], isEmpty);
    });
  });
}

/// A store whose reads and writes complete only on command.
class _FakeDataStore implements KeyboardDataStore {
  _FakeDataStore([Map<String, List<String>>? initial])
    : values = {
        for (final entry in (initial ?? const {}).entries)
          entry.key: List<String>.of(entry.value),
      };

  /// What a finished write left, by key.
  final Map<String, List<String>> values;

  /// Every write attempted, oldest first.
  final List<List<String>> writes = [];

  /// How often [read] was called.
  int readCount = 0;

  /// Holds the next read until [completeRead].
  bool holdRead = false;

  /// Holds writes until [completeWrites].
  bool holdWrites = false;

  /// When set, reads fail with this.
  Object? readError;

  /// When set, writes fail with this.
  Object? writeError;

  Completer<List<String>?>? _pendingRead;
  final List<Completer<void>> _pendingWrites = [];

  /// Completes the held read with what [values] holds for [key].
  void completeRead(String key, [List<String>? stored]) {
    final value = stored ?? values[key];
    _pendingRead?.complete(value == null ? null : List<String>.of(value));
    _pendingRead = null;
  }

  /// Completes every held write.
  void completeWrites() {
    final pending = List<Completer<void>>.of(_pendingWrites);
    _pendingWrites.clear();
    for (final completer in pending) {
      completer.complete();
    }
  }

  @override
  Future<List<String>?> read(String key) {
    readCount++;
    final error = readError;
    if (error != null) return Future<List<String>?>.error(error);
    if (holdRead) {
      _pendingRead = Completer<List<String>?>();
      return _pendingRead!.future;
    }
    final value = values[key];
    return Future<List<String>?>.value(
      value == null ? null : List<String>.of(value),
    );
  }

  @override
  Future<void> write(String key, List<String> newValues) {
    writes.add(List<String>.of(newValues));
    final error = writeError;
    if (error != null) return Future<void>.error(error);
    values[key] = List<String>.of(newValues);
    if (holdWrites) {
      final completer = Completer<void>();
      _pendingWrites.add(completer);
      return completer.future;
    }
    return Future<void>.value();
  }

  @override
  Future<void> delete(String key) {
    values.remove(key);
    return Future<void>.value();
  }
}
