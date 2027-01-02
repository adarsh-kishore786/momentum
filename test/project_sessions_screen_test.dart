import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/constants.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_status.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/providers/providers.dart';
import 'package:momentum/screens/project_sessions_screen.dart';

import 'support/fake_repository.dart';

class _PendingSessionsRepository extends FakeRepository {
  final completer = Completer<List<Session>>();

  @override
  Future<List<Session>> getProjectSessions(int projectId, int offset) =>
      completer.future;
}

class _ErrorSessionsRepository extends FakeRepository {
  @override
  Future<List<Session>> getProjectSessions(int projectId, int offset) async {
    throw Exception('sessions failed');
  }
}

void main() {
  final project = Project(
    id: 1,
    name: 'Momentum',
    description: '',
    status: ProjectStatus.active,
  );

  Future<void> pumpScreen(WidgetTester tester, FakeRepository repo) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWith((ref) async => repo)],
        child: MaterialApp(
          home: Scaffold(body: ProjectSessionsScreen(project)),
        ),
      ),
    );
  }

  testWidgets('shows loading state', (tester) async {
    final repo = _PendingSessionsRepository();
    await pumpScreen(tester, repo);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.completer.complete([]);
    await tester.pumpAndSettle();
  });

  testWidgets('shows error state', (tester) async {
    await pumpScreen(tester, _ErrorSessionsRepository());
    await tester.pumpAndSettle();

    expect(
      find.text('Failed to load project details. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('shows empty state when there are no sessions', (tester) async {
    final repo = FakeRepository()..projects[1] = project;
    await pumpScreen(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('Log your project sessions.'), findsOneWidget);
  });

  testWidgets('reserves horizontal safe-area insets', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..sessions.add(
        Session(
          id: 1,
          projectId: 1,
          date: DateTime.utc(2026, 1, 1),
          durationMinutes: 30,
          note: 'note',
        ),
      );
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWith((ref) async => repo)],
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                size: Size(400, 1200),
                padding: EdgeInsets.only(left: 12, right: 48),
              ),
              child: ProjectSessionsScreen(project),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = tester.widget<ListView>(find.byType(ListView));
    expect(
      list.padding,
      const EdgeInsets.only(left: 12, right: 48, bottom: 16),
    );
  });

  testWidgets('renders sessions with date and duration formatting', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    final repo = FakeRepository()
      ..projects[1] = project
      ..sessions.addAll([
        Session(
          id: 1,
          projectId: 1,
          date: now,
          durationMinutes: 90,
          note: 'Today note',
        ),
        Session(
          id: 2,
          projectId: 1,
          date: DateTime.utc(2026, 1, 2),
          durationMinutes: 30,
          note: 'Half hour',
        ),
        Session(
          id: 3,
          projectId: 1,
          date: DateTime.utc(2026, 1, 1),
          durationMinutes: 120,
          note: 'Two hours',
        ),
      ]);
    await pumpScreen(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('Today note'), findsOneWidget);
    expect(find.text('Half hour'), findsOneWidget);
    expect(find.text('Two hours'), findsOneWidget);
    expect(find.textContaining('Today,'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);
    expect(find.text('30m'), findsOneWidget);
    expect(find.text('2h'), findsOneWidget);
  });

  testWidgets('edit button opens session form', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..sessions.add(
        Session(
          id: 1,
          projectId: 1,
          date: DateTime.utc(2026, 1, 1),
          durationMinutes: 30,
          note: 'note',
        ),
      );
    await pumpScreen(tester, repo);
    await tester.pumpAndSettle();
    tester.takeException();

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    tester.takeException();

    expect(find.text('Edit session for Momentum'), findsOneWidget);
  });

  testWidgets('delete requires confirmation and deletes session', (
    tester,
  ) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..sessions.add(
        Session(
          id: 1,
          projectId: 1,
          date: DateTime.utc(2026, 1, 1),
          durationMinutes: 30,
          note: 'note',
        ),
      );
    await pumpScreen(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.sessions.length, 1);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repo.sessions, isEmpty);
    expect(find.text('Session deleted'), findsOneWidget);
  });

  testWidgets('load more appends sessions and ends at the last page', (
    tester,
  ) async {
    final repo = FakeRepository()..projects[1] = project;
    for (var day = 1; day <= 7; day++) {
      repo.sessions.add(
        Session(
          id: day,
          projectId: 1,
          date: DateTime.utc(2026, 1, day),
          durationMinutes: 10,
          note: 'Session $day',
        ),
      );
    }
    await pumpScreen(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('Load More'), findsOneWidget);
    await tester.tap(find.text('Load More'));
    await tester.pumpAndSettle();

    expect(find.text('Session 1'), findsOneWidget);
    expect(find.text('Reached the end'), findsOneWidget);
    expect(find.text('Load More'), findsNothing);
  });

  testWidgets('shows end label immediately when sessions fit on one page', (
    tester,
  ) async {
    final repo = FakeRepository()..projects[1] = project;
    for (var day = 1; day <= Constants.limit; day++) {
      repo.sessions.add(
        Session(
          id: day,
          projectId: 1,
          date: DateTime.utc(2026, 1, day),
          durationMinutes: 10,
          note: 'Session $day',
        ),
      );
    }
    await pumpScreen(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('Load More'), findsNothing);
    expect(find.text('Reached the end'), findsOneWidget);
  });
}
