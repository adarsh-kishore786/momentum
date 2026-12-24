import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/screens/commons.dart';

void main() {
  TextField fieldOf(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField));

  Future<void> pumpField(WidgetTester tester, MomentumField field) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: field)));
    await tester.pumpAndSettle();
  }

  group('MomentumField keyboard configuration', () {
    testWidgets('single-line fields use text keyboard and next action', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await pumpField(
        tester,
        MomentumField(controller: controller, label: 'Name'),
      );

      final field = fieldOf(tester);
      expect(field.keyboardType, TextInputType.text);
      expect(field.textInputAction, TextInputAction.next);
    });

    testWidgets('multiline fields use multiline keyboard and newline action', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await pumpField(
        tester,
        MomentumField(
          controller: controller,
          label: 'Description',
          maxLines: 3,
        ),
      );

      final field = fieldOf(tester);
      expect(field.keyboardType, TextInputType.multiline);
      expect(field.textInputAction, TextInputAction.newline);
    });

    testWidgets('explicit keyboard type and action are respected', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await pumpField(
        tester,
        MomentumField(
          controller: controller,
          label: 'Duration (min)',
          keyBoardType: const TextInputType.numberWithOptions(
            decimal: false,
            signed: false,
          ),
          textInputAction: TextInputAction.done,
        ),
      );

      final field = fieldOf(tester);
      expect(
        field.keyboardType,
        const TextInputType.numberWithOptions(decimal: false, signed: false),
      );
      expect(field.textInputAction, TextInputAction.done);
    });
  });

  group('MomentumField focus navigation', () {
    Widget twoFields({
      required TextEditingController first,
      required TextEditingController second,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MomentumField(controller: first, label: 'First', autofocus: true),
              MomentumField(controller: second, label: 'Second'),
            ],
          ),
        ),
      );
    }

    bool focusedAt(WidgetTester tester, int index) => tester
        .widget<EditableText>(find.byType(EditableText).at(index))
        .focusNode
        .hasFocus;

    testWidgets('next action moves focus to the next field', (tester) async {
      final first = TextEditingController();
      final second = TextEditingController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      await tester.pumpWidget(twoFields(first: first, second: second));
      await tester.pumpAndSettle();
      expect(focusedAt(tester, 0), isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();

      expect(focusedAt(tester, 0), isFalse);
      expect(focusedAt(tester, 1), isTrue);
    });

    testWidgets('tab and shift+tab traverse fields forward and back', (
      tester,
    ) async {
      final first = TextEditingController();
      final second = TextEditingController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      await tester.pumpWidget(twoFields(first: first, second: second));
      await tester.pumpAndSettle();
      expect(focusedAt(tester, 0), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusedAt(tester, 1), isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(focusedAt(tester, 0), isTrue);
    });
  });
}
