import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../layout/key_group.dart';
import '../models/key_mark.dart';
import '../theme/key_style.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_scope.dart';
import 'sensor_painters.dart';

/// The plate of one key group, drawn behind its members.
///
/// Paint only: it takes no touches, and a floating sensor's bites are cut
/// out of it like a keycap's. A mark on the group paints here, under the
/// members, with the same presets as a mark on a key.
///
/// Internal: built by `KeyboardBody`, not exported from the main library.
@internal
class KeyGroupPlate extends StatefulWidget {
  /// Creates the plate widget for [geometry].
  const KeyGroupPlate({
    super.key,
    required this.geometry,
    required this.theme,
    required this.scaleFactor,
  });

  /// Where the group is, plate path included.
  final KeyGroupGeometry geometry;

  /// The keyboard's theme, already scaled.
  final KeyboardTheme theme;

  /// The keyboard's scale factor.
  final double scaleFactor;

  @override
  State<KeyGroupPlate> createState() => _KeyGroupPlateState();
}

class _KeyGroupPlateState extends State<KeyGroupPlate> {
  KeyMarks? _marks;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final marks = LayeredKeyboardScope.of(context).marks;
    if (identical(marks, _marks)) return;
    _marks?.removeListener(_onMarksChanged);
    _marks = marks;
    marks?.addListener(_onMarksChanged);
  }

  /// The mark that was last drawn, so another one's mark rebuilds nothing.
  KeyMark? _shownMark;

  void _onMarksChanged() {
    if (mounted && _marks?[widget.geometry.id] != _shownMark) setState(() {});
  }

  @override
  void dispose() {
    _marks?.removeListener(_onMarksChanged);
    super.dispose();
  }

  /// The mark on this group, as a style over its kind's theme style.
  KeyStyle? get _markStyle {
    final mark = _marks?[widget.geometry.id];
    if (mark == null) return null;
    final kindStyle = mark.kind == null
        ? null
        : widget.theme.effectiveMark.styleFor(mark.kind!);
    final own = mark.style;
    if (own == null) return kindStyle;
    if (kindStyle == null) return own;
    return own.over(kindStyle);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final geometry = widget.geometry;
    final effective = theme.effectiveKeyGroup;
    final style = geometry.plateStyle;
    final mark = _shownMark = _marks?[geometry.id];
    final markStyle = _markStyle;
    final path = geometry.platePath!;
    final bounds = path.getBounds();
    Widget plate = CustomPaint(
      painter: SectoredPlatePainter(
        path: path,
        color: style?.color ?? effective.plateColor ?? theme.keyColor,
        border: markStyle?.border ?? style?.border ?? effective.plateBorder,
        shadows: style?.shadow ?? effective.plateShadows ?? const <BoxShadow>[],
        scaleFactor: widget.scaleFactor,
        dividers: geometry.sectorDividers,
        dividerWidth: geometry.dividerWidth,
        dividerColor:
            effective.sectorDividerColor ??
            theme.textColor.withValues(alpha: 0.2),
        cutouts: geometry.cutouts,
        origin: bounds.topLeft,
        markColor: markStyle?.color,
      ),
    );
    final badge = mark?.badge;
    if (badge != null) {
      // Paint only: the badge sits in a square a quarter of the plate's
      // shorter side inside the plate, as on a key, and never moves a
      // member or resizes the plate.
      final side = math.min(bounds.width, bounds.height) / 4;
      plate = Stack(
        children: [
          Positioned.fill(child: plate),
          Positioned.fill(
            child: Align(
              alignment: mark!.badgeAlignment,
              child: SizedBox.square(dimension: side, child: badge),
            ),
          ),
        ],
      );
    }
    final markLabel = mark?.resolvedSemanticLabel(
      LayeredKeyboardScope.of(context).strings,
    );
    final label = [
      if (geometry.semanticLabel != null && geometry.semanticLabel!.isNotEmpty)
        geometry.semanticLabel!,
      if (markLabel != null && markLabel.isNotEmpty) markLabel,
    ].join(', ');
    if (label.isNotEmpty) {
      plate = Semantics(container: true, label: label, child: plate);
    }
    return plate;
  }
}
