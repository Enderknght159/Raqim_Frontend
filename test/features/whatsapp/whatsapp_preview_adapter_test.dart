import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_preview_adapter.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_formatter.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';

void main() {
  group('repository contract', () {
    test('messagePreview returns null only for unsupported statuses', () async {
      for (final status in [404, 405, 501]) {
        final adapter = _StatusAdapter(status);
        final repository = AdminApiRepository(
          Dio(BaseOptions(baseUrl: 'https://raqim.test'))
            ..httpClientAdapter = adapter,
          ApiSession(),
        );
        expect(await repository.messagePreview(const {}), isNull);
        expect(adapter.paths, ['/messages/preview']);
      }
    });

    test('messagePreview rethrows other failures', () async {
      final repository = AdminApiRepository(
        Dio(BaseOptions(baseUrl: 'https://raqim.test'))
          ..httpClientAdapter = _StatusAdapter(422),
        ApiSession(),
      );
      await expectLater(
        repository.messagePreview(const {}),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422),
        ),
      );
    });
  });

  group('course preview', () {
    late WhatsAppPreviewSnapshot snapshot;

    setUp(() {
      snapshot = WhatsAppPreviewSnapshot.fromPages([_courseJson()]);
    });

    test('merges siblings and skips ineligible phones', () {
      final groups = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
      );

      expect(groups, hasLength(1));
      final group = groups.single;
      expect(group.group.phoneE164, '+963955123456');
      expect(group.phoneLabel, 'ولي الأمر');
      expect(group.group.guardianName, 'أحمد محمد');
      expect(group.group.linkUrl, 'https://raqim.app/g/8Kx2');
      expect(group.group.students.map((s) => s.studentId).toSet(), {532, 533});

      final landline = snapshot.students
          .firstWhere((s) => s.studentId == 532)
          .phones
          .firstWhere((p) => p.type == 'landline');
      expect(landline.eligible, isFalse);
      expect(landline.reasonCode, 'noMobile');
      expect(
        group.group.students.map((s) => s.studentId),
        isNot(contains(540)),
      );
    });

    test('maps structured fields and drops empty lines', () {
      final groups = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
      );
      final student = groups.single.group.students.firstWhere(
        (s) => s.studentId == 532,
      );

      expect(student.attendancePercent, 75);
      expect(student.presentCount, 9);
      expect(student.totalSessions, 12);
      expect(student.pagesHeard, 14);
      expect(student.pagesMemorized, 12);
      expect(student.quranLines, ['سورة يوسف — ص 12']);
      expect(student.matnLines, ['الأربعين النووية — 20/42']);
      expect(student.examLines, ['اختبار الفقه: 90/100']);
      expect(student.certificateLines, ['شهادة الجزء 1–3: 95%']);
      expect(student.transactionLines, ['مكافأة حفظ: +5']);
      expect(student.pointsTotal, 71);
      expect(student.pointsBreakdown?.attendance, 18);
      expect(student.pointsBreakdown?.memorization, 20);
      expect(student.pointsBreakdown?.total, 71);
      expect(student.consecutiveAbsences, 2);
      expect(student.linkUrl, 'https://raqim.app/g/8Kx2');

      final lines = [
        ...student.quranLines,
        ...student.matnLines,
        ...student.examLines,
        ...student.certificateLines,
        ...student.transactionLines,
      ];
      expect(lines, everyElement(isNotEmpty));
      expect(lines, isNot(contains('')));
    });

    test(
      'falls back to the Arabic type when a transaction lacks a description',
      () {
        final json = _courseJson(
          students: [_studentJson(532, phone: '+963955123456')],
          results: [
            _resultJson(studentIds: const [532], names: const ['أحمد محمد']),
          ],
          excluded: const [],
        );
        final student =
            (json['students'] as List).single as Map<String, dynamic>;
        final transaction =
            (student['transactions'] as List).single as Map<String, dynamic>;
        transaction['description'] = '';

        final groups = WhatsAppPreviewAdapter.courseGroups(
          WhatsAppPreviewSnapshot.fromPages([json]),
          courseName: 'دورة الحفظ',
          dateLabel: 'اليوم',
        );

        expect(groups.single.group.students.single.transactionLines, [
          'مكافأة: +5',
        ]);
      },
    );

    test('keeps excluded students out with their reason', () {
      expect(snapshot.excluded, hasLength(1));
      expect(snapshot.excluded.single['studentId'], 540);
      expect(snapshot.excluded.single['reasonCode'], 'noMobile');
      expect(snapshot.excluded.single['phoneMasked'], '+9639****7788');
    });

    test('filters recipients and students by studentIds', () {
      final groups = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
        studentIds: {533},
      );

      expect(groups, hasLength(1));
      expect(groups.single.group.students.single.studentId, 533);

      final none = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
        studentIds: {9999},
      );
      expect(none, isEmpty);
    });

    test('an empty course selection means every candidate', () {
      final groups = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
        studentIds: const {},
      );

      expect(groups, hasLength(1));
      expect(groups.single.group.students.map((s) => s.studentId).toSet(), {
        532,
        533,
      });
    });

    test('includeLinks=false drops the link', () {
      final groups = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
        includeLinks: false,
      );

      expect(groups.single.group.linkUrl, isNull);
      expect(
        groups.single.group.students.map((s) => s.linkUrl),
        everyElement(isNull),
      );
    });

    test('merges sibling recipients split across pages', () {
      final paged = WhatsAppPreviewSnapshot.fromPages([
        _courseJson(
          hasMore: true,
          students: [_studentJson(532, phone: '+963955123456')],
          results: [
            _resultJson(studentIds: const [532], names: const ['أحمد محمد']),
          ],
          excluded: const [],
        ),
        _courseJson(
          page: 2,
          hasMore: false,
          students: [_studentJson(533, phone: '+963955123456')],
          results: [
            _resultJson(studentIds: const [533], names: const ['سارة محمد']),
          ],
          excluded: const [],
        ),
      ]);

      final groups = WhatsAppPreviewAdapter.courseGroups(
        paged,
        courseName: 'دورة الحفظ',
        dateLabel: 'اليوم',
      );

      expect(paged.page, 2);
      expect(paged.hasMore, isFalse);
      expect(groups, hasLength(1));
      expect(groups.single.group.students.map((s) => s.studentId).toSet(), {
        532,
        533,
      });
      expect(paged.results.single.mergedCount, 2);
    });

    test('formatted preview messages stay within 1600 characters', () {
      final groups = WhatsAppPreviewAdapter.courseGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: 'الأحد 29 نوفمبر',
      );
      final options = WhatsAppMessageOptions.defaultsFor(
        WhatsAppMessageScope.course,
      );

      for (final preview in groups) {
        final message = WhatsAppMessageFormatter.format(
          preview.group,
          scope: WhatsAppMessageScope.course,
          options: options,
        );
        expect(message.length, lessThanOrEqualTo(1600));
        expect(message, isNot(contains('\n\n')));
        expect(message, contains('— رقيم'));
      }
    });
  });

  group('session preview', () {
    late WhatsAppPreviewSnapshot snapshot;

    setUp(() {
      snapshot = WhatsAppPreviewSnapshot.fromPages([_sessionJson()]);
    });

    test('maps attendance, arrival time and session records', () {
      final groups = WhatsAppPreviewAdapter.sessionGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: '2026-10-23',
      );

      expect(groups, hasLength(2));
      final present = groups
          .expand((g) => g.group.students)
          .firstWhere((s) => s.studentId == 532);
      expect(present.attendanceStatus, 'حاضر');
      expect(present.attendanceTime, '4:05 م');
      expect(present.consecutiveAbsences, 2);
      expect(present.attendancePercent, 75);
      expect(present.presentCount, 9);
      expect(present.totalSessions, 12);
      expect(present.quranLines, ['سورة يوسف — ص 12 · تقييم 3']);
      expect(present.matnLines, ['الأربعين النووية — 20/42']);
      expect(present.transactionLines, ['مكافأة حفظ: +5']);
      expect(present.pointsTotal, 71);
      expect(present.pointsBreakdown?.attendance, 18);

      final absent = groups
          .expand((g) => g.group.students)
          .firstWhere((s) => s.studentId == 534);
      expect(absent.attendanceStatus, 'غائب');
      expect(absent.attendanceTime, isNull);
      expect(absent.quranLines, isEmpty);
      expect(absent.matnLines, isEmpty);
      expect(absent.transactionLines, isEmpty);
    });

    test('marks a late arrival', () {
      final late = WhatsAppPreviewSnapshot.fromPages([
        _sessionJson(late: true),
      ]);
      final groups = WhatsAppPreviewAdapter.sessionGroups(
        late,
        courseName: 'دورة الحفظ',
        dateLabel: '2026-10-23',
      );
      final student = groups
          .expand((g) => g.group.students)
          .firstWhere((s) => s.studentId == 532);
      expect(student.attendanceStatus, 'متأخر');
      expect(student.attendanceTime, '4:05 م');
    });

    test('uses البيت when a session matn total is missing', () {
      final json = _sessionJson();
      final student = (json['students'] as List).first as Map<String, dynamic>;
      final session = student['session'] as Map<String, dynamic>;
      final records = session['records'] as Map<String, dynamic>;
      final matn = (records['matn'] as List).first as Map<String, dynamic>;
      matn['totalVerses'] = 0;

      final groups = WhatsAppPreviewAdapter.sessionGroups(
        WhatsAppPreviewSnapshot.fromPages([json]),
        courseName: 'دورة الحفظ',
        dateLabel: '2026-10-23',
      );
      final present = groups
          .expand((group) => group.group.students)
          .firstWhere((s) => s.studentId == 532);

      expect(present.matnLines, ['الأربعين النووية — البيت 20']);
    });

    test('an empty session selection stays empty', () {
      final groups = WhatsAppPreviewAdapter.sessionGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: '2026-10-23',
        studentIds: const {},
      );
      expect(groups, isEmpty);
    });

    test('filters both groups and students by studentIds', () {
      final groups = WhatsAppPreviewAdapter.sessionGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: '2026-10-23',
        studentIds: {534},
      );

      expect(groups, hasLength(1));
      expect(groups.single.group.students.single.studentId, 534);
    });

    test('formatted session messages stay within 1600 characters', () {
      final groups = WhatsAppPreviewAdapter.sessionGroups(
        snapshot,
        courseName: 'دورة الحفظ',
        dateLabel: '2026-10-23',
      );
      final options = WhatsAppMessageOptions.defaultsFor(
        WhatsAppMessageScope.session,
      );

      for (final preview in groups) {
        final message = WhatsAppMessageFormatter.format(
          preview.group,
          scope: WhatsAppMessageScope.session,
          options: options,
        );
        expect(message.length, lessThanOrEqualTo(1600));
        expect(message, isNot(contains('\n\n')));
      }
    });
  });
}

class _StatusAdapter implements HttpClientAdapter {
  _StatusAdapter(this.status);

  final int status;
  final List<String> paths = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.uri.path);
    return ResponseBody.fromString(
      jsonEncode(const <String, dynamic>{}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _courseJson({
  int page = 1,
  bool hasMore = false,
  List<Map<String, dynamic>>? students,
  List<Map<String, dynamic>>? results,
  List<Map<String, dynamic>>? excluded,
}) {
  return {
    'scope': 'course',
    'scopeRef': {'courseId': 1},
    'template': 'courseSummary',
    'resolvedThreshold': {'value': 3, 'source': 'course', 'disabled': false},
    'page': page,
    'pageSize': 500,
    'hasMore': hasMore,
    'counts': {
      'candidates': 3,
      'eligible': 2,
      'excluded': 1,
      'recipients': 1,
      'mergedStudents': 1,
    },
    'students':
        students ??
        [
          _studentJson(532, phone: '+963955123456'),
          _studentJson(
            533,
            phone: '+963955123456',
            name: 'سارة محمد',
            attendancePercent: 50,
            pointsTotal: 50,
          ),
          _studentJson(540, phone: '+963111234567', noMobile: true),
        ],
    'results':
        results ??
        [
          _resultJson(
            studentIds: const [532, 533],
            names: const ['أحمد محمد', 'سارة محمد'],
            link: {
              'linkId': 881,
              'url': 'https://raqim.app/g/8Kx2',
              'expiresAt': '2026-12-13T19:00:00+03:00',
              'reused': false,
            },
          ),
        ],
    'excluded':
        excluded ??
        [
          {
            'studentId': 540,
            'studentName': 'خالد علي',
            'phoneMasked': '+9639****7788',
            'reasonCode': 'noMobile',
            'consecutiveAbsences': 1,
            'threshold': 3,
          },
        ],
  };
}

Map<String, dynamic> _sessionJson({bool late = false}) {
  return {
    'scope': 'session',
    'scopeRef': {'sessionId': 7},
    'template': 'sessionSummary',
    'page': 1,
    'pageSize': 500,
    'hasMore': false,
    'students': [
      _studentJson(
        532,
        phone: '+963955123456',
        session: {
          'status': 'present',
          'arrivalTime': '2026-10-23T16:05:00+03:00',
          'category': late ? 'late' : 'early',
          'points': 3,
          'records': {
            'quran': [
              {
                'id': 77,
                'page': 12,
                'partIndex': 1,
                'parts': 1,
                'surah': 'يوسف',
                'rating': 3,
                'reciter': 'أ. محمود',
                'points': 3,
              },
            ],
            'matn': [
              {
                'matnId': 1,
                'name': 'الأربعين النووية',
                'lastVerse': 20,
                'totalVerses': 42,
                'points': 10,
              },
            ],
            'transactions': [
              {
                'type': 'reward',
                'value': 5,
                'description': 'مكافأة حفظ',
                'date': '2026-10-20',
              },
            ],
          },
        },
      ),
      _studentJson(
        534,
        phone: '+963955000000',
        name: 'خالد علي',
        attendancePercent: 40,
        pointsTotal: 20,
        session: {
          'status': 'absent',
          'arrivalTime': null,
          'category': null,
          'points': 0,
          'records': {
            'quran': const [],
            'matn': const [],
            'transactions': const [],
          },
        },
      ),
    ],
    'results': [
      _resultJson(studentIds: const [532], names: const ['أحمد محمد']),
      _resultJson(
        studentIds: const [534],
        names: const ['خالد علي'],
        phone: '+963955000000',
        recipientKey: 'r_other',
      ),
    ],
    'excluded': const [],
  };
}

Map<String, dynamic> _studentJson(
  int id, {
  required String phone,
  String name = 'أحمد محمد',
  double attendancePercent = 75,
  int pointsTotal = 71,
  bool noMobile = false,
  Map<String, dynamic>? session,
}) {
  return {
    'studentId': id,
    'name': name,
    'active': true,
    'primaryPhoneE164': phone,
    'phones': [
      {
        'id': id * 10,
        'phone': phone.replaceFirst('+963', '0'),
        'phoneE164': phone,
        'type': 'parent',
        'isPrimary': true,
        'eligible': true,
        'reasonCode': null,
      },
      {
        'id': id * 10 + 1,
        'phone': '0111234567',
        'phoneE164': '+963111234567',
        'type': 'landline',
        'isPrimary': false,
        'eligible': false,
        'reasonCode': 'noMobile',
      },
    ],
    'attendance': {
      'present': 9,
      'absent': 3,
      'late': 1,
      'total': 12,
      'percent': attendancePercent,
    },
    'absence': {
      'consecutive': 2,
      'threshold': 3,
      'exceeded': false,
      'neverAttended': false,
    },
    'points': {
      'attendance': 18,
      'memorization': 20,
      'matn': 8,
      'exams': 12,
      'certificates': 10,
      'reward': 5,
      'penalty': 2,
      'purchase': 0,
      'collection': 0,
      'calculated': 68,
      'total': pointsTotal,
      'purchaseBalance': 66,
    },
    'quran': {
      'pagesHeard': 14,
      'pagesMemorized': 12,
      'lines': noMobile ? const [] : const ['ص12 — يوسف'],
    },
    'matn': {
      'lines': noMobile ? const [] : const ['الأربعين النووية — 20/42'],
    },
    'exams': noMobile
        ? const []
        : [
            {
              'subject': 'الفقه',
              'type': 'final',
              'mark': 90,
              'maxMark': 100,
              'passed': true,
              'date': '2026-10-10',
            },
          ],
    'certificates': noMobile
        ? const []
        : [
            {
              'juzFrom': 1,
              'juzTo': 3,
              'mark': 95,
              'byHeart': true,
              'date': '2026-10-01',
            },
          ],
    'transactions': noMobile
        ? const []
        : [
            {
              'type': 'reward',
              'value': 5,
              'description': 'مكافأة حفظ',
              'date': '2026-10-20',
            },
          ],
    'session': ?session,
  };
}

Map<String, dynamic> _resultJson({
  required List<int> studentIds,
  required List<String> names,
  String phone = '+963955123456',
  String recipientKey = 'r_9f2a1',
  Map<String, dynamic>? link,
}) {
  return {
    'recipientKey': recipientKey,
    'phone': phone,
    'isPrimary': true,
    'studentIds': studentIds,
    'studentNames': names,
    'mergedCount': studentIds.length,
    'eligibility': 'eligible',
    'link': link,
  };
}
