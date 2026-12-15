import 'package:flutter/painting.dart' show Color;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show KeyLegendPosition;
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Fixture = ({String name, String source, KleDocument Function() build});

/// Sources whose resolved keys must survive every source form: the
/// authored document, a document rebuilt from the resolved keys, and a
/// resolved layout written back.
const List<String> roundTripSources = [
  // Properties that still move the interpreter's cursor.
  r'[["A"],[{"rx":0,"x":2},"B"]]',
  r'[[{"rx":5,"ry":3},"A"],[{"rx":5,"ry":3,"x":2},"B"]]',
  r'[[{"f2":5},"a\nb",{"f":3},"c\nd"]]',
  r'[[{"fa":[5,5,5]},"a\nb",{"f":3},"c\nd"]]',
  r'[[{"t":"#ff0000\n#00ff00"},"A\nB",{"a":1},"C\nD",'
      r'{"t":"#ff0000\n#00ff00"},"E\nF"]]',
  r'[[{"t":"#ff0000\n"},"A\nB"]]',
  r'[[{"t":"#ff0000"},"A",{"t":"\n#00ff00"},"B\nC"]]',
  // Rows and carried state.
  r'[["A","B"]]',
  r'[[{"g":true},"A",{"g":false},"B"]]',
  r'[[{"c":"#ff0000"},"A"],["B"]]',
  r'[[{"f":2,"f2":4,"fa":[1,2,3]},"A\nB\nC"]]',
  // Rotation origins, stepped keys and decals.
  r'[[{"r":15,"rx":2,"ry":1},"A","B"],[{"x":0.5},"C"],'
      r'[{"r":0,"rx":0,"ry":0,"y":2},"D"]]',
  r'[[{"r":10,"rx":1,"ry":1,"y":-0.5},"A"],[{"r":10,"rx":1,"ry":1},"B"],'
      r'[{"r":20,"rx":4,"ry":1},"C"]]',
  r'[[{"x":0.25,"w":1.25,"w2":1.5,"h":2,"h2":1,"x2":-0.25},"Enter"],["X"]]',
  r'[["A",{"d":true},"decal","B"],["C"]]',
  // Legends that look like markup.
  r'[["&lt;Fn&gt;"]]',
  r'[["&amp;lt;"]]',
  r'[["&amp;","a &lt; b"]]',
];

final List<Fixture> fixtures = [
  (
    name: 'widths, a color and an x offset',
    source: '[[{"w":1.5,"c":"#ff0000"},"A","B",{"x":0.5},"C"]]',
    build: () => KleDocument.rows([
      [
        Kle.props(w: 1.5, c: const Color(0xFFFF0000)),
        Kle.key('A'),
        Kle.key('B'),
        Kle.props(x: 0.5),
        Kle.key('C'),
      ],
    ]),
  ),
  (
    name: 'rotation about a pivot',
    source: '[[{"r":25,"rx":4,"ry":2},"A","B"],["C","D"]]',
    build: () => KleDocument.rows([
      [Kle.props(r: 25, rx: 4, ry: 2), Kle.key('A'), Kle.key('B')],
      [Kle.key('C'), Kle.key('D')],
    ]),
  ),
  (
    name: 'a stepped Enter',
    source:
        '[[{"w":2},"A",'
        '{"x":0.25,"w":1.25,"w2":1.5,"h":2,"h2":1,"x2":-0.25},"Enter"],'
        '["B"]]',
    build: () => KleDocument.rows([
      [
        Kle.props(w: 2),
        Kle.key('A'),
        Kle.key('Enter', x: 0.25, w: 1.25, w2: 1.5, h: 2, h2: 1, x2: -0.25),
      ],
      [Kle.key('B')],
    ]),
  ),
  (
    name: 'alignment 0 spreads twelve lines',
    source:
        '[[{"a":0},'
        '"0\\n1\\n2\\n3\\n4\\n5\\n6\\n7\\n8\\n9\\n10\\n11"]]',
    build: () => KleDocument.rows([
      [Kle.props(a: 0), Kle.key('0\n1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11')],
    ]),
  ),
  (
    name: 'legend colors and sizes',
    source:
        '[[{"t":"#ff0000\\n#00ff00","f":2,"f2":4,"fa":[1,2,3,4,5],"a":0},'
        '"A\\nB\\nC\\nD\\nE\\nF"]]',
    build: () => KleDocument.rows([
      [
        Kle.props(
          t: '#ff0000\n#00ff00',
          f: 2,
          f2: 4,
          fa: const [1, 2, 3, 4, 5],
          a: 0,
        ),
        Kle.key('A\nB\nC\nD\nE\nF'),
      ],
    ]),
  ),
  (
    name: 'homing, ghosts and decals',
    source: '[[{"n":true},"A",{"g":true},"B",{"g":false},"C",{"d":true},"X"]]',
    build: () => KleDocument.rows([
      [
        Kle.props(n: true),
        Kle.key('A'),
        Kle.props(g: true),
        Kle.key('B'),
        Kle.props(g: false),
        Kle.key('C'),
        Kle.props(d: true),
        Kle.key('X'),
      ],
    ]),
  ),
  (
    name: 'metadata',
    source:
        '[{"name":"T","author":"A","notes":"N","backcolor":"#eeeeee",'
        '"radii":"20px"},["A"]]',
    build: () => KleDocument.rows(
      [
        [Kle.key('A')],
      ],
      metadata: const KleMetadata(
        name: 'T',
        author: 'A',
        notes: 'N',
        backgroundColor: Color(0xFFEEEEEE),
        extras: {'radii': '20px'},
      ),
    ),
  ),
  (
    name: 'consecutive property bags',
    source: '[[{"w":2},{"w2":3},{"x":1},"A"]]',
    build: () => KleDocument.rows([
      [Kle.props(w: 2), Kle.props(w2: 3), Kle.props(x: 1), Kle.key('A')],
    ]),
  ),
  (
    name: 'cursor resets between rows',
    source: '[[{"rx":2,"ry":3},"A"],["B"],[{"rx":5},"C"]]',
    build: () => KleDocument.rows([
      [Kle.props(rx: 2, ry: 3), Kle.key('A')],
      [Kle.key('B')],
      [Kle.props(rx: 5), Kle.key('C')],
    ]),
  ),
];

void main() {
  group('the builder and the parser agree', () {
    for (final fixture in fixtures) {
      test(fixture.name, () {
        final parsed = KleDocument.parse(fixture.source).resolve();
        final built = fixture.build().resolve();
        expect(built, parsed);
        expect(KleLayout.parse(fixture.source), parsed);
      });
    }
  });

  group('export round trips', () {
    for (final fixture in fixtures) {
      test(fixture.name, () {
        final document = KleDocument.parse(fixture.source);
        expect(
          KleDocument.parse(document.toSource()).resolve(),
          document.resolve(),
        );
        expect(
          KleDocument.parse(document.toSource(raw: true)).resolve(),
          document.resolve(),
        );
        final built = fixture.build();
        expect(KleDocument.parse(built.toSource()).resolve(), built.resolve());
      });
    }
  });

  group('every source form keeps the resolved keys', () {
    test('document, fromLayout and layout sources resolve alike', () {
      for (final source in roundTripSources) {
        final document = KleDocument.parse(source);
        final resolved = document.resolve();
        expectSameResolvedKeys(
          resolved,
          KleDocument.parse(document.toSource()).resolve(),
          form: 'document.toSource() of $source',
        );
        expectSameResolvedKeys(
          resolved,
          KleDocument.fromLayout(resolved).resolve(),
          form: 'KleDocument.fromLayout of $source',
          // Legend text colors have no source form from a resolved layout,
          // as KleLayout.toSource documents.
          compareLabelColors: false,
        );
        final layout = KleLayout.parse(source);
        expectSameResolvedKeys(
          layout,
          KleLayout.parse(layout.toSource()),
          form: 'KleLayout.toSource() of $source',
          compareLabelColors: false,
        );
      }
    });
  });

  group('minimal export', () {
    test('a property is written only where it changes', () {
      final document = KleDocument.rows([
        [Kle.props(c: const Color(0xFFFF0000)), Kle.key('A'), Kle.key('B')],
      ]);
      final source = document.toSource();
      expect('c'.allMatches(source), hasLength(1));
      expect(source, contains('"A","B"'));
    });

    test('a bag that changes nothing is dropped', () {
      final document = KleDocument.rows([
        [Kle.props(w: 1, x: 0), Kle.key('A')],
      ]);
      expect(document.toSource(), '[["A"]]');
    });

    test('a later w rewrites the second rectangle', () {
      final document = KleDocument.rows([
        [Kle.props(w2: 3), Kle.props(w: 2), Kle.key('A')],
      ]);
      final resolved = document.resolve().keys.single;
      expect((resolved.width, resolved.width2), (2.0, null));
      final reparsed = KleDocument.parse(document.toSource()).resolve();
      expect(reparsed, document.resolve());
    });

    test('exporting twice gives the same source', () {
      final document = KleDocument.parse(
        '[[{"w":1.5,"c":"#ff0000"},"A","B",{"x":0.5},"C"]]',
      );
      final once = document.toSource();
      expect(KleDocument.parse(once).toSource(), once);
    });
  });

  group('builder errors carry the row and the key', () {
    void expectSameError(KleDocument Function() build, String source) {
      final parsed = _errorOf(() => KleDocument.parse(source));
      final built = _errorOf(build().resolve);
      expect((built.row, built.key), (parsed.row, parsed.key));
      expect(built.row, isNonNegative);
      expect(built.key, isNotNull);
    }

    test('rotation outside a row\'s first bag', () {
      expectSameError(
        () => KleDocument.rows([
          [Kle.key('A'), Kle.props(r: 5)],
        ]),
        '[["A",{"r":5}]]',
      );
    });

    test('a non-positive width', () {
      expectSameError(
        () => KleDocument.rows([
          [Kle.key('A', w: -1)],
        ]),
        '[[{"w":-1},"A"]]',
      );
    });

    test('an alignment outside 0 to 7', () {
      expectSameError(
        () => KleDocument.rows([
          [Kle.key('A', a: 9)],
        ]),
        '[[{"a":9},"A"]]',
      );
    });

    test('a non-finite number', () {
      final error = _errorOf(
        () => KleDocument.rows([
          [Kle.key('A', x: double.nan)],
        ]).resolve(),
      );
      expect((error.row, error.key), (0, 0));
      expect(error.reason, contains('"x"'));
    });
  });

  group('items', () {
    test('the document keeps decals, markup and property bags', () {
      final document = KleDocument.parse('[[{"d":true,"w":2},"<b>X</b>","A"]]');
      expect(document.rows.single, hasLength(3));
      final bag = document.rows.single[0] as KleProps;
      final decal = document.rows.single[1] as KleKeyItem;
      expect(decal.legendString, '<b>X</b>');
      expect(bag.properties.d, isTrue);
      expect(bag.properties.w, 2);
      // Resolving drops the decal, as KLE's key list does.
      final key = document.resolve().keys.single;
      expect(key.primaryLabel, 'A');
      expect(key.x, 2);
    });

    test('a metadata-only document exports and resolves', () {
      final document = KleDocument.parse('[{"name":"T","radii":"20px"}]');
      expect(document.rows, isEmpty);
      expect(document.resolve().keys, isEmpty);
      expect(KleDocument.parse(document.toSource()), document);
      expect(KleDocument.parse(document.toSource(raw: true)), document);
    });

    test('a key takes a legend string or a map, not both', () {
      expect(
        () => Kle.key('A', legends: {KeyLegendPosition.topLeft: 'A'}),
        throwsArgumentError,
      );
      expect(
        () => KleKeyItem('A', legends: {KeyLegendPosition.topLeft: 'A'}),
        throwsArgumentError,
      );
    });

    test('a legends map resolves to the slots it names', () {
      final key = KleDocument.rows([
        [
          Kle.key(
            null,
            legends: {
              KeyLegendPosition.topLeft: '!',
              KeyLegendPosition.bottomLeft: '1',
              KeyLegendPosition.frontCenter: 'front',
            },
          ),
        ],
      ]).resolve().keys.single;
      expect(key.labels[0], '!');
      expect(key.labels[6], '1');
      expect(key.labels[10], 'front');
      expect(key.labels.where((label) => label != null), hasLength(3));
    });

    test('a map is exported through the alignment in effect', () {
      final document = KleDocument.rows([
        [
          Kle.props(a: 0),
          Kle.key(
            null,
            legends: {
              KeyLegendPosition.topLeft: '!',
              KeyLegendPosition.bottomLeft: '1',
            },
          ),
        ],
      ]);
      final source = document.toSource();
      expect(source, contains('"!\\n1"'));
      expect(KleDocument.parse(source).resolve(), document.resolve());
    });

    test('a map the alignment cannot write is an export error', () {
      final document = KleDocument.rows([
        [
          Kle.key(null, legends: {KeyLegendPosition.frontLeft: 'front'}),
        ],
      ]);
      final error = _errorOf(document.toSource);
      expect(error.row, 0);
      expect(error.key, 0);
      expect(error.reason, contains('frontLeft'));
    });

    test('an explicit id becomes the slot id', () {
      final keys = KleDocument.rows([
        [Kle.key('A', id: 'q'), Kle.key('B')],
      ]).resolve().keys;
      expect(keys.map((key) => key.id), ['q', 'kle:1']);
    });

    test('ids are sequential without one and move when a key is inserted', () {
      final before = KleDocument.rows([
        [Kle.key('A'), Kle.key('B')],
      ]).resolve().keys.map((key) => key.id).toList();
      final after = KleDocument.rows([
        [Kle.key('A'), Kle.key('X'), Kle.key('B')],
      ]).resolve().keys.map((key) => key.id).toList();
      expect(before, ['kle:0', 'kle:1']);
      expect(after, ['kle:0', 'kle:1', 'kle:2']);
    });
  });

  group('a resolved layout exports at absolute positions', () {
    test('KleLayout.toSource round trips geometry and legends', () {
      final layout = KleLayout.parse(
        '[[{"w":2},"A",{"x":0.25,"w":1.5,"h":2,"w2":2,"x2":0.5},"Enter"],'
        '["B"],'
        '[{"r":25,"rx":4,"ry":2},"C"]]',
      );
      final again = KleLayout.parse(layout.toSource());
      expect(again.keys.length, layout.keys.length);
      for (var i = 0; i < layout.keys.length; i++) {
        final a = layout.keys[i];
        final b = again.keys[i];
        expect((b.id, b.x, b.y), (a.id, a.x, a.y));
        expect((b.width, b.height), (a.width, a.height));
        expect(
          (b.rotation, b.rotationX, b.rotationY),
          (a.rotation, a.rotationX, a.rotationY),
        );
        expect(b.labels, a.labels);
        expect(b.isStepped, a.isStepped);
      }
    });

    test('the raw form is accepted too', () {
      final layout = KleLayout.parse('[["A","B"],["C"]]');
      expect(
        KleLayout.parse(layout.toSource(raw: true)).keys.map((key) => key.x),
        [0, 1, 0],
      );
    });
  });
}

KleFormatException _errorOf(void Function() action) {
  try {
    action();
  } on KleFormatException catch (error) {
    return error;
  }
  fail('expected a KleFormatException');
}

/// Compares the resolved fields a source form must keep: position, sizes,
/// rotation, legends, colors, ghost, homing and legend font sizes.
void expectSameResolvedKeys(
  KleLayout expected,
  KleLayout actual, {
  required String form,
  bool compareLabelColors = true,
}) {
  expect(actual.keys, hasLength(expected.keys.length), reason: form);
  for (var i = 0; i < expected.keys.length; i++) {
    final a = expected.keys[i];
    final b = actual.keys[i];
    final reason = '$form, key $i (${a.id})';
    expect(b.id, a.id, reason: '$reason: id');
    expect((b.x, b.y), (a.x, a.y), reason: '$reason: position');
    expect((b.width, b.height), (a.width, a.height), reason: '$reason: size');
    expect(
      (b.x2 ?? 0, b.y2 ?? 0, b.width2 ?? b.width, b.height2 ?? b.height),
      (a.x2 ?? 0, a.y2 ?? 0, a.width2 ?? a.width, a.height2 ?? a.height),
      reason: '$reason: second rectangle',
    );
    expect(
      (b.rotation, b.rotationX, b.rotationY),
      (a.rotation, a.rotationX, a.rotationY),
      reason: '$reason: rotation',
    );
    expect(b.labels, a.labels, reason: '$reason: legends');
    expect(b.labelSizes, a.labelSizes, reason: '$reason: label sizes');
    if (compareLabelColors) {
      expect(b.labelColors, a.labelColors, reason: '$reason: label colors');
    }
    expect(b.color, a.color, reason: '$reason: color');
    expect(b.isGhost, a.isGhost, reason: '$reason: ghost');
    expect(b.isHoming, a.isHoming, reason: '$reason: homing');
  }
}
