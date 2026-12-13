import 'package:flutter/widgets.dart';

import '../theme/key_style.dart';

/// What kind of mark a [KeyMark] is.
///
/// Each kind has a [KeyStyle] in `KeyboardTheme.mark`, so a mark
/// mostly says which kind it is and the theme says how it looks.
enum KeyMarkKind {
  /// The editor's current selection: the theme's accent colour, as a
  /// border and a tint.
  selected,

  /// The key passed, such as a tested key on a tester: green.
  success,

  /// The key needs attention, such as a key changed in an editor:
  /// amber.
  warning,

  /// The key is dimmed, at half opacity.
  muted,
}

/// A paint-only decoration on one key or sensor, held by [KeyMarks].
///
/// A mark never changes layout, the label's position or the touch
/// area. Its [style] is applied on top of the style of its [kind] in
/// the theme's mark theme, under the pressed look and the focus
/// ring. Its [badge], when set, is laid out in a square a quarter of
/// the keycap's shorter side at [badgeAlignment] inside the keycap,
/// and is never resized by the package. Its [semanticLabel] is
/// appended to the key's spoken label.
@immutable
class KeyMark {
  /// Creates a mark.
  ///
  /// [style] overrides the theme style of [kind] field by field.
  const KeyMark({
    this.style,
    this.badge,
    this.badgeAlignment = Alignment.topRight,
    this.semanticLabel,
    this.kind,
  });

  /// The selected mark: the theme's accent border and tint, spoken
  /// as "selected".
  const KeyMark.selected()
    : style = null,
      badge = null,
      badgeAlignment = Alignment.topRight,
      semanticLabel = 'selected',
      kind = KeyMarkKind.selected;

  /// The success mark: green, spoken as "tested".
  const KeyMark.success()
    : style = null,
      badge = null,
      badgeAlignment = Alignment.topRight,
      semanticLabel = 'tested',
      kind = KeyMarkKind.success;

  /// The warning mark: amber, spoken as "warning".
  const KeyMark.warning()
    : style = null,
      badge = null,
      badgeAlignment = Alignment.topRight,
      semanticLabel = 'warning',
      kind = KeyMarkKind.warning;

  /// The muted mark: dimmed at half opacity, spoken as "muted".
  const KeyMark.muted()
    : style = null,
      badge = null,
      badgeAlignment = Alignment.topRight,
      semanticLabel = 'muted',
      kind = KeyMarkKind.muted;

  /// This mark's own style, over its [kind]'s theme style.
  final KeyStyle? style;

  /// A widget drawn in one corner of the keycap, or null for none.
  final Widget? badge;

  /// Where [badge] sits inside the keycap.
  final Alignment badgeAlignment;

  /// Appended to the key's spoken label, such as "tested" in
  /// "A, tested". Null appends nothing.
  final String? semanticLabel;

  /// The theme style this mark takes its look from, or null for a
  /// mark that carries only its own [style] and [badge].
  final KeyMarkKind? kind;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyMark &&
          other.style == style &&
          other.badge == badge &&
          other.badgeAlignment == badgeAlignment &&
          other.semanticLabel == semanticLabel &&
          other.kind == kind;

  @override
  int get hashCode =>
      Object.hash(style, badge, badgeAlignment, semanticLabel, kind);
}

/// The marks on a keyboard's keys and sensors, by slot id.
///
/// Pass one as `LayeredKeyboard(marks: …)` and change the marks from
/// the host; keys rebuild on every change. One notification goes out
/// per call to the setters, [setAll] and [clear].
class KeyMarks extends ChangeNotifier {
  /// Creates an empty set of marks, or one holding [marks].
  KeyMarks([Map<String, KeyMark> marks = const {}])
    : _marks = Map<String, KeyMark>.of(marks);

  final Map<String, KeyMark> _marks;

  /// The mark on [slotId], or null when it has none.
  KeyMark? operator [](String slotId) => _marks[slotId];

  /// Sets or removes the mark on [slotId]; null removes it.
  ///
  /// Notifies listeners once.
  void operator []=(String slotId, KeyMark? mark) {
    if (mark == null) {
      _marks.remove(slotId);
    } else {
      _marks[slotId] = mark;
    }
    notifyListeners();
  }

  /// Replaces every mark with [marks].
  ///
  /// Notifies listeners once.
  void setAll(Map<String, KeyMark> marks) {
    _marks
      ..clear()
      ..addAll(marks);
    notifyListeners();
  }

  /// Removes every mark.
  ///
  /// Notifies listeners once.
  void clear() {
    _marks.clear();
    notifyListeners();
  }

  /// Every mark by slot id, read-only.
  Map<String, KeyMark> get all => Map.unmodifiable(_marks);
}
