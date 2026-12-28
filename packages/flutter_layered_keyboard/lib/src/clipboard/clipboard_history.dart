/// Where texts cut or copied with the keyboard are also kept.
///
/// The core only ever adds to it: what a history keeps or shows is the
/// host's own panel's business. The clipboard panel in
/// `flutter_layered_keyboard_panels` keeps the built-in history; a host may
/// keep its own instead.
///
/// This one method is all it will ever have.
abstract interface class ClipboardHistory {
  /// Keeps [text], as the newest entry.
  void add(String text);
}
