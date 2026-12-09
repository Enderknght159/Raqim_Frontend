import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../admin/data/admin_repository.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../student/domain/models/student_models.dart';

/// What the attendance screen last did, so the UI can show the undo/adjust
/// banner without keeping duplicate state in the widget.
enum AttendanceEventKind { registered, removed, failed, duplicate }

class AttendanceEvent {
  const AttendanceEvent({
    required this.kind,
    required this.studentId,
    required this.studentName,
    this.time,
    this.message,
  });

  final AttendanceEventKind kind;
  final int studentId;
  final String studentName;
  final DateTime? time;
  final String? message;
}

class SessionAttendanceState {
  const SessionAttendanceState({
    this.loading = true,
    this.session,
    this.members = const [],
    this.attendance = const [],
    this.registered = const {},
    this.pending = const {},
    this.scanning = false,
    this.query = '',
    this.externalResults = const [],
    this.externalLoading = false,
    this.externalError,
    this.externalQuery = '',
    this.filter,
    this.error,
    this.permissions,
    this.lastScan,
    this.lastScanOk = true,
    this.event,
    this.eventId = 0,
  });

  final bool loading;
  final AdminSessionRow? session;
  final List<AdminSessionMember> members;
  final List<AdminAttendanceRow> attendance;
  final Map<int, DateTime> registered;
  final Set<int> pending;
  final bool scanning;
  final String query;

  /// Mosque-wide matches for [query] (from `AdminRepository.studentsPage`),
  /// used to surface students who never attended this course — the session
  /// roster cannot contain them.
  final List<AdminStudentRow> externalResults;
  final bool externalLoading;
  final Object? externalError;

  /// The query [externalResults] belong to; stale pages are never shown.
  final String externalQuery;
  final String? filter;
  final Object? error;

  /// Bundle `permissions` (G7). Null on old servers; when present and
  /// `attendance == false`, the caller may read records but not mark
  /// attendance, so every mutation below is a no-op.
  final SessionPermissions? permissions;
  final String? lastScan;
  final bool lastScanOk;
  final AttendanceEvent? event;
  final int eventId;

  bool get isReady => session != null && !loading && error == null;

  /// Legacy servers omit `permissions`; marking stays available for them.
  bool get attendanceAllowed => permissions?.attendance ?? true;

  /// Roster fallback when the server has no course roster yet: the students
  /// already scanned in this session still need to be visible.
  List<AdminSessionMember> get roster {
    if (members.isNotEmpty) return members;
    return [
      for (final row in attendance)
        AdminSessionMember(
          studentId: row.studentId,
          name: row.name,
          arrivalTime: row.arrivalTime,
        ),
    ];
  }

  AttendanceCategory? categoryOf(int studentId) {
    for (final row in attendance) {
      if (row.studentId == studentId) return row.category;
    }
    for (final member in members) {
      if (member.studentId == studentId) return member.category;
    }
    return null;
  }

  bool matchesFilter(AdminSessionMember member) {
    switch (filter) {
      case 'مبكر':
        return categoryOf(member.studentId) == AttendanceCategory.early;
      case 'في الوقت':
        return categoryOf(member.studentId) == AttendanceCategory.onTime;
      case 'متأخر':
        return categoryOf(member.studentId) == AttendanceCategory.late;
      case 'غائب':
        return !registered.containsKey(member.studentId);
      default:
        return true;
    }
  }

  List<AdminSessionMember> get visible {
    final q = query.trim().toLowerCase();
    return [
      for (final member in roster)
        if ((q.isEmpty ||
                member.name.toLowerCase().contains(q) ||
                member.barcode.toLowerCase().contains(q) ||
                member.studentId.toString().contains(q)) &&
            matchesFilter(member))
          member,
    ];
  }

  /// Mosque students matching [query] who are not part of the course roster
  /// and not registered in this session yet — rendered in «طلاب آخرون».
  ///
  /// Returns nothing for an empty/settled-elsewhere query so a stale response
  /// can never leak into a different search.
  List<AdminStudentRow> get externalOthers {
    final q = query.trim();
    if (q.isEmpty || externalQuery != q) return const [];
    final rosterIds = {for (final member in roster) member.studentId};
    return [
      for (final student in externalResults)
        if (!rosterIds.contains(student.id) &&
            !registered.containsKey(student.id) &&
            studentMatchesQuery(student, q))
          student,
    ];
  }

  SessionAttendanceState copyWith({
    bool? loading,
    AdminSessionRow? session,
    List<AdminSessionMember>? members,
    List<AdminAttendanceRow>? attendance,
    Map<int, DateTime>? registered,
    Set<int>? pending,
    bool? scanning,
    String? query,
    List<AdminStudentRow>? externalResults,
    bool? externalLoading,
    Object? externalError,
    bool clearExternalError = false,
    String? externalQuery,
    String? filter,
    bool clearFilter = false,
    Object? error,
    bool clearError = false,
    SessionPermissions? permissions,
    String? lastScan,
    bool? lastScanOk,
    AttendanceEvent? event,
    int? eventId,
  }) {
    return SessionAttendanceState(
      loading: loading ?? this.loading,
      session: session ?? this.session,
      members: members ?? this.members,
      attendance: attendance ?? this.attendance,
      registered: registered ?? this.registered,
      pending: pending ?? this.pending,
      scanning: scanning ?? this.scanning,
      query: query ?? this.query,
      externalResults: externalResults ?? this.externalResults,
      externalLoading: externalLoading ?? this.externalLoading,
      externalError: clearExternalError
          ? null
          : (externalError ?? this.externalError),
      externalQuery: externalQuery ?? this.externalQuery,
      filter: clearFilter ? null : (filter ?? this.filter),
      error: clearError ? null : (error ?? this.error),
      permissions: permissions ?? this.permissions,
      lastScan: lastScan ?? this.lastScan,
      lastScanOk: lastScanOk ?? this.lastScanOk,
      event: event ?? this.event,
      eventId: eventId ?? this.eventId,
    );
  }
}

/// Owns the attendance screen state: roster, registered map, per-student
/// pending operations, scanning and the transient undo event.
class SessionAttendanceCubit extends Cubit<SessionAttendanceState> {
  SessionAttendanceCubit(this._repository, {required this.sessionId})
    : super(const SessionAttendanceState());

  final AdminRepository _repository;
  final int sessionId;
  int _eventId = 0;
  int _externalSearchId = 0;

  Future<void> load() async {
    // Any in-flight mosque search belongs to the previous load.
    _externalSearchId++;
    emit(state.copyWith(loading: true, clearError: true));
    try {
      // One bundle request carries the session row, roster, attendance and
      // records. The repository falls back to the legacy reads (403/404/405/
      // 422) so record-only supervisors keep working unchanged.
      final bundle = await _repository.sessionBundle(sessionId);
      final session = bundle.session;
      final members = bundle.roster;
      final attendance = bundle.attendance;
      final registered = <int, DateTime>{
        // The bundle roster carries arrival times even when the attendance
        // list is omitted by a role-limited payload.
        for (final member in members)
          if (member.arrivalTime != null) member.studentId: member.arrivalTime!,
        for (final row in attendance)
          if (row.arrivalTime != null) row.studentId: row.arrivalTime!,
      };
      emit(
        SessionAttendanceState(
          loading: false,
          session: session,
          members: members,
          attendance: attendance,
          registered: registered,
          permissions: bundle.permissions,
        ),
      );
    } catch (error) {
      emit(state.copyWith(loading: false, error: error));
    }
  }

  void setQuery(String value) => emit(state.copyWith(query: value));

  /// Looks up [value] across every student of the mosque so the admin can
  /// register someone who never attended this course (the roster is built
  /// from attendance only).
  ///
  /// The roster list is filtered locally and stays untouched while this runs;
  /// answers from an older query are dropped via a request generation counter.
  Future<void> searchExternal(String value) async {
    final requestId = ++_externalSearchId;
    final q = value.trim();
    if (q.isEmpty) {
      emit(
        state.copyWith(
          externalResults: const [],
          externalLoading: false,
          externalQuery: '',
          clearExternalError: true,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        externalResults: const [],
        externalLoading: true,
        externalQuery: q,
        clearExternalError: true,
      ),
    );
    try {
      final page = await _repository.studentsPage(query: q, pageSize: 50);
      if (isClosed || requestId != _externalSearchId) return;
      emit(
        state.copyWith(
          externalResults: page.items,
          externalLoading: false,
          externalQuery: q,
        ),
      );
    } catch (error) {
      if (isClosed || requestId != _externalSearchId) return;
      emit(
        state.copyWith(
          externalResults: const [],
          externalLoading: false,
          externalError: error,
          externalQuery: q,
        ),
      );
    }
  }

  void setFilter(String? value) => emit(
    value == null
        ? state.copyWith(clearFilter: true)
        : state.copyWith(filter: value),
  );

  Future<void> register(
    AdminSessionMember member, {
    DateTime? at,
    bool silent = false,
  }) async {
    final current = state;
    if (!current.isReady ||
        !current.attendanceAllowed ||
        current.pending.contains(member.studentId)) {
      return;
    }
    final previous = current.registered[member.studentId];
    emit(
      current.copyWith(
        pending: {...current.pending, member.studentId},
        clearError: true,
      ),
    );
    final time = at ?? DateTime.now();
    try {
      if (previous == null) {
        await _repository.addManualAttendance(
          sessionId,
          member.studentId,
          time: time,
        );
      } else {
        await _repository.updateAttendanceTime(
          sessionId,
          member.studentId,
          time,
        );
      }
      _emitRegistered(member, time, silent: silent);
    } on ApiException catch (error) {
      if (error.code == 'E14') {
        // Already registered on the server (double tap / retry): treat as a
        // successful no-op instead of showing an error.
        _emitRegistered(member, time, silent: true);
      } else {
        _emitFailure(member, error);
      }
    } catch (error) {
      _emitFailure(member, error);
    }
  }

  /// Registers a student that is not part of the course roster yet (never
  /// attended any session of this course), so the backend — which accepts any
  /// mosque student on `POST /sessions/{id}/attendance` — can record them.
  ///
  /// The newcomer is appended to [SessionAttendanceState.members] first so the
  /// list shows them immediately, then the normal [register] path runs so the
  /// undo banner, duplicate handling and failure events keep working.
  /// Returns true when attendance ended up registered in this session.
  Future<bool> registerExternal(AdminStudentRow student, {DateTime? at}) async {
    final current = state;
    if (!current.isReady || !current.attendanceAllowed) return false;
    final existing = current.members
        .where((m) => m.studentId == student.id)
        .firstOrNull;
    final member =
        existing ??
        AdminSessionMember(
          studentId: student.id,
          name: student.name,
          barcode: student.barcode,
        );
    if (existing == null) {
      // Seed from the roster fallback so appending one newcomer does not hide
      // students that the server only exposed through `attendance`.
      final base = current.members.isNotEmpty
          ? current.members
          : current.roster;
      emit(current.copyWith(members: [...base, member], clearError: true));
    }
    await register(member, at: at);
    return state.registered.containsKey(student.id);
  }

  Future<void> handleScan(String code) async {
    final value = code.trim();
    final current = state;
    if (value.isEmpty || current.scanning || !current.isReady) return;
    if (!current.attendanceAllowed) return;
    emit(current.copyWith(scanning: true, clearError: true));
    try {
      final result = await _repository.addAttendanceByBarcode(sessionId, value);
      if (result == null) {
        _emitScanFailure(value);
        return;
      }
      final time = DateTime.now();
      final member = current.roster
          .where((m) => m.studentId == result.studentId)
          .firstOrNull;
      final resolved =
          member ??
          AdminSessionMember(studentId: result.studentId, name: result.name);
      final eventId = ++_eventId;
      emit(
        state.copyWith(
          scanning: false,
          registered: {...state.registered, result.studentId: time},
          lastScan: result.name,
          lastScanOk: true,
          event: AttendanceEvent(
            kind: result.created
                ? AttendanceEventKind.registered
                : AttendanceEventKind.duplicate,
            studentId: result.studentId,
            studentName: result.name,
            time: time,
          ),
          eventId: eventId,
        ),
      );
      // Keep the roster row visible for first-session scans.
      if (!state.members.any((m) => m.studentId == resolved.studentId)) {
        emit(state.copyWith(members: [...state.members, resolved]));
      }
    } catch (error) {
      _emitScanFailure(value, error: error);
    }
  }

  Future<void> undo(int studentId, {DateTime? previousTime}) async {
    final current = state;
    if (!current.isReady ||
        !current.attendanceAllowed ||
        current.pending.contains(studentId)) {
      return;
    }
    final member = current.roster
        .where((m) => m.studentId == studentId)
        .firstOrNull;
    if (member == null) return;
    final time = previousTime ?? current.registered[studentId];
    emit(current.copyWith(pending: {...current.pending, studentId}));
    try {
      await _repository.removeAttendance(sessionId, studentId);
      final next = {...state.registered}..remove(studentId);
      emit(
        state.copyWith(
          registered: next,
          pending: {...state.pending}..remove(studentId),
          event: AttendanceEvent(
            kind: AttendanceEventKind.removed,
            studentId: studentId,
            studentName: member.name,
            time: time,
          ),
          eventId: ++_eventId,
        ),
      );
    } catch (error) {
      _emitFailure(member, error);
    }
  }

  Future<void> adjustTime(AdminSessionMember member, DateTime time) async {
    final current = state;
    if (!current.isReady ||
        !current.attendanceAllowed ||
        current.pending.contains(member.studentId)) {
      return;
    }
    final previous = current.registered[member.studentId];
    emit(current.copyWith(pending: {...current.pending, member.studentId}));
    try {
      if (previous == null) {
        await _repository.addManualAttendance(
          sessionId,
          member.studentId,
          time: time,
        );
      } else {
        await _repository.updateAttendanceTime(
          sessionId,
          member.studentId,
          time,
        );
      }
      _emitRegistered(member, time);
    } catch (error) {
      _emitFailure(member, error);
    }
  }

  Future<void> remove(AdminSessionMember member) async {
    final current = state;
    if (!current.isReady ||
        !current.attendanceAllowed ||
        current.pending.contains(member.studentId)) {
      return;
    }
    final previous = current.registered[member.studentId];
    emit(current.copyWith(pending: {...current.pending, member.studentId}));
    try {
      await _repository.removeAttendance(sessionId, member.studentId);
      final next = {...state.registered}..remove(member.studentId);
      emit(
        state.copyWith(
          registered: next,
          pending: {...state.pending}..remove(member.studentId),
          event: AttendanceEvent(
            kind: AttendanceEventKind.removed,
            studentId: member.studentId,
            studentName: member.name,
            time: previous,
          ),
          eventId: ++_eventId,
        ),
      );
    } catch (error) {
      _emitFailure(member, error);
    }
  }

  void clearScan() {
    if (!state.isReady || state.scanning) return;
    emit(state.copyWith(lastScan: ''));
  }

  void _emitRegistered(
    AdminSessionMember member,
    DateTime time, {
    bool silent = false,
  }) {
    final eventId = _eventId + 1;
    emit(
      state.copyWith(
        registered: {...state.registered, member.studentId: time},
        pending: {...state.pending}..remove(member.studentId),
        event: silent
            ? null
            : AttendanceEvent(
                kind: AttendanceEventKind.registered,
                studentId: member.studentId,
                studentName: member.name,
                time: time,
              ),
        eventId: eventId,
        clearError: true,
      ),
    );
    if (!silent) _eventId = eventId;
  }

  void _emitFailure(AdminSessionMember member, Object error) {
    emit(
      state.copyWith(
        pending: {...state.pending}..remove(member.studentId),
        event: AttendanceEvent(
          kind: AttendanceEventKind.failed,
          studentId: member.studentId,
          studentName: member.name,
          message: error is ApiException
              ? error.message()
              : 'تعذر تسجيل الحضور',
        ),
        eventId: ++_eventId,
      ),
    );
  }

  void _emitScanFailure(String code, {Object? error}) {
    emit(
      state.copyWith(
        scanning: false,
        lastScan: code,
        lastScanOk: false,
        event: AttendanceEvent(
          kind: AttendanceEventKind.failed,
          studentId: 0,
          studentName: code,
          message: error is ApiException
              ? error.message()
              : 'لا يوجد طالب بهذا الباركود',
        ),
        eventId: ++_eventId,
      ),
    );
  }
}
