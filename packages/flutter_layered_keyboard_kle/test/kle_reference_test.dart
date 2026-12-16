import 'package:flutter/painting.dart' show Color;
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

/// Expected legend slots by position index, written out by hand from KLE's
/// alignment table, for twelve lines `0` to `11` at each `a`.
const _expectedAlignments = <List<String?>>[
  // a = 0
  ['0', '8', '2', '6', '9', '7', '1', '10', '3', '4', '11', '5'],
  // a = 1
  [null, '0', null, null, '6', null, null, '1', null, '4', '11', '5'],
  // a = 2
  [null, null, null, '0', '8', '2', null, null, null, '4', '11', '5'],
  // a = 3
  [null, null, null, null, '0', null, null, null, null, '4', '11', '5'],
  // a = 4
  ['0', '8', '2', '6', '9', '7', '1', '10', '3', null, '4', null],
  // a = 5
  [null, '0', null, null, '6', null, null, '1', null, null, '4', null],
  // a = 6
  [null, null, null, '0', '8', '2', null, null, null, null, '4', null],
  // a = 7
  [null, null, null, null, '0', null, null, null, null, null, '4', null],
];

void main() {
  group('cursor resets and consecutive property bags', () {
    test('bags add up and the cursor resets at the end of a row', () {
      final keys = KleLayout.parse(
        '[[{"w":2},{"w2":3},{"x":1},"A",{"x":0.5},"B"],["C"]]',
      ).keys;
      expect(keys, hasLength(3));
      expect((keys[0].x, keys[0].y), (1.0, 0.0));
      expect((keys[0].width, keys[0].width2), (2.0, 3.0));
      expect(keys[0].isStepped, isTrue);
      // A advanced the cursor by 2, then the bag moved it half a unit.
      expect((keys[1].x, keys[1].y), (3.5, 0.0));
      expect((keys[1].width, keys[1].width2), (1.0, null));
      // The row ends at x = rx (0) one row down.
      expect((keys[2].x, keys[2].y), (0.0, 1.0));
    });

    test('a later w takes the second rectangle back to the first', () {
      final key = KleLayout.parse('[[{"w2":3},{"w":2},"A"]]').keys.single;
      expect((key.width, key.width2), (2.0, null));
      expect(key.isStepped, isFalse);
    });
  });

  group('rotations and secondary rectangles', () {
    test('a rotated key keeps its pivot and the row after it resets', () {
      final keys = KleLayout.parse(
        '[[{"r":25,"rx":4,"ry":2},"A","B"],["C"]]',
      ).keys;
      for (final key in keys.take(2)) {
        expect((key.rotation, key.rotationX, key.rotationY), (25.0, 4.0, 2.0));
      }
      expect((keys[0].x, keys[0].y), (4.0, 2.0));
      expect((keys[1].x, keys[1].y), (5.0, 2.0));
      expect((keys[2].x, keys[2].y), (4.0, 3.0));
    });

    test('the second rectangle is kept as set, offsets from the first', () {
      final key = KleLayout.parse(
        '[[{"w":1.5,"h":2,"x2":0.5,"y2":1,"w2":2,"h2":0.5},"A"]]',
      ).keys.single;
      expect((key.x2, key.y2, key.width2, key.height2), (0.5, 1.0, 2.0, 0.5));
      expect(key.isStepped, isTrue);
    });

    test('a zero second size follows the first', () {
      final key = KleLayout.parse(
        '[[{"w":2,"h":2,"w2":0,"h2":0},"A"]]',
      ).keys.single;
      expect((key.width2, key.height2), (null, null));
      expect(key.isStepped, isFalse);
    });
  });

  group('all eight alignments and sparse legends', () {
    for (var align = 0; align < 8; align++) {
      test('a = $align', () {
        final key = KleLayout.parse(
          '[[{"a":$align},"0\\n1\\n2\\n3\\n4\\n5\\n6\\n7\\n8\\n9\\n10\\n11"]]',
        ).keys.single;
        expect(key.labels, _expectedAlignments[align]);
      });
    }

    test('empty lines keep their place', () {
      final key = KleLayout.parse('[[{"a":0},"Q\\n\\n1"]]').keys.single;
      expect(key.labels[0], 'Q');
      expect(key.labels[2], '1');
      expect(key.labels.where((label) => label != null), hasLength(2));
    });

    test('a sparse legend keeps only the lines it has', () {
      final key = KleLayout.parse('[[{"a":0},"A\\n\\n\\nC"]]').keys.single;
      expect(key.labels[0], 'A');
      expect(key.labels[8], 'C');
      expect(key.labels.where((label) => label != null), hasLength(2));
    });

    test('a line the table marks -1 is dropped', () {
      final key = KleLayout.parse('[[{"a":3},"A\\nB"]]').keys.single;
      expect(key.labels[4], 'A');
      expect(key.labels.contains('B'), isFalse);
    });
  });

  group('text colors, sizes, homing, ghosts, decals and metadata', () {
    test('t, f and f2 land in their slots', () {
      final keys = KleLayout.parse(
        '[[{"t":"#ff0000\\n#00ff00","f":2,"f2":4,"n":true,"g":true,'
        '"c":"#123456"},"A\\nB",{"d":true},"X",{"g":false},"C"]]',
      ).keys;
      expect(keys, hasLength(2));
      final a = keys[0];
      expect(a.labels[0], 'A');
      expect(a.labels[6], 'B');
      expect(a.labelColors[0], const Color(0xFFFF0000));
      expect(a.labelColors[6], const Color(0xFF00FF00));
      expect(a.labelSizes[0], 2.0);
      expect(a.labelSizes[6], 4.0);
      expect(a.color, const Color(0xFF123456));
      expect(a.isHoming, isTrue);
      expect(a.isGhost, isTrue);
      // The decal walked the cursor but is not a key.
      expect(keys[1].primaryLabel, 'C');
      expect(keys[1].x, 2.0);
      expect(keys[1].isGhost, isFalse);
    });

    test('fa gives each line its size', () {
      final key = KleLayout.parse(
        '[[{"a":0,"fa":[1,2,3,4,5]},"A\\nB\\nC\\nD\\nE"]]',
      ).keys.single;
      // Line 0 lands in slot 0, line 1 in slot 6, line 2 in slot 2...
      expect(key.labelSizes[0], 1.0);
      expect(key.labelSizes[6], 2.0);
      expect(key.labelSizes[2], isNull); // KLE's default size, 3
      expect(key.labelSizes[8], 4.0);
      expect(key.labelSizes[9], 5.0);
      expect(key.labelSizes[4], isNull);
    });

    test('the default text size is KLE\'s 3, so it is not an override', () {
      final key = KleLayout.parse('[["A"]]').keys.single;
      expect(key.labelSizes.every((size) => size == null), isTrue);
      expect(key.labelColors.every((color) => color == null), isTrue);
    });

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
  });
}
