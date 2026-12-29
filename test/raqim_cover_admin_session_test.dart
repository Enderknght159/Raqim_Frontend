import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_session_screen.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';

void main() {
  late _SessionAdapter adapter;
  late AdminApiRepository repository;

  setUp(() {
    ScreenCache.instance.clear();
    adapter = _SessionAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  });

  tearDown(() => ScreenCache.instance.clear());

  testWidgets('session uses the d3-session cover (322/deep), back bar, pill '
      'and the session data', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 322);
    expect(frame.backdrop, RaqimBackdropVariant.deep);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'الجلسة 3');
    expect(frame.subtitle, 'دورة');
    expect(frame.onRefresh, isNotNull);
    expect(frame.actions, hasLength(2));
    expect(frame.floatingActionButton, isNull);

    // Floating bar: back button, session pill and account avatar.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('جلسة #3'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);

    // Cover contract: session · course title + ONE meta line (thresholds) only;
    // no date badge and no point chips.
    expect(find.text('الجمعة 2 يناير 2026'), findsNothing);
    expect(find.text('الجلسة 3 · دورة'), findsOneWidget);
    expect(
      find.text('إبكار حتى 4:00 م · في الوقت حتى 4:20 م · تأخير بعدها'),
      findsOneWidget,
    );
    expect(find.text('مبكر +2'), findsNothing);
    expect(find.text('في الوقت +1'), findsNothing);
    expect(find.text('متأخر +0'), findsNothing);

    // Sheet keeps the existing attendance block, roster and records.
    expect(find.text('الحضور اللحظي'), findsOneWidget);
    expect(find.text('تسجيل الحضور (مسح + يدوي)'), findsOneWidget);
    expect(
      find.text('حاضر 1 · لم يُسجَّل 0 · من أصل 2 طالبًا'),
      findsOneWidget,
    );
    expect(find.text('نسبة الحضور 50%'), findsOneWidget);
    expect(find.text('قائمة اليوم'), findsOneWidget);
    expect(find.text('بدر'), findsWidgets);
    expect(find.text('أحمد'), findsWidgets);
    expect(find.byKey(const ValueKey('session-edit-action')), findsOneWidget);
    expect(find.text('سجلات الجلسة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record-only supervisor keeps the quiet records state inside '
      'the cover frame', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1400);
    addTearDown(tester.view.reset);
    adapter.recordOnly = true;

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('لا صلاحية للحضور'), findsOneWidget);
    expect(find.text('يمكنك الاطلاع على سجلات الجلسة فقط'), findsOneWidget);
    expect(find.text('ملخص السجلات'), findsOneWidget);
    expect(find.text('سجلات الجلسة'), findsOneWidget);
    expect(find.text('الحضور اللحظي'), findsNothing);
    expect(find.text('قائمة اليوم'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session cover and sheet do not overflow at 320px with text '
      'scale 1.3', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(repository, textScaler: const TextScaler.linear(1.3)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 4; i++) {
      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('سجلات الجلسة'), findsOneWidget);
  });
}

Widget _wrap(AdminRepository repository, {TextScaler? textScaler}) {
  return AdminRepositoryScope(
    repository: repository,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: textScaler == null
          ? null
          : (context, widget) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: widget!,
            ),
      home: const AdminSessionScreen(sessionId: 7),
    ),
  );
}

class _SessionAdapter implements HttpClientAdapter {
  bool recordOnly = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    final body = path == '/sessions/7/bundle' ? _bundle : _session;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  static const Map<String, dynamic> _session = {
    'id': 7,
    'courseId': 1,
    'courseName': 'دورة',
    'date': '2026-01-02',
    'orderInCourse': 3,
    'earlyPoints': 2,
    'midPoints': 1,
    'latePoints': 0,
    'earlyUntil': '16:00:00',
    'lateFrom': '16:20:00',
  };

  static const List<Map<String, dynamic>> _roster = [
    {
      'studentId': 1,
      'name': 'بدر',
      'barcode': 'm-1',
      'arrivalTime': '2026-01-02T16:25:00+03:00',
      'category': 'late',
      'points': 3,
      'pages': 0,
      'recitations': 0,
      'tests': 2,
    },
    {
      'studentId': 2,
      'name': 'أحمد',
      'barcode': 'm-2',
      'arrivalTime': null,
      'category': 'absent',
      'points': 0,
      'pages': 3,
      'recitations': 1,
      'tests': 0,
    },
  ];

  static const List<Map<String, dynamic>> _attendance = [
    {
      'id': 900,
      'studentId': 1,
      'sessionId': 7,
      'arrivalTime': '2026-01-02T16:25:00+03:00',
      'category': 'late',
      'name': 'بدر',
    },
  ];

  static const List<Map<String, dynamic>> _records = [
    {
      'id': 1,
      'kind': 'memorization',
      'studentId': 1,
      'studentName': 'بدر',
      'title': 'حفظ',
      'subtitle': '',
      'when': '2026-01-02T16:10:00+03:00',
      'pages': 3,
    },
    {
      'id': 2,
      'kind': 'test',
      'studentId': 2,
      'studentName': 'أحمد',
      'title': 'اختبار',
      'subtitle': '',
      'when': '2026-01-02T16:15:00+03:00',
    },
  ];

  Map<String, dynamic> get _bundle => {
    'session': _session,
    'summary': recordOnly ? _recordOnlySummary : _summary,
    'roster': recordOnly ? const <Map<String, dynamic>>[] : _roster,
    'attendance': recordOnly ? const <Map<String, dynamic>>[] : _attendance,
    'records': _records,
    if (recordOnly) 'permissions': const {'attendance': false, 'records': true},
  };

  static const Map<String, dynamic> _summary = {
    'sessionId': 7,
    'present': 1,
    'absent': 1,
    'total': 2,
    'rosterSize': 2,
    'absenteeIds': [2],
    'attendance': {'early': 0, 'onTime': 0, 'late': 1, 'absent': 1},
    'attendancePercent': 50.0,
    'records': {'memorizations': 1, 'tests': 1},
  };

  static const Map<String, dynamic> _recordOnlySummary = {
    'sessionId': 7,
    'present': 0,
    'absent': 0,
    'total': 0,
    'rosterSize': 0,
    'absenteeIds': [],
    'attendance': null,
    'attendancePercent': null,
    'records': {
      'memorization': 1,
      'matn': 0,
      'transactions': 0,
      'memorizations': 1,
      'recitations': 0,
      'tajweed': 0,
      'tests': 1,
    },
  };
}
