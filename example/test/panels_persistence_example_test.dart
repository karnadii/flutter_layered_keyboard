import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_layered_keyboard_example/panels_persistence_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpPage(WidgetTester tester) async {
  _tallView(tester);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: PanelsPersistenceExample())),
  );
  await tester.pumpAndSettle();
}

TextEditingController _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const Key('panels-field'))).controller!;

String _readout(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

/// Stands in for the system clipboard, as the core's clipboard tests do.
void _installClipboard(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async => null,
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });
}

void main() {
  testWidgets('copying keeps through the host history, and a picked '
      'emoji lands in the store', (tester) async {
    _installClipboard(tester);
    await _pumpPage(tester);

    // The seeded store is visible before anything is tapped.
    expect(_readout(tester, const Key('panels-store')), contains('🚀'));

    // Select the text and copy through the toolbar: the host history
    // (and, through it, the clipboard panel's controller) keeps it.
    _field(tester).value = const TextEditingValue(
      text: 'hi',
      selection: TextSelection(baseOffset: 0, extentOffset: 2),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Copy').first);
    await tester.pumpAndSettle();
    expect(_readout(tester, const Key('panels-history')), 'hi');

    // The emoji panel opens from the toolbar, a picked emoji types and
    // is saved as a recent in the store.
    _field(tester).clear();
    await tester.tap(find.bySemanticsLabel('Emoji').first);
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPanel), findsOneWidget);

    await tester.tap(find.text('😀'));
    await tester.pumpAndSettle();
    expect(_field(tester).text, contains('😀'));
    expect(_readout(tester, const Key('panels-store')), contains('😀'));
    expect(tester.takeException(), isNull);
  });
}
