import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The children of a [KeyFace].
enum KeyFaceSlot {
  /// The centered content.
  label,

  /// The badge in the top-right corner.
  hint,

  /// The line at the bottom.
  caption,
}

/// Centers [label], and fits [hint] and [caption] around it.
///
/// The label sits exactly where a `Center` would put it. A badge that would
/// touch it shrinks, and is left out if it would become unreadable.
class KeyFace
    extends SlottedMultiChildRenderObjectWidget<KeyFaceSlot, RenderBox> {
  /// Creates a key face.
  const KeyFace({
    super.key,
    required this.label,
    required this.bleed,
    required this.scaleFactor,
    this.hint,
    this.hintInset = Offset.zero,
    this.isHintOnLeft = false,
    this.caption,
  });

  /// The centered content.
  final Widget label;

  /// The keycap's padding, which badges may use.
  final EdgeInsets bleed;

  /// The keyboard's scale.
  final double scaleFactor;

  /// The corner badge. It is laid out unconstrained and scaled to fit.
  final Widget? hint;

  /// Distance of [hint] from the side (`dx`) and top (`dy`) of the keycap.
  final Offset hintInset;

  /// Whether [hint] is in the top left corner instead of the top right one.
  final bool isHintOnLeft;

  /// The bottom line. It is laid out unconstrained and scaled to fit.
  final Widget? caption;

  @override
  Iterable<KeyFaceSlot> get slots => KeyFaceSlot.values;

  @override
  Widget? childForSlot(KeyFaceSlot slot) => switch (slot) {
    KeyFaceSlot.label => label,
    KeyFaceSlot.hint => hint,
    KeyFaceSlot.caption => caption,
  };

  @override
  RenderKeyFace createRenderObject(BuildContext context) => RenderKeyFace(
    bleed: bleed,
    scaleFactor: scaleFactor,
    hintInset: hintInset,
    isHintOnLeft: isHintOnLeft,
  );

  @override
  void updateRenderObject(BuildContext context, RenderKeyFace renderObject) {
    renderObject.update(
      bleed: bleed,
      scaleFactor: scaleFactor,
      hintInset: hintInset,
      isHintOnLeft: isHintOnLeft,
    );
  }
}

/// Where the parts of a key face are.
typedef _Arrangement = ({Rect ink, Rect? hint, Rect? caption});

/// Lays out and paints a [KeyFace].
///
/// Badges are placed when painting, because only then may the glyphs deep
/// inside the label be measured.
class RenderKeyFace extends RenderBox
    with SlottedContainerRenderObjectMixin<KeyFaceSlot, RenderBox> {
  /// Creates the render object.
  RenderKeyFace({
    required this._bleed,
    required this._scaleFactor,
    required this._hintInset,
    this._isHintOnLeft = false,
  });

  /// Smallest height a hint is still drawn at.
  static const double minHintHeight = 7;

  /// Smallest height a caption is still drawn at.
  static const double minCaptionHeight = 6.5;

  EdgeInsets _bleed;
  double _scaleFactor;
  Offset _hintInset;
  bool _isHintOnLeft;

  /// Applies new values from the widget.
  void update({
    required EdgeInsets bleed,
    required double scaleFactor,
    required Offset hintInset,
    required bool isHintOnLeft,
  }) {
    if (bleed == _bleed &&
        scaleFactor == _scaleFactor &&
        hintInset == _hintInset &&
        isHintOnLeft == _isHintOnLeft) {
      return;
    }
    _bleed = bleed;
    _scaleFactor = scaleFactor;
    _hintInset = hintInset;
    _isHintOnLeft = isHintOnLeft;
    markNeedsLayout();
  }

  _Arrangement? _arrangement;

  _Arrangement get _arranged => _arrangement ??= _arrange();

  /// Where the label's visible shapes were estimated to be.
  Rect get labelInkRect => _arranged.ink;

  /// Where the hint is drawn, or null if it has none or no room.
  Rect? get hintRect => _arranged.hint;

  /// Where the caption is drawn, or null if it has none or no room.
  Rect? get captionRect => _arranged.caption;

  RenderBox get _label => childForSlot(KeyFaceSlot.label)!;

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
      _sizeFor(constraints, _label.getDryLayout(constraints.loosen()));

  @override
  void performLayout() {
    final label = _label..layout(constraints.loosen(), parentUsesSize: true);
    size = _sizeFor(constraints, label.size);
    (label.parentData! as BoxParentData).offset = Offset(
      (size.width - label.size.width) / 2,
      (size.height - label.size.height) / 2,
    );
    for (final slot in [KeyFaceSlot.hint, KeyFaceSlot.caption]) {
      childForSlot(slot)?.layout(const BoxConstraints(), parentUsesSize: true);
    }
    _arrangement = null;
  }

  _Arrangement _arrange() {
    final label = _label;
    final box = _offsetOf(label) & label.size;
    final glyphs = _glyphBounds(label);
    final ink = glyphs ?? box;

    // A painted widget that takes all the room says nothing about its shape.
    final fillsFace =
        glyphs == null &&
        label.size.width >= size.width - 0.5 &&
        label.size.height >= size.height - 0.5;
    final keycap = _bleed.inflateRect(Offset.zero & size);
    return (
      ink: ink,
      hint: _placeHint(keycap, fillsFace ? null : ink),
      caption: _placeCaption(keycap, ink),
    );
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

  /// Gap kept between the label and the hint.
  double get _hintGap => 2 * _scaleFactor;

  /// Margin around the caption, which has less room to give.
  double get _gap => _scaleFactor;

  /// The size of [natural] shrunk by [scale], or null if it gets unreadable.
  static Size? _shrink(Size natural, double minHeight, double scale) {
    if (natural.isEmpty) return null;
    final applied = math.min(1.0, scale);
    if (applied < math.min(1.0, minHeight / natural.height)) return null;
    return natural * applied;
  }

  Rect? _placeHint(Rect keycap, Rect? ink) {
    final natural = childForSlot(KeyFaceSlot.hint)?.size;
    if (natural == null) return null;
    final left = keycap.left + _hintInset.dx;
    final right = keycap.right - _hintInset.dx;
    final top = keycap.top + _hintInset.dy;
    var scale = (keycap.width - 2 * _hintInset.dx) / natural.width;
    if (ink != null) {
      // Clear of the label if it is either beside it or above it. The bottom
      // fifth of a line is below the baseline, where a hint has nothing.
      final room = _isHintOnLeft ? ink.left - left : right - ink.right;
      final beside = (room - _hintGap) / natural.width;
      final above = (ink.top - top - _hintGap) / (natural.height * 0.8);
      scale = math.min(scale, math.max(beside, above));
    }
    final size = _shrink(natural, minHintHeight, scale);
    if (size == null) return null;
    return Offset(_isHintOnLeft ? left : right - size.width, top) & size;
  }

  Rect? _placeCaption(Rect keycap, Rect ink) {
    final natural = childForSlot(KeyFaceSlot.caption)?.size;
    if (natural == null) return null;
    final widest = (keycap.width - 2 * _gap) / natural.width;
    // The top tenth of a line is above its tallest letters.
    final below =
        (keycap.bottom - ink.bottom - _gap / 2) / (natural.height * 0.9);
    final size = _shrink(natural, minCaptionHeight, math.min(widest, below));
    return size == null
        ? null
        : Offset(
                keycap.center.dx - size.width / 2,
                keycap.bottom - size.height,
              ) &
              size;
  }

  /// Moves and scales [badge] into [rect].
  static Matrix4 _transformInto(RenderBox badge, Rect rect) {
    final scale = rect.width / badge.size.width;
    return Matrix4.identity()
      ..translateByDouble(rect.left, rect.top, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Rect? _badgeRect(RenderObject child) {
    if (child == childForSlot(KeyFaceSlot.hint)) return hintRect;
    return captionRect;
  }

  @override
  bool paintsChild(RenderBox child) =>
      child == _label || _badgeRect(child) != null;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child == _label) {
      super.applyPaintTransform(child, transform);
      return;
    }
    final rect = _badgeRect(child);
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
    context.paintChild(_label, offset + _offsetOf(_label));
    for (final slot in [KeyFaceSlot.hint, KeyFaceSlot.caption]) {
      final badge = childForSlot(slot);
      if (badge == null) continue;
      final rect = _badgeRect(badge);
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
        offset: _offsetOf(_label),
        position: position,
        hitTest: (result, transformed) =>
            _label.hitTest(result, position: transformed),
      );
}
