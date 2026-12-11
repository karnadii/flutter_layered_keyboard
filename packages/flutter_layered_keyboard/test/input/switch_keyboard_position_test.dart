import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class SwitchHost extends StatefulWidget {
  const SwitchHost({super.key});

  @override
  State<SwitchHost> createState() => _SwitchHostState();
}

class _SwitchHostState extends State<SwitchHost> {
  bool enabled = true;
  double inset = 0;

  void update({bool? enabled, double? inset}) => setState(() {
    if (enabled != null) this.enabled = enabled;
    if (inset != null) this.inset = inset;
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(viewInsets: EdgeInsets.only(bottom: inset)),
        child: LayeredKeyboardInput(
          enabled: enabled,
          onEnabledChanged: (_) {},
          child: child!,
        ),
      ),
      home: const Scaffold(body: TextField()),
    );
  }
}

void main() {
  testWidgets('switching back waits for the device keyboard to close', (
    tester,
  ) async {
    await tester.pumpWidget(const SwitchHost());
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.byType(LayeredKeyboard), findsOneWidget);

    final host = tester.state<_SwitchHostState>(find.byType(SwitchHost));
    host.update(enabled: false, inset: 300);
    await tester.pumpAndSettle();
    expect(find.byType(LayeredKeyboard), findsNothing);

    // The field is still focused while the device keyboard is open.
    host.update(enabled: true);
    await tester.pumpAndSettle();
    expect(find.byType(LayeredKeyboard), findsNothing);

    host.update(inset: 0);
    await tester.pumpAndSettle();

    final keyboard = find.byType(LayeredKeyboard);
    expect(keyboard, findsOneWidget);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(tester.getRect(keyboard).bottom, closeTo(screen.height, 1));
  });
}
