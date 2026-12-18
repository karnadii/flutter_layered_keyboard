import 'dart:js_interop';

@JS('document.querySelector')
external _DomElement? _querySelector(String selectors);

@JS('window.scrollTo')
external void _scrollTo(int x, int y);

extension type _DomElement._(JSObject _) implements JSObject {
  external void scrollIntoView();
}

/// Brings the browser's visual viewport back to the top of the page.
///
/// Mobile browsers pan the visual viewport when a field is focused for the OS
/// keyboard. When the app keyboard replaces it, that offset can leave the
/// bottom-anchored keyboard near the top of the screen.
void resetWebScroll() {
  _querySelector('flt-glass-pane')?.scrollIntoView();
  _scrollTo(0, 0);
}
