import 'package:flutter/widgets.dart';

import '../icons/keyboard_icons.dart';
import '../models/keyboard_strings.dart';
import '../models/keyboard_action.dart';
import 'keyboard_bar.dart';
import 'keyboard_toolbar.dart';
import 'layered_keyboard_scope.dart';

/// A strip of buttons below the keys, beside the home indicator.
///
/// Phones show one under their own keyboard, for closing it and for changing to
/// another. Pass it to `LayeredKeyboard.footer`. It reaches the bottom edge of
/// the screen and stays in place while a panel is open.
///
/// ```dart
/// LayeredKeyboard(
///   controller: controller,
///   footer: KeyboardFooter.forPlatform(defaultTargetPlatform),
/// )
/// ```
final class KeyboardFooter extends StatelessWidget {
  /// Creates a footer. It must be below a `LayeredKeyboard`.
  const KeyboardFooter({
    super.key,
    this.leading = const [],
    this.trailing = const [],
  });

  /// The footer of [platform], or null for one whose keyboard has none.
  ///
  /// Android closes its keyboard on the left and changes it on the right. iOS
  /// changes it on the left, and closes it on the right as on an iPad. Desktops
  /// have none.
  ///
  /// The closing button dispatches [KeyboardAction.dismissKeyboard], which
  /// `LayeredKeyboardInput` handles. Without it, hide your keyboard when that
  /// action arrives in `onKeyEvent`. The other button is there when
  /// [onSwitchKeyboard] is set.
  static KeyboardFooter? forPlatform(
    TargetPlatform platform, {
    VoidCallback? onSwitchKeyboard,
    KeyboardStrings strings = KeyboardStrings.english,
  }) {
    final switching = [
      if (onSwitchKeyboard != null)
        KeyboardToolbarItem(
          semanticLabel: strings.useDeviceKeyboard,
          icon: KeyboardIcons.language,
          onPressed: onSwitchKeyboard,
        ),
    ];
    List<KeyboardToolbarItem> hiding(IconData icon) => [
      KeyboardToolbarItem(
        semanticLabel: strings.hideKeyboard,
        icon: icon,
        action: const KeyboardAction.dismissKeyboard(),
      ),
    ];
    return switch (platform) {
      TargetPlatform.android || TargetPlatform.fuchsia => KeyboardFooter(
        leading: hiding(KeyboardIcons.arrowDown),
        trailing: switching,
      ),
      TargetPlatform.iOS => KeyboardFooter(
        leading: switching,
        trailing: hiding(KeyboardIcons.hideKeyboard),
      ),
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => null,
    };
  }

  /// Buttons at the left edge.
  final List<KeyboardToolbarItem> leading;

  /// Buttons at the right edge.
  final List<KeyboardToolbarItem> trailing;

  /// A bottom inset from this height on is a bar of system buttons, not a thin
  /// home indicator.
  static const double _systemButtonsInset = 40;

  /// Keeps the buttons clear of a screen's rounded corners.
  static const double _cornerRoom = 20;

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final inset = MediaQuery.paddingOf(context).bottom;
    // A home indicator is only in the middle, so the buttons may sit beside it.
    // A bar of system buttons takes every touch on it.
    final overlap = inset < _systemButtonsInset ? inset / 2 : 0.0;
    return Padding(
      padding: EdgeInsets.only(
        left: _cornerRoom,
        right: _cornerRoom,
        bottom: inset - overlap,
      ),
      child: Directionality(
        // Like the keys, the buttons have a physical place.
        textDirection: TextDirection.ltr,
        child: KeyboardBar(
          placement: KeyboardBarPlacement.panelBottom,
          children: [
            for (final item in leading)
              KeyboardToolbarButton(item: item, controller: scope.controller),
            const Spacer(),
            for (final item in trailing)
              KeyboardToolbarButton(item: item, controller: scope.controller),
          ],
        ),
      ),
    );
  }
}
