import '../../admin/data/admin_repository.dart';
import '../../admin/domain/admin_models.dart';
import '../domain/teacher_models.dart';

/// Loads the teacher's students and merges each student with the teams (and
/// type switches) that grant record writes. The server already scopes
/// [AdminRepository.teams] to the teacher's teams.
class TeacherRosterService {
  const TeacherRosterService(this.repository);

  final AdminRepository repository;

  /// One `/students?teamIds=` read instead of a `/teams/{id}/students` fan-out;
  /// each returned row carries its teams (`id`/`name`), so grouping happens
  /// locally against the teacher's scoped teams.
  static const int _pageSize = 200;

  Future<List<TeacherRosterEntry>> load() async {
    final teams = await repository.teams();
    if (teams.isEmpty) return const [];

    final students = await repository.studentsByTeamIds([
      for (final team in teams) team.id,
    ], pageSize: _pageSize);
    final teamById = {for (final team in teams) team.id: team};

    final byStudent = <int, TeacherRosterEntry>{};
    for (final student in students) {
      final entry = byStudent.putIfAbsent(
        student.id,
        () => TeacherRosterEntry(student: student),
      );
      final matched = _teamsFor(student, teamById, teams);
      for (final team in matched) {
        if (!entry.teams.any((existing) => existing.id == team.id)) {
          entry.teams.add(team);
        }
      }
    }

    final roster = byStudent.values.toList()
      ..sort((a, b) => a.student.name.compareTo(b.student.name));
    return roster;
  }

  /// The teacher-scoped teams the row belongs to. Ids are authoritative; a
  /// legacy payload that only names teams falls back to an exact name match.
  /// Teams outside [teamById] are never attached: teacher scoping is kept.
  List<AdminTeamRow> _teamsFor(
    AdminStudentRow student,
    Map<int, AdminTeamRow> teamById,
    List<AdminTeamRow> teams,
  ) {
    if (student.teamIds.isNotEmpty) {
      return [
        for (final id in student.teamIds)
          if (teamById[id] != null) teamById[id]!,
      ];
    }
    final names = student.teamList.isNotEmpty
        ? student.teamList
        : [
            for (final name in student.teamNames.split(' · '))
              if (name.trim().isNotEmpty) name,
          ];
    final wanted = {
      for (final name in names)
        if (name.trim().isNotEmpty) name.trim(),
    };
    if (wanted.isEmpty) return const [];
    return [
      for (final team in teams)
        if (wanted.contains(team.name.trim())) team,
    ];
  }

  Future<List<AdminCourseSummary>> courses() => repository.courses();

  Future<List<AdminSessionRow>> sessions(int courseId) =>
      repository.courseSessions(courseId);
}
