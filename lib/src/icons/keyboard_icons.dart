import 'package:flutter/widgets.dart';

/// Material icon constants declared directly so the library does not depend
/// on `package:material_ui` or deprecated `package:flutter/material.dart`.
abstract final class KeyboardIcons {
  /// Backspace outline glyph matching Material's `Icons.backspace_outlined`.
  static const IconData backspace = IconData(
    0xeeb5,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Return/Enter glyph matching Material's `Icons.keyboard_return`.
  static const IconData enter = IconData(0xe35a, fontFamily: 'MaterialIcons');

  /// Search glyph matching Material's `Icons.search`.
  static const IconData search = IconData(0xe567, fontFamily: 'MaterialIcons');

  /// Send glyph matching Material's `Icons.send`.
  static const IconData send = IconData(
    0xe571,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Done checkmark glyph matching Material's `Icons.done`.
  static const IconData done = IconData(0xe1f6, fontFamily: 'MaterialIcons');

  /// Go forward arrow glyph matching Material's `Icons.arrow_forward`.
  static const IconData go = IconData(
    0xe09b,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Next field arrow glyph matching Material's `Icons.arrow_forward`.
  static const IconData next = go;

  /// Drag handle / equals glyph matching Material's `Icons.drag_handle`.
  static const IconData dragHandle = IconData(
    0xe206,
    fontFamily: 'MaterialIcons',
  );

  /// Horizontal swap glyph matching Material's `Icons.swap_horiz`.
  static const IconData swapHoriz = IconData(
    0xe625,
    fontFamily: 'MaterialIcons',
  );

  /// Downward chevron matching Material's `Icons.keyboard_arrow_down`, with
  /// which Android closes its keyboard.
  static const IconData arrowDown = IconData(
    0xe353,
    fontFamily: 'MaterialIcons',
  );

  /// Keyboard hide glyph matching Material's `Icons.keyboard_hide_outlined`.
  static const IconData hideKeyboard = IconData(
    0xf143,
    fontFamily: 'MaterialIcons',
  );

  /// Globe / language glyph matching Material's `Icons.language`.
  static const IconData language = IconData(
    0xe366,
    fontFamily: 'MaterialIcons',
  );

  /// Chevron left glyph matching Material's `Icons.chevron_left`.
  static const IconData chevronLeft = IconData(
    0xe15e,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Chevron right glyph matching Material's `Icons.chevron_right`.
  static const IconData chevronRight = IconData(
    0xe15f,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Chevron up glyph matching Material's `Icons.keyboard_arrow_up`.
  static const IconData chevronUp = IconData(
    0xe356,
    fontFamily: 'MaterialIcons',
  );

  /// Chevron down, the glyph of [arrowDown] under this name.
  static const IconData chevronDown = arrowDown;

  /// First page glyph matching Material's `Icons.first_page`.
  static const IconData firstPage = IconData(
    0xe28b,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Last page glyph matching Material's `Icons.last_page`.
  static const IconData lastPage = IconData(
    0xe36b,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Text fields glyph matching Material's `Icons.text_fields`: a T over
  /// editing lines, for a panel that edits text.
  static const IconData textFields = IconData(
    0xe649,
    fontFamily: 'MaterialIcons',
  );

  /// Undo glyph matching Material's `Icons.undo`.
  static const IconData undo = IconData(
    0xe68c,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Redo glyph matching Material's `Icons.redo`.
  static const IconData redo = IconData(
    0xe512,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Microphone glyph matching Material's `Icons.mic_none`.
  static const IconData mic = IconData(0xe3e4, fontFamily: 'MaterialIcons');

  /// Calculator glyph matching Material's `Icons.calculate_outlined`.
  static const IconData calculator = IconData(
    0xef10,
    fontFamily: 'MaterialIcons',
  );

  /// Upward arrow glyph matching Material's `Icons.arrow_upward`.
  static const IconData arrowUp = IconData(0xe0a0, fontFamily: 'MaterialIcons');

  /// Space bar glyph matching Material's `Icons.space_bar`.
  static const IconData spaceBar = IconData(
    0xe5d9,
    fontFamily: 'MaterialIcons',
  );

  /// Back arrow glyph matching Material's `Icons.arrow_back`.
  static const IconData arrowBack = IconData(
    0xe092,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Close glyph matching Material's `Icons.close`.
  static const IconData close = IconData(0xe16a, fontFamily: 'MaterialIcons');

  /// Clock glyph matching Material's `Icons.schedule`, used for recent emojis.
  static const IconData schedule = IconData(
    0xe556,
    fontFamily: 'MaterialIcons',
  );

  /// Smiley glyph matching Material's `Icons.emoji_emotions`.
  static const IconData emojiEmotions = IconData(
    0xe22b,
    fontFamily: 'MaterialIcons',
  );

  /// People glyph matching Material's `Icons.emoji_people`.
  static const IconData emojiPeople = IconData(
    0xe231,
    fontFamily: 'MaterialIcons',
  );

  /// Nature glyph matching Material's `Icons.emoji_nature`.
  static const IconData emojiNature = IconData(
    0xe22f,
    fontFamily: 'MaterialIcons',
  );

  /// Food and drink glyph matching Material's `Icons.emoji_food_beverage`.
  static const IconData emojiFoodBeverage = IconData(
    0xe22e,
    fontFamily: 'MaterialIcons',
  );

  /// Travel and places glyph matching Material's `Icons.emoji_transportation`.
  static const IconData emojiTransportation = IconData(
    0xe233,
    fontFamily: 'MaterialIcons',
  );

  /// Activities glyph matching Material's `Icons.emoji_events`.
  static const IconData emojiEvents = IconData(
    0xe22c,
    fontFamily: 'MaterialIcons',
  );

  /// Objects glyph matching Material's `Icons.emoji_objects`.
  static const IconData emojiObjects = IconData(
    0xe230,
    fontFamily: 'MaterialIcons',
  );

  /// Symbols glyph matching Material's `Icons.emoji_symbols`.
  static const IconData emojiSymbols = IconData(
    0xe232,
    fontFamily: 'MaterialIcons',
  );

  /// Flags glyph matching Material's `Icons.emoji_flags`.
  static const IconData emojiFlags = IconData(
    0xe22d,
    fontFamily: 'MaterialIcons',
  );

  /// Outlined smiley glyph matching Material's `Icons.sentiment_satisfied_alt`.
  static const IconData sentimentSatisfied = IconData(
    0xe57b,
    fontFamily: 'MaterialIcons',
  );

  /// Masks glyph matching Material's `Icons.masks`: a pair of theater
  /// masks, like a domino mask.
  static const IconData masks = IconData(0xe3d3, fontFamily: 'MaterialIcons');

  /// Glyph for private mode: the [masks] above, so private reads as
  /// disguised.
  static const IconData privateMode = masks;

  /// Scissors glyph matching Material's `Icons.content_cut`.
  static const IconData contentCut = IconData(
    0xe191,
    fontFamily: 'MaterialIcons',
  );

  /// Two pages glyph matching Material's `Icons.content_copy`.
  static const IconData contentCopy = IconData(
    0xe190,
    fontFamily: 'MaterialIcons',
  );

  /// Clipboard glyph matching Material's `Icons.content_paste`.
  static const IconData contentPaste = IconData(
    0xe192,
    fontFamily: 'MaterialIcons',
  );

  /// Assignment glyph matching Material's `Icons.assignment`: a clipboard
  /// page with lines, for a panel of kept texts.
  static const IconData assignment = IconData(
    0xe0a5,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// Pin glyph matching Material's `Icons.push_pin`.
  static const IconData pushPin = IconData(0xe4f4, fontFamily: 'MaterialIcons');

  /// Edit glyph matching Material's `Icons.edit`.
  static const IconData edit = IconData(0xe21a, fontFamily: 'MaterialIcons');

  /// Delete glyph matching Material's `Icons.delete`.
  static const IconData delete = IconData(0xe1b9, fontFamily: 'MaterialIcons');

  /// Add glyph matching Material's `Icons.add`.
  static const IconData add = IconData(0xe047, fontFamily: 'MaterialIcons');

  /// Toggle-on glyph matching Material's `Icons.toggle_on`.
  static const IconData toggleOn = IconData(
    0xe66c,
    fontFamily: 'MaterialIcons',
  );

  /// Toggle-off glyph matching Material's `Icons.toggle_off`.
  static const IconData toggleOff = IconData(
    0xe66b,
    fontFamily: 'MaterialIcons',
  );

  /// Favorite glyph matching Material's `Icons.favorite`: a heart.
  static const IconData favorite = IconData(
    0xe25b,
    fontFamily: 'MaterialIcons',
  );

  /// Apps glyph matching Material's `Icons.apps`: four squares, for a
  /// menu of panels.
  static const IconData apps = IconData(0xe08f, fontFamily: 'MaterialIcons');

  /// Grid-view glyph matching Material's `Icons.grid_view`: four filled
  /// rounded squares, for a menu of panels.
  static const IconData gridView = IconData(
    0xe2ea,
    fontFamily: 'MaterialIcons',
  );

  /// Stay-current-portrait glyph matching Material's
  /// `Icons.stay_current_portrait`: a phone outline, for one-handed use.
  static const IconData stayCurrentPortrait = IconData(
    0xe602,
    fontFamily: 'MaterialIcons',
  );

  /// Crop-free glyph matching Material's `Icons.crop_free`: corner
  /// brackets, for resizing.
  static const IconData cropFree = IconData(
    0xe1a9,
    fontFamily: 'MaterialIcons',
  );

  /// Picture-in-picture glyph matching Material's
  /// `Icons.picture_in_picture_alt`: a window in a window, for a
  /// floating keyboard.
  static const IconData pictureInPictureAlt = IconData(
    0xe4c2,
    fontFamily: 'MaterialIcons',
  );

  /// Palette glyph matching Material's `Icons.palette`, for themes.
  static const IconData palette = IconData(0xe46b, fontFamily: 'MaterialIcons');

  /// Font-download glyph matching Material's `Icons.font_download`: a
  /// letter being fetched, for the keyboard's font.
  static const IconData fontDownload = IconData(
    0xe2a8,
    fontFamily: 'MaterialIcons',
  );
}
