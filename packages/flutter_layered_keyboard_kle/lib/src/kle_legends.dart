// The core's device types are marked experimental, and this package follows them.
// ignore_for_file: experimental_member_use

import 'package:flutter/painting.dart' show Color, TextStyle;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'kle_key.dart';

/// KLE's twelve slots come in three rows of four; these are the left,
/// centre and right columns, top and bottom.
const _columns = [
  (KeyLegendPosition.topLeft, KeyLegendPosition.bottomLeft),
  (KeyLegendPosition.topCenter, KeyLegendPosition.bottomCenter),
  (KeyLegendPosition.topRight, KeyLegendPosition.bottomRight),
];

/// The legends read off one KLE key, with the text the action guess uses.
class KleImportedLegends {
  /// Creates the import.
  const KleImportedLegends({
    this.primary,
    this.primaryPosition,
    this.shifted,
    this.legends = const {},
  });

  /// The legend chosen as the key's primary content.
  final KeyLegend? primary;

  /// Where [primary] sits.
  final KeyLegendPosition? primaryPosition;

  /// The legend above [primary] when the two are a shifted pair.
  final String? shifted;

  /// Every other printed legend, by position.
  final Map<KeyLegendPosition, KeyLegend> legends;
}

/// Reads [key]'s twelve slots as legends.
///
/// The primary legend is a documented guess:
///
/// - the centred legend when there is one;
/// - else a vertical pair that is a shifted character over its unshifted
///   form on the US layout (`!` over `1`) takes the lower one as primary,
///   with the upper one as its shifted form;
/// - else, of the top and bottom legends of a column, a single character
///   beats a named legend, so `7\nHome` is a pad 7 and not a shifted Home;
/// - else the first printed legend in KLE's reading order.
///
/// [importColors] brings KLE's legend text colors (`t`) in; font sizes
/// (`f`, `f2`, `fa`) are always brought in, as a scale of KLE's default size
/// of 3.
KleImportedLegends importKleLegends(KleKey key, {required bool importColors}) {
  String? at(KeyLegendPosition position) {
    final text = key.labels[position.index];
    return text == null || text.isEmpty ? null : text;
  }

  KeyLegendPosition? primaryPosition;
  String? shifted;
  if (at(KeyLegendPosition.center) != null) {
    primaryPosition = KeyLegendPosition.center;
  } else {
    for (final (top, bottom) in _columns) {
      final upper = at(top);
      final lower = at(bottom);
      if (upper == null || lower == null) continue;
      if (_isShiftPair(upper, lower)) {
        primaryPosition = bottom;
        shifted = upper;
      } else if (_isSingleCharacter(lower)) {
        primaryPosition = bottom;
      } else {
        primaryPosition = top;
      }
      break;
    }
    if (primaryPosition == null) {
      for (final position in KeyLegendPosition.values) {
        if (at(position) != null) {
          primaryPosition = position;
          break;
        }
      }
    }
  }

  final legends = <KeyLegendPosition, KeyLegend>{};
  KeyLegend? primary;
  for (final position in KeyLegendPosition.values) {
    final text = at(position);
    if (text == null) continue;
    final legend = _legend(key, position, text, importColors: importColors);
    if (position == primaryPosition) {
      primary = legend;
    } else {
      legends[position] = legend;
    }
  }
  return KleImportedLegends(
    primary: primary,
    primaryPosition: primary == null ? null : primaryPosition,
    shifted: shifted,
    legends: legends,
  );
}

bool _isSingleCharacter(String text) => text.runes.length == 1;

/// Whether [upper] is the shifted character of [lower] on the US layout.
bool _isShiftPair(String upper, String lower) {
  final top = TargetKeyboardLayout.us.strokesFor(upper)?.single;
  final bottom = TargetKeyboardLayout.us.strokesFor(lower)?.single;
  return top != null &&
      bottom != null &&
      top.key == bottom.key &&
      top.isShifted &&
      !bottom.isShifted;
}

KeyLegend _legend(
  KleKey key,
  KeyLegendPosition position,
  String text, {
  required bool importColors,
}) {
  final color = importColors ? key.labelColors[position.index] : null;
  final size = key.labelSizes[position.index];
  final scale = size != null && size.isFinite && size > 0 ? size / 3 : 1.0;
  return KeyLegend(
    text,
    style: color == null ? null : TextStyle(color: color),
    scale: scale,
  );
}

/// Builds one layer over [keys].
///
/// [bind] replaces the action guess for a key; a null from it leaves the slot
/// empty. The imported legends still print on what it returns, with its own
/// legends winning where they meet.
KeyboardLayer buildKleLayer(
  List<KleKey> keys,
  String name, {
  String? layoutId,
  KeyBinding? Function(KleKey key)? bind,
  bool importColors = false,
}) {
  final bindings = <String, KeyBinding>{};
  for (final key in keys) {
    final imported = importKleLegends(key, importColors: importColors);
    final custom = bind?.call(key);
    if (bind != null && custom == null) continue;
    final binding = custom == null
        ? _finishDefault(_defaultBind(key, imported), imported)
        : _finishCustom(custom, imported);
    bindings[key.id] = _finishStyle(key, binding, importColors: importColors);
  }
  return KeyboardLayer(name: name, layoutId: layoutId, bindings: bindings);
}

KeyBinding _defaultBind(KleKey key, KleImportedLegends imported) {
  final text = imported.primary?.text;
  if (text == null || text.isEmpty) {
    return key.width >= 4 ? const KeyBinding.space() : const KeyBinding.noop();
  }
  switch (text.toLowerCase()) {
    case 'enter' || 'return':
      // A physical board's Enter is an ordinary command key, not the
      // accented pill a phone keyboard draws for KeyRole.primary.
      return const KeyBinding.enter(role: KeyRole.action);
    case 'backspace' || 'bksp':
      return const KeyBinding.backspace();
    case 'shift':
      return const KeyBinding.shift(role: KeyRole.modifier);
    case 'tab':
      return const KeyBinding(action: KeyboardAction.tab());
    case 'space':
      return const KeyBinding.space();
    case 'caps lock':
      return const KeyBinding(
        action: KeyboardAction.capsLock(),
        role: KeyRole.modifier,
      );
    case 'esc' || 'escape':
      return const KeyBinding(action: KeyboardAction.dismissKeyboard());
  }
  if (text.runes.length != 1) {
    return KeyBinding(action: KeyboardAction.custom(text), label: text);
  }
  if (_isLetter(text)) return KeyBinding.character(text.toLowerCase());
  final shifted = imported.shifted;
  if (shifted != null && _isShiftPair(shifted, text)) {
    return KeyBinding.character(text, shifted: shifted);
  }
  return KeyBinding.character(text);
}

final _letterPattern = RegExp(r'^\p{L}$', unicode: true);

bool _isLetter(String text) => _letterPattern.hasMatch(text);

/// The legends of the default binding: KLE's printed ones, with the
/// imported primary in place of the action's own label.
KeyBinding _finishDefault(KeyBinding binding, KleImportedLegends imported) {
  final primary = imported.primary;
  final labelled = primary == null
      ? binding
      : binding.copyWith(primaryLegend: primary);
  return labelled.copyWith(
    primaryPosition: imported.primaryPosition ?? binding.primaryPosition,
    legends: {...imported.legends, ...binding.legends},
  );
}

/// The legends of a binding from a host's [buildKleLayer] callback.
///
/// Its own primary and legends win; KLE's printed legends fill the rest.
KeyBinding _finishCustom(KeyBinding binding, KleImportedLegends imported) {
  final legends = <KeyLegendPosition, KeyLegend>{
    ...imported.legends,
    ...binding.legends,
  };
  final ownPrimary = binding.primaryLegend;
  if (ownPrimary == null) {
    return binding.copyWith(
      primaryLegend: imported.primary,
      primaryPosition: imported.primaryPosition ?? binding.primaryPosition,
      legends: legends,
    );
  }
  if (imported.primary != null && imported.primaryPosition != null) {
    legends.putIfAbsent(imported.primaryPosition!, () => imported.primary!);
  }
  return binding.copyWith(legends: legends);
}

/// Applies the imported key color, the homing bump and the ghost dimming.
///
/// The imported color wins over the host's own, as it always has. The
/// homing bump only fills in what the host's style leaves unset, so a
/// style that sets [KeyStyle.isHoming] itself wins.
KeyBinding _finishStyle(
  KleKey key,
  KeyBinding binding, {
  required bool importColors,
}) {
  var style = binding.style;
  if (importColors && key.color != null) {
    style = KeyStyle(color: key.color).over(style);
  }
  if (key.isHoming && style?.isHoming == null) {
    style = (style ?? const KeyStyle()).copyWith(isHoming: true);
  }
  if (key.isGhost) {
    final base = style?.color ?? key.color ?? const Color(0xFFCCCCCC);
    final alpha = (base.a * 0.4).clamp(0.0, 1.0).toDouble();
    style = (style ?? const KeyStyle()).copyWith(
      color: base.withValues(alpha: alpha),
    );
  }
  return style == binding.style ? binding : binding.copyWith(style: style);
}
