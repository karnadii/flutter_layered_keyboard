import 'dart:io';

import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rectangles a key occupies: its first rectangle, plus its second
/// when it is stepped.
List<Rect> rectsOf(KleKey key) {
  final first = Rect.fromLTWH(key.x, key.y, key.width, key.height);
  if (!key.isStepped) return [first];
  final second = Rect.fromLTWH(
    key.x + (key.x2 ?? 0),
    key.y + (key.y2 ?? 0),
    key.width2 == null || key.width2 == 0 ? key.width : key.width2!,
    key.height2 == null || key.height2 == 0 ? key.height : key.height2!,
  );
  return [first, second];
}

void expectNoOverlaps(KleLayout kle) {
  final rects = <(String, Rect)>[
    for (final key in kle.keys)
      for (final rect in rectsOf(key)) (key.id, rect),
  ];
  for (var i = 0; i < rects.length; i++) {
    for (var j = i + 1; j < rects.length; j++) {
      final (idA, a) = rects[i];
      final (idB, b) = rects[j];
      if (idA == idB) continue;
      final width =
          (a.right < b.right ? a.right : b.right) -
          (a.left > b.left ? a.left : b.left);
      final height =
          (a.bottom < b.bottom ? a.bottom : b.bottom) -
          (a.top > b.top ? a.top : b.top);
      final area = (width > 0 ? width : 0) * (height > 0 ? height : 0);
      expect(
        area,
        lessThanOrEqualTo(1e-9),
        reason: '$idA $a and $idB $b overlap',
      );
    }
  }
}

void main() {
  final ansi = KleLayout.parse(
    File('test/fixtures/ansi_104.json').readAsStringSync(),
  );
  final iso = KleLayout.parse(
    File('test/fixtures/iso_105.json').readAsStringSync(),
  );

  test('the ANSI fixture imports all 104 keys without overlaps', () {
    expect(ansi.metadata.name, 'ANSI 104');
    expect(ansi.keys, hasLength(104));
    expectNoOverlaps(ansi);
    ansi.toLayout().validate();
    final keymapLayer = ansi.toLayer('base', layoutId: 'kle');
    expect(keymapLayer.bindings, hasLength(lessThanOrEqualTo(104)));
  });

  test('the ISO fixture imports all 105 keys without overlaps', () {
    expect(iso.metadata.name, 'ISO 105');
    expect(iso.keys, hasLength(105));
    expectNoOverlaps(iso);
    iso.toLayout().validate();
    final enters = iso.keys.where((key) => key.isStepped).toList();
    expect(enters, hasLength(1));
    expect(enters.single.primaryLabel, 'Enter');
  });

  group('documents round trip', () {
    for (final name in ['ansi_104', 'iso_105']) {
      final source = File('test/fixtures/$name.json').readAsStringSync();
      final document = KleDocument.parse(source);
      test('$name in the full form', () {
        final again = KleDocument.parse(document.toSource());
        expect(again.resolve(), document.resolve());
        expect(again.resolve().metadata, document.resolve().metadata);
      });
      test('$name in the raw form', () {
        final again = KleDocument.parse(document.toSource(raw: true));
        expect(again.resolve(), document.resolve());
      });
      test('$name exported twice is the same source', () {
        final once = document.toSource();
        expect(KleDocument.parse(once).toSource(), once);
      });
    }
  });
}
