import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/providers/providers.dart';
import 'package:momentum/routing/routes.dart';
import 'package:momentum/screens/project_form.dart';

import 'support/fake_repository.dart';

class _ThrowingRepository extends FakeRepository {
  _ThrowingRepository({this.failInsert = false, this.failUpdate = false});

  final bool failInsert;
  final bool failUpdate;

  @override
  Future<int> insertProject(Project project) async {
    if (failInsert) throw Exception('insert failed');
    return super.insertProject(project);
  }

  @override
  Future<void> updateProject(Project project) async {
    if (failUpdate) throw Exception('update failed');
    return super.updateProject(project);
  }
}

void main() {
  Future<void> pumpForm(
    WidgetTester tester,
    FakeRepository repo, {
    Project? project,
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
          builder: (_, _) => Scaffold(body: ProjectForm(project: project)),
        ),
        GoRoute(
          path: Routes.project,
          builder: (_, state) => Scaffold(
            body: Text('Project page ${state.pathParameters['id']}'),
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
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
  }

  testWidgets('requires a name', (tester) async {
    final repo = FakeRepository();
    await pumpForm(tester, repo);

    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();

    expect(find.text('Name is required'), findsOneWidget);
    expect(repo.projects, isEmpty);
  });

  testWidgets('creates a project and navigates to it', (tester) async {
    final repo = FakeRepository();
    await pumpForm(tester, repo);

    await tester.enterText(find.byType(TextField).at(0), 'New project');
    await tester.enterText(find.byType(TextField).at(1), 'Description');
    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();

    expect(repo.projects[1]!.name, 'New project');
    expect(repo.projects[1]!.description, 'Description');
    expect(find.text('Project page 1'), findsOneWidget);
  });

  testWidgets('shows an error when creating fails', (tester) async {
    final repo = _ThrowingRepository(failInsert: true);
    await pumpForm(tester, repo);

    await tester.enterText(find.byType(TextField).at(0), 'New project');
    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();

    expect(find.text('Failed to save project. Try again.'), findsOneWidget);
    expect(repo.projects, isEmpty);
  });

  testWidgets('edits an existing project', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = Project(id: 1, name: 'Old', description: 'Old desc');
    await pumpForm(tester, repo, project: repo.projects[1]);

    expect(find.text('Edit project'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Updated');
    await tester.enterText(find.byType(TextField).at(1), 'New desc');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(repo.projects[1]!.name, 'Updated');
    expect(repo.projects[1]!.description, 'New desc');
    expect(find.text('Open form'), findsOneWidget);
  });

  testWidgets('shows an error when updating fails', (tester) async {
    final repo = _ThrowingRepository(failUpdate: true)
      ..projects[1] = Project(id: 1, name: 'Old', description: '');
    await pumpForm(tester, repo, project: repo.projects[1]);

    await tester.enterText(find.byType(TextField).at(0), 'Updated');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Failed to update project. Try again.'), findsOneWidget);
  });
}
