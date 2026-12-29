// A press preview of the host's own lives as long as its key is down.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

class _Bubble extends StatefulWidget {
  const _Bubble(this.label, this.starts);
  final String label;
  final List<String> starts;
  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> {
  @override
  void initState() {
    super.initState();
    widget.starts.add(widget.label);
  }

  @override
  Widget build(BuildContext context) => Text('bubble ${widget.label}');
}

Keymap _keymap(List<List<RowItem>> rows) =>
    Keymap(name: 'k', layers: [KeyboardLayer.rows('base', rows)]);

Future<void> _pump(WidgetTester tester, Widget child, {double width = 400}) =>
    tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a second finger does not restart the first custom preview', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: _keymap([
        [KeyBinding.character('a'), KeyBinding.character('b')],
      ]),
    );
    addTearDown(controller.dispose);
    final starts = <String>[];
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        feedback: KeyboardFeedback.none,
        pressPopupBuilder: (context, details) => Positioned(
          left: details.keyRect.left,
          top: details.keyRect.top - 40,
          child: _Bubble(details.label, starts),
        ),
      ),
    );
    final a = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 20));
    final b = await tester.startGesture(
      tester.getCenter(find.text('b')),
      pointer: 7,
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(starts, ['a', 'b']);
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  });
}
