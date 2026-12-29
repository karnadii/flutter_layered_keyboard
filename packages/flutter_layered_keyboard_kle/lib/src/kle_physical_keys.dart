// The core's device types are marked experimental, and this package follows them.
// ignore_for_file: experimental_member_use

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset, Rect;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show TargetKeyboardLayout;

import 'kle_key.dart';

/// What a KLE layout's physical keys were inferred to be, and what was left
/// over.
///
/// Returned by `KleLayout.inferPhysicalKeys`. Pass [keys] to
/// `KleLayout.toLayout(physicalKeys: ...)` to attach the result to the core
/// layout.
@immutable
class KlePhysicalKeyMapping {
  /// Creates a mapping.
  KlePhysicalKeyMapping({
    required Map<String, PhysicalKeyboardKey> keys,
    List<KleKey> unmapped = const [],
    List<KleKey> ambiguous = const [],
    List<KleKey> conflicting = const [],
  }) : keys = Map<String, PhysicalKeyboardKey>.unmodifiable(keys),
       unmapped = List<KleKey>.unmodifiable(unmapped),
       ambiguous = List<KleKey>.unmodifiable(ambiguous),
       conflicting = List<KleKey>.unmodifiable(conflicting);

  /// The physical key of each slot, by slot id, in layout order.
  final Map<String, PhysicalKeyboardKey> keys;

  /// The keys that got no physical key, for any reason, in layout order.
  ///
  /// Every key not in [keys]: it holds [conflicting], every ambiguous key
  /// no override settled, and every key whose legends named nothing the
  /// heuristic knows.
  final List<KleKey> unmapped;

  /// The keys whose legends named more than one physical key, so none was
  /// chosen.
  ///
  /// It is a subset of [unmapped] unless an override then chose one of
  /// them. A modifier is ambiguous when there is no spacebar to tell its
  /// left from its right side.
  final List<KleKey> ambiguous;

  /// The keys left out because an earlier key already claimed their
  /// physical key, in layout order.
  ///
  /// The first key in layout order keeps the physical key. It is a subset
  /// of [unmapped].
  final List<KleKey> conflicting;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KlePhysicalKeyMapping &&
          mapEquals(other.keys, keys) &&
          listEquals(other.unmapped, unmapped) &&
          listEquals(other.ambiguous, ambiguous) &&
          listEquals(other.conflicting, conflicting);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(
      keys.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    Object.hashAll(unmapped),
    Object.hashAll(ambiguous),
    Object.hashAll(conflicting),
  );

  @override
  String toString() =>
      'KlePhysicalKeyMapping(${keys.length} mapped'
      '${unmapped.isEmpty ? '' : ', ${unmapped.length} unmapped'}'
      '${ambiguous.isEmpty ? '' : ', ${ambiguous.length} ambiguous'}'
      '${conflicting.isEmpty ? '' : ', ${conflicting.length} conflicting'})';
}

/// Infers the physical key of every key of a resolved KLE layout.
///
/// This is a heuristic for ANSI and ISO boards, and it assumes US
/// legends:
///
/// - Clusters are found first, from each key's placed rectangle: keys that
///   touch, or come within a tenth of a key unit, belong together. KLE's
///   rows touch exactly and its block gaps are a quarter unit or more.
/// - The number pad is the cluster of a `Num Lock` key, at and below it.
///   Its digits, operators, `Enter` and `.` map to the pad's keys, so a
///   `7\nHome` there is `numpad7`, not `home`.
/// - On ISO boards the key left of `Z` with `|` and `\` is
///   `intlBackslash`, and the `#`/`~` key beside `Enter` is `backslash`.
/// - Named keys (Esc, Tab, Caps Lock, Enter, Backspace, Space, Ins, Del,
///   Home, End, PgUp, PgDn, the arrows, Print Screen, Scroll Lock, Pause,
///   Menu, F1 to F24) come from their legends.
/// - Shift, Ctrl, Alt, Win, Cmd and Option are left or right by which side
///   of the spacebar's centre they sit on.
/// - Letters, digits and punctuation come from the US layout: any legend of
///   the key that the US layout types, including the shifted ones, names
///   the key. Front-face legends are read only when the printed ones name
///   nothing.
///
/// [overrides] runs on every key after its own inference, in layout order,
/// and its result replaces it: return a physical key to force one, or null
/// to leave the key without one on purpose. The mapping's
/// [KlePhysicalKeyMapping.keys] then keeps one key per physical key, the
/// first in layout order.
///
/// Split boards, left-hand pads without a Num Lock, and non-US layouts other
/// than ISO are outside what it knows: keys come out unmapped or ambiguous
/// there rather than wrong. Because legends are read as US, a board with
/// other legends (UK `"` over `2`, for example) can be ambiguous too;
/// [KlePhysicalKeyMapping.ambiguous] lists those, and a host that knows its
/// board settles them with [overrides].
KlePhysicalKeyMapping inferKlePhysicalKeys(
  List<KleKey> keys, {
  PhysicalKeyboardKey? Function(KleKey key, PhysicalKeyboardKey? inferred)?
  overrides,
}) {
  final padIds = _numpadIds(keys);
  final iso = _isoKeys(keys, padIds);
  final spaceCentre = _spaceCentre(keys);

  final candidates = <String, Set<PhysicalKeyboardKey>>{};
  for (final key in keys) {
    final main = _mainLabelsOf(key);
    final front = _frontLabelsOf(key);
    var found = _candidatesOf(
      key,
      main,
      padIds: padIds,
      iso: iso,
      spaceCentre: spaceCentre,
      isBlank: front.isEmpty,
    );
    // Front-face legends only decide when the printed ones match nothing.
    if (found.isEmpty && front.isNotEmpty) {
      found = _candidatesOf(
        key,
        front,
        padIds: padIds,
        iso: iso,
        spaceCentre: spaceCentre,
      );
    }
    candidates[key.id] = found;
  }

  final inferred = <String, PhysicalKeyboardKey>{};
  final ambiguous = <KleKey>[];
  for (final key in keys) {
    final found = candidates[key.id]!;
    if (found.length == 1) {
      inferred[key.id] = found.single;
    } else if (found.length > 1) {
      ambiguous.add(key);
    }
  }

  if (overrides != null) {
    for (final key in keys) {
      final chosen = overrides(key, inferred[key.id]);
      if (chosen == null) {
        inferred.remove(key.id);
      } else {
        inferred[key.id] = chosen;
      }
    }
  }

  final keysByPhysical = <PhysicalKeyboardKey, String>{};
  final mapping = <String, PhysicalKeyboardKey>{};
  final conflicting = <KleKey>[];
  for (final key in keys) {
    final physical = inferred[key.id];
    if (physical == null) continue;
    if (keysByPhysical.containsKey(physical)) {
      conflicting.add(key);
      continue;
    }
    keysByPhysical[physical] = key.id;
    mapping[key.id] = physical;
  }
  final unmapped = [
    for (final key in keys)
      if (!mapping.containsKey(key.id)) key,
  ];

  return KlePhysicalKeyMapping(
    keys: mapping,
    unmapped: unmapped,
    ambiguous: ambiguous,
    conflicting: conflicting,
  );
}

/// A key's non-empty legends, trimmed, lower-cased and with runs of space
/// collapsed.
Set<String> _labelsOf(KleKey key) => _labelsOfSlots(key, 0, 12);

/// The printed legends, without the front-face ones.
Set<String> _mainLabelsOf(KleKey key) => _labelsOfSlots(key, 0, 9);

/// The front-face legends.
Set<String> _frontLabelsOf(KleKey key) => _labelsOfSlots(key, 9, 12);

Set<String> _labelsOfSlots(KleKey key, int start, int end) => {
  for (var slot = start; slot < end; slot++)
    if (key.labels[slot] != null && key.labels[slot]!.trim().isNotEmpty)
      key.labels[slot]!.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' '),
};

/// The physical keys [labels] name, in the order the heuristic tries them.
///
/// A wide key with no legend at all, [isBlank], is a spacebar.
Set<PhysicalKeyboardKey> _candidatesOf(
  KleKey key,
  Set<String> labels, {
  required Set<String> padIds,
  required Map<String, PhysicalKeyboardKey> iso,
  required double? spaceCentre,
  bool isBlank = true,
}) {
  final found = <PhysicalKeyboardKey>{};
  if (padIds.contains(key.id)) {
    final pad = _padKey(labels);
    if (pad != null) found.add(pad);
  }
  if (found.isEmpty && iso.containsKey(key.id)) {
    found.add(iso[key.id]!);
  }
  if (found.isEmpty) {
    for (final label in labels) {
      final modifier = _modifierOf(label);
      if (modifier != null) {
        _addModifier(found, modifier, key, spaceCentre);
      }
    }
  }
  if (found.isEmpty) {
    for (final label in labels) {
      final named = _namedKey(label);
      if (named != null) found.add(named);
    }
  }
  if (found.isEmpty) {
    for (final label in labels) {
      final strokes = TargetKeyboardLayout.us.strokesFor(label);
      if (strokes != null) found.add(strokes.single.key);
    }
  }
  if (found.isEmpty && labels.isEmpty && isBlank && key.width >= 4) {
    found.add(PhysicalKeyboardKey.space);
  }
  return found;
}

// A key's first rectangle, in key units, before rotation.
Rect _firstRect(KleKey key) =>
    Rect.fromLTWH(key.x, key.y, key.width, key.height);

// The union of a key's placed rectangles, as axis-aligned bounds, with
// KLE's clockwise rotation applied.
Rect _placedBounds(KleKey key) {
  var bounds = _placedRect(_firstRect(key), key);
  final second = Rect.fromLTWH(
    key.x + (key.x2 ?? 0),
    key.y + (key.y2 ?? 0),
    key.width2 == null || key.width2 == 0 ? key.width : key.width2!,
    key.height2 == null || key.height2 == 0 ? key.height : key.height2!,
  );
  if (key.isStepped) bounds = bounds.expandToInclude(_placedRect(second, key));
  return bounds;
}

Rect _placedRect(Rect rect, KleKey key) {
  if (key.rotation == 0) return rect;
  final pivot = Offset(key.rotationX, key.rotationY);
  final radians = key.rotation * math.pi / 180;
  final cos = math.cos(radians);
  final sin = math.sin(radians);
  Offset turn(Offset point) {
    final dx = point.dx - pivot.dx;
    final dy = point.dy - pivot.dy;
    return Offset(
      pivot.dx + dx * cos - dy * sin,
      pivot.dy + dx * sin + dy * cos,
    );
  }

  final corners = [
    turn(rect.topLeft),
    turn(rect.topRight),
    turn(rect.bottomRight),
    turn(rect.bottomLeft),
  ];
  var bounds = Rect.fromPoints(corners.first, corners.first);
  for (final corner in corners.skip(1)) {
    bounds = bounds.expandToInclude(Rect.fromPoints(corner, corner));
  }
  return bounds;
}

// Keys closer than this, in key units, are one cluster. KLE's rows touch
// exactly and its block gaps are a quarter unit or more.
const double _clusterGap = 0.1;

bool _near(Rect a, Rect b) =>
    a.left <= b.right + _clusterGap &&
    b.left <= a.right + _clusterGap &&
    a.top <= b.bottom + _clusterGap &&
    b.top <= a.bottom + _clusterGap;

/// The ids of the number pad's keys: the cluster of a Num Lock key, at and
/// below it. Empty without a Num Lock.
Set<String> _numpadIds(List<KleKey> keys) {
  KleKey? numLock;
  for (final key in keys) {
    final labels = _labelsOf(key);
    if (labels.contains('num lock') || labels.contains('numlock')) {
      numLock = key;
      break;
    }
  }
  if (numLock == null) return const {};
  final cluster = _clusterOf(keys, numLock);
  return {
    for (final key in cluster)
      if (key.x + key.width / 2 >= numLock.x - _clusterGap &&
          key.y + key.height / 2 >= numLock.y - _clusterGap)
        key.id,
  };
}

/// The keys in [start]'s cluster.
List<KleKey> _clusterOf(List<KleKey> keys, KleKey start) {
  final bounds = [for (final key in keys) _placedBounds(key)];
  final startIndex = keys.indexOf(start);
  final seen = <int>{startIndex};
  final queue = <int>[startIndex];
  while (queue.isNotEmpty) {
    final index = queue.removeLast();
    for (var other = 0; other < keys.length; other++) {
      if (seen.contains(other)) continue;
      if (_near(bounds[index], bounds[other])) {
        seen.add(other);
        queue.add(other);
      }
    }
  }
  return [for (final index in seen) keys[index]];
}

/// The ISO-only keys: `intlBackslash` left of Z, `backslash` beside Enter.
Map<String, PhysicalKeyboardKey> _isoKeys(
  List<KleKey> keys,
  Set<String> padIds,
) {
  final result = <String, PhysicalKeyboardKey>{};

  KleKey? z;
  for (final key in keys) {
    if (_labelsOf(key).contains('z')) {
      z = key;
      break;
    }
  }
  if (z != null) {
    final zRect = _firstRect(z);
    KleKey? left;
    for (final key in keys) {
      if (key.id == z.id) continue;
      final rect = _firstRect(key);
      final sameRow =
          rect.top < zRect.bottom - _clusterGap &&
          zRect.top < rect.bottom - _clusterGap;
      if (sameRow && (rect.right - zRect.left).abs() <= _clusterGap) {
        left = key;
        break;
      }
    }
    if (left != null) {
      final labels = _labelsOf(left);
      if (labels.contains('|') && labels.contains(r'\')) {
        result[left.id] = PhysicalKeyboardKey.intlBackslash;
      }
    }
  }

  KleKey? enter;
  for (final key in keys) {
    if (!padIds.contains(key.id) &&
        key.height > 1 &&
        _labelsOf(key).contains('enter')) {
      enter = key;
      break;
    }
  }
  final hashKeys = [
    for (final key in keys)
      if (!padIds.contains(key.id) &&
          _labelsOf(key).contains('#') &&
          _labelsOf(key).contains('~'))
        key,
  ];
  if (hashKeys.length == 1) {
    result[hashKeys.single.id] = PhysicalKeyboardKey.backslash;
  } else if (hashKeys.length > 1 && enter != null) {
    final enterRect = _firstRect(enter);
    for (final key in hashKeys) {
      final rect = _firstRect(key);
      final overlaps =
          rect.top < enterRect.bottom && enterRect.top < rect.bottom;
      final beside = (rect.right - enterRect.left).abs() <= _clusterGap;
      if (overlaps && beside) {
        result[key.id] = PhysicalKeyboardKey.backslash;
        break;
      }
    }
  }
  return result;
}

/// The x of the spacebar's centre: the key named Space, or the widest empty
/// key at least 4u wide. Null when there is none.
double? _spaceCentre(List<KleKey> keys) {
  KleKey? space;
  for (final key in keys) {
    final labels = _labelsOf(key);
    final isSpace = labels.contains('space') || labels.contains('spacebar');
    final isEmptyWide = labels.isEmpty && key.width >= 4;
    if (!isSpace && !isEmptyWide) continue;
    if (space == null || key.width > space.width) space = key;
  }
  return space == null ? null : space.x + space.width / 2;
}

/// The pad key a set of number-pad legends names, or null.
PhysicalKeyboardKey? _padKey(Set<String> labels) {
  for (final label in labels) {
    if (label.length == 1) {
      final digit = int.tryParse(label);
      if (digit != null) return _numpadDigits[digit];
    }
  }
  for (final label in labels) {
    final key = switch (label) {
      '+' => PhysicalKeyboardKey.numpadAdd,
      '-' => PhysicalKeyboardKey.numpadSubtract,
      '*' => PhysicalKeyboardKey.numpadMultiply,
      '/' => PhysicalKeyboardKey.numpadDivide,
      '.' => PhysicalKeyboardKey.numpadDecimal,
      'enter' || 'return' => PhysicalKeyboardKey.numpadEnter,
      'num lock' || 'numlock' => PhysicalKeyboardKey.numLock,
      _ => null,
    };
    if (key != null) return key;
  }
  return null;
}

const List<PhysicalKeyboardKey> _numpadDigits = [
  PhysicalKeyboardKey.numpad0,
  PhysicalKeyboardKey.numpad1,
  PhysicalKeyboardKey.numpad2,
  PhysicalKeyboardKey.numpad3,
  PhysicalKeyboardKey.numpad4,
  PhysicalKeyboardKey.numpad5,
  PhysicalKeyboardKey.numpad6,
  PhysicalKeyboardKey.numpad7,
  PhysicalKeyboardKey.numpad8,
  PhysicalKeyboardKey.numpad9,
];

const List<PhysicalKeyboardKey> _functionKeys = [
  PhysicalKeyboardKey.f1,
  PhysicalKeyboardKey.f2,
  PhysicalKeyboardKey.f3,
  PhysicalKeyboardKey.f4,
  PhysicalKeyboardKey.f5,
  PhysicalKeyboardKey.f6,
  PhysicalKeyboardKey.f7,
  PhysicalKeyboardKey.f8,
  PhysicalKeyboardKey.f9,
  PhysicalKeyboardKey.f10,
  PhysicalKeyboardKey.f11,
  PhysicalKeyboardKey.f12,
  PhysicalKeyboardKey.f13,
  PhysicalKeyboardKey.f14,
  PhysicalKeyboardKey.f15,
  PhysicalKeyboardKey.f16,
  PhysicalKeyboardKey.f17,
  PhysicalKeyboardKey.f18,
  PhysicalKeyboardKey.f19,
  PhysicalKeyboardKey.f20,
  PhysicalKeyboardKey.f21,
  PhysicalKeyboardKey.f22,
  PhysicalKeyboardKey.f23,
  PhysicalKeyboardKey.f24,
];

final RegExp _functionPattern = RegExp(r'^f([1-9]|1[0-9]|2[0-4])$');

PhysicalKeyboardKey? _namedKey(String label) {
  final function = _functionPattern.firstMatch(label);
  if (function != null) {
    return _functionKeys[int.parse(function.group(1)!) - 1];
  }
  return _namedKeys[label];
}

const Map<String, PhysicalKeyboardKey> _namedKeys = {
  'esc': PhysicalKeyboardKey.escape,
  'escape': PhysicalKeyboardKey.escape,
  'tab': PhysicalKeyboardKey.tab,
  'caps lock': PhysicalKeyboardKey.capsLock,
  'caps': PhysicalKeyboardKey.capsLock,
  'capslock': PhysicalKeyboardKey.capsLock,
  'enter': PhysicalKeyboardKey.enter,
  'return': PhysicalKeyboardKey.enter,
  'backspace': PhysicalKeyboardKey.backspace,
  'bksp': PhysicalKeyboardKey.backspace,
  'space': PhysicalKeyboardKey.space,
  'spacebar': PhysicalKeyboardKey.space,
  'insert': PhysicalKeyboardKey.insert,
  'ins': PhysicalKeyboardKey.insert,
  'delete': PhysicalKeyboardKey.delete,
  'del': PhysicalKeyboardKey.delete,
  'home': PhysicalKeyboardKey.home,
  'end': PhysicalKeyboardKey.end,
  'page up': PhysicalKeyboardKey.pageUp,
  'pgup': PhysicalKeyboardKey.pageUp,
  'page down': PhysicalKeyboardKey.pageDown,
  'pgdn': PhysicalKeyboardKey.pageDown,
  'print screen': PhysicalKeyboardKey.printScreen,
  'prtsc': PhysicalKeyboardKey.printScreen,
  'prt sc': PhysicalKeyboardKey.printScreen,
  'scroll lock': PhysicalKeyboardKey.scrollLock,
  'scrlk': PhysicalKeyboardKey.scrollLock,
  'pause': PhysicalKeyboardKey.pause,
  'break': PhysicalKeyboardKey.pause,
  'menu': PhysicalKeyboardKey.contextMenu,
  'context menu': PhysicalKeyboardKey.contextMenu,
  'apps': PhysicalKeyboardKey.contextMenu,
  'num lock': PhysicalKeyboardKey.numLock,
  'numlock': PhysicalKeyboardKey.numLock,
  '←': PhysicalKeyboardKey.arrowLeft,
  '→': PhysicalKeyboardKey.arrowRight,
  '↑': PhysicalKeyboardKey.arrowUp,
  '↓': PhysicalKeyboardKey.arrowDown,
  'left': PhysicalKeyboardKey.arrowLeft,
  'right': PhysicalKeyboardKey.arrowRight,
  'up': PhysicalKeyboardKey.arrowUp,
  'down': PhysicalKeyboardKey.arrowDown,
};

enum _Modifier { shift, control, alt, meta }

_Modifier? _modifierOf(String label) => switch (label) {
  'shift' => _Modifier.shift,
  'ctrl' || 'control' => _Modifier.control,
  'alt' || 'option' || 'opt' => _Modifier.alt,
  'win' ||
  'windows' ||
  'cmd' ||
  'command' ||
  'meta' ||
  'super' ||
  'gui' => _Modifier.meta,
  _ => null,
};

(PhysicalKeyboardKey left, PhysicalKeyboardKey right) _modifierKeys(
  _Modifier modifier,
) => switch (modifier) {
  _Modifier.shift => (
    PhysicalKeyboardKey.shiftLeft,
    PhysicalKeyboardKey.shiftRight,
  ),
  _Modifier.control => (
    PhysicalKeyboardKey.controlLeft,
    PhysicalKeyboardKey.controlRight,
  ),
  _Modifier.alt => (PhysicalKeyboardKey.altLeft, PhysicalKeyboardKey.altRight),
  _Modifier.meta => (
    PhysicalKeyboardKey.metaLeft,
    PhysicalKeyboardKey.metaRight,
  ),
};

void _addModifier(
  Set<PhysicalKeyboardKey> found,
  _Modifier modifier,
  KleKey key,
  double? spaceCentre,
) {
  final (left, right) = _modifierKeys(modifier);
  if (spaceCentre == null) {
    found.addAll([left, right]);
    return;
  }
  final centre = key.x + key.width / 2;
  if (centre < spaceCentre) {
    found.add(left);
  } else if (centre > spaceCentre) {
    found.add(right);
  } else {
    found.addAll([left, right]);
  }
}
