/// A KLE source that cannot be parsed, or whose keys cannot be
/// interpreted.
///
/// [row] is the zero-based index of the keyboard row (the metadata
/// object is not a row), or -1 when the problem is not in a row: a
/// syntax error or a metadata error. [key] is the zero-based index of
/// the element within its row — property bags count as elements — or
/// null when the problem is not tied to one element.
class KleFormatException implements Exception {
  /// Creates an exception for [reason] at [row] and [key].
  const KleFormatException({
    required this.row,
    required this.key,
    required this.reason,
  });

  /// The zero-based row the error is in, or -1 outside any row.
  final int row;

  /// The zero-based element index within [row], or null.
  final int? key;

  /// What is wrong with the input.
  final String reason;

  @override
  String toString() {
    final where = row < 0
        ? ''
        : key == null
        ? ' at row $row'
        : ' at row $row, key $key';
    return 'KleFormatException$where: $reason';
  }
}
