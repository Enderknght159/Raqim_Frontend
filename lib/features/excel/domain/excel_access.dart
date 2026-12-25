import 'package:flutter/widgets.dart';

import '../../auth/domain/models/user_profile.dart';
import '../../../shared/permissions.dart';

/// Ability that grants the Excel center to non-admin accounts.
const String excelImportExportAbility = 'excelImportExport';

/// Pure role rule: admins always; others only with `excelImportExport`.
bool profileCanAccessExcel(UserProfile profile) =>
    profile.isAdmin ||
    profile.specialAbilities.contains(excelImportExportAbility);

/// UI helper: standalone tests without an AuthCubit stay permissive, matching
/// the other admin guards. When a profile is present the rule is strict.
bool canAccessExcelCenter(BuildContext context) {
  final profile = currentProfile(context);
  return profile == null || profileCanAccessExcel(profile);
}
