import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart' show experimental;

import '../../layout/key_shape.dart';
import '../../theme/keyboard_theme.dart';
import 'sensor_engine.dart';

/// What a custom sensor's face is built with.
///
/// The keyboard builds the face of a custom sensor with its `buildFace`
/// instead of a built-in painter, and hands it these details: the
/// sensor's engine, its resolved theme, the shape and size of its slot,
/// and whether it is focused, pressed and disabled.
@experimental
@immutable
final class SensorFaceDetails {
  /// Creates the details of one sensor's face.
  const SensorFaceDetails({
    required this.engine,
    required this.theme,
    required this.shape,
    required this.size,
    required this.isFocused,
    required this.isPressed,
    required this.isDisabled,
  });

  /// The long-lived engine of the sensor, whose visuals a face draws.
  final SensorEngine engine;

  /// The resolved sensor theme of the keyboard.
  final KeyboardSensorTheme theme;

  /// The outline of the slot, or null for a plain rectangle in the
  /// theme's corners.
  final KeyShape? shape;

  /// The size of the face, inside the slot's own inset.
  final Size size;

  /// Whether the sensor has focus under D-pad or remote navigation.
  final bool isFocused;

  /// Whether a finger holds the sensor.
  final bool isPressed;

  /// Whether no active layer binds the sensor, so it does nothing.
  final bool isDisabled;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorFaceDetails &&
          other.engine == engine &&
          other.theme == theme &&
          other.shape == shape &&
          other.size == size &&
          other.isFocused == isFocused &&
          other.isPressed == isPressed &&
          other.isDisabled == isDisabled;

  @override
  int get hashCode =>
      Object.hash(engine, theme, shape, size, isFocused, isPressed, isDisabled);
}
