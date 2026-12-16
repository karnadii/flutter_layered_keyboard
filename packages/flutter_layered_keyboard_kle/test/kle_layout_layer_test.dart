import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color, Offset, Rect;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

List<CanvasChild> childrenOf(KeyboardLayout layout) =>
    (layout.root as CanvasNode).children;

Offset rotateAbout(Offset point, Offset pivot, double degrees) {
  final radians = degrees * math.pi / 180;
  final vector = point - pivot;
  return pivot +
      Offset(
        vector.dx * math.cos(radians) - vector.dy * math.sin(radians),
        vector.dx * math.sin(radians) + vector.dy * math.cos(radians),
      );
}

List<Offset> cornersOf(CanvasChild child) {
  final pivot = child.pivot ?? Offset.zero;
  final corners = [
    Offset(child.x, child.y),
    Offset(child.x + child.width, child.y),
    Offset(child.x + child.width, child.y + child.height),
    Offset(child.x, child.y + child.height),
  ];
  return [
    for (final corner in corners) rotateAbout(corner, pivot, child.rotation),
  ];
}

void main() {
  group('toLayout', () {
    test('plain keys sit at their first rectangles', () {
      final kle = KleLayout.parse('[[{"w":1.5},"A","B",{"x":0.5},"C"]]');
      final layout = kle.toLayout();
      expect(layout.id, 'kle');
      layout.validate();
      final children = childrenOf(layout);
      expect(
        [
          for (final child in children)
            (child.x, child.y, child.width, child.height),
        ],
        [(0.0, 0.0, 1.5, 1.0), (1.5, 0.0, 1.0, 1.0), (3.0, 0.0, 1.0, 1.0)],
      );
      for (final child in children) {
        expect(child.node, isA<KeySlot>());
        expect((child.node as KeySlot).shape, isNull);
      }
    });

    test('padding moves the fitted canvas', () {
      final kle = KleLayout.parse('[["A"]]');
      final layout = kle.toLayout(id: 'mine', padding: 0.5);
      expect(layout.id, 'mine');
      final canvas = layout.root as CanvasNode;
      expect((canvas.width, canvas.height), (2.0, 2.0));
      expect(
        (childrenOf(layout).single.x, childrenOf(layout).single.y),
        (0.5, 0.5),
      );
    });

    test('a rotated cluster turns about the KLE pivot', () {
      final kle = KleLayout.parse(
        '[[{"r":25,"rx":4,"ry":2},"A","B"],["C","D"]]',
      );
      final children = childrenOf(kle.toLayout());
      expect(children, hasLength(4));
      for (final child in children) {
        expect(child.rotation, 25);
      }
      // Hand-computed corners of A about (4, 2), from the spec.
      const expectedFirst = [
        Offset(4, 2),
        Offset(4.906, 2.423),
        Offset(4.484, 3.329),
        Offset(3.577, 2.906),
      ];
      // The fitted canvas shifted everything by one constant; measure
      // it and undo it, so the corners can meet the spec numbers.
      const preRects = [
        Rect.fromLTWH(4, 2, 1, 1),
        Rect.fromLTWH(5, 2, 1, 1),
        Rect.fromLTWH(4, 3, 1, 1),
        Rect.fromLTWH(5, 3, 1, 1),
      ];
      final expectedCorners = [
        for (final rect in preRects)
          [
            for (final corner in [
              rect.topLeft,
              rect.topRight,
              rect.bottomRight,
              rect.bottomLeft,
            ])
              rotateAbout(corner, const Offset(4, 2), 25),
          ],
      ];
      Offset minCorner(List<List<Offset>> all) => Offset(
        all.expand((cs) => cs).map((c) => c.dx).reduce(math.min),
        all.expand((cs) => cs).map((c) => c.dy).reduce(math.min),
      );

      final actualCorners = [for (final child in children) cornersOf(child)];
      final shift = minCorner(expectedCorners) - minCorner(actualCorners);
      for (var i = 0; i < 4; i++) {
        for (var j = 0; j < 4; j++) {
          final actual = actualCorners[i][j] + shift;
          expect(actual.dx, closeTo(expectedCorners[i][j].dx, 0.002));
          expect(actual.dy, closeTo(expectedCorners[i][j].dy, 0.002));
        }
      }
      expect(children.first.x, closeTo(4 - shift.dx, 0.002));
      expect(children.first.y, closeTo(2 - shift.dy, 0.002));
      final expectedA = expectedFirst;
      for (var j = 0; j < 4; j++) {
        final actual = actualCorners[0][j] + shift;
        expect(actual.dx, closeTo(expectedA[j].dx, 0.002));
        expect(actual.dy, closeTo(expectedA[j].dy, 0.002));
      }
    });

    test('a stepped Enter takes the union polygon', () {
      final kle = KleLayout.parse(
        '[[{"w":2},"A",'
        '{"x":0.25,"w":1.25,"w2":1.5,"h":2,"h2":1,"x2":-0.25},"Enter"],'
        '["B"]]',
      );
      final layout = kle.toLayout();
      layout.validate();
      final enter = childrenOf(layout)[1];
      expect(
        (enter.x, enter.y, enter.width, enter.height),
        (2.0, 0.0, 1.5, 2.0),
      );
      final slot = enter.node as KeySlot;
      expect(slot.shape, isA<PolygonKeyShape>());
      final vertices = (slot.shape as PolygonKeyShape).vertices;
      final absolute = [
        for (final vertex in vertices)
          Offset(
            enter.x + vertex.dx * enter.width,
            enter.y + vertex.dy * enter.height,
          ),
      ];
      expect(absolute, [
        const Offset(2, 0),
        const Offset(3.5, 0),
        const Offset(3.5, 2),
        const Offset(2.25, 2),
        const Offset(2.25, 1),
        const Offset(2, 1),
      ]);
    });

    test('a contained second rectangle steps to its outer rectangle', () {
      final kle = KleLayout.parse(
        '[[{"w":2,"h":2,"x2":0.5,"y2":0.5,"w2":1,"h2":1},"A"]]',
      );
      expect(kle.keys.single.isStepped, isTrue);
      final child = childrenOf(kle.toLayout()).single;
      expect(
        (child.x, child.y, child.width, child.height),
        (0.0, 0.0, 2.0, 2.0),
      );
      final vertices =
          ((child.node as KeySlot).shape as PolygonKeyShape).vertices;
      expect(vertices.toSet(), {
        const Offset(0, 0),
        const Offset(1, 0),
        const Offset(1, 1),
        const Offset(0, 1),
      });
    });

    test('crossing rectangles make a plus outline', () {
      final kle = KleLayout.parse(
        '[[{"w":2,"x2":0.5,"y2":-1,"w2":1,"h2":2},"A"]]',
      );
      final child = childrenOf(kle.toLayout()).single;
      // Fitted back to the origin: the union is x 0..2, y 0..2 with
      // the second rectangle's top at y 0..1 in the middle.
      expect(
        (child.x, child.y, child.width, child.height),
        (0.0, 0.0, 2.0, 2.0),
      );
      final vertices =
          ((child.node as KeySlot).shape as PolygonKeyShape).vertices;
      final absolute = {
        for (final vertex in vertices)
          Offset(
            child.x + vertex.dx * child.width,
            child.y + vertex.dy * child.height,
          ),
      };
      expect(absolute, {
        const Offset(0.5, 0),
        const Offset(1.5, 0),
        const Offset(1.5, 1),
        const Offset(2, 1),
        const Offset(2, 2),
        const Offset(0, 2),
        const Offset(0, 1),
        const Offset(0.5, 1),
      });
    });

    test('rectangles that do not touch fill their union bounds', () {
      final kle = KleLayout.parse('[[{"w":1,"x2":2},"A"]]');
      final child = childrenOf(kle.toLayout()).single;
      expect((child.x, child.width), (0.0, 3.0));
      expect((child.node as KeySlot).shape, isNull);
    });
  });

  group('toLayer defaults', () {
    KeyBinding bindingFor(String label, {double width = 1}) {
      final kle = KleLayout.parse('[[{"w":$width},"$label"]]');
      final layer = kle.toLayer('base');
      return layer.bindings[kle.keys.single.id]!;
    }

    test('a single character types', () {
      final binding = bindingFor('q');
      expect(binding.action, isA<CharacterAction>());
      expect((binding.action as CharacterAction).character, 'q');
      expect(binding.label, 'q');
    });

    test('the named keys map to their built-ins, case aside', () {
      final enter = bindingFor('Enter');
      expect(enter.action, isA<EnterAction>());
      expect(enter.role, KeyRole.action);
      expect(bindingFor('RETURN').action, isA<EnterAction>());
      expect(bindingFor('Backspace').action, isA<BackspaceAction>());
      expect(bindingFor('Bksp').action, isA<BackspaceAction>());
      final shift = bindingFor('shift');
      expect(shift.action, isA<ShiftAction>());
      expect(shift.role, KeyRole.modifier);
      expect(bindingFor('Tab').action, isA<TabAction>());
      expect(bindingFor('Space').action, isA<SpaceAction>());
      expect(bindingFor('Caps Lock').action, isA<CapsLockAction>());
      expect(bindingFor('Esc').action, isA<DismissKeyboardAction>());
      expect(bindingFor('Escape').action, isA<DismissKeyboardAction>());
    });

    test('those bindings keep the KLE legend as their label', () {
      expect(bindingFor('Caps Lock').label, 'Caps Lock');
      expect(bindingFor('Tab').label, 'Tab');
    });

    test('an empty key 4u wide or wider is a spacebar', () {
      final wide = KleLayout.parse('[[{"w":4},""]]');
      expect(
        wide.toLayer('base').bindings[wide.keys.single.id]?.action,
        isA<SpaceAction>(),
      );
      final wideSix = KleLayout.parse('[[{"w":6.25},""]]');
      expect(
        wideSix.toLayer('base').bindings[wideSix.keys.single.id]?.action,
        isA<SpaceAction>(),
      );
    });

    test('any other label is a custom action carrying the label', () {
      final binding = bindingFor('Menu');
      expect(binding.action, isA<NamedCustomAction>());
      expect((binding.action as NamedCustomAction).id, 'Menu');
      expect(binding.label, 'Menu');
    });

    test('a blank 1u key is bound as a noop, not missing', () {
      final kle = KleLayout.parse('[[""]]');
      final binding = kle.toLayer('base').bindings[kle.keys.single.id];
      expect(binding, isNotNull);
      expect(binding!.action, isA<NoopAction>());
      expect(binding.label, '');
    });

    test('a blank 1.5u key with a color gets the color', () {
      final kle = KleLayout.parse('[[{"w":1.5,"c":"#00ff00"},""]]');
      final layer = kle.toLayer('base', importColors: true);
      final binding = layer.bindings[kle.keys.single.id];
      expect(binding, isNotNull);
      expect(binding!.action, isA<NoopAction>());
      expect(binding.style?.color, const Color(0xFF00FF00));
    });

    test('a decal stays absent from the layer', () {
      final kle = KleLayout.parse('[[{"d":true},"X",{"d":false},""]]');
      // Only the non-decal blank key is kept, as kle:0.
      expect(kle.keys, hasLength(1));
      final layer = kle.toLayer('base');
      expect(layer.bindings.keys, ['kle:0']);
      expect(layer.bindings['kle:0']!.action, isA<NoopAction>());
    });
  });

  group('toLayer options', () {
    test('the layer takes the name and layout id it is given', () {
      final kle = KleLayout.parse('[["A"]]');
      final layer = kle.toLayer('nav', layoutId: 'kle');
      expect(layer.name, 'nav');
      expect(layer.layoutId, 'kle');
      expect(layer.bindings.keys, ['kle:0']);
    });

    test('a custom bind replaces the default, and null leaves a hole', () {
      final kle = KleLayout.parse('[["A","B"]]');
      final layer = kle.toLayer(
        'base',
        bind: (key) =>
            key.primaryLabel == 'A' ? null : KeyBinding.character('z'),
      );
      expect(layer.bindings.keys, ['kle:1']);
      expect(
        (layer.bindings['kle:1']!.action as CharacterAction).character,
        'z',
      );
    });

    test('front legends keep their front positions', () {
      // With a=0, line 4 lands in slot 9, line 11 in slot 10 and
      // line 5 in slot 11; line 9 lands in slot 4, the primary.
      final kle = KleLayout.parse(
        '[[{"a":0},'
        '"l0\\nl1\\nl2\\nl3\\nfront9\\nfront11\\nl6\\nl7\\nl8\\n9\\nl10\\nfront10"]]',
      );
      final binding = kle.toLayer('base').bindings['kle:0']!;
      expect(binding.legends[KeyLegendPosition.frontLeft]?.text, 'front9');
      expect(binding.legends[KeyLegendPosition.frontCenter]?.text, 'front10');
      expect(binding.legends[KeyLegendPosition.frontRight]?.text, 'front11');
      expect(binding.primaryPosition, KeyLegendPosition.center);
    });

    test('importColors puts c on the style; without it themes rule', () {
      final kle = KleLayout.parse('[[{"c":"#ff0000"},"A","B"]]');
      final plain = kle.toLayer('base');
      expect(plain.bindings['kle:0']!.style, isNull);
      final imported = kle.toLayer('base', importColors: true);
      expect(imported.bindings['kle:0']!.style?.color, const Color(0xFFFF0000));
      expect(imported.bindings['kle:1']!.style?.color, const Color(0xFFFF0000));
    });

    test('ghost keys dim to forty percent', () {
      final kle = KleLayout.parse('[[{"g":true,"c":"#ff0000"},"A"]]');
      final binding = kle.toLayer('base').bindings['kle:0']!;
      final color = binding.style!.color!;
      expect(color.r, closeTo(1, 0.01));
      expect(color.g, closeTo(0, 0.01));
      expect(color.a, closeTo(0.4, 0.01));
    });

    test('finishing applies to a custom bind result too', () {
      final kle = KleLayout.parse(
        '[[{"a":0,"g":true,"c":"#00ff00"},'
        '"l0\\nl1\\nl2\\nl3\\nfront\\nl5\\nl6\\nl7\\nl8\\nx\\nl10\\nl11"]]',
      );
      final layer = kle.toLayer('base', bind: (_) => KeyBinding.character('x'));
      final binding = layer.bindings['kle:0']!;
      // Slots 9, 11 and 10 hold lines 4, 5 and 11 of the label.
      expect(binding.legends[KeyLegendPosition.frontLeft]?.text, 'front');
      expect(binding.legends[KeyLegendPosition.frontRight]?.text, 'l5');
      expect(binding.legends[KeyLegendPosition.frontCenter]?.text, 'l11');
      expect(binding.style!.color!.a, closeTo(0.4, 0.01));
      expect(binding.style!.color!.g, closeTo(1, 0.01));
    });

    test('homing keys get the homing bump', () {
      final kle = KleLayout.parse('[[{"n":true},"A"]]');
      expect(kle.keys.single.isHoming, isTrue);
      final binding = kle.toLayer('base').bindings['kle:0']!;
      expect(binding.style?.isHoming, isTrue);
    });

    test('non-homing keys leave isHoming unset', () {
      final kle = KleLayout.parse('[["A"]]');
      expect(kle.toLayer('base').bindings['kle:0']!.style, isNull);
    });

    test('homing merges with imported colors and ghost dimming', () {
      final kle = KleLayout.parse('[[{"n":true,"g":true,"c":"#ff0000"},"A"]]');
      final binding = kle
          .toLayer('base', importColors: true)
          .bindings['kle:0']!;
      final color = binding.style!.color!;
      expect(color.r, closeTo(1, 0.01));
      expect(color.a, closeTo(0.4, 0.01));
      expect(binding.style!.isHoming, isTrue);
    });

    test('homing applies to a custom bind result too', () {
      final kle = KleLayout.parse('[[{"n":true},"A"]]');
      final layer = kle.toLayer('base', bind: (_) => KeyBinding.character('x'));
      expect(layer.bindings['kle:0']!.style?.isHoming, isTrue);
    });

    test('a host style that sets isHoming wins', () {
      final kle = KleLayout.parse('[[{"n":true},"A"]]');
      final off = kle.toLayer(
        'base',
        bind: (_) =>
            KeyBinding.character('x', style: const KeyStyle(isHoming: false)),
      );
      expect(off.bindings['kle:0']!.style?.isHoming, isFalse);
      final on = KleLayout.parse('[["A"]]').toLayer(
        'base',
        bind: (_) =>
            KeyBinding.character('x', style: const KeyStyle(isHoming: true)),
      );
      expect(on.bindings['kle:0']!.style?.isHoming, isTrue);
    });
  });
}
