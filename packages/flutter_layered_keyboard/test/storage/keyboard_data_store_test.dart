import 'dart:async';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/panel_kit.dart';
import 'package:flutter_test/flutter_test.dart';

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

  group('StoredListSync', () {
    test(
      'makes an unmodifiable copy of the merged list returned by start',
      () async {
        final writeGate = Completer<void>();
        final writes = <List<String>>[];
        final store = _RecordingStore(
          onWrite: (values) async {
            writes.add(values);
            await writeGate.future;
          },
        );
        final sync = StoredListSync(store: store, key: 'k');
        addTearDown(sync.dispose);

        final merged = ['a', 'b'];
        sync.start((_, _) => merged);
        await sync.ready;

        merged.add('c');
        writeGate.complete();
        await pumpEventQueue();

        expect(writes, hasLength(1));
        expect(writes.single, ['a', 'b']);
        expect(() => writes.single.add('d'), throwsUnsupportedError);
      },
    );
  });
}

class _RecordingStore implements KeyboardDataStore {
  _RecordingStore({required this.onWrite});

  final Future<void> Function(List<String> values) onWrite;

  @override
  Future<List<String>?> read(String key) async => null;

  @override
  Future<void> write(String key, List<String> values) => onWrite(values);

  @override
  Future<void> delete(String key) async {}
}
