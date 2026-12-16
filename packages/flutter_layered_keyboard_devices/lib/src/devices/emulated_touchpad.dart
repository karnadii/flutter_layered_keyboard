import 'package:flutter/foundation.dart';

import 'emulated_device_event.dart';
import 'emulation_time.dart';

/// Settings for the emulated touchpad, as a digitizer declares them at
/// connect time.
///
/// Flutter exposes no physical DPI, so the app supplies the size in
/// millimetres.
@immutable
class EmulatedTouchpadConfig {
  /// Creates touchpad settings.
  ///
  /// [maxContacts] is from 1 to 10. A clickpad has its buttons under the pad.
  const EmulatedTouchpadConfig({
    required this.widthMm,
    required this.heightMm,
    this.maxContacts = 5,
    this.isClickpad = false,
  }) : assert(
         widthMm > 0 && widthMm < double.infinity,
         'widthMm must be finite and positive.',
       ),
       assert(
         heightMm > 0 && heightMm < double.infinity,
         'heightMm must be finite and positive.',
       ),
       assert(
         maxContacts >= 1 && maxContacts <= 10,
         'maxContacts must be 1 to 10.',
       );

  /// The width of the active area in millimetres.
  final double widthMm;

  /// The height of the active area in millimetres.
  final double heightMm;

  /// How many contacts the digitizer reports at once, from 1 to 10.
  final int maxContacts;

  /// Whether the buttons are under the pad instead of beside it.
  final bool isClickpad;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedTouchpadConfig &&
          other.widthMm == widthMm &&
          other.heightMm == heightMm &&
          other.maxContacts == maxContacts &&
          other.isClickpad == isClickpad;

  @override
  int get hashCode => Object.hash(widthMm, heightMm, maxContacts, isClickpad);
}

/// One contact in a touchpad frame.
@immutable
class TouchpadContact {
  /// Creates a contact.
  const TouchpadContact({
    required this.id,
    required this.isTouching,
    required this.isConfident,
    required this.x,
    required this.y,
    this.pressure,
    this.radius,
  });

  /// The slot id, from 0 to the touchpad's maximum contacts minus one.
  ///
  /// Slots are recycled: the lowest free one is used for a new contact.
  final int id;

  /// Whether the finger still touches the pad.
  ///
  /// The last frame of a contact has this false.
  final bool isTouching;

  /// Whether the position is trustworthy.
  ///
  /// False on the last frame of a cancelled contact, so a host aborts a
  /// pending tap.
  final bool isConfident;

  /// The horizontal position, normalised from 0 to 1.
  final double x;

  /// The vertical position, normalised from 0 to 1.
  final double y;

  /// The finger pressure, when the platform reports a real range.
  final double? pressure;

  /// The contact radius, when the platform reports one.
  final double? radius;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadContact &&
          other.id == id &&
          other.isTouching == isTouching &&
          other.isConfident == isConfident &&
          other.x == x &&
          other.y == y &&
          other.pressure == pressure &&
          other.radius == radius;

  @override
  int get hashCode =>
      Object.hash(id, isTouching, isConfident, x, y, pressure, radius);

  @override
  String toString() =>
      'TouchpadContact(id: $id, touching: $isTouching, '
      'confident: $isConfident, x: $x, y: $y, pressure: $pressure, '
      'radius: $radius)';
}

/// An immutable snapshot of the emulated touchpad.
@immutable
class EmulatedTouchpadState {
  /// Creates a snapshot.
  const EmulatedTouchpadState({
    required this.contacts,
    required this.isButtonPressed,
  });

  /// The contacts on the pad, ordered by slot id.
  final List<TouchpadContact> contacts;

  /// Whether the touchpad button is pressed.
  final bool isButtonPressed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedTouchpadState &&
          listEquals(other.contacts, contacts) &&
          other.isButtonPressed == isButtonPressed;

  @override
  int get hashCode => Object.hash(Object.hashAll(contacts), isButtonPressed);

  @override
  String toString() =>
      'EmulatedTouchpadState(contacts: $contacts, '
      'isButtonPressed: $isButtonPressed)';
}

/// The emulated touchpad device, reporting multi-touch digitizer frames.
///
/// Read the current snapshot through [state]; frames are emitted as
/// `TouchpadFrameEvent`s. Contacts come from an `EmulatedInputSource`, which
/// names them by its own pointer id and maps them to the recycled slots here.
class EmulatedTouchpad {
  /// Creates the touchpad for an `EmulatedDevices`.
  @internal
  EmulatedTouchpad({
    required this.clock,
    required this.emitFrame,
    this.config = const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
  });

  /// The settings of this touchpad.
  final EmulatedTouchpadConfig config;

  /// The clock that stamps [TouchpadFrameEvent.scanTime].
  final EmulationClock clock;

  /// Where frames go.
  final void Function(TouchpadFrameEvent frame) emitFrame;

  final Map<int, TouchpadContact> _contacts = {};
  final ValueNotifier<EmulatedTouchpadState> _state = ValueNotifier(
    const EmulatedTouchpadState(contacts: [], isButtonPressed: false),
  );
  bool _isButtonPressed = false;
  bool _isDisposed = false;

  /// The current snapshot, which notifies listeners when it changes.
  ValueListenable<EmulatedTouchpadState> get state => _state;

  /// Starts a contact and returns its slot id, or null when the pad is full.
  ///
  /// [x] and [y] are clamped from 0 to 1.
  @internal
  int? beginContact({
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    if (_isDisposed || !x.isFinite || !y.isFinite) return null;
    final slot = _lowestFreeSlot();
    if (slot == null) return null;
    _contacts[slot] = TouchpadContact(
      id: slot,
      isTouching: true,
      isConfident: true,
      x: _normalise(x),
      y: _normalise(y),
      pressure: _finiteOrNull(pressure),
      radius: _finiteOrNull(radius),
    );
    _emitFrame();
    return slot;
  }

  /// Moves an existing contact.
  ///
  /// Omitted [pressure] and [radius] keep their previous value. Unknown slots
  /// do nothing.
  @internal
  void moveContact(
    int slot, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    if (_isDisposed || !x.isFinite || !y.isFinite) return;
    final contact = _contacts[slot];
    if (contact == null) return;
    _contacts[slot] = TouchpadContact(
      id: slot,
      isTouching: true,
      isConfident: true,
      x: _normalise(x),
      y: _normalise(y),
      pressure: _finiteOrNull(pressure) ?? contact.pressure,
      radius: _finiteOrNull(radius) ?? contact.radius,
    );
    _emitFrame();
  }

  /// Ends a contact with one last frame where it is not touching.
  ///
  /// A cancel frame also has `isConfident: false`. The slot is free again
  /// afterwards. Unknown slots do nothing.
  @internal
  void endContact(int slot, {required bool isCancelled}) {
    if (_isDisposed) return;
    final contact = _contacts.remove(slot);
    if (contact == null) return;
    _emitFrame(
      extra: TouchpadContact(
        id: slot,
        isTouching: false,
        isConfident: !isCancelled,
        x: contact.x,
        y: contact.y,
        pressure: contact.pressure,
        radius: contact.radius,
      ),
    );
  }

  /// Sets the touchpad button and emits a frame when it changed.
  @internal
  void setButton(bool isPressed) {
    if (_isDisposed || _isButtonPressed == isPressed) return;
    _isButtonPressed = isPressed;
    _emitFrame();
  }

  /// Ends every contact with a lift frame.
  @internal
  void liftAll() {
    if (_isDisposed) return;
    final slots = _contacts.keys.toList()..sort();
    for (final slot in slots) {
      endContact(slot, isCancelled: false);
    }
  }

  /// Releases the resources of the notifier.
  @internal
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _state.dispose();
  }

  int? _lowestFreeSlot() {
    for (var slot = 0; slot < config.maxContacts; slot++) {
      if (!_contacts.containsKey(slot)) return slot;
    }
    return null;
  }

  void _emitFrame({TouchpadContact? extra}) {
    final contacts = [..._contacts.values, ?extra]
      ..sort((a, b) => a.id.compareTo(b.id));
    final frame = TouchpadFrameEvent(
      scanTime: clock.now,
      contacts: List<TouchpadContact>.unmodifiable(contacts),
      isButtonPressed: _isButtonPressed,
    );
    _state.value = EmulatedTouchpadState(
      contacts: List<TouchpadContact>.unmodifiable(
        _contacts.values.toList()..sort((a, b) => a.id.compareTo(b.id)),
      ),
      isButtonPressed: _isButtonPressed,
    );
    emitFrame(frame);
  }

  static double _normalise(double value) => value.clamp(0.0, 1.0);

  static double? _finiteOrNull(double? value) =>
      value != null && value.isFinite ? value : null;
}
