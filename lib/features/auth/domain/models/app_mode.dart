/// Client-side active surface ("mode") of the signed-in account.
///
/// The backend has no switch-role endpoint: every account keeps its real role
/// and grants, and the server stays the security boundary. A mode only picks
/// which UI surface — and which capability map — the app renders.
///
/// Labels are masculine («الطالب»، «المشرف»، «المدرس») and never «المشرفة».
enum AppMode {
  student('student', 'الطالب'),
  supervisor('supervisor', 'المشرف'),
  teacher('teacher', 'المدرس');

  const AppMode(this.value, this.label);

  /// Stable key used for persistence (`SecureStorage.writeActiveMode`).
  final String value;

  /// Masculine Arabic label shown on the mode switcher.
  final String label;

  static AppMode? fromValue(String? value) {
    for (final mode in AppMode.values) {
      if (mode.value == value) return mode;
    }
    return null;
  }

  /// The surface a route path belongs to, or null when the path is
  /// surface-neutral (`/`, `/welcome`, `/not-allowed`, `/g/:token`, ...).
  static AppMode? modeForPath(String path) {
    if (path == '/my-progress' || path.startsWith('/my-progress/')) {
      return AppMode.student;
    }
    if (path == '/admin' || path.startsWith('/admin/')) {
      return AppMode.supervisor;
    }
    if (path == '/teacher' || path.startsWith('/teacher/')) {
      return AppMode.teacher;
    }
    return null;
  }
}
