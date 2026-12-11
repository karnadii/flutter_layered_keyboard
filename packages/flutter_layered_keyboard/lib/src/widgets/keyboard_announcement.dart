import 'dart:ui' show FlutterView;

import 'package:flutter/widgets.dart';

/// Signature of the accessibility announcement sender used by the keyboard.
///
/// Mirrors `SemanticsService.sendAnnouncement` without its optional
/// `assertiveness` argument, which the keyboard does not customize.
typedef KeyboardAnnouncementSender =
    Future<void> Function(
      FlutterView view,
      String message,
      TextDirection textDirection,
    );

/// Test-only replacement for the announcement sender.
///
/// When non-null, the keyboard routes layer and caps-lock announcements here
/// instead of calling `SemanticsService.sendAnnouncement`. Widget tests cannot
/// mock `SystemChannels.accessibility` without hanging the framework's own
/// semantics plumbing, so tests inject this sender to observe messages.
///
/// This lives outside the public barrel; it is an internal test seam, not
/// supported API.
KeyboardAnnouncementSender? debugKeyboardAnnouncementSender;
