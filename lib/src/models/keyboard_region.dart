import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'keyboard_action.dart';
import 'radial_menu_item.dart';

/// What happens to a touch that is already on a region when its layer changes.
///
/// The held region's own setting decides, so a region that wants the new layer
/// to take over declares [handOver] itself.
enum RegionLayerChange {
  /// The touch keeps the engine and binding it started with until its last
  /// finger lifts, also when the region slot is gone from the new layout.
  keepUntilLift,

  /// The old engine ends cleanly and the new layer's binding takes the held
  /// fingers at once.
  handOver,
}

/// Behaviour bound to a region slot of a layer.
///
/// A layer maps region ids to regions with `KeyboardLayer.regions`. A region
/// slot without a binding is inert: it draws nothing and takes no touches.
/// [KeyboardRegion.transparent] falls through to the same region id of the
/// next lower active layer.
///
/// The hierarchy is sealed, so a host switch over a region's kind can cover
/// every kind there is, and new kinds such as a joystick are added as new
/// subtypes.
@immutable
sealed class KeyboardRegion {
  /// Creates a region with an optional spoken [semanticLabel].
  const KeyboardRegion({
    this.semanticLabel,
    this.layerChange = RegionLayerChange.keepUntilLift,
  });

  /// A region that falls through to the same region id of the next lower
  /// active layer.
  ///
  /// It is the region counterpart of `KeyBinding.transparent`. A slot whose
  /// lower layers have no binding stays inert.
  const factory KeyboardRegion.transparent({String? semanticLabel}) =
      TransparentRegion;

  /// The spoken label of the region, or null to use the kind's default.
  final String? semanticLabel;

  /// What a held touch on this region does when its layer changes.
  final RegionLayerChange layerChange;

  /// The spoken label used when [semanticLabel] is null.
  String get defaultSemanticLabel;

  /// Checks the region's own options, as a keymap does when it validates.
  ///
  /// Throws an [ArgumentError] when an option is out of range. The default
  /// checks nothing, since most kinds have no options.
  void validate() {}
}

/// A region that falls through to the binding of a lower layer.
///
/// It is never shown or touched itself: the controller resolves it to the
/// binding of the same region id in the next lower active layer, if there is
/// one.
final class TransparentRegion extends KeyboardRegion {
  /// Creates a transparent region.
  const TransparentRegion({super.semanticLabel, super.layerChange});

  @override
  String get defaultSemanticLabel => 'Transparent';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransparentRegion &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode =>
      Object.hash(TransparentRegion, semanticLabel, layerChange);

  @override
  String toString() =>
      'TransparentRegion(layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// A region that reports pointer movement, taps and two-finger scrolling.
///
/// Its events are trackpad region events, so a host can map it to a mouse, a
/// remote control or a cursor.
final class TrackpadRegion extends KeyboardRegion {
  /// Creates a trackpad region.
  ///
  /// [semanticLabel] overrides the default spoken label, "Trackpad".
  /// [layerChange] decides what a held touch does when its layer changes.
  const TrackpadRegion({super.semanticLabel, super.layerChange});

  @override
  String get defaultSemanticLabel => 'Trackpad';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadRegion &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(TrackpadRegion, semanticLabel, layerChange);

  @override
  String toString() =>
      'TrackpadRegion(layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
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
  const JoystickRegion({
    this.deadZone = 0.15,
    super.semanticLabel,
    super.layerChange,
  }) : assert(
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
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode =>
      Object.hash(JoystickRegion, deadZone, semanticLabel, layerChange);

  @override
  String toString() =>
      'JoystickRegion(deadZone: $deadZone, layerChange: $layerChange'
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
    super.layerChange,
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
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    PointingStickRegion,
    deadZone,
    slowInterval,
    fastInterval,
    slowDistance,
    fastDistance,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'PointingStickRegion(deadZone: $deadZone, slowInterval: $slowInterval, '
      'fastInterval: $fastInterval, slowDistance: $slowDistance, '
      'fastDistance: $fastDistance, layerChange: $layerChange'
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
    super.layerChange,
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
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    DPadRegion,
    centerAction,
    centerRadius,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'DPadRegion(centerAction: $centerAction, centerRadius: $centerRadius, '
      'layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// A region whose flick, drag or hold opens an arc of actions.
///
/// A finger that moves past [openThreshold] from its down position, or that
/// stays for the keyboard's long-press duration, opens the menu. Its items are
/// placed on an arc around the down position, spanning [sweepAngle] and
/// [radius] away. The arc opens upward by default, so it fits above a
/// bottom-edge keyboard, and flips down when there is more room below.
///
/// Sliding toward an item highlights it by angle, once the finger is farther
/// than [deadZone] from the centre. Lifting on a highlighted item runs its
/// action through the controller exactly like a key tap; lifting in the centre
/// or with nothing highlighted cancels. While the menu is open the keyboard
/// dims, and the menu draws above the keys without taking touches.
///
/// Distances are in logical pixels and are multiplied by the keyboard's scale
/// factor. A screen reader can trigger every item through custom actions, and
/// the region takes no focus.
final class RadialMenuRegion extends KeyboardRegion {
  /// Creates a radial menu region with [items].
  ///
  /// [items] holds from one to [maxItems] choices; a keymap rejects anything
  /// else when it validates. [sweepAngle] is the angle of the arc in radians, a
  /// half circle by default. [radius] is the distance of the item centres from
  /// the finger's down position, [deadZone] the distance within which nothing
  /// is highlighted, and [openThreshold] the movement that opens the menu.
  /// [semanticLabel] overrides the default spoken label, "Radial menu".
  const RadialMenuRegion({
    required this.items,
    this.sweepAngle = math.pi,
    this.radius = 96,
    this.deadZone = 16,
    this.openThreshold = 12,
    super.semanticLabel,
    super.layerChange,
  }) : assert(
         sweepAngle > 0 && sweepAngle <= 2 * math.pi,
         'sweepAngle must be in (0, 2 * pi].',
       ),
       assert(
         radius > 0 && radius < double.infinity,
         'radius must be finite and greater than zero.',
       ),
       assert(
         deadZone >= 0 && deadZone < double.infinity,
         'deadZone must be finite and not negative.',
       ),
       assert(
         openThreshold >= 0 && openThreshold < double.infinity,
         'openThreshold must be finite and not negative.',
       );

  /// The most items one radial menu holds.
  static const int maxItems = 8;

  /// The choices of the menu, in arc order.
  final List<RadialMenuItem> items;

  /// The angle of the arc in radians.
  final double sweepAngle;

  /// The distance of the item centres from the down position, before scaling.
  final double radius;

  /// The distance from the centre within which nothing is highlighted, before
  /// scaling.
  final double deadZone;

  /// How far the finger must move to open the menu, before scaling.
  final double openThreshold;

  @override
  String get defaultSemanticLabel => 'Radial menu';

  @override
  void validate() {
    if (items.isEmpty || items.length > maxItems) {
      throw ArgumentError.value(
        items.length,
        'RadialMenuRegion.items',
        'A radial menu needs 1 to $maxItems items',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadialMenuRegion &&
          listEquals(other.items, items) &&
          other.sweepAngle == sweepAngle &&
          other.radius == radius &&
          other.deadZone == deadZone &&
          other.openThreshold == openThreshold &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    RadialMenuRegion,
    Object.hashAll(items),
    sweepAngle,
    radius,
    deadZone,
    openThreshold,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'RadialMenuRegion(items: $items, sweepAngle: $sweepAngle, '
      'radius: $radius, deadZone: $deadZone, openThreshold: $openThreshold, '
      'layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}
