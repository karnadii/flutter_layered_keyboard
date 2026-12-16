import 'package:flutter/widgets.dart';

/// [accents] as long-press alternates for a `LetterKeymap`.
///
/// Each variant string splits into grapheme clusters, so a combining mark
/// stays with the letter it belongs to.
Map<String, List<String>> letterAlternates(Map<String, String> accents) => {
  for (final entry in accents.entries)
    entry.key: entry.value.characters.toList(),
};
