import 'package:flutter/painting.dart' show Color;
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

String captureKle(String source) {
  try {
    KleLayout.parse(source);
  } on KleFormatException catch (error) {
    return error.reason;
  }
  fail('expected a KleFormatException for $source');
}

void main() {
  group('typed hexadecimal syntax errors', () {
    for (final source in [
      r'[["\u+041"]]',
      r'[["\u-001"]]',
      r'[["\x+1"]]',
      r'[["\x-1"]]',
    ]) {
      test('signed hexadecimal escape: $source', () {
        expect(
          () => KleLayout.parse(source),
          throwsA(
            isA<KleFormatException>()
                .having((error) => error.row, 'row', -1)
                .having((error) => error.key, 'key', isNull)
                .having(
                  (error) => error.reason,
                  'reason',
                  contains('offset 5'),
                ),
          ),
        );
      });
    }

    test('a hexadecimal integer exceeding the native int range is typed', () {
      const source = '[[{x:0x10000000000000000},"A"]]';
      expect(
        () => KleLayout.parse(source),
        throwsA(
          isA<KleFormatException>()
              .having((error) => error.row, 'row', -1)
              .having((error) => error.key, 'key', isNull)
              .having(
                (error) => error.reason,
                'reason',
                contains('offset ${source.indexOf("}")}'),
              ),
        ),
      );
    });

    test('ordinary JSON5 hex positions and exact escapes remain accepted', () {
      final layout = KleLayout.parse(r'[[{x:0x2},"\u0041","\x41"]]');
      expect(layout.keys.map((key) => key.primaryLabel), ['A', 'A']);
      expect(layout.keys.map((key) => key.x), [2.0, 3.0]);
    });
  });

  group('the three spec fixtures', () {
    test('widths and a relative x offset', () {
      final kle = KleLayout.parse(
        '[[{"w":1.5,"c":"#ff0000"},"A","B",{"x":0.5},"C"]]',
      );
      expect(kle.keys, hasLength(3));
      expect(kle.keys.map((key) => key.id), ['kle:0', 'kle:1', 'kle:2']);
      expect(
        [for (final key in kle.keys) (key.x, key.y, key.width, key.height)],
        [(0.0, 0.0, 1.5, 1.0), (1.5, 0.0, 1.0, 1.0), (3.0, 0.0, 1.0, 1.0)],
      );
      // c carries over to the keys after the one that set it.
      expect(kle.keys[0].color, const Color(0xFFFF0000));
      expect(kle.keys[1].color, const Color(0xFFFF0000));
      expect(kle.keys[2].color, const Color(0xFFFF0000));
      expect(kle.metadata.name, isNull);
      expect(kle.metadata.backgroundColor, isNull);
      expect(kle.metadata.extras, isEmpty);
    });

    test('rotation origin puts the cluster where KLE puts it', () {
      final kle = KleLayout.parse(
        '[[{"r":25,"rx":4,"ry":2},"A","B"],["C","D"]]',
      );
      expect(
        [for (final key in kle.keys) (key.x, key.y)],
        [(4.0, 2.0), (5.0, 2.0), (4.0, 3.0), (5.0, 3.0)],
      );
      for (final key in kle.keys) {
        expect(key.rotation, 25);
        expect(key.rotationX, 4);
        expect(key.rotationY, 2);
      }
    });

    test('a stepped Enter and the cursor after it', () {
      final kle = KleLayout.parse(
        '[[{"w":2},"A",'
        '{"x":0.25,"w":1.25,"w2":1.5,"h":2,"h2":1,"x2":-0.25},"Enter"],'
        '["B"]]',
      );
      final enter = kle.keys[1];
      expect(enter.primaryLabel, 'Enter');
      expect(
        (enter.x, enter.y, enter.width, enter.height),
        (2.25, 0.0, 1.25, 2.0),
      );
      expect(enter.x2, -0.25);
      expect(enter.y2, isNull);
      expect(enter.width2, 1.5);
      expect(enter.height2, 1.0);
      expect(enter.isStepped, isTrue);
      // The cursor advanced by the primary width only: 2.25 + 1.25.
      expect(kle.keys[0].x + kle.keys[0].width, 2.0);
      expect((kle.keys[2].x, kle.keys[2].y), (0.0, 1.0));
    });
  });

  group('cursor semantics', () {
    test('per-key values reset; carried values do not', () {
      final kle = KleLayout.parse(
        '[[{"w":2,"h":3,"n":true,"c":"#00ff00"},"A","B"]]',
      );
      final a = kle.keys[0];
      final b = kle.keys[1];
      expect((a.width, a.height), (2.0, 3.0));
      expect(a.isHoming, isTrue);
      expect((b.width, b.height), (1.0, 1.0));
      expect(b.isHoming, isFalse);
      expect(b.color, const Color(0xFF00FF00));
      expect(b.x, 2.0);
    });

    test('a property bag applies in the fixed order, not file order', () {
      // w2 is written before w, but w applies first and w2 overrides.
      final kle = KleLayout.parse('[[{"w2":2,"w":1.5},"A"]]');
      expect(kle.keys.single.width, 1.5);
      expect(kle.keys.single.width2, 2.0);
      // rx resets the cursor before x in the same bag adds.
      final shifted = KleLayout.parse('[[{"x":9,"rx":1,"ry":1,"x":null},"A"]]');
      expect(shifted.keys.single.x, 1.0);
    });

    test('falsy values do not apply, except r, rx, ry, a and g', () {
      final kle = KleLayout.parse(
        '[[{"w":0,"h":0,"x":0,"c":"","w2":0},"A",'
        '{"g":true},"B",{"g":false},"C"]]',
      );
      final a = kle.keys[0];
      expect((a.width, a.height), (1.0, 1.0));
      expect(a.x, 0.0);
      expect(a.color, isNull);
      expect(a.width2, isNull);
      expect(kle.keys[1].isGhost, isTrue);
      expect(kle.keys[2].isGhost, isFalse);
    });

    test('w2 of zero follows w, so the key is not stepped', () {
      final kle = KleLayout.parse('[[{"w":2,"w2":0},"A"]]');
      expect(kle.keys.single.isStepped, isFalse);
    });

    test('a later w overrides an earlier w2, as in KLE', () {
      final kle = KleLayout.parse('[[{"w2":3},{"w":2},"A"]]');
      expect(kle.keys.single.width, 2.0);
      expect(kle.keys.single.width2, isNull);
      expect(kle.keys.single.isStepped, isFalse);
    });

    test('the end of a row returns x to rx and drops a row', () {
      final kle = KleLayout.parse('[[{"rx":2,"ry":3},"A","B"],["C"]]');
      expect((kle.keys[2].x, kle.keys[2].y), (2.0, 4.0));
    });

    test('rx alone in a first bag resets to (rx, the last ry)', () {
      final kle = KleLayout.parse(
        '[[{"rx":2,"ry":3},"A"],["B"],[{"rx":5},"C"]]',
      );
      expect((kle.keys[2].x, kle.keys[2].y), (5.0, 3.0));
    });

    test('decal keys walk the cursor but are dropped', () {
      final kle = KleLayout.parse('[[{"d":true},"X","A"]]');
      expect(kle.keys, hasLength(1));
      expect(kle.keys.single.id, 'kle:0');
      expect(kle.keys.single.x, 1.0);
      expect(kle.keys.single.primaryLabel, 'A');
    });

    test('l alone does not step a key; a differing second rect does', () {
      final kle = KleLayout.parse('[[{"l":true,"w":2},"A",{"x2":0.5},"B"]]');
      expect(kle.keys[0].isStepped, isFalse);
      expect(kle.keys[1].isStepped, isTrue);
    });
  });

  group('labels', () {
    test('a single line with the default alignment lands in slot 0', () {
      final key = KleLayout.parse('[["A"]]').keys.single;
      expect(key.labels, hasLength(12));
      expect(key.labels[0], 'A');
      expect(key.labels[4], isNull);
      expect(key.primaryLabel, 'A');
    });

    test('a centred alignment puts a single line in slot 4', () {
      final key = KleLayout.parse('[[{"a":7},"A"]]').keys.single;
      expect(key.labels[4], 'A');
      expect(key.primaryLabel, 'A');
    });

    test('alignment 0 spreads twelve lines over all twelve slots', () {
      final key = KleLayout.parse(
        '[[{"a":0},"0\\n1\\n2\\n3\\n4\\n5\\n6\\n7\\n8\\n9\\n10\\n11"]]',
      ).keys.single;
      expect(key.labels, [
        '0',
        '8',
        '2',
        '6',
        '9',
        '7',
        '1',
        '10',
        '3',
        '4',
        '11',
        '5',
      ]);
      // Slot 4 wins over slot 0 for the primary label.
      expect(key.primaryLabel, '9');
    });

    test('a two-line digit key follows the table', () {
      final key = KleLayout.parse('[["!\\n1"]]').keys.single;
      expect(key.labels[0], '!');
      expect(key.labels[6], '1');
      expect(key.primaryLabel, '!');
    });

    test('empty lines keep their place in the table', () {
      final key = KleLayout.parse('[[{"a":0},"Q\\n\\n1"]]').keys.single;
      expect(key.labels[0], 'Q');
      expect(key.labels[2], '1');
    });

    test('a line the table marks -1 is dropped', () {
      final key = KleLayout.parse('[[{"a":3},"A\\nB"]]').keys.single;
      expect(key.labels[4], 'A');
      expect(key.labels.contains('B'), isFalse);
    });

    test('HTML is stripped and entities decoded, tags first', () {
      final key = KleLayout.parse(
        '[["<b>A</b> &amp; &lt;x&gt; &#65; &#x42;"]]',
      ).keys.single;
      expect(key.labels[0], 'A & <x> A B');
      final broken = KleLayout.parse(
        '[["<span style=\\"font-size:5px\\">hi</span><br>there"]]',
      ).keys.single;
      expect(broken.labels[0], 'hi there');
    });

    test('an empty label is a key with no legends', () {
      final key = KleLayout.parse('[[{"w":6},""]]').keys.single;
      expect(key.labels.every((label) => label == null), isTrue);
      expect(key.primaryLabel, isNull);
    });

    test('an empty t line keeps the default and empty entries use it', () {
      final kept = KleLayout.parse(r'[[{"t":"#ff0000\n"},"A\nB"]]').keys.single;
      expect(kept.labelColors[0], const Color(0xFFFF0000));
      expect(kept.labelColors[6], const Color(0xFFFF0000));

      final after = KleLayout.parse(
        r'[[{"t":"#00ff00"},"A",{"t":"\n#0000ff"},"B\nC"]]',
      ).keys;
      expect(after[1].labelColors[0], const Color(0xFF00FF00));
      expect(after[1].labelColors[6], const Color(0xFF0000FF));
    });
  });

  group('metadata and lenient input', () {
    test('metadata fields and extras', () {
      final kle = KleLayout.parse(
        '[{"name":"T","author":"A","notes":"N","backcolor":"#eeeeee",'
        '"radii":"20px","width":5},["A"]]',
      );
      expect(kle.metadata.name, 'T');
      expect(kle.metadata.author, 'A');
      expect(kle.metadata.notes, 'N');
      expect(kle.metadata.backgroundColor, const Color(0xFFEEEEEE));
      expect(kle.metadata.extras, {'radii': '20px', 'width': 5});
    });

    test('unquoted keys, bracketless raw form, trailing commas', () {
      final kle = KleLayout.parse(
        '{name:"T",backgroundColor:"#abc"},\n'
        '[{w:1.5,c:"#ff0000"},"A",{x:0.5},"B",],',
      );
      expect(kle.metadata.name, 'T');
      expect(kle.metadata.backgroundColor, const Color(0xFFAABBCC));
      expect(kle.keys.map((key) => (key.x, key.width)), [
        (0.0, 1.5),
        (2.0, 1.0),
      ]);
    });

    test('single-quoted strings and comments', () {
      final kle = KleLayout.parse("[[// a row\n'\\'' , 'B']]");
      expect(kle.keys.map((key) => key.primaryLabel), ["'", 'B']);
    });

    test('an empty array parses to no keys', () {
      final kle = KleLayout.parse('[]');
      expect(kle.keys, isEmpty);
      expect(kle.metadata.name, isNull);
    });
  });

  group('raw data without outer brackets', () {
    test('a metadata-free single row is one row', () {
      final kle = KleLayout.parse('["A","B"]');
      expect(kle.keys.map((key) => key.primaryLabel), ['A', 'B']);
      expect(
        [for (final key in kle.keys) (key.x, key.y)],
        [(0.0, 0.0), (1.0, 0.0)],
      );
      expect(kle.metadata.name, isNull);
    });

    test('a metadata-free multi-row raw form is several rows', () {
      final kle = KleLayout.parse('["Esc","F1"],["~","1"]');
      expect(kle.keys.map((key) => key.primaryLabel), ['Esc', 'F1', '~', '1']);
      expect(
        [for (final key in kle.keys) (key.x, key.y)],
        [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)],
      );
    });

    test('a row whose first element is a property bag', () {
      final single = KleLayout.parse('[{"w":1.5},"A","B"]');
      expect(single.keys.map((key) => key.primaryLabel), ['A', 'B']);
      expect(
        [for (final key in single.keys) (key.x, key.width)],
        [(0.0, 1.5), (1.5, 1.0)],
      );

      final multi = KleLayout.parse('[{"w":2},"A"],["B"]');
      expect(multi.keys.map((key) => key.primaryLabel), ['A', 'B']);
      expect((multi.keys[0].width, multi.keys[0].y), (2.0, 0.0));
      expect((multi.keys[1].x, multi.keys[1].y), (0.0, 1.0));
    });

    test('a trailing comma after the last row', () {
      final raw = KleLayout.parse('["A"],["B"],');
      expect(raw.keys.map((key) => key.primaryLabel), ['A', 'B']);
      expect(raw.keys[1].y, 1.0);

      final bracketed = KleLayout.parse('[["A"],["B"],]');
      expect(bracketed.keys.map((key) => key.primaryLabel), ['A', 'B']);
    });

    test('the full bracketed form still works', () {
      final kle = KleLayout.parse('[["A","B"],["C"]]');
      expect(kle.keys.map((key) => key.primaryLabel), ['A', 'B', 'C']);
      expect(
        [for (final key in kle.keys) (key.x, key.y)],
        [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0)],
      );
    });

    test('a syntax error offset stays relative to the source', () {
      const source = '["A"],[}';
      final error = captureKle(source);
      expect(error, contains('offset 7'));
    });
  });

  group('errors', () {
    KleFormatException capture(String source) {
      try {
        KleLayout.parse(source);
      } on KleFormatException catch (error) {
        return error;
      }
      fail('expected a KleFormatException for $source');
    }

    test('metadata anywhere but first is an error', () {
      final error = capture('[["A"],{"name":"late"}]');
      expect(error.row, -1);
      expect(error.key, isNull);
      expect(error.reason, contains('first'));
      final second = capture('[{"name":"a"},{"name":"b"},["A"]]');
      expect(second.reason, contains('first'));
    });

    test('rotation outside the first bag of a row is an error', () {
      final error = capture('[["A",{"r":25},"B"]]');
      expect(error.row, 0);
      expect(error.key, 1);
      expect(error.reason, contains('rotation'));
      final secondBag = capture('[[{"x":1},{"rx":2},"A"]]');
      expect(secondBag.key, 1);
    });

    test('syntax errors name their offset', () {
      final error = capture('[[{"w":}');
      expect(error.row, -1);
      expect(error.key, isNull);
      expect(error.reason, contains('offset'));
      expect(capture('').reason, contains('offset'));
      expect(capture('hello').reason, isNotEmpty);
    });

    test('shapes, types and ranges are checked with row and key', () {
      expect(capture('[[42]]').key, 0);
      expect(capture('[[null]]').key, 0);
      final wide = capture('[[{"w":"wide"},"A"]]');
      expect((wide.row, wide.key), (0, 0));
      expect(wide.reason, contains('"w"'));
      expect(capture('[[{"w":-1},"A"]]').reason, contains('positive'));
      expect(capture('[[{"w2":-1},"A"]]').reason, contains('positive'));
      expect(capture('[[{"a":9},"A"]]').reason, contains('"a"'));
      expect(capture('[[{"a":1.5},"A"]]').reason, contains('"a"'));
      expect(capture('[[{"c":"red"},"A"]]').reason, contains('color'));
      expect(capture('[[{"c":3},"A"]]').reason, contains('color'));
      expect(capture('[[{"n":"yes"},"A"]]').reason, contains('"n"'));
      expect(capture('42').reason, contains('row'));
      final meta = capture('[{"name":42},["A"]]');
      expect(meta.row, -1);
      expect(meta.reason, contains('name'));
      final rowTwo = capture('[["A"],["B",true]]');
      expect((rowTwo.row, rowTwo.key), (1, 1));
    });
  });
}
