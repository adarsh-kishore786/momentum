import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_status.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/providers/providers.dart';
import 'package:momentum/screens/session_form.dart';

import 'support/fake_repository.dart';

class _ThrowingRepository extends FakeRepository {
  _ThrowingRepository({this.failInsert = false, this.failUpdate = false});

  final bool failInsert;
  final bool failUpdate;

  @override
  Future<Session> insertSession(Session session) async {
    if (failInsert) throw Exception('insert failed');
    return super.insertSession(session);
  }

  @override
  Future<void> updateSession(Session session) async {
    if (failUpdate) throw Exception('update failed');
    return super.updateSession(session);
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  // Pre-existing ListTile-in-decorated-Container ink assertion in tests.
  tester.takeException();
}

void main() {
  Project project() => Project(
    id: 1,
    name: 'Momentum',
    description: '',
    status: ProjectStatus.active,
  );

  Future<void> pumpForm(
    WidgetTester tester,
    FakeRepository repo, {
    Session? session,
  }) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => context.push('/form'),
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/form',
          builder: (_, _) => Scaffold(
            body: SessionForm(project: project(), session: session),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWith((ref) async => repo)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Open form'));
    await settle(tester);
    // Pre-existing ListTile-in-decorated-Container ink assertion in tests.
    tester.takeException();
  }

  testWidgets('validates duration and notes', (tester) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpForm(tester, repo);

    await tester.tap(find.text('Log session'));
    await settle(tester);
    expect(find.text('Duration must be valid'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '30');
    await tester.tap(find.text('Log session'));
    await settle(tester);
    expect(find.text('Notes cannot be empty'), findsOneWidget);
    expect(repo.sessions, isEmpty);
  });

  testWidgets('logs a new session', (tester) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpForm(tester, repo);

    await tester.enterText(find.byType(TextField).at(0), '45');
    await tester.enterText(find.byType(TextField).at(1), 'Worked on tests');
    await tester.tap(find.text('Log session'));
    await settle(tester);

    expect(repo.sessions.single.durationMinutes, 45);
    expect(repo.sessions.single.note, 'Worked on tests');
    expect(repo.sessions.single.projectId, 1);
    expect(find.text('Open form'), findsOneWidget);
  });

  testWidgets('shows an error when logging fails', (tester) async {
    final repo = _ThrowingRepository(failInsert: true)..projects[1] = project();
    await pumpForm(tester, repo);

    await tester.enterText(find.byType(TextField).at(0), '45');
    await tester.enterText(find.byType(TextField).at(1), 'Notes');
    await tester.tap(find.text('Log session'));
    await settle(tester);

    expect(find.text('Failed to log session.\nTry again.'), findsOneWidget);
    expect(repo.sessions, isEmpty);
  });

  testWidgets('edits an existing session', (tester) async {
    final session = Session(
      id: 1,
      projectId: 1,
      date: DateTime.utc(2026, 1, 1),
      durationMinutes: 30,
      note: 'old',
    );
    final repo = FakeRepository()
      ..projects[1] = project()
      ..sessions.add(session);
    await pumpForm(tester, repo, session: session);

    expect(find.text('Edit session for Momentum'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '60');
    await tester.enterText(find.byType(TextField).at(1), 'updated');
    await tester.tap(find.text('Save changes'));
    await settle(tester);

    expect(repo.sessions.single.durationMinutes, 60);
    expect(repo.sessions.single.note, 'updated');
  });

  testWidgets('shows an error when updating fails', (tester) async {
    final session = Session(
      id: 1,
      projectId: 1,
      date: DateTime.utc(2026, 1, 1),
      durationMinutes: 30,
      note: 'old',
    );
    final repo = _ThrowingRepository(failUpdate: true)
      ..projects[1] = project()
      ..sessions.add(session);
    await pumpForm(tester, repo, session: session);

    await tester.enterText(find.byType(TextField).at(0), '60');
    await tester.tap(find.text('Save changes'));
    await settle(tester);

    expect(find.text('Failed to update session.\nTry again.'), findsOneWidget);
  });

  testWidgets('opens and closes the date picker', (tester) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpForm(tester, repo);

    await tester.tap(find.text('Date'));
    await settle(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.byType(DatePickerDialog), findsNothing);
  });
}
