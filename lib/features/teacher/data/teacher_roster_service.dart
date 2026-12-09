import '../../admin/data/admin_repository.dart';
import '../../admin/domain/admin_models.dart';
import '../domain/teacher_models.dart';

/// Loads the teacher's students and merges each student with the teams (and
/// type switches) that grant record writes. The server already scopes
/// [AdminRepository.teams] to the teacher's teams.
class TeacherRosterService {
  const TeacherRosterService(this.repository);

  final AdminRepository repository;

  Future<List<TeacherRosterEntry>> load() async {
    final teams = await repository.teams();
    if (teams.isEmpty) return const [];

    // Teams are independent: one wave instead of a round-trip per team.
    final rosters = await Future.wait([
      for (final team in teams) repository.teamStudents(team.id),
    ]);

    final byStudent = <int, TeacherRosterEntry>{};
    for (var i = 0; i < teams.length; i++) {
      final team = teams[i];
      for (final student in rosters[i]) {
        final entry = byStudent.putIfAbsent(
          student.id,
          () => TeacherRosterEntry(student: student),
        );
        if (!entry.teams.any((existing) => existing.id == team.id)) {
          entry.teams.add(team);
        }
      }
    }

    final roster = byStudent.values.toList()
      ..sort((a, b) => a.student.name.compareTo(b.student.name));
    return roster;
  }

  Future<List<AdminCourseSummary>> courses() => repository.courses();

  Future<List<AdminSessionRow>> sessions(int courseId) =>
      repository.courseSessions(courseId);
}
