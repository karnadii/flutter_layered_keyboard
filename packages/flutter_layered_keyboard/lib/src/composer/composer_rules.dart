import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../input/text_target.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';

/// Whether [event] types something.
bool typesSomething(LayeredKeyboardEvent event) =>
    event.type == LayeredKeyboardEventType.keyTap ||
    event.type == LayeredKeyboardEventType.keyRepeat;

/// Whether [action] moves the cursor without editing text.
bool isCursorMovementAction(KeyboardAction action) =>
    action is ArrowLeftAction ||
    action is ArrowRightAction ||
    action is ArrowUpAction ||
    action is ArrowDownAction ||
    action is HomeAction ||
    action is EndAction ||
    action is PageUpAction ||
    action is PageDownAction;

/// Whether [action] does not edit text by itself.
bool isNonEditingAction(KeyboardAction action) =>
    action is ShiftAction ||
    action is CapsLockAction ||
    action is ModifierAction ||
    action is OneShotModifierAction ||
    action is DelayAction ||
    action is LayerToAction ||
    action is LayerMomentaryAction ||
    action is LayerToggleAction ||
    action is LayerStickyAction ||
    action is TransparentAction ||
    action is HoldTapAction ||
    action is NoopAction ||
    action is CustomAction ||
    action is UndoAction ||
    action is RedoAction ||
    action is CutAction ||
    action is CopyAction ||
    action is PasteAction ||
    action is OpenPanelAction ||
    action is ClosePanelAction ||
    action is DismissKeyboardAction;

/// Whether [action] leaves a word in progress alone.
///
/// Shift, Caps Lock, modifiers and layer changes do not end a word: the user
/// may still be typing it, or reaching for an apostrophe on another layer.
bool keepsWord(KeyboardAction action) =>
    action is ShiftAction ||
    action is CapsLockAction ||
    action is ModifierAction ||
    action is OneShotModifierAction ||
    action is LayerToAction ||
    action is LayerMomentaryAction ||
    action is LayerToggleAction ||
    action is LayerStickyAction ||
    action is TransparentAction ||
    action is HoldTapAction ||
    action is OpenPanelAction ||
    action is ClosePanelAction ||
    action is NoopAction;

/// Whether [hints] allow word work: composing, suggestions and corrections.
///
/// Obscured fields, fields that turned autocorrect off and non-prose input
/// types such as email or number must not have their words touched. The
/// double-space period uses the same rule. Names and postal addresses are
/// structured data, which dictionary correction mangles, so they are
/// excluded here and in `allowsSuggestions` alike.
bool allowsWordWork(TextTargetHints hints) {
  if (hints.isObscured || !hints.isAutocorrectEnabled) return false;
  final index = hints.inputType.index;
  return index != TextInputType.emailAddress.index &&
      index != TextInputType.url.index &&
      index != TextInputType.webSearch.index &&
      index != TextInputType.number.index &&
      index != TextInputType.phone.index &&
      index != TextInputType.datetime.index &&
      index != TextInputType.twitter.index &&
      index != TextInputType.visiblePassword.index &&
      index != TextInputType.name.index &&
      index != TextInputType.streetAddress.index;
}

/// Whether [hints] allow script composition stages (e.g. Hangul, dead keys,
/// Telex).
///
/// Script composition runs in fields for words, also for names, addresses, web
/// searches and with autocorrect off. It stays off in password fields and in
/// fields for e-mail addresses, URLs, numbers, phone numbers and dates: those
/// show Latin letters and digits, and Telex or romaji would turn an address
/// into something else.
bool allowsScriptComposition(TextTargetHints hints) {
  if (hints.isObscured) return false;
  final index = hints.inputType.index;
  return index != TextInputType.visiblePassword.index &&
      index != TextInputType.emailAddress.index &&
      index != TextInputType.twitter.index &&
      index != TextInputType.url.index &&
      index != TextInputType.number.index &&
      index != TextInputType.phone.index &&
      index != TextInputType.datetime.index;
}

/// How much of [text] one Backspace takes back at its end, in UTF-16 code
/// units.
///
/// That is the last sign the user typed. In scripts such as Thai, Hindi and
/// Javanese a syllable is one grapheme cluster but several keys, so only its
/// last vowel sign, tone mark or joined letter goes. An emoji, a flag, a
/// Hangul syllable and a letter with a separate accent go whole.
int backspaceLength(String text) {
  if (text.isEmpty) return 0;
  final cluster = text.characters.last;
  final runes = cluster.runes.toList();
  if (runes.length < 2 || !_sign.hasMatch(String.fromCharCode(runes.first))) {
    return cluster.length;
  }
  final last = String.fromCharCode(runes.last);
  final isOneSign = _partOfLetter.hasMatch(last);
  return isOneSign ? cluster.length : last.length;
}

/// Some Burmese vowel signs start a cluster of their own.
final RegExp _sign = RegExp(r'^[\p{L}\p{M}]', unicode: true);

/// What belongs to the letter it stands on, as far as the reader can tell: a
/// Latin, Greek or Cyrillic accent, a variation selector and a Hangul part.
final RegExp _partOfLetter = RegExp(
  r'^[\u0300-\u036F\u1AB0-\u1AFF\u1DC0-\u1DFF\u20D0-\u20FF\uFE00-\uFE0F'
  r'\u{E0100}-\u{E01EF}\u1100-\u11FF\uA960-\uA97F\uD7B0-\uD7FF]',
  unicode: true,
);

/// Whether the next character typed into [value] should be a capital.
bool shouldCapitalizeAt(
  TextEditingValue value,
  TextCapitalization textCapitalization,
) {
  if (textCapitalization == TextCapitalization.none) return false;
  if (textCapitalization == TextCapitalization.characters) return true;

  final text = value.text;
  final rawOffset = value.selection.isValid
      ? value.selection.start
      : text.length;
  final cursor = rawOffset.clamp(0, text.length);

  if (cursor == 0) return true;

  if (textCapitalization == TextCapitalization.words) {
    return text[cursor - 1].trim().isEmpty;
  }

  // A sentence starts the text or a line, or follows `.`, `!` or `?` and
  // whitespace. A bare `.` keeps lowercase, as in a domain name.
  var i = cursor;
  while (i > 0 && (text[i - 1] == ' ' || text[i - 1] == '\t')) {
    i--;
  }
  final hasTrailingSpaces = i < cursor;
  if (i == 0) return true;
  final prev = text[i - 1];
  if (prev == '\n') return true;
  return hasTrailingSpaces && (prev == '.' || prev == '!' || prev == '?');
}
