import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA);
  const b = KeyboardAction.deviceKey(PhysicalKeyboardKey.keyB);

  test('bindings compare by value', () {
    const binding = TouchpadBinding(
      zoom: TouchpadZoom.actions(zoomIn: a, zoomOut: b),
      threeFingerLeft: a,
    );
    final copy = TouchpadBinding(
      zoom: TouchpadZoom.actions(
        zoomIn: a,
        zoomOut: b,
        scaleStep: double.parse('1.2'),
      ),
      threeFingerLeft: a,
    );
    expect(copy, binding);
    expect(copy.hashCode, binding.hashCode);
    expect(copy, isNot(const TouchpadBinding()));
  });

  test('the presets are valid and list their actions', () {
    for (final preset in [
      TouchpadBinding.standard,
      TouchpadBinding.windows,
      TouchpadBinding.macos,
      TouchpadBinding.gnome,
    ]) {
      expect(preset.validate, returnsNormally);
    }
    expect(TouchpadBinding.standard.actions, isEmpty);
    expect(TouchpadBinding.windows.actions, contains(isNotNull));
    expect(TouchpadBinding.macos.actions, isNotEmpty);
  });

  test('rejects options out of range', () {
    for (final binding in const [
      TouchpadBinding(speed: 0),
      TouchpadBinding(zoom: TouchpadZoom.controlWheel(detentsPerDoubling: 0)),
      TouchpadBinding(
        zoom: TouchpadZoom.actions(zoomIn: a, zoomOut: a, scaleStep: 1),
      ),
    ]) {
      expect(binding.validate, throwsArgumentError);
    }
  });

  test('keeps what the layer below binds for the gestures it leaves out', () {
    const upper = TouchpadBinding(threeFingerLeft: a);
    const lower = TouchpadBinding(
      motion: TouchpadMotion.scroll,
      threeFingerLeft: b,
      threeFingerRight: b,
    );

    expect(
      upper.over(lower),
      const TouchpadBinding(
        motion: TouchpadMotion.scroll,
        threeFingerLeft: a,
        threeFingerRight: b,
      ),
    );
  });
}
