import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Real HID Consumer Control keys.
///
/// Flutter puts media and system keys on the Keyboard page
/// ([PhysicalKeyboardKey.audioVolumeUp] and friends), which macOS and Windows
/// ignore for volume. A HID adapter needs the Consumer page usages instead,
/// so these are the values an emulated keyboard presses.
abstract final class ConsumerKeys {
  /// Mute (HID Consumer page, usage 0xE2).
  static const PhysicalKeyboardKey mute = PhysicalKeyboardKey(0x000C00E2);

  /// Volume up (HID Consumer page, usage 0xE9).
  static const PhysicalKeyboardKey volumeUp = PhysicalKeyboardKey(0x000C00E9);

  /// Volume down (HID Consumer page, usage 0xEA).
  static const PhysicalKeyboardKey volumeDown = PhysicalKeyboardKey(0x000C00EA);

  /// Play or pause (HID Consumer page, usage 0xCD).
  static const PhysicalKeyboardKey playPause = PhysicalKeyboardKey(0x000C00CD);

  /// Next track (HID Consumer page, usage 0xB5).
  static const PhysicalKeyboardKey scanNext = PhysicalKeyboardKey(0x000C00B5);

  /// Previous track (HID Consumer page, usage 0xB6).
  static const PhysicalKeyboardKey scanPrevious = PhysicalKeyboardKey(
    0x000C00B6,
  );

  /// Stop (HID Consumer page, usage 0xB7).
  static const PhysicalKeyboardKey stop = PhysicalKeyboardKey(0x000C00B7);

  /// Brightness up (HID Consumer page, usage 0x6F).
  static const PhysicalKeyboardKey brightnessUp = PhysicalKeyboardKey(
    0x000C006F,
  );

  /// Brightness down (HID Consumer page, usage 0x70).
  static const PhysicalKeyboardKey brightnessDown = PhysicalKeyboardKey(
    0x000C0070,
  );

  /// Browser back (HID Consumer page, usage 0x224).
  static const PhysicalKeyboardKey browserBack = PhysicalKeyboardKey(
    0x000C0224,
  );

  /// Browser home (HID Consumer page, usage 0x223).
  static const PhysicalKeyboardKey browserHome = PhysicalKeyboardKey(
    0x000C0223,
  );
}

/// Real HID System Control keys.
///
/// Flutter puts power on the Keyboard page, which hosts ignore for sleep and
/// power, so a HID adapter uses the System Control page usages instead.
abstract final class SystemKeys {
  /// Power (HID System Control page, usage 0x81).
  static const PhysicalKeyboardKey power = PhysicalKeyboardKey(0x00010081);

  /// Sleep (HID System Control page, usage 0x82).
  static const PhysicalKeyboardKey sleep = PhysicalKeyboardKey(0x00010082);

  /// Wake up (HID System Control page, usage 0x83).
  static const PhysicalKeyboardKey wakeUp = PhysicalKeyboardKey(0x00010083);
}

/// A short label and a spoken label for a key.
@immutable
final class EmulatedKeyLabel {
  /// Creates a label with [label] for display and [spokenLabel] for semantics.
  const EmulatedKeyLabel(this.label, this.spokenLabel);

  /// The short label, such as `A`, `Shift` or `Vol +`.
  final String label;

  /// The label a screen reader speaks, such as `Left Shift`.
  final String spokenLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedKeyLabel &&
          other.label == label &&
          other.spokenLabel == spokenLabel;

  @override
  int get hashCode => Object.hash(label, spokenLabel);

  @override
  String toString() => 'EmulatedKeyLabel($label, spoken: $spokenLabel)';
}

/// The label of [key], or null when the table does not know it.
///
/// The table is owned by the package because
/// [PhysicalKeyboardKey.debugName] is null in release builds. It covers
/// letters, digits, modifiers, navigation, function keys and the
/// [ConsumerKeys] and [SystemKeys] usages.
EmulatedKeyLabel? emulatedKeyLabel(PhysicalKeyboardKey key) {
  return switch (key) {
    PhysicalKeyboardKey.keyA => const EmulatedKeyLabel('A', 'A'),
    PhysicalKeyboardKey.keyB => const EmulatedKeyLabel('B', 'B'),
    PhysicalKeyboardKey.keyC => const EmulatedKeyLabel('C', 'C'),
    PhysicalKeyboardKey.keyD => const EmulatedKeyLabel('D', 'D'),
    PhysicalKeyboardKey.keyE => const EmulatedKeyLabel('E', 'E'),
    PhysicalKeyboardKey.keyF => const EmulatedKeyLabel('F', 'F'),
    PhysicalKeyboardKey.keyG => const EmulatedKeyLabel('G', 'G'),
    PhysicalKeyboardKey.keyH => const EmulatedKeyLabel('H', 'H'),
    PhysicalKeyboardKey.keyI => const EmulatedKeyLabel('I', 'I'),
    PhysicalKeyboardKey.keyJ => const EmulatedKeyLabel('J', 'J'),
    PhysicalKeyboardKey.keyK => const EmulatedKeyLabel('K', 'K'),
    PhysicalKeyboardKey.keyL => const EmulatedKeyLabel('L', 'L'),
    PhysicalKeyboardKey.keyM => const EmulatedKeyLabel('M', 'M'),
    PhysicalKeyboardKey.keyN => const EmulatedKeyLabel('N', 'N'),
    PhysicalKeyboardKey.keyO => const EmulatedKeyLabel('O', 'O'),
    PhysicalKeyboardKey.keyP => const EmulatedKeyLabel('P', 'P'),
    PhysicalKeyboardKey.keyQ => const EmulatedKeyLabel('Q', 'Q'),
    PhysicalKeyboardKey.keyR => const EmulatedKeyLabel('R', 'R'),
    PhysicalKeyboardKey.keyS => const EmulatedKeyLabel('S', 'S'),
    PhysicalKeyboardKey.keyT => const EmulatedKeyLabel('T', 'T'),
    PhysicalKeyboardKey.keyU => const EmulatedKeyLabel('U', 'U'),
    PhysicalKeyboardKey.keyV => const EmulatedKeyLabel('V', 'V'),
    PhysicalKeyboardKey.keyW => const EmulatedKeyLabel('W', 'W'),
    PhysicalKeyboardKey.keyX => const EmulatedKeyLabel('X', 'X'),
    PhysicalKeyboardKey.keyY => const EmulatedKeyLabel('Y', 'Y'),
    PhysicalKeyboardKey.keyZ => const EmulatedKeyLabel('Z', 'Z'),
    PhysicalKeyboardKey.digit0 => const EmulatedKeyLabel('0', '0'),
    PhysicalKeyboardKey.digit1 => const EmulatedKeyLabel('1', '1'),
    PhysicalKeyboardKey.digit2 => const EmulatedKeyLabel('2', '2'),
    PhysicalKeyboardKey.digit3 => const EmulatedKeyLabel('3', '3'),
    PhysicalKeyboardKey.digit4 => const EmulatedKeyLabel('4', '4'),
    PhysicalKeyboardKey.digit5 => const EmulatedKeyLabel('5', '5'),
    PhysicalKeyboardKey.digit6 => const EmulatedKeyLabel('6', '6'),
    PhysicalKeyboardKey.digit7 => const EmulatedKeyLabel('7', '7'),
    PhysicalKeyboardKey.digit8 => const EmulatedKeyLabel('8', '8'),
    PhysicalKeyboardKey.digit9 => const EmulatedKeyLabel('9', '9'),
    PhysicalKeyboardKey.shiftLeft => const EmulatedKeyLabel(
      'Shift',
      'Left Shift',
    ),
    PhysicalKeyboardKey.shiftRight => const EmulatedKeyLabel(
      'Shift',
      'Right Shift',
    ),
    PhysicalKeyboardKey.controlLeft => const EmulatedKeyLabel(
      'Ctrl',
      'Left Control',
    ),
    PhysicalKeyboardKey.controlRight => const EmulatedKeyLabel(
      'Ctrl',
      'Right Control',
    ),
    PhysicalKeyboardKey.altLeft => const EmulatedKeyLabel('Alt', 'Left Alt'),
    PhysicalKeyboardKey.altRight => const EmulatedKeyLabel('Alt', 'Right Alt'),
    PhysicalKeyboardKey.metaLeft => const EmulatedKeyLabel('Meta', 'Left Meta'),
    PhysicalKeyboardKey.metaRight => const EmulatedKeyLabel(
      'Meta',
      'Right Meta',
    ),
    PhysicalKeyboardKey.capsLock => const EmulatedKeyLabel('Caps', 'Caps Lock'),
    PhysicalKeyboardKey.arrowUp => const EmulatedKeyLabel('↑', 'Up arrow'),
    PhysicalKeyboardKey.arrowDown => const EmulatedKeyLabel('↓', 'Down arrow'),
    PhysicalKeyboardKey.arrowLeft => const EmulatedKeyLabel('←', 'Left arrow'),
    PhysicalKeyboardKey.arrowRight => const EmulatedKeyLabel(
      '→',
      'Right arrow',
    ),
    PhysicalKeyboardKey.home => const EmulatedKeyLabel('Home', 'Home'),
    PhysicalKeyboardKey.end => const EmulatedKeyLabel('End', 'End'),
    PhysicalKeyboardKey.pageUp => const EmulatedKeyLabel('PgUp', 'Page up'),
    PhysicalKeyboardKey.pageDown => const EmulatedKeyLabel('PgDn', 'Page down'),
    PhysicalKeyboardKey.insert => const EmulatedKeyLabel('Ins', 'Insert'),
    PhysicalKeyboardKey.delete => const EmulatedKeyLabel('Del', 'Delete'),
    PhysicalKeyboardKey.escape => const EmulatedKeyLabel('Esc', 'Escape'),
    PhysicalKeyboardKey.tab => const EmulatedKeyLabel('Tab', 'Tab'),
    PhysicalKeyboardKey.space => const EmulatedKeyLabel('Space', 'Space'),
    PhysicalKeyboardKey.enter => const EmulatedKeyLabel('Enter', 'Enter'),
    PhysicalKeyboardKey.backspace => const EmulatedKeyLabel(
      'Bksp',
      'Backspace',
    ),
    PhysicalKeyboardKey.f1 => const EmulatedKeyLabel('F1', 'F1'),
    PhysicalKeyboardKey.f2 => const EmulatedKeyLabel('F2', 'F2'),
    PhysicalKeyboardKey.f3 => const EmulatedKeyLabel('F3', 'F3'),
    PhysicalKeyboardKey.f4 => const EmulatedKeyLabel('F4', 'F4'),
    PhysicalKeyboardKey.f5 => const EmulatedKeyLabel('F5', 'F5'),
    PhysicalKeyboardKey.f6 => const EmulatedKeyLabel('F6', 'F6'),
    PhysicalKeyboardKey.f7 => const EmulatedKeyLabel('F7', 'F7'),
    PhysicalKeyboardKey.f8 => const EmulatedKeyLabel('F8', 'F8'),
    PhysicalKeyboardKey.f9 => const EmulatedKeyLabel('F9', 'F9'),
    PhysicalKeyboardKey.f10 => const EmulatedKeyLabel('F10', 'F10'),
    PhysicalKeyboardKey.f11 => const EmulatedKeyLabel('F11', 'F11'),
    PhysicalKeyboardKey.f12 => const EmulatedKeyLabel('F12', 'F12'),
    ConsumerKeys.mute => const EmulatedKeyLabel('Mute', 'Mute'),
    ConsumerKeys.volumeUp => const EmulatedKeyLabel('Vol +', 'Volume up'),
    ConsumerKeys.volumeDown => const EmulatedKeyLabel('Vol −', 'Volume down'),
    ConsumerKeys.playPause => const EmulatedKeyLabel('Play', 'Play or pause'),
    ConsumerKeys.scanNext => const EmulatedKeyLabel('Next', 'Next track'),
    ConsumerKeys.scanPrevious => const EmulatedKeyLabel(
      'Prev',
      'Previous track',
    ),
    ConsumerKeys.stop => const EmulatedKeyLabel('Stop', 'Stop'),
    ConsumerKeys.brightnessUp => const EmulatedKeyLabel(
      'Bright +',
      'Brightness up',
    ),
    ConsumerKeys.brightnessDown => const EmulatedKeyLabel(
      'Bright −',
      'Brightness down',
    ),
    ConsumerKeys.browserBack => const EmulatedKeyLabel('Back', 'Browser back'),
    ConsumerKeys.browserHome => const EmulatedKeyLabel('Home', 'Browser home'),
    SystemKeys.power => const EmulatedKeyLabel('Power', 'Power'),
    SystemKeys.sleep => const EmulatedKeyLabel('Sleep', 'Sleep'),
    SystemKeys.wakeUp => const EmulatedKeyLabel('Wake', 'Wake up'),
    _ => null,
  };
}
