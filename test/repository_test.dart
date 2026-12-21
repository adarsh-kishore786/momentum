import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/data/daos/idea_dao.dart';
import 'package:momentum/data/daos/project_dao.dart';
import 'package:momentum/data/daos/session_dao.dart';
import 'package:momentum/data/repository.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/idea_state.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_status.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/models/session_cursor.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late SqfliteRepository repository;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute(Project.createTableSql);
          await db.execute(Session.createTableSql);
          await db.execute(Idea.createTableSql);
        },
      ),
    );
    repository = SqfliteRepository(
      projectDao: ProjectDao(db: db),
      sessionDao: SessionDao(db: db),
      ideaDao: IdeaDao(db: db),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('project operations delegate to the DAO', () async {
    final id = await repository.insertProject(
      Project(name: 'A', description: 'desc'),
    );
    expect((await repository.getProjectById(id)).name, 'A');

    await repository.updateProject(
      Project(id: id, name: 'B', description: 'desc'),
    );
    expect((await repository.getProjectById(id)).name, 'B');
    expect(await repository.isProjectActive(id), isFalse);

    final rows = await repository.getProjectsWithLastSession();
    expect(rows.single.project.name, 'B');

    await repository.deleteProject(id);
    final remaining = await repository.getProjectsWithLastSession();
    expect(remaining, isEmpty);
  });

  test('session operations delegate to the DAO', () async {
    final projectId = await repository.insertProject(
      Project(name: 'P', description: '', status: ProjectStatus.active),
    );
    final first = await repository.insertSession(
      Session(
        projectId: projectId,
        date: DateTime.utc(2026, 1, 1),
        durationMinutes: 30,
        note: 'first',
      ),
    );
    final second = await repository.insertSession(
      Session(
        projectId: projectId,
        date: DateTime.utc(2026, 1, 2),
        durationMinutes: 45,
        note: 'second',
      ),
    );
    expect(await repository.isProjectActive(projectId), isTrue);

    expect((await repository.getProjectSessions(projectId, 0)).length, 2);
    expect(await repository.getAllSessions(), hasLength(2));
    expect(await repository.getAllSessions(limit: 1), hasLength(1));
    final afterFirst = await repository.getAllSessions(
      after: SessionCursor(date: second.date, id: second.id!),
    );
    expect(afterFirst.single.session.id, first.id);

    await repository.updateSession(first.copyWith(note: 'updated'));
    final updated = await repository.getProjectSessions(projectId, 0);
    expect(updated.any((s) => s.note == 'updated'), isTrue);

    await repository.deleteSession(second.id!);
    expect(await repository.getProjectSessions(projectId, 0), hasLength(1));
  });

  test('idea operations delegate to the DAO', () async {
    final projectId = await repository.insertProject(
      Project(name: 'P', description: '', status: ProjectStatus.active),
    );
    final id = await repository.insertIdea(
      Idea(projectId: projectId, description: 'first'),
    );
    expect((await repository.getIdeas(projectId)).single.id, id);

    await repository.updateIdea(
      Idea(
        id: id,
        projectId: projectId,
        description: 'first',
        state: IdeaState.done,
      ),
    );
    expect((await repository.getIdeas(projectId)).single.state, IdeaState.done);

    await repository.deleteIdea(id);
    expect(await repository.getIdeas(projectId), isEmpty);
  });
}
