import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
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
}
