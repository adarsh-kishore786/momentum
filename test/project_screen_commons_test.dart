import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_status.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/providers/providers.dart';
import 'package:momentum/screens/project_screen_commons.dart';

import 'support/fake_repository.dart';

void main() {
  Project project({ProjectStatus status = ProjectStatus.active}) =>
      Project(id: 1, name: 'Momentum', description: 'desc', status: status);

  Future<void> pumpAppBarPage(
    WidgetTester tester,
    FakeRepository repo, {
    Project? project,
  }) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWith((ref) async => repo)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        body: CustomScrollView(
                          slivers: [DetailAppBar(project: project)],
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('LoadingBody shows a spinner', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LoadingBody())),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('ErrorBody shows a message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ErrorBody(error: Exception('boom'))),
      ),
    );
    expect(
      find.text('Failed to load project details. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('EmptyState shows the provided message', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EmptyState(message: 'Nothing')),
      ),
    );
    expect(find.text('Nothing'), findsOneWidget);
  });

  testWidgets('edit action opens the project form sheet', (tester) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpAppBarPage(tester, repo, project: repo.projects[1]);

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();

    expect(find.text('Edit project'), findsOneWidget);
  });

  testWidgets('archive archives the project and closes the page', (
    tester,
  ) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpAppBarPage(tester, repo, project: repo.projects[1]);

    await tester.tap(find.byIcon(Icons.archive));
    await tester.pumpAndSettle();

    expect(repo.projects[1]!.status, ProjectStatus.archived);
    expect(find.text('Project archived.'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('unarchive restores the project and closes the page', (
    tester,
  ) async {
    final repo = FakeRepository()
      ..projects[1] = project(status: ProjectStatus.archived)
      ..sessions.add(
        Session(
          id: 1,
          projectId: 1,
          date: DateTime.utc(2026, 1, 1),
          durationMinutes: 10,
          note: 'n',
        ),
      );
    await pumpAppBarPage(tester, repo, project: repo.projects[1]);

    await tester.tap(find.byIcon(Icons.unarchive));
    await tester.pumpAndSettle();

    expect(repo.projects[1]!.status, ProjectStatus.active);
    expect(find.text('Project unarchived.'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('delete cancel keeps the project', (tester) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpAppBarPage(tester, repo, project: repo.projects[1]);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(repo.projects.containsKey(1), isTrue);
    expect(find.text('Open'), findsNothing);
  });

  testWidgets('delete confirm removes the project and closes the page', (
    tester,
  ) async {
    final repo = FakeRepository()..projects[1] = project();
    await pumpAppBarPage(tester, repo, project: repo.projects[1]);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repo.projects, isEmpty);
    expect(find.text('Project deleted'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });
}
