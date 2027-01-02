import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/data/backup_exception.dart';
import 'package:momentum/data/database_exception.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/idea_state.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_status.dart';
import 'package:momentum/models/project_with_last_session.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/models/session_cursor.dart';
import 'package:momentum/models/session_with_project.dart';
import 'package:momentum/models/settings.dart';

void main() {
  group('Project', () {
    test('toMap / fromMap round trip', () {
      final project = Project(
        id: 1,
        name: 'Momentum',
        description: 'Tracker',
        notes: 'Some **markdown** notes',
        status: ProjectStatus.active,
      );
      final map = project.toMap();
      expect(map, {
        'id': 1,
        'name': 'Momentum',
        'description': 'Tracker',
        'notes': 'Some **markdown** notes',
        'status': 'active',
      });

      final restored = Project.fromMap(map);
      expect(restored.id, 1);
      expect(restored.name, 'Momentum');
      expect(restored.description, 'Tracker');
      expect(restored.notes, 'Some **markdown** notes');
      expect(restored.status, ProjectStatus.active);
    });

    test('toMap omits null id and copyWith updates fields', () {
      final project = Project(name: 'A', description: 'B');
      expect(project.toMap().containsKey('id'), isFalse);

      final updated = project.copyWith(
        id: 7,
        name: 'C',
        description: 'D',
        status: ProjectStatus.archived,
      );
      expect(updated.id, 7);
      expect(updated.name, 'C');
      expect(updated.description, 'D');
      expect(updated.status, ProjectStatus.archived);

      final same = project.copyWith();
      expect(same.name, 'A');
      expect(same.id, isNull);
      expect(same.notes, '');
    });
  });

  group('Session', () {
    final date = DateTime.utc(2026, 1, 2, 3, 4, 5);

    test('toMap / fromMap round trip', () {
      final session = Session(
        id: 2,
        projectId: 1,
        date: date,
        durationMinutes: 45,
        note: 'Worked on tests',
      );
      final map = session.toMap();
      expect(map['id'], 2);
      expect(map['project_id'], 1);
      expect(map['date'], date.millisecondsSinceEpoch);
      expect(map['duration_minutes'], 45);
      expect(map['note'], 'Worked on tests');

      final restored = Session.fromMap(map);
      expect(restored.id, 2);
      expect(restored.projectId, 1);
      expect(restored.date, date);
      expect(restored.date.isUtc, isTrue);
      expect(restored.durationMinutes, 45);
      expect(restored.note, 'Worked on tests');
    });

    test('toMap omits null id and copyWith updates fields', () {
      final session = Session(
        projectId: 1,
        date: date,
        durationMinutes: 10,
        note: 'n',
      );
      expect(session.toMap().containsKey('id'), isFalse);

      final updated = session.copyWith(
        id: 9,
        projectId: 3,
        date: DateTime.utc(2026, 2),
        durationMinutes: 60,
        note: 'updated',
      );
      expect(updated.id, 9);
      expect(updated.projectId, 3);
      expect(updated.durationMinutes, 60);
      expect(updated.note, 'updated');
    });
  });

  group('Idea', () {
    test('toMap / fromMap round trip and copyWith', () {
      final idea = Idea(
        id: 4,
        projectId: 1,
        description: 'Ship it',
        state: IdeaState.done,
      );
      final map = idea.toMap();
      expect(map, {
        'id': 4,
        'project_id': 1,
        'description': 'Ship it',
        'state': 'done',
      });
      final restored = Idea.fromMap(map);
      expect(restored.state, IdeaState.done);
      expect(restored.description, 'Ship it');

      final open = Idea(projectId: 1, description: 'New');
      expect(open.toMap().containsKey('id'), isFalse);
      expect(open.state, IdeaState.open);
      final updated = open.copyWith(
        id: 5,
        projectId: 2,
        description: 'Changed',
        state: IdeaState.done,
      );
      expect(updated.id, 5);
      expect(updated.projectId, 2);
      expect(updated.description, 'Changed');
      expect(updated.state, IdeaState.done);
    });
  });

  group('joined models', () {
    test('ProjectWithLastSession parses project without a session', () {
      final row = ProjectWithLastSession.fromMap({
        'p_id': 1,
        'p_name': 'P',
        'p_status': 'planned',
        'p_description': 'D',
        's_id': null,
        's_date': null,
        's_duration_minutes': null,
        's_note': null,
      });
      expect(row.project.id, 1);
      expect(row.project.status, ProjectStatus.planned);
      expect(row.lastSession, isNull);
    });

    test('ProjectWithLastSession parses project with a session', () {
      final date = DateTime.utc(2026, 1, 1);
      final row = ProjectWithLastSession.fromMap({
        'p_id': 1,
        'p_name': 'P',
        'p_status': 'active',
        'p_description': 'D',
        's_id': 10,
        's_date': date.millisecondsSinceEpoch,
        's_duration_minutes': 30,
        's_note': 'note',
      });
      expect(row.lastSession, isNotNull);
      expect(row.lastSession!.id, 10);
      expect(row.lastSession!.projectId, 1);
      expect(row.lastSession!.date, date);
      expect(row.lastSession!.durationMinutes, 30);
      expect(row.lastSession!.note, 'note');
    });

    test('SessionWithProjectName.fromMap parses session and project name', () {
      final date = DateTime.utc(2026, 3, 4);
      final result = SessionWithProjectName.fromMap({
        'id': 3,
        'project_id': 2,
        'date': date.millisecondsSinceEpoch,
        'duration_minutes': 15,
        'note': 'hello',
        'project_name': 'Project X',
      });
      expect(result.projectName, 'Project X');
      expect(result.session.id, 3);
      expect(result.session.note, 'hello');
    });

    test('SessionCursor holds date and id', () {
      final date = DateTime.utc(2026, 5, 6);
      final cursor = SessionCursor(date: date, id: 11);
      expect(cursor.date, date);
      expect(cursor.id, 11);
    });
  });

  group('Settings', () {
    test('toJson / fromJson round trip and fallback', () {
      const settings = Settings(themeMode: ThemeMode.dark);
      expect(settings.toJson(), {'themeMode': 'dark'});
      expect(Settings.fromJson(settings.toJson()).themeMode, ThemeMode.dark);
      expect(
        Settings.fromJson({'themeMode': 'unknown'}).themeMode,
        ThemeMode.system,
      );
      expect(
        const Settings().copyWith(themeMode: ThemeMode.light).themeMode,
        ThemeMode.light,
      );
    });
  });

  group('exceptions', () {
    test('MomentumDBException includes cause when present', () {
      expect(
        const MomentumDBException('oops').toString(),
        'MomentumDBException: oops',
      );
      expect(
        const MomentumDBException('oops', cause: 'bad').toString(),
        'MomentumDBException: oops (caused by: bad)',
      );
    });

    test('backup exceptions expose messages', () {
      expect(
        const InvalidBackupFileException().message,
        'Selected file is not a valid Momentum backup.',
      );
      expect(const BackupIOException('io').message, 'io');
    });
  });
}
