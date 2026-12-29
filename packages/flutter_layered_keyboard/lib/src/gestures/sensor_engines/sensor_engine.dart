import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' show Axis;
import 'package:meta/meta.dart' show experimental;

import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../../widgets/keyboard_options.dart' show KeyboardBehavior;
import '../sensor_direction.dart';
import 'sensor_contact.dart';
import 'sensor_engine_context.dart';
import 'sensor_key_press.dart';

/// What a held sensor shows, for the widget that draws it.
///
/// An engine exposes the state of its sensor kind through
/// [SensorEngine.visuals]. Fields that a kind does not use keep their
/// defaults.
@experimental
@immutable
final class SensorPressVisuals {
  /// Creates an empty visual state.
  const SensorPressVisuals({
    this.vector = Offset.zero,
    this.direction,
    this.directions = const {},
    this.downPosition,
    this.isCenterPressed = false,
    this.isRadialMenuOpen = false,
    this.highlightedRadialItem = -1,
    this.value = 0,
    this.detentFraction = 0,
    this.travel = 0,
    this.fingers = const {},
    this.stickOrigin,
    this.isThresholdReached = false,
    this.edgeScrollAxis,
  });

  /// The joystick vector, normalised to the inscribed circle and clamped.
  final Offset vector;

  /// The active direction of a directional sensor.
  final SensorDirection? direction;

  /// Every held direction of a directional sensor, for diagonals.
  final Set<SensorDirection> directions;

  /// Where the finger went down, in global coordinates.
  final Offset? downPosition;

  /// Whether the centre button of a D-pad is pressed.
  final bool isCenterPressed;

  /// Whether a radial menu is open for this sequence.
  final bool isRadialMenuOpen;

  /// The radial menu item under the finger, or -1.
  final int highlightedRadialItem;

  /// The value of a trigger or other one-dimensional sensor, from 0 to 1.
  final double value;

  /// Where a wheel sits between detents, from -1 to 1.
  final double detentFraction;

  /// How far a wheel has turned since it was bound, in detents.
  ///
  /// Unlike [detentFraction] it never wraps, so a drawing can turn without
  /// jumping at a detent. Positive is up or right.
  final double travel;

  /// The fingers held on a touchpad, by pointer, in the sensor's coordinates.
  final Map<int, Offset> fingers;

  /// Where a floating stick took its centre, in the sensor's coordinates.
  final Offset? stickOrigin;

  /// Whether a trigger holds its digital button.
  final bool isThresholdReached;

  /// The axis the edge of a touchpad scrolls now, or null.
  final Axis? edgeScrollAxis;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorPressVisuals &&
          other.vector == vector &&
          other.direction == direction &&
          setEquals(other.directions, directions) &&
          other.downPosition == downPosition &&
          other.isCenterPressed == isCenterPressed &&
          other.isRadialMenuOpen == isRadialMenuOpen &&
          other.highlightedRadialItem == highlightedRadialItem &&
          other.value == value &&
          other.detentFraction == detentFraction &&
          other.travel == travel &&
          mapEquals(other.fingers, fingers) &&
          other.stickOrigin == stickOrigin &&
          other.isThresholdReached == isThresholdReached &&
          other.edgeScrollAxis == edgeScrollAxis;

  @override
  int get hashCode => Object.hash(
    vector,
    direction,
    Object.hashAllUnordered(directions),
    downPosition,
    isCenterPressed,
    isRadialMenuOpen,
    highlightedRadialItem,
    value,
    detentFraction,
    travel,
    Object.hashAllUnordered(fingers.values),
    stickOrigin,
    isThresholdReached,
    edgeScrollAxis,
  );
}

/// The widget-level settings a sensor engine works with.
///
/// They are captured at pointer-down and stay with the sequence across layer
/// changes.
@experimental
@immutable
final class SensorEnvironment {
  /// Creates an environment with the keyboard's defaults.
  const SensorEnvironment({
    this.feedback = KeyboardFeedback.none,
    this.scaleFactor = 1,
    this.longPressDuration = KeyboardBehavior.defaultLongPressDuration,
    this.popupRect = Rect.zero,
    this.popupTopInset = 0,
  });

  /// What responds to the sensor's touches.
  final KeyboardFeedback feedback;

  /// The keyboard's scale factor.
  final double scaleFactor;

  /// How long a sensor must be held to count as a long press.
  final Duration longPressDuration;

  /// The popup host's bounds in global coordinates.
  final Rect popupRect;

  /// The top safe-area boundary of [popupRect], in global coordinates.
  final double popupTopInset;
}

/// The long-lived behaviour of one sensor.
///
/// An engine is owned by the controller's sensor engine host and survives
/// touch sequences, widget rebuilds and layer changes. It receives every
/// pointer event of the touches on the sensor. What it drives is in
/// [binding], which depends on the active layers.
///
/// A sensor of a host's own making has an engine like the built-ins: it
/// extends this class, is made with a `SensorEngineContext` by its
/// `CustomSensor.createEngine`, overrides the `onPointer…` and
/// `onSequence…` steps for its touches, reads its binding at each step
/// with [binding] or `context.currentBinding`, presses keys through its
/// switch and the context, and exposes what its face draws with
/// [visuals].
///
/// An engine must run with the context the keyboard passes to
/// `createEngine`. Parts of this base class that press whole bindings
/// ([press], [pressKeyBinding]) reach the keyboard's working state behind
/// that context, so a context made elsewhere — a test double, say — cannot
/// drive them and throws a [StateError] that says so. Everything else works
/// through the [SensorEngineContext] facade: with a context made elsewhere,
/// [binding] falls back to [SensorEngineContext.currentBinding], values fall
/// back to [SensorEngineContext.storedValue] and
/// [SensorEngineContext.storeValue], and [tapPressKey] to
/// [SensorEngineContext.pressKey] and [SensorEngineContext.releaseKey]. A
/// custom engine that only uses the facade works through any context that
/// implements it.
@experimental
abstract base class SensorEngine extends ChangeNotifier {
  /// Creates an engine working through [context], of the sensor the
  /// keymap names `context.sensorId`.
  SensorEngine({required this.context}) {
    if (context is SensorEngineInternals) {
      (context as SensorEngineInternals).attachEngine(this);
    }
  }

  /// What this engine may use from the keyboard, and nothing more.
  final SensorEngineContext context;

  /// The id of the sensor.
  String get sensorId => context.sensorId;

  /// The control this engine runs.
  KeyboardSensor get sensor => context.sensor;

  /// The working state behind [context], for the keyboard's own engines.
  ///
  /// Null for a context made elsewhere, such as a test double: the engine
  /// then works through the [SensorEngineContext] facade alone.
  SensorEngineInternals? get _internals => context is SensorEngineInternals
      ? context as SensorEngineInternals
      : null;

  /// The switch under the sensor.
  ///
  /// Requires the context the keyboard passes; a context made elsewhere has
  /// no switch.
  @protected
  SensorKeyPress get press => sensorEngineInternalsOf(context).keyPress;

  LayerSensorBinding _heldBinding = (binding: null, layerName: null);

  /// What the sensor does now, and which layer says so.
  ///
  /// It follows the active layers. While a finger holds the sensor it only
  /// does when [canSwitch] allows it, and otherwise stays with what
  /// the touch began with.
  LayerSensorBinding get _layerBinding {
    final current = _currentLayerBinding;
    if (!_isSequenceActive) return current;
    if (canSwitch(_heldBinding.binding, current.binding)) {
      _heldBinding = current;
    }
    return _heldBinding;
  }

  /// The binding of this sensor on the active layers now.
  ///
  /// Without the keyboard's working state it is whatever the context says,
  /// with no layer name.
  LayerSensorBinding get _currentLayerBinding =>
      _internals?.layerBindingOf(sensorId) ??
      (binding: context.currentBinding, layerName: null);

  /// What the sensor does now, or null when no active layer says.
  SensorBinding? get binding => _layerBinding.binding;

  /// The name of the layer that says what the sensor does now, or null
  /// when no active layer binds it.
  String? get bindingLayerName => _layerBinding.layerName;

  /// The short text on the sensor, or null for none.
  String? get label => binding?.label ?? sensor.label;

  /// The key that pressing the sensor presses on the active layers, if any.
  KeyBinding? get pressKeyBinding => _internals?.keyOfSensor(sensor);

  /// The value this sensor stands at for [binding], or null.
  ///
  /// Falls back to [SensorEngineContext.storedValue] without the keyboard's
  /// working state.
  @protected
  double? storedValueOf(SensorBinding? binding) =>
      _internals?.storedValueOf(binding) ?? context.storedValue;

  /// Keeps [value] as what this sensor stands at for [binding].
  ///
  /// Falls back to [SensorEngineContext.storeValue] without the keyboard's
  /// working state.
  @protected
  void storeValueOf(SensorBinding? binding, double value) {
    final internals = _internals;
    if (internals != null) {
      internals.storeValueOf(binding, value);
    } else {
      context.storeValue(value);
    }
  }

  (SensorBinding?, KeyBinding?)? _shown;

  /// Shows what the sensor does now, if the layers changed it.
  ///
  /// The host calls it after every controller change.
  @internal
  void syncLayers() {
    final shown = (binding, pressKeyBinding);
    if (shown == _shown) return;
    final isFirst = _shown == null;
    _shown = shown;
    if (!isFirst) notifyListeners();
  }

  /// Whether a held touch may go on with [to] in place of [from].
  ///
  /// The default keeps what the touch began with.
  @protected
  bool canSwitch(SensorBinding? from, SensorBinding? to) => false;

  /// Feedback that names this sensor on every event it sends.
  ///
  /// Engines answer through this, and pass it to [SensorKeyPress] and
  /// `DirectionOutput`, so every event of a touch says which sensor it came
  /// from, a step of a knob as much as the press of the switch under it.
  @protected
  KeyboardFeedback get feedback =>
      _SensorFeedback(environment.feedback, sensorId, sensor);

  /// Taps the sensor's key, if an active layer binds one.
  ///
  /// Through the keyboard's switch when it is there, and through
  /// [SensorEngineContext.pressKey] and [SensorEngineContext.releaseKey]
  /// otherwise.
  void tapPressKey() {
    final internals = _internals;
    if (internals != null) {
      final key = internals.keyOfSensor(sensor);
      if (key != null) internals.keyPress.tap(key, feedback);
      return;
    }
    final keyId = sensor.pressKeyId;
    if (keyId == null) return;
    context.pressKey(keyId);
    context.releaseKey(keyId);
  }

  final Map<int, SensorContact> _contacts = {};
  final Map<int, Offset> _downPositions = {};
  SensorEnvironment _environment = const SensorEnvironment();
  bool _hasDetached = false;
  bool _isSequenceActive = false;
  bool _isDisposed = false;
  int _maxPointers = 0;
  bool _hasMoved = false;

  /// Called by the host after the last contact left.
  @internal
  VoidCallback? onSequenceEnded;

  /// The contacts held now, by pointer.
  Map<int, SensorContact> get contacts => UnmodifiableMapView(_contacts);

  /// The keyboard settings captured at the start of the sequence.
  SensorEnvironment get environment => _environment;

  /// Whether a sequence is running.
  bool get isSequenceActive => _isSequenceActive;

  /// Whether at least one contact is held.
  bool get hasContacts => _contacts.isNotEmpty;

  /// The number of contacts held now.
  int get pointerCount => _contacts.length;

  /// The most contacts held at once in this sequence.
  int get maxPointers => _maxPointers;

  /// Whether any contact moved past the touch slop in this sequence.
  bool get hasMoved => _hasMoved;

  /// Whether the surface went away during this sequence.
  bool get hasDetached => _hasDetached;

  /// Whether the engine was disposed.
  bool get isDisposed => _isDisposed;

  /// What the sensor's surface draws.
  SensorPressVisuals get visuals => const SensorPressVisuals();

  /// Steps the sensor's value up for a screen reader, if it has one.
  void increase() {}

  /// Steps the sensor's value down for a screen reader, if it has one.
  void decrease() {}

  /// Routes a contact that landed on the sensor.
  void down(SensorContact contact, SensorEnvironment environment) {
    if (_isDisposed) return;
    if (_contacts.isEmpty) {
      _environment = environment;
      _hasDetached = false;
      _hasMoved = false;
      _maxPointers = 1;
      _downPositions.clear();
      _internals?.setActiveFeedback(feedback);
      _heldBinding = _currentLayerBinding;
      _isSequenceActive = true;
      _contacts[contact.pointer] = contact;
      _downPositions[contact.pointer] = contact.globalPosition;
      onSequenceStart(contact);
      notifyListeners();
      return;
    }
    if (_contacts.containsKey(contact.pointer)) return;
    _contacts[contact.pointer] = contact;
    _downPositions[contact.pointer] = contact.globalPosition;
    _maxPointers = math.max(_maxPointers, _contacts.length);
    onPointerDown(contact);
    notifyListeners();
  }

  /// Routes a move of a held contact.
  void move(SensorContact contact) {
    if (_isDisposed) return;
    final previous = _contacts[contact.pointer];
    if (previous == null) return;
    final before = visuals;
    _contacts[contact.pointer] = contact;
    final down = _downPositions[contact.pointer];
    if (down != null && (contact.globalPosition - down).distance > kTouchSlop) {
      _hasMoved = true;
    }
    onPointerMove(contact, previous);
    if (visuals != before) notifyListeners();
  }

  /// Routes a lift of a held contact.
  void up(SensorContact contact) {
    if (_isDisposed || !_contacts.containsKey(contact.pointer)) return;
    final isLast = _contacts.length == 1;
    _contacts.remove(contact.pointer);
    _downPositions.remove(contact.pointer);
    onPointerUp(contact, isLast: isLast);
    if (isLast) {
      _endSequence();
    } else {
      notifyListeners();
    }
  }

  /// Routes a cancel of a held contact.
  void cancel(SensorContact contact) {
    if (_isDisposed || !_contacts.containsKey(contact.pointer)) return;
    final isLast = _contacts.length == 1;
    _contacts.remove(contact.pointer);
    _downPositions.remove(contact.pointer);
    onPointerCancel(contact, isLast: isLast);
    if (isLast) {
      _endSequence();
    } else {
      notifyListeners();
    }
  }

  /// Ends the sequence cleanly, as a keyboard that goes away does.
  ///
  /// The kind emits its normal end: a touch end, a stick back to zero and a
  /// stopped repeat. It is safe to call when no sequence runs.
  void finish() {
    if (_isDisposed || !_isSequenceActive) return;
    onSequenceEnd();
    _internals?.setActiveFeedback(KeyboardFeedback.none);
    _contacts.clear();
    _downPositions.clear();
    _isSequenceActive = false;
    notifyListeners();
    onSequenceEnded?.call();
  }

  void _endSequence() {
    onSequenceEnd();
    _internals?.setActiveFeedback(KeyboardFeedback.none);
    _isSequenceActive = false;
    notifyListeners();
    onSequenceEnded?.call();
  }

  /// The sensor widget went away; the engine keeps its contacts and binding.
  ///
  /// A kind only releases what a widget shows, such as a dim or a repeat
  /// timer. The sequence continues and [attach] resumes it.
  @internal
  void detach() {
    if (_isDisposed || !_isSequenceActive) return;
    _hasDetached = true;
    final before = visuals;
    onDetach();
    if (visuals != before) notifyListeners();
  }

  /// A sensor widget shows this engine again.
  ///
  /// A surface that comes back continues the same sequence, so a tap is still
  /// a tap when the finger never moved.
  @internal
  void attach() {
    if (_isDisposed || !_isSequenceActive) return;
    _hasDetached = false;
    final before = visuals;
    onAttach();
    if (visuals != before) notifyListeners();
  }

  /// Called when the first contact of a sequence lands.
  @protected
  void onSequenceStart(SensorContact contact) {}

  /// Called when another contact of the sequence lands.
  @protected
  void onPointerDown(SensorContact contact) {}

  /// Called for a move of a held contact.
  @protected
  void onPointerMove(SensorContact contact, SensorContact previous) {}

  /// Called for a lift of a held contact.
  ///
  /// [isLast] is true when no other contact is held.
  @protected
  void onPointerUp(SensorContact contact, {required bool isLast}) {}

  /// Called for a cancel of a held contact.
  ///
  /// [isLast] is true when no other contact is held.
  @protected
  void onPointerCancel(SensorContact contact, {required bool isLast}) {}

  /// Called when the sequence ends, after its last lift or cancel, or on
  /// [finish].
  @protected
  void onSequenceEnd() {}

  /// Called when the surface goes away during a sequence.
  @protected
  void onDetach() {}

  /// Called when a surface shows the engine again.
  @protected
  void onAttach() {}

  /// Releases every device output held outside a normal sequence end.
  ///
  /// The keyboard calls it when the app is paused or hidden, so no button or
  /// axis stays down on the other side of an emulated connection. It is safe
  /// to call at any time.
  @mustCallSuper
  void releaseAll() => _internals?.keyPress.cancel();

  /// Called once from [dispose], for timers and other resources.
  @protected
  void onDispose() {}

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _internals?.keyPress.cancel();
    onDispose();
    super.dispose();
  }
}

/// The keyboard's own reach into a [SensorEngine], for the built-in
/// engines and the engine host.
///
/// This extension is not exported from `sensor_kit.dart`: engines of a
/// host's own making work through [SensorEngine.binding],
/// [SensorEngine.bindingLayerName] and [SensorEngineContext] alone.
extension SensorEngineInternal on SensorEngine {
  /// The working state behind the engine's context.
  SensorEngineInternals get internals => sensorEngineInternalsOf(context);

  /// What the sensor does now, and which layer says so.
  LayerSensorBinding get layerBinding => _layerBinding;

  /// Wires the engine's switch so its going down interrupts other
  /// hold-taps.
  void wirePressInterrupts(void Function()? onDown) {
    _internals?.keyPress.onDown = onDown;
  }

  /// Activates the engine's undecided hold-preferred hold-tap, if any.
  bool tryActivatePressHoldTap() =>
      _internals?.keyPress.tryActivateHoldTapOnInterrupt() ?? false;
}

/// Fills in the sensor on every event, and compares by what it wraps.
class _SensorFeedback implements KeyboardFeedback {
  const _SensorFeedback(this._wrapped, this.sensorId, this.sensor);

  final KeyboardFeedback _wrapped;

  /// The id of the sensor.
  final String sensorId;

  /// The sensor.
  final KeyboardSensor sensor;

  @override
  void perform(KeyboardFeedbackEvent event) {
    _wrapped.perform(event.copyWith(sensorId: sensorId, sensor: sensor));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SensorFeedback &&
          other._wrapped == _wrapped &&
          other.sensorId == sensorId &&
          other.sensor == sensor;

  @override
  int get hashCode => Object.hash(_wrapped, sensorId, sensor);
}
