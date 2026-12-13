/// A part of an Ergogen-style config that this package does not
/// support.
class ErgoUnsupportedException implements Exception {
  /// Creates an exception for [feature], with an optional [reason].
  const ErgoUnsupportedException(this.feature, {this.reason});

  /// The unsupported feature, such as `$params` or `$concat`.
  final String feature;

  /// Why it is unsupported, or null.
  final String? reason;

  @override
  String toString() =>
      'ErgoUnsupportedException: $feature is not supported'
      '${reason == null ? '' : ': $reason'}';
}

/// An Ergogen-style config that cannot be parsed or resolved.
class ErgoFormatException implements Exception {
  /// Creates an exception for [reason] at [field], when known.
  const ErgoFormatException(this.reason, {this.field});

  /// What is wrong with the config.
  final String reason;

  /// The config field the error is in, or null.
  final String? field;

  @override
  String toString() =>
      'ErgoFormatException${field == null ? '' : ' at $field'}: $reason';
}
