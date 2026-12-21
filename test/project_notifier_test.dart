import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/data/repository.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_with_last_session.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/models/session_cursor.dart';
import 'package:momentum/models/session_with_project.dart';
import 'package:momentum/notifiers/dashboard_notifier.dart';
import 'package:momentum/notifiers/project_notifier.dart';
import 'package:momentum/providers/providers.dart';

class _FakeRepository implements Repository {
  _FakeRepository(this.project);

  Project project;

  @override
  Future<void> updateProject(Project project) async {
    this.project = project;
  }

  @override
  Future<Project> getProjectById(int projectId) async => project;

  @override
  Future<List<ProjectWithLastSession>> getProjectsWithLastSession() async => [
    ProjectWithLastSession(project: project),
  ];

  @override
  Future<bool> isProjectActive(int projectId) async => true;

  @override
  Future<int> insertProject(Project project) => throw UnimplementedError();

  @override
  Future<void> deleteProject(int projectId) => throw UnimplementedError();

  @override
  Future<Session> insertSession(Session session) => throw UnimplementedError();

  @override
  Future<void> deleteSession(int sessionId) => throw UnimplementedError();

  @override
  Future<void> updateSession(Session session) => throw UnimplementedError();

  @override
  Future<List<Session>> getProjectSessions(int projectId, int offset) =>
      throw UnimplementedError();

  @override
  Future<List<SessionWithProjectName>> getAllSessions({
    SessionCursor? after,
    int? limit,
  }) => throw UnimplementedError();

  @override
  Future<int> insertIdea(Idea idea) => throw UnimplementedError();

  @override
  Future<void> updateIdea(Idea idea) => throw UnimplementedError();

  @override
  Future<void> deleteIdea(int ideaId) => throw UnimplementedError();

  @override
  Future<List<Idea>> getIdeas(int projectId) => throw UnimplementedError();
}

void main() {
  test('updateProject refreshes the dashboard list', () async {
    final repo = _FakeRepository(
      Project(id: 1, name: 'Old name', description: ''),
    );
    final container = ProviderContainer(
      overrides: [repositoryProvider.overrideWith((ref) async => repo)],
    );
    addTearDown(container.dispose);

    final initial = await container.read(dashboardProvider.future);
    expect(initial.single.project.name, 'Old name');

    final notifier = container.read(projectProvider(1).notifier);
    await notifier.updateProject(repo.project.copyWith(name: 'New name'));

    final updated = await container.read(dashboardProvider.future);
    expect(updated.single.project.name, 'New name');
  });
}
