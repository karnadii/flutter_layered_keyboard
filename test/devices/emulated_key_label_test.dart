import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('labels letters, digits, modifiers, navigation and function keys', () {
    expect(emulatedKeyLabel(PhysicalKeyboardKey.keyA)?.label, 'A');
    expect(emulatedKeyLabel(PhysicalKeyboardKey.digit0)?.spokenLabel, '0');
    expect(
      emulatedKeyLabel(PhysicalKeyboardKey.shiftLeft)?.spokenLabel,
      'Left Shift',
    );
    expect(emulatedKeyLabel(PhysicalKeyboardKey.arrowUp)?.label, '↑');
    expect(emulatedKeyLabel(PhysicalKeyboardKey.pageDown)?.label, 'PgDn');
    expect(emulatedKeyLabel(PhysicalKeyboardKey.f12)?.label, 'F12');
  });

  test('labels the Consumer and System keys', () {
    expect(emulatedKeyLabel(ConsumerKeys.volumeUp)?.spokenLabel, 'Volume up');
    expect(emulatedKeyLabel(ConsumerKeys.mute)?.label, 'Mute');
    expect(emulatedKeyLabel(SystemKeys.power)?.label, 'Power');
    expect(emulatedKeyLabel(SystemKeys.sleep)?.spokenLabel, 'Sleep');
  });

  test('returns null for a key it does not know', () {
    expect(emulatedKeyLabel(PhysicalKeyboardKey.semicolon), isNull);
  });

  test('Consumer and System keys carry the real HID usages', () {
    expect(ConsumerKeys.mute.usbHidUsage, 0x000C00E2);
    expect(ConsumerKeys.volumeUp.usbHidUsage, 0x000C00E9);
    expect(ConsumerKeys.volumeDown.usbHidUsage, 0x000C00EA);
    expect(SystemKeys.power.usbHidUsage, 0x00010081);
    expect(SystemKeys.sleep.usbHidUsage, 0x00010082);
    expect(SystemKeys.wakeUp.usbHidUsage, 0x00010083);
  });
}
