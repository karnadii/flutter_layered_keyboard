import 'package:flutter/services.dart';

/// A KLE board and the physical key of each of its slots, in file order.
///
/// The example app's keyboard tester drew these boards; here they are the
/// expected answer of the physical-key inference.
class TesterLayoutFixture {
  const TesterLayoutFixture(this.name, this.source, this.physicalKeys);

  /// The board's name, as in "ANSI".
  final String name;

  /// The KLE source.
  final String source;

  /// The physical key at each key, in the source's file order.
  final List<PhysicalKeyboardKey> physicalKeys;
}

/// The full-size US ANSI board, 104 keys.
final ansiTesterLayout = TesterLayoutFixture(
  'ANSI',
  ansiTesterSource,
  _physical(_ansiRows),
);

/// The full-size ISO board, 105 keys: a stepped Enter, a short left
/// Shift with the extra key beside it, and the key left of Enter.
final isoTesterLayout = TesterLayoutFixture(
  'ISO',
  isoTesterSource,
  _physical(_isoRows),
);

List<PhysicalKeyboardKey> _physical(List<List<PhysicalKeyboardKey>> rows) => [
  for (final row in rows) ...row,
];

typedef _P = PhysicalKeyboardKey;

const _functionRow = [
  _P.escape, _P.f1, _P.f2, _P.f3, _P.f4, _P.f5, _P.f6, _P.f7, _P.f8, //
  _P.f9, _P.f10, _P.f11, _P.f12, _P.printScreen, _P.scrollLock, _P.pause,
];
const _numberRow = [
  _P.backquote, _P.digit1, _P.digit2, _P.digit3, _P.digit4, _P.digit5, //
  _P.digit6, _P.digit7, _P.digit8, _P.digit9, _P.digit0, _P.minus,
  _P.equal, _P.backspace, _P.insert, _P.home, _P.pageUp, _P.numLock,
  _P.numpadDivide, _P.numpadMultiply, _P.numpadSubtract,
];
const _qwerty = [
  _P.tab, _P.keyQ, _P.keyW, _P.keyE, _P.keyR, _P.keyT, _P.keyY, _P.keyU, //
  _P.keyI, _P.keyO, _P.keyP, _P.bracketLeft, _P.bracketRight,
];
const _navAndPad7 = [
  _P.delete, _P.end, _P.pageDown, _P.numpad7, _P.numpad8, _P.numpad9, //
  _P.numpadAdd,
];
const _home = [
  _P.capsLock, _P.keyA, _P.keyS, _P.keyD, _P.keyF, _P.keyG, _P.keyH, //
  _P.keyJ, _P.keyK, _P.keyL, _P.semicolon, _P.quote,
];
const _pad4 = [_P.numpad4, _P.numpad5, _P.numpad6];
const _bottomLetters = [
  _P.keyZ, _P.keyX, _P.keyC, _P.keyV, _P.keyB, _P.keyN, _P.keyM, //
  _P.comma, _P.period, _P.slash, _P.shiftRight, _P.arrowUp, _P.numpad1,
  _P.numpad2, _P.numpad3, _P.numpadEnter,
];
const _modifierRow = [
  _P.controlLeft, _P.metaLeft, _P.altLeft, _P.space, _P.altRight, //
  _P.metaRight, _P.contextMenu, _P.controlRight, _P.arrowLeft,
  _P.arrowDown, _P.arrowRight, _P.numpad0, _P.numpadDecimal,
];

const _ansiRows = [
  _functionRow,
  _numberRow,
  [..._qwerty, _P.backslash, ..._navAndPad7],
  [..._home, _P.enter, ..._pad4],
  [_P.shiftLeft, ..._bottomLetters],
  _modifierRow,
];

// On ISO boards the key left of Enter reports as Backslash, and the
// extra key beside the left Shift as IntlBackslash.
const _isoRows = [
  _functionRow,
  _numberRow,
  [..._qwerty, _P.enter, ..._navAndPad7],
  [..._home, _P.backslash, ..._pad4],
  [_P.shiftLeft, _P.intlBackslash, ..._bottomLetters],
  _modifierRow,
];

const _functionKle = r'''
["Esc",{x:1},"F1","F2","F3","F4",{x:0.5},"F5","F6","F7","F8",{x:0.5},"F9","F10","F11","F12",{x:0.25},"PrtSc","Scroll Lock","Pause"],''';
const _numberKle = r'''
[{y:0.5},"~\n`","!\n1","@\n2","#\n3","$\n4","%\n5","^\n6","&\n7","*\n8","(\n9",")\n0","_\n-","+\n=",{w:2},"Backspace",{x:0.25},"Insert","Home","PgUp",{x:0.25},"Num Lock","/","*","-"],''';
const _modifierKle = r'''
[{w:1.25},"Ctrl",{w:1.25},"Win",{w:1.25},"Alt",{w:6.25},"",{w:1.25},"Alt",{w:1.25},"Win",{w:1.25},"Menu",{w:1.25},"Ctrl",{x:0.25},"←","↓","→",{x:0.25,w:2},"0\nIns",".\nDel"]''';
const _bottomKle =
    r'''"Z","X","C","V","B","N","M","<\n,",">\n.","?\n/",{w:2.75},"Shift",{x:1.25},"↑",{x:1.25},"1\nEnd","2\n↓","3\nPgDn",{h:2},"Enter"],''';
const _qwertyKle = r'''
[{w:1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","{\n[","}\n]",''';
const _navKle =
    r'''{x:0.25},"Delete","End","PgDn",{x:0.25},"7\nHome","8\n↑","9\nPgUp",{h:2},"+"],''';
const _homeKle = r'''
[{w:1.75},"Caps Lock","A","S","D","F","G","H","J","K","L",":\n;","\"\n'",''';

/// The ANSI source.
const ansiTesterSource =
    '$_functionKle$_numberKle$_qwertyKle'
    r'''{w:1.5},"|\n\\",'''
    '$_navKle$_homeKle'
    r'''{w:2.25},"Enter",{x:3.5},"4\n←","5","6\n→"],'''
    '\n'
    r'''[{w:2.25},"Shift",'''
    '$_bottomKle$_modifierKle';

/// The ISO source.
const isoTesterSource =
    '$_functionKle$_numberKle$_qwertyKle'
    r'''{x:0.25,w:1.25,h:2,w2:1.5,h2:1,x2:-0.25},"Enter",'''
    '$_navKle$_homeKle'
    r'''"~\n#",{x:4.75},"4\n←","5","6\n→"],'''
    '\n'
    r'''[{w:1.25},"Shift","|\n\\",'''
    '$_bottomKle$_modifierKle';

/// A 60% ANSI block: no function row, number pad or navigation cluster.
const sixtyPercentSource = '''
[
 ["~\\n`","!\\n1","@\\n2","#\\n3","\$\\n4","%\\n5","^\\n6","&\\n7","*\\n8","(\\n9",")\\n0","_\\n-","+\\n=",{"w":2},"Backspace"],
 [{"w":1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","{\\n[","}\\n]",{"w":1.5},"|\\n\\\\"],
 [{"w":1.75},"Caps Lock","A","S","D","F","G","H","J","K","L",":\\n;","\\"\\n'",{"w":2.25},"Enter"],
 [{"w":2.25},"Shift","Z","X","C","V","B","N","M","<\\n,",">\\n.","?\\n/",{"w":2.75},"Shift"],
 [{"w":1.25},"Ctrl",{"w":1.25},"Win",{"w":1.25},"Alt",{"w":6.25},"",{"w":1.25},"Alt",{"w":1.25},"Win",{"w":1.25},"Menu",{"w":1.25},"Ctrl"]
]
''';

/// A tenkeyless ANSI board: the 60% block, a navigation cluster and arrows.
const tklSource = '''
[
 ["Esc",{"x":1},"F1","F2","F3","F4",{"x":0.5},"F5","F6","F7","F8",{"x":0.5},"F9","F10","F11","F12",{"x":0.25},"PrtSc","Scroll Lock","Pause"],
 [{"y":0.5},"~\\n`","!\\n1","@\\n2","#\\n3","\$\\n4","%\\n5","^\\n6","&\\n7","*\\n8","(\\n9",")\\n0","_\\n-","+\\n=",{"w":2},"Backspace",{"x":0.25},"Insert","Home","PgUp"],
 [{"w":1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","{\\n[","}\\n]",{"w":1.5},"|\\n\\\\",{"x":0.25},"Delete","End","PgDn"],
 [{"w":1.75},"Caps Lock","A","S","D","F","G","H","J","K","L",":\\n;","\\"\\n'",{"w":2.25},"Enter"],
 [{"w":2.25},"Shift","Z","X","C","V","B","N","M","<\\n,",">\\n.","?\\n/",{"w":2.75},"Shift",{"x":0.25},"↑"],
 [{"w":1.25},"Ctrl",{"w":1.25},"Win",{"w":1.25},"Alt",{"w":6.25},"",{"w":1.25},"Alt",{"w":1.25},"Win",{"w":1.25},"Menu",{"w":1.25},"Ctrl",{"x":0.25},"←","↓","→"]
]
''';

/// An Alice-style board: each half is its own rotated row, and the right
/// rows are pulled back up beside the left ones.
const aliceSource = '''
[
 [{"r":-6,"rx":1,"ry":3},"Q","W","E","R","T"],
 [{"r":6,"rx":10,"ry":3,"y":-1},"Y","U","I","O","P"],
 [{"r":-6,"rx":1.5,"ry":3},"A","S","D","F","G"],
 [{"r":6,"rx":9.5,"ry":3,"y":-1},"H","J","K","L",":\\n;"],
 [{"r":-6,"rx":2,"ry":3},"Z","X","C","V","B"],
 [{"r":6,"rx":9,"ry":3,"y":-1},"N","M","<\\n,",">\\n.","?\\n/"],
 [{"r":-6,"rx":2.5,"ry":3},"Ctrl","Alt"],
 [{"r":6,"rx":9.5,"ry":3,"y":-1},{"w":4},"","Alt","Ctrl"]
]
''';

/// A standalone number pad.
const numpadSource = '''
[
 ["Num Lock","/","*","-"],
 ["7\\nHome","8\\n↑","9\\nPgUp",{"h":2},"+"],
 ["4\\n←","5","6\\n→"],
 ["1\\nEnd","2\\n↓","3\\nPgDn",{"h":2},"Enter"],
 [{"w":2},"0\\nIns",".\\nDel"]
]
''';

/// The number pad on the left of a few main-block keys.
const leftHandPadSource = '''
[
 ["Num Lock","/","*","-",{"x":1},"Q","W"],
 ["7\\nHome","8\\n↑","9\\nPgUp",{"h":2},"+",{"x":1},"A","S"],
 ["4\\n←","5","6\\n→",{"x":1},"Z","X"],
 ["1\\nEnd","2\\n↓","3\\nPgDn",{"h":2},"Enter",{"x":1},"C","V"],
 [{"w":2},"0\\nIns",".\\nDel",{"x":1},"B","N"]
]
''';
