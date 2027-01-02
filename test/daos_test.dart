import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/constants.dart';
import 'package:momentum/data/daos/idea_dao.dart';
import 'package:momentum/data/daos/project_dao.dart';
import 'package:momentum/data/daos/session_dao.dart';
import 'package:momentum/data/database_exception.dart';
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
  late ProjectDao projectDao;
  late SessionDao sessionDao;
  late IdeaDao ideaDao;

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
    projectDao = ProjectDao(db: db);
    sessionDao = SessionDao(db: db);
    ideaDao = IdeaDao(db: db);
  });

  tearDown(() async {
    try {
      await db.close();
    } catch (_) {}
  });

  Session session(
    int projectId,
    int day, {
    int duration = 30,
    String note = 'note',
  }) => Session(
    projectId: projectId,
    date: DateTime.utc(2026, 1, day),
    durationMinutes: duration,
    note: note,
  );

  group('ProjectDao', () {
    test('insert, getById, update, delete', () async {
      final id = await projectDao.insert(
        Project(name: 'A', description: 'desc'),
      );
      final fetched = await projectDao.getById(id);
      expect(fetched.name, 'A');
      expect(fetched.status, ProjectStatus.planned);

      await projectDao.update(
        fetched.copyWith(name: 'B', status: ProjectStatus.active),
      );
      final updated = await projectDao.getById(id);
      expect(updated.name, 'B');
      expect(updated.status, ProjectStatus.active);

      await projectDao.delete(id);
      await expectLater(
        projectDao.getById(id),
        throwsA(isA<MomentumDBException>()),
      );
    });

    test('update requires an id and reports missing rows', () async {
      await expectLater(
        projectDao.update(Project(name: 'No id', description: '')),
        throwsArgumentError,
      );
      await expectLater(
        projectDao.update(Project(id: 99, name: 'Missing', description: '')),
        throwsA(
          isA<MomentumDBException>().having(
            (e) => e.message,
            'message',
            'Project not found: 99',
          ),
        ),
      );
    });

    test('getAll filters by status and sorts by name', () async {
      await projectDao.insert(
        Project(name: 'Zed', description: '', status: ProjectStatus.active),
      );
      await projectDao.insert(
        Project(name: 'Alpha', description: '', status: ProjectStatus.active),
      );
      await projectDao.insert(
        Project(name: 'Mid', description: '', status: ProjectStatus.planned),
      );

      final all = await projectDao.getAll();
      expect(all.map((p) => p.name), ['Alpha', 'Mid', 'Zed']);

      final active = await projectDao.getAll(status: ProjectStatus.active);
      expect(active.map((p) => p.name), ['Alpha', 'Zed']);
    });

    test('isProjectActive checks for any session', () async {
      final id = await projectDao.insert(
        Project(name: 'A', description: '', status: ProjectStatus.active),
      );
      expect(await projectDao.isProjectActive(id), isFalse);
      await sessionDao.insert(session(id, 1));
      expect(await projectDao.isProjectActive(id), isTrue);
    });

    test('getProjectsWithLastSession joins latest session', () async {
      final withSessions = await projectDao.insert(
        Project(name: 'B', description: '', status: ProjectStatus.active),
      );
      final without = await projectDao.insert(
        Project(name: 'A', description: '', status: ProjectStatus.planned),
      );
      await sessionDao.insert(session(withSessions, 1, note: 'old'));
      await sessionDao.insert(session(withSessions, 3, note: 'latest'));

      final rows = await projectDao.getProjectsWithLastSession();
      expect(rows.length, 2);
      expect(rows.first.project.id, withSessions);
      expect(rows.first.lastSession!.note, 'latest');
      expect(rows.last.project.id, without);
      expect(rows.last.lastSession, isNull);
    });

    test('wraps database errors in MomentumDBException', () async {
      await projectDao.insert(Project(id: 1, name: 'A', description: ''));
      // Duplicate primary key triggers an insert failure.
      await expectLater(
        projectDao.insert(Project(id: 1, name: 'B', description: '')),
        throwsA(isA<MomentumDBException>()),
      );

      await db.execute('DROP TABLE project');
      await db.execute('DROP TABLE session');
      await expectLater(
        projectDao.getById(1),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        projectDao.update(Project(id: 1, name: 'B', description: '')),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        projectDao.delete(1),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        projectDao.getAll(),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        projectDao.isProjectActive(1),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        projectDao.getProjectsWithLastSession(),
        throwsA(isA<MomentumDBException>()),
      );
    });
  });

  group('SessionDao', () {
    test('insert, update, delete and validation', () async {
      final projectId = await projectDao.insert(
        Project(name: 'P', description: '', status: ProjectStatus.active),
      );
      final inserted = await sessionDao.insert(session(projectId, 2));
      expect(inserted.id, isNotNull);

      await sessionDao.update(inserted.copyWith(note: 'changed'));
      final sessions = await sessionDao.getProjectSessions(projectId, 0);
      expect(sessions.single.note, 'changed');

      await sessionDao.delete(inserted.id!);
      expect(await sessionDao.getProjectSessions(projectId, 0), isEmpty);

      await expectLater(
        sessionDao.update(session(projectId, 1)),
        throwsArgumentError,
      );
      await expectLater(
        sessionDao.update(session(projectId, 1).copyWith(id: 99)),
        throwsA(isA<MomentumDBException>()),
      );
    });

    test('getProjectSessions paginates with limit and offset', () async {
      final projectId = await projectDao.insert(
        Project(name: 'P', description: '', status: ProjectStatus.active),
      );
      for (var day = 1; day <= Constants.limit + 2; day++) {
        await sessionDao.insert(session(projectId, day));
      }

      // Fetches one lookahead row beyond the page size to detect more pages.
      final first = await sessionDao.getProjectSessions(projectId, 0);
      expect(first.length, Constants.limit + 1);
      expect(first.first.date, DateTime.utc(2026, 1, Constants.limit + 2));

      final second = await sessionDao.getProjectSessions(
        projectId,
        Constants.limit,
      );
      expect(second.length, 2);
      expect(second.last.date, DateTime.utc(2026, 1, 1));
    });

    test('getAll joins project names and supports cursor pagination', () async {
      final p1 = await projectDao.insert(
        Project(name: 'One', description: '', status: ProjectStatus.active),
      );
      final p2 = await projectDao.insert(
        Project(name: 'Two', description: '', status: ProjectStatus.active),
      );
      final s1 = await sessionDao.insert(session(p1, 1, note: 'a'));
      final s2 = await sessionDao.insert(session(p2, 2, note: 'b'));
      final s3 = await sessionDao.insert(session(p1, 2, note: 'c'));

      final all = await sessionDao.getAll();
      expect(all.length, 3);
      expect(all.map((s) => s.session.note), ['b', 'c', 'a']);
      expect(all.first.projectName, 'Two');

      // Same date as s2/s3: cursor after s2 by id.
      final afterS2 = await sessionDao.getAll(
        after: SessionCursor(date: s2.date, id: s2.id!),
      );
      expect(afterS2.map((s) => s.session.id), [s3.id, s1.id]);

      await expectLater(sessionDao.getAll(limit: 0), throwsArgumentError);
      await expectLater(
        sessionDao.getAll(after: SessionCursor(date: s2.date, id: 0)),
        throwsArgumentError,
      );
    });

    test('wraps database errors in MomentumDBException', () async {
      // Foreign key violation on insert.
      await expectLater(
        sessionDao.insert(session(999, 1)),
        throwsA(isA<MomentumDBException>()),
      );

      final projectId = await projectDao.insert(
        Project(name: 'P', description: '', status: ProjectStatus.active),
      );
      final inserted = await sessionDao.insert(session(projectId, 1));

      await db.execute('DROP TABLE session');
      await expectLater(
        sessionDao.delete(inserted.id!),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        sessionDao.update(inserted.copyWith(note: 'x')),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        sessionDao.getProjectSessions(projectId, 0),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        sessionDao.getAll(),
        throwsA(isA<MomentumDBException>()),
      );
    });
  });

  group('IdeaDao', () {
    test('insert, update, delete, getIdeas and isIdeaDone', () async {
      final projectId = await projectDao.insert(
        Project(name: 'P', description: '', status: ProjectStatus.active),
      );
      final id = await ideaDao.insert(
        Idea(projectId: projectId, description: 'B idea'),
      );
      await ideaDao.insert(Idea(projectId: projectId, description: 'A idea'));

      final ideas = await ideaDao.getIdeas(projectId);
      expect(ideas.map((i) => i.description), ['A idea', 'B idea']);
      expect(await ideaDao.isIdeaDone(id), isFalse);

      await ideaDao.update(
        Idea(
          id: id,
          projectId: projectId,
          description: 'B idea',
          state: IdeaState.done,
        ),
      );
      expect(await ideaDao.isIdeaDone(id), isTrue);

      await ideaDao.delete(id);
      final remaining = await ideaDao.getIdeas(projectId);
      expect(remaining.length, 1);

      await expectLater(
        ideaDao.update(Idea(projectId: projectId, description: 'no id')),
        throwsArgumentError,
      );
      await expectLater(
        ideaDao.update(
          Idea(id: 99, projectId: projectId, description: 'missing'),
        ),
        throwsA(isA<MomentumDBException>()),
      );
    });

    test('wraps database errors in MomentumDBException', () async {
      // Foreign key violation on insert.
      await expectLater(
        ideaDao.insert(Idea(projectId: 999, description: 'orphan')),
        throwsA(isA<MomentumDBException>()),
      );

      final projectId = await projectDao.insert(
        Project(name: 'P', description: '', status: ProjectStatus.active),
      );
      final id = await ideaDao.insert(
        Idea(projectId: projectId, description: 'idea'),
      );

      await db.execute('DROP TABLE idea');
      await expectLater(
        ideaDao.update(Idea(id: id, projectId: projectId, description: 'x')),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        ideaDao.delete(id),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        ideaDao.getIdeas(projectId),
        throwsA(isA<MomentumDBException>()),
      );
      await expectLater(
        ideaDao.isIdeaDone(id),
        throwsA(isA<MomentumDBException>()),
      );
    });
  });
}
