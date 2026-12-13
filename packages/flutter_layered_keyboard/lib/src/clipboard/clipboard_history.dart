/// Where texts cut or copied with the keyboard are also kept.
///
/// The core only ever adds to it: what a history keeps or shows is the
/// host's own panel's business. `ClipboardPanelController` in
/// `flutter_layered_keyboard_panels` is the built-in history; a host may
/// keep its own instead.
abstract interface class ClipboardHistory {
  /// Keeps [text], as the newest entry.
  void add(String text);
}
