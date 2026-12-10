import 'package:flutter/widgets.dart';

import '../icons/keyboard_icons.dart';

/// One emoji entry with its display glyph, accessible name and search keywords.
@immutable
class EmojiEntry {
  /// Creates an emoji entry.
  const EmojiEntry(this.char, this.name, [this.keywords = const []]);

  /// The emoji grapheme inserted when tapped.
  final String char;

  /// The human-readable name spoken by screen readers and matched by search.
  final String name;

  /// Extra search terms for this emoji.
  final List<String> keywords;

  /// Whether this entry matches the normalized lowercase [query].
  bool matches(String query) {
    if (query.isEmpty) return true;
    if (char == query) return true;
    if (name.toLowerCase().contains(query)) return true;
    for (final keyword in keywords) {
      if (keyword.toLowerCase().contains(query)) return true;
    }
    return false;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmojiEntry && other.char == char && other.name == name;

  @override
  int get hashCode => Object.hash(char, name);

  @override
  String toString() => 'EmojiEntry($char, $name)';
}

/// A named category of emojis shown as a section and a top-bar tab.
@immutable
class EmojiCategory {
  /// Creates an emoji category.
  const EmojiCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.emojis,
  });

  /// Stable identifier for this category.
  final String id;

  /// Section heading and accessibility label for the tab.
  final String label;

  /// Icon shown in the top category strip.
  final IconData icon;

  /// Emojis in this category, in display order.
  final List<EmojiEntry> emojis;
}

/// Built-in emoji categories and kaomoji presets for `EmojiPanel`.
abstract final class EmojiCatalog {
  /// The default Gboard-style emoji categories.
  static const List<EmojiCategory> defaultCategories = [
    EmojiCategory(
      id: 'smileys',
      label: 'Smileys & Emotions',
      icon: KeyboardIcons.emojiEmotions,
      emojis: _smileys,
    ),
    EmojiCategory(
      id: 'people',
      label: 'People & Body',
      icon: KeyboardIcons.emojiPeople,
      emojis: _people,
    ),
    EmojiCategory(
      id: 'animals',
      label: 'Animals & Nature',
      icon: KeyboardIcons.emojiNature,
      emojis: _animals,
    ),
    EmojiCategory(
      id: 'food',
      label: 'Food & Drink',
      icon: KeyboardIcons.emojiFoodBeverage,
      emojis: _food,
    ),
    EmojiCategory(
      id: 'travel',
      label: 'Travel & Places',
      icon: KeyboardIcons.emojiTransportation,
      emojis: _travel,
    ),
    EmojiCategory(
      id: 'activities',
      label: 'Activities',
      icon: KeyboardIcons.emojiEvents,
      emojis: _activities,
    ),
    EmojiCategory(
      id: 'objects',
      label: 'Objects',
      icon: KeyboardIcons.emojiObjects,
      emojis: _objects,
    ),
    EmojiCategory(
      id: 'symbols',
      label: 'Symbols',
      icon: KeyboardIcons.emojiSymbols,
      emojis: _symbols,
    ),
    EmojiCategory(
      id: 'flags',
      label: 'Flags',
      icon: KeyboardIcons.emojiFlags,
      emojis: _flags,
    ),
  ];

  /// Built-in text emoticons (kaomoji) shown in the `:-)` tab, grouped
  /// by category for the sections of the kaomoji grid and its text tabs.
  static const List<EmojiCategory> defaultKaomojiCategories = [
    EmojiCategory(
      id: 'classic',
      label: 'Classic',
      icon: KeyboardIcons.sentimentSatisfied,
      emojis: [
        EmojiEntry(':-)', 'Smile', ['happy']),
        EmojiEntry(':-D', 'Big grin', ['laugh', 'happy']),
        EmojiEntry(';-)', 'Wink', ['flirt']),
        EmojiEntry(':-P', 'Tongue out', ['playful']),
        EmojiEntry(':-O', 'Surprised', ['shock']),
        EmojiEntry(':-(', 'Sad', ['frown']),
        EmojiEntry(":'(", 'Crying', ['tears', 'sad']),
        EmojiEntry(':-/', 'Unsure', ['skeptical']),
        EmojiEntry(':-*', 'Kiss', ['love']),
        EmojiEntry('<3', 'Heart', ['love']),
      ],
    ),
    EmojiCategory(
      id: 'smiling',
      label: 'Smiling',
      icon: KeyboardIcons.emojiEmotions,
      emojis: [
        EmojiEntry('(^_^)', 'Joyful', ['happy', 'smile']),
        EmojiEntry('(ᵔᴥᵔ)', 'Bear smile', ['cute', 'happy']),
        EmojiEntry('(•_•)', 'Stare', ['neutral']),
        EmojiEntry('ಠ_ಠ', 'Disapproval', ['look', 'serious']),
        EmojiEntry('(¬_¬)', 'Side eye', ['annoyed']),
        EmojiEntry('(⌐■_■)', 'Deal with it', ['cool', 'sunglasses']),
      ],
    ),
    EmojiCategory(
      id: 'love',
      label: 'Love',
      icon: KeyboardIcons.favorite,
      emojis: [
        EmojiEntry('(｡♥‿♥｡)', 'In love', ['heart', 'cute']),
        EmojiEntry('(づ｡◕‿‿◕｡)づ', 'Hug', ['cute', 'love']),
        EmojiEntry('(ಥ﹏ಥ)', 'Tearing up', ['cry', 'sad']),
      ],
    ),
    EmojiCategory(
      id: 'gestures',
      label: 'Gestures',
      icon: KeyboardIcons.emojiPeople,
      emojis: [
        EmojiEntry(r'¯\_(ツ)_/¯', 'Shrug', ['whatever', 'idk']),
        EmojiEntry('(╯°□°）╯︵ ┻━┻', 'Table flip', ['angry', 'rage']),
        EmojiEntry('┬─┬ノ( º _ ºノ)', 'Put table back', ['calm']),
        EmojiEntry('(ง •̀_•́)ง', 'Fighting', ['determined']),
        EmojiEntry('(☞ﾟヮﾟ)☞', 'Pointing', ['ayy']),
      ],
    ),
  ];

  /// Searches [categories] for entries matching [query].
  static List<EmojiEntry> search(
    String query, {
    List<EmojiCategory> categories = defaultCategories,
  }) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return [for (final c in categories) ...c.emojis];
    }
    return [
      for (final category in categories)
        for (final entry in category.emojis)
          if (entry.matches(normalized)) entry,
    ];
  }

  static const List<EmojiEntry> _smileys = [
    EmojiEntry('😀', 'Grinning face', ['smile', 'happy']),
    EmojiEntry('😃', 'Grinning face with big eyes', ['smile', 'happy']),
    EmojiEntry('😄', 'Grinning face with smiling eyes', ['smile', 'happy']),
    EmojiEntry('😁', 'Beaming face', ['grin', 'happy']),
    EmojiEntry('😆', 'Grinning squinting face', ['laugh', 'haha']),
    EmojiEntry('😅', 'Grinning face with sweat', ['nervous', 'phew']),
    EmojiEntry('🤣', 'Rolling on the floor laughing', ['rofl', 'lol']),
    EmojiEntry('😂', 'Face with tears of joy', ['lol', 'laugh', 'cry']),
    EmojiEntry('🙂', 'Slightly smiling face', ['smile']),
    EmojiEntry('🙃', 'Upside-down face', ['silly']),
    EmojiEntry('😉', 'Winking face', ['wink']),
    EmojiEntry('😊', 'Smiling face with smiling eyes', ['blush', 'happy']),
    EmojiEntry('😇', 'Smiling face with halo', ['angel', 'innocent']),
    EmojiEntry('🥰', 'Smiling face with hearts', ['love', 'adore']),
    EmojiEntry('😍', 'Heart eyes', ['love', 'crush']),
    EmojiEntry('🤩', 'Star-struck', ['wow', 'excited']),
    EmojiEntry('😘', 'Face blowing a kiss', ['kiss', 'love']),
    EmojiEntry('😋', 'Face savoring food', ['yum', 'tongue']),
    EmojiEntry('😜', 'Winking face with tongue', ['crazy', 'silly']),
    EmojiEntry('🤪', 'Zany face', ['goofy', 'silly']),
    EmojiEntry('🤗', 'Hugging face', ['hug']),
    EmojiEntry('🤔', 'Thinking face', ['hmm', 'think']),
    EmojiEntry('😐', 'Neutral face', ['meh']),
    EmojiEntry('😑', 'Expressionless face', ['blank']),
    EmojiEntry('🙄', 'Face with rolling eyes', ['eyeroll']),
    EmojiEntry('😏', 'Smirking face', ['smirk']),
    EmojiEntry('😴', 'Sleeping face', ['sleep', 'zzz', 'tired']),
    EmojiEntry('🤤', 'Drooling face', ['drool']),
    EmojiEntry('😌', 'Relieved face', ['calm', 'peace']),
    EmojiEntry('😎', 'Smiling face with sunglasses', ['cool']),
    EmojiEntry('🥳', 'Partying face', ['party', 'celebrate']),
    EmojiEntry('🥺', 'Pleading face', ['puppy', 'please']),
    EmojiEntry('😢', 'Crying face', ['sad', 'tear']),
    EmojiEntry('😭', 'Loudly crying face', ['sob', 'sad', 'tears']),
    EmojiEntry('😱', 'Face screaming in fear', ['shock', 'scared']),
    EmojiEntry('😡', 'Enraged face', ['angry', 'mad']),
    EmojiEntry('🤬', 'Face with symbols on mouth', ['swear', 'angry']),
    EmojiEntry('🤯', 'Exploding head', ['mindblown', 'shock']),
    EmojiEntry('😷', 'Face with medical mask', ['sick', 'mask']),
    EmojiEntry('🤒', 'Face with thermometer', ['sick', 'fever']),
    EmojiEntry('🤮', 'Face vomiting', ['sick', 'gross']),
    EmojiEntry('👻', 'Ghost', ['spooky', 'halloween']),
    EmojiEntry('💀', 'Skull', ['dead', 'skeleton']),
    EmojiEntry('💩', 'Pile of poo', ['poop']),
    EmojiEntry('🤡', 'Clown face', ['clown']),
  ];

  static const List<EmojiEntry> _people = [
    EmojiEntry('👋', 'Waving hand', ['hello', 'hi', 'bye']),
    EmojiEntry('🤚', 'Raised back of hand', ['stop']),
    EmojiEntry('✋', 'Raised hand', ['high five', 'stop']),
    EmojiEntry('👌', 'OK hand', ['ok', 'nice']),
    EmojiEntry('🤌', 'Pinched fingers', ['italian']),
    EmojiEntry('✌️', 'Victory hand', ['peace']),
    EmojiEntry('🤞', 'Crossed fingers', ['luck', 'hope']),
    EmojiEntry('🤟', 'Love-you gesture', ['love']),
    EmojiEntry('🤘', 'Sign of the horns', ['rock']),
    EmojiEntry('🤙', 'Call me hand', ['shaka', 'call']),
    EmojiEntry('👍', 'Thumbs up', ['yes', 'like', 'good']),
    EmojiEntry('👎', 'Thumbs down', ['no', 'dislike', 'bad']),
    EmojiEntry('👏', 'Clapping hands', ['applause', 'bravo']),
    EmojiEntry('🙌', 'Raising hands', ['hooray', 'celebrate']),
    EmojiEntry('🤝', 'Handshake', ['deal', 'agree']),
    EmojiEntry('🙏', 'Folded hands', ['please', 'thanks', 'pray']),
    EmojiEntry('💪', 'Flexed biceps', ['strong', 'muscle']),
    EmojiEntry('🫶', 'Heart hands', ['love']),
    EmojiEntry('👀', 'Eyes', ['look', 'see']),
    EmojiEntry('🧠', 'Brain', ['smart', 'think']),
    EmojiEntry('👶', 'Baby', ['child']),
    EmojiEntry('👧', 'Girl', ['child']),
    EmojiEntry('👦', 'Boy', ['child']),
    EmojiEntry('👩', 'Woman', ['person']),
    EmojiEntry('👨', 'Man', ['person']),
    EmojiEntry('👩‍💻', 'Woman technologist', ['coder', 'developer']),
    EmojiEntry('👨‍💻', 'Man technologist', ['coder', 'developer']),
    EmojiEntry('👩‍🔬', 'Woman scientist', ['lab', 'science']),
    EmojiEntry('🧑‍🔬', 'Scientist', ['lab', 'science']),
    EmojiEntry('🏃', 'Person running', ['run', 'fast']),
    EmojiEntry('💃', 'Woman dancing', ['dance', 'party']),
    EmojiEntry('🕺', 'Man dancing', ['dance', 'party']),
    EmojiEntry('🤦', 'Person facepalming', ['facepalm']),
    EmojiEntry('🤷', 'Person shrugging', ['shrug', 'idk']),
    EmojiEntry('🙋', 'Person raising hand', ['question']),
    EmojiEntry('🙇', 'Person bowing', ['sorry', 'respect']),
  ];

  static const List<EmojiEntry> _animals = [
    EmojiEntry('🐶', 'Dog face', ['puppy', 'pet']),
    EmojiEntry('🐱', 'Cat face', ['kitty', 'pet']),
    EmojiEntry('🐭', 'Mouse face', ['rodent']),
    EmojiEntry('🐹', 'Hamster', ['pet']),
    EmojiEntry('🐰', 'Rabbit face', ['bunny']),
    EmojiEntry('🦊', 'Fox', ['animal']),
    EmojiEntry('🐻', 'Bear', ['animal']),
    EmojiEntry('🐼', 'Panda', ['bear']),
    EmojiEntry('🐨', 'Koala', ['animal']),
    EmojiEntry('🐯', 'Tiger face', ['cat']),
    EmojiEntry('🦁', 'Lion', ['cat']),
    EmojiEntry('🐮', 'Cow face', ['farm']),
    EmojiEntry('🐷', 'Pig face', ['farm']),
    EmojiEntry('🐸', 'Frog', ['animal']),
    EmojiEntry('🐵', 'Monkey face', ['ape']),
    EmojiEntry('🦍', 'Gorilla', ['ape']),
    EmojiEntry('🐔', 'Chicken', ['bird']),
    EmojiEntry('🐧', 'Penguin', ['bird']),
    EmojiEntry('🦆', 'Duck', ['bird']),
    EmojiEntry('🦅', 'Eagle', ['bird']),
    EmojiEntry('🦉', 'Owl', ['bird']),
    EmojiEntry('🐝', 'Honeybee', ['bee', 'bug']),
    EmojiEntry('🦋', 'Butterfly', ['bug']),
    EmojiEntry('🐢', 'Turtle', ['slow']),
    EmojiEntry('🐍', 'Snake', ['reptile']),
    EmojiEntry('🐙', 'Octopus', ['sea']),
    EmojiEntry('🐬', 'Dolphin', ['sea']),
    EmojiEntry('🐳', 'Spouting whale', ['sea']),
    EmojiEntry('🌸', 'Cherry blossom', ['flower', 'spring']),
    EmojiEntry('🌹', 'Rose', ['flower', 'love']),
    EmojiEntry('🌻', 'Sunflower', ['flower']),
    EmojiEntry('🌲', 'Evergreen tree', ['nature', 'forest']),
    EmojiEntry('🌴', 'Palm tree', ['beach', 'tropical']),
    EmojiEntry('🍀', 'Four leaf clover', ['luck']),
    EmojiEntry('🌈', 'Rainbow', ['weather']),
    EmojiEntry('🔥', 'Fire', ['hot', 'lit']),
    EmojiEntry('✨', 'Sparkles', ['magic', 'shiny']),
    EmojiEntry('⭐', 'Star', ['night']),
    EmojiEntry('🌙', 'Crescent moon', ['night']),
    EmojiEntry('☀️', 'Sun', ['weather', 'hot']),
    EmojiEntry('☔', 'Umbrella with rain drops', ['rain', 'weather']),
    EmojiEntry('❄️', 'Snowflake', ['cold', 'winter']),
  ];

  static const List<EmojiEntry> _food = [
    EmojiEntry('🍎', 'Red apple', ['fruit']),
    EmojiEntry('🍊', 'Tangerine', ['orange', 'fruit']),
    EmojiEntry('🍋', 'Lemon', ['fruit']),
    EmojiEntry('🍌', 'Banana', ['fruit']),
    EmojiEntry('🍉', 'Watermelon', ['fruit', 'summer']),
    EmojiEntry('🍇', 'Grapes', ['fruit']),
    EmojiEntry('🍓', 'Strawberry', ['fruit', 'berry']),
    EmojiEntry('🥝', 'Kiwi fruit', ['fruit']),
    EmojiEntry('🥑', 'Avocado', ['vegetable']),
    EmojiEntry('🥕', 'Carrot', ['vegetable']),
    EmojiEntry('🌽', 'Ear of corn', ['vegetable']),
    EmojiEntry('🍕', 'Pizza', ['food']),
    EmojiEntry('🍔', 'Hamburger', ['burger', 'fast food']),
    EmojiEntry('🍟', 'French fries', ['fast food']),
    EmojiEntry('🌭', 'Hot dog', ['fast food']),
    EmojiEntry('🌮', 'Taco', ['mexican']),
    EmojiEntry('🍜', 'Steaming bowl', ['ramen', 'noodles']),
    EmojiEntry('🍣', 'Sushi', ['japanese']),
    EmojiEntry('🍩', 'Doughnut', ['donut', 'sweet']),
    EmojiEntry('🍪', 'Cookie', ['sweet']),
    EmojiEntry('🎂', 'Birthday cake', ['cake', 'party']),
    EmojiEntry('🍰', 'Shortcake', ['cake', 'dessert']),
    EmojiEntry('🍫', 'Chocolate bar', ['sweet']),
    EmojiEntry('🍦', 'Soft ice cream', ['dessert']),
    EmojiEntry('☕', 'Hot beverage', ['coffee', 'tea']),
    EmojiEntry('🍵', 'Teacup without handle', ['tea', 'matcha']),
    EmojiEntry('🧋', 'Bubble tea', ['boba']),
    EmojiEntry('🍺', 'Beer mug', ['drink']),
    EmojiEntry('🍷', 'Wine glass', ['drink']),
    EmojiEntry('🥂', 'Clinking glasses', ['cheers', 'toast']),
  ];

  static const List<EmojiEntry> _travel = [
    EmojiEntry('🚗', 'Automobile', ['car', 'drive']),
    EmojiEntry('🚕', 'Taxi', ['cab']),
    EmojiEntry('🚌', 'Bus', ['transit']),
    EmojiEntry('🚲', 'Bicycle', ['bike']),
    EmojiEntry('🚀', 'Rocket', ['space', 'launch']),
    EmojiEntry('✈️', 'Airplane', ['flight', 'travel']),
    EmojiEntry('🚢', 'Ship', ['boat', 'cruise']),
    EmojiEntry('🚆', 'Train', ['rail']),
    EmojiEntry('🏠', 'House', ['home']),
    EmojiEntry('🏢', 'Office building', ['work']),
    EmojiEntry('🏥', 'Hospital', ['health']),
    EmojiEntry('🏫', 'School', ['education']),
    EmojiEntry('🏖️', 'Beach with umbrella', ['vacation', 'summer']),
    EmojiEntry('🏔️', 'Snow-capped mountain', ['nature']),
    EmojiEntry('🗽', 'Statue of Liberty', ['new york']),
    EmojiEntry('🗼', 'Tokyo tower', ['japan']),
    EmojiEntry('🌍', 'Globe showing Europe-Africa', ['earth', 'world']),
    EmojiEntry('🗺️', 'World map', ['travel']),
    EmojiEntry('🧭', 'Compass', ['direction']),
    EmojiEntry('⛽', 'Fuel pump', ['gas']),
  ];

  static const List<EmojiEntry> _activities = [
    EmojiEntry('⚽', 'Soccer ball', ['football', 'sport']),
    EmojiEntry('🏀', 'Basketball', ['sport']),
    EmojiEntry('🏈', 'American football', ['sport']),
    EmojiEntry('⚾', 'Baseball', ['sport']),
    EmojiEntry('🎾', 'Tennis', ['sport']),
    EmojiEntry('🏐', 'Volleyball', ['sport']),
    EmojiEntry('🏆', 'Trophy', ['win', 'award']),
    EmojiEntry('🥇', '1st place medal', ['gold', 'win']),
    EmojiEntry('🎯', 'Bullseye', ['target', 'goal']),
    EmojiEntry('🎮', 'Video game', ['gaming', 'controller']),
    EmojiEntry('🎲', 'Game die', ['dice', 'luck']),
    EmojiEntry('🧩', 'Puzzle piece', ['game']),
    EmojiEntry('🎨', 'Artist palette', ['art', 'paint']),
    EmojiEntry('🎸', 'Guitar', ['music']),
    EmojiEntry('🎹', 'Musical keyboard', ['piano', 'music']),
    EmojiEntry('🎤', 'Microphone', ['sing', 'karaoke']),
    EmojiEntry('🎧', 'Headphone', ['music', 'audio']),
    EmojiEntry('🎬', 'Clapper board', ['movie', 'film']),
    EmojiEntry('🎉', 'Party popper', ['celebrate', 'congrats']),
    EmojiEntry('🎁', 'Wrapped gift', ['present', 'birthday']),
    EmojiEntry('🎈', 'Balloon', ['party']),
  ];

  static const List<EmojiEntry> _objects = [
    EmojiEntry('📱', 'Mobile phone', ['smartphone']),
    EmojiEntry('💻', 'Laptop', ['computer', 'work']),
    EmojiEntry('⌨️', 'Keyboard', ['type']),
    EmojiEntry('🖥️', 'Desktop computer', ['monitor']),
    EmojiEntry('📷', 'Camera', ['photo']),
    EmojiEntry('💡', 'Light bulb', ['idea']),
    EmojiEntry('🔋', 'Battery', ['power']),
    EmojiEntry('🔌', 'Electric plug', ['power']),
    EmojiEntry('📚', 'Books', ['read', 'study']),
    EmojiEntry('📓', 'Notebook', ['notes']),
    EmojiEntry('📗', 'Green book', ['read']),
    EmojiEntry('📝', 'Memo', ['note', 'write']),
    EmojiEntry('📎', 'Paperclip', ['attach']),
    EmojiEntry('📌', 'Pushpin', ['pin']),
    EmojiEntry('✂️', 'Scissors', ['cut']),
    EmojiEntry('🔒', 'Locked', ['security', 'private']),
    EmojiEntry('🔑', 'Key', ['password', 'unlock']),
    EmojiEntry('🔨', 'Hammer', ['tool']),
    EmojiEntry('⚙️', 'Gear', ['settings']),
    EmojiEntry('🔬', 'Microscope', ['science', 'lab']),
    EmojiEntry('💎', 'Gem stone', ['diamond', 'jewel']),
    EmojiEntry('📦', 'Package', ['box', 'delivery']),
    EmojiEntry('💰', 'Money bag', ['cash', 'rich']),
    EmojiEntry('💳', 'Credit card', ['pay']),
    EmojiEntry('✉️', 'Envelope', ['mail', 'email']),
    EmojiEntry('⏰', 'Alarm clock', ['time', 'wake']),
    EmojiEntry('📅', 'Calendar', ['date', 'schedule']),
  ];

  static const List<EmojiEntry> _symbols = [
    EmojiEntry('❤️', 'Red heart', ['love']),
    EmojiEntry('🧡', 'Orange heart', ['love']),
    EmojiEntry('💛', 'Yellow heart', ['love']),
    EmojiEntry('💚', 'Green heart', ['love']),
    EmojiEntry('💙', 'Blue heart', ['love']),
    EmojiEntry('💜', 'Purple heart', ['love']),
    EmojiEntry('🖤', 'Black heart', ['love']),
    EmojiEntry('🤍', 'White heart', ['love']),
    EmojiEntry('💕', 'Two hearts', ['love']),
    EmojiEntry('💔', 'Broken heart', ['sad']),
    EmojiEntry('💯', 'Hundred points', ['100', 'perfect']),
    EmojiEntry('💢', 'Anger symbol', ['mad']),
    EmojiEntry('💥', 'Collision', ['boom']),
    EmojiEntry('💫', 'Dizzy', ['star']),
    EmojiEntry('💬', 'Speech balloon', ['chat', 'talk']),
    EmojiEntry('✅', 'Check mark button', ['yes', 'done']),
    EmojiEntry('✔️', 'Check mark', ['yes', 'ok']),
    EmojiEntry('❌', 'Cross mark', ['no', 'cancel', 'wrong']),
    EmojiEntry('⚠️', 'Warning', ['alert', 'caution']),
    EmojiEntry('❗', 'Red exclamation mark', ['important']),
    EmojiEntry('❓', 'Red question mark', ['question']),
    EmojiEntry('➕', 'Plus', ['add']),
    EmojiEntry('➖', 'Minus', ['subtract']),
    EmojiEntry('🎵', 'Musical note', ['music']),
    EmojiEntry('🎶', 'Musical notes', ['music']),
    EmojiEntry('♻️', 'Recycling symbol', ['green']),
    EmojiEntry('🔔', 'Bell', ['notification']),
  ];

  static const List<EmojiEntry> _flags = [
    EmojiEntry('🏳️', 'White flag', ['surrender']),
    EmojiEntry('🏴', 'Black flag', ['flag']),
    EmojiEntry('🏁', 'Chequered flag', ['race', 'finish']),
    EmojiEntry('🚩', 'Triangular flag', ['red flag']),
    EmojiEntry('🇺🇸', 'United States', ['usa', 'us']),
    EmojiEntry('🇬🇧', 'United Kingdom', ['uk', 'britain']),
    EmojiEntry('🇮🇩', 'Indonesia', ['id']),
    EmojiEntry('🇯🇵', 'Japan', ['jp']),
    EmojiEntry('🇰🇷', 'South Korea', ['kr']),
    EmojiEntry('🇨🇳', 'China', ['cn']),
    EmojiEntry('🇮🇳', 'India', ['in']),
    EmojiEntry('🇩🇪', 'Germany', ['de']),
    EmojiEntry('🇫🇷', 'France', ['fr']),
    EmojiEntry('🇪🇸', 'Spain', ['es']),
    EmojiEntry('🇮🇹', 'Italy', ['it']),
    EmojiEntry('🇧🇷', 'Brazil', ['br']),
    EmojiEntry('🇨🇦', 'Canada', ['ca']),
    EmojiEntry('🇦🇺', 'Australia', ['au']),
  ];
}
