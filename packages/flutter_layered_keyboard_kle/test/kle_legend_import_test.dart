import 'package:flutter/painting.dart' show Color;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

KeyBinding bindingOf(String source) {
  final kle = KleLayout.parse(source);
  return kle.toLayer('base').bindings[kle.keys.single.id]!;
}

void main() {
  group('a shifted pair', () {
    test('a = 0 and 4 put the digit at the bottom left', () {
      for (final align in [0, 4]) {
        final binding = bindingOf('[[{"a":$align},"!\\n1"]]');
        expect(binding.primaryPosition, KeyLegendPosition.bottomLeft);
        expect(binding.primaryLegend?.text, '1');
        expect(binding.legends[KeyLegendPosition.topLeft]?.text, '!');
        expect(
          (binding.action as CharacterAction).character,
          '1',
          reason: 'a = $align',
        );
        expect(
          (binding.shiftedAction as CharacterAction).character,
          '!',
          reason: 'a = $align',
        );
      }
    });

    test('a = 1 and 5 put it at the bottom centre', () {
      for (final align in [1, 5]) {
        final binding = bindingOf('[[{"a":$align},"!\\n1"]]');
        expect(binding.primaryPosition, KeyLegendPosition.bottomCenter);
        expect(binding.primaryLegend?.text, '1');
        expect(binding.legends[KeyLegendPosition.topCenter]?.text, '!');
        expect((binding.action as CharacterAction).character, '1');
        expect((binding.shiftedAction as CharacterAction).character, '!');
      }
    });

    test('a = 2 and 6 keep only the unshifted legend at the left', () {
      for (final align in [2, 6]) {
        final binding = bindingOf('[[{"a":$align},"!\\n1"]]');
        expect(binding.primaryPosition, KeyLegendPosition.centerLeft);
        expect(binding.primaryLegend?.text, '!');
        expect(binding.legends, isEmpty);
        expect((binding.action as CharacterAction).character, '!');
        expect(binding.shiftedAction, isNull);
      }
    });

    test('a = 3 and 7 centre the only legend', () {
      for (final align in [3, 7]) {
        final binding = bindingOf('[[{"a":$align},"!\\n1"]]');
        expect(binding.primaryPosition, KeyLegendPosition.center);
        expect(binding.primaryLegend?.text, '!');
        expect((binding.action as CharacterAction).character, '!');
      }
    });

    test('a backtick pair types the backtick and shifts to the tilde', () {
      final binding = bindingOf('[[{"a":4},"~\\n`"]]');
      expect(binding.primaryPosition, KeyLegendPosition.bottomLeft);
      expect((binding.action as CharacterAction).character, '`');
      expect((binding.shiftedAction as CharacterAction).character, '~');
    });
  });

  group('the primary heuristic', () {
    test('7 over Home is a pad 7, not a shifted Home', () {
      final binding = bindingOf('[[{"a":4},"7\\nHome"]]');
      expect(binding.primaryPosition, KeyLegendPosition.topLeft);
      expect(binding.primaryLegend?.text, '7');
      expect(binding.legends[KeyLegendPosition.bottomLeft]?.text, 'Home');
      expect((binding.action as CharacterAction).character, '7');
      expect(binding.shiftedAction, isNull);
    });

    test('a letter types in lower case and prints as written', () {
      final binding = bindingOf('[["Q"]]');
      expect(binding.primaryPosition, KeyLegendPosition.topLeft);
      expect(binding.primaryLegend?.text, 'Q');
      expect((binding.action as CharacterAction).character, 'q');
    });

    test('a non-Latin letter types in lower case too', () {
      final binding = bindingOf('[["Я"]]');
      expect(binding.primaryLegend?.text, 'Я');
      expect((binding.action as CharacterAction).character, 'я');
    });

    test('a centred legend is primary', () {
      final binding = bindingOf('[[{"a":7},"Home"]]');
      expect(binding.primaryPosition, KeyLegendPosition.center);
      expect(binding.primaryLegend?.text, 'Home');
    });

    test('a named legend keeps its named action', () {
      final binding = bindingOf('[["Enter"]]');
      expect(binding.action, isA<EnterAction>());
      expect(binding.primaryLegend?.text, 'Enter');
    });
  });

  group('the twelve slots', () {
    test('every slot becomes a legend, at its position', () {
      final binding = bindingOf(
        '[[{"a":0},'
        '"0\\n1\\n2\\n3\\n4\\n5\\n6\\n7\\n8\\n9\\n10\\n11"]]',
      );
      final all = <KeyLegendPosition, KeyLegend>{
        if (binding.primaryPosition != null)
          binding.primaryPosition!: binding.primaryLegend!,
        ...binding.legends,
      };
      expect(all, hasLength(12));
      expect(all[KeyLegendPosition.center]?.text, '9');
      expect(all[KeyLegendPosition.frontLeft]?.text, '4');
      expect(all[KeyLegendPosition.frontCenter]?.text, '11');
    });

    test('front legends stay at the front', () {
      final binding = bindingOf(
        '[[{"a":0},"a\\nb\\nc\\nd\\ne\\nf\\ng\\nh\\ni\\nj\\nk\\nl"]]',
      );
      expect(binding.legends[KeyLegendPosition.frontLeft]?.text, 'e');
      expect(binding.legends[KeyLegendPosition.frontCenter]?.text, 'l');
      expect(binding.legends[KeyLegendPosition.frontRight]?.text, 'f');
    });
  });

  group('legend colors and sizes', () {
    test('text colors come in only when asked for', () {
      final plain = bindingOf('[[{"t":"#ff0000","f":6},"A"]]');
      expect(plain.primaryLegend?.style, isNull);
      expect(plain.primaryLegend?.scale, 2);
      final colored = KleLayout.parse(
        '[[{"t":"#ff0000","f":6},"A"]]',
      ).toLayer('base', importColors: true).bindings['kle:0']!;
      expect(colored.primaryLegend?.style?.color, const Color(0xFFFF0000));
    });

    test('each slot keeps its own color', () {
      final kle = KleLayout.parse('[[{"t":"#ff0000\\n#00ff00"},"A\\nB"]]');
      final binding = kle
          .toLayer('base', importColors: true)
          .bindings['kle:0']!;
      expect(binding.primaryLegend?.text, 'B');
      expect(binding.primaryLegend?.style?.color, const Color(0xFF00FF00));
      expect(
        binding.legends[KeyLegendPosition.topLeft]?.style?.color,
        const Color(0xFFFF0000),
      );
    });

    test('f2 and fa set sizes per slot', () {
      final f2 = bindingOf('[[{"a":0,"f2":6},"A\\nB"]]');
      // f2 sizes every slot but the first line's.
      expect(f2.legends[KeyLegendPosition.topLeft]?.scale, 1);
      expect(f2.primaryLegend?.scale, 2);
      final fa = bindingOf('[[{"a":0,"fa":[1.5,4.5]},"A\\nB"]]');
      expect(fa.legends[KeyLegendPosition.topLeft]?.scale, 0.5);
      expect(fa.primaryLegend?.scale, 1.5);
    });
  });

  group('binding overrides', () {
    test('bind replaces the action but keeps the printed legends', () {
      final kle = KleLayout.parse('[[{"a":4},"!\\n1"]]');
      final binding = kle
          .toLayer('base', bind: (_) => KeyBinding.layerTo('fn'))
          .bindings['kle:0']!;
      expect(binding.action, isA<LayerToAction>());
      // layerTo names itself, so its own primary wins and KLE's prints
      // stay as legends.
      expect(binding.primaryLegend?.text, 'fn');
      expect(binding.legends[KeyLegendPosition.topLeft]?.text, '!');
      expect(binding.legends[KeyLegendPosition.bottomLeft]?.text, '1');
    });

    test('a custom primary wins over the imported one', () {
      final kle = KleLayout.parse('[[{"a":4},"!\\n1"]]');
      final binding = kle
          .toLayer('base', bind: (_) => KeyBinding.character('z', label: 'Z'))
          .bindings['kle:0']!;
      expect(binding.primaryLegend?.text, 'Z');
      // KLE's printed primary is kept as a legend.
      expect(binding.legends[KeyLegendPosition.bottomLeft]?.text, '1');
      expect(binding.legends[KeyLegendPosition.topLeft]?.text, '!');
    });

    test('a null from bind leaves the slot empty', () {
      final kle = KleLayout.parse('[["A","B"]]');
      final layer = kle.toLayer('base', bind: (_) => null);
      expect(layer.bindings, isEmpty);
    });
  });
}
