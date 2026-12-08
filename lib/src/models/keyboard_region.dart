import 'package:flutter/foundation.dart';

import 'keyboard_action.dart';

/// Behaviour bound to a region slot of a layer.
///
/// A layer maps region ids to regions with `KeyboardLayer.regions`. A region
/// slot without a binding is inert: it draws nothing and takes no touches.
///
/// The hierarchy is sealed, so a host switch over a region's kind can cover
/// every kind there is, and new kinds such as a joystick are added as new
/// subtypes.
@immutable
sealed class KeyboardRegion {
  /// Creates a region with an optional spoken [semanticLabel].
  const KeyboardRegion({this.semanticLabel});

  /// The spoken label of the region, or null to use the kind's default.
  final String? semanticLabel;

  /// The spoken label used when [semanticLabel] is null.
  String get defaultSemanticLabel;
}

/// A region that reports pointer movement, taps and two-finger scrolling.
///
/// Its events are trackpad region events, so a host can map it to a mouse, a
/// remote control or a cursor.
final class TrackpadRegion extends KeyboardRegion {
  /// Creates a trackpad region.
  ///
  /// [semanticLabel] overrides the default spoken label, "Trackpad".
  const TrackpadRegion({super.semanticLabel});

  @override
  String get defaultSemanticLabel => 'Trackpad';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadRegion && other.semanticLabel == semanticLabel;

  @override
  int get hashCode => Object.hash(TrackpadRegion, semanticLabel);

  @override
  String toString() => semanticLabel == null
      ? 'TrackpadRegion()'
      : 'TrackpadRegion(semanticLabel: $semanticLabel)';
}

/// A region that reports a stick vector, like a joystick.
///
/// The vector points from the region's centre to the finger. It is normalised
/// so that the edge of the region's inscribed circle is length 1, and it is
/// clamped to that length. A finger inside [deadZone] reports no vector.
///
/// Its events are joystick region events: a host moves a cursor, a game
/// character or a remote-control pointer with them.
final class JoystickRegion extends KeyboardRegion {
  /// Creates a joystick region.
  ///
  /// [deadZone] is the fraction of the inscribed radius, from 0 to 1, in which
  /// the stick rests at zero. [semanticLabel] overrides the default spoken
  /// label, "Joystick".
  const JoystickRegion({this.deadZone = 0.15, super.semanticLabel})
    : assert(
        deadZone >= 0 && deadZone <= 1,
        'deadZone must be between 0 and 1.',
      );

  /// The fraction of the inscribed radius where the stick stays at zero.
  final double deadZone;

  @override
  String get defaultSemanticLabel => 'Joystick';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JoystickRegion &&
          other.deadZone == deadZone &&
          other.semanticLabel == semanticLabel;

  @override
  int get hashCode => Object.hash(JoystickRegion, deadZone, semanticLabel);

  @override
  String toString() =>
      'JoystickRegion(deadZone: $deadZone'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// A small stick that types arrows while held, like a ThinkPad's pointing
/// stick.
///
/// It is meant to sit between keys on a `CanvasNode`. While a finger holds it,
/// the keyboard dims and a round arrow pad is drawn around the finger's down
/// position. The pad never takes touches.
///
/// The direction is the 4-way sector of the finger's offset from its down
/// position: up, down, left or right. Outside [deadZone] the arrow repeats, and
/// the repeat gets faster with the distance from [slowDistance] to
/// [fastDistance], from [slowInterval] down to [fastInterval]. Distances are in
/// logical pixels and are multiplied by the keyboard's scale factor.
///
/// It types the arrow keys through the controller, so a focused text field
/// moves its cursor and focus traversal works without host code.
final class PointingStickRegion extends KeyboardRegion {
  /// Creates a pointing stick region.
  ///
  /// [semanticLabel] overrides the default spoken label, "Pointing stick".
  const PointingStickRegion({
    this.deadZone = 4,
    this.slowInterval = const Duration(milliseconds: 350),
    this.fastInterval = const Duration(milliseconds: 40),
    this.slowDistance = 8,
    this.fastDistance = 60,
    super.semanticLabel,
  }) : assert(deadZone >= 0, 'deadZone must not be negative.'),
       assert(slowDistance >= 0, 'slowDistance must not be negative.'),
       assert(
         fastDistance > slowDistance,
         'fastDistance must be greater than slowDistance.',
       );

  /// The distance in logical pixels where a direction still does nothing.
  final double deadZone;

  /// The gap between repeats just past the dead zone.
  final Duration slowInterval;

  /// The shortest gap between repeats, at [fastDistance] and beyond.
  final Duration fastInterval;

  /// The distance where repeats start, before scaling.
  final double slowDistance;

  /// The distance where repeats reach [fastInterval], before scaling.
  final double fastDistance;

  @override
  String get defaultSemanticLabel => 'Pointing stick';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PointingStickRegion &&
          other.deadZone == deadZone &&
          other.slowInterval == slowInterval &&
          other.fastInterval == fastInterval &&
          other.slowDistance == slowDistance &&
          other.fastDistance == fastDistance &&
          other.semanticLabel == semanticLabel;

  @override
  int get hashCode => Object.hash(
    PointingStickRegion,
    deadZone,
    slowInterval,
    fastInterval,
    slowDistance,
    fastDistance,
    semanticLabel,
  );

  @override
  String toString() =>
      'PointingStickRegion(deadZone: $deadZone, slowInterval: $slowInterval, '
      'fastInterval: $fastInterval, slowDistance: $slowDistance, '
      'fastDistance: $fastDistance'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// A region split into up, down, left and right sectors, with an optional
/// centre button.
///
/// Pressing a sector types its arrow and repeats it with the keyboard's key
/// repeat timing. Sliding into another sector switches the arrow at once, and
/// sliding into the centre stops repeating. With [centerAction], releasing
/// inside the centre taps it once.
final class DPadRegion extends KeyboardRegion {
  /// Creates a D-pad region.
  ///
  /// [centerRadius] is the fraction of the inscribed radius that belongs to
  /// the centre button, from 0 to 1. [centerAction] is what that button does,
  /// such as [KeyboardAction.enter]; without it there is no centre button.
  /// [semanticLabel] overrides the default spoken label, "D-pad".
  const DPadRegion({
    this.centerAction,
    this.centerRadius = 0.3,
    super.semanticLabel,
  }) : assert(
         centerRadius >= 0 && centerRadius <= 1,
         'centerRadius must be between 0 and 1.',
       );

  /// What the centre button does, or null for no centre button.
  final KeyboardAction? centerAction;

  /// The fraction of the inscribed radius that belongs to the centre button.
  final double centerRadius;

  @override
  String get defaultSemanticLabel => 'D-pad';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DPadRegion &&
          other.centerAction == centerAction &&
          other.centerRadius == centerRadius &&
          other.semanticLabel == semanticLabel;

  @override
  int get hashCode =>
      Object.hash(DPadRegion, centerAction, centerRadius, semanticLabel);

  @override
  String toString() =>
      'DPadRegion(centerAction: $centerAction, centerRadius: $centerRadius'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}
