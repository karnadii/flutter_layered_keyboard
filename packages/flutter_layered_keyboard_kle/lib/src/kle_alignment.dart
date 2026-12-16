/// KLE's alignment table: for each `a` value, where each legend line of the
/// source string lands among the twelve normalized slots. -1 drops the line.
///
/// The slots are in KLE's normalized order: top left to front right.
const List<List<int>> kleLabelMap = [
  [0, 6, 2, 8, 9, 11, 3, 5, 1, 4, 7, 10],
  [1, 7, -1, -1, 9, 11, 4, -1, -1, -1, -1, 10],
  [3, -1, 5, -1, 9, 11, -1, -1, 4, -1, -1, 10],
  [4, -1, -1, -1, 9, 11, -1, -1, -1, -1, -1, 10],
  [0, 6, 2, 8, 10, -1, 3, 5, 1, 4, 7, -1],
  [1, 7, -1, -1, 10, -1, 4, -1, -1, -1, -1, -1],
  [3, -1, 5, -1, 10, -1, -1, -1, 4, -1, -1, -1],
  [4, -1, -1, -1, 10, -1, -1, -1, -1, -1, -1, -1],
];

/// The twelve legend slots of [raw], put where KLE's alignment [align] says.
///
/// Empty lines and lines the table marks -1 leave their slot null. The text is
/// cleaned with [cleanKleLabel].
List<String?> mapKleLabels(String raw, int align) {
  final slots = List<String?>.filled(12, null);
  final lines = raw.split('\n');
  final table = kleLabelMap[align];
  final count = lines.length < 12 ? lines.length : 12;
  for (var line = 0; line < count; line++) {
    final target = table[line];
    if (target < 0) continue;
    final text = cleanKleLabel(lines[line]);
    if (text.isNotEmpty) slots[target] = text;
  }
  return slots;
}

/// [values] reordered like legend lines: entry `i` moves to the slot the
/// alignment table gives line `i`, and an entry whose line has no slot is
/// left out.
List<T?> reorderKleLines<T>(List<T> values, int align) {
  final result = List<T?>.filled(12, null);
  final table = kleLabelMap[align];
  for (var line = 0; line < 12 && line < values.length; line++) {
    final slot = table[line];
    if (slot >= 0) result[slot] = values[line];
  }
  return result;
}

/// The default legend text color after applying KLE's `t` string [raw].
///
/// KLE keeps the previous default when the first line is empty, so
/// [previous] stays in effect then.
String? kleDefaultTextColor(String raw, String? previous) {
  final first = raw.split('\n').first;
  return first.isEmpty ? previous : first;
}

/// The twelve legend text colors of KLE's `t` string [raw], at [align].
///
/// Empty lines become null, which KLE shows in the default text color.
List<String?> kleTextColors(String raw, int align) {
  final lines = <String?>[
    for (final line in raw.split('\n')) line.isEmpty ? null : line,
  ];
  return reorderKleLines<String?>(lines, align);
}

final _breakPattern = RegExp(r'<\s*br\b[^>]*>', caseSensitive: false);
final _tagPattern = RegExp(r'<[^>]*>');
final _entityPattern = RegExp(r'&(#(?:[xX][0-9a-fA-F]+|[0-9]+)|[A-Za-z]+);');

const _entities = <String, String>{
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
};

/// [line] with HTML tags dropped and entities decoded.
String cleanKleLabel(String line) {
  var text = line.replaceAll(_breakPattern, ' ');
  text = text.replaceAll(_tagPattern, '');
  text = text.replaceAllMapped(_entityPattern, (match) {
    final body = match.group(1)!;
    if (body.startsWith('#')) {
      final digits = body.substring(1);
      final code = digits.startsWith('x') || digits.startsWith('X')
          ? int.tryParse(digits.substring(1), radix: 16)
          : int.tryParse(digits);
      if (code == null || code < 0 || code > 0x10FFFF) return match.group(0)!;
      return String.fromCharCode(code);
    }
    return _entities[body] ?? match.group(0)!;
  });
  return text.trim();
}
