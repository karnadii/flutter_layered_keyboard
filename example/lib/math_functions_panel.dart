import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'math_keymap.dart';

/// One pickable entry of the functions panel: what it shows, what a
/// search matches it by, and the action it dispatches.
class _Entry {
  const _Entry(this.label, this.search, this.action);

  final String label;
  final String search;
  final KeyboardAction action;
}

KeyboardAction _fn(String name) =>
    KeyboardAction.custom(MathActionIds.fn, data: {'name': name});

KeyboardAction _char(String value) => KeyboardAction.character(value);

KeyboardAction _custom(String id) => KeyboardAction.custom(id);

/// The Greek letters of the panel's Constants section, by name.
const _greek = <String, String>{
  'alpha': 'α',
  'beta': 'β',
  'gamma': 'γ',
  'delta': 'δ',
  'epsilon': 'ε',
  'zeta': 'ζ',
  'eta': 'η',
  'theta': 'θ',
  'iota': 'ι',
  'kappa': 'κ',
  'lambda': 'λ',
  'mu': 'μ',
  'nu': 'ν',
  'xi': 'ξ',
  'omicron': 'ο',
  'pi': 'π',
  'rho': 'ρ',
  'sigma': 'σ',
  'tau': 'τ',
  'upsilon': 'υ',
  'phi': 'φ',
  'chi': 'χ',
  'psi': 'ψ',
  'omega': 'ω',
  'final sigma': 'ς',
};

/// The sections of the functions panel, frequent first: the old radial
/// menu's eight, then the long tail the functions layer used to carry.
List<(String, List<_Entry>)> _sections(List<String> history) => [
  (
    'Frequent',
    [
      _Entry('sin', 'sin sine', _fn('sin')),
      _Entry('cos', 'cos cosine', _fn('cos')),
      _Entry('tan', 'tan tangent', _fn('tan')),
      _Entry('ln', 'ln natural log', _fn('ln')),
      _Entry('log', 'log logarithm', _fn('log')),
      _Entry('√', 'sqrt square root', _custom(MathActionIds.sqrt)),
      _Entry('∫', 'integral int', _custom(MathActionIds.integral)),
      _Entry('∑', 'sum summation', _custom(MathActionIds.sum)),
      _Entry('π', 'pi', _char('π')),
      _Entry('ans', 'ans answer', _custom(MathActionIds.ans)),
    ],
  ),
  (
    'Trig',
    [
      for (final (label, name, words) in const [
        ('sin', 'sin', 'sine'),
        ('cos', 'cos', 'cosine'),
        ('tan', 'tan', 'tangent'),
        ('csc', 'csc', 'cosecant'),
        ('sec', 'sec', 'secant'),
        ('cot', 'cot', 'cotangent'),
        ('sin⁻¹', 'asin', 'inverse sine arcsin'),
        ('cos⁻¹', 'acos', 'inverse cosine arccos'),
        ('tan⁻¹', 'atan', 'inverse tangent arctan'),
        ('csc⁻¹', 'acsc', 'inverse cosecant'),
        ('sec⁻¹', 'asec', 'inverse secant'),
        ('cot⁻¹', 'acot', 'inverse cotangent'),
        ('sinh', 'sinh', 'hyperbolic sine'),
        ('cosh', 'cosh', 'hyperbolic cosine'),
        ('tanh', 'tanh', 'hyperbolic tangent'),
        ('csch', 'csch', 'hyperbolic cosecant'),
        ('sech', 'sech', 'hyperbolic secant'),
        ('coth', 'coth', 'hyperbolic cotangent'),
      ])
        _Entry(label, '$name $words', _fn(name)),
    ],
  ),
  (
    'Logs and powers',
    [
      _Entry('ln', 'ln natural log', _fn('ln')),
      _Entry('log', 'log logarithm', _fn('log')),
      _Entry('log₂', 'log2 log base 2', _fn('log2')),
      _Entry('log₁₀', 'log10 log base 10', _fn('log10')),
      _Entry('exp', 'exp exponential', _fn('exp')),
      _Entry('eⁿ', 'e power exp', _custom(MathActionIds.expE)),
      _Entry('10ⁿ', '10 power', _custom(MathActionIds.exp10)),
      _Entry('2ⁿ', '2 power', _custom(MathActionIds.exp2)),
      _Entry('xⁿ', 'power exponent', _custom(MathActionIds.power)),
      _Entry('xₙ', 'subscript index', _custom(MathActionIds.subscript)),
      _Entry('ⁿ√', 'nth root root', _custom(MathActionIds.nthRoot)),
    ],
  ),
  (
    'Calculus and big operators',
    [
      _Entry('∫', 'integral int', _custom(MathActionIds.integral)),
      _Entry('∬', 'double integral', _custom(MathActionIds.doubleIntegral)),
      _Entry('∮', 'contour integral', _custom(MathActionIds.contourIntegral)),
      _Entry('d/dx', 'derivative diff', _custom(MathActionIds.derivative)),
      _Entry(
        '∂/∂x',
        'partial derivative',
        _custom(MathActionIds.partialDerivative),
      ),
      _Entry('lim', 'limit', _custom(MathActionIds.limit)),
      _Entry('∑', 'sum summation', _custom(MathActionIds.sum)),
      _Entry('∏', 'product prod', _custom(MathActionIds.product)),
    ],
  ),
  (
    'Number',
    [
      _Entry('|x|', 'abs absolute', _custom(MathActionIds.abs)),
      _Entry('‖x‖', 'norm', _custom(MathActionIds.norm)),
      _Entry('⌊x⌋', 'floor', _custom(MathActionIds.floor)),
      _Entry('⌈x⌉', 'ceil ceiling', _custom(MathActionIds.ceil)),
      _Entry('abs', 'abs absolute', _fn('abs')),
      _Entry('floor', 'floor', _fn('floor')),
      _Entry('ceil', 'ceil ceiling', _fn('ceil')),
      _Entry('min', 'min minimum', _fn('min')),
      _Entry('max', 'max maximum', _fn('max')),
      _Entry('mod', 'mod modulo remainder', _fn('mod')),
      _Entry('gcd', 'gcd greatest common divisor', _fn('gcd')),
      _Entry('lcm', 'lcm least common multiple', _fn('lcm')),
      _Entry('round', 'round', _fn('round')),
      _Entry('!', 'factorial', _char('!')),
    ],
  ),
  (
    'Constants and Greek',
    [
      _Entry('π', 'pi', _char('π')),
      _Entry('τ', 'tau', _char('τ')),
      _Entry('e', 'e euler', _char('e')),
      _Entry('i', 'i imaginary', _char('i')),
      _Entry('∞', 'infinity infty', _char('∞')),
      _Entry('°', 'degrees degree', _char('°')),
      for (final MapEntry(:key, :value) in _greek.entries)
        _Entry(value, key, _char(value)),
    ],
  ),
  (
    'Relations, sets and logic',
    [
      for (final symbol in const [
        '<',
        '>',
        '≤',
        '≥',
        '≠',
        '≈',
        '∈',
        '∉',
        '⊂',
        '⊆',
        '∪',
        '∩',
        '∀',
        '∃',
        '¬',
        '∧',
        '∨',
        '⇔',
        '→',
        '⇒',
        'ℝ',
        'ℤ',
        'ℕ',
      ])
        _Entry(symbol, symbol, _char(symbol)),
    ],
  ),
  (
    'Algebra',
    [
      _Entry('f(x)=', 'function definition', KeyboardAction.macro('f(x)=')),
      _Entry('′', 'prime derivative notation', _char("'")),
      _Entry('_', 'underscore subscript', _char('_')),
    ],
  ),
  (
    'Matrices',
    [
      _Entry(
        '[□]',
        'matrix 2x2',
        KeyboardAction.custom(
          MathActionIds.matrix,
          data: {'rows': 2, 'cols': 2},
        ),
      ),
      _Entry(
        '3×3',
        'matrix 3x3',
        KeyboardAction.custom(
          MathActionIds.matrix,
          data: {'rows': 3, 'cols': 3},
        ),
      ),
    ],
  ),
  if (history.isNotEmpty)
    (
      'History',
      [
        for (final expression in history)
          _Entry(expression, expression, KeyboardAction.macro(expression)),
      ],
    ),
];

/// The functions panel: a searchable, sectioned list of everything the
/// keypad itself does not carry, shown above the letters layer.
///
/// Typing on the letters below edits the panel's search box through
/// `KeyboardPanelContext.redirectTextTo`; picking an entry dispatches
/// its action through the controller (so the host places the cursor
/// inside the template, as a key press would). The panel stays open
/// for the next pick; only its back button closes it. Category tabs in
/// the header, beside the back button, follow the one scrolling list:
/// scrolling highlights the tab of the section at the top (and scrolls
/// the strip to it), tapping a tab scrolls the list to its section.
class MathFunctionsPanel extends StatefulWidget {
  /// Creates the functions panel for [panelContext].
  const MathFunctionsPanel({
    super.key,
    required this.panelContext,
    this.history = const [],
  });

  /// The panels a math keyboard registers: the functions panel.
  static Map<String, KeyboardPanel> panels({List<String> history = const []}) =>
      {
        MathPanelIds.functions: KeyboardPanel(
          // The panel header carries its own back button and aim toggle,
          // so the keyboard toolbar gives up its room while it is open.
          keepsToolbar: false,
          semanticLabel: 'Functions',
          keyLayerName: MathLayerIds.abc,
          headerHeight: 208,
          builder: (context, panelContext) =>
              MathFunctionsPanel(panelContext: panelContext, history: history),
        ),
      };

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Previous expressions a host offers for re-insertion.
  final List<String> history;

  @override
  State<MathFunctionsPanel> createState() => _MathFunctionsPanelState();
}

class _MathFunctionsPanelState extends State<MathFunctionsPanel> {
  static const KeyBinding _feedbackSample = KeyBinding(
    action: KeyboardAction.character(''),
  );

  final TextEditingController _search = TextEditingController();
  late final TextEditingControllerTarget _target;

  bool get _typingInPanel =>
      identical(widget.panelContext.controller.redirectedTextTarget, _target);

  bool _caretVisible = true;
  Timer? _caretTimer;

  /// The category the scroll position currently sits in.
  int _activeSection = 0;

  final ScrollController _listController = ScrollController();
  final ScrollController _tabController = ScrollController();
  final GlobalKey _listKey = GlobalKey();
  final List<GlobalKey> _sectionKeys = [];
  final List<GlobalKey> _tabKeys = [];

  /// Grows the section and tab key lists to [count], keeping the keys
  /// a section already had across rebuilds.
  void _ensureKeys(int count) {
    while (_sectionKeys.length < count) {
      _sectionKeys.add(GlobalKey());
    }
    while (_tabKeys.length < count) {
      _tabKeys.add(GlobalKey());
    }
  }

  /// The section [index]'s header into view at the list's top.
  void _scrollToSection(int index) {
    if (index < 0 || index >= _sectionKeys.length) return;
    final sectionContext = _sectionKeys[index].currentContext;
    if (sectionContext == null) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      sectionContext,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: 0,
    );
  }

  /// Scrolls the tab strip so tab [index] is in view.
  void _revealTab(int index) {
    if (index < 0 || index >= _tabKeys.length) return;
    final tabContext = _tabKeys[index].currentContext;
    if (tabContext == null) return;
    Scrollable.ensureVisible(
      tabContext,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      alignment: 0.5,
    );
  }

  /// Highlights the tab of the section at the list's top edge, as the
  /// emoji picker's strip follows its grid.
  bool _onListScroll(ScrollNotification notification) {
    if (_search.text.isNotEmpty || notification is! ScrollUpdateNotification) {
      return false;
    }
    final viewportObject = _listKey.currentContext?.findRenderObject();
    if (viewportObject is! RenderBox || !viewportObject.hasSize) return false;
    final top = viewportObject.localToGlobal(Offset.zero).dy;
    var active = _activeSection;
    for (var i = 0; i < _sectionKeys.length; i++) {
      final box = _sectionKeys[i].currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.hasSize &&
          box.localToGlobal(Offset.zero).dy <= top + 1) {
        active = i;
      }
    }
    if (active != _activeSection) {
      setState(() => _activeSection = active);
      _revealTab(active);
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _target = TextEditingControllerTarget(
      _search,
      onAction: (_) => widget.panelContext.close(),
    );
    widget.panelContext.redirectTextTo(_target);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caretTimer == null && !MediaQuery.disableAnimationsOf(context)) {
      _caretTimer = Timer.periodic(const Duration(milliseconds: 530), (_) {
        if (mounted) setState(() => _caretVisible = !_caretVisible);
      });
    }
  }

  @override
  void dispose() {
    _caretTimer?.cancel();
    widget.panelContext.redirectTextTo(null);
    _target.dispose();
    _search.dispose();
    _listController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _setTypingInPanel(bool inPanel) {
    if (_typingInPanel == inPanel) return;
    widget.panelContext.redirectTextTo(inPanel ? _target : null);
    if (mounted) setState(() {});
  }

  void _pick(_Entry entry) {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: _feedbackSample,
      ),
    );
    // Suspend the search redirect so the pick lands in the field, as a
    // key press would, then give the keys back to the search box. The
    // panel stays open: only its back button closes it.
    final wasRedirected = _typingInPanel;
    if (wasRedirected) widget.panelContext.redirectTextTo(null);
    try {
      widget.panelContext.controller.tapKey(
        KeyBinding(action: entry.action, label: entry.label),
      );
    } finally {
      if (wasRedirected && mounted) {
        widget.panelContext.redirectTextTo(_target);
      }
    }
  }

  List<(String, List<_Entry>)> _filtered(String query) {
    final sections = _sections(widget.history);
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return sections;
    return [
      for (final (title, entries) in sections)
        (
          title,
          [
            for (final entry in entries)
              if (entry.search.toLowerCase().contains(trimmed) ||
                  entry.label.toLowerCase().contains(trimmed))
                entry,
          ],
        ),
    ].where((section) => section.$2.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final hintColor =
        theme.hintColor ?? theme.textColor.withValues(alpha: 0.65);

    return ColoredBox(
      color: theme.backgroundColor,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _search,
        builder: (context, value, _) {
          final sections = _filtered(value.text);
          final allSections = _sections(widget.history);
          _ensureKeys(allSections.length);
          Widget caret({bool leading = false}) => Opacity(
            opacity: _caretVisible ? 1 : 0,
            child: Container(
              width: 2.0 * scale,
              height: 14.0 * scale,
              margin: EdgeInsets.only(
                left: leading ? 0 : 2.0 * scale,
                right: leading ? 2.0 * scale : 0,
              ),
              color: theme.textColor,
            ),
          );
          return Column(
            children: [
              // The category tabs sit in the panel's own toolbar,
              // beside the back button, where the title and aim
              // toggle were: one bar, no title. Tapping a tab clears
              // any search and shows that section.
              SizedBox(
                height: 44 * scale,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8 * scale),
                  child: Row(
                    children: [
                      KeyboardBarButton(
                        icon: KeyboardIcons.arrowBack,
                        semanticLabel: 'Back to keyboard',
                        isProminent: true,
                        onPressed: panel.close,
                      ),
                      SizedBox(width: 8 * scale),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _tabController,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var i = 0; i < allSections.length; i++)
                                Padding(
                                  padding: EdgeInsets.only(right: 6 * scale),
                                  child: KeyboardBarButton(
                                    key: _tabKeys[i],
                                    semanticLabel: allSections[i].$1,
                                    label: allSections[i].$1
                                        .split(' ')
                                        .first
                                        .replaceAll(',', ''),
                                    selected:
                                        i ==
                                        _activeSection.clamp(
                                          0,
                                          allSections.length - 1,
                                        ),
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _activeSection = i);
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            if (mounted) _scrollToSection(i);
                                          });
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: sections.isEmpty
                    ? Center(
                        child: Text(
                          'No functions found',
                          style: TextStyle(
                            color: hintColor,
                            fontSize: 13.0 * scale,
                          ),
                        ),
                      )
                    : NotificationListener<ScrollNotification>(
                        key: const ValueKey('math-functions-list'),
                        onNotification: _onListScroll,
                        child: SingleChildScrollView(
                          key: _listKey,
                          controller: _listController,
                          primary: false,
                          padding: EdgeInsets.fromLTRB(
                            12 * scale,
                            2 * scale,
                            12 * scale,
                            8 * scale,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (
                                var sectionIndex = 0;
                                sectionIndex < sections.length;
                                sectionIndex++
                              ) ...[
                                Padding(
                                  key: _sectionKeys[sectionIndex],
                                  padding: EdgeInsets.only(top: 8 * scale),
                                  child: Text(
                                    sections[sectionIndex].$1.toUpperCase(),
                                    style: TextStyle(
                                      color: hintColor,
                                      fontSize: 11.0 * scale,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 6 * scale),
                                Wrap(
                                  spacing: 6 * scale,
                                  runSpacing: 6 * scale,
                                  children: [
                                    for (final entry
                                        in sections[sectionIndex].$2)
                                      Semantics(
                                        button: true,
                                        label: entry.search,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _pick(entry),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 10 * scale,
                                              vertical: 6 * scale,
                                            ),
                                            decoration: BoxDecoration(
                                              color: theme.keyColor,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    8 * scale,
                                                  ),
                                            ),
                                            child: Text(
                                              entry.label,
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: theme.textColor,
                                                fontSize: 14 * scale,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
              ),
              Container(
                height: 1.0,
                color: theme.backgroundColor.withValues(alpha: 0.45),
              ),
              SizedBox(
                height: 36.0 * scale,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setTypingInPanel(true),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0 * scale),
                    child: Row(
                      children: [
                        Icon(
                          KeyboardIcons.search,
                          size: 17.0 * scale,
                          color: hintColor,
                        ),
                        SizedBox(width: 10.0 * scale),
                        Expanded(
                          child: Row(
                            children: [
                              if (_typingInPanel && value.text.isEmpty)
                                caret(leading: true),
                              Flexible(
                                child: Text(
                                  value.text.isEmpty ? 'Search' : value.text,
                                  key: const ValueKey('math-functions-query'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: value.text.isEmpty || !_typingInPanel
                                        ? hintColor
                                        : theme.textColor,
                                    fontSize: 14.0 * scale,
                                  ),
                                ),
                              ),
                              if (_typingInPanel && value.text.isNotEmpty)
                                caret(),
                            ],
                          ),
                        ),
                        if (value.text.isNotEmpty)
                          Semantics(
                            button: true,
                            label: 'Clear search',
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: const ValueKey('math-functions-clear'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _search.clear,
                              child: Padding(
                                padding: EdgeInsets.all(4.0 * scale),
                                child: Icon(
                                  KeyboardIcons.close,
                                  size: 16.0 * scale,
                                  color: hintColor,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
