import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../models/key_legend.dart';

/// The slots of a [KeyFace] that are not legend positions.
enum KeyFaceSlot {
  /// What takes the label's place during a slide.
  incoming,
}

/// Lays a key's legends out on its face.
///
/// One child per [KeyLegendPosition] in use: [label] at [primaryPosition],
/// and the widgets of [legends] at theirs. [incoming] is the content a slide
/// brings in.
///
/// The primary legend has a fixed place. A secondary legend that would touch
/// it shrinks, and is left out if it would become unreadable.
///
/// While [slide] runs to 1, [incoming] travels from the legend at
/// [slideOrigin] to the middle and grows, and the primary legend drifts away
/// and fades.
class KeyFace extends SlottedMultiChildRenderObjectWidget<Object, RenderBox> {
  /// Creates a key face.
  const KeyFace({
    super.key,
    required this.primaryPosition,
    required this.label,
    required this.legends,
    required this.bleed,
    required this.scaleFactor,
    this.hintInset = Offset.zero,
    this.edgeInset,
    this.slideOrigin,
    this.incoming,
    this.slide,
    this.faceBounds,
    this.frontLegendBounds,
  });

  /// Where [label] sits.
  final KeyLegendPosition primaryPosition;

  /// The primary legend.
  final Widget label;

  /// The secondary legends, by position. [primaryPosition] is not one of them.
  final Map<KeyLegendPosition, Widget> legends;

  /// The keycap's padding, which legends may use.
  final EdgeInsets bleed;

  /// The keyboard's scale.
  final double scaleFactor;

  /// Distance of a legend from the side (`dx`) and top (`dy`) of the keycap.
  final Offset hintInset;

  /// The distance of every edge legend from the keycap's edges, as a
  /// fraction of its shorter side, or null to use [hintInset] at the top
  /// and sides and a hairline at the bottom.
  final double? edgeInset;

  /// Where the slide starts from, or null to start above the middle.
  final KeyLegendPosition? slideOrigin;

  /// What takes the place of the primary legend as [slide] goes from 0 to 1.
  final Widget? incoming;

  /// How far [incoming] has come, or null without one.
  final Animation<double>? slide;

  /// Where legends lay out, in this widget's coordinates, or null for the
  /// whole keycap.
  ///
  /// A cap with a face smaller than its key, such as a sculpted one, passes
  /// its face here so legends stay on it.
  final Rect? faceBounds;

  /// Where front legends lay out, or null for the same frame as the others.
  final Rect? frontLegendBounds;

  @override
  Iterable<Object> get slots => [
    ...KeyLegendPosition.values,
    KeyFaceSlot.incoming,
  ];

  @override
  Widget? childForSlot(Object slot) => switch (slot) {
    final KeyLegendPosition position =>
      position == primaryPosition ? label : legends[position],
    KeyFaceSlot.incoming => incoming,
    _ => null,
  };

  @override
  RenderKeyFace createRenderObject(BuildContext context) => RenderKeyFace(
    bleed: bleed,
    scaleFactor: scaleFactor,
    hintInset: hintInset,
    edgeInset: edgeInset,
    primaryPosition: primaryPosition,
    slideOrigin: slideOrigin,
    faceBounds: faceBounds,
    frontLegendBounds: frontLegendBounds,
  )..slide = slide;

  @override
  void updateRenderObject(BuildContext context, RenderKeyFace renderObject) {
    renderObject.slide = slide;
    renderObject.update(
      bleed: bleed,
      scaleFactor: scaleFactor,
      hintInset: hintInset,
      edgeInset: edgeInset,
      primaryPosition: primaryPosition,
      slideOrigin: slideOrigin,
      faceBounds: faceBounds,
      frontLegendBounds: frontLegendBounds,
    );
  }
}

/// Where the parts of a key face are.
typedef _Arrangement = ({Rect ink, Map<KeyLegendPosition, Rect> legends});

/// Lays out and paints a [KeyFace].
///
/// Legends are placed when painting, because only then may the glyphs deep
/// inside them be measured.
class RenderKeyFace extends RenderBox
    with SlottedContainerRenderObjectMixin<Object, RenderBox> {
  /// Creates the render object.
  RenderKeyFace({
    required EdgeInsets bleed,
    required double scaleFactor,
    required Offset hintInset,
    required KeyLegendPosition primaryPosition,
    double? edgeInset,
    KeyLegendPosition? slideOrigin,
    Rect? faceBounds,
    Rect? frontLegendBounds,
  }) : // Named parameters can't be initializing formals of private fields.
       // ignore: prefer_initializing_formals
       _bleed = bleed,
       // ignore: prefer_initializing_formals
       _scaleFactor = scaleFactor,
       // ignore: prefer_initializing_formals
       _hintInset = hintInset,
       // ignore: prefer_initializing_formals
       _edgeInset = edgeInset,
       // ignore: prefer_initializing_formals
       _primaryPosition = primaryPosition,
       // ignore: prefer_initializing_formals
       _slideOrigin = slideOrigin,
       // ignore: prefer_initializing_formals
       _faceBounds = faceBounds,
       // ignore: prefer_initializing_formals
       _frontLegendBounds = frontLegendBounds;

  /// Smallest height a top or middle legend is still drawn at.
  static const double minHintHeight = 7;

  /// Smallest height a bottom or front legend is still drawn at.
  static const double minCaptionHeight = 6.5;

  EdgeInsets _bleed;
  double _scaleFactor;
  Offset _hintInset;
  double? _edgeInset;
  KeyLegendPosition _primaryPosition;
  KeyLegendPosition? _slideOrigin;
  Rect? _faceBounds;
  Rect? _frontLegendBounds;

  /// Applies new values from the widget.
  void update({
    required EdgeInsets bleed,
    required double scaleFactor,
    required Offset hintInset,
    required KeyLegendPosition primaryPosition,
    double? edgeInset,
    KeyLegendPosition? slideOrigin,
    Rect? faceBounds,
    Rect? frontLegendBounds,
  }) {
    if (bleed == _bleed &&
        scaleFactor == _scaleFactor &&
        hintInset == _hintInset &&
        edgeInset == _edgeInset &&
        primaryPosition == _primaryPosition &&
        slideOrigin == _slideOrigin &&
        faceBounds == _faceBounds &&
        frontLegendBounds == _frontLegendBounds) {
      return;
    }
    _bleed = bleed;
    _scaleFactor = scaleFactor;
    _hintInset = hintInset;
    _edgeInset = edgeInset;
    _primaryPosition = primaryPosition;
    _slideOrigin = slideOrigin;
    _faceBounds = faceBounds;
    _frontLegendBounds = frontLegendBounds;
    markNeedsLayout();
  }

  Animation<double>? _slide;

  /// How far the incoming content has come, or null without any.
  set slide(Animation<double>? value) {
    if (identical(value, _slide)) return;
    if (attached) _slide?.removeListener(_handleSlide);
    _slide = value;
    if (attached) value?.addListener(_handleSlide);
    _handleSlide();
  }

  bool _isSliding = false;

  double get _slideValue =>
      childForSlot(KeyFaceSlot.incoming) == null ? 0 : _slide?.value ?? 0;

  void _handleSlide() {
    final isSliding = (_slide?.value ?? 0) > 0;
    if (isSliding != _isSliding) {
      _isSliding = isSliding;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  // The contents fade through opacity layers during a slide.
  @override
  bool get alwaysNeedsCompositing => _isSliding;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _slide?.addListener(_handleSlide);
  }

  @override
  void detach() {
    _slide?.removeListener(_handleSlide);
    super.detach();
  }

  _Arrangement? _arrangement;

  _Arrangement get _arranged => _arrangement ??= _arrange();

  /// Where the primary legend's visible shapes were estimated to be.
  Rect get labelInkRect => _arranged.ink;

  /// Where the legend at [position] is drawn, or null if it has none or no
  /// room.
  Rect? legendRect(KeyLegendPosition position) => _arranged.legends[position];

  RenderBox get _primary => childForSlot(_primaryPosition)!;

  static Offset _offsetOf(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  Size _sizeFor(BoxConstraints constraints, Size label) =>
      constraints.constrain(
        Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : label.width,
          constraints.hasBoundedHeight ? constraints.maxHeight : label.height,
        ),
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _sizeFor(constraints, _primary.getDryLayout(constraints.loosen()));

  @override
  void performLayout() {
    var limit = constraints.loosen();
    // A printed legend fits between the margins of the keycap face.
    if (_edgeInset != null &&
        constraints.hasBoundedWidth &&
        constraints.hasBoundedHeight) {
      size = constraints.biggest;
      final room = _keycap.width - 2 * _edgeMargin!;
      limit = limit.copyWith(maxWidth: room.clamp(0.0, limit.maxWidth));
    }
    final primary = _primary..layout(limit, parentUsesSize: true);
    size = _sizeFor(constraints, primary.size);
    for (final child in _legendChildren) {
      if (identical(child, primary)) continue;
      child.layout(const BoxConstraints(), parentUsesSize: true);
    }
    // The primary legend is fixed: it never gives way to a secondary one,
    // but a bottom primary still sits above the front legends.
    _measureFrontBand();
    (primary.parentData! as BoxParentData).offset = _anchor(
      _primaryPosition,
      primary.size,
    ).topLeft;
    childForSlot(
      KeyFaceSlot.incoming,
    )?.layout(constraints.loosen(), parentUsesSize: true);
    _arrangement = null;
  }

  /// The children at legend positions, primary included, in position order.
  Iterable<RenderBox> get _legendChildren sync* {
    for (final position in KeyLegendPosition.values) {
      final child = childForSlot(position);
      if (child != null) yield child;
    }
  }

  Rect get _keycap => _faceBounds ?? _bleed.inflateRect(Offset.zero & size);

  Rect get _frontKeycap => _frontLegendBounds ?? _keycap;

  double get _gap => _scaleFactor;

  /// The horizontal inset of a corner legend, and its vertical inset at the
  /// top.
  Offset get _inset {
    final margin = _edgeMargin;
    return margin == null ? _hintInset : Offset(margin, margin * 0.8);
  }

  /// The margin [KeyFace.edgeInset] asks for, in pixels, or null.
  double? get _edgeMargin {
    final fraction = _edgeInset;
    if (fraction == null) return null;
    final keycap = _keycap;
    return fraction * math.min(keycap.width, keycap.height);
  }

  /// The horizontal inset of a bottom or front legend.
  double get _lowerSideInset => _edgeMargin ?? _gap;

  /// The distance of a bottom legend from the keycap's bottom, or of a
  /// front legend when [isFront].
  double _bottomInset({required bool isFront}) {
    final margin = _edgeMargin;
    if (margin == null) return 0;
    return isFront ? margin * 0.35 : margin * 0.8;
  }

  /// The smallest height a legend at [position] is drawn at.
  static double _minHeight(KeyLegendPosition position) => switch (position) {
    KeyLegendPosition.topLeft ||
    KeyLegendPosition.topCenter ||
    KeyLegendPosition.topRight ||
    KeyLegendPosition.centerLeft ||
    KeyLegendPosition.center ||
    KeyLegendPosition.centerRight => minHintHeight,
    _ => minCaptionHeight,
  };

  static bool _isTop(KeyLegendPosition p) =>
      p == KeyLegendPosition.topLeft ||
      p == KeyLegendPosition.topCenter ||
      p == KeyLegendPosition.topRight;

  static bool _isMiddle(KeyLegendPosition p) =>
      p == KeyLegendPosition.centerLeft ||
      p == KeyLegendPosition.center ||
      p == KeyLegendPosition.centerRight;

  static bool _isBottom(KeyLegendPosition p) =>
      p == KeyLegendPosition.bottomLeft ||
      p == KeyLegendPosition.bottomCenter ||
      p == KeyLegendPosition.bottomRight;

  static bool _isFront(KeyLegendPosition p) =>
      p == KeyLegendPosition.frontLeft ||
      p == KeyLegendPosition.frontCenter ||
      p == KeyLegendPosition.frontRight;

  /// The height the front row reserves at the bottom, for the legends above.
  double _frontBand = 0;

  /// Reserves the front row's height at the bottom, for the legends above.
  void _measureFrontBand() {
    _frontBand = 0;
    for (final position in KeyLegendPosition.values) {
      if (!_isFront(position) || position == _primaryPosition) continue;
      final child = childForSlot(position);
      if (child == null) continue;
      _frontBand = math.max(
        _frontBand,
        child.size.height + _bottomInset(isFront: true) + _gap,
      );
    }
  }

  /// The natural rect of a legend of [natural] size at [position].
  ///
  /// Top legends hang from the keycap's top, middle ones from its middle,
  /// and bottom ones from its bottom. Front legends hang from the front
  /// frame's bottom, which a sculpted cap sets below its face. The box is
  /// always inside the frame horizontally.
  Rect _anchor(KeyLegendPosition position, Size natural) {
    final keycap = _keycap;
    final front = _frontKeycap;
    final frame = _isFront(position) ? front : keycap;
    final inset = _inset;
    final isCenterColumn =
        position == KeyLegendPosition.topCenter ||
        position == KeyLegendPosition.center ||
        position == KeyLegendPosition.bottomCenter ||
        position == KeyLegendPosition.frontCenter;
    final left = switch (position) {
      _ when isCenterColumn => frame.center.dx - natural.width / 2,
      KeyLegendPosition.topLeft ||
      KeyLegendPosition.centerLeft ||
      KeyLegendPosition.bottomLeft ||
      KeyLegendPosition.frontLeft =>
        frame.left +
            (_isBottom(position) || _isFront(position)
                ? _lowerSideInset
                : inset.dx),
      _ =>
        frame.right -
            natural.width -
            (_isBottom(position) || _isFront(position)
                ? _lowerSideInset
                : inset.dx),
    };
    final top = switch (position) {
      _ when _isTop(position) => keycap.top + inset.dy,
      _ when _isMiddle(position) => keycap.center.dy - natural.height / 2,
      _ when _isFront(position) =>
        front.bottom - natural.height - _bottomInset(isFront: true),
      _ =>
        keycap.bottom -
            natural.height -
            math.max(_frontBand, _bottomInset(isFront: false)),
    };
    return Offset(left, top) & natural;
  }

  _Arrangement _arrange() {
    final primary = _primary;
    final primaryBox = _offsetOf(primary) & primary.size;
    final glyphs = _glyphBounds(primary);
    final ink = glyphs ?? primaryBox;

    // A painted widget that takes all the room says nothing about its shape.
    final fillsFace =
        glyphs == null &&
        primary.size.width >= size.width - 0.5 &&
        primary.size.height >= size.height - 0.5;
    final keycap = _keycap;

    // The front row is reserved at the bottom before the bottom row is placed.
    _measureFrontBand();

    final legends = <KeyLegendPosition, Rect>{_primaryPosition: primaryBox};
    final obstacles = <Rect>[if (!(fillsFace && _isTop(_primaryPosition))) ink];
    for (final position in KeyLegendPosition.values) {
      if (position == _primaryPosition) continue;
      final child = childForSlot(position);
      if (child == null) continue;
      final natural = child.size;
      if (natural.isEmpty) continue;
      final anchor = _anchor(position, natural);
      var scale = _fitScale(position, natural, keycap);
      for (final obstacle in obstacles) {
        scale = math.min(
          scale,
          _escapeScale(position, anchor, natural, obstacle),
        );
      }
      final size = _shrink(natural, _minHeight(position), scale);
      if (size == null) continue;
      final rect = _anchoredSize(position, size);
      legends[position] = rect;
      obstacles.add(rect);
    }
    return (ink: ink, legends: legends);
  }

  /// The largest share of [natural] that fits inside the legend frame.
  double _fitScale(KeyLegendPosition position, Size natural, Rect keycap) {
    final frame = _isFront(position) ? _frontKeycap : keycap;
    final inset = _isTop(position) || _isMiddle(position)
        ? _inset.dx
        : _lowerSideInset;
    return (frame.width - 2 * inset) / natural.width;
  }

  /// The rect of [size] anchored where [position] puts it.
  Rect _anchoredSize(KeyLegendPosition position, Size size) {
    final anchor = _anchor(position, size);
    return anchor;
  }

  /// The largest scale at which a legend of [natural] at [anchor] clears
  /// [obstacle].
  ///
  /// A top legend may clear it sideways or above it, and a bottom or front
  /// one below it. This is the rule the corner hint has always used, applied
  /// at every position.
  double _escapeScale(
    KeyLegendPosition position,
    Rect anchor,
    Size natural,
    Rect obstacle,
  ) {
    final gap = _gap;
    // The hint keeps a wider gap, and the bottom fifth of its line is below
    // its baseline, where it has nothing; a caption's top tenth is above its
    // tallest letters.
    final vertical = switch (position) {
      _ when _isTop(position) =>
        (obstacle.top - anchor.top - 2 * gap) / (natural.height * 0.8),
      _ when _isMiddle(position) =>
        (math.max(obstacle.top - anchor.top, anchor.bottom - obstacle.bottom) -
                2 * gap) /
            (natural.height * 0.8),
      _ => (anchor.bottom - obstacle.bottom - gap / 2) / (natural.height * 0.9),
    };
    final horizontal = switch (position) {
      _ when _isMiddle(position) || _isTop(position) =>
        anchor.center.dx < obstacle.center.dx
            ? (obstacle.left - anchor.left - 2 * gap) / natural.width
            : (anchor.right - obstacle.right - 2 * gap) / natural.width,
      _ => double.negativeInfinity,
    };
    return math.max(vertical, horizontal);
  }

  /// The size of [natural] shrunk by [scale], or null if it gets unreadable.
  static Size? _shrink(Size natural, double minHeight, double scale) {
    if (natural.isEmpty) return null;
    final applied = math.min(1.0, scale);
    if (applied < math.min(1.0, minHeight / natural.height)) return null;
    return natural * applied;
  }

  static final _privateUse = RegExp(
    r'^[\u{E000}-\u{F8FF}\u{F0000}-\u{10FFFD}]+$',
    unicode: true,
  );
  static final _xHeightOnly = RegExp(
    r'^[acegmnopqrsuvwxyzαγεηικμνοπρστυχω.,:;\-_]+$',
  );
  static final _descender = RegExp(r'[gjpqyQβγζημξρςφχψ()\[\]{}|,;_@$]');
  static final _letters = RegExp(r'^[ -~α-ωΑ-Ω]+$');

  /// The estimated bounds of the glyphs under [node], or null if it draws more
  /// than text and icons.
  ///
  /// A line of text is much taller than its glyphs, and `x` is shorter than
  /// `b`, so widget boxes alone would hide badges that have plenty of room.
  Rect? _glyphBounds(RenderObject node) {
    if (node is RenderParagraph) {
      return node.childCount == 0 ? _paragraphBounds(node) : null;
    }
    if (node is RenderDecoratedBox || node is RenderCustomPaint) return null;
    Rect? bounds;
    var isKnown = true;
    node.visitChildren((child) {
      final rect = _glyphBounds(child);
      if (rect == null) {
        isKnown = false;
      } else {
        bounds = bounds?.expandToInclude(rect) ?? rect;
      }
    });
    return isKnown ? bounds : null;
  }

  Rect? _paragraphBounds(RenderParagraph paragraph) {
    final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
    final lines = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    final em = paragraph.textScaler.scale(paragraph.text.style?.fontSize ?? 14);
    final isIcon = _privateUse.hasMatch(text);
    // Heights above and below the baseline, in ems. Symbols get the most.
    final isLetters = _letters.hasMatch(text);
    final ascent = _xHeightOnly.hasMatch(text)
        ? 0.56
        : (isLetters ? 0.76 : 0.8);
    final descent = !isLetters || _descender.hasMatch(text) ? 0.22 : 0.02;
    Rect? bounds;
    for (final box in lines) {
      final line = box.toRect();
      // About where fonts put the baseline, whatever the line height.
      final baseline = line.top + line.height * 0.78;
      final rect = isIcon
          // An icon's shape stops short of the edges of its square.
          ? Rect.fromCenter(
              center: line.center,
              width: line.width * 0.8,
              height: em * 0.8,
            )
          : Rect.fromLTRB(
              line.left,
              baseline - ascent * em,
              line.right,
              baseline + descent * em,
            );
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return bounds == null
        ? null
        : MatrixUtils.transformRect(paragraph.getTransformTo(this), bounds);
  }

  /// Moves and scales [badge] into [rect].
  static Matrix4 _transformInto(RenderBox badge, Rect rect) {
    final scaleX = badge.size.width == 0 ? 1.0 : rect.width / badge.size.width;
    final scaleY = badge.size.height == 0
        ? 1.0
        : rect.height / badge.size.height;
    return Matrix4.identity()
      ..translateByDouble(rect.left, rect.top, 0, 1)
      ..scaleByDouble(scaleX, scaleY, 1, 1);
  }

  /// How far the primary legend drifts during a slide, as a share of the
  /// key's height.
  static const double _labelDrop = 0.4;

  Offset get _labelShift {
    final progress = Curves.easeIn.transform(_slideValue.clamp(0.0, 1.0));
    // Down from the top half, up from the bottom half: towards the middle.
    final direction = switch (_primaryPosition) {
      KeyLegendPosition.bottomLeft ||
      KeyLegendPosition.bottomCenter ||
      KeyLegendPosition.bottomRight ||
      KeyLegendPosition.frontLeft ||
      KeyLegendPosition.frontCenter ||
      KeyLegendPosition.frontRight => -1.0,
      _ => 1.0,
    };
    return Offset(0, size.height * _labelDrop * progress * direction);
  }

  /// Moves [incoming] between the slide origin's place and the middle.
  ///
  /// Without one it comes from above the middle.
  Matrix4 _incomingTransform(RenderBox incoming) {
    final progress = Curves.easeOut.transform(_slideValue.clamp(0.0, 1.0));
    final middle = size.center(Offset.zero);
    final hint = _slideOrigin == null ? null : _arranged.legends[_slideOrigin!];
    final start = hint?.center ?? Offset(middle.dx, size.height * 0.05);
    final startScale = hint == null || incoming.size.height == 0
        ? 0.6
        // A hint's line is only as tall as its glyphs.
        : math.min(1.0, hint.height * 1.17 / incoming.size.height);
    final center = Offset.lerp(start, middle, progress)!;
    final scale = startScale + (1 - startScale) * progress;
    return Matrix4.identity()
      ..translateByDouble(
        center.dx - incoming.size.width * scale / 2,
        center.dy - incoming.size.height * scale / 2,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  /// The slide replaces the slide origin's legend and the primary by what is
  /// incoming.
  void _paintSlide(PaintingContext context, Offset offset, RenderBox incoming) {
    final progress = _slideValue;
    final labelOpacity = (1 - progress * 1.6).clamp(0.0, 1.0);
    if (labelOpacity > 0) {
      context.pushOpacity(
        offset + _labelShift,
        (labelOpacity * 255).round(),
        (context, offset) =>
            context.paintChild(_primary, offset + _offsetOf(_primary)),
      );
    }
    final startOpacity = _slideOrigin == null ? 0.0 : 0.62;
    context.pushOpacity(
      offset,
      ((startOpacity + (1 - startOpacity) * progress) * 255).round(),
      (context, offset) => context.pushTransform(
        true,
        offset,
        _incomingTransform(incoming),
        (context, offset) => context.paintChild(incoming, offset),
      ),
    );
  }

  @override
  bool paintsChild(RenderBox child) {
    if (child == _primary) return true;
    final position = _positionOf(child);
    final isSliding = _slideValue > 0;
    if (child == childForSlot(KeyFaceSlot.incoming)) return isSliding;
    if (position == null) return false;
    if (isSliding && position == _slideOrigin) return false;
    return _arranged.legends[position] != null;
  }

  /// The legend position of [child], or null.
  KeyLegendPosition? _positionOf(RenderBox child) {
    for (final position in KeyLegendPosition.values) {
      if (identical(childForSlot(position), child)) return position;
    }
    return null;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child == _primary) {
      final shift = _labelShift;
      transform.translateByDouble(shift.dx, shift.dy, 0, 1);
      super.applyPaintTransform(child, transform);
      return;
    }
    if (child == childForSlot(KeyFaceSlot.incoming)) {
      transform.multiply(_incomingTransform(child));
      return;
    }
    final position = _positionOf(child);
    final rect = position == null ? null : _arranged.legends[position];
    if (rect == null) {
      transform.setZero();
    } else {
      transform.multiply(_transformInto(child, rect));
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // The label may have changed inside without this being laid out again.
    _arrangement = _arrange();
    final incoming = childForSlot(KeyFaceSlot.incoming);
    final isSliding = incoming != null && _slideValue > 0;
    if (isSliding) {
      _paintSlide(context, offset, incoming);
    } else {
      context.paintChild(_primary, offset + _offsetOf(_primary));
    }
    for (final position in KeyLegendPosition.values) {
      if (position == _primaryPosition) continue;
      final badge = childForSlot(position);
      if (badge == null) continue;
      if (isSliding && position == _slideOrigin) continue;
      final rect = _arranged.legends[position];
      if (rect == null) continue;
      context.pushTransform(
        needsCompositing,
        offset,
        _transformInto(badge, rect),
        (context, offset) => context.paintChild(badge, offset),
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _offsetOf(_primary),
        position: position,
        hitTest: (result, transformed) =>
            _primary.hitTest(result, position: transformed),
      );
}
