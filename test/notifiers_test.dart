import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/constants.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/idea_state.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_status.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/notifiers/dashboard_notifier.dart';
import 'package:momentum/notifiers/idea_create_notifier.dart';
import 'package:momentum/notifiers/idea_notifier.dart';
import 'package:momentum/notifiers/project_create_notifier.dart';
import 'package:momentum/notifiers/project_ideas_notifier.dart';
import 'package:momentum/notifiers/project_notifier.dart';
import 'package:momentum/notifiers/project_sessions_notifier.dart';
import 'package:momentum/notifiers/session_create_notifier.dart';
import 'package:momentum/notifiers/session_notifier.dart';
import 'package:momentum/notifiers/tab_reset_notifier.dart';
import 'package:momentum/providers/providers.dart';

import 'support/fake_repository.dart';

void main() {
  ProviderContainer containerFor(FakeRepository repo) {
    final container = ProviderContainer(
      overrides: [repositoryProvider.overrideWith((ref) async => repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  Project project({int id = 1, ProjectStatus status = ProjectStatus.active}) =>
      Project(id: id, name: 'Project $id', description: '', status: status);

  group('ProjectNotifier', () {
    test('updateProject ignores mismatched id', () async {
      final repo = FakeRepository()..projects[1] = project();
      final container = containerFor(repo);

      await container
          .read(projectProvider(1).notifier)
          .updateProject(Project(id: 2, name: 'Other', description: ''));
      expect(repo.projectUpdates, 0);
    });

    test('deleteProject removes project and refreshes dashboard', () async {
      final repo = FakeRepository()..projects[1] = project();
      final container = containerFor(repo);
      await container.read(dashboardProvider.future);

      await container.read(projectProvider(1).notifier).deleteProject();

      expect(repo.projects, isEmpty);
      expect(await container.read(dashboardProvider.future), isEmpty);
    });

    test(
      'archive archives once and is a no-op when already archived',
      () async {
        final repo = FakeRepository()..projects[1] = project();
        final container = containerFor(repo);

        await container.read(projectProvider(1).notifier).archive();
        expect(repo.projects[1]!.status, ProjectStatus.archived);
        expect(repo.projectUpdates, 1);

        await container.read(projectProvider(1).notifier).archive();
        expect(repo.projectUpdates, 1);
      },
    );

    test(
      'unarchive restores active or planned depending on sessions',
      () async {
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
        final container = containerFor(repo);

        await container.read(projectProvider(1).notifier).unarchive();
        expect(repo.projects[1]!.status, ProjectStatus.active);
        expect(repo.projectUpdates, 1);

        // Already active: no-op.
        await container.read(projectProvider(1).notifier).unarchive();
        expect(repo.projectUpdates, 1);

        // Archived with no sessions: returns to planned.
        repo.projects[1] = repo.projects[1]!.copyWith(
          status: ProjectStatus.archived,
        );
        repo.sessions.clear();
        await container.read(projectProvider(1).notifier).unarchive();
        expect(repo.projects[1]!.status, ProjectStatus.planned);
        expect(repo.projectUpdates, 2);
      },
    );
  });

  group('create notifiers', () {
    test('ProjectCreateNotifier inserts and refreshes dashboard', () async {
      final repo = FakeRepository();
      final container = containerFor(repo);
      await container.read(dashboardProvider.future);

      final id = await container
          .read(projectCreateProvider.notifier)
          .insertProject('New project', 'Desc');

      expect(id, 1);
      expect(repo.projects[1]!.name, 'New project');
      expect(repo.projects[1]!.status, ProjectStatus.planned);
      final dashboard = await container.read(dashboardProvider.future);
      expect(dashboard.single.project.name, 'New project');
    });

    test(
      'SessionCreateNotifier logs session and activates planned project',
      () async {
        final repo = FakeRepository()
          ..projects[1] = project(status: ProjectStatus.planned);
        final container = containerFor(repo);
        await container.read(dashboardProvider.future);

        await container
            .read(sessionCreateProvider.notifier)
            .logSession(45, 'notes', DateTime.utc(2026, 1, 1), 1);

        expect(repo.projects[1]!.status, ProjectStatus.active);
        expect(repo.projectUpdates, 1);
        expect(repo.sessions.single.durationMinutes, 45);
        final dashboard = await container.read(dashboardProvider.future);
        expect(dashboard.single.lastSession!.note, 'notes');

        // Active project is not updated again.
        await container
            .read(sessionCreateProvider.notifier)
            .logSession(15, 'more', DateTime.utc(2026, 1, 2), 1);
        expect(repo.projectUpdates, 1);
        expect(repo.sessions.length, 2);
      },
    );

    test('IdeaCreateNotifier inserts and refreshes ideas', () async {
      final repo = FakeRepository()..projects[1] = project();
      final container = containerFor(repo);
      await container.read(projectIdeasNotifier(1).future);

      await container
          .read(ideaCreateNotifier.notifier)
          .insertIdea('New idea', 1);

      expect(repo.ideas.values.single.description, 'New idea');
      final ideas = await container.read(projectIdeasNotifier(1).future);
      expect(ideas.single.description, 'New idea');
    });
  });

  group('update/delete notifiers', () {
    test('SessionNotifier updates and deletes sessions', () async {
      final repo = FakeRepository()
        ..projects[1] = project()
        ..sessions.add(
          Session(
            id: 1,
            projectId: 1,
            date: DateTime.utc(2026, 1, 1),
            durationMinutes: 30,
            note: 'old',
          ),
        );
      final container = containerFor(repo);
      final session = repo.sessions.single;

      await container
          .read(sessionProvider(1).notifier)
          .updateSession(session.copyWith(note: 'updated'));
      expect(repo.sessions.single.note, 'updated');

      await container.read(sessionProvider(1).notifier).delete();
      expect(repo.sessions, isEmpty);
    });

    test('IdeaNotifier updates and deletes ideas', () async {
      final repo = FakeRepository()
        ..projects[1] = project()
        ..ideas[1] = Idea(id: 1, projectId: 1, description: 'old');
      final container = containerFor(repo);

      await container
          .read(ideaProvider(1).notifier)
          .updateIdea(
            repo.ideas[1]!.copyWith(description: 'new', state: IdeaState.done),
          );
      expect(repo.ideas[1]!.description, 'new');
      expect(repo.ideas[1]!.state, IdeaState.done);

      await container.read(ideaProvider(1).notifier).delete();
      expect(repo.ideas, isEmpty);
    });
  });

  group('ProjectSessionsNotifier', () {
    test('loads pages and stops when no more sessions exist', () async {
      final repo = FakeRepository()..projects[1] = project();
      for (var day = 1; day <= 7; day++) {
        repo.sessions.add(
          Session(
            id: day,
            projectId: 1,
            date: DateTime.utc(2026, 1, day),
            durationMinutes: 10,
            note: 's$day',
          ),
        );
      }
      final container = containerFor(repo);

      final first = await container.read(projectSessionsProvider(1).future);
      expect(first.length, 5);

      final notifier = container.read(projectSessionsProvider(1).notifier);
      expect(notifier.hasMore(), isTrue);
      await notifier.loadMore();
      expect(container.read(projectSessionsProvider(1)).value!.length, 7);
      expect(notifier.hasMore(), isFalse);

      // Further calls return early.
      await notifier.loadMore();
      expect(container.read(projectSessionsProvider(1)).value!.length, 7);
    });

    test('empty project is exhausted on load', () async {
      final repo = FakeRepository()..projects[1] = project();
      final container = containerFor(repo);

      final first = await container.read(projectSessionsProvider(1).future);
      expect(first, isEmpty);
      final notifier = container.read(projectSessionsProvider(1).notifier);
      expect(notifier.hasMore(), isFalse);
      await notifier.loadMore();
      expect(notifier.hasMore(), isFalse);
    });

    test('exact page of sessions is exhausted on load', () async {
      final repo = FakeRepository()..projects[1] = project();
      for (var day = 1; day <= Constants.limit; day++) {
        repo.sessions.add(
          Session(
            id: day,
            projectId: 1,
            date: DateTime.utc(2026, 1, day),
            durationMinutes: 10,
            note: 's$day',
          ),
        );
      }
      final container = containerFor(repo);

      final first = await container.read(projectSessionsProvider(1).future);
      expect(first.length, Constants.limit);
      final notifier = container.read(projectSessionsProvider(1).notifier);
      expect(notifier.hasMore(), isFalse);
      await notifier.loadMore();
      expect(
        container.read(projectSessionsProvider(1)).value!.length,
        Constants.limit,
      );
    });
  });

  test('tab reset providers start at zero and can be bumped', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(dashboardTabResetProvider), 0);
    expect(container.read(projectTabResetProvider), 0);

    container.read(dashboardTabResetProvider.notifier).state++;
    container.read(projectTabResetProvider.notifier).state = 3;
    expect(container.read(dashboardTabResetProvider), 1);
    expect(container.read(projectTabResetProvider), 3);
  });
}
