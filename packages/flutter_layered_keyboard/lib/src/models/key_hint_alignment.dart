/// Where a key shows its hint, along its top edge.
enum KeyHintAlignment {
  /// The top left corner.
  left,

  /// Above the label.
  ///
  /// It has less height than the corners, so a tall label may shrink it.
  center,

  /// The top right corner.
  right,
}
