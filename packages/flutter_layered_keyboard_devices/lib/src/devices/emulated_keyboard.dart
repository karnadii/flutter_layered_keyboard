// The core's device types are marked experimental, and this package follows them.
// ignore_for_file: experimental_member_use

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show TargetKeyboardLayout, KeyboardLeds;

/// Settings for the emulated keyboard.
@immutable
class EmulatedKeyboardConfig {
  /// Creates keyboard settings.
  const EmulatedKeyboardConfig({this.targetLayout});

  /// The layout of the target the keyboard types into, or null for none.
  ///
  /// With a layout, character keys and text macros go to the devices as the key
  /// presses that type them, whenever the output includes the devices. Without
  /// one they are dropped from device output, because the right key depends on
  /// the target's layout. A character the layout cannot type drops the key or
  /// macro that holds it, so text is never typed half way.
  final TargetKeyboardLayout? targetLayout;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedKeyboardConfig && other.targetLayout == targetLayout;

  @override
  int get hashCode => Object.hash(EmulatedKeyboardConfig, targetLayout);
}

/// An immutable snapshot of the emulated keyboard.
@immutable
class EmulatedKeyboardState {
  /// Creates a snapshot with [heldKeys] and [targetLeds].
  const EmulatedKeyboardState({required this.heldKeys, this.targetLeds});

  /// The held keys in press order, without duplicates.
  ///
  /// The order is the first press across all sources. A key pressed again
  /// after it was fully released moves to the end. A future HID adapter uses
  /// this order for the one-slot consumer stack.
  final List<PhysicalKeyboardKey> heldKeys;

  /// The LEDs the target last reported, or null when they are unknown or
  /// the target is disconnected.
  final KeyboardLeds? targetLeds;

  /// Whether [key] is held.
  bool isHeld(PhysicalKeyboardKey key) => heldKeys.contains(key);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedKeyboardState &&
          listEquals(other.heldKeys, heldKeys) &&
          other.targetLeds == targetLeds;

  @override
  int get hashCode => Object.hash(Object.hashAll(heldKeys), targetLeds);

  @override
  String toString() =>
      'EmulatedKeyboardState(heldKeys: $heldKeys, '
      'targetLeds: $targetLeds)';
}

/// The emulated keyboard device.
///
/// Read the current snapshot through [state]. Presses come from an
/// `EmulatedInputSource`; the target sets the lock LEDs through
/// [setTargetLeds].
class EmulatedKeyboard {
  /// Creates the keyboard for an `EmulatedDevices`.
  @internal
  EmulatedKeyboard({this.config = const EmulatedKeyboardConfig()});

  /// The settings of this keyboard.
  final EmulatedKeyboardConfig config;

  final ValueNotifier<EmulatedKeyboardState> _state = ValueNotifier(
    const EmulatedKeyboardState(heldKeys: []),
  );
  bool _isDisposed = false;

  /// The current snapshot, which notifies listeners when it changes.
  ValueListenable<EmulatedKeyboardState> get state => _state;

  /// Sets the LEDs the target reports, or null when they are unknown or
  /// the target is disconnected.
  ///
  /// The keyboard only records them: it never changes its own Caps Lock or
  /// adds Shift because of Caps Lock. Does nothing after the owning
  /// `EmulatedDevices` is disposed.
  void setTargetLeds(KeyboardLeds? leds) {
    if (_isDisposed) return;
    final current = _state.value;
    if (current.targetLeds == leds) return;
    _state.value = EmulatedKeyboardState(
      heldKeys: current.heldKeys,
      targetLeds: leds,
    );
  }

  /// Replaces the held keys, in press order.
  @internal
  void updateHeldKeys(List<PhysicalKeyboardKey> keys) {
    if (_isDisposed) return;
    final current = _state.value;
    if (listEquals(current.heldKeys, keys)) {
      return;
    }
    _state.value = EmulatedKeyboardState(
      heldKeys: List<PhysicalKeyboardKey>.unmodifiable(keys),
      targetLeds: current.targetLeds,
    );
  }

  /// Releases the resources of the notifier.
  @internal
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _state.dispose();
  }
}
