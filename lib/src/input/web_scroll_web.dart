// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

/// Brings the browser's visual viewport back to the top of the page.
///
/// Mobile browsers pan the visual viewport when a field is focused for the OS
/// keyboard. When the app keyboard replaces it, that offset can leave the
/// bottom-anchored keyboard near the top of the screen.
void resetWebScroll() {
  html.document.querySelector('flt-glass-pane')?.scrollIntoView();
  html.window.scrollTo(0, 0);
}
