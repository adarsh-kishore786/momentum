import 'package:momentum/constants.dart';
import 'package:momentum/data/repository.dart';
import 'package:momentum/models/idea.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/models/project_with_last_session.dart';
import 'package:momentum/models/session.dart';
import 'package:momentum/models/session_cursor.dart';
import 'package:momentum/models/session_with_project.dart';

/// In-memory [Repository] for unit and widget tests.
class FakeRepository implements Repository {
  final Map<int, Project> projects = {};
  final List<Session> sessions = [];
  final Map<int, Idea> ideas = {};

  int _nextProjectId = 1;
  int _nextSessionId = 1;
  int _nextIdeaId = 1;

  int projectUpdates = 0;

  @override
  Future<int> insertProject(Project project) async {
    final id = project.id ?? _nextProjectId++;
    if (id >= _nextProjectId) _nextProjectId = id + 1;
    projects[id] = project.copyWith(id: id);
    return id;
  }

  @override
  Future<void> updateProject(Project project) async {
    projectUpdates++;
    projects[project.id!] = project;
  }

  @override
  Future<void> deleteProject(int projectId) async {
    projects.remove(projectId);
    sessions.removeWhere((s) => s.projectId == projectId);
    ideas.removeWhere((_, idea) => idea.projectId == projectId);
  }

  @override
  Future<Project> getProjectById(int projectId) async {
    final project = projects[projectId];
    if (project == null) throw StateError('Project $projectId not found');
    return project;
  }

  @override
  Future<List<ProjectWithLastSession>> getProjectsWithLastSession() async {
    final result = <ProjectWithLastSession>[];
    for (final project in projects.values) {
      final own = sessions.where((s) => s.projectId == project.id).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      result.add(
        ProjectWithLastSession(
          project: project,
          lastSession: own.isEmpty ? null : own.first,
        ),
      );
    }
    result.sort((a, b) {
      final ad = a.lastSession?.date;
      final bd = b.lastSession?.date;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return bd.compareTo(ad);
    });
    return result;
  }

  @override
  Future<bool> isProjectActive(int projectId) async =>
      sessions.any((s) => s.projectId == projectId);

  @override
  Future<Session> insertSession(Session session) async {
    final id = session.id ?? _nextSessionId++;
    if (id >= _nextSessionId) _nextSessionId = id + 1;
    final stored = session.copyWith(id: id);
    sessions.add(stored);
    return stored;
  }

  @override
  Future<void> deleteSession(int sessionId) async {
    sessions.removeWhere((s) => s.id == sessionId);
  }

  @override
  Future<void> updateSession(Session session) async {
    final index = sessions.indexWhere((s) => s.id == session.id);
    if (index == -1) throw StateError('Session ${session.id} not found');
    sessions[index] = session;
  }

  @override
  Future<List<Session>> getProjectSessions(int projectId, int offset) async {
    final own = sessions.where((s) => s.projectId == projectId).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : a.id!.compareTo(b.id!);
      });
    return own.skip(offset).take(Constants.limit + 1).toList();
  }

  @override
  Future<List<SessionWithProjectName>> getAllSessions({
    SessionCursor? after,
    int? limit,
  }) async {
    final all = sessions.toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : a.id!.compareTo(b.id!);
      });
    var filtered = all.where((s) {
      if (after == null) return true;
      if (s.date.isBefore(after.date)) return true;
      return s.date == after.date && s.id! > after.id;
    });
    if (limit != null) filtered = filtered.take(limit);
    return filtered
        .map(
          (s) => SessionWithProjectName(
            session: s,
            projectName: projects[s.projectId]?.name ?? '',
          ),
        )
        .toList();
  }

  @override
  Future<int> insertIdea(Idea idea) async {
    final id = idea.id ?? _nextIdeaId++;
    if (id >= _nextIdeaId) _nextIdeaId = id + 1;
    ideas[id] = idea.copyWith(id: id);
    return id;
  }

  @override
  Future<void> updateIdea(Idea idea) async {
    ideas[idea.id!] = idea;
  }

  @override
  Future<void> deleteIdea(int ideaId) async {
    ideas.remove(ideaId);
  }

  @override
  Future<List<Idea>> getIdeas(int projectId) async {
    final own = ideas.values.where((i) => i.projectId == projectId).toList()
      ..sort((a, b) => a.description.compareTo(b.description));
    return own;
  }
}
