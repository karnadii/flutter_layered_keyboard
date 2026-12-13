import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'host_keyboard_layout.dart';
import 'keyboard_leds.dart';

/// Settings for the emulated keyboard.
@immutable
class EmulatedKeyboardConfig {
  /// Creates keyboard settings.
  const EmulatedKeyboardConfig({this.hostLayout});

  /// The layout of the host the keyboard types into, or null for none.
  ///
  /// With a layout, character keys and text macros go to the devices as the key
  /// presses that type them, whenever the output includes the devices. Without
  /// one they are dropped from device output, because the right key depends on
  /// the host's layout. A character the layout cannot type drops the key or
  /// macro that holds it, so text is never typed half way.
  final HostKeyboardLayout? hostLayout;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedKeyboardConfig && other.hostLayout == hostLayout;

  @override
  int get hashCode => Object.hash(EmulatedKeyboardConfig, hostLayout);
}

/// An immutable snapshot of the emulated keyboard.
@immutable
class EmulatedKeyboardState {
  /// Creates a snapshot with [heldKeys] and [hostLeds].
  const EmulatedKeyboardState({required this.heldKeys, this.hostLeds});

  /// The held keys in press order, without duplicates.
  ///
  /// The order is the first press across all sources. A key pressed again
  /// after it was fully released moves to the end. A future HID adapter uses
  /// this order for the one-slot consumer stack.
  final List<PhysicalKeyboardKey> heldKeys;

  /// The LEDs the host last reported, or null when they are unknown or the
  /// host is disconnected.
  final KeyboardLeds? hostLeds;

  /// Whether [key] is held.
  bool isHeld(PhysicalKeyboardKey key) => heldKeys.contains(key);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedKeyboardState &&
          const ListEquality<PhysicalKeyboardKey>().equals(
            other.heldKeys,
            heldKeys,
          ) &&
          other.hostLeds == hostLeds;

  @override
  int get hashCode => Object.hash(Object.hashAll(heldKeys), hostLeds);

  @override
  String toString() =>
      'EmulatedKeyboardState(heldKeys: $heldKeys, '
      'hostLeds: $hostLeds)';
}

/// The emulated keyboard device.
///
/// Read the current snapshot through [state]. Presses come from an
/// `EmulatedInputSource`; the host sets the lock LEDs through [setHostLeds].
class EmulatedKeyboard {
  /// Creates the keyboard for an `EmulatedDevices`.
  @internal
  EmulatedKeyboard({this.config = const EmulatedKeyboardConfig()});

  /// The settings of this keyboard.
  final EmulatedKeyboardConfig config;

  final ValueNotifier<EmulatedKeyboardState> _state = ValueNotifier(
    const EmulatedKeyboardState(heldKeys: []),
  );

  /// The current snapshot, which notifies listeners when it changes.
  ValueListenable<EmulatedKeyboardState> get state => _state;

  /// Sets the LEDs the host reports, or null when they are unknown or the
  /// host is disconnected.
  ///
  /// The keyboard only records them: it never changes its own Caps Lock or
  /// adds Shift because of Caps Lock.
  void setHostLeds(KeyboardLeds? leds) {
    final current = _state.value;
    if (current.hostLeds == leds) return;
    _state.value = EmulatedKeyboardState(
      heldKeys: current.heldKeys,
      hostLeds: leds,
    );
  }

  /// Replaces the held keys, in press order.
  @internal
  void updateHeldKeys(List<PhysicalKeyboardKey> keys) {
    final current = _state.value;
    if (const ListEquality<PhysicalKeyboardKey>().equals(
      current.heldKeys,
      keys,
    )) {
      return;
    }
    _state.value = EmulatedKeyboardState(
      heldKeys: List<PhysicalKeyboardKey>.unmodifiable(keys),
      hostLeds: current.hostLeds,
    );
  }

  /// Releases the resources of the notifier.
  @internal
  void dispose() => _state.dispose();
}
