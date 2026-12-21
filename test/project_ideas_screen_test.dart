import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/idea_state.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/providers/providers.dart';
import 'package:momentum/screens/project_ideas_screen.dart';

import 'support/fake_repository.dart';

class _IdeasRepository extends FakeRepository {
  _IdeasRepository({
    this.failGet = false,
    this.failUpdate = false,
    this.failInsert = false,
    this.pendingGet = false,
  });

  final bool failGet;
  final bool failUpdate;
  final bool failInsert;
  final bool pendingGet;
  final completer = Completer<List<Idea>>();

  @override
  Future<List<Idea>> getIdeas(int projectId) async {
    if (pendingGet) return completer.future;
    if (failGet) throw Exception('get failed');
    return super.getIdeas(projectId);
  }

  @override
  Future<void> updateIdea(Idea idea) async {
    if (failUpdate) throw Exception('update failed');
    return super.updateIdea(idea);
  }

  @override
  Future<int> insertIdea(Idea idea) async {
    if (failInsert) throw Exception('insert failed');
    return super.insertIdea(idea);
  }
}

void main() {
  final project = Project(id: 1, name: 'Momentum', description: '');

  Future<void> pumpIdeas(WidgetTester tester, FakeRepository repo) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWith((ref) async => repo)],
        child: MaterialApp(home: Scaffold(body: ProjectIdeasScreen(project))),
      ),
    );
  }

  testWidgets('shows loading state', (tester) async {
    final repo = _IdeasRepository(pendingGet: true);
    await pumpIdeas(tester, repo);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.completer.complete([]);
    await tester.pumpAndSettle();
  });

  testWidgets('shows error state', (tester) async {
    await pumpIdeas(tester, _IdeasRepository(failGet: true));
    await tester.pumpAndSettle();

    expect(
      find.text('Failed to load project details. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('shows empty state', (tester) async {
    await pumpIdeas(tester, FakeRepository()..projects[1] = project);
    await tester.pumpAndSettle();

    expect(find.text('Keep track of your project milestones.'), findsOneWidget);
  });

  testWidgets('reserves horizontal safe-area insets', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..ideas[1] = Idea(id: 1, projectId: 1, description: 'Idea');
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
              child: ProjectIdeasScreen(project),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.padding, const EdgeInsets.fromLTRB(36, 0, 72, 80));
  });

  testWidgets('renders open and done ideas with counts', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..ideas[1] = Idea(
        id: 1,
        projectId: 1,
        description: 'Open idea',
        state: IdeaState.open,
      )
      ..ideas[2] = Idea(
        id: 2,
        projectId: 1,
        description: 'Done idea',
        state: IdeaState.done,
      );
    await pumpIdeas(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('2 ideas · 1 done'), findsOneWidget);
    expect(find.text('Open idea'), findsOneWidget);
    expect(find.text('Done idea'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('tapping the checkbox toggles idea state', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..ideas[1] = Idea(
        id: 1,
        projectId: 1,
        description: 'Toggle me',
        state: IdeaState.open,
      );
    await pumpIdeas(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(
      find
          .descendant(of: find.byType(ListView), matching: find.byType(InkWell))
          .first,
    );
    await tester.pumpAndSettle();

    expect(repo.ideas[1]!.state, IdeaState.done);
  });

  testWidgets('edit dialog updates an idea', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..ideas[1] = Idea(id: 1, projectId: 1, description: 'Old');
    await pumpIdeas(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    expect(find.text('Edit idea'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'New text',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repo.ideas[1]!.description, 'New text');
  });

  testWidgets('edit dialog ignores cancel and empty saves', (tester) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..ideas[1] = Idea(id: 1, projectId: 1, description: 'Old');
    await pumpIdeas(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.ideas[1]!.description, 'Old');

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '   ',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // Empty save leaves the dialog open and does not change the idea.
    expect(find.text('Edit idea'), findsOneWidget);
    expect(repo.ideas[1]!.description, 'Old');
  });

  testWidgets('edit failure shows a snackbar', (tester) async {
    final repo = _IdeasRepository(failUpdate: true)
      ..projects[1] = project
      ..ideas[1] = Idea(id: 1, projectId: 1, description: 'Old');
    await pumpIdeas(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'New',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining("Couldn't save idea"), findsOneWidget);
  });

  testWidgets('delete requires confirmation and removes the idea', (
    tester,
  ) async {
    final repo = FakeRepository()
      ..projects[1] = project
      ..ideas[1] = Idea(id: 1, projectId: 1, description: 'Delete me');
    await pumpIdeas(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.ideas.length, 1);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repo.ideas, isEmpty);
    expect(find.text('Idea deleted'), findsOneWidget);
  });

  group('AddIdeaField', () {
    Future<void> pumpAddField(WidgetTester tester, FakeRepository repo) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [repositoryProvider.overrideWith((ref) async => repo)],
          child: MaterialApp(home: Scaffold(body: AddIdeaField(projectId: 1))),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('adds an idea and clears the field', (tester) async {
      final repo = FakeRepository()..projects[1] = project;
      await pumpAddField(tester, repo);

      await tester.enterText(find.byType(TextField), 'New idea');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(repo.ideas.values.single.description, 'New idea');
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('ignores empty input', (tester) async {
      final repo = FakeRepository()..projects[1] = project;
      await pumpAddField(tester, repo);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(repo.ideas, isEmpty);
    });

    testWidgets('shows an error snackbar when adding fails', (tester) async {
      final repo = _IdeasRepository(failInsert: true)..projects[1] = project;
      await pumpAddField(tester, repo);

      await tester.enterText(find.byType(TextField), 'New idea');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.textContaining("Couldn't add idea"), findsOneWidget);
    });
  });
}
