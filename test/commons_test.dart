import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/screens/commons.dart';

void main() {
  group('MomentumDateSelector', () {
    testWidgets('shows placeholder until a date is selected', (tester) async {
      DateTime? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MomentumDateSelector(
              initialDate: null,
              onDateSelected: (d) => selected = d,
            ),
          ),
        ),
      );

      expect(find.text('Select Date'), findsOneWidget);

      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(selected, isNull);
      expect(find.text('Select Date'), findsOneWidget);
    });

    testWidgets('formats initial date and reports a picked date', (
      tester,
    ) async {
      DateTime? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MomentumDateSelector(
              initialDate: DateTime(2026, 1, 1),
              onDateSelected: (d) => selected = d,
            ),
          ),
        ),
      );

      expect(find.text('2026-01-01'), findsOneWidget);

      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(selected, DateTime(2026, 1, 15));
      expect(find.text('2026-01-15'), findsOneWidget);
    });
  });

  group('SaveButton', () {
    testWidgets('shows saving label and disables duplicate taps', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaveButton(
              saveText: 'Save',
              saving: true,
              save: () async {
                calls++;
                return true;
              },
              successMessage: 'Saved',
            ),
          ),
        ),
      );

      expect(find.text('Saving…'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(calls, 0);
      expect(find.text('Saved'), findsNothing);
    });

    testWidgets('shows success snackbar when save succeeds', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaveButton(
              saveText: 'Save',
              saving: false,
              save: () async => true,
              successMessage: 'Saved!',
            ),
          ),
        ),
      );

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('Saved!'), findsOneWidget);
    });

    testWidgets('shows no snackbar when save returns false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaveButton(
              saveText: 'Save',
              saving: false,
              save: () async => false,
              successMessage: 'Saved!',
            ),
          ),
        ),
      );

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('Saved!'), findsNothing);
    });
  });

  group('confirmDelete', () {
    testWidgets('returns false on cancel and true on delete', (tester) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await confirmDelete(context, item: 'session');
                },
                child: const Text('Ask'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();
      expect(
        find.text('Are you sure you want to delete this session?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  });
}
