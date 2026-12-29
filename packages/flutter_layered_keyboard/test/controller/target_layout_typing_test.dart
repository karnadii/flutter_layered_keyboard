import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';

/// The part of a German layout that the tests type with.
final class _GermanLayout extends TargetKeyboardLayout {
  const _GermanLayout();

  @override
  List<TargetKeyStroke>? strokesFor(String character) => switch (character) {
    'e' => const [TargetKeyStroke(PhysicalKeyboardKey.keyE)],
    'z' => const [TargetKeyStroke(PhysicalKeyboardKey.keyY)],
    '@' => const [TargetKeyStroke(PhysicalKeyboardKey.keyQ, isAltGr: true)],
    // The dead key first, then the letter.
    'ê' => const [
      TargetKeyStroke(PhysicalKeyboardKey.backquote),
      TargetKeyStroke(PhysicalKeyboardKey.keyE),
    ],
    // A layout of one key per code point has a key for the accent alone.
    '\u0301' => const [TargetKeyStroke(PhysicalKeyboardKey.equal)],
    _ => null,
  };
}

/// A layout with AltGr and Shift on one stroke.
final class _PolishLayout extends TargetKeyboardLayout {
  const _PolishLayout();

  @override
  List<TargetKeyStroke>? strokesFor(String character) => character == 'Ł'
      ? const [
          TargetKeyStroke(
            PhysicalKeyboardKey.keyL,
            isShifted: true,
            isAltGr: true,
          ),
        ]
      : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The key edges a tap of a key for [text] sends to a host with [layout].
  List<String> edgesOf(String text, TargetKeyboardLayout layout) {
    final edges = <String>[];
    final names = {
      PhysicalKeyboardKey.keyE: 'E',
      PhysicalKeyboardKey.keyY: 'Y',
      PhysicalKeyboardKey.keyQ: 'Q',
      PhysicalKeyboardKey.keyL: 'L',
      PhysicalKeyboardKey.equal: '=',
      PhysicalKeyboardKey.backquote: '`',
      PhysicalKeyboardKey.altRight: 'AltGr',
      PhysicalKeyboardKey.shiftLeft: 'Shift',
    };
    final output = FakeDeviceOutput(targetLayout: layout)
      ..keyListeners.add(
        (key, isPressed) =>
            edges.add('${isPressed ? "down" : "up"} ${names[key]}'),
      );
    final binding = KeyBinding(action: KeyboardAction.macro(text));
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'test',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [binding],
          ]),
        ],
      ),
      deviceOutput: output,
      output: KeyboardOutput.emulatedDevices,
    );
    fakeAsync((async) {
      KeyboardRuntime.of(controller).tapBinding(binding);
      async.elapse(const Duration(seconds: 1));
    });
    controller.dispose();
    output.dispose();
    return edges;
  }

  test('the target layout decides which key types a letter', () {
    expect(edgesOf('z', const _GermanLayout()), ['down Y', 'up Y']);
  });

  test('a character behind AltGr holds it around the key', () {
    expect(edgesOf('@', const _GermanLayout()), [
      'down AltGr',
      'down Q',
      'up Q',
      'up AltGr',
    ]);
  });

  test('AltGr and Shift both hold around the key', () {
    expect(edgesOf('Ł', const _PolishLayout()), [
      'down AltGr',
      'down Shift',
      'down L',
      'up L',
      'up Shift',
      'up AltGr',
    ]);
  });

  test('a character behind a dead key takes two strokes in order', () {
    expect(edgesOf('êe', const _GermanLayout()), [
      'down `',
      'up `',
      'down E',
      'up E',
      'down E',
      'up E',
    ]);
  });

  test('a character the layout only knows in parts is typed in parts', () {
    expect(edgesOf('e\u0301', const _GermanLayout()), [
      'down E',
      'up E',
      'down =',
      'up =',
    ]);
  });

  test('text with a character the layout lacks is not typed at all', () {
    expect(edgesOf('z€', const _GermanLayout()), isEmpty);
    expect(edgesOf('ze\u0308', const _GermanLayout()), isEmpty);
  });

  test('a stroke compares by its key and its modifiers', () {
    const plain = TargetKeyStroke(PhysicalKeyboardKey.keyQ);
    const altGr = TargetKeyStroke(PhysicalKeyboardKey.keyQ, isAltGr: true);
    expect(altGr, isNot(plain));
    expect(
      altGr.hashCode,
      const TargetKeyStroke(PhysicalKeyboardKey.keyQ, isAltGr: true).hashCode,
    );
    expect(altGr.toString(), contains('AltGr'));
  });
}
