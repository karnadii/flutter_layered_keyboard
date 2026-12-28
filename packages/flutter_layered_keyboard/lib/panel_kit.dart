/// The building blocks a panel package needs from the core.
///
/// The main library, `flutter_layered_keyboard.dart`, is what a host
/// builds its keyboard with. This second public library holds what a
/// package that ships panels for the keyboard builds those panels with:
/// the bar a panel header shares with the toolbar, the motion a keycap
/// sinks with, and the sync that keeps one stored list between runs.
///
/// ```dart
/// import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
/// import 'package:flutter_layered_keyboard/panel_kit.dart';
/// ```
library;

export 'src/storage/stored_list_sync.dart' show StoredListSync;
export 'src/widgets/key_motion.dart'
    show KeyMotion, KeyMotionBuilder, KeyMotionDetails;
export 'src/widgets/keyboard_bar.dart'
    show
        KeyboardBar,
        KeyboardBarMetrics,
        KeyboardBarPlacement,
        keyboardBarHeight;
