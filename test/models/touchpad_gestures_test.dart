import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gestures compare by value', () {
    const zoom = TouchpadZoom.actions(
      zoomIn: KeyboardAction.key(PhysicalKeyboardKey.equal),
      zoomOut: KeyboardAction.key(PhysicalKeyboardKey.minus),
    );
    final copy = TouchpadGestures(
      zoom: TouchpadZoom.actions(
        zoomIn: const KeyboardAction.key(PhysicalKeyboardKey.equal),
        zoomOut: const KeyboardAction.key(PhysicalKeyboardKey.minus),
        scaleStep: double.parse('1.2'),
      ),
    );
    expect(copy, const TouchpadGestures(zoom: zoom));
    expect(copy.hashCode, const TouchpadGestures(zoom: zoom).hashCode);
    expect(copy, isNot(const TouchpadGestures()));
    expect(TouchpadGestures.none, isNot(const TouchpadGestures()));
  });

  test('the presets are valid and list their actions', () {
    for (final gestures in [
      TouchpadGestures.none,
      TouchpadGestures.windows,
      TouchpadGestures.macos,
      TouchpadGestures.gnome,
    ]) {
      expect(gestures.validate, returnsNormally);
    }
    expect(TouchpadGestures.none.actions, isEmpty);
    expect(TouchpadGestures.windows.actions, hasLength(2));
    expect(TouchpadGestures.macos.actions, hasLength(4));
  });

  test('rejects options out of range', () {
    const key = KeyboardAction.key(PhysicalKeyboardKey.keyA);
    for (final gestures in const [
      TouchpadGestures(rotationStep: 0),
      TouchpadGestures(rotationStep: double.infinity),
      TouchpadGestures(zoom: TouchpadZoom.controlWheel(detentsPerDoubling: 0)),
      TouchpadGestures(
        zoom: TouchpadZoom.actions(zoomIn: key, zoomOut: key, scaleStep: 1),
      ),
    ]) {
      expect(gestures.validate, throwsArgumentError);
    }
  });
}
