import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_container.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// KeyboardPopupTheme.borderRadius must reach the rendered popup container.
void main() {
  Widget wrap(Widget child) => MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(size: Size(400, 800)),
      child: Scaffold(body: Stack(children: [child])),
    ),
  );

  const offset = Offset(200, 500);
  const size = Size(36, 52);

  testWidgets('KeyPopup uses KeyboardPopupTheme.borderRadius', (tester) async {
    await tester.pumpWidget(
      wrap(
        KeyPopup(
          label: 'A',
          theme: KeyboardThemes.gboardLight.copyWith(
            popup: const KeyboardPopupTheme(
              borderRadius: BorderRadius.all(Radius.circular(4)),
            ),
          ),
          keyGlobalOffset: offset,
          keySize: size,
        ),
      ),
    );

    final container = tester.widget<PopupContainer>(
      find.byType(PopupContainer),
    );
    expect(container.borderRadius, const BorderRadius.all(Radius.circular(4)));
  });

  testWidgets('KeyPopup keeps its computed radius when the theme is silent', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        KeyPopup(
          label: 'A',
          theme: KeyboardThemes.gboardLight.copyWith(
            popup: const KeyboardPopupTheme(),
          ),
          keyGlobalOffset: offset,
          keySize: size,
        ),
      ),
    );

    final container = tester.widget<PopupContainer>(
      find.byType(PopupContainer),
    );
    final geometry = PopupGeometry(
      keySize: size,
      keyGlobalOffset: offset,
      screenWidth: 400,
      screenHeight: 800,
      itemCount: 1,
    );
    final selectionRadius = ((geometry.itemSize - 8.0) / 2) * 1.15;
    expect(
      container.borderRadius,
      BorderRadius.circular(selectionRadius + geometry.popupPadding),
    );
  });

  testWidgets('windowsLight yields 4 px popup corners', (tester) async {
    await tester.pumpWidget(
      wrap(
        const KeyPopup(
          label: 'A',
          theme: KeyboardThemes.windowsLight,
          keyGlobalOffset: offset,
          keySize: size,
        ),
      ),
    );

    final container = tester.widget<PopupContainer>(
      find.byType(PopupContainer),
    );
    expect(container.borderRadius, const BorderRadius.all(Radius.circular(4)));
  });
}
