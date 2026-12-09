import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;

import '../devices/emulated_gamepad.dart';
import '../devices/engines/hat_switch_composer.dart';
import '../devices/engines/stick_response.dart';
import '../devices/engines/trigger_threshold.dart';
import '../devices/engines/wheel_detents.dart';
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

/// Where a stick takes its centre.
enum StickOrigin {
  /// The centre of the region.
  fixed,

  /// The point where the finger went down.
  floating,
}

/// How an arrow output repeats while it is held.
enum ArrowRepeat {
  /// Holds the arrow keys down in emulated-device output and lets the host
  /// repeat them. In text output it repeats them itself.
  hold,

  /// Taps and repeats through the controller instead of holding the keys.
  ///
  /// In text output it repeats like the D-pad always has.
  pulsed,
}

/// What a stick output moves.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class StickOutput {
  /// Creates a stick output.
  const StickOutput();

  /// The left stick of the gamepad.
  const factory StickOutput.leftStick() = LeftStickOutput;

  /// The right stick of the gamepad.
  const factory StickOutput.rightStick() = RightStickOutput;

  /// Auxiliary axes, one per direction. A null axis is left alone.
  ///
  /// A value follows its axis's configured range around the resting value: a
  /// centred stick gives the resting value, and a unipolar axis uses its
  /// minimum for the negative half.
  const factory StickOutput.axes({AuxiliaryAxis? x, AuxiliaryAxis? y}) =
      AxesStickOutput;

  /// The gamepad hat, fed as D-pad cardinals.
  ///
  /// [directions] is 4 or 8; an 8-way diagonal holds two cardinals.
  const factory StickOutput.hat({int directions}) = HatStickOutput;

  /// The arrow keys.
  ///
  /// [directions] is 4 or 8; an 8-way diagonal holds two arrows.
  const factory StickOutput.arrows({int directions, ArrowRepeat repeat}) =
      ArrowsStickOutput;

  /// Checks the output's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StickOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A stick output that moves the left gamepad stick.
final class LeftStickOutput extends StickOutput {
  /// Creates the left-stick output.
  const LeftStickOutput();
}

/// A stick output that moves the right gamepad stick.
final class RightStickOutput extends StickOutput {
  /// Creates the right-stick output.
  const RightStickOutput();
}

/// A stick output that moves auxiliary axes.
final class AxesStickOutput extends StickOutput {
  /// Creates an auxiliary-axis output.
  const AxesStickOutput({this.x, this.y});

  /// The axis that takes the horizontal value, or null.
  final AuxiliaryAxis? x;

  /// The axis that takes the vertical value, or null.
  final AuxiliaryAxis? y;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxesStickOutput && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(AxesStickOutput, x, y);

  @override
  String toString() => 'StickOutput.axes(x: $x, y: $y)';
}

/// A stick output that feeds the gamepad hat.
final class HatStickOutput extends StickOutput {
  /// Creates a hat output.
  const HatStickOutput({this.directions = 8});

  /// The number of sectors: 4 or 8.
  final int directions;

  @override
  void validate() => DPadSectors(directions: directions).validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HatStickOutput && other.directions == directions;

  @override
  int get hashCode => Object.hash(HatStickOutput, directions);

  @override
  String toString() => 'StickOutput.hat(directions: $directions)';
}

/// A stick output that holds or types the arrow keys.
final class ArrowsStickOutput extends StickOutput {
  /// Creates an arrows output.
  const ArrowsStickOutput({
    this.directions = 8,
    this.repeat = ArrowRepeat.hold,
  });

  /// The number of sectors: 4 or 8.
  final int directions;

  /// How the arrows repeat while held.
  final ArrowRepeat repeat;

  @override
  void validate() => DPadSectors(directions: directions).validate();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArrowsStickOutput &&
          other.directions == directions &&
          other.repeat == repeat;

  @override
  int get hashCode => Object.hash(ArrowsStickOutput, directions, repeat);

  @override
  String toString() =>
      'StickOutput.arrows(directions: $directions, repeat: $repeat)';
}

/// A region that reports a shaped stick vector, like a joystick.
///
/// The vector points from the region's centre, or from the finger's down point
/// when [origin] is [StickOrigin.floating], to the finger. It is normalised so
/// that the edge of the region's inscribed circle is length 1, and it is
/// clamped to that length. [response] shapes it, including its dead zone.
///
/// [output] decides what the vector drives: a gamepad stick or auxiliary
/// axis, the hat, or the arrow keys. It keeps reporting joystick region events
/// with the shaped vector.
final class JoystickRegion extends KeyboardRegion {
  /// Creates a joystick region.
  ///
  /// [isSelfCentering] false keeps the value where the finger left it, which
  /// suits a throttle. [semanticLabel] overrides the default spoken label,
  /// "Joystick".
  const JoystickRegion({
    this.output = const StickOutput.leftStick(),
    this.response = const StickResponse(),
    this.origin = StickOrigin.fixed,
    this.isSelfCentering = true,
    super.semanticLabel,
    super.layerChange,
  });

  /// What the vector drives.
  final StickOutput output;

  /// The shaping of the vector, including its dead zone.
  final StickResponse response;

  /// Where the stick takes its centre.
  final StickOrigin origin;

  /// Whether the value returns to zero when the finger lifts.
  final bool isSelfCentering;

  @override
  String get defaultSemanticLabel => 'Joystick';

  @override
  void validate() {
    response.validate();
    output.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JoystickRegion &&
          other.output == output &&
          other.response == response &&
          other.origin == origin &&
          other.isSelfCentering == isSelfCentering &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    JoystickRegion,
    output,
    response,
    origin,
    isSelfCentering,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'JoystickRegion(output: $output, response: $response, origin: $origin, '
      'isSelfCentering: $isSelfCentering, layerChange: $layerChange'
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

/// What a D-pad output moves.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class DPadOutput {
  /// Creates a D-pad output.
  const DPadOutput();

  /// The gamepad hat, fed as D-pad cardinals.
  const factory DPadOutput.hat() = HatDPadOutput;

  /// The arrow keys.
  const factory DPadOutput.arrows({ArrowRepeat repeat}) = ArrowsDPadOutput;

  /// Checks the output's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DPadOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A D-pad output that feeds the gamepad hat.
final class HatDPadOutput extends DPadOutput {
  /// Creates a hat output.
  const HatDPadOutput();
}

/// A D-pad output that holds or types the arrow keys.
final class ArrowsDPadOutput extends DPadOutput {
  /// Creates an arrows output.
  const ArrowsDPadOutput({this.repeat = ArrowRepeat.hold});

  /// How the arrows repeat while held.
  final ArrowRepeat repeat;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArrowsDPadOutput && other.repeat == repeat;

  @override
  int get hashCode => Object.hash(ArrowsDPadOutput, repeat);

  @override
  String toString() => 'DPadOutput.arrows(repeat: $repeat)';
}

/// A region split into sectors, with an optional centre button.
///
/// Pressing a sector acts on its output: it holds or types its arrows, or
/// feeds the hat. Sliding into another sector switches at once, and sliding
/// into the centre stops. With [centerAction], releasing inside the centre
/// taps it once.
final class DPadRegion extends KeyboardRegion {
  /// Creates a D-pad region.
  ///
  /// [directions] is 4 or 8, so a diagonal holds two cardinals in 8-way mode.
  /// [diagonalAngle] is the full angular width of a diagonal sector in
  /// radians. [centerRadius] is the fraction of the inscribed radius that
  /// belongs to the centre button, from 0 to 1. [centerAction] is what that
  /// button does, such as [KeyboardAction.enter]; without it there is no
  /// centre button. [semanticLabel] overrides the default spoken label,
  /// "D-pad".
  const DPadRegion({
    this.directions = 4,
    this.diagonalAngle = math.pi / 6,
    this.output = const DPadOutput.arrows(),
    this.centerAction,
    this.centerRadius = 0.3,
    super.semanticLabel,
    super.layerChange,
  }) : assert(
         centerRadius >= 0 && centerRadius <= 1,
         'centerRadius must be between 0 and 1.',
       );

  /// The number of sectors: 4 or 8.
  final int directions;

  /// The full angular width of a diagonal sector, in radians.
  final double diagonalAngle;

  /// What the sectors drive.
  final DPadOutput output;

  /// What the centre button does, or null for no centre button.
  final KeyboardAction? centerAction;

  /// The fraction of the inscribed radius that belongs to the centre button.
  final double centerRadius;

  @override
  String get defaultSemanticLabel => 'D-pad';

  @override
  void validate() {
    DPadSectors(
      directions: directions,
      diagonalAngle: diagonalAngle,
    ).validate();
    output.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DPadRegion &&
          other.directions == directions &&
          other.diagonalAngle == diagonalAngle &&
          other.output == output &&
          other.centerAction == centerAction &&
          other.centerRadius == centerRadius &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    DPadRegion,
    directions,
    diagonalAngle,
    output,
    centerAction,
    centerRadius,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'DPadRegion(directions: $directions, diagonalAngle: $diagonalAngle, '
      'output: $output, centerAction: $centerAction, '
      'centerRadius: $centerRadius, layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What a trigger drives.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class TriggerTarget {
  /// Creates a trigger target.
  const TriggerTarget();

  /// The left trigger of the gamepad.
  const factory TriggerTarget.left() = LeftTriggerTarget;

  /// The right trigger of the gamepad.
  const factory TriggerTarget.right() = RightTriggerTarget;

  /// An auxiliary axis.
  ///
  /// The value runs from the axis's resting value to its maximum.
  const factory TriggerTarget.axis(AuxiliaryAxis axis) = AxisTriggerTarget;

  /// Checks the target's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TriggerTarget && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A trigger target that moves the left gamepad trigger.
final class LeftTriggerTarget extends TriggerTarget {
  /// Creates the left-trigger target.
  const LeftTriggerTarget();
}

/// A trigger target that moves the right gamepad trigger.
final class RightTriggerTarget extends TriggerTarget {
  /// Creates the right-trigger target.
  const RightTriggerTarget();
}

/// A trigger target that moves an auxiliary axis.
final class AxisTriggerTarget extends TriggerTarget {
  /// Creates an auxiliary-axis target.
  const AxisTriggerTarget(this.axis);

  /// The axis to move.
  final AuxiliaryAxis axis;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxisTriggerTarget && other.axis == axis;

  @override
  int get hashCode => Object.hash(AxisTriggerTarget, axis);

  @override
  String toString() => 'TriggerTarget.axis($axis)';
}

/// A region whose value follows the finger along one axis, like a trigger.
///
/// The value runs from 0 to 1: bottom to top on a vertical region, left to
/// right on a horizontal one. It drives a gamepad trigger or an auxiliary
/// axis, and optionally presses a digital button with hysteresis.
final class TriggerRegion extends KeyboardRegion {
  /// Creates a trigger region.
  ///
  /// [axis] is the direction the finger travels. [digitalThreshold] presses
  /// [digitalButton] past it and releases it below it minus [hysteresis];
  /// without it there is no digital button. [usesPressure] takes the value
  /// from the contact's pressure instead of its position, but only when the
  /// device reports a real pressure range. [isSelfCentering] false keeps the
  /// value on lift, as a throttle does.
  const TriggerRegion({
    this.target = const TriggerTarget.left(),
    this.axis = Axis.vertical,
    this.digitalThreshold,
    this.hysteresis = 0.05,
    this.digitalButton,
    this.usesPressure = false,
    this.isSelfCentering = true,
    super.semanticLabel,
    super.layerChange,
  });

  /// What the value drives.
  final TriggerTarget target;

  /// The direction the finger travels.
  final Axis axis;

  /// The value where the digital button presses, or null for none.
  final double? digitalThreshold;

  /// How far below [digitalThreshold] the digital button releases.
  final double hysteresis;

  /// The button that the threshold presses, or null for none.
  final GamepadButton? digitalButton;

  /// Whether the value comes from pressure instead of position.
  final bool usesPressure;

  /// Whether the value returns to zero when the finger lifts.
  final bool isSelfCentering;

  @override
  String get defaultSemanticLabel => 'Trigger';

  @override
  void validate() {
    target.validate();
    final threshold = digitalThreshold;
    if (threshold != null) {
      TriggerThreshold(threshold: threshold, hysteresis: hysteresis).validate();
    } else if (digitalButton != null) {
      throw ArgumentError.value(
        digitalButton,
        'TriggerRegion.digitalButton',
        'needs a digitalThreshold',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TriggerRegion &&
          other.target == target &&
          other.axis == axis &&
          other.digitalThreshold == digitalThreshold &&
          other.hysteresis == hysteresis &&
          other.digitalButton == digitalButton &&
          other.usesPressure == usesPressure &&
          other.isSelfCentering == isSelfCentering &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    TriggerRegion,
    target,
    axis,
    digitalThreshold,
    hysteresis,
    digitalButton,
    usesPressure,
    isSelfCentering,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'TriggerRegion(target: $target, axis: $axis, '
      'digitalThreshold: $digitalThreshold, hysteresis: $hysteresis, '
      'digitalButton: $digitalButton, usesPressure: $usesPressure, '
      'isSelfCentering: $isSelfCentering, layerChange: $layerChange'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}

/// What a wheel drives.
///
/// It is sealed, so a region engine covers every kind, and new kinds add a
/// subtype.
@immutable
sealed class WheelOutput {
  /// Creates a wheel output.
  const WheelOutput();

  /// The mouse wheel or pan, in detents.
  const factory WheelOutput.scroll() = ScrollWheelOutput;

  /// One action per whole detent.
  const factory WheelOutput.actions({
    required KeyboardAction increase,
    required KeyboardAction decrease,
  }) = ActionsWheelOutput;

  /// Checks the output's own options.
  void validate() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WheelOutput && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A wheel output that scrolls the mouse wheel or pans.
final class ScrollWheelOutput extends WheelOutput {
  /// Creates a scroll output.
  const ScrollWheelOutput();
}

/// A wheel output that taps an action per whole detent.
final class ActionsWheelOutput extends WheelOutput {
  /// Creates an actions output.
  const ActionsWheelOutput({required this.increase, required this.decrease});

  /// The action for a detent away from the user, up or right.
  final KeyboardAction increase;

  /// The action for a detent toward the user, down or left.
  final KeyboardAction decrease;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActionsWheelOutput &&
          other.increase == increase &&
          other.decrease == decrease;

  @override
  int get hashCode => Object.hash(ActionsWheelOutput, increase, decrease);

  @override
  String toString() =>
      'WheelOutput.actions(increase: $increase, decrease: $decrease)';
}

/// A region that turns finger travel into wheel detents.
///
/// The travel along [axis] accumulates in whole and fractional detents:
/// [WheelOutput.scroll] sends fractional detents for smooth scrolling, or
/// whole ones when [isNotched], and [WheelOutput.actions] taps one action per
/// whole detent. A wheel-detent feedback fires on every whole detent.
///
/// [detentPixels] is in unscaled logical pixels, so the same finger travel
/// gives the same detents at any keyboard width.
final class WheelRegion extends KeyboardRegion {
  /// Creates a wheel region.
  ///
  /// [axis] is the direction of the travel, with up and right positive.
  /// [detentPixels] is the travel of one detent and must be greater than zero.
  /// [isNotched] sends whole detents only. [semanticLabel] overrides the
  /// default spoken label, "Wheel".
  const WheelRegion({
    this.axis = Axis.vertical,
    this.detentPixels = 12,
    this.isNotched = false,
    this.output = const WheelOutput.scroll(),
    super.semanticLabel,
    super.layerChange,
  });

  /// The direction of the travel.
  final Axis axis;

  /// The logical pixels of one detent.
  final double detentPixels;

  /// Whether scrolling sends whole detents only.
  final bool isNotched;

  /// What the detents drive.
  final WheelOutput output;

  @override
  String get defaultSemanticLabel => 'Wheel';

  @override
  void validate() {
    WheelDetents(detentPixels: detentPixels).validate();
    output.validate();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WheelRegion &&
          other.axis == axis &&
          other.detentPixels == detentPixels &&
          other.isNotched == isNotched &&
          other.output == output &&
          other.semanticLabel == semanticLabel &&
          other.layerChange == layerChange;

  @override
  int get hashCode => Object.hash(
    WheelRegion,
    axis,
    detentPixels,
    isNotched,
    output,
    semanticLabel,
    layerChange,
  );

  @override
  String toString() =>
      'WheelRegion(axis: $axis, detentPixels: $detentPixels, '
      'isNotched: $isNotched, output: $output, layerChange: $layerChange'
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
