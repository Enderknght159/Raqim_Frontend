import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Legacy-token sweep for the files cleaned in the cover-system migration.
///
/// Runs from the package root (`flutter test`) and reads the sources as text,
/// so no widget has to be pumped.
void main() {
  const files = <String>[
    'lib/features/admin/presentation/widgets/permission_editor.dart',
    'lib/features/admin/presentation/widgets/permission_pack_card.dart',
    'lib/features/admin/presentation/widgets/permission_scope_picker.dart',
    'lib/features/admin/presentation/widgets/permission_level_selector.dart',
    'lib/features/admin/presentation/widgets/account_create_sheet.dart',
    'lib/features/admin/presentation/widgets/absence_notice_sheet.dart',
    'lib/features/admin/presentation/widgets/course_create_sheet.dart',
    'lib/features/admin/presentation/widgets/course_editor_sheet.dart',
    'lib/features/admin/presentation/widgets/attendance_status_chip.dart',
    'lib/features/admin/presentation/sheets/session_record_edit_sheet.dart',
    'lib/shared/role_switch_button.dart',
    'lib/shared/account_switcher.dart',
    'lib/shared/mode_switcher.dart',
    'lib/features/teacher/presentation/widgets/teacher_session_records_sheet.dart',
    'lib/features/barcodes/presentation/barcode_export_sheet.dart',
    'lib/features/student/presentation/screens/notifications_screen.dart',
    'lib/features/admin/presentation/screens/admin_notifications_screen.dart',
  ];

  // `PointsValue(fontSize: …)` is a widget parameter that already resolves to
  // a RaqimType token (`buttonSm` / `button`) inside `transaction_type_badge.dart`;
  // it is not a raw TextStyle size.
  final pointsValueCall = RegExp(r'PointsValue\([^)]*\)', dotAll: true);

  for (final path in files) {
    test('$path uses RaqimType tokens and opaque identity colours', () {
      final source = File(path).readAsStringSync();
      final withoutPointsValue = source.replaceAll(pointsValueCall, '');
      expect(
        withoutPointsValue.contains('fontSize:'),
        isFalse,
        reason: '$path still has a raw fontSize',
      );
      expect(
        withoutPointsValue.contains('withValues('),
        isFalse,
        reason: '$path still has a translucent withValues() colour',
      );
      expect(
        withoutPointsValue.contains('withOpacity('),
        isFalse,
        reason: '$path still has a translucent withOpacity() colour',
      );
    });
  }
}
