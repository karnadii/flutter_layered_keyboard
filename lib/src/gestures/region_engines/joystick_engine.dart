import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../../models/keyboard_region.dart';
import '../../models/keyboard_region_event.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// A vector from the region's centre, reported as joystick events.
final class JoystickEngine extends RegionEngine {
  /// Creates a joystick engine for [region].
  JoystickEngine({
    required super.regionId,
    required super.controller,
    required JoystickRegion super.region,
  });

  Offset _vector = Offset.zero;
  int? _primaryPointer;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _vector = Offset.zero;
    _report(_vectorAt(contact));
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    // The first finger steers; another finger on the region does not move it.
    if (contact.pointer != _primaryPointer) return;
    _report(_vectorAt(contact));
  }

  @override
  void onSequenceEnd() {
    _report(Offset.zero);
    _primaryPointer = null;
  }

  Offset _vectorAt(RegionContact contact) {
    final bounds = contact.regionRect;
    final radius = math.min(bounds.width, bounds.height) / 2;
    if (radius <= 0) return Offset.zero;
    var vector = (contact.globalPosition - bounds.center) / radius;
    final length = vector.distance;
    final deadZone = switch (region) {
      JoystickRegion(:final deadZone) => deadZone,
      _ => 0.0,
    };
    if (length <= deadZone) return Offset.zero;
    if (length > 1) vector = vector / length;
    return vector;
  }

  void _report(Offset vector) {
    if (vector == _vector) return;
    _vector = vector;
    controller.emitRegionEvent(
      JoystickMoveEvent(regionId: regionId, vector: vector),
    );
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(vector: _vector);
}
