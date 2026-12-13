import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';

/// The id of the XY pad in [xyPadKeymap].
const xyPadSensorId = 'xyPad';

/// The [CustomSensorEvent.id] of the events the XY pad reports.
const xyEventId = 'xy';

/// The data of an XY pad event: where the finger is, each axis from 0 to
/// 1, and whether it still holds the pad. A record compares by value, so
/// equal events are equal.
typedef XyPadPoint = ({Offset position, bool isChanging});

/// Theme tokens of the XY pad: the colour of its dot and crosshair.
final class XyPadTheme extends KeyboardThemeExtension<XyPadTheme> {
  /// Creates XY pad tokens.
  const XyPadTheme({this.color = const Color(0xFF00897B)});

  /// The colour of the dot under the finger and its crosshair.
  final Color color;

  @override
  XyPadTheme copyWith({Color? color}) => XyPadTheme(color: color ?? this.color);

  @override
  XyPadTheme lerp(XyPadTheme other, double t) =>
      XyPadTheme(color: Color.lerp(color, other.color, t)!);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is XyPadTheme && other.color == color;

  @override
  int get hashCode => color.hashCode;
}

/// The engine of an XY pad: an absolute position in its slot.
///
/// While a `CustomSensorBinding('xy')` binds it, the position is
/// reported as [CustomSensorEvent]s of the kind [xyEventId], whose data is
/// an [XyPadPoint] record. While
/// a [DirectionBinding] binds it, the lean from the middle presses arrow
/// keys through a [DirectionOutput], like a built-in stick does.
final class XyPadEngine extends SensorEngine {
  /// Creates an XY pad engine working through [context].
  XyPadEngine({required super.context});

  late final DirectionOutput _directions = DirectionOutput(
    context: context,
    defaultRepeat: DirectionRepeat.hold,
  );

  Offset _position = const Offset(0.5, 0.5);

  /// Where on the pad the finger is, each axis from 0 to 1.
  Offset get position => _position;

  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) => true;

  bool get _reportsValues => switch (binding) {
    CustomSensorBinding(id: 'xy') => true,
    _ => false,
  };

  @override
  void onSequenceStart(SensorContact contact) => _move(contact);

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) =>
      _move(contact);

  void _move(SensorContact contact) {
    final rect = contact.sensorRect;
    if (rect.width <= 0 || rect.height <= 0) return;
    _position = Offset(
      (contact.localPosition.dx / rect.width).clamp(0.0, 1.0),
      (contact.localPosition.dy / rect.height).clamp(0.0, 1.0),
    );
    switch (binding) {
      case CustomSensorBinding(id: 'xy'):
        _report(isChanging: true);
      case final DirectionBinding directionBinding:
        _directions.update(
          _directionsOf(_position),
          directionBinding,
          feedback,
        );
      default:
        break;
    }
    notifyListeners();
  }

  Set<SensorDirection> _directionsOf(Offset position) {
    final delta = position - const Offset(0.5, 0.5);
    if (delta.distance < 0.18) return const {};
    return const DPadSectors(directions: 8)
        .resolve(delta.dx, delta.dy)
        .map(SensorDirection.ofDPad)
        .toSet();
  }

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) {
    if (isLast) _directions.stop();
  }

  @override
  void onSequenceEnd() {
    _directions.stop();
    if (_reportsValues) _report(isChanging: false);
  }

  void _report({required bool isChanging}) {
    context.storeValue(_position.dx);
    context.emit(
      CustomSensorEvent(
        sensorId,
        id: xyEventId,
        data: (position: _position, isChanging: isChanging),
      ),
    );
  }

  @override
  void onDispose() => _directions.stop();

  /// Steps the position right for a screen reader.
  @override
  void increase() => _step(const Offset(0.1, 0));

  /// Steps the position left for a screen reader.
  @override
  void decrease() => _step(const Offset(-0.1, 0));

  void _step(Offset delta) {
    _position = Offset(
      (_position.dx + delta.dx).clamp(0.0, 1.0),
      (_position.dy + delta.dy).clamp(0.0, 1.0),
    );
    if (_reportsValues) _report(isChanging: false);
    notifyListeners();
  }

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(
    vector: Offset(_position.dx * 2 - 1, _position.dy * 2 - 1),
    value: _position.dx,
    directions: _directions.directions,
  );
}

SensorEngine _createXyPadEngine(SensorEngineContext context) =>
    XyPadEngine(context: context);

Widget _buildXyFace(BuildContext context, SensorFaceDetails details) {
  final engine = details.engine as XyPadEngine;
  final palette = SensorPalette(details.theme);
  final theme = LayeredKeyboardScope.of(context).theme;
  final accent = theme.extension<XyPadTheme>()?.color ?? palette.accent;
  return SizedBox(
    width: details.size.width,
    height: details.size.height,
    child: CustomPaint(
      painter: _XyPadPainter(
        position: engine.position,
        accent: accent,
        palette: palette,
        outline: SensorOutline(
          shape: details.shape,
          borderRadius: details.theme.borderRadius ?? BorderRadius.zero,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        ),
        isFocused: details.isFocused,
        isPressed: details.isPressed,
        isDisabled: details.isDisabled,
      ),
    ),
  );
}

/// The XY pad sensor: a pad that reports its x, or sends arrows.
const xyPadSensor = CustomSensor(
  createEngine: _createXyPadEngine,
  buildFace: _buildXyFace,
  semanticLabel: 'XY pad',
);

/// A small keymap with the XY pad on the base layer and arrows on the
/// layer its FN key toggles.
const xyPadKeymap = Keymap(
  name: 'xy-pad',
  layouts: [
    KeyboardLayout(
      'xy',
      ColumnNode([
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(SensorSlot(xyPadSensorId), 2),
            LayoutChild.flex(KeySlot('fn'), 1),
          ]),
          2,
        ),
      ]),
    ),
  ],
  sensors: {xyPadSensorId: xyPadSensor},
  layers: [
    KeyboardLayer(
      name: 'base',
      layoutId: 'xy',
      bindings: {
        'fn': KeyBinding(
          action: KeyboardAction.layerToggle('arrows'),
          label: 'FN',
          semanticLabel: 'Toggle the arrows layer',
        ),
      },
      sensorBindings: {xyPadSensorId: CustomSensorBinding(id: 'xy')},
    ),
    KeyboardLayer(
      name: 'arrows',
      layoutId: 'xy',
      bindings: {
        'fn': KeyBinding(
          action: KeyboardAction.layerToggle('arrows'),
          label: 'FN',
          semanticLabel: 'Toggle the arrows layer',
        ),
      },
      sensorBindings: {xyPadSensorId: DirectionBinding.arrows()},
    ),
  ],
);

/// The theme of the XY pad page: [base] with the pad's tokens added.
KeyboardTheme xyPadTheme(KeyboardTheme base) => base.copyWith(
  extensions: {...base.extensions, XyPadTheme: const XyPadTheme()},
);

class _XyPadPainter extends CustomPainter {
  const _XyPadPainter({
    required this.position,
    required this.accent,
    required this.palette,
    required this.outline,
    required this.isFocused,
    required this.isPressed,
    required this.isDisabled,
  });

  final Offset position;
  final Color accent;
  final SensorPalette palette;
  final SensorOutline outline;
  final bool isFocused;
  final bool isPressed;
  final bool isDisabled;

  @override
  void paint(Canvas canvas, Size size) {
    final path = outline.pathFor(size);
    canvas.drawPath(path, Paint()..color = palette.surface);
    canvas.save();
    canvas.clipPath(path);
    final faint = Paint()
      ..color = palette.mark.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      faint,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      faint,
    );
    final center = Offset(position.dx * size.width, position.dy * size.height);
    final radius =
        math.min(size.width, size.height) * (isPressed ? 0.20 : 0.16);
    final color = isDisabled ? palette.mark : accent;
    canvas.drawCircle(
      center,
      radius * 1.7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: 0.5),
    );
    canvas.drawCircle(center, radius, Paint()..color = color);
    canvas.drawCircle(center, radius * 0.4, Paint()..color = palette.onAccent);
    canvas.restore();
    if (isFocused) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = accent,
      );
    }
  }

  @override
  bool shouldRepaint(_XyPadPainter oldDelegate) =>
      oldDelegate.position != position ||
      oldDelegate.accent != accent ||
      oldDelegate.palette != palette ||
      oldDelegate.outline != outline ||
      oldDelegate.isFocused != isFocused ||
      oldDelegate.isPressed != isPressed ||
      oldDelegate.isDisabled != isDisabled;
}
