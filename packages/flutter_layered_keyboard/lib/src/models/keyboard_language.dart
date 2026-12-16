import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../composer/hangul_stage.dart';
import '../composer/input_stage.dart';
import '../keymaps/arabic_keymap.dart';
import '../keymaps/french_keymap.dart';
import '../keymaps/german_keymap.dart';
import '../keymaps/indonesian_keymap.dart';
import '../keymaps/korean_keymap.dart';
import '../keymaps/letter_keymap.dart';
import '../keymaps/portuguese_keymap.dart';
import '../keymaps/spanish_keymap.dart';
import 'keymap.dart';
import 'keyboard_strings.dart';

/// One language the keyboard can type in: its name, its direction, its
/// alphabet and accents, and the letters keymap that lays it out.
///
/// A host registers the languages it offers in a
/// [KeyboardLanguageRegistry] and keeps the selected one's id itself;
/// `LayeredKeyboardInput` resolves the active language and passes it to
/// the host's keymap resolver, which is what changes ordinary fields'
/// letters.
@immutable
class KeyboardLanguage {
  /// Creates a language.
  ///
  /// A language has either a configurable letters layout ([letters]) or a
  /// ready-made text keymap ([textKeymap]), never both. [locales] are the
  /// BCP-47 tags [KeyboardLanguageRegistry] matches against a device locale;
  /// when empty, [id] is matched as a tag.
  const KeyboardLanguage({
    required this.id,
    required this.name,
    this.nativeName,
    this.locales = const [],
    this.direction = TextDirection.ltr,
    this.alphabet = '',
    this.accents = const {},
    this.letters,
    this.textKeymap,
    this.emailKeymap,
    this.urlKeymap,
    this.passwordKeymap,
    this.digitPadKeymap,
    this.numericKeymap,
    this.signedKeymap,
    this.phoneKeymap,
    this.dateTimeKeymap,
    this.strings,
    this.createInputStages = _noInputStages,
  }) : assert(
         letters == null || textKeymap == null,
         'Specify either letters or textKeymap, not both.',
       );

  /// Short code naming the language (`'en'`, `'fr'`, `'ar'`, …): the
  /// registry key and the host's persistence key.
  final String id;

  /// The language's name in the app's language, shown in pickers.
  final String name;

  /// The language's name in its own script, when it differs from
  /// [name]; shown first where there is room.
  final String? nativeName;

  /// The BCP-47 tags this language answers to, such as `'fr'`,
  /// `'fr-CA'` or `'fr-bepo'`.
  ///
  /// [KeyboardLanguageRegistry] matches device locales against them,
  /// case-insensitively and with `-` and `_` alike. When empty, [id] is
  /// used as the only tag.
  final List<String> locales;

  /// The direction the language reads in. Metadata for hosts and
  /// pickers: layouts stay physical left-to-right either way.
  final TextDirection direction;

  /// The language's letters in dictionary order, or empty when the
  /// language has no letters of its own to list.
  final String alphabet;

  /// Accented variants by base letter, in long-press order: the
  /// variants a letter key offers, e.g. `'e': 'éèêë'`.
  final Map<String, String> accents;

  /// The language's configurable letters layout, or null when it has a
  /// [textKeymap] or no layout of its own.
  ///
  /// It builds the keymap with [LetterKeymap.build], so a host can ask
  /// for its emoji key or number row variants. Mutually exclusive with
  /// [textKeymap].
  final LetterKeymap? letters;

  /// The language's letters keymap, or null when it has no layout of
  /// its own and fields keep the resolver's `text:` keymap.
  final Keymap? textKeymap;

  /// The effective letters keymap: [textKeymap] or [letters] built, or
  /// null when the language has neither.
  Keymap? get resolvedTextKeymap => textKeymap ?? letters?.build();

  /// The language's email keymap, or null to keep the resolver's
  /// `email:` keymap (then the built-in). Addresses are Latin on most
  /// keyboards, so built-ins leave this null.
  final Keymap? emailKeymap;

  /// The language's URL keymap, or null to keep the resolver's
  /// `url:` keymap (then the built-in).
  final Keymap? urlKeymap;

  /// The language's password keymap, or null to keep the resolver's
  /// `password:` keymap (then the built-in).
  final Keymap? passwordKeymap;

  /// The language's digit pad — numeric passwords, one-time codes and
  /// plain unsigned numbers — or null to keep the resolver's
  /// `digitPad:` keymap (then the built-in). This is where a language
  /// whose digits are not Western (Arabic-Indic digits, say) puts its
  /// own pad.
  final Keymap? digitPadKeymap;

  /// The language's decimal number pad, or null to keep the resolver's
  /// `numeric:` keymap (then the built-in decimal pad).
  final Keymap? numericKeymap;

  /// The language's signed number pad, or null to keep the resolver's
  /// `signed:` keymap (then the built-in signed pad).
  final Keymap? signedKeymap;

  /// The language's phone pad, or null to keep the resolver's
  /// `phone:` keymap (then the built-in).
  final Keymap? phoneKeymap;

  /// The language's date and time pad, or null to keep the resolver's
  /// `dateTime:` keymap (then the built-in).
  final Keymap? dateTimeKeymap;

  /// The keyboard's own words in this language (panel titles, button
  /// labels, spoken labels), or null for the English set. Hosts pass
  /// it to the keyboard as its `strings`.
  final KeyboardStrings? strings;

  /// Creates the typing stages this language needs, fresh for each input
  /// that attaches with the language.
  ///
  /// `LayeredKeyboardInput` and `attachTarget` append them after the
  /// composer's own stages. The default is none; Korean returns a
  /// `HangulStage`.
  final List<InputStage> Function() createInputStages;

  /// The safe universal fallback: US English QWERTY.
  ///
  /// It is the first built-in, and the default fallback of a
  /// [KeyboardLanguageRegistry]. Its letters are a [LetterKeymap], so a host
  /// can build them with its own emoji key or number row.
  static final KeyboardLanguage usEnglish = KeyboardLanguage(
    id: 'en',
    name: 'English (US)',
    alphabet: 'abcdefghijklmnopqrstuvwxyz',
    accents: _usEnglishAccents,
    letters: LetterKeymap.fromStrings(
      name: 'English (US)',
      rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
      alternates: _letterAlternates(_usEnglishAccents),
    ),
    strings: KeyboardStrings.english,
  );

  /// Every built-in language, US English first.
  ///
  /// Temporary: the non-English languages move to
  /// `flutter_layered_keyboard_languages`, leaving [usEnglish] in core.
  static final List<KeyboardLanguage> builtIns = [
    usEnglish,
    KeyboardLanguage(
      id: 'id',
      name: 'Indonesian',
      nativeName: 'Bahasa Indonesia',
      alphabet: 'abcdefghijklmnopqrstuvwxyz',
      accents: IndonesianKeymap.accents,
      textKeymap: IndonesianKeymap.standard,
      strings: _indonesianStrings,
    ),
    KeyboardLanguage(
      id: 'es',
      name: 'Spanish',
      nativeName: 'Español',
      alphabet: 'abcdefghijklmnñopqrstuvwxyz',
      accents: SpanishKeymap.accents,
      textKeymap: SpanishKeymap.standard,
      strings: _spanishStrings,
    ),
    KeyboardLanguage(
      id: 'fr',
      name: 'French',
      nativeName: 'Français',
      alphabet: 'abcdefghijklmnopqrstuvwxyz',
      accents: FrenchKeymap.accents,
      textKeymap: FrenchKeymap.standard,
      strings: _frenchStrings,
    ),
    KeyboardLanguage(
      id: 'de',
      name: 'German',
      nativeName: 'Deutsch',
      alphabet: 'abcdefghijklmnopqrstuvwxyzäöüß',
      accents: GermanKeymap.accents,
      textKeymap: GermanKeymap.standard,
      strings: _germanStrings,
    ),
    KeyboardLanguage(
      id: 'pt',
      name: 'Portuguese',
      nativeName: 'Português',
      alphabet: 'abcdefghijklmnopqrstuvwxyzç',
      accents: PortugueseKeymap.accents,
      textKeymap: PortugueseKeymap.standard,
      strings: _portugueseStrings,
    ),
    KeyboardLanguage(
      id: 'ar',
      name: 'Arabic',
      nativeName: 'العربية',
      direction: TextDirection.rtl,
      alphabet: 'ابتثجحخدذرزسشصضطظعغفقكلمنهويةؤئءآأإ',
      accents: ArabicKeymap.accents,
      textKeymap: ArabicKeymap.standard,
      strings: _arabicStrings,
    ),
    KeyboardLanguage(
      id: 'ko',
      name: 'Korean',
      nativeName: '한국어',
      // The compatibility jamo the Korean keymap types; syllables
      // are composed by the language's Hangul stage.
      alphabet: 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎㅏㅐㅑㅒㅓㅔㅕㅖㅗㅛㅜㅠㅡㅢㅣ',
      accents: KoreanKeymap.accents,
      textKeymap: KoreanKeymap.standard,
      strings: _koreanStrings,
      createInputStages: _hangulInputStages,
    ),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLanguage &&
          other.id == id &&
          other.name == name &&
          other.nativeName == nativeName &&
          listEquals(other.locales, locales) &&
          other.direction == direction &&
          other.alphabet == alphabet &&
          _mapEquals(other.accents, accents) &&
          other.letters == letters &&
          other.textKeymap == textKeymap &&
          other.emailKeymap == emailKeymap &&
          other.urlKeymap == urlKeymap &&
          other.passwordKeymap == passwordKeymap &&
          other.digitPadKeymap == digitPadKeymap &&
          other.numericKeymap == numericKeymap &&
          other.signedKeymap == signedKeymap &&
          other.phoneKeymap == phoneKeymap &&
          other.dateTimeKeymap == dateTimeKeymap &&
          other.strings == strings &&
          other.createInputStages == createInputStages;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nativeName,
    Object.hashAll(locales),
    direction,
    alphabet,
    Object.hashAllUnordered(
      accents.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    letters,
    textKeymap,
    emailKeymap,
    urlKeymap,
    passwordKeymap,
    digitPadKeymap,
    numericKeymap,
    signedKeymap,
    phoneKeymap,
    dateTimeKeymap,
    strings,
    createInputStages,
  );

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  static const Object _unset = Object();

  /// Returns a copy with the given fields replaced.
  ///
  /// Nullable fields ([nativeName], [letters], [textKeymap], [signedKeymap]
  /// and the rest) take null to be cleared: omitted fields keep their value,
  /// and an explicit null removes it. Replacing [letters] with a
  /// [textKeymap] takes both in one call, as the constructor's assert
  /// requires.
  KeyboardLanguage copyWith({
    String? id,
    String? name,
    Object? nativeName = _unset,
    List<String>? locales,
    TextDirection? direction,
    String? alphabet,
    Map<String, String>? accents,
    Object? letters = _unset,
    Object? textKeymap = _unset,
    Object? emailKeymap = _unset,
    Object? urlKeymap = _unset,
    Object? passwordKeymap = _unset,
    Object? digitPadKeymap = _unset,
    Object? numericKeymap = _unset,
    Object? signedKeymap = _unset,
    Object? phoneKeymap = _unset,
    Object? dateTimeKeymap = _unset,
    Object? strings = _unset,
    List<InputStage> Function()? createInputStages,
  }) {
    return KeyboardLanguage(
      id: id ?? this.id,
      name: name ?? this.name,
      nativeName: identical(nativeName, _unset)
          ? this.nativeName
          : nativeName as String?,
      locales: locales ?? this.locales,
      direction: direction ?? this.direction,
      alphabet: alphabet ?? this.alphabet,
      accents: accents ?? this.accents,
      letters: identical(letters, _unset)
          ? this.letters
          : letters as LetterKeymap?,
      textKeymap: identical(textKeymap, _unset)
          ? this.textKeymap
          : textKeymap as Keymap?,
      emailKeymap: identical(emailKeymap, _unset)
          ? this.emailKeymap
          : emailKeymap as Keymap?,
      urlKeymap: identical(urlKeymap, _unset)
          ? this.urlKeymap
          : urlKeymap as Keymap?,
      passwordKeymap: identical(passwordKeymap, _unset)
          ? this.passwordKeymap
          : passwordKeymap as Keymap?,
      digitPadKeymap: identical(digitPadKeymap, _unset)
          ? this.digitPadKeymap
          : digitPadKeymap as Keymap?,
      numericKeymap: identical(numericKeymap, _unset)
          ? this.numericKeymap
          : numericKeymap as Keymap?,
      signedKeymap: identical(signedKeymap, _unset)
          ? this.signedKeymap
          : signedKeymap as Keymap?,
      phoneKeymap: identical(phoneKeymap, _unset)
          ? this.phoneKeymap
          : phoneKeymap as Keymap?,
      dateTimeKeymap: identical(dateTimeKeymap, _unset)
          ? this.dateTimeKeymap
          : dateTimeKeymap as Keymap?,
      strings: identical(strings, _unset)
          ? this.strings
          : strings as KeyboardStrings?,
      createInputStages: createInputStages ?? this.createInputStages,
    );
  }
}

List<InputStage> _noInputStages() => const [];

List<InputStage> _hangulInputStages() => [HangulStage()];

const Map<String, String> _usEnglishAccents = {
  'a': 'àáâäãå',
  'c': 'ç',
  'e': 'éèêë',
  'i': 'íìîï',
  'n': 'ñ',
  'o': 'óòôöõ',
  'u': 'úùûü',
  'y': 'ýÿ',
};

/// [accents] as letter alternates, one per grapheme of each variant string.
Map<String, List<String>> _letterAlternates(Map<String, String> accents) => {
  for (final entry in accents.entries)
    entry.key: [
      for (final rune in entry.value.runes) String.fromCharCode(rune),
    ],
};

const KeyboardStrings _indonesianStrings = KeyboardStrings(
  search: 'Cari',
  searchEmoji: 'Cari emoji',
  clearSearch: 'Hapus pencarian',
  clipboard: 'Papan klip',
  editClipboard: 'Edit papan klip',
  closeClipboardPanel: 'Tutup panel papan klip',
  addToClipboard: 'Tambahkan ke papan klip',
  addFromClipboard: 'Tambah dari papan klip',
  add: 'Tambah',
  cancel: 'Batal',
  save: 'Simpan',
  saveClipboardEntry: 'Simpan entri papan klip',
  turnOn: 'Aktifkan',
  turnOnClipboard: 'Aktifkan papan klip',
  turnClipboardOn: 'Aktifkan papan klip',
  turnClipboardOff: 'Nonaktifkan papan klip',
  deleteSelectedItems: 'Hapus item yang dipilih',
  pinSelectedItems: 'Sematkan item yang dipilih',
  unpinSelectedItems: 'Lepaskan sematan item yang dipilih',
  pin: 'Sematkan',
  unpin: 'Lepaskan',
  delete: 'Hapus',
  pinned: 'Disematkan',
  recent: 'Terkini',
  selectItems: 'Pilih item',
  selected: 'terpilih',
  tested: 'teruji',
  warning: 'peringatan',
  muted: 'redup',
  closeSelection: 'Tutup pemilihan',
  privateCopiesNotKept: 'Mode privat aktif: salinan tidak disimpan di sini',
  clipboardKeepsForHour:
      'Menyimpan apa yang Anda salin dengan keyboard ini selama satu jam',
  noCopiedTextYet: 'Belum ada teks yang disalin',
  panel: 'Panel',
  field: 'Kolom',
  emoji: 'Emoji',
  emoticons: 'Emotikon',
  returnToLetters: 'Kembali ke huruf',
  backspace: 'Hapus',
  menu: 'Menu',
  textEditing: 'Penyuntingan teks',
  privateMode: 'Mode privat',
  undo: 'Urungkan',
  redo: 'Ulangi',
  oneHanded: 'Satu tangan',
  resize: 'Ubah ukuran',
  floating: 'Melayang',
  appearance: 'Tampilan',
  closeMenu: 'Tutup menu',
  page: 'Halaman',
  themes: 'Tema',
  icons: 'Ikon',
  fonts: 'Font',
  closeAppearance: 'Tutup tampilan',
  languages: 'Bahasa',
  back: 'Kembali',
  moveCursorLeft: 'Pindahkan kursor ke kiri',
  moveCursorRight: 'Pindahkan kursor ke kanan',
  moveCursorUp: 'Pindahkan kursor ke atas',
  moveCursorDown: 'Pindahkan kursor ke bawah',
  select: 'Pilih',
  selectGroup: 'Pilih grup',
  selectAll: 'Pilih semua',
  copy: 'Salin',
  paste: 'Tempel',
  moveToStartOfLine: 'Pindah ke awal baris',
  moveToEndOfLine: 'Pindah ke akhir baris',
  deletePreviousWord: 'Hapus kata sebelumnya',
  useDeviceKeyboard: 'Gunakan keyboard perangkat',
  hideKeyboard: 'Sembunyikan keyboard',
);

const KeyboardStrings _spanishStrings = KeyboardStrings(
  search: 'Buscar',
  searchEmoji: 'Buscar emoji',
  clearSearch: 'Borrar búsqueda',
  clipboard: 'Portapapeles',
  editClipboard: 'Editar portapapeles',
  closeClipboardPanel: 'Cerrar panel del portapapeles',
  addToClipboard: 'Añadir al portapapeles',
  addFromClipboard: 'Añadir desde el portapapeles',
  add: 'Añadir',
  cancel: 'Cancelar',
  save: 'Guardar',
  saveClipboardEntry: 'Guardar entrada del portapapeles',
  turnOn: 'Activar',
  turnOnClipboard: 'Activar portapapeles',
  turnClipboardOn: 'Activar portapapeles',
  turnClipboardOff: 'Desactivar portapapeles',
  deleteSelectedItems: 'Eliminar elementos seleccionados',
  pinSelectedItems: 'Fijar elementos seleccionados',
  unpinSelectedItems: 'Desfijar elementos seleccionados',
  pin: 'Fijar',
  unpin: 'Desfijar',
  delete: 'Eliminar',
  pinned: 'Fijados',
  recent: 'Recientes',
  selectItems: 'Seleccionar elementos',
  selected: 'seleccionados',
  tested: 'probado',
  warning: 'advertencia',
  muted: 'atenuado',
  closeSelection: 'Cerrar selección',
  privateCopiesNotKept:
      'El modo privado está activado: las copias no se guardan aquí',
  clipboardKeepsForHour:
      'Guarda lo que copias con este teclado durante una hora',
  noCopiedTextYet: 'Aún no hay texto copiado',
  panel: 'Panel',
  field: 'Campo',
  emoji: 'Emoji',
  emoticons: 'Emoticonos',
  returnToLetters: 'Volver a las letras',
  backspace: 'Retroceso',
  menu: 'Menú',
  textEditing: 'Edición de texto',
  privateMode: 'Modo privado',
  undo: 'Deshacer',
  redo: 'Rehacer',
  oneHanded: 'Con una mano',
  resize: 'Cambiar tamaño',
  floating: 'Flotante',
  appearance: 'Apariencia',
  closeMenu: 'Cerrar menú',
  page: 'Página',
  themes: 'Temas',
  icons: 'Iconos',
  fonts: 'Fuentes',
  closeAppearance: 'Cerrar apariencia',
  languages: 'Idiomas',
  back: 'Atrás',
  moveCursorLeft: 'Mover cursor a la izquierda',
  moveCursorRight: 'Mover cursor a la derecha',
  moveCursorUp: 'Mover cursor arriba',
  moveCursorDown: 'Mover cursor abajo',
  select: 'Seleccionar',
  selectGroup: 'Seleccionar grupo',
  selectAll: 'Seleccionar todo',
  copy: 'Copiar',
  paste: 'Pegar',
  moveToStartOfLine: 'Ir al inicio de la línea',
  moveToEndOfLine: 'Ir al final de la línea',
  deletePreviousWord: 'Eliminar palabra anterior',
  useDeviceKeyboard: 'Usar el teclado del dispositivo',
  hideKeyboard: 'Ocultar el teclado',
);

const KeyboardStrings _frenchStrings = KeyboardStrings(
  search: 'Rechercher',
  searchEmoji: 'Rechercher un emoji',
  clearSearch: 'Effacer la recherche',
  clipboard: 'Presse-papiers',
  editClipboard: 'Modifier le presse-papiers',
  closeClipboardPanel: 'Fermer le panneau du presse-papiers',
  addToClipboard: 'Ajouter au presse-papiers',
  addFromClipboard: 'Ajouter depuis le presse-papiers',
  add: 'Ajouter',
  cancel: 'Annuler',
  save: 'Enregistrer',
  saveClipboardEntry: 'Enregistrer l\'entrée du presse-papiers',
  turnOn: 'Activer',
  turnOnClipboard: 'Activer le presse-papiers',
  turnClipboardOn: 'Activer le presse-papiers',
  turnClipboardOff: 'Désactiver le presse-papiers',
  deleteSelectedItems: 'Supprimer les éléments sélectionnés',
  pinSelectedItems: 'Épingler les éléments sélectionnés',
  unpinSelectedItems: 'Désépingler les éléments sélectionnés',
  pin: 'Épingler',
  unpin: 'Désépingler',
  delete: 'Supprimer',
  pinned: 'Épinglés',
  recent: 'Récents',
  selectItems: 'Sélectionner les éléments',
  selected: 'sélectionnés',
  tested: 'testé',
  warning: 'avertissement',
  muted: 'atténué',
  closeSelection: 'Fermer la sélection',
  privateCopiesNotKept:
      'Le mode privé est activé : les copies ne sont pas conservées ici',
  clipboardKeepsForHour:
      'Conserve ce que vous copiez avec ce clavier pendant une heure',
  noCopiedTextYet: 'Aucun texte copié pour le moment',
  panel: 'Panneau',
  field: 'Champ',
  emoji: 'Emoji',
  emoticons: 'Émoticônes',
  returnToLetters: 'Revenir aux lettres',
  backspace: 'Retour arrière',
  menu: 'Menu',
  textEditing: 'Modification du texte',
  privateMode: 'Mode privé',
  undo: 'Annuler',
  redo: 'Rétablir',
  oneHanded: 'D\'une main',
  resize: 'Redimensionner',
  floating: 'Flottant',
  appearance: 'Apparence',
  closeMenu: 'Fermer le menu',
  page: 'Page',
  themes: 'Thèmes',
  icons: 'Icônes',
  fonts: 'Polices',
  closeAppearance: 'Fermer l\'apparence',
  languages: 'Langues',
  back: 'Retour',
  moveCursorLeft: 'Déplacer le curseur vers la gauche',
  moveCursorRight: 'Déplacer le curseur vers la droite',
  moveCursorUp: 'Déplacer le curseur vers le haut',
  moveCursorDown: 'Déplacer le curseur vers le bas',
  select: 'Sélectionner',
  selectGroup: 'Sélectionner le groupe',
  selectAll: 'Tout sélectionner',
  copy: 'Copier',
  paste: 'Coller',
  moveToStartOfLine: 'Aller au début de la ligne',
  moveToEndOfLine: 'Aller à la fin de la ligne',
  deletePreviousWord: 'Supprimer le mot précédent',
  useDeviceKeyboard: 'Utiliser le clavier de l\'appareil',
  hideKeyboard: 'Masquer le clavier',
);

const KeyboardStrings _germanStrings = KeyboardStrings(
  search: 'Suchen',
  searchEmoji: 'Emoji suchen',
  clearSearch: 'Suche löschen',
  clipboard: 'Zwischenablage',
  editClipboard: 'Zwischenablage bearbeiten',
  closeClipboardPanel: 'Panel der Zwischenablage schließen',
  addToClipboard: 'Zur Zwischenablage hinzufügen',
  addFromClipboard: 'Aus Zwischenablage hinzufügen',
  add: 'Hinzufügen',
  cancel: 'Abbrechen',
  save: 'Speichern',
  saveClipboardEntry: 'Eintrag in der Zwischenablage speichern',
  turnOn: 'Einschalten',
  turnOnClipboard: 'Zwischenablage einschalten',
  turnClipboardOn: 'Zwischenablage einschalten',
  turnClipboardOff: 'Zwischenablage ausschalten',
  deleteSelectedItems: 'Ausgewählte Elemente löschen',
  pinSelectedItems: 'Ausgewählte Elemente anheften',
  unpinSelectedItems: 'Ausgewählte Elemente lösen',
  pin: 'Anheften',
  unpin: 'Lösen',
  delete: 'Löschen',
  pinned: 'Angeheftet',
  recent: 'Zuletzt verwendet',
  selectItems: 'Elemente auswählen',
  selected: 'ausgewählt',
  tested: 'getestet',
  warning: 'Warnung',
  muted: 'abgedunkelt',
  closeSelection: 'Auswahl schließen',
  privateCopiesNotKept:
      'Privater Modus ist an: Kopien werden hier nicht gespeichert',
  clipboardKeepsForHour:
      'Behält, was Sie mit dieser Tastatur kopieren, für eine Stunde',
  noCopiedTextYet: 'Noch kein kopierter Text',
  panel: 'Panel',
  field: 'Feld',
  emoji: 'Emoji',
  emoticons: 'Emoticons',
  returnToLetters: 'Zurück zu den Buchstaben',
  backspace: 'Rücktaste',
  menu: 'Menü',
  textEditing: 'Textbearbeitung',
  privateMode: 'Privater Modus',
  undo: 'Rückgängig',
  redo: 'Wiederholen',
  oneHanded: 'Einhändig',
  resize: 'Größe ändern',
  floating: 'Schwebend',
  appearance: 'Darstellung',
  closeMenu: 'Menü schließen',
  page: 'Seite',
  themes: 'Designs',
  icons: 'Symbole',
  fonts: 'Schriften',
  closeAppearance: 'Darstellung schließen',
  languages: 'Sprachen',
  back: 'Zurück',
  moveCursorLeft: 'Cursor nach links bewegen',
  moveCursorRight: 'Cursor nach rechts bewegen',
  moveCursorUp: 'Cursor nach oben bewegen',
  moveCursorDown: 'Cursor nach unten bewegen',
  select: 'Auswählen',
  selectGroup: 'Gruppe auswählen',
  selectAll: 'Alles auswählen',
  copy: 'Kopieren',
  paste: 'Einfügen',
  moveToStartOfLine: 'Zum Zeilenanfang bewegen',
  moveToEndOfLine: 'Zum Zeilenende bewegen',
  deletePreviousWord: 'Vorheriges Wort löschen',
  useDeviceKeyboard: 'Geräte-Tastatur verwenden',
  hideKeyboard: 'Tastatur ausblenden',
);

const KeyboardStrings _portugueseStrings = KeyboardStrings(
  search: 'Pesquisar',
  searchEmoji: 'Pesquisar emoji',
  clearSearch: 'Limpar pesquisa',
  clipboard: 'Área de transferência',
  editClipboard: 'Editar área de transferência',
  closeClipboardPanel: 'Fechar painel da área de transferência',
  addToClipboard: 'Adicionar à área de transferência',
  addFromClipboard: 'Adicionar da área de transferência',
  add: 'Adicionar',
  cancel: 'Cancelar',
  save: 'Salvar',
  saveClipboardEntry: 'Salvar entrada da área de transferência',
  turnOn: 'Ligar',
  turnOnClipboard: 'Ligar área de transferência',
  turnClipboardOn: 'Ligar área de transferência',
  turnClipboardOff: 'Desligar área de transferência',
  deleteSelectedItems: 'Excluir itens selecionados',
  pinSelectedItems: 'Fixar itens selecionados',
  unpinSelectedItems: 'Desafixar itens selecionados',
  pin: 'Fixar',
  unpin: 'Desafixar',
  delete: 'Excluir',
  pinned: 'Fixados',
  recent: 'Recentes',
  selectItems: 'Selecionar itens',
  selected: 'selecionados',
  tested: 'testado',
  warning: 'alerta',
  muted: 'esmaecido',
  closeSelection: 'Fechar seleção',
  privateCopiesNotKept:
      'O modo privado está ativo: as cópias não são mantidas aqui',
  clipboardKeepsForHour:
      'Mantém o que você copia com este teclado por uma hora',
  noCopiedTextYet: 'Nenhum texto copiado ainda',
  panel: 'Painel',
  field: 'Campo',
  emoji: 'Emoji',
  emoticons: 'Emoticons',
  returnToLetters: 'Voltar às letras',
  backspace: 'Retroceder',
  menu: 'Menu',
  textEditing: 'Edição de texto',
  privateMode: 'Modo privado',
  undo: 'Desfazer',
  redo: 'Refazer',
  oneHanded: 'Com uma mão',
  resize: 'Redimensionar',
  floating: 'Flutuante',
  appearance: 'Aparência',
  closeMenu: 'Fechar menu',
  page: 'Página',
  themes: 'Temas',
  icons: 'Ícones',
  fonts: 'Fontes',
  closeAppearance: 'Fechar aparência',
  languages: 'Idiomas',
  back: 'Voltar',
  moveCursorLeft: 'Mover cursor para a esquerda',
  moveCursorRight: 'Mover cursor para a direita',
  moveCursorUp: 'Mover cursor para cima',
  moveCursorDown: 'Mover cursor para baixo',
  select: 'Selecionar',
  selectGroup: 'Selecionar grupo',
  selectAll: 'Selecionar tudo',
  copy: 'Copiar',
  paste: 'Colar',
  moveToStartOfLine: 'Ir para o início da linha',
  moveToEndOfLine: 'Ir para o fim da linha',
  deletePreviousWord: 'Excluir palavra anterior',
  useDeviceKeyboard: 'Usar o teclado do dispositivo',
  hideKeyboard: 'Ocultar o teclado',
);

const KeyboardStrings _arabicStrings = KeyboardStrings(
  search: 'بحث',
  searchEmoji: 'بحث عن رمز تعبيري',
  clearSearch: 'مسح البحث',
  clipboard: 'الحافظة',
  editClipboard: 'تعديل الحافظة',
  closeClipboardPanel: 'إغلاق لوحة الحافظة',
  addToClipboard: 'إضافة إلى الحافظة',
  addFromClipboard: 'إضافة من الحافظة',
  add: 'إضافة',
  cancel: 'إلغاء',
  save: 'حفظ',
  saveClipboardEntry: 'حفظ إدخال الحافظة',
  turnOn: 'تفعيل',
  turnOnClipboard: 'تفعيل الحافظة',
  turnClipboardOn: 'تفعيل الحافظة',
  turnClipboardOff: 'إيقاف الحافظة',
  deleteSelectedItems: 'حذف العناصر المحددة',
  pinSelectedItems: 'تثبيت العناصر المحددة',
  unpinSelectedItems: 'إلغاء تثبيت العناصر المحددة',
  pin: 'تثبيت',
  unpin: 'إلغاء التثبيت',
  delete: 'حذف',
  pinned: 'مثبّتة',
  recent: 'الأخيرة',
  selectItems: 'تحديد العناصر',
  selected: 'محددة',
  tested: 'تم اختباره',
  warning: 'تحذير',
  muted: 'باهت',
  closeSelection: 'إغلاق التحديد',
  privateCopiesNotKept: 'الوضع الخاص مفعّل: لا تُحفظ النسخ هنا',
  clipboardKeepsForHour: 'يحفظ ما تنسخه بهذه اللوحة لمدة ساعة',
  noCopiedTextYet: 'لا يوجد نص منسوخ بعد',
  panel: 'اللوحة',
  field: 'الحقل',
  emoji: 'الإيموجي',
  emoticons: 'الوجوه التعبيرية',
  returnToLetters: 'العودة إلى الحروف',
  backspace: 'مسح',
  menu: 'القائمة',
  textEditing: 'تحرير النص',
  privateMode: 'الوضع الخاص',
  undo: 'تراجع',
  redo: 'إعادة',
  oneHanded: 'بيد واحدة',
  resize: 'تغيير الحجم',
  floating: 'عائم',
  appearance: 'المظهر',
  closeMenu: 'إغلاق القائمة',
  page: 'صفحة',
  themes: 'السمات',
  icons: 'الأيقونات',
  fonts: 'الخطوط',
  closeAppearance: 'إغلاق المظهر',
  languages: 'اللغات',
  back: 'رجوع',
  moveCursorLeft: 'نقل المؤشر لليسار',
  moveCursorRight: 'نقل المؤشر لليمين',
  moveCursorUp: 'نقل المؤشر لأعلى',
  moveCursorDown: 'نقل المؤشر لأسفل',
  select: 'تحديد',
  selectGroup: 'تحديد المجموعة',
  selectAll: 'تحديد الكل',
  copy: 'نسخ',
  paste: 'لصق',
  moveToStartOfLine: 'الانتقال إلى بداية السطر',
  moveToEndOfLine: 'الانتقال إلى نهاية السطر',
  deletePreviousWord: 'حذف الكلمة السابقة',
  useDeviceKeyboard: 'استخدام لوحة الجهاز',
  hideKeyboard: 'إخفاء اللوحة',
);

const KeyboardStrings _koreanStrings = KeyboardStrings(
  search: '검색',
  searchEmoji: '이모지 검색',
  clearSearch: '검색 지우기',
  clipboard: '클립보드',
  editClipboard: '클립보드 편집',
  closeClipboardPanel: '클립보드 패널 닫기',
  addToClipboard: '클립보드에 추가',
  addFromClipboard: '클립보드에서 추가',
  add: '추가',
  cancel: '취소',
  save: '저장',
  saveClipboardEntry: '클립보드 항목 저장',
  turnOn: '켜기',
  turnOnClipboard: '클립보드 켜기',
  turnClipboardOn: '클립보드 켜기',
  turnClipboardOff: '클립보드 끄기',
  deleteSelectedItems: '선택한 항목 삭제',
  pinSelectedItems: '선택한 항목 고정',
  unpinSelectedItems: '선택한 항목 고정 해제',
  pin: '고정',
  unpin: '고정 해제',
  delete: '삭제',
  pinned: '고정됨',
  recent: '최근 항목',
  selectItems: '항목 선택',
  selected: '선택됨',
  tested: '테스트 완료',
  warning: '경고',
  muted: '흐리게 표시됨',
  closeSelection: '선택 닫기',
  privateCopiesNotKept: '비공개 모드: 복사본이 여기에 저장되지 않음',
  clipboardKeepsForHour: '이 키보드로 복사한 내용을 한 시간 동안 보관합니다',
  noCopiedTextYet: '아직 복사한 텍스트가 없음',
  panel: '패널',
  field: '입력란',
  emoji: '이모지',
  emoticons: '이모티콘',
  returnToLetters: '문자로 돌아가기',
  backspace: '백스페이스',
  menu: '메뉴',
  textEditing: '텍스트 편집',
  privateMode: '비공개 모드',
  undo: '실행 취소',
  redo: '다시 실행',
  oneHanded: '한손 모드',
  resize: '크기 조정',
  floating: '플로팅',
  appearance: '모양',
  closeMenu: '메뉴 닫기',
  page: '페이지',
  themes: '테마',
  icons: '아이콘',
  fonts: '글꼴',
  closeAppearance: '모양 닫기',
  languages: '언어',
  back: '뒤로',
  moveCursorLeft: '커서를 왼쪽으로 이동',
  moveCursorRight: '커서를 오른쪽으로 이동',
  moveCursorUp: '커서를 위로 이동',
  moveCursorDown: '커서를 아래로 이동',
  select: '선택',
  selectGroup: '그룹 선택',
  selectAll: '모두 선택',
  copy: '복사',
  paste: '붙여넣기',
  moveToStartOfLine: '줄 시작점으로 이동',
  moveToEndOfLine: '줄 끝으로 이동',
  deletePreviousWord: '이전 단어 삭제',
  useDeviceKeyboard: '기기 키보드 사용',
  hideKeyboard: '키보드 숨기기',
);

/// The languages a host offers, in picker order.
///
/// The registry is immutable: [languages] holds what it was created with,
/// a later language replacing an earlier one of the same id in place. The
/// host owns the instance and the selected language's id; the registry only
/// holds the choices and matches them to device locales.
@immutable
class KeyboardLanguageRegistry {
  /// Creates a registry holding [languages].
  ///
  /// A later language with the same [KeyboardLanguage.id] replaces an
  /// earlier one in place, keeping its position. [fallback] is what
  /// [resolve] returns when no locale matches; it defaults to
  /// [KeyboardLanguage.usEnglish].
  KeyboardLanguageRegistry(
    Iterable<KeyboardLanguage> languages, {
    KeyboardLanguage? fallback,
  }) : languages = List.unmodifiable(_replaceById(languages)),
       fallback = fallback ?? KeyboardLanguage.usEnglish;

  /// The registered languages, in the order pickers show them.
  final List<KeyboardLanguage> languages;

  /// The language [resolve] returns when no preferred locale matches.
  final KeyboardLanguage fallback;

  static List<KeyboardLanguage> _replaceById(
    Iterable<KeyboardLanguage> languages,
  ) {
    final result = <KeyboardLanguage>[];
    final indexById = <String, int>{};
    for (final language in languages) {
      final index = indexById[language.id];
      if (index == null) {
        indexById[language.id] = result.length;
        result.add(language);
      } else {
        result[index] = language;
      }
    }
    return result;
  }

  /// The language with [id], or null when [id] is null or none is
  /// registered.
  KeyboardLanguage? byId(String? id) {
    if (id == null) return null;
    for (final language in languages) {
      if (language.id == id) return language;
    }
    return null;
  }

  /// The language matching the first of [preferred] that any language
  /// answers to, or null when none matches.
  ///
  /// Each locale is tried in order, and for each, tags by decreasing
  /// specificity: exact `language-script-country`, then `language-country`,
  /// then `language-script`, then `language`. A language's tags are its
  /// [KeyboardLanguage.locales], or its [KeyboardLanguage.id] when that list
  /// is empty. Matching is case-insensitive, with `-` and `_` alike, and a
  /// language-only candidate also matches a regional or variant tag of the
  /// same language (`fr` matches `fr-bepo`). The first registered language
  /// wins a tie.
  KeyboardLanguage? match(List<Locale> preferred) {
    for (final locale in preferred) {
      for (final candidate in _candidates(locale)) {
        for (final language in languages) {
          final tags = language.locales.isEmpty
              ? [language.id]
              : language.locales;
          for (final tag in tags) {
            if (_matches(candidate, _normalize(tag))) return language;
          }
        }
      }
    }
    return null;
  }

  /// The best match for [preferred], or [fallback] when none matches.
  KeyboardLanguage resolve(List<Locale> preferred) =>
      match(preferred) ?? fallback;

  /// The tags of [locale], most specific first.
  static Iterable<String> _candidates(Locale locale) sync* {
    final language = locale.languageCode.toLowerCase();
    final script = locale.scriptCode?.toLowerCase();
    final country = locale.countryCode?.toLowerCase();
    if (script != null && country != null) yield '$language-$script-$country';
    if (country != null) yield '$language-$country';
    if (script != null) yield '$language-$script';
    yield language;
  }

  static String _normalize(String tag) =>
      tag.trim().replaceAll('_', '-').toLowerCase();

  static bool _matches(String candidate, String tag) {
    if (tag == candidate) return true;
    if (candidate.contains('-')) return false;
    return tag.split('-').first == candidate;
  }
}
