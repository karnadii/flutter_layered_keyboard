/// The state of the swipe on Backspace that deletes words.
///
/// It has no side effects; the caller acts on [isActivated] and
/// [consumeDeleteWord].
class BackspaceWordSwipeTracker {
  /// Creates a tracker with the given [threshold].
  BackspaceWordSwipeTracker({this.threshold = defaultThreshold});

  /// Default leftward delta that triggers a word delete, in logical pixels.
  static const double defaultThreshold = -30.0;

  /// The leftward delta that must be exceeded to delete a word.
  ///
  /// A delta equal to this value does not delete: the comparison
  /// is strictly less-than.
  final double threshold;

  double _swipeStartX = 0;
  bool _swipeActivated = false;

  /// The x position that the next delta is measured from.
  double get startX => _swipeStartX;

  /// Whether the swipe has crossed [threshold] at least once.
  bool get isActivated => _swipeActivated;

  /// Begins tracking from [x] and clears the activation flag.
  void start(double x) {
    _swipeStartX = x;
    _swipeActivated = false;
  }

  /// Consumes a pointer position and reports whether a word should be deleted.
  ///
  /// Returns `true` when the delta from the current anchor is strictly less
  /// than [threshold]. On a crossing the anchor is re-based to [x] so that
  /// each subsequent swipe requires a fresh threshold-sized delta, and
  /// [isActivated] becomes `true`. When the threshold is not crossed the
  /// anchor is left untouched.
  bool consumeDeleteWord(double x) {
    if (x - _swipeStartX >= threshold) return false;
    _swipeActivated = true;
    _swipeStartX = x;
    return true;
  }

  /// Clears the anchor and activation flag.
  void reset() {
    _swipeStartX = 0;
    _swipeActivated = false;
  }
}
