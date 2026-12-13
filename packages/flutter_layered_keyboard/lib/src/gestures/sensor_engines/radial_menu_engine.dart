import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/scheduler.dart';

import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/radial_menu_item.dart';
import '../../models/sensor_binding.dart';
import '../../popup/radial_menu_geometry.dart';
import 'region_contact.dart';
import 'sensor_engine.dart';

/// An arc of actions that a flick, drag or hold opens.
final class RadialMenuEngine extends SensorEngine {
  /// Creates a radial menu engine for [sensor].
  RadialMenuEngine({
    required super.sensorId,
    required super.controller,
    required super.runtime,
    required RadialMenuSensor super.sensor,
  });

  RadialMenuSensor get _sensor => sensor as RadialMenuSensor;

  /// The items of this touch. An open menu keeps them on another layer.
  List<RadialMenuItem> get items => switch (binding) {
    RadialMenuBinding(:final items) => items,
    _ => const [],
  };

  Offset? _downPosition;
  Offset? _pointerPosition;
  Timer? _holdTimer;
  bool _isOpen = false;
  int _highlightedIndex = -1;
  bool _isDimmed = false;
  int? _primaryPointer;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _downPosition = contact.globalPosition;
    _pointerPosition = contact.globalPosition;
    _holdTimer = Timer(environment.longPressDuration, () {
      _holdTimer = null;
      if (!isSequenceActive || _isOpen) return;
      _open();
      notifyListeners();
    });
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final down = _downPosition;
    if (down == null) return;
    _pointerPosition = contact.globalPosition;
    if (!_isOpen) {
      final threshold = _sensor.openThreshold * environment.scaleFactor;
      if ((contact.globalPosition - down).distance < threshold) return;
      _open();
      // The first item under the finger belongs to opening, not to a move.
      _updateHighlight(giveFeedback: false);
    } else {
      _updateHighlight();
    }
  }

  void _open() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_isOpen) return;
    // Without items there is nothing to choose, so the menu stays closed.
    if (items.isEmpty) return;
    _isOpen = true;
    if (!_isDimmed) {
      _isDimmed = true;
      runtime.incrementDimmedPopupCount();
    }
    _performFeedback(KeyboardFeedbackType.longPress, _menuBinding());
  }

  KeyBinding _menuBinding() => KeyBinding(
    action: const KeyboardAction.noop(),
    label: sensor.semanticLabel ?? sensor.defaultSemanticLabel,
  );

  KeyBinding _bindingFor(RadialMenuItem item) => KeyBinding(
    action: item.action,
    label: item.label,
    icon: item.icon,
    semanticLabel: item.semanticLabel,
  );

  void _updateHighlight({bool giveFeedback = true}) {
    final sensor = _sensor;
    final position = _pointerPosition;
    final down = _downPosition;
    if (!_isOpen || position == null || down == null) return;
    final scale = environment.scaleFactor;
    final geometry = RadialMenuGeometry(
      downPosition: down,
      hostRect: environment.hostRect,
      topInset: environment.hostTopInset,
      itemCount: items.length,
      sweepAngle: sensor.sweepAngle,
      radius: sensor.radius * scale,
      itemSize: RadialMenuGeometry.itemSizeFor(scale),
    );
    final index = geometry.highlightedIndex(
      position,
      deadZone: sensor.deadZone * scale,
    );
    if (index == _highlightedIndex) return;
    _highlightedIndex = index;
    if (giveFeedback && index >= 0) {
      _performFeedback(
        KeyboardFeedbackType.alternateHover,
        _bindingFor(items[index]),
      );
    }
  }

  void _performFeedback(KeyboardFeedbackType type, KeyBinding key) {
    feedback.perform(KeyboardFeedbackEvent(type, key: key));
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    if (_isOpen && _highlightedIndex >= 0 && _highlightedIndex < items.length) {
      final binding = _bindingFor(items[_highlightedIndex]);
      runtime.tapBindingForOutput(binding);
      _performFeedback(KeyboardFeedbackType.press, binding);
    }
    _close();
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _close();
  }

  @override
  void onSequenceEnd() {
    _close();
    _downPosition = null;
    _pointerPosition = null;
    _primaryPointer = null;
  }

  @override
  void onDetach() {
    _close();
  }

  @override
  void onDispose() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _releaseDim();
  }

  void _close() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _isOpen = false;
    _highlightedIndex = -1;
    _releaseDim();
  }

  void _releaseDim() {
    if (!_isDimmed) return;
    _isDimmed = false;
    // A region can be removed while the tree is locked, so the count is
    // released after the frame, as an alternates popup does.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => runtime.decrementDimmedPopupCount(),
    );
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    downPosition: _downPosition,
    isRadialMenuOpen: _isOpen,
    highlightedRadialItem: _highlightedIndex,
  );
}
