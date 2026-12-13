/// The time source a keyboard or composer measures intervals with.
///
/// Pass one to replace `DateTime.now`, for tests that control how long
/// has passed between two taps.
typedef KeyboardClock = DateTime Function();
