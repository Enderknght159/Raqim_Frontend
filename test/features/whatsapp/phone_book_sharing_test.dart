import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Proves the 2+ recipient composer resolves its phone book once and hands the
/// same cache to the queue step, so an empty `/phones` batch does not trigger
/// the per-student profile fallback twice for the same rows.
class _CountingRepository extends AdminLocalRepository {
  _CountingRepository(super._database);

  int phoneBatchCalls = 0;
  int profileCalls = 0;

  @override
  Future<List<AdminPhoneRow>> phonesForStudents(
    List<int> ids, {
    List<String>? types,
  }) async {
    phoneBatchCalls++;
    // Simulates an old backend: the batch is unavailable, so every caller
    // would otherwise fan out to one profile read per student.
    throw const ApiException(statusCode: 403);
  }

  @override
  Future<AdminStudentProfile> studentProfile(int id) async {
    profileCalls++;
    return super.studentProfile(id);
  }
}

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('composer 2+ shares one phone book with the queue batch', (
    tester,
  ) async {
    _tall(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoDataIfNeeded(db);
    final repo = _CountingRepository(db);
    final students = await AdminLocalRepository(db).studentsByIds([1, 3]);
    List<WhatsAppRecipient>? queued;

    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showCustomMessageSheet(
                context,
                repository: repo,
                students: students,
                onQueue: (recipients) => queued = recipients,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // One batch attempt, then one bounded profile fallback per student.
    expect(repo.phoneBatchCalls, 1);
    expect(repo.profileCalls, 2);

    await tester.enterText(
      find.byKey(const Key('custom-message-body')),
      'مرحبا',
    );
    await tester.pump();
    await tester.tap(find.text('متابعة إلى الأرقام (2)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    // Two or more recipients now go to the WhatsApp queue, never the plain
    // phones sheet.
    expect(find.byType(StudentPhonesSheet), findsNothing);
    expect(queued, hasLength(2));
    expect(queued!.map((recipient) => recipient.studentId), unorderedEquals([1, 3]));
    // The shared book served the continue step from its cache: no extra batch
    // call and no extra profile reads.
    expect(repo.phoneBatchCalls, 1);
    expect(repo.profileCalls, 2);
  });
}
