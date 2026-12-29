import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momentum/data/database_helper.dart';
import 'package:momentum/providers/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/notifiers/project_ideas_notifier.dart';
import 'package:momentum/notifiers/project_notifier.dart';
import 'package:momentum/notifiers/project_sessions_notifier.dart';
import 'package:momentum/screens/project_notes_screen.dart';
import 'package:momentum/screens/project_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _projectId = 1;
const _screenSize = Size(800, 1000);

class _FakeProjectNotifier extends ProjectNotifier {
  _FakeProjectNotifier() : super(_projectId);

  @override
  FutureOr<Project> build() =>
      Project(id: _projectId, name: 'Test project', description: '');
}

class _FakeProjectIdeasNotifier extends ProjectIdeasNotifier {
  _FakeProjectIdeasNotifier() : super(_projectId);

  @override
  FutureOr<List<Idea>> build() => const [];
}

class _FakeProjectSessionsNotifier extends ProjectSessionsNotifier {
  _FakeProjectSessionsNotifier() : super(_projectId);

  @override
  FutureOr<List<Session>> build() => const [];
}

Future<void> _pumpProjectScreen(WidgetTester tester) async {
  tester.view.physicalSize = _screenSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // Real in-memory DB so ProjectNotesScreen's flush-on-deactivate
        // (which goes through repositoryProvider) works in tests.
        databaseProvider.overrideWith(
          (ref) => databaseFactory.openDatabase(
            inMemoryDatabasePath,
            options: OpenDatabaseOptions(
              version: DatabaseHelper.schemaVersion,
              onCreate: DatabaseHelper.createDB,
            ),
          ),
        ),
        projectProvider(_projectId).overrideWith(_FakeProjectNotifier.new),
        projectIdeasNotifier(
          _projectId,
        ).overrideWith(_FakeProjectIdeasNotifier.new),
        projectSessionsProvider(
          _projectId,
        ).overrideWith(_FakeProjectSessionsNotifier.new),
      ],
      child: const MaterialApp(home: ProjectScreen(projectId: _projectId)),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('project detail shows Sessions, Ideas and Notes tabs', (
    tester,
  ) async {
    await _pumpProjectScreen(tester);

    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Ideas'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.byType(TabBar), findsOneWidget);
    expect(
      tester.widget<TabBar>(find.byType(TabBar)).tabs.length,
      3,
    );
  });

  testWidgets('Notes tab shows the markdown screen when selected', (
    tester,
  ) async {
    await _pumpProjectScreen(tester);

    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();

    expect(find.byType(ProjectNotesScreen), findsOneWidget);
    expect(find.text('No notes yet. Switch to Edit to start writing.'),
        findsOneWidget);
  });
}
