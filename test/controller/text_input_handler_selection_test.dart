import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/controller/text_input_handler.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_action.dart';
import 'package:flutter_layered_keyboard/src/models/key_definition.dart';
import 'package:flutter_layered_keyboard/src/models/layered_keyboard_event.dart';

void main() {
  group('TextInputHandler Selection Tests', () {
    final handler = TextInputHandler();

    LayeredKeyboardEvent createEvent(
      KeyboardAction action, {
      String? character,
    }) {
      return LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyDefinition(action: action),
        layerName: 'default',
        character: character,
        isShifted: false,
        isCapsLocked: false,
        modifiers: {},
      );
    }

    test('typing replaces selection', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 6, extentOffset: 11),
      );
      final event = createEvent(
        const KeyboardAction.character('Flutter'),
        character: 'Flutter',
      );

      final result = handler.applyEventToValue(value, event);

      expect(result.text, 'Hello Flutter');
      expect(result.selection.isCollapsed, true);
      expect(result.selection.baseOffset, 13);
    });

    test('backspace deletes selection', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 0, extentOffset: 5),
      );
      final event = createEvent(const KeyboardAction.backspace());

      final result = handler.applyEventToValue(value, event);

      expect(result.text, ' World');
      expect(result.selection.baseOffset, 0);
    });

    test('enter replaces selection with newline', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 5, extentOffset: 6),
      );
      final event = createEvent(const KeyboardAction.enter());

      final result = handler.applyEventToValue(value, event);

      expect(result.text, 'Hello\nWorld');
      expect(result.selection.baseOffset, 6);
    });

    test('space replaces selection with space', () {
      const value = TextEditingValue(
        text: 'Hello_World',
        selection: TextSelection(baseOffset: 5, extentOffset: 6),
      );
      final event = createEvent(const KeyboardAction.space());

      final result = handler.applyEventToValue(value, event);

      expect(result.text, 'Hello World');
      expect(result.selection.baseOffset, 6);
    });

    test('deleteWord deletes selection', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 3, extentOffset: 8),
      );
      final event = createEvent(const KeyboardAction.deleteWord());

      final result = handler.applyEventToValue(value, event);

      expect(result.text, 'Helrld');
      expect(result.selection.baseOffset, 3);
    });

    test('arrowLeft moves to start of selection', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 3, extentOffset: 8),
      );
      final event = createEvent(const KeyboardAction.arrowLeft());

      final result = handler.applyEventToValue(value, event);

      expect(result.text, 'Hello World');
      expect(result.selection.baseOffset, 3);
    });

    test('arrowRight moves to end of selection', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 3, extentOffset: 8),
      );
      final event = createEvent(const KeyboardAction.arrowRight());

      final result = handler.applyEventToValue(value, event);

      expect(result.text, 'Hello World');
      expect(result.selection.baseOffset, 8);
    });

    test('tab inserts tab', () {
      const value = TextEditingValue(
        text: 'Hello',
        selection: TextSelection.collapsed(offset: 5),
      );
      final event = createEvent(const KeyboardAction.tab());
      final result = handler.applyEventToValue(value, event);
      expect(result.text, 'Hello\t');
      expect(result.selection.baseOffset, 6);
    });

    test('clear wipes text', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection.collapsed(offset: 11),
      );
      final event = createEvent(const KeyboardAction.clear());
      final result = handler.applyEventToValue(value, event);
      expect(result.text, '');
      expect(result.selection.baseOffset, 0);
    });

    test('selectAll selects all text', () {
      const value = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection.collapsed(offset: 11),
      );
      final event = createEvent(const KeyboardAction.selectAll());
      final result = handler.applyEventToValue(value, event);
      expect(result.text, 'Hello World');
      expect(result.selection.start, 0);
      expect(result.selection.end, 11);
    });

    test('macro inserts multi-char string', () {
      const value = TextEditingValue(
        text: 'Hello ',
        selection: TextSelection.collapsed(offset: 6),
      );
      final event = createEvent(const KeyboardAction.macro('Flutter'));
      final result = handler.applyEventToValue(value, event);
      expect(result.text, 'Hello Flutter');
      expect(result.selection.baseOffset, 13);
    });

    group('Tab Behavior', () {
      test('tab inserts tab character by default', () {
        final handler = TextInputHandler();
        const value = TextEditingValue(
          text: '  ',
          selection: TextSelection.collapsed(offset: 2),
        );
        final event = createEvent(const KeyboardAction.tab());
        final result = handler.applyEventToValue(value, event);
        expect(result.text, '  \t');
        expect(result.selection.baseOffset, 3);
      });

      test('tab inserts 2 spaces when configured', () {
        final handler = TextInputHandler(useSpacesForTab: true, tabSize: 2);
        const value = TextEditingValue(
          text: '  ',
          selection: TextSelection.collapsed(offset: 2),
        );
        final event = createEvent(const KeyboardAction.tab());
        final result = handler.applyEventToValue(value, event);
        expect(result.text, '    ');
        expect(result.selection.baseOffset, 4);
      });

      test('tab inserts 4 spaces when configured', () {
        final handler = TextInputHandler(useSpacesForTab: true, tabSize: 4);
        const value = TextEditingValue(
          text: '  ',
          selection: TextSelection.collapsed(offset: 2),
        );
        final event = createEvent(const KeyboardAction.tab());
        final result = handler.applyEventToValue(value, event);
        expect(result.text, '      ');
        expect(result.selection.baseOffset, 6);
      });
    });
  });
}
