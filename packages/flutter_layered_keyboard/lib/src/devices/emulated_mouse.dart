import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

/// A button of an emulated mouse, in HID button-bit order.
enum MouseButton {
  /// The primary button, the left one on a right-handed mouse.
  left,

  /// The secondary button, the right one on a right-handed mouse.
  right,

  /// The middle button, usually the wheel click.
  middle,

  /// The back button.
  back,

  /// The forward button.
  forward,
}

/// Settings for the emulated mouse.
@immutable
class EmulatedMouseConfig {
  /// Creates mouse settings.
  ///
  /// [buttons] is the number of buttons the device has, from 3 to 5, in HID
  /// order: left, right and middle, then back and forward. [countsPerPixel] is
  /// the pointer resolution: motion in logical pixels is multiplied by it
  /// before it reaches the device.
  const EmulatedMouseConfig({
    this.buttons = 3,
    this.hasHorizontalWheel = false,
    this.countsPerPixel = 1,
  }) : assert(buttons >= 3 && buttons <= 5, 'buttons must be 3 to 5.'),
       assert(countsPerPixel > 0, 'countsPerPixel must be positive.');

  /// How many buttons the device has, from 3 to 5.
  final int buttons;

  /// Whether the wheel can also tilt sideways.
  final bool hasHorizontalWheel;

  /// Pointer counts per logical pixel.
  ///
  /// Motion from an input source is in logical pixels; the device reports
  /// counts, so it multiplies by this.
  final double countsPerPixel;

  /// Whether this mouse has [button].
  bool supports(MouseButton button) => button.index < buttons;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedMouseConfig &&
          other.buttons == buttons &&
          other.hasHorizontalWheel == hasHorizontalWheel &&
          other.countsPerPixel == countsPerPixel;

  @override
  int get hashCode => Object.hash(buttons, hasHorizontalWheel, countsPerPixel);
}

/// An immutable snapshot of the emulated mouse.
@immutable
class EmulatedMouseState {
  /// Creates a snapshot with [buttons] held.
  const EmulatedMouseState({required this.buttons});

  /// The held buttons in press order, without duplicates.
  final List<MouseButton> buttons;

  /// Whether [button] is held.
  bool isHeld(MouseButton button) => buttons.contains(button);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedMouseState &&
          const ListEquality<MouseButton>().equals(other.buttons, buttons);

  @override
  int get hashCode => Object.hashAll(buttons);

  @override
  String toString() => 'EmulatedMouseState(buttons: $buttons)';
}

/// The emulated mouse device.
///
/// Read the current snapshot through [state]. Presses, motion and wheel come
/// from an `EmulatedInputSource`.
class EmulatedMouse {
  /// Creates the mouse for an `EmulatedDevices`.
  @internal
  EmulatedMouse({this.config = const EmulatedMouseConfig()});

  /// The settings of this mouse.
  final EmulatedMouseConfig config;

  final ValueNotifier<EmulatedMouseState> _state = ValueNotifier(
    const EmulatedMouseState(buttons: []),
  );

  /// The current snapshot, which notifies listeners when it changes.
  ValueListenable<EmulatedMouseState> get state => _state;

  /// Replaces the held buttons, in press order.
  @internal
  void updateButtons(List<MouseButton> buttons) {
    final current = _state.value;
    if (const ListEquality<MouseButton>().equals(current.buttons, buttons)) {
      return;
    }
    _state.value = EmulatedMouseState(
      buttons: List<MouseButton>.unmodifiable(buttons),
    );
  }

  /// Releases the resources of the notifier.
  @internal
  void dispose() => _state.dispose();
}
